unit wlchhist;
{$mode objfpc}{$H+}{$CODEPAGE UTF8}
interface
uses wldb,fpjson;

procedure RecordListChange(Db:TWLDb;const UserId,BoardId,ListId,LaneId,BatchId,DeletedAt:string;
  Restored:Boolean);
function CommitListRestore(Db:TWLDb;const UserId,BoardId,ListId,LaneId,BatchId,DeletedAt,
  SourceId,Guard,Mutation,Verify:string):Boolean;
procedure RecordAttachmentRemoval(Db:TWLDb;const UserId,BoardId,LaneId,ListId,CardId,AttachmentId,Name,BatchId,DeletedAt:string);
// One row of WeKan's changeHistory with its own content (a rule's snapshots,
// say): ChangeType added, edited, removed or restored, Previous and Next its
// previousContent and newContent; RestoredFromId and RestoredByUserId for a
// restore. Appended to the board's hash chain as every row is. True when written.
function RecordHistoryRow(Db:TWLDb;const UserId,BoardId,EntityType,EntityId,Group,ChangeType:string;
  Previous,Next:TJSONData;const RestoredFromId:string='';const RestoredByUserId:string='';const CardId:string='';
  const MutationGuard:string='1';const MutationSql:string='';const ListId:string='';const LaneId:string='';
  Checkpoint:Boolean=False; const Origin:string='';const AfterHistorySql:string=''):Boolean;
function RecordScrumReplayCheckpoint(Db:TWLDb; const UserId,Direction,OperationId,MutationSql:string; Source:TJSONObject):Boolean;
function RecordScrumTransferHistory(Db:TWLDb; const UserId,BoardId,MutationGuard,MutationSql:string;
  Previous,Next:TJSONObject; const BatchId:string=''):Boolean;
function RecordScrumCloseHistory(Db:TWLDb; const UserId,BoardId,SprintId,BatchId:string;
  Before,After:TJSONObject; CardBefore,CardAfter:TJSONArray; const RestoredFromId:string=''; const MutationSql:string=''; const VerifySql:string=''):Boolean;
procedure StripScrumPlanningRuntime(Doc:TJSONObject);
function RecordScrumPlanningHistory(Db:TWLDb; const UserId,BoardId,Kind,Id:string; Before,After:TJSONObject; const RestoredFromId:string=''; const MutationSql:string=''; const VerifySql:string=''):Boolean;
function RecordScrumMetadataHistory(Db:TWLDb; const UserId,BoardId,Kind,Id:string; Before,After:TJSONObject; const RestoredFromId:string=''; const MutationSql:string=''; const VerifySql:string=''):Boolean;


procedure RecordCardRemoval(Db:TWLDb;const UserId,BoardId,ListId,LaneId,CardId,Title:string);
procedure RecordCardCompletionHistory(Db:TWLDb;const UserId,BoardId,CardId:string;Old,Done:Boolean);
procedure RecordContainerArchiveBatch(Db:TWLDb;const UserId,BoardId,Entity,EntityId:string;Archive:Boolean;const Lists,Cards:TWLRows);
procedure RecordArchiveHistory(Db:TWLDb;const UserId,BoardId,EntityType,EntityId:string;Archived:Boolean);
procedure RecordCardBooleanHistory(Db:TWLDb;const UserId,BoardId,CardId,Field:string;Old,Done:Boolean);
// The default SQLite REAL-to-text conversion rounds before the snapshot is built.
const HistoryRecurrenceSql = 'COALESCE(json_extract(extra_json,''$.recurrenceInterval''),''none'')';
const HistorySpentTimeSql = 'CASE WHEN spentTime IS NOT NULL THEN printf(''%!.26g'', spentTime) ELSE '''' END';

function CardHistoryDateField(const Field: string): Boolean;
function CardHistoryDateValue(const Field, Value: string): TJSONObject;
function VotingDeadlineMillis(Value:TJSONData; out Millis:Int64):Boolean;
function HistoryDateMillis(Value: TJSONData; out Millis: Int64): Boolean;

function ListWipHistorySnapshot(Db:TWLDb;const BoardId,ListId:string):TJSONObject;

implementation
uses wlcrypt, SysUtils,Math,DateUtils,jsonparser,wlchhash,wlsjson,wlferr;

function ListWipHistorySnapshot(Db:TWLDb;const BoardId,ListId:string):TJSONObject;
var Rows:TWLRows;
begin
  Result:=nil;
  Rows:=Db.Query('SELECT printf(''%!.26g'',COALESCE(wip_value,1)),COALESCE(wip_enabled,0),COALESCE(wip_soft,0) FROM lists WHERE id='+
    QuotedStr(ListId)+' AND boardId='+QuotedStr(BoardId)+' AND deletedAt IS NULL;');
  if Length(Rows)<>1 then Exit;
  Result:=TJSONObject.Create(['field','wipLimit','value',TJSONObject.Create([
    'value',GetJSON(Rows[0][0]),'enabled',Rows[0][1]='1','soft',Rows[0][2]='1'])]);
end;

function HistoryDateMillis(Value: TJSONData; out Millis: Int64): Boolean;
const TimeClip = 8640000000000000;
var Number: Double;
begin
  Result := False;
  if (Value = nil) or (Value.JSONType <> jtNumber) then Exit;
  Number := Value.AsFloat;
  if IsNan(Number) or IsInfinite(Number) or (Abs(Number) > TimeClip) then Exit;
  Millis := Trunc(Number);
  Result := Number = Millis;
end;

function VotingDeadlineMillis(Value:TJSONData; out Millis:Int64):Boolean;
var Stamp:TDateTime;
begin
  if Value is TJSONObject then
  begin
    Value:=TJSONObject(Value).Find('$date');
    if Value is TJSONObject then
    begin
      Value:=TJSONObject(Value).Find('$numberLong');
      Exit((Value is TJSONString) and TryStrToInt64(Value.AsString,Millis));
    end;
  end;
  if Value is TJSONString then
  begin
    if not TryISO8601ToDate(Value.AsString,Stamp,True) then Exit(False);
    Millis:=DateTimeToUnix(Stamp,True)*1000+MilliSecondOf(Stamp);
    Exit(True);
  end;
  Result:=HistoryDateMillis(Value,Millis);
end;

function CardHistoryDateField(const Field: string): Boolean;
begin
  Result := (Field = 'receivedAt') or (Field = 'startAt') or (Field = 'dueAt') or (Field = 'endAt') or (Field = 'dueComplete') or (Field = 'isOvertime') or (Field = 'spentTime') or (Field = 'recurrenceInterval');
end;

function CardHistoryDateValue(const Field, Value: string): TJSONObject;
var At: TDateTime; Ms: Int64; Number: Double; NumberFormat: TFormatSettings;
begin
  if (Field = 'dueComplete') or (Field = 'isOvertime') or (Field = 'showListOnMinicard') then Exit(TJSONObject.Create(['field', Field, 'value', Value = '1']));
  Result := TJSONObject.Create(['field', Field]);
  if Field = 'recurrenceInterval' then begin Result.Add('value',Value); Exit; end;
  if Field = 'spentTime' then
  begin
    NumberFormat := DefaultFormatSettings;
    NumberFormat.DecimalSeparator := '.';
    NumberFormat.ThousandSeparator := #0;
    if TryStrToFloat(Value, Number, NumberFormat) then Result.Add('value', Number)
    else Result.Add('value', TJSONNull.Create);
    Exit;
  end;
  if TryStrToInt64(Value, Ms) or TryISO8601ToDate(Value, At, True) then
  begin
    if not TryStrToInt64(Value, Ms) then Ms := DateTimeToUnix(At, True) * 1000 + MilliSecondOf(At);
    Result.Add('value', Ms);
    Result.Add('isDate', True);
  end
  else Result.Add('value', TJSONNull.Create);
end;

function Milliseconds(const Text:string):Int64;
var Date:TDateTime;Stamp,Epoch:TTimeStamp;
begin
  if not TryISO8601ToDate(Text,Date,True) then raise Exception.Create('Invalid history date');
  Stamp:=DateTimeToTimeStamp(Date);Epoch:=DateTimeToTimeStamp(EncodeDate(1970,1,1));
  Result:=Int64(Stamp.Date-Epoch.Date)*86400000+Stamp.Time;
end;

// Encode Scrum snapshot dates with the BSON types used by the History hash.
procedure EncodeHistoryContentDates(Value:TJSONData; Hints:TJSONData);
var I:Integer; Name:string; Child,ChildHints:TJSONData; Parsed:TDateTime;
begin
  if Value is TJSONObject then
    for I:=0 to Value.Count-1 do
    begin
      Name:=TJSONObject(Value).Names[I];
      Child:=Value.Items[I];
      if ScrumHistoryDateField(Name) and (Child is TJSONString) and
         TryISO8601ToDate(Child.AsString,Parsed,True) then
      begin
        TJSONObject(Value).Items[I]:=TJSONInt64Number.Create(Milliseconds(Child.AsString));
        TJSONObject(Hints).Add(Name,'date');
      end
      else if Child.JSONType in [jtArray,jtObject] then
      begin
        if Child is TJSONArray then ChildHints:=TJSONArray.Create else ChildHints:=TJSONObject.Create;
        TJSONObject(Hints).Add(Name,ChildHints);
        EncodeHistoryContentDates(Child,ChildHints);
      end;
    end
  else if Value is TJSONArray then
    for I:=0 to Value.Count-1 do
    begin
      Child:=Value.Items[I];
      if Child is TJSONArray then ChildHints:=TJSONArray.Create else ChildHints:=TJSONObject.Create;
      TJSONArray(Hints).Add(ChildHints);
      EncodeHistoryContentDates(Child,ChildHints);
    end;
end;

procedure RecordLifecycleChange(Db:TWLDb;const UserId,BoardId,ListId,LaneId,BatchId,DeletedAt,
  EntityType,EntityId,CardId,Name:string;Restored:Boolean;const OwnGroup:string='';const OwnChange:string='';
  OwnPrevious:TJSONData=nil;OwnNext:TJSONData=nil;const RestoredFromId:string='';const RestoredByUserId:string='';
  Written:PBoolean=nil;const MutationGuard:string='1';const MutationSql:string='';
  const FixedId:string='';Checkpoint:Boolean=False;const Origin:string='';const AfterHistorySql:string=''; Parts:TJSONArray=nil);
const GateCollections:array[0..1] of string=('historyWriterGates','historyChainHeads');
  Schema='CREATE TABLE IF NOT EXISTS _wl_change_history('+
  'id TEXT PRIMARY KEY,boardId TEXT NOT NULL,userId TEXT NOT NULL,integrityHash TEXT NOT NULL,'+
  'document TEXT NOT NULL CHECK(json_valid(document))); '+
  'CREATE INDEX IF NOT EXISTS _wl_change_board ON _wl_change_history(boardId);';
  VersionOne='json_type(_ferretdb_sjson,''$.version'') IN (''integer'',''real'')'+
    ' AND json_extract(_ferretdb_sjson,''$.version'')=1';
  MigrationId='json_extract(_ferretdb_sjson,''$.migrationId'')';
  HeadHash='json_extract(_ferretdb_sjson,''$.hash'')';
var Row,BeforeState,AfterState,DateState,Hints,ContentHints:TJSONObject;Rows,Place:TWLRows;
  BoardSql,UserSql,Lookup,LookupSource,Previous,Stamp,Id,ChangeType,DateKey,Hash,Doc,Sql,
    TableName,TableSql,Gate,GateTable,Guard,BoardScope,RedoSql,InsertSql,Inserted,HeadTable,HeadScope,HeadWrite,HeadValue,GateScope,AlreadyRecorded:string;
  Attempt,PartIndex:Integer;Shared,Coordinated:Boolean;
  Author,AuthorId,AuthorHash,AuthorQuery:string;
  AuthorRow:TJSONObject;

  procedure AppendInsert(const RowId,Writer,Digest,Document:string);
  var CheckRow:string;
  begin
    if Shared then
      InsertSql:=InsertSql+'INSERT INTO '+TableSql+'(_ferretdb_sjson) VALUES(CASE WHEN wl_storage('+QuotedStr(TableName)+
        ')=''blob'' THEN jsonb('+Document+') ELSE '+Document+' END); '
    else
      InsertSql:=InsertSql+'INSERT INTO _wl_change_history VALUES('+QuotedStr(RowId)+','+BoardSql+','+QuotedStr(Writer)+','+QuotedStr(Digest)+','+Document+'); ';
    if Shared then
      CheckRow:='SELECT 1 FROM '+TableSql+' WHERE json_extract(_ferretdb_sjson,''$._id'')='+QuotedStr(RowId)+
        ' AND json(_ferretdb_sjson)=json('+Document+')'
    else
      CheckRow:='SELECT 1 FROM _wl_change_history WHERE id='+QuotedStr(RowId)+' AND document='+Document;
    InsertSql:=InsertSql+LineEnding+
      'SELECT CASE WHEN changes()=1 THEN 1 ELSE json(''History insert failed'') END; '+LineEnding;
    if Inserted<>'' then Inserted:=Inserted+' AND ';
    Inserted:=Inserted+'EXISTS('+CheckRow+')';
  end;

  function Ident(const Name:string):string;
  begin Result:='"'+StringReplace(Name,'"','""',[rfReplaceAll])+'"';end;
  function CollectionTable(const Name:string):TWLRows;
  begin
    Result:=Db.Query('SELECT table_name FROM _ferretdb_collections WHERE name='+QuotedStr(Name)+';');
  end;
  procedure RecoverLegacyLease(const GateName:string);
  var LeaseRows,WriterRows:TWLRows;WriterRow:TWLRow;LeaseName,LeaseTable,GateIdentity,Grace,UuidPattern:string;GraceMs:Int64;
    procedure RetireWriter(const WriterId:string;Joined:Boolean);
    var WriterToken,WriterGateScope,LeaseIdentity,Registry,RecoverySql,Replacement,Claim,ClaimSql,
      FenceSql,FenceDoc,HistoryIdentity,GateWrite:string;Tombstone:TJSONObject;
    begin
      WriterToken:=QuotedStr(WriterId);
      WriterGateScope:=GateIdentity+' AND (SELECT count(*) FROM json_each(_ferretdb_sjson,''$.writers'') WHERE value='+
        WriterToken+')='+IntToStr(Ord(Joined));
      LeaseIdentity:='json_extract(_ferretdb_sjson,''$._id'')='+WriterToken+
        ' AND json_extract(_ferretdb_sjson,''$.boardId'')='+BoardSql+
        ' AND json_extract(_ferretdb_sjson,''$.$s.p._id.t'')=''string'''+
        ' AND json_extract(_ferretdb_sjson,''$.$s.p.boardId.t'')=''string'''+
        ' AND '+VersionOne+' AND (json_type(_ferretdb_sjson,''$.pending'')=''null'' OR '+
        '(json_extract(_ferretdb_sjson,''$.$s.p.pending.t'')=''string'' AND '+
        'length(json_extract(_ferretdb_sjson,''$.pending'')) BETWEEN 1 AND 128))'+
        ' AND json_extract(_ferretdb_sjson,''$.$s.p.state.t'')=''string'''+
        ' AND json_extract(_ferretdb_sjson,''$.$s.p.expiresAt.t'')=''date'''+
        ' AND json_type(_ferretdb_sjson,''$.expiresAt'')=''integer'''+
        ' AND (json_extract(_ferretdb_sjson,''$.state'')=''fenced'' OR '+
        '(json_extract(_ferretdb_sjson,''$.state'')=''active'' AND '+
        'json_extract(_ferretdb_sjson,''$.expiresAt'')<=unixepoch(''subsec'')*1000-'+IntToStr(GraceMs)+'))'+
        ' AND (SELECT count(*) FROM json_each(_ferretdb_sjson))=7';
      LeaseRows:=Db.Query('SELECT coalesce(json_extract(_ferretdb_sjson,''$.pending''),'''') FROM '+LeaseTable+
        ' WHERE '+LeaseIdentity+';');
      if Length(LeaseRows)<>1 then Exit;
      Claim:=LeaseRows[0][0];FenceSql:='';
      if Pos(#0,Claim)>0 then Exit;
      if Claim='' then LeaseIdentity:=LeaseIdentity+' AND json_type(_ferretdb_sjson,''$.pending'')=''null'''
      else
      begin
        ClaimSql:=QuotedStr(Claim);
        LeaseIdentity:=LeaseIdentity+' AND json_extract(_ferretdb_sjson,''$.pending'')='+ClaimSql;
        HistoryIdentity:='json_extract(_ferretdb_sjson,''$._id'')='+ClaimSql+
          ' AND json_extract(_ferretdb_sjson,''$.$s.p._id.t'')=''string''';
        Tombstone:=TJSONObject.Create(['_id',Claim,'boardId','#history-writer-fence','fencedWriter',WriterId]);
        try FenceDoc:=QuotedStr(TypedDocument(Tombstone.AsJSON,'','{}'));finally Tombstone.Free;end;
        FenceSql:='INSERT INTO '+TableSql+'(_ferretdb_sjson) SELECT CASE WHEN wl_storage('+QuotedStr(TableName)+
          ')=''blob'' THEN jsonb('+FenceDoc+') ELSE '+FenceDoc+' END WHERE NOT EXISTS(SELECT 1 FROM '+
          TableSql+' WHERE '+HistoryIdentity+'); SELECT CASE WHEN (SELECT count(*) FROM '+TableSql+
          ' WHERE '+HistoryIdentity+')=1 THEN 1 ELSE json(''Legacy row fence failed'') END; ';
      end;
      Registry:='(SELECT count(*) FROM _ferretdb_collections WHERE name=''historyWriterLeases'' AND table_name='+
        QuotedStr(LeaseName)+')=1';
      Replacement:='wl_sjson(json_remove(wl_plain(json(_ferretdb_sjson)),''$.writers[''||'+
        '(SELECT key FROM json_each(_ferretdb_sjson,''$.writers'') WHERE value='+WriterToken+')||'']''),'+
        'json(_ferretdb_sjson),''{}'')';
      GateWrite:='';
      if Joined then
        GateWrite:='UPDATE '+Ident(GateName)+' SET _ferretdb_sjson=CASE WHEN wl_storage('+QuotedStr(GateName)+
          ')=''blob'' THEN jsonb('+Replacement+') ELSE '+Replacement+' END WHERE '+WriterGateScope+
          '; SELECT CASE WHEN changes()=1 THEN 1 ELSE json(''Legacy gate changed'') END; ';
      // Fence the checked claim before retiring the lease and removing the gate
      // token. A late insert cannot reuse the claimed ID after this commits.
      RecoverySql:='BEGIN IMMEDIATE; SELECT CASE WHEN '+Guard+' AND '+Registry+' AND (SELECT count(*) FROM '+
        Ident(GateName)+' WHERE '+WriterGateScope+')=1 AND (SELECT count(*) FROM '+LeaseTable+' WHERE '+LeaseIdentity+
        ')=1 THEN 1 ELSE json(''Legacy lease is not recoverable'') END; '+FenceSql+
        'DELETE FROM '+LeaseTable+' WHERE '+LeaseIdentity+
        '; SELECT CASE WHEN changes()=1 THEN 1 ELSE json(''Legacy lease changed'') END; '+GateWrite+'COMMIT;';
      if not Db.Exec(RecoverySql) then Db.Exec('ROLLBACK;');
    end;
  begin
    Grace:=GetEnvironmentVariable('HISTORY_WRITER_LEASE_MS');
    if Grace='' then Grace:='30000';
    if not TryStrToInt64(Grace,GraceMs) or (GraceMs<1000) or (GraceMs>600000) then Exit;
    LeaseRows:=CollectionTable('historyWriterLeases');
    if Length(LeaseRows)<>1 then Exit;
    LeaseName:=LeaseRows[0][0];LeaseTable:=Ident(LeaseName);
    UuidPattern:=QuotedStr(StringReplace('xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx','x','[0-9a-f]',[rfReplaceAll]));
    GateIdentity:='json_extract(_ferretdb_sjson,''$._id'')='+QuotedStr(HistoryBoardKey('history-writer-gate',BoardId))+
      ' AND json_extract(_ferretdb_sjson,''$.boardId'')='+BoardSql+
      ' AND json_extract(_ferretdb_sjson,''$.$s.p._id.t'')=''string'''+
      ' AND json_extract(_ferretdb_sjson,''$.$s.p.boardId.t'')=''string'''+
      ' AND '+VersionOne+' AND json_extract(_ferretdb_sjson,''$.$s.p.mode.t'')=''string'''+
      ' AND ((json_extract(_ferretdb_sjson,''$.mode'')=''legacy'' AND json_type(_ferretdb_sjson,''$.migrationId'')=''null'') OR '+
      '(json_extract(_ferretdb_sjson,''$.mode'')=''draining'' AND json_extract(_ferretdb_sjson,''$.$s.p.migrationId.t'')=''string'''+
      ' AND '+MigrationId+' GLOB '+UuidPattern+'))'+
      ' AND json_type(_ferretdb_sjson,''$.writers'')=''array'' AND json_array_length(_ferretdb_sjson,''$.writers'') BETWEEN 0 AND 1000'+
      ' AND NOT EXISTS(SELECT 1 FROM json_each(_ferretdb_sjson,''$.writers'') WHERE type<>''text'' OR value NOT GLOB '+
      UuidPattern+
      ' OR COALESCE(json_extract(_ferretdb_sjson,''$.$s.p.writers.i[''||key||''].t''),'''')<>''string'')'+
      ' AND (SELECT count(DISTINCT value) FROM json_each(_ferretdb_sjson,''$.writers''))=json_array_length(_ferretdb_sjson,''$.writers'')'+
      ' AND (SELECT count(*) FROM json_each(_ferretdb_sjson))=7';
    WriterRows:=Db.Query('SELECT w.value FROM '+Ident(GateName)+
      ' CROSS JOIN json_each(_ferretdb_sjson,''$.writers'') w WHERE '+GateIdentity+';');
    for WriterRow in WriterRows do RetireWriter(WriterRow[0],True);
    if Length(Db.Query('SELECT 1 FROM '+Ident(GateName)+' WHERE '+GateIdentity+';'))<>1 then Exit;
    WriterRows:=Db.Query('SELECT json_extract(lease._ferretdb_sjson,''$._id'') FROM '+LeaseTable+' lease'+
      ' WHERE json_extract(lease._ferretdb_sjson,''$.boardId'')='+BoardSql+
      ' AND json_extract(lease._ferretdb_sjson,''$._id'') GLOB '+UuidPattern+
      ' AND NOT EXISTS(SELECT 1 FROM '+Ident(GateName)+' g CROSS JOIN json_each(g._ferretdb_sjson,''$.writers'') w'+
      ' WHERE json_extract(g._ferretdb_sjson,''$._id'')='+QuotedStr(HistoryBoardKey('history-writer-gate',BoardId))+
      ' AND w.value=json_extract(lease._ferretdb_sjson,''$._id'')) LIMIT 1000;');
    for WriterRow in WriterRows do RetireWriter(WriterRow[0],False);
  end;

  procedure RecoverPending(const IdentityScope:string);
  var PendingRows:TWLRows;Pending:TJSONObject;Head,PendingDoc,PendingId,PendingHash,
    RowHash,OldHash,RowIdentity,Match,Replacement,RecoverySql,Encoded,HeadMatch,ExpectedRowHash,ExpectedPendingHash:string;
    function ValidHash(const Value:string):Boolean;
    var C:Char;
    begin
      if Length(Value)<>64 then Exit(False);
      for C in Value do if not (C in ['0'..'9','a'..'f']) then Exit(False);
      Result:=True;
    end;
  begin
    PendingRows:=Db.Query('SELECT json(_ferretdb_sjson),json_set(json_extract(_ferretdb_sjson,''$.pending''),'+
      '''$.$s'',json_extract(_ferretdb_sjson,''$.$s.p.pending.$s'')),coalesce('+HeadHash+',''''),'+
      'json_extract(_ferretdb_sjson,''$.pendingHash'') FROM '+Ident(HeadTable)+' WHERE '+IdentityScope+
      ' AND json_type(_ferretdb_sjson,''$.pending'')=''object'''+
      ' AND json_type(_ferretdb_sjson,''$.hash'') IN (''null'',''text'')'+
      ' AND json_type(_ferretdb_sjson,''$.pending.previousHash'')=json_type(_ferretdb_sjson,''$.hash'')'+
      ' AND json_extract(_ferretdb_sjson,''$.$s.p.pending.$s.p.createdAt.t'')=''date'''+
      ' AND (SELECT count(*) FROM json_each(_ferretdb_sjson))=7;');
    if Length(PendingRows)<>1 then Exit;
    Head:=PendingRows[0][0];PendingDoc:=PendingRows[0][1];
    OldHash:=PendingRows[0][2];PendingHash:=PendingRows[0][3];
    if (Length(PendingDoc)>1024*1024) or not ValidHash(PendingHash) or
      ((OldHash<>'') and not ValidHash(OldHash)) then Exit;
    Pending:=nil;
    try
      try
        Pending:=ExactObject(PendingDoc);
        PendingId:=Pending.Get('_id','');RowHash:=Pending.Get('integrityHash','');
        if (PendingId='') or (Pos(#0,PendingId)>0) or (Pending.Get('boardId','')<>BoardId) or
          not ValidHash(RowHash) or (Pending.Get('previousHash','')<>OldHash) then Exit;
        ReservationHashes(PendingDoc,ExpectedRowHash,ExpectedPendingHash,RowHash,PendingHash);
        if (ExpectedRowHash<>RowHash) or (ExpectedPendingHash<>PendingHash) then Exit;
      except Exit;end;
    finally Pending.Free;end;
    RowIdentity:='json_extract(_ferretdb_sjson,''$._id'')='+QuotedStr(PendingId);
    Encoded:=QuotedStr(PendingDoc);
    Match:=RowIdentity+
      ' AND json_remove(_ferretdb_sjson,''$.$s'')=json_remove('+Encoded+',''$.$s'')'+
      ' AND json_extract(_ferretdb_sjson,''$.$s'')=json_extract('+Encoded+',''$.$s'')';
    // Preserve the reserved data and SJSON metadata, including explicit nulls.
    Replacement:='wl_sjson(json_set(wl_plain(json(_ferretdb_sjson)),''$.hash'','+QuotedStr(RowHash)+
      ',''$.pending'',NULL,''$.pendingHash'',NULL),json(_ferretdb_sjson),''{}'')';
    HeadMatch:=IdentityScope+' AND json(_ferretdb_sjson)='+QuotedStr(Head);
    RecoverySql:='BEGIN IMMEDIATE; SELECT CASE WHEN '+Guard+' AND (SELECT count(*) FROM '+
      Ident(HeadTable)+' WHERE '+HeadMatch+')=1 THEN 1 ELSE json(''History reservation changed'') END; '+
      'INSERT INTO '+TableSql+'(_ferretdb_sjson) SELECT CASE WHEN wl_storage('+QuotedStr(TableName)+
      ')=''blob'' THEN jsonb('+Encoded+') ELSE '+Encoded+' END WHERE NOT EXISTS(SELECT 1 FROM '+
      TableSql+' WHERE '+RowIdentity+'); '+
      'SELECT CASE WHEN (SELECT count(*) FROM '+TableSql+' WHERE '+RowIdentity+')=1 AND '+
      '(SELECT count(*) FROM '+TableSql+' WHERE '+Match+')=1 THEN 1 ELSE json(''History reservation row conflict'') END; '+
      'UPDATE '+Ident(HeadTable)+' SET _ferretdb_sjson=CASE WHEN wl_storage('+QuotedStr(HeadTable)+
      ')=''blob'' THEN jsonb('+Replacement+') ELSE '+Replacement+' END WHERE '+HeadMatch+
      '; SELECT CASE WHEN changes()=1 THEN 1 ELSE json(''History reservation head changed'') END; COMMIT;';
    if not Db.Exec(RecoverySql) then Db.Exec('ROLLBACK;');
  end;

  procedure AppendContent(Prior,Target:TJSONData;const ParentHash:string);
  begin
    // A row with its own content: no list lifecycle in it.
    ChangeType:=OwnChange;
    // A card's own row carries the card and where it is, as WeKan writes
    // every applicable id: the card's, list's and swimlane's History find it.
    Place:=nil;
    if ((EntityType='card') and (CardId='')) or ((EntityType='scrum') and (CardId=EntityId) and (CardId<>'')) then
      Place:=Db.Query('SELECT COALESCE(swimlaneId,''''),COALESCE(listId,'''') FROM cards WHERE id='+
        QuotedStr(EntityId)+' AND boardId='+QuotedStr(BoardId)+';');
    Row:=TJSONObject.Create(['_id',Id,'boardId',BoardId,'swimlaneId',TJSONNull.Create,'listId',TJSONNull.Create,
      'entityType',EntityType,'entityId',EntityId,'group',OwnGroup,'changeType',ChangeType,
      'userId',UserId,'createdAt',Stamp,'undone',False,'superseded',False,'isCheckpoint',Checkpoint]);
    Hints:=TJSONObject.Create(['createdAt','date']);
    try
      Row.Add('cardId',TJSONNull.Create);
      if Length(Place)=1 then
      begin
        Row.Delete('cardId');Row.Add('cardId',EntityId);
        if Place[0][0]<>'' then begin Row.Delete('swimlaneId');Row.Add('swimlaneId',Place[0][0]);end;
        if Place[0][1]<>'' then begin Row.Delete('listId');Row.Add('listId',Place[0][1]);end;
      end
      else if CardId<>'' then
      begin
        Row.Delete('cardId');Row.Add('cardId',CardId);
      end;
      if Length(Place)<>1 then
      begin
        if LaneId<>'' then begin Row.Delete('swimlaneId');Row.Add('swimlaneId',LaneId);end;
        if ListId<>'' then begin Row.Delete('listId');Row.Add('listId',ListId);end;
      end;
      if RestoredFromId='' then Row.Add('restoredFromId',TJSONNull.Create) else Row.Add('restoredFromId',RestoredFromId);
      if RestoredByUserId='' then Row.Add('restoredByUserId',TJSONNull.Create) else Row.Add('restoredByUserId',RestoredByUserId);
      Row.Add('undoneAt',TJSONNull.Create);
      if BatchId='' then Row.Add('batchId',TJSONNull.Create) else Row.Add('batchId',BatchId);
      if ParentHash='' then Row.Add('previousHash',TJSONNull.Create) else Row.Add('previousHash',ParentHash);
      if Prior=nil then Row.Add('previousContent',TJSONNull.Create) else Row.Add('previousContent',Prior.Clone);
      if Target=nil then Row.Add('newContent',TJSONNull.Create) else Row.Add('newContent',Target.Clone);
      if Origin<>'' then Row.Add('source',Origin);
      if (Author<>'') and (Author<>UserId) then
      begin
        AuthorRow:=TJSONObject(Row.Clone);
        try
          AuthorRow.Strings['_id']:=AuthorId;
          AuthorRow.Strings['userId']:=Author;
          AuthorHash:=HistoryRowHash(AuthorRow);
          AuthorRow.Add('integrityHash',AuthorHash);
          AuthorRow.Delete('createdAt');AuthorRow.Add('createdAt',Milliseconds(Stamp));
          AppendInsert(AuthorId,Author,AuthorHash,QuotedStr(TypedDocument(AuthorRow.AsJSON,'',Hints.AsJSON)));
          Row.Delete('previousHash');Row.Add('previousHash',AuthorHash);
        finally AuthorRow.Free;end;
      end;
      Hash:=HistoryRowHash(Row);
      Row.Add('integrityHash',Hash);
      Row.Delete('createdAt');Row.Add('createdAt',Milliseconds(Stamp));
      if EntityType='scrum' then
      begin
        ContentHints:=TJSONObject.Create; Hints.Add('previousContent',ContentHints);
        EncodeHistoryContentDates(Row.Find('previousContent'),ContentHints);
        ContentHints:=TJSONObject.Create; Hints.Add('newContent',ContentHints);
        EncodeHistoryContentDates(Row.Find('newContent'),ContentHints);
      end;

      Doc:=QuotedStr(TypedDocument(Row.AsJSON,'',Hints.AsJSON));
    finally Hints.Free;Row.Free;end;
    AppendInsert(Id,UserId,Hash,Doc);
  end;

begin
  Shared:=Length(Db.Query('SELECT 1 FROM sqlite_master WHERE name=''_ferretdb_collections'';'))<>0;
  BoardSql:=QuotedStr(BoardId);UserSql:=QuotedStr(UserId);Guard:='1';LookupSource:='';Coordinated:=False;AlreadyRecorded:='';
  if Shared then
  begin
    if not EnsureSharedCollection(Db,'changeHistory') then Exit;
    Rows:=CollectionTable('changeHistory');if Length(Rows)<>1 then Exit;
    TableName:=Rows[0][0];TableSql:=Ident(TableName);
    if EntityType='attachment' then
    begin
      AlreadyRecorded:='SELECT 1 FROM '+TableSql+' WHERE json_extract(_ferretdb_sjson,''$.boardId'')='+BoardSql+
        ' AND json_extract(_ferretdb_sjson,''$.entityType'')=''attachment'''+
        ' AND json_extract(_ferretdb_sjson,''$.entityId'')='+QuotedStr(EntityId)+
        ' AND json_extract(_ferretdb_sjson,''$.changeType'')=''removed'''+
        ' AND json_extract(_ferretdb_sjson,''$.batchId'')='+QuotedStr(BatchId);
      if Length(Db.Query(AlreadyRecorded+';'))>0 then Exit;
    end;
    Guard:='(SELECT count(*) FROM _ferretdb_collections WHERE name=''changeHistory'' AND table_name='+
      QuotedStr(TableName)+')=1 AND (SELECT count(*) FROM _ferretdb_collections WHERE table_name='+QuotedStr(TableName)+')=1';
    Rows:=CollectionTable('historyWriterGates');
    if Length(Rows)=1 then
    begin
      GateTable:=Ident(Rows[0][0]);
      GateScope:='json_extract(_ferretdb_sjson,''$._id'')='+QuotedStr(HistoryBoardKey('history-writer-gate',BoardId))+
        ' AND json_extract(_ferretdb_sjson,''$.boardId'')='+BoardSql+
        ' AND '+VersionOne+' AND json_extract(_ferretdb_sjson,''$.mode'')=''coordinated'''+
        ' AND json_type(_ferretdb_sjson,''$.migrationId'')=''text'''+
        ' AND '+MigrationId+' GLOB '+QuotedStr(StringReplace('xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx',
          'x','[0-9a-f]',[rfReplaceAll]))+
        ' AND (SELECT count(*) FROM json_each(_ferretdb_sjson))=7'+
        ' AND json_type(_ferretdb_sjson,''$.writers'')=''array'' AND json_array_length(_ferretdb_sjson,''$.writers'')=0';
      Coordinated:=Length(Db.Query('SELECT 1 FROM '+GateTable+' WHERE '+GateScope+';'))=1;
    end;
    if Coordinated then
    begin
      Guard:=Guard+' AND EXISTS(SELECT 1 FROM _ferretdb_collections WHERE name=''historyWriterGates'' AND table_name='+
        QuotedStr(Rows[0][0])+') AND (SELECT count(*) FROM '+GateTable+' WHERE '+GateScope+')=1';
      Rows:=CollectionTable('historyChainHeads');if Length(Rows)<>1 then Exit;
      HeadTable:=Rows[0][0];
      Guard:=Guard+' AND EXISTS(SELECT 1 FROM _ferretdb_collections WHERE name=''historyChainHeads'' AND table_name='+
        QuotedStr(HeadTable)+')';
      HeadScope:='json_extract(_ferretdb_sjson,''$._id'')='+QuotedStr(HistoryBoardKey('history-chain',BoardId))+
        ' AND json_extract(_ferretdb_sjson,''$.boardId'')='+BoardSql+
        ' AND '+VersionOne+
        ' AND json_extract(_ferretdb_sjson,''$.$s.p._id.t'')=''string'''+
        ' AND json_extract(_ferretdb_sjson,''$.$s.p.boardId.t'')=''string''';
      RecoverPending(HeadScope);
      HeadScope:=HeadScope+' AND json_type(_ferretdb_sjson,''$.pending'')=''null'' AND json_type(_ferretdb_sjson,''$.pendingHash'')=''null'''+
        ' AND (json_type(_ferretdb_sjson,''$.hash'')=''null'' OR '+
        '(json_type(_ferretdb_sjson,''$.hash'')=''text'' AND length('+HeadHash+')=64'+
        ' AND '+HeadHash+' NOT GLOB ''*[^0-9a-f]*''))'+
        ' AND (SELECT count(*) FROM json_each(_ferretdb_sjson))=7';
      Lookup:='SELECT CASE WHEN (SELECT count(*) FROM '+Ident(HeadTable)+' WHERE '+HeadScope+
        ')=1 THEN (SELECT coalesce(json_extract(_ferretdb_sjson,''$.hash''),'''') FROM '+Ident(HeadTable)+
        ' WHERE '+HeadScope+') ELSE ''invalid head'' END';
    end else
    for Gate in GateCollections do
    begin
      Rows:=CollectionTable(Gate);
      if Length(Rows)=0 then
        Guard:=Guard+' AND NOT EXISTS(SELECT 1 FROM _ferretdb_collections WHERE name='+QuotedStr(Gate)+')'
      else if Length(Rows)=1 then
      begin
        GateTable:=Rows[0][0];
        Guard:=Guard+' AND EXISTS(SELECT 1 FROM _ferretdb_collections WHERE name='+QuotedStr(Gate)+
          ' AND table_name='+QuotedStr(GateTable)+')';
        GateScope:='json_extract(_ferretdb_sjson,''$.boardId'')='+BoardSql;
        if Gate='historyWriterGates' then
        begin
          RecoverLegacyLease(GateTable);
          // The complete append uses one SQLite writer transaction. An idle
          // gate cannot acquire a writer or start migration inside it.
          Guard:=Guard+' AND ((SELECT count(*) FROM '+Ident(GateTable)+' WHERE '+GateScope+')=0 OR '+
            '((SELECT count(*) FROM '+Ident(GateTable)+' WHERE '+GateScope+')=1 AND EXISTS(SELECT 1 FROM '+
            Ident(GateTable)+' WHERE '+GateScope+
            ' AND json_extract(_ferretdb_sjson,''$._id'')='+QuotedStr(HistoryBoardKey('history-writer-gate',BoardId))+
            ' AND json_extract(_ferretdb_sjson,''$.$s.p._id.t'')=''string'''+
            ' AND json_extract(_ferretdb_sjson,''$.$s.p.boardId.t'')=''string'''+
            ' AND '+VersionOne+' AND json_extract(_ferretdb_sjson,''$.mode'')=''legacy'''+
            ' AND json_extract(_ferretdb_sjson,''$.$s.p.mode.t'')=''string'''+
            ' AND json_type(_ferretdb_sjson,''$.migrationId'')=''null'''+
            ' AND json_type(_ferretdb_sjson,''$.writers'')=''array'' AND json_array_length(_ferretdb_sjson,''$.writers'')=0'+
            ' AND (SELECT count(*) FROM json_each(_ferretdb_sjson))=7)))';
        end
        else Guard:=Guard+' AND NOT EXISTS(SELECT 1 FROM '+Ident(GateTable)+' WHERE '+GateScope+')';
      end else Exit;
    end;
    BoardScope:='json_extract(_ferretdb_sjson,''$.boardId'')='+BoardSql+
      ' AND json_extract(_ferretdb_sjson,''$.$s.p.boardId.t'')=''string''';
    if not Coordinated then
    begin
      LookupSource:='WITH hashed(hash,previous) AS (SELECT json_extract(_ferretdb_sjson,''$.integrityHash''),'+
        'json_extract(_ferretdb_sjson,''$.previousHash'') FROM '+TableSql+' WHERE '+BoardScope+
        ' AND json_type(_ferretdb_sjson,''$.integrityHash'')=''text'' AND json_extract(_ferretdb_sjson,''$.integrityHash'')<>''''), '+
        'tips AS (SELECT hash FROM hashed AS row WHERE NOT EXISTS(SELECT 1 FROM hashed WHERE previous=row.hash)) ';
      Lookup:='SELECT CASE WHEN (SELECT count(*) FROM hashed)=0 THEN '''' '+
        'WHEN (SELECT count(*) FROM tips)=1 THEN (SELECT hash FROM tips) ELSE ''invalid tip'' END';
    end;
    RedoSql:='UPDATE '+TableSql+' SET _ferretdb_sjson=CASE WHEN wl_storage('+QuotedStr(TableName)+
      ')=''blob'' THEN jsonb(json_set(_ferretdb_sjson,''$.superseded'',json(''true''))) '+
      'ELSE json_set(_ferretdb_sjson,''$.superseded'',json(''true'')) END WHERE '+BoardScope+
      ' AND json_extract(_ferretdb_sjson,''$.userId'')='+UserSql+
      ' AND json_extract(_ferretdb_sjson,''$.$s.p.userId.t'')=''string'''+
      ' AND json_type(_ferretdb_sjson,''$.undone'')=''true'''+
      ' AND json_type(_ferretdb_sjson,''$.superseded'')=''false''; ';
  end else
  begin
    if not Db.Exec(Schema) then Exit;
    Lookup:='SELECT coalesce((SELECT integrityHash FROM _wl_change_history WHERE boardId='+BoardSql+
      ' ORDER BY rowid DESC LIMIT 1),'''')';
    RedoSql:='UPDATE _wl_change_history SET document=json_set(document,''$.superseded'',json(''true''))'+
      ' WHERE boardId='+BoardSql+' AND userId='+UserSql+' AND json_type(document,''$.undone'')=''true'''+
      ' AND json_type(document,''$.superseded'')=''false''; ';
  end;
  if AlreadyRecorded<>'' then Guard:=Guard+' AND NOT EXISTS('+AlreadyRecorded+')';
  // Attribute a restore to both users and pin the source author during the write.
  Author:='';
  if (OwnChange='restored') and (RestoredFromId<>'') and (RestoredByUserId=UserId)
    and not Checkpoint and (EntityType<>'scrum') then
  begin
    if Shared then
      AuthorQuery:='SELECT json_extract(_ferretdb_sjson,''$.userId'') FROM '+TableSql+
        ' WHERE '+BoardScope+' AND json_extract(_ferretdb_sjson,''$._id'')='+QuotedStr(RestoredFromId)+
        ' AND json_extract(_ferretdb_sjson,''$.$s.p.userId.t'')=''string'''
    else
      AuthorQuery:='SELECT userId FROM _wl_change_history WHERE boardId='+BoardSql+' AND id='+QuotedStr(RestoredFromId);
    Rows:=Db.Query(AuthorQuery+';');
    if Length(Rows)<>1 then Exit;
    Author:=Rows[0][0];
    Guard:=Guard+' AND ('+AuthorQuery+')='+QuotedStr(Author);
  end;
  Rows:=Db.Query('SELECT lower(hex(randomblob(12))),lower(hex(randomblob(12)));');
  if Length(Rows)<>1 then Exit;
  AuthorId:=Rows[0][1];
  if FixedId<>'' then Id:=FixedId else Id:=Rows[0][0];
  for Attempt:=1 to 5 do
  begin
    if (AlreadyRecorded<>'') and (Length(Db.Query(AlreadyRecorded+';'))>0) then Exit;
    Rows:=Db.Query(LookupSource+Lookup+';');
    if Length(Rows)<>1 then Exit;
    InsertSql:='';Inserted:='';
    Previous:=Rows[0][0];
    if (Previous<>'') and (Length(Previous)<>64) then Exit;
    Stamp:=FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"',LocalTimeToUniversal(Now));
    if (EntityType='attachment') and (OwnGroup='') then Stamp:=DeletedAt;
    ChangeType:='removed';DateKey:='newContent';
    if Restored then begin ChangeType:='added';DateKey:='previousContent';end;
    if OwnGroup<>'' then
    begin
      if Parts=nil then AppendContent(OwnPrevious,OwnNext,Previous)
      else
      begin
        // Every part follows the previous part, but the board head moves
        // only once, from the original tip to the last part.
        for PartIndex:=0 to Parts.Count-1 do
        begin
          if PartIndex=0 then Hash:=Previous
          else
          begin
            Rows:=Db.Query('SELECT lower(hex(randomblob(12)));');
            if Length(Rows)<>1 then Exit;
            Id:=Rows[0][0];
          end;
          AppendContent(Parts.Objects[PartIndex].Find('before'),Parts.Objects[PartIndex].Find('after'),Hash);
        end;
      end;
    end
    else
    begin
    Row:=TJSONObject.Create(['_id',Id,'boardId',BoardId,'swimlaneId',LaneId,'listId',ListId,
      'entityType',EntityType,'entityId',EntityId,'group','lifecycle','changeType',ChangeType,
      'userId',UserId,'createdAt',Stamp,'undone',False,'superseded',False,'isCheckpoint',False]);
    Hints:=TJSONObject.Create(['createdAt','date']);
    try
      if CardId='' then Row.Add('cardId',TJSONNull.Create) else Row.Add('cardId',CardId);
      if (EntityType='attachment') and (ListId='') then begin Row.Delete('listId');Row.Add('listId',TJSONNull.Create);end;
      if (EntityType='attachment') and (LaneId='') then begin Row.Delete('swimlaneId');Row.Add('swimlaneId',TJSONNull.Create);end;
      if RestoredFromId='' then Row.Add('restoredFromId',TJSONNull.Create) else Row.Add('restoredFromId',RestoredFromId);
      if RestoredByUserId='' then Row.Add('restoredByUserId',TJSONNull.Create) else Row.Add('restoredByUserId',RestoredByUserId);
      Row.Add('undoneAt',TJSONNull.Create);
      if BatchId='' then Row.Add('batchId',TJSONNull.Create) else Row.Add('batchId',BatchId);
      if Previous='' then Row.Add('previousHash',TJSONNull.Create) else Row.Add('previousHash',Previous);
      BeforeState:=TJSONObject.Create(['deleted',Restored]);Row.Add('previousContent',BeforeState);
      DateState:=nil;
      if EntityType='attachment' then
      begin
        BeforeState.Add('name',Name);
        Row.Add('newContent',TJSONNull.Create);
      end
      else
      begin
        AfterState:=TJSONObject.Create(['deleted',not Restored]);Row.Add('newContent',AfterState);
        BeforeState.Add('deleteBatchId',Row.Find('batchId').Clone);
        AfterState.Add('deleteBatchId',Row.Find('batchId').Clone);
        DateState:=Row.Objects[DateKey];DateState.Add('deletedAt',DeletedAt);
      end;
      Hash:=ListLifecycleHash(Row);
      Row.Add('integrityHash',Hash);
      Row.Delete('createdAt');Row.Add('createdAt',Milliseconds(Stamp));
      if DateState<>nil then
      begin
        DateState.Delete('deletedAt');DateState.Add('deletedAt',Milliseconds(DeletedAt));
        Hints.Add(DateKey,TJSONObject.Create(['deletedAt','date']));
      end;
      Doc:=QuotedStr(TypedDocument(Row.AsJSON,'',Hints.AsJSON));
    finally Hints.Free;Row.Free;end;
    end;
    // A restore is no new branch of the user's history: their redo stays.
    if ChangeType='restored' then RedoSql:='';
    if OwnGroup='' then AppendInsert(Id,UserId,Hash,Doc);
    HeadWrite:='';
    if Coordinated then
    begin
      HeadValue:='wl_sjson(json_set(wl_plain(json(_ferretdb_sjson)),''$.hash'','+QuotedStr(Hash)+
        '),json(_ferretdb_sjson),''{}'')';
      HeadWrite:='UPDATE '+Ident(HeadTable)+' SET _ferretdb_sjson=CASE WHEN wl_storage('+QuotedStr(HeadTable)+
        ')=''blob'' THEN jsonb('+HeadValue+') ELSE '+HeadValue+' END WHERE '+HeadScope+
        ' AND coalesce(json_extract(_ferretdb_sjson,''$.hash''),'''')='+QuotedStr(Previous)+
        '; SELECT CASE WHEN changes()=1 THEN 1 ELSE json(''History head changed'') END; ';
    end;
    Sql:='BEGIN IMMEDIATE;'+LineEnding+LookupSource+LineEnding+
      'SELECT CASE WHEN '+Guard+' AND ('+MutationGuard+') AND ('+Lookup+')='+QuotedStr(Previous)+
      ' THEN 1 ELSE json(''History tip changed'') END;'+LineEnding+MutationSql+LineEnding+
      RedoSql+LineEnding+InsertSql+LineEnding+
      HeadWrite+LineEnding+AfterHistorySql+LineEnding+
      'SELECT CASE WHEN '+Inserted+' THEN 1 ELSE json(''History row changed'') END; COMMIT;';
    if Db.Exec(Sql) then
    begin
      if Written<>nil then Written^:=True;
      Exit;
    end;
    Db.Exec('ROLLBACK;');
  end;
end;

function RecordHistoryRow(Db:TWLDb;const UserId,BoardId,EntityType,EntityId,Group,ChangeType:string;
  Previous,Next:TJSONData;const RestoredFromId:string;const RestoredByUserId,CardId,MutationGuard,MutationSql,ListId,LaneId:string; Checkpoint:Boolean;const Origin,AfterHistorySql:string):Boolean;
begin
  Result:=False;
  if (UserId='') or (BoardId='') or (EntityId='') or (Group='') or (ChangeType='') then Exit;
  RecordLifecycleChange(Db,UserId,BoardId,ListId,LaneId,'','',EntityType,EntityId,CardId,'',False,Group,ChangeType,Previous,Next,
    RestoredFromId,RestoredByUserId,@Result,MutationGuard,MutationSql,'',Checkpoint,Origin,AfterHistorySql);
end;

function RecordScrumReplayCheckpoint(Db:TWLDb; const UserId,Direction,OperationId,MutationSql:string; Source:TJSONObject):Boolean;
var Identity:TJSONArray; Before,After:TJSONData; BoardId,RestoreId:string;
begin
  BoardId:=Source.Get('boardId','');
  Identity:=TJSONArray.Create([BoardId,OperationId,UserId]);
  try RestoreId:='scrum-restore-'+Sha256Hex(CanonicalHistoryValue(Identity));
  finally Identity.Free; end;
  Before:=Source.Find('previousContent');
  After:=Source.Find('newContent');
  if Direction='undo' then
  begin
    Before:=Source.Find('newContent');
    After:=Source.Find('previousContent');
  end;
  Result:=False;
  RecordLifecycleChange(Db,UserId,BoardId,Source.Get('listId',''),Source.Get('swimlaneId',''),OperationId,'',
    'scrum',Source.Get('entityId',''),Source.Get('cardId',''),'',False,'scrum','restored',
    Before,After,Source.Get('_id',''),UserId,@Result,'1',MutationSql,RestoreId,True);
end;

function RecordScrumTransferHistory(Db:TWLDb; const UserId,BoardId,MutationGuard,MutationSql:string;
  Previous,Next:TJSONObject; const BatchId:string):Boolean;
begin
  Result:=False;
  RecordLifecycleChange(Db,UserId,BoardId,'','',BatchId,'','scrum',BoardId,'','',False,
    'scrum','edited',Previous,Next,'','',@Result,MutationGuard,MutationSql);
end;

procedure StripScrumPlanningRuntime(Doc:TJSONObject);
var Field:string;
begin
  for Field in ['revision','updatedAt','updatedBy','incarnation','rolloverPending',
    'rolloverTotal','rolloverDone','rolloverError','rolloverLease'] do Doc.Delete(Field);
end;

function RecordScrumPlanningHistory(Db:TWLDb; const UserId,BoardId,Kind,Id:string; Before,After:TJSONObject; const RestoredFromId,MutationSql,VerifySql:string):Boolean;
var Previous,Next:TJSONObject; Change,RestoredBy:string;
  function Side(Doc:TJSONObject):TJSONObject;
  var Records:TJSONArray; Snapshot:TJSONData;
  begin
    Snapshot:=TJSONNull.Create;
    if Doc<>nil then
    begin
      Snapshot.Free;
      Snapshot:=Doc.Clone;
      StripScrumPlanningRuntime(TJSONObject(Snapshot));
    end;
    Records:=TJSONArray.Create;
    Records.Add(TJSONObject.Create(['type',Kind,'id',Id,'document',Snapshot]));
    Result:=TJSONObject.Create(['records',Records]);
  end;
begin
  Result:=False;
  Previous:=Side(Before); Next:=Side(After);
  try
    if (RestoredFromId='') and (CanonicalHistoryValue(Previous)=CanonicalHistoryValue(Next)) then Exit;
    Change:='edited';
    if Before=nil then Change:='added';
    RestoredBy:='';
    if RestoredFromId<>'' then begin Change:='restored'; RestoredBy:=UserId; end;
    try
      Result:=RecordHistoryRow(Db,UserId,BoardId,'scrum',Id,'scrum',Change,Previous,Next,
        RestoredFromId,RestoredBy,'','1',MutationSql,'','',False,'',VerifySql);
    except
      // Restore callers check Result and report a conflict on failure.
    end;
  finally Next.Free; Previous.Free; end;
end;

function RecordScrumCloseHistory(Db:TWLDb; const UserId,BoardId,SprintId,BatchId:string;
  Before,After:TJSONObject; CardBefore,CardAfter:TJSONArray; const RestoredFromId,MutationSql,VerifySql:string):Boolean;
const PartRecords=1000; PartBytes=3*1024*1024;
var Parts,PriorRecords,NextRecords:TJSONArray;
  PriorSprint,NextSprint:TJSONObject; EntityId,PartBatch,ChangeType,RestoredBy:string; I,Bytes,Cost:Integer;

  procedure NewPart;
  begin
    PriorRecords:=TJSONArray.Create;
    NextRecords:=TJSONArray.Create;
    Parts.Add(TJSONObject.Create(['before',TJSONObject.Create(['records',PriorRecords]),
      'after',TJSONObject.Create(['records',NextRecords])]));
    Bytes:=0;
  end;

begin
  Result:=False;
  if CardBefore.Count<>CardAfter.Count then Exit;
  if CardBefore.Count=0 then
    Exit(RecordScrumPlanningHistory(Db,UserId,BoardId,'scrum-sprint',SprintId,Before,After,
      RestoredFromId,MutationSql,VerifySql));
  EntityId:=BoardId; PartBatch:=''; ChangeType:='edited'; RestoredBy:='';
  if RestoredFromId<>'' then begin ChangeType:='restored'; RestoredBy:=UserId; end;
  Parts:=TJSONArray.Create;
  try
    NewPart;
    for I:=0 to CardBefore.Count-1 do
    begin
      Cost:=Length(CardBefore.Items[I].AsJSON)+Length(CardAfter.Items[I].AsJSON);
      if (PriorRecords.Count>=PartRecords) or ((PriorRecords.Count>0) and (Bytes+Cost>PartBytes)) then
      begin
        PartBatch:=BatchId;
        NewPart;
      end;
      PriorRecords.Add(CardBefore.Items[I].Clone);
      NextRecords.Add(CardAfter.Items[I].Clone);
      Inc(Bytes,Cost);
    end;
    PriorSprint:=TJSONObject(Before.Clone);
    NextSprint:=TJSONObject(After.Clone);
    StripScrumPlanningRuntime(PriorSprint);
    StripScrumPlanningRuntime(NextSprint);
    Cost:=Length(PriorSprint.AsJSON)+Length(NextSprint.AsJSON);
    if (PriorRecords.Count>=PartRecords) or ((PriorRecords.Count>0) and (Bytes+Cost>PartBytes)) then
    begin
      PartBatch:=BatchId;
      NewPart;
    end;
    PriorRecords.Add(TJSONObject.Create(['type','scrum-sprint','id',SprintId,'document',PriorSprint]));
    NextRecords.Add(TJSONObject.Create(['type','scrum-sprint','id',SprintId,'document',NextSprint]));
    try
      RecordLifecycleChange(Db,UserId,BoardId,'','',PartBatch,'','scrum',EntityId,'','',False,
        'scrum',ChangeType,nil,nil,RestoredFromId,RestoredBy,@Result,'1',MutationSql,'',False,'',VerifySql,Parts);
    except
      Result:=False;
    end;
  finally Parts.Free; end;
end;

function RecordScrumMetadataHistory(Db:TWLDb; const UserId,BoardId,Kind,Id:string; Before,After:TJSONObject; const RestoredFromId,MutationSql,VerifySql:string):Boolean;
var Previous,Next:TJSONObject; CardId,ListId,LaneId,Change,RestoredBy:string;
  function Side(Metadata:TJSONObject):TJSONObject;
  var Records:TJSONArray; RecordDoc:TJSONObject;
  begin
    RecordDoc:=TJSONObject.Create(['_id',Id,'boardId',BoardId,'scrum',Metadata.Clone]);
    Records:=TJSONArray.Create;
    Records.Add(TJSONObject.Create(['type',Kind,'id',Id,'document',RecordDoc]));
    Result:=TJSONObject.Create(['records',Records]);
  end;
begin
  Result:=False;
  if (Before=nil) or (After=nil) or ((RestoredFromId='') and (CanonicalHistoryValue(Before)=CanonicalHistoryValue(After))) then Exit;
  Previous:=Side(Before); Next:=Side(After);
  try
    CardId:=''; ListId:=''; LaneId:='';
    if Kind='card' then CardId:=Id
    else if Kind='list' then ListId:=Id
    else if Kind='swimlane' then LaneId:=Id;
    try
      Change:='edited'; RestoredBy:='';
      if RestoredFromId<>'' then begin Change:='restored'; RestoredBy:=UserId; end;
      RecordLifecycleChange(Db,UserId,BoardId,ListId,LaneId,'','','scrum',Id,CardId,'',False,
        'scrum',Change,Previous,Next,RestoredFromId,RestoredBy,@Result,'1',MutationSql,'',False,'',VerifySql);
    except
      // Restore callers check Result and report a conflict on failure.
    end;
  finally Next.Free; Previous.Free; end;
end;

procedure RecordCardCompletionHistory(Db:TWLDb;const UserId,BoardId,CardId:string;Old,Done:Boolean);
begin
  RecordCardBooleanHistory(Db,UserId,BoardId,CardId,'dueComplete',Old,Done);
end;

procedure RecordBooleanHistory(Db:TWLDb;const UserId,BoardId,EntityType,EntityId,Group,Field:string;Old,Done:Boolean);
var Before,After:TJSONObject;
begin
  if Old=Done then Exit;
  Before:=TJSONObject.Create(['field',Field,'value',Old]);
  After:=TJSONObject.Create(['field',Field,'value',Done]);
  try
    try
      RecordHistoryRow(Db,UserId,BoardId,EntityType,EntityId,Group,'edited',Before,After);
    except
      // History never fails the edit it records.
    end;
  finally Before.Free;After.Free;end;
end;

procedure RecordCardBooleanHistory(Db:TWLDb;const UserId,BoardId,CardId,Field:string;Old,Done:Boolean);
begin
  if Field='archived' then
  begin
    if Old<>Done then RecordArchiveHistory(Db,UserId,BoardId,'card',CardId,Done);
  end
  else if Field='showListOnMinicard' then
    RecordBooleanHistory(Db,UserId,BoardId,'card',CardId,'title',Field,Old,Done)
  else RecordBooleanHistory(Db,UserId,BoardId,'card',CardId,'dates',Field,Old,Done);
end;

procedure RecordContainerArchiveBatch(Db:TWLDb;const UserId,BoardId,Entity,EntityId:string;Archive:Boolean;const Lists,Cards:TWLRows);
var Before,After:TJSONObject; I:Integer;
  function Ids(const Rows:TWLRows):TJSONArray;
  var J:Integer;
  begin
    Result:=TJSONArray.Create;
    for J:=0 to High(Rows) do Result.Add(Rows[J][0]);
  end;
  procedure RecordChild(const Entity,Id:string);
  begin
    RecordHistoryRow(Db,UserId,BoardId,Entity,Id,'lifecycle','edited',Before,After);
  end;
begin
  Before:=TJSONObject.Create(['field','archived','value',not Archive]);
  After:=TJSONObject.Create(['field','archived','value',Archive]);
  try
    After.Add('archiveLists',Ids(Lists));
    After.Add('archiveCards',Ids(Cards));
    if not RecordHistoryRow(Db,UserId,BoardId,Entity,EntityId,'lifecycle','edited',Before,After) then Exit;
    After.Delete('archiveLists');
    After.Delete('archiveCards');
    After.Add('archiveCascadeChild',True);
    for I:=0 to High(Lists) do RecordChild('list',Lists[I][0]);
    for I:=0 to High(Cards) do RecordChild('card',Cards[I][0]);
  finally Before.Free;After.Free;end;
end;

procedure RecordArchiveHistory(Db:TWLDb;const UserId,BoardId,EntityType,EntityId:string;Archived:Boolean);
begin
  RecordBooleanHistory(Db,UserId,BoardId,EntityType,EntityId,'lifecycle','archived',not Archived,Archived);
end;

procedure RecordListChange(Db:TWLDb;const UserId,BoardId,ListId,LaneId,BatchId,DeletedAt:string;
  Restored:Boolean);
begin
  RecordLifecycleChange(Db,UserId,BoardId,ListId,LaneId,BatchId,DeletedAt,'list',ListId,'','',Restored);
end;

function CommitListRestore(Db:TWLDb;const UserId,BoardId,ListId,LaneId,BatchId,DeletedAt,
  SourceId,Guard,Mutation,Verify:string):Boolean;
begin
  Result:=False;
  RecordLifecycleChange(Db,UserId,BoardId,ListId,LaneId,BatchId,DeletedAt,'list',ListId,'','',
    True,'','',nil,nil,SourceId,UserId,@Result,Guard,Mutation,'',False,'',Verify);
end;

procedure RecordCardRemoval(Db:TWLDb;const UserId,BoardId,ListId,LaneId,CardId,Title:string);
var Before:TJSONObject;
begin
  Before:=TJSONObject.Create(['document',TJSONObject.Create(['_id',CardId,'boardId',BoardId,'title',Title])]);
  try
    RecordLifecycleChange(Db,UserId,BoardId,ListId,LaneId,'','','card',CardId,CardId,'',
      False,'lifecycle','removed',Before,nil);
  finally Before.Free;end;
end;

procedure RecordAttachmentRemoval(Db:TWLDb;const UserId,BoardId,LaneId,ListId,CardId,AttachmentId,Name,BatchId,DeletedAt:string);
begin
  RecordLifecycleChange(Db,UserId,BoardId,ListId,LaneId,BatchId,DeletedAt,'attachment',AttachmentId,CardId,Name,False);
end;

end.
