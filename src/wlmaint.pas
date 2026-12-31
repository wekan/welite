unit wlmaint;
{$mode objfpc}{$H+}
interface
uses SysUtils,Classes,wldb;
type TWLMaintainer=class(TThread)
  private
    FPaths:TStringList;
    FLock:TRTLCriticalSection;
    FWake:PRTLEvent;
    FPollMs:LongWord;
    FDataRoot:string;
    FFailures:LongInt;
  protected
    procedure Execute;override;
  public
    constructor Create(PollMs:LongWord=60000;const DataRoot:string='');
    destructor Destroy;override;
    procedure AddPath(const Path:string);
    function FailedPasses:LongInt;
  end;
// Called each pass for every shared store, once for each minute since its
// last pass (at most the last ten): the minute's local and UTC time. The
// HTML5 view's scheduled rules (wlrules RunScheduledRules, set by wlhttp).
type TWLScheduledHook=procedure(Db:TWLDb;const Path:string;Local,Utc:TDateTime);
var ScheduledHook:TWLScheduledHook=nil;
var MaintenanceHook:procedure(Db:TWLDb)=nil;
procedure WakeMaintenance;
procedure StartMaintenance(const DataRoot:string='');
procedure StopMaintenance;
procedure RegisterMaintenanceDb(Db:TWLDb);
function ResetDueChecklists(Db:TWLDb;Utc:TDateTime):Boolean;
// Amiga-family targets have no thread manager: the server calls this while
// waiting for connections, and it runs one maintenance pass per minute.
{$IFDEF HASAMIGA}procedure MaintenanceTick;{$ENDIF}
implementation
uses DateUtils,wlshared,wlsweep,wldisc;
var Worker:TWLMaintainer=nil;WorkerLock:TRTLCriticalSection;
{$IFDEF HASAMIGA}
    TickRoot:string;TickPaths,TickMinutes,TickHours:TStringList;TickLast:Int64;
{$ENDIF}
function ResetDueChecklists(Db:TWLDb;Utc:TDateTime):Boolean;
var Clock,Due:string;
begin
  Clock:=QuotedStr(DateToISO8601(Utc,True));
  // Construct the next monthly date from the first of the month, then add
  // the original day offset so the 31st rolls forward like Date.setMonth.
  Due:='SELECT id FROM (SELECT id,resetInterval,julianday(COALESCE(lastResetAt,createdAt)) AS base '+
    'FROM checklists WHERE resetInterval IN (''daily'',''weekly'',''monthly'')) WHERE CASE resetInterval '+
    'WHEN ''daily'' THEN base+1 WHEN ''weekly'' THEN base+7 ELSE '+
    'julianday(base,''start of month'',''+1 month'')+CAST(strftime(''%d'',base) AS INTEGER)-1+'+
    '(base-julianday(base,''start of day'')) END<=julianday('+Clock+')';
  Result:=Db.Exec('BEGIN IMMEDIATE; UPDATE checklist_items SET isFinished=0 WHERE isFinished=1 AND checklistId IN ('+
    Due+'); UPDATE checklists SET lastResetAt='+Clock+' WHERE id IN ('+Due+'); COMMIT;');
  if not Result then Db.Exec('ROLLBACK;');
end;

// Materialize the due set under the write lock. The source alone continues
// the schedule, so yesterday's copy cannot start a second series.
function RecurDueCards(Db:TWLDb;Utc:TDateTime):Boolean;
var Clock:string;
begin
  Clock:=QuotedStr(DateToISO8601(Utc,True));
  Result:=Db.Exec('BEGIN IMMEDIATE; CREATE TEMP TABLE due_cards(source TEXT PRIMARY KEY,copy TEXT UNIQUE); '+
    'INSERT INTO due_cards SELECT id,lower(hex(randomblob(16))) FROM ('+
    'SELECT c.id,json_extract(c.extra_json,''$.recurrenceInterval'') AS period,'+
    'CASE WHEN json_type(c.extra_json,''$.lastRecurrenceAt'') IN (''integer'',''real'') THEN '+
    'julianday(json_extract(c.extra_json,''$.lastRecurrenceAt'')/1000.0,''unixepoch'') ELSE '+
    'julianday(COALESCE(json_extract(c.extra_json,''$.lastRecurrenceAt''),c.createdAt)) END AS base '+
    'FROM cards c JOIN boards b ON b.id=c.boardId WHERE c.archived=0 AND c.deletedAt IS NULL AND b.archived=0) '+
    'WHERE CASE period WHEN ''daily'' THEN base+1 WHEN ''weekly'' THEN base+7 '+
    'WHEN ''monthly'' THEN julianday(base,''+1 month'') END<=julianday('+Clock+'); '+
    'INSERT INTO cards(id,boardId,listId,swimlaneId,title,description,userId,sort,cardNumber,createdAt,modifiedAt,dateLastActivity,extra_json) '+
    'SELECT d.copy,c.boardId,c.listId,c.swimlaneId,c.title,c.description,c.userId,c.sort,'+
    '(SELECT coalesce(max(cardNumber),0) FROM cards WHERE boardId=c.boardId)+'+
    'row_number() OVER (PARTITION BY c.boardId ORDER BY c.id),'+Clock+','+Clock+','+Clock+','+
    'json_object(''recurrenceSourceId'',c.id) FROM due_cards d JOIN cards c ON c.id=d.source; '+
    'INSERT INTO card_labels(cardId,labelId) SELECT d.copy,l.labelId FROM due_cards d JOIN card_labels l ON l.cardId=d.source; '+
    'INSERT INTO card_custom_field_values(cardId,customFieldId,value) SELECT d.copy,f.customFieldId,f.value '+
    'FROM due_cards d JOIN card_custom_field_values f ON f.cardId=d.source; '+
    'UPDATE cards SET extra_json=json_set(extra_json,''$.lastRecurrenceAt'','+Clock+') WHERE id IN (SELECT source FROM due_cards); '+
    'DROP TABLE due_cards; COMMIT;');
  if not Result then Db.Exec('ROLLBACK;');
end;

constructor TWLMaintainer.Create(PollMs:LongWord;const DataRoot:string);
begin
  inherited Create(True);FreeOnTerminate:=False;
  if DataRoot<>'' then FDataRoot:=ExpandFileName(DataRoot);
  InitCriticalSection(FLock);FPaths:=TStringList.Create;FPaths.CaseSensitive:=True;
  FPaths.Sorted:=True;FPaths.Duplicates:=dupIgnore;FWake:=RTLEventCreate;
  if PollMs=0 then FPollMs:=60000 else FPollMs:=PollMs;
end;
destructor TWLMaintainer.Destroy;
begin
  Terminate;RTLEventSetEvent(FWake);WaitFor;
  RTLEventDestroy(FWake);FPaths.Free;DoneCriticalSection(FLock);
  inherited Destroy;
end;
procedure TWLMaintainer.AddPath(const Path:string);
var Full:string;Added:Boolean;
begin
  if Path='' then Exit;Full:=ExpandFileName(Path);Added:=False;
  EnterCriticalSection(FLock);
  try if FPaths.IndexOf(Full)<0 then begin FPaths.Add(Full);Added:=True;end;
  finally LeaveCriticalSection(FLock);end;
  if Added then RTLEventSetEvent(FWake);
end;
function TWLMaintainer.FailedPasses:LongInt;
begin Result:=InterlockedCompareExchange(FFailures,0,0);end;
procedure MaintainStores(Paths,LastMinute,LastResetHour:TStringList;var Failures:LongInt;Owner:TWLMaintainer);
var i:Integer;Db:TWLDb;Rows:TWLRows;Succeeded:Boolean;Minute,From_,m:Int64;
begin
  for i:=0 to Paths.Count-1 do
  begin
    if (Owner<>nil) and Owner.Terminated then Break;
    if not FileExists(Paths[i]) then Continue;
    Db:=nil;
    try
      try
        Db:=TWLDb.Create(Paths[i]);
        Rows:=Db.Query('SELECT type FROM sqlite_master WHERE name=''users'';');
        Succeeded:=True;
        if Length(Rows)=1 then
        begin
          if Rows[0][0]='view' then Succeeded:=SweepSharedTokens(Db,UnixMillis(Now))
          else if Rows[0][0]='table' then Succeeded:=SweepLegacyTokens(Db,UnixMillis(Now));
        end;
        Minute:=Trunc(LocalTimeToUniversal(Now)*1440);
        From_:=StrToInt64Def(LastMinute.Values[Paths[i]],Minute-1)+1;
        // The scheduled rules, each minute since this store's last pass.
        if (Length(Rows)=1) and ((Rows[0][0]='view') or (Rows[0][0]='table')) and Assigned(ScheduledHook) then
        begin
          if From_<Minute-9 then From_:=Minute-9;
          m:=From_;
          while m<=Minute do
          begin
            try ScheduledHook(Db,Paths[i],UniversalTimeToLocal(m/1440),m/1440);
            except InterlockedIncrement(Failures);end;
            Inc(m);
          end;
          LastMinute.Values[Paths[i]]:=IntToStr(Minute);
        end;
        if (Length(Rows)=1) and (LastResetHour.Values[Paths[i]]<>IntToStr(Minute div 60)) and
          (Length(Db.Query('SELECT 1 FROM pragma_table_info(''checklists'') WHERE name=''resetInterval'';'))=1) then
        begin
          if ResetDueChecklists(Db,LocalTimeToUniversal(Now)) and
            RecurDueCards(Db,LocalTimeToUniversal(Now)) then
            LastResetHour.Values[Paths[i]]:=IntToStr(Minute div 60)
          else InterlockedIncrement(Failures);
        end;
        if Assigned(MaintenanceHook) then MaintenanceHook(Db);
        if not Succeeded then InterlockedIncrement(Failures);
      except InterlockedIncrement(Failures);end;
    finally Db.Free;end;
  end;
end;
procedure TWLMaintainer.Execute;
var Paths,LastMinute,LastResetHour:TStringList;Wait:Int64;
begin
  Paths:=TStringList.Create;
  LastMinute:=TStringList.Create;
  LastResetHour:=TStringList.Create;
  try
    while not Terminated do
    begin
      RTLEventResetEvent(FWake);
      if FDataRoot<>'' then
      begin
        if not DiscoverMaintenancePaths(FDataRoot,Paths) then InterlockedIncrement(FFailures);
      end
      else
      begin
        EnterCriticalSection(FLock);
        try Paths.Assign(FPaths);finally LeaveCriticalSection(FLock);end;
      end;
      MaintainStores(Paths,LastMinute,LastResetHour,FFailures,Self);
      // With scheduled rules, the next pass at the start of the next minute.
      Wait:=FPollMs;
      if Assigned(ScheduledHook) then
      begin
        Wait:=60000-MilliSecondOfTheMinute(Now)+500;
        if Wait>FPollMs then Wait:=FPollMs;
      end;
      if not Terminated then RTLEventWaitFor(FWake,Wait);
    end;
  finally Paths.Free;LastMinute.Free;LastResetHour.Free;end;
end;
{$IFDEF HASAMIGA}
procedure MaintenanceTick;
var Minute:Int64;Failures:LongInt;
begin
  if TickPaths=nil then Exit;
  Minute:=Trunc(LocalTimeToUniversal(Now)*1440);
  if Minute=TickLast then Exit;
  TickLast:=Minute;Failures:=0;
  if DiscoverMaintenancePaths(TickRoot,TickPaths) then
    MaintainStores(TickPaths,TickMinutes,TickHours,Failures,nil);
end;
procedure StartMaintenance(const DataRoot:string);
begin
  if (TickPaths<>nil) or (DataRoot='') then Exit;
  TickRoot:=ExpandFileName(DataRoot);
  TickPaths:=TStringList.Create;TickMinutes:=TStringList.Create;TickHours:=TStringList.Create;
end;
procedure StopMaintenance;
begin
  FreeAndNil(TickPaths);FreeAndNil(TickMinutes);FreeAndNil(TickHours);
end;
{$ELSE}
procedure StartMaintenance(const DataRoot:string);
begin
  EnterCriticalSection(WorkerLock);
  try if Worker=nil then begin Worker:=TWLMaintainer.Create(60000,DataRoot);Worker.Start;end;
  finally LeaveCriticalSection(WorkerLock);end;
end;
procedure StopMaintenance;
var Previous:TWLMaintainer;
begin
  EnterCriticalSection(WorkerLock);
  try Previous:=Worker;Worker:=nil;finally LeaveCriticalSection(WorkerLock);end;
  Previous.Free;
end;
{$ENDIF}
procedure WakeMaintenance;
begin
  EnterCriticalSection(WorkerLock);
  try if Worker<>nil then RTLEventSetEvent(Worker.FWake);
  finally LeaveCriticalSection(WorkerLock);end;
end;

procedure RegisterMaintenanceDb(Db:TWLDb);
var Rows:TWLRows;
begin
  EnterCriticalSection(WorkerLock);
  try
    if (Worker=nil) or (Db=nil) then Exit;
    try
      Rows:=Db.Query('SELECT type FROM sqlite_master WHERE name=''users'';');
      if (Length(Rows)=1) and ((Rows[0][0]='table') or (Rows[0][0]='view')) then Worker.AddPath(Db.Path);
    except { Unsupported stores do not break a request. } end;
  finally LeaveCriticalSection(WorkerLock);end;
end;
initialization InitCriticalSection(WorkerLock);
finalization StopMaintenance;DoneCriticalSection(WorkerLock);
end.
