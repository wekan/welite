unit wlprob;

{
  WeKan-Lite — the Admin Panel's Problems for the HTML5 view: the Security
  Report (WeKan's adminProblems.jade eventStreamReport, stream "security"),
  Weddy's securityreport.pug drawn by wltpl.

  Each row is one kind of attempt that a guard refused or noticed - its
  bleed, source, the most recent account and how many times - never a row
  per attempt (models/lib/eventLogSummary.js). A site admin's page: anybody
  else is told they may not see it.
}

{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

interface

uses SysUtils, Classes, fpjson, wldb, wli18n;

const
  SECURITY_REPORT_PER_PAGE = 50;

// The Security Report's content: rows matching Search (category, bleed,
// source, detail, username, IP, severity or action contain it, any case),
// newest first, the Page'th SECURITY_REPORT_PER_PAGE of them.
function SecurityReportContent(Db: TWLDb; Words: TWLTranslator; const Lang, Search: string; Page: Integer): string;

// Admin Panel / Problems / Password length (WeKan's passwordLengthReport and
// server/shortPasswordLogins.js), on a shared store.
//
// After a password sign-in that worked: a password shorter than the minimum
// is reported - one row an account, counted, with the address and both
// sign-in times - and, while the minimum is enforced, the account must
// change it. A report never stops the sign-in.
procedure NoteSignInPassword(Db: TWLDb; const UserId, Username, Password, Address: string);
// Whether the account must change its password before anything else: the
// minimum is enforced and its last sign-in was shorter.
function PasswordChangeRequired(Db: TWLDb; const UserId: string): Boolean;
// The account changed its own password: required no more, and its open
// report fixed (a row fixed already keeps its first date).
procedure EndPasswordChangeRequirement(Db: TWLDb; const UserId: string);
// The page: the minimum and its enforcement, and the report by Filter
// (short, fixed or all) and Search, ten rows a page.
function ControlEmailRecovery(Db:TWLDb; const Actor:string; Args:TJSONObject; out Answer:string):Integer;
function ControlActivityRecovery(Db:TWLDb; const Actor:string; Args:TJSONObject; Cancel:Boolean; out Answer:string):Integer;
function RetryActivityRecovery(Db:TWLDb; const Actor:string; Args:TJSONObject; out Answer:string):Integer;
function RetryAllActivityRecovery(Db:TWLDb; const Actor:string; out Answer:string):Integer;
function ReadNotificationRecoveryRequest(Db:TWLDb; Email:Boolean; Args:TJSONObject):string;
function CancelOldActivityRecovery(Db:TWLDb; const Actor:string; Args:TJSONObject; out Answer:string):Integer;
function NotificationRecoveryPage(Db:TWLDb; Words:TWLTranslator; Email:Boolean; const Search:string; Page:Integer; const OtherSearch:string; OtherPage:Integer):string;
function NotificationRecoveryCSV(Db:TWLDb; Email:Boolean):string;
function PasswordLengthCSV(Db:TWLDb):string;
function PasswordLengthContent(Db: TWLDb; Words: TWLTranslator; const Lang: string; Query: TStrings): string;
// The page's Save: MinLength 1 to 256 (empty takes the environment's back),
// Enforce 'true' or not. False for a minimum out of range.
function SavePasswordLength(Db: TWLDb; const MinLength, Enforce: string): Boolean;
// What the required change shows in place of every page.
function PasswordChangeRequiredContent(Db: TWLDb; Words: TWLTranslator): string;
// The shared store's settings document of Id, each of Fields set (a null
// removes it), the rest as it was.
function SaveBoardPolicySetting(Db: TWLDb; const Id: string; Enabled: Boolean): Boolean;
function SaveAnnouncementFields(Db:TWLDb; Fields:TJSONObject):Boolean;
function SaveAccessibilityFields(Db:TWLDb; Fields:TJSONObject):Boolean;
function SaveSettingsFields(Db: TWLDb; const Id: string; Fields: TJSONObject): Boolean;

implementation

uses DateUtils, StrUtils, Math, httpdefs, wlcfjson, wlsjson, wltpl, wlcase, wlshared, wlhtml, wlferr, wlchhash, wlcrypt, wlpasswd, wlapi, wlh5, wlzone;

{$I tpl/securityreport.inc}
{$I tpl/passwordlength.inc}

function Field(const Name: string): string;
begin
  Result := 'json_extract(_ferretdb_sjson,''$.' + Name + ''')';
end;

function Text(Doc: TJSONObject; const Name: string): string;
var V: TJSONData;
begin
  Result := '';
  V := Doc.Find(Name);
  if V = nil then Exit;
  case V.JSONType of
    jtString: Result := V.AsString;
    jtNumber: Result := V.AsJSON;
  end;
end;

function SecurityReportContent(Db: TWLDb; Words: TWLTranslator; const Lang, Search: string; Page: Integer): string;
var R: TWLRows; Tbl, Where, Needle, Name: string; Total, Pages, i: Integer; Data, Row: TJSONObject; Rows: TJSONArray;
  Doc: TJSONObject; Count: Int64; At: TJSONData;
  function Link(P: Integer): string;
  begin
    Result := '/admin/problems/security-report?page=' + IntToStr(P);
    if Search <> '' then Result := Result + '&q=' + HTTPEncode(Search);
  end;
begin
  Total := 0; Rows := TJSONArray.Create;
  Data := TJSONObject.Create;
  try
    Data.Add('L', Lang);
    Data.Add('SecuritySearch', Search);
    Data.Add('SecurityRows', Rows);
    R := Db.Query('SELECT table_name FROM _ferretdb_collections WHERE name=''eventlog'';');
    if Length(R) = 1 then
    begin
      Tbl := '"' + StringReplace(R[0][0], '"', '""', [rfReplaceAll]) + '"';
      Where := Field('stream') + '=''security''';
      if Search <> '' then
      begin
        Needle := QuotedStr('%' + StringReplace(StringReplace(Utf8Lower(Search), '%', '\%', [rfReplaceAll]), '_', '\_', [rfReplaceAll]) + '%');
        Where := Where + ' AND (';
        for Name in ['category', 'bleed', 'source', 'detail', 'username', 'ip', 'severity', 'action'] do
          Where := Where + IfThen(Name <> 'category', ' OR ', '') + 'lower(COALESCE(' + Field(Name) + ','''')) LIKE ' + Needle + ' ESCAPE ''\''';
        Where := Where + ')';
      end;
      R := Db.Query('SELECT count(*) FROM ' + Tbl + ' WHERE ' + Where + ';');
      if Length(R) = 1 then Total := StrToIntDef(R[0][0], 0);
      Pages := (Total + SECURITY_REPORT_PER_PAGE - 1) div SECURITY_REPORT_PER_PAGE;
      if Pages < 1 then Pages := 1;
      if Page < 1 then Page := 1;
      if Page > Pages then Page := Pages;
      R := Db.Query('SELECT json(_ferretdb_sjson) FROM ' + Tbl + ' WHERE ' + Where + ' ORDER BY ' + Field('at') + ' DESC LIMIT ' +
        IntToStr(SECURITY_REPORT_PER_PAGE) + ' OFFSET ' + IntToStr((Page - 1) * SECURITY_REPORT_PER_PAGE) + ';');
      for i := 0 to High(R) do
      begin
        try
          Doc := DocumentJson(R[i][0]);
        except
          Continue;
        end;
        try
          Row := TJSONObject.Create(['Category', Text(Doc, 'category'), 'Bleed', Text(Doc, 'bleed'), 'Severity', Text(Doc, 'severity'),
            'Action', Text(Doc, 'action'), 'Source', Text(Doc, 'source'), 'Username', Text(Doc, 'username'), 'IP', Text(Doc, 'ip'),
            'Detail', Text(Doc, 'detail')]);
          // The date as Weddy shows it: UTC, "2006-01-02 15:04:05".
          At := Doc.Find('at');
          if (At <> nil) and (At.JSONType = jtString) then
            Row.Add('Date', StringReplace(Copy(At.AsString, 1, 19), 'T', ' ', []))
          else Row.Add('Date', '');
          Count := 0;
          if (Doc.Find('count') <> nil) and (Doc.Find('count').JSONType = jtNumber) then Count := Doc.Find('count').AsInt64;
          if Count > 1 then Row.Add('Attempts', IntToStr(Count)) else Row.Add('Attempts', '');
          Rows.Add(Row);
        finally
          Doc.Free;
        end;
      end;
    end
    else Pages := 1;
    if Page < 1 then Page := 1;
    Data.Add('SecurityTotal', IntToStr(Total));
    Data.Add('SecurityPage', IntToStr(Page));
    Data.Add('SecurityPages', IntToStr(Pages));
    if Page > 1 then Data.Add('SecurityPrev', Link(Page - 1)) else Data.Add('SecurityPrev', '');
    if Page < Pages then Data.Add('SecurityNext', Link(Page + 1)) else Data.Add('SecurityNext', '');
    Result := RenderTemplate(TPL_SECURITYREPORT, Data, Words, Lang);
  finally
    Data.Free;
  end;
end;

function Q(const S: string): string;
begin
  Result := QuotedStr(S);
end;

function CollectionTable(Db: TWLDb; const Name: string; out Raw, Quoted: string): Boolean;
var R: TWLRows;
begin
  Raw := ''; Quoted := '';
  Result := False;
  if Length(Db.Query('SELECT 1 FROM sqlite_master WHERE name=''_ferretdb_collections'';')) <> 1 then Exit;
  R := Db.Query('SELECT table_name FROM _ferretdb_collections WHERE name=' + Q(Name) + ';');
  if Length(R) <> 1 then Exit;
  Raw := R[0][0];
  Quoted := '"' + StringReplace(Raw, '"', '""', [rfReplaceAll]) + '"';
  Result := True;
end;

function Literal(const Raw, Typed: string): string;
begin
  Result := 'CASE WHEN wl_storage(' + Q(Raw) + ')=''blob'' THEN jsonb(' + Q(Typed) + ') ELSE ' + Q(Typed) + ' END';
end;

// The document of the collection that Where (SQL over the document) finds:
// Fields set on it - a null removes one - its other fields and types kept.
// Insert, when there is none, makes it from Insert. True when written.
function WriteDoc(Db: TWLDb; const Collection, Where: string; Fields: TJSONObject; Insert: TJSONObject; const Hints: string; GuardSnapshot: Boolean=False): Boolean;
var Raw, Tbl, Previous, Name, Root, Scope, Statement: string; R: TWLRows; Plain: TJSONObject; States: TJSONData; Target: TJSONObject; i: Integer;
begin
  Result := False;
  if not CollectionTable(Db, Collection, Raw, Tbl) then Exit;
  R := Db.Query('SELECT json(_ferretdb_sjson),json_extract(_ferretdb_sjson,''$._id'') FROM ' + Tbl + ' WHERE ' + Where + ' LIMIT 1;');
  if Length(R) = 0 then
  begin
    if Insert = nil then Exit;
    Result := Db.Exec('INSERT INTO ' + Tbl + '(_ferretdb_sjson) VALUES(' + Literal(Raw, TypedDocument(Insert.AsJSON, '', Hints)) + ');');
    Exit;
  end;
  Previous := R[0][0];
  Plain := ExactObject(PlainDocument(Previous));
  try
    for i := 0 to Fields.Count - 1 do
    begin
      Name := Fields.Names[i];
      Target := Plain;
      Root := '';
      if Collection = 'settings' then
      begin
        if StartsStr('cardFieldStates.', Name) then Root := 'cardFieldStates'
        else if StartsStr('featureStates.', Name) then Root := 'featureStates'
        else if StartsStr('commentEditorHints.', Name) then Root := 'commentEditorHints';
      end;
      if Root <> '' then
      begin
        States := Plain.Find(Root);
        if States = nil then
        begin
          States := TJSONObject.Create;
          Plain.Add(Root, States);
        end;
        if not (States is TJSONObject) then Exit;
        Target := TJSONObject(States);
        Delete(Name, 1, Length(Root) + 1);
      end;
      Target.Delete(Name);
      if Fields.Items[i].JSONType <> jtNull then Target.Add(Name, Fields.Items[i].Clone);
    end;
    Scope := 'json_extract(_ferretdb_sjson,''$._id'')=' + Q(R[0][1]);
    Statement := 'UPDATE ' + Tbl + ' SET _ferretdb_sjson=' + Literal(Raw, TypedDocument(Plain.AsJSON, Previous, Hints)) +
      ' WHERE ' + Scope + ';';
    if GuardSnapshot then
      Statement := 'BEGIN IMMEDIATE; SELECT CASE WHEN EXISTS(SELECT 1 FROM ' + Tbl +
        ' WHERE ' + Scope + ' AND json(_ferretdb_sjson)=' + Q(Previous) +
        ') THEN 1 ELSE json(''Settings changed'') END; ' + Statement + ' COMMIT;';
    Result := Db.Exec(Statement);
    if GuardSnapshot and not Result then Db.Exec('ROLLBACK;');
  finally
    Plain.Free;
  end;
end;

function NowMs: Int64;
var At: TDateTime;
begin
  At := LocalTimeToUniversal(Now);
  Result := DateTimeToUnix(At, True) * 1000 + MilliSecondOf(At);
end;

// JavaScript's String length of a UTF-8 text: one for each UTF-16 unit.
function JsLength(const S: string): Integer;
var i: Integer; C: Byte;
begin
  Result := 0;
  for i := 1 to Length(S) do
  begin
    C := Ord(S[i]);
    if C < $80 then Inc(Result)
    else if C >= $F0 then Inc(Result, 2)
    else if C >= $C0 then Inc(Result);
  end;
end;

function NewDocId: string;
const A = '23456789ABCDEFGHJKLMNPQRSTWXYZabcdefghijkmnopqrstuvwxyz';
var i: Integer;
begin
  SetLength(Result, 17);
  for i := 1 to 17 do Result[i] := A[Random(Length(A)) + 1];
end;

function PasswordAccount(Db: TWLDb; const UserId: string): Boolean;
begin
  Result := Length(Db.Query('SELECT 1 FROM users WHERE id=' + Q(UserId) + ' AND COALESCE(authenticationMethod,''password'') IN ' +
    '(''password'','''') AND (json_extract(services_json,''$.password.bcrypt'') IS NOT NULL OR ' +
    'json_extract(services_json,''$.password.argon2'') IS NOT NULL);')) = 1;
end;

procedure NoteSignInPassword(Db: TWLDb; const UserId, Username, Password, Address: string);
var MinLength: Integer; Enforce: Boolean; Fields, Insert: TJSONObject; Stamp: Int64; V4, V6, Raw, Tbl: string; R: TWLRows;
begin
  try
    PasswordPolicy(Db, MinLength, Enforce);
    if JsLength(Password) >= MinLength then Exit;
    if not PasswordAccount(Db, UserId) then Exit;
    Stamp := NowMs;
    V4 := ''; V6 := '';
    if Pos(':', Address) > 0 then
    begin
      if Copy(LowerCase(Address), 1, 7) = '::ffff:' then V4 := Copy(Address, 8, MaxInt) else V6 := Address;
    end
    else V4 := Address;
    Fields := TJSONObject.Create(['at', Stamp, 'username', Username, 'fixedAt', TJSONNull.Create]);
    Insert := TJSONObject.Create(['_id', NewDocId, 'userId', UserId, 'username', Username, 'count', 1, 'firstAt', Stamp, 'at', Stamp]);
    try
      if V4 <> '' then begin Fields.Add('ipv4', V4); Insert.Add('ipv4', V4); end;
      if V6 <> '' then begin Fields.Add('ipv6', V6); Insert.Add('ipv6', V6); end;
      // A row that is there: its count one more.
      if CollectionTable(Db, 'shortPasswordLogins', Raw, Tbl) then
      begin
        R := Db.Query('SELECT COALESCE(json_extract(_ferretdb_sjson,''$.count''),0) FROM ' + Tbl +
          ' WHERE json_extract(_ferretdb_sjson,''$.userId'')=' + Q(UserId) + ' LIMIT 1;');
        if Length(R) = 1 then Fields.Add('count', StrToInt64Def(R[0][0], 0) + 1);
      end;
      WriteDoc(Db, 'shortPasswordLogins', 'json_extract(_ferretdb_sjson,''$.userId'')=' + Q(UserId), Fields, Insert,
        '{"at":"date","firstAt":"date"}');
    finally
      Fields.Free;
      Insert.Free;
    end;
    if Enforce then
    begin
      Fields := TJSONObject.Create(['passwordChangeRequired', True]);
      try
        WriteDoc(Db, 'users', 'json_extract(_ferretdb_sjson,''$._id'')=' + Q(UserId), Fields, nil, '{}');
      finally
        Fields.Free;
      end;
    end;
  except
    // A report never stops the sign-in.
  end;
end;

function PasswordChangeRequired(Db: TWLDb; const UserId: string): Boolean;
var MinLength: Integer; Enforce: Boolean; Raw, Tbl: string;
begin
  Result := False;
  try
    PasswordPolicy(Db, MinLength, Enforce);
    if not Enforce or not CollectionTable(Db, 'users', Raw, Tbl) then Exit;
    Result := (Length(Db.Query('SELECT 1 FROM ' + Tbl + ' WHERE json_extract(_ferretdb_sjson,''$._id'')=' + Q(UserId) +
      ' AND json_type(_ferretdb_sjson,''$.passwordChangeRequired'')=''true'';')) = 1) and PasswordAccount(Db, UserId);
  except
    Result := False;
  end;
end;

procedure EndPasswordChangeRequirement(Db: TWLDb; const UserId: string);
var Fields: TJSONObject;
begin
  try
    Fields := TJSONObject.Create(['passwordChangeRequired', TJSONNull.Create]);
    try
      WriteDoc(Db, 'users', 'json_extract(_ferretdb_sjson,''$._id'')=' + Q(UserId), Fields, nil, '{}');
    finally
      Fields.Free;
    end;
    Fields := TJSONObject.Create(['fixedAt', NowMs]);
    try
      WriteDoc(Db, 'shortPasswordLogins', 'json_extract(_ferretdb_sjson,''$.userId'')=' + Q(UserId) +
        ' AND json_type(_ferretdb_sjson,''$.fixedAt'') IS NULL', Fields, nil, '{"fixedAt":"date"}');
    finally
      Fields.Free;
    end;
  except
    // The change itself is done; its report follows it when it can.
  end;
end;

function SavePasswordLength(Db: TWLDb; const MinLength, Enforce: string): Boolean;
var Raw, Tbl, Previous: string; R: TWLRows; Plain, Options: TJSONObject; N: Integer; V: TJSONData;
begin
  Result := False;
  if (Trim(MinLength) <> '') and (not TryStrToInt(Trim(MinLength), N) or (N < 1) or (N > 256)) then Exit;
  if not CollectionTable(Db, 'settings', Raw, Tbl) then Exit;
  R := Db.Query('SELECT json(_ferretdb_sjson),json_extract(_ferretdb_sjson,''$._id'') FROM ' + Tbl + ' LIMIT 1;');
  if Length(R) <> 1 then Exit;
  Previous := R[0][0];
  Plain := ExactObject(PlainDocument(Previous));
  try
    V := Plain.Find('loginOptions');
    if V is TJSONObject then Options := TJSONObject(V)
    else
    begin
      Plain.Delete('loginOptions');
      Options := TJSONObject.Create;
      Plain.Add('loginOptions', Options);
    end;
    Options.Delete('passwordMinLength');
    if Trim(MinLength) <> '' then Options.Add('passwordMinLength', N);
    Options.Delete('passwordMinLengthEnforce');
    Options.Add('passwordMinLengthEnforce', Enforce = 'true');
    Result := Db.Exec('UPDATE ' + Tbl + ' SET _ferretdb_sjson=' + Literal(Raw, TypedDocument(Plain.AsJSON, Previous, '{}')) +
      ' WHERE json_extract(_ferretdb_sjson,''$._id'')=' + Q(R[0][1]) + ';');
  finally
    Plain.Free;
  end;
end;

function DateOf(Doc: TJSONObject; const Name: string): string;
var V: TJSONData;
begin
  Result := '';
  V := Doc.Find(Name);
  if (V <> nil) and (V.JSONType = jtString) then Result := StringReplace(Copy(V.AsString, 1, 16), 'T', ' ', []);
end;

function IsRecoveryDigest(const Value:string):Boolean;
var C:Char;
begin
  if Length(Value)<>64 then Exit(False);
  for C in Value do if not (C in ['0'..'9','a'..'f']) then Exit(False);
  Result:=True;
end;

function ActivityControlRevisionSQL:string;
begin
  Result:=
        'CASE WHEN json_type(_ferretdb_sjson,''$.revision'') IN (''integer'',''real'') '+
        'AND json_extract(_ferretdb_sjson,''$.revision'') BETWEEN 1 AND 9007199254740991 '+
        'AND json_extract(_ferretdb_sjson,''$.revision'')=CAST(json_extract(_ferretdb_sjson,''$.revision'') AS INTEGER) '+
        'AND json_type(_ferretdb_sjson,''$.paused'') IN (''true'',''false'') '+
        'AND (json_type(_ferretdb_sjson,''$.cancelled'') IS NULL OR '+
        '(json_type(_ferretdb_sjson,''$.cancelled'')=''true'' AND json_type(_ferretdb_sjson,''$.paused'')=''true'')) '+
        'THEN CAST(json_extract(_ferretdb_sjson,''$.revision'') AS INTEGER) END';
end;

function SupportedRecoveryPlan(Recipients:TJSONArray):Boolean;
var I:Integer; Entry:TJSONData; Recipient:TJSONObject; Mail:TJSONData; Seen:TStringList; UserId:string;
begin
  if Recipients.Count>10000 then Exit(False);
  Seen:=TStringList.Create;
  try
    Seen.Sorted:=True;
    Seen.CaseSensitive:=True;
    for I:=0 to Recipients.Count-1 do
    begin
      Entry:=Recipients.Items[I];
      if not (Entry is TJSONObject) then Exit(False);
      Recipient:=TJSONObject(Entry);
      Mail:=Recipient.Find('email');
      if not (Recipient.Find('userId') is TJSONString) or not (Recipient.Find('tray') is TJSONBoolean) or
        ((Mail<>nil) and (Mail.JSONType<>jtNull) and not (Mail is TJSONObject)) then Exit(False);
      UserId:=Recipient.Get('userId','');
      if (UserId='') or (Pos(#0,UserId)>0) or (Seen.IndexOf(UserId)>=0) then Exit(False);
      if (Mail is TJSONObject) and (TJSONObject(Mail).Get('userId','')<>UserId) then Exit(False);
      Seen.Add(UserId);
    end;
    Result:=True;
  finally Seen.Free;end;
end;

function ValidActivityRecoveryPlan(const Stored,ActivityId,ActivityHash,DispatchUser:string; out SupportedPlan:Boolean):Boolean;
var Plan,Body:TJSONObject; Version,Dispatcher:TJSONData; Checksum:string;
begin
  Result:=False;
  SupportedPlan:=False;
  Plan:=DocumentJson(Stored);
  try
    Body:=Plan.Objects['plan'];
    if (Body=nil) or (not (Body.Find('recipients') is TJSONArray)) or
      (Plan.Find('compactReceiptVersion')<>nil) then Exit;
    Version:=Body.Find('version');
    if (Version=nil) or (Version.JSONType<>jtNumber) or (Version.AsFloat<>1) then Exit;
    Dispatcher:=Body.Find('dispatchUserId');
    if DispatchUser='' then
    begin
      if (Dispatcher<>nil) and (Dispatcher.JSONType<>jtNull) then Exit;
    end
    else if (not (Dispatcher is TJSONString)) or (Dispatcher.AsString<>DispatchUser) then Exit;
    Checksum:=Plan.Get('checksum','');
    Result:=(Body.Get('activityId','')=ActivityId) and
      (Body.Get('activityHash','')=ActivityHash) and IsRecoveryDigest(Checksum) and
      (CanonicalTypedDocumentHash(Stored,'plan')=Checksum);
    if Result then SupportedPlan:=SupportedRecoveryPlan(Body.Arrays['recipients']);
  finally Plan.Free;end;
end;

function NotificationRecoveryRows(Db:TWLDb; Email:Boolean; const Search:string;
  Offset, Limit:Integer; out Header:string; Total:PInt64=nil):TWLRows;
var Raw,Tbl,Controls,Jobs,Sql,Filter,Activities,CellTable,PlanTable,ActivityTable,ActivityHash,DispatchUser:string;
  Row:TWLRow; PlanRows,CountRows:TWLRows; I:Integer; SupportedPlan:Boolean;
begin
  Result:=nil;
  if Total<>nil then Total^:=0;
  Filter:=Q(UTF8Lower(Copy(Trim(Search),1,100)));
  if Email then
  begin
    Header:='user id,username,paused,queued,retrying,failed,attempts,failure counts,oldest at,next attempt at,changed at,changed by';
    Jobs:='SELECT NULL AS uid,NULL AS state,0 AS attempts,NULL AS created,NULL AS nextAt,NULL AS reason WHERE 0';
    if CollectionTable(Db,'notificationEmailJobs',Raw,Tbl) then
      Jobs:='SELECT json_extract(_ferretdb_sjson,''$.userId'') AS uid,json_extract(_ferretdb_sjson,''$.state'') AS state,'+
        'CAST(COALESCE(json_extract(_ferretdb_sjson,''$.attempts''),0) AS INTEGER) AS attempts,'+
        'json_extract(_ferretdb_sjson,''$.createdAt'') AS created,json_extract(_ferretdb_sjson,''$.nextAttemptAt'') AS nextAt,json_extract(_ferretdb_sjson,''$.lastFailure'') AS reason FROM '+Tbl;
    Controls:='SELECT NULL AS uid,0 AS paused,NULL AS changed,NULL AS actor,NULL AS action WHERE 0';
    if CollectionTable(Db,'notificationEmailControls',Raw,Tbl) then
      Controls:='SELECT json_extract(_ferretdb_sjson,''$._id'') AS uid,json_type(_ferretdb_sjson,''$.paused'')=''true'' AS paused,'+
        'json_extract(_ferretdb_sjson,''$.changedAt'') AS changed,json_extract(_ferretdb_sjson,''$.changedBy'') AS actor,'+
        'json_extract(_ferretdb_sjson,''$.lastAction'') AS action FROM '+Tbl;
    Sql:='WITH jobs AS ('+Jobs+'), controls AS ('+Controls+'), queued AS ('+
      'SELECT uid,count(*) AS total,sum(state=''pending'' AND attempts>0) AS retrying,sum(state=''failed'') AS failed,'+
      'max(attempts) AS attempts,min(created) AS oldest,min(nextAt) AS nextAt FROM jobs '+
      'WHERE uid<>'''' AND state IN (''pending'',''failed'') GROUP BY uid), recipients AS ('+
      'SELECT uid FROM queued UNION SELECT uid FROM controls WHERE paused AND uid<>''''), failures AS ('+
      'SELECT uid,group_concat(reason||'': ''||n,''; '') AS counts FROM ('+
      'SELECT uid,reason,count(*) AS n FROM jobs WHERE state IN (''pending'',''failed'') AND reason IN ('+
      '''smtp-temporary'',''smtp-rejected'',''smtp-authentication'',''smtp-configuration'',''recipient-unavailable'','+
      '''delivery-unconfirmed'',''acknowledgement-failed'',''delivery-failed'',''retry-limit'') GROUP BY uid,reason ORDER BY reason) GROUP BY uid) '+
      'SELECT r.uid,COALESCE(u.username,''''),CASE WHEN c.paused THEN ''yes'' ELSE ''no'' END,'+
      'COALESCE(q.total,0),COALESCE(q.retrying,0),COALESCE(q.failed,0),COALESCE(q.attempts,0),f.counts,'+
      'strftime(''%Y-%m-%dT%H:%M:%fZ'',q.oldest/1000.0,''unixepoch''),'+
      'CASE WHEN NOT COALESCE(c.paused,0) THEN strftime(''%Y-%m-%dT%H:%M:%fZ'',q.nextAt/1000.0,''unixepoch'') END,'+
      'strftime(''%Y-%m-%dT%H:%M:%fZ'',c.changed/1000.0,''unixepoch''),c.actor,CASE WHEN c.action IN (''pause'',''resume'',''retry'',''cancel'') THEN c.action END '+
      'FROM recipients r LEFT JOIN queued q ON q.uid=r.uid LEFT JOIN controls c ON c.uid=r.uid '+
      'LEFT JOIN failures f ON f.uid=r.uid LEFT JOIN users u ON u.id=r.uid WHERE instr(lower(r.uid),'+Filter+')>0 ORDER BY r.uid';
  end
  else
  begin
    Header:='intent id,activity id,board id,card id,created at,status,paused';
    if not CollectionTable(Db,'activityNotificationIntents',Raw,Tbl) then Exit;
    Controls:='SELECT NULL AS uid,0 AS paused,NULL AS revision,0 AS cancelled WHERE 0';
    if CollectionTable(Db,'activityNotificationControls',Raw,Jobs) then
      Controls:='SELECT json_extract(_ferretdb_sjson,''$._id'') AS uid,'+
        'count(*)=1 AND max(json_type(_ferretdb_sjson,''$.paused'')=''true'') AS paused,'+
        'CASE WHEN count(*)=1 THEN max('+ActivityControlRevisionSQL+') END AS revision,'+
        'count(*)=1 AND max(json_type(_ferretdb_sjson,''$.cancelled'')=''true'') AS cancelled FROM '+Jobs+' GROUP BY uid';
    Jobs:='SELECT NULL AS uid,NULL AS expires WHERE 0';
    if CollectionTable(Db,'activityNotificationLeases',Raw,CellTable) then
      Jobs:='SELECT json_extract(_ferretdb_sjson,''$._id'') AS uid,'+
        'max(json_extract(_ferretdb_sjson,''$.expiresAt'')) AS expires FROM '+CellTable+' GROUP BY uid';
    ActivityTable:='';
    Activities:='SELECT NULL AS uid,NULL AS doc WHERE 0';
    if CollectionTable(Db,'activities',Raw,ActivityTable) then
      Activities:='SELECT json_extract(_ferretdb_sjson,''$._id'') AS uid,json(_ferretdb_sjson) AS doc FROM '+ActivityTable;
    Sql:='WITH controls AS ('+Controls+'), leases AS ('+Jobs+'), activities AS ('+Activities+'), intents AS ('+
      'SELECT json_extract(_ferretdb_sjson,''$._id'') AS uid,json_extract(_ferretdb_sjson,''$.state'') AS state,'+
      'COALESCE(json_extract(_ferretdb_sjson,''$.activity._id''),json_extract(_ferretdb_sjson,''$.activityId'')) AS activity,'+
      'COALESCE(json_extract(_ferretdb_sjson,''$.activity.boardId''),json_extract(_ferretdb_sjson,''$.boardId'')) AS board,'+
      'COALESCE(json_extract(_ferretdb_sjson,''$.activity.cardId''),json_extract(_ferretdb_sjson,''$.cardId'')) AS card,'+
      'json_extract(_ferretdb_sjson,''$.activityHash'') AS activityHash,json_extract(_ferretdb_sjson,''$.dispatchUserId'') AS dispatchUser,'+
      'CASE WHEN json_extract(_ferretdb_sjson,''$.version'')=1 AND json_type(_ferretdb_sjson,''$.writerId'')=''text'' '+
      'AND length(json_extract(_ferretdb_sjson,''$.writerId'')) BETWEEN 1 AND 1024 '+
      'AND (COALESCE(json_type(_ferretdb_sjson,''$.dispatchUserId''),''null'')=''null'' OR '+
      '(json_type(_ferretdb_sjson,''$.dispatchUserId'')=''text'' AND length(json_extract(_ferretdb_sjson,''$.dispatchUserId'')) BETWEEN 1 AND 1024)) '+
      'THEN 1 ELSE 0 END AS validMetadata,'+
      'COALESCE(json_extract(_ferretdb_sjson,''$.activity.createdAt''),json_extract(_ferretdb_sjson,''$.createdAt'')) AS created,json(_ferretdb_sjson) AS doc FROM '+Tbl+') '+
      'SELECT i.uid,'+
      'CASE WHEN i.state=''cancelled'' THEN json_extract(i.doc,''$.activityId'') ELSE i.activity END,'+
      'CASE WHEN i.state=''cancelled'' THEN json_extract(i.doc,''$.boardId'') ELSE i.board END,'+
      'CASE WHEN i.state=''cancelled'' THEN json_extract(i.doc,''$.cardId'') ELSE i.card END,'+
      'strftime(''%Y-%m-%dT%H:%M:%fZ'',(CASE WHEN i.state=''cancelled'' THEN json_extract(i.doc,''$.createdAt'') ELSE i.created END)/1000.0,''unixepoch''),'+
      'CASE WHEN c.uid IS NOT NULL AND c.revision IS NULL THEN ''invalid'' '+
      'WHEN i.state=''cancelled'' OR c.cancelled THEN ''cancelled'' '+
      'WHEN l.expires>CAST((julianday(''now'')-2440587.5)*86400000 AS INTEGER) THEN ''processing'' '+
      'WHEN NOT EXISTS(SELECT 1 FROM activities a WHERE a.uid=i.activity) THEN ''missing'' ELSE ''pending'' END,'+
      'CASE WHEN c.paused OR c.cancelled OR i.state=''cancelled'' THEN ''yes'' ELSE ''no'' END,i.activityHash,i.dispatchUser,(SELECT a.doc FROM activities a WHERE a.uid=i.activity LIMIT 1),i.validMetadata,CASE WHEN c.uid IS NULL THEN 0 ELSE c.revision END,i.doc FROM intents i '+
      'LEFT JOIN controls c ON c.uid=i.uid LEFT JOIN leases l ON l.uid=i.uid WHERE i.state IN (''pending'',''cancelled'') AND (instr(lower(i.uid),'+Filter+')>0 OR instr(lower(i.activity),'+Filter+')>0 OR '+
      'instr(lower(i.board),'+Filter+')>0 OR instr(lower(i.card),'+Filter+')>0 OR '+
      'instr(lower(json_extract(i.doc,''$.activityId'')),'+Filter+')>0 OR '+
      'instr(lower(json_extract(i.doc,''$.boardId'')),'+Filter+')>0 OR '+
      'instr(lower(json_extract(i.doc,''$.cardId'')),'+Filter+')>0) ORDER BY i.uid';
  end;
  if Total<>nil then
  begin
    CountRows:=Db.Query('SELECT count(*) FROM ('+Sql+');');
    if Length(CountRows)=1 then Total^:=StrToInt64(CountRows[0][0]);
    Offset:=Min(Int64(Offset),Max(Int64(0),(Total^-1) div Limit)*Limit);
  end;
  Result:=Db.Query(Sql+' LIMIT '+IntToStr(Limit)+' OFFSET '+IntToStr(Offset)+';');
  if Email then Exit;
  if not CollectionTable(Db,'activityNotificationPlans',Raw,PlanTable) then PlanTable:='';
  for I:=0 to High(Result) do
  begin
    Row:=Result[I];
    SupportedPlan:=False;
    ActivityHash:=Row[7];
    DispatchUser:=Row[8];
    if (Row[5]<>'cancelled') and ((Row[10]<>'1') or (Row[1]='') or (Length(Row[1])>1024) or
      not IsRecoveryDigest(ActivityHash) or (Row[0]<>HistoryBoardKey('activity-notification-intent',Row[1]))) then
      Row[5]:='invalid';
    if (Row[5]<>'cancelled') and (Row[5]<>'invalid') then
      try
        if CanonicalTypedDocumentHash(Row[12],'activity')<>ActivityHash then Row[5]:='invalid';
      except Row[5]:='invalid';end;
    if not IsRecoveryDigest(Row[0]) then Row[0]:='';
    if Row[5]='pending' then
      try
        if CanonicalTypedDocumentHash(Row[9])<>ActivityHash then Row[5]:='changed'
        else
        begin
          PlanRows:=nil;
          if PlanTable<>'' then
            PlanRows:=Db.Query('SELECT json(_ferretdb_sjson) FROM '+PlanTable+
              ' WHERE json_extract(_ferretdb_sjson,''$._id'')='+Q(HistoryBoardKey('activity-notification-plan',Row[1]))+' LIMIT 2;');
          if Length(PlanRows)=0 then Row[5]:='preparing';
          if Length(PlanRows)=0 then SupportedPlan:=True
          else if (Length(PlanRows)>1) or
            not ValidActivityRecoveryPlan(PlanRows[0][0],Row[1],ActivityHash,DispatchUser,SupportedPlan) then
            Row[5]:='inconsistent';
        end;
      except Row[5]:='invalid';end;
    if (Row[0]='') or (Row[5]='invalid') or (Row[5]='processing') or (Row[5]='cancelled') or
      (StrToInt64Def(Row[11],-1)<0) or (StrToInt64Def(Row[11],-1)>=9007199254740991) then Row[11]:='';
    Row[7]:=Row[11];
    SetLength(Row,9);
    Row[8]:=IfThen(((Row[5]='pending') or (Row[5]='preparing')) and (Row[6]='no') and (Row[7]<>'') and SupportedPlan,'yes','no');
    Result[I]:=Row;
  end;
end;

function NotificationRecoveryReport(Db:TWLDb; Email:Boolean; const Search:string; Page:Integer):TJSONObject;
const PageSize=10;
  EmailDates:array[8..11] of string=('oldest','nextAttemptAt','changedAt','changedBy');
var Header,Failure:string; Total:Int64; Rows:TWLRows; Row:TWLRow;
  Items,Failures:TJSONArray; Item:TJSONObject; I,Sep:Integer;
  procedure Optional(const Key,Value:string);
  begin
    if Value='' then Item.Add(Key,TJSONNull.Create) else Item.Add(Key,Value);
  end;
begin
  Rows:=NotificationRecoveryRows(Db,Email,Search,(Page-1)*PageSize,PageSize,Header,@Total);
  Items:=TJSONArray.Create;
  Result:=TJSONObject.Create(['total',Total,'page',Min(Int64(Page),Max(Int64(1),(Total+PageSize-1) div PageSize))]);
  Result.Add('rows',Items);
  for Row in Rows do
  begin
    Item:=TJSONObject.Create;
    Items.Add(Item);
    if Email then
    begin
      Item.Add('userId',Row[0]);
      Item.Add('username',Row[1]);
      Item.Add('paused',Row[2]='yes');
      Item.Add('queued',StrToInt64Def(Row[3],0));
      Item.Add('retrying',StrToInt64Def(Row[4],0));
      Item.Add('failed',StrToInt64Def(Row[5],0));
      Item.Add('attempts',StrToInt64Def(Row[6],0));
      Failures:=TJSONArray.Create;
      Item.Add('failures',Failures);
      for Failure in Row[7].Split(['; ']) do
      begin
        Sep:=Pos(': ',Failure);
        if Sep>0 then Failures.Add(TJSONObject.Create(['reason',Copy(Failure,1,Sep-1),
          'count',StrToInt64Def(Copy(Failure,Sep+2,MaxInt),0)]));
      end;
      for I:=Low(EmailDates) to High(EmailDates) do Optional(EmailDates[I],Row[I]);
      Optional('lastAction',Row[12]);
    end
    else
    begin
      Item.Add('intentId',Row[0]);
      Item.Add('activityId',Row[1]);
      Item.Add('boardId',Row[2]);
      Item.Add('cardId',Row[3]);
      Optional('createdAt',Row[4]);
      Item.Add('status',Row[5]);
      Item.Add('paused',Row[6]='yes');
      Item.Add('canRetry',Row[8]='yes');
      Item.Add('canControl',Row[7]<>'');
      if Row[7]='' then Optional('controlRevision','')
      else Item.Add('controlRevision',StrToInt64(Row[7]));
    end;
  end;
end;

function ControlEmailRecovery(Db:TWLDb; const Actor:string; Args:TJSONObject; out Answer:string):Integer;
var Recipient,Action,RequestId,Raw,UserTbl,ControlRaw,ControlTbl,CommandRaw,CommandTbl,
  LeaseTbl,LeaseQuery,JobTbl,Scope,Guard,Previous,CommandScope,Sql,Value,StampText,JobValue,JobState,JobScope,Hints:string;
  Rows,Jobs:TWLRows; Job:TWLRow; Doc:TJSONObject; Identity:TJSONArray; IdentityHash:string; Stamp,Generation:Int64; C:Char;
  function Fail(Code:Integer; const Reason:string):Integer;
  begin
    Answer:='{"error":"'+Reason+'"}';
    Result:=Code;
  end;
  function Success(const Status:string):Integer;
  begin
    Answer:='{"result":{"status":"'+Status+'"}}';
    Result:=200;
  end;
begin
  Recipient:=Args.Get('userId','');
  Action:=Args.Get('action','');
  RequestId:=Args.Get('requestId','');
  if (Args.Count<>3) or not (Args.Find('userId') is TJSONString) or
    not (Args.Find('action') is TJSONString) or not (Args.Find('requestId') is TJSONString) or
    (Recipient='') or (Length(Recipient)>200) or (Pos(#0,Recipient)>0) or
    not MatchStr(Action,['pause','resume','cancel','retry']) or (Length(RequestId)<20) or (Length(RequestId)>64) then
    Exit(Fail(400,'email-recovery-failed'));
  for C in RequestId do
    if not (C in ['a'..'z','A'..'Z','0'..'9','-','_']) then Exit(Fail(400,'email-recovery-failed'));
  if not CollectionTable(Db,'users',Raw,UserTbl) then Exit(Fail(403,'not-authorized'));
  if not EnsureSharedCollection(Db,'notificationEmailControls') or not EnsureSharedCollection(Db,'notificationEmailCommands') or
    not CollectionTable(Db,'notificationEmailControls',ControlRaw,ControlTbl) or
    not CollectionTable(Db,'notificationEmailCommands',CommandRaw,CommandTbl) then
    Exit(Fail(409,'email-recovery-failed'));
  Scope:='json_extract(_ferretdb_sjson,''$._id'')='+Q(Recipient);
  CommandScope:='json_extract(_ferretdb_sjson,''$._id'')='+Q(RequestId);
  Identity:=TJSONArray.Create([Recipient,Action,Actor]);
  try IdentityHash:=Sha256Hex(CanonicalHistoryValue(Identity));finally Identity.Free;end;
  Rows:=Db.Query('SELECT json(_ferretdb_sjson) FROM '+CommandTbl+' WHERE '+CommandScope+' LIMIT 2;');
  if Length(Rows)>1 then Exit(Fail(409,'email-recovery-failed'));
  if Length(Rows)=1 then
  begin
    Doc:=DocumentJson(Rows[0][0]);
    try
      Value:=Doc.Get('status','');
      if (Value='completed') or (Value='superseded') then
      begin
        if Doc.Find('compactReceiptVersion')<>nil then
        begin
          if (Doc.Count=4) and (Doc.Get('compactReceiptVersion',0)=1) and
            (Doc.Get('identityHash','')=IdentityHash) then Exit(Success(Value));
        end
        else if (Doc.Get('userId','')=Recipient) and (Doc.Get('action','')=Action) and
          (Doc.Get('actorId','')=Actor) then Exit(Success(Value));
      end;
    finally Doc.Free;end;
    Exit(Fail(409,'email-recovery-failed'));
  end;
  Stamp:=DateTimeToUnix(Now,False)*1000+MilliSecondOf(Now);
  StampText:=IntToStr(Stamp);
  Guard:='EXISTS(SELECT 1 FROM '+UserTbl+' WHERE json_extract(_ferretdb_sjson,''$._id'')='+Q(Actor)+
    ' AND json_type(_ferretdb_sjson,''$.isAdmin'')=''true'' AND COALESCE(json_type(_ferretdb_sjson,''$.loginDisabled''),'''')<>''true'')'+
    ' AND NOT EXISTS(SELECT 1 FROM '+CommandTbl+' WHERE '+CommandScope+')';
  LeaseQuery:='';
  if CollectionTable(Db,'notificationEmailLeases',Raw,LeaseTbl) then
  begin
    LeaseQuery:='SELECT 1 FROM '+LeaseTbl+' WHERE '+Scope+
      ' AND json_extract(_ferretdb_sjson,''$.expiresAt'')>'+StampText;
    Guard:=Guard+' AND NOT EXISTS('+LeaseQuery+')';
  end;
  Rows:=Db.Query('SELECT json(_ferretdb_sjson) FROM '+ControlTbl+' WHERE '+Scope+' LIMIT 2;');
  if Length(Rows)>1 then Exit(Fail(409,'email-recovery-failed'));
  Previous:='';
  if Length(Rows)=1 then Previous:=Rows[0][0];
  if Previous='' then Doc:=TJSONObject.Create(['_id',Recipient])
  else Doc:=ExactObject(PlainDocument(Previous));
  try
    Generation:=Doc.Get('generation',Int64(0));
    if (Generation<0) or (Generation>=9007199254740991) then Exit(Fail(409,'email-recovery-failed'));
    Inc(Generation);
    for Value in ['generation','lastRequestId','lastAction','changedAt','changedBy'] do
      if Doc.Find(Value)<>nil then Doc.Delete(Value);
    Doc.Add('generation',Generation);
    Doc.Add('lastRequestId',RequestId);
    Doc.Add('lastAction',Action);
    Doc.Add('changedAt',Stamp);
    Doc.Add('changedBy',Actor);
    if MatchStr(Action,['pause','resume']) then
    begin
      if Doc.Find('paused')<>nil then Doc.Delete('paused');
      Doc.Add('paused',Action='pause');
    end;
    if Action='cancel' then
    begin
      Stamp:=Max(Stamp,Doc.Get('cancelBefore',Int64(0)));
      if Doc.Find('cancelBefore')<>nil then Doc.Delete('cancelBefore');
      Doc.Add('cancelBefore',Stamp);
      Stamp:=StrToInt64(StampText);
    end;
    Generation:=Doc.Get(Action+'Count',Int64(0));
    if Doc.Find(Action+'Count')<>nil then Doc.Delete(Action+'Count');
    Doc.Add(Action+'Count',Generation+1);
    Value:=Literal(ControlRaw,TypedDocument(Doc.AsJSON,Previous,'{"changedAt":"date","cancelBefore":"date"}'));
    Generation:=Doc.Get('generation',Int64(0));
  finally Doc.Free;end;
  if Previous='' then
    Sql:='INSERT INTO '+ControlTbl+'(_ferretdb_sjson) SELECT '+Value+
      ' WHERE NOT EXISTS(SELECT 1 FROM '+ControlTbl+' WHERE '+Scope+') AND '+Guard
  else
    Sql:='UPDATE '+ControlTbl+' SET _ferretdb_sjson='+Value+
      ' WHERE '+Scope+' AND json(_ferretdb_sjson)='+Q(Previous)+' AND '+Guard;
  Sql:=Sql+'; SELECT CASE WHEN changes()=1 THEN 1 ELSE json(''Email control changed'') END;';
  if (Action<>'pause') and CollectionTable(Db,'notificationEmailJobs',Raw,JobTbl) then
  begin
    JobState:='=''pending''';
    if Action='cancel' then JobState:=' IN (''pending'',''failed'')'
    else if Action='retry' then JobState:='=''failed''';
    JobScope:='json_extract(_ferretdb_sjson,''$.userId'')='+Q(Recipient)+
      ' AND json_extract(_ferretdb_sjson,''$.state'')'+JobState+
      ' AND json_extract(_ferretdb_sjson,''$.createdAt'')<='+StampText;
    Jobs:=Db.Query('SELECT json(_ferretdb_sjson) FROM '+JobTbl+' WHERE '+JobScope+';');
    for Job in Jobs do
    begin
      Doc:=ExactObject(PlainDocument(Job[0]));
      try
        if Action='cancel' then
        begin
          for Value in ['html','text','subject','language','cardId','nextAttemptAt','lastFailure','failedAt','finishedAt','state'] do
            if Doc.Find(Value)<>nil then Doc.Delete(Value);
          Doc.Add('state','cancelled');
          Doc.Add('finishedAt',Stamp);
          Hints:='{"finishedAt":"date"}';
        end
        else
        begin
          if Doc.Find('nextAttemptAt')<>nil then Doc.Delete('nextAttemptAt');
          Doc.Add('nextAttemptAt',Stamp);
          Hints:='{"nextAttemptAt":"date"}';
          if Action='retry' then
          begin
            for Value in ['state','cycleAttempts','retryRequestId','failedAt','lastFailure','attemptId'] do
              if Doc.Find(Value)<>nil then Doc.Delete(Value);
            Doc.Add('state','pending');
            Doc.Add('cycleAttempts',0);
            Doc.Add('retryRequestId',RequestId);
          end;
        end;
        JobValue:=Literal(Raw,TypedDocument(Doc.AsJSON,Job[0],Hints));
      finally Doc.Free;end;
      Sql:=Sql+' UPDATE '+JobTbl+' SET _ferretdb_sjson='+JobValue+' WHERE json(_ferretdb_sjson)='+Q(Job[0])+
        '; SELECT CASE WHEN changes()=1 THEN 1 ELSE json(''Email job changed'') END;';
    end;
  end;
  Doc:=TJSONObject.Create(['_id',RequestId,'userId',Recipient,'action',Action,'actorId',Actor,
    'cutoff',Stamp,'finishedAt',Stamp,'generation',Generation,'status','completed']);
  try
    Sql:=Sql+' INSERT INTO '+CommandTbl+'(_ferretdb_sjson) VALUES('+
      Literal(CommandRaw,TypedDocument(Doc.AsJSON,'','{"cutoff":"date","finishedAt":"date"}'))+');';
  finally Doc.Free;end;
  if not Db.Exec('BEGIN IMMEDIATE; '+Sql+' COMMIT;') then
  begin
    Db.Exec('ROLLBACK;');
    if (LeaseQuery<>'') and (Length(Db.Query(LeaseQuery+' LIMIT 1;'))>0) then
      Exit(Fail(409,'email-recovery-busy'));
    Exit(Fail(409,'email-recovery-failed'));
  end;
  Result:=Success('completed');
end;

function ControlActivityRecovery(Db:TWLDb; const Actor:string; Args:TJSONObject; Cancel:Boolean; out Answer:string):Integer;
var Intent,RequestId,Raw,Tbl,IntentTable,LeaseTable,LeaseQuery,UserTable,Previous,Scope,Guard,Sql,CompactSql,IntentRaw,Receipt,ActivityId,Key,ActivityHash,PlanRaw,PlanTbl,PlanId,PlanScope,Checksum,PlanReceipt:string;
  Expected,Revision,Stamp:Int64; PauseField:TJSONData; Paused:Boolean; Rows,Plans:TWLRows; Doc,IntentDoc,Activity,Plan,Body:TJSONObject; Field:TJSONData; C:Char;
  function Fail(Code:Integer; const Reason:string):Integer;
  begin
    Answer:='{"error":"'+Reason+'"}';
    Result:=Code;
  end;
  function Success:Integer;
  begin
    Answer:='{"result":{"revision":'+IntToStr(Expected+1)+',"paused":'+IfThen(Paused,'true','false')+IfThen(Cancel,',"cancelled":true','')+'}}';
    Result:=200;
  end;
begin
  Intent:=Args.Get('intentId','');
  RequestId:=Args.Get('requestId','');
  PauseField:=Args.Find('paused');
  Paused:=Cancel or ((PauseField is TJSONBoolean) and PauseField.AsBoolean);
  if (Args.Count<>IfThen(Cancel,3,4)) or not IsRecoveryDigest(Intent) or (Length(RequestId)<16) or
    (Length(RequestId)>128) or (not Cancel and not (PauseField is TJSONBoolean)) or
    (Args.Find('expectedRevision')=nil) or (Args.Find('expectedRevision').JSONType<>jtNumber) or
    not TryStrToInt64(Args.Find('expectedRevision').AsJSON,Expected) or
    (Expected<0) or (Expected>=9007199254740991) then Exit(Fail(400,'Match.Error'));
  for C in RequestId do
    if not (C in ['a'..'z','A'..'Z','0'..'9','-','_']) then Exit(Fail(400,'Match.Error'));
  if not CollectionTable(Db,'activityNotificationIntents',IntentRaw,IntentTable) then
    Exit(Fail(409,'activity-recovery-control-conflict'));
  if not CollectionTable(Db,'users',Raw,UserTable) then Exit(Fail(403,'not-authorized'));
  if not EnsureSharedCollection(Db,'activityNotificationControls') or
    not CollectionTable(Db,'activityNotificationControls',Raw,Tbl) then
    Exit(Fail(409,'activity-recovery-control-conflict'));
  Scope:='json_extract(_ferretdb_sjson,''$._id'')='+Q(Intent);
  Stamp:=DateTimeToUnix(Now,False)*1000+MilliSecondOf(Now);
  Guard:='EXISTS(SELECT 1 FROM '+UserTable+' WHERE json_extract(_ferretdb_sjson,''$._id'')='+Q(Actor)+
    ' AND json_type(_ferretdb_sjson,''$.isAdmin'')=''true'' AND COALESCE(json_type(_ferretdb_sjson,''$.loginDisabled''),'''')<>''true'')';
  LeaseQuery:='';
  if CollectionTable(Db,'activityNotificationLeases',Previous,LeaseTable) then
  begin
    LeaseQuery:='SELECT 1 FROM '+LeaseTable+' WHERE '+Scope+
      ' AND json_extract(_ferretdb_sjson,''$.expiresAt'')>'+IntToStr(Stamp);
    Guard:=Guard+' AND NOT EXISTS('+LeaseQuery+')';
  end;
  Rows:=Db.Query('SELECT json(_ferretdb_sjson),'+ActivityControlRevisionSQL+' FROM '+Tbl+' WHERE '+Scope+' LIMIT 2;');
  if Length(Rows)>1 then Exit(Fail(409,'activity-recovery-control-conflict'));
  Previous:='';
  Revision:=0;
  if Length(Rows)=1 then
  begin
    if not TryStrToInt64(Rows[0][1],Revision) then Exit(Fail(409,'activity-recovery-control-conflict'));
    Previous:=Rows[0][0];
    Doc:=DocumentJson(Previous);
    try
      if Doc.Get('requestId','')=RequestId then
      begin
        if (Revision=Expected+1) and (Doc.Get('actorId','')=Actor) and (Doc.Get('paused',not Paused)=Paused) and (Doc.Get('cancelled',False)=Cancel) then
          Exit(Success);
        Exit(Fail(409,'activity-recovery-control-conflict'));
      end;
      if Doc.Get('cancelled',False) then Exit(Fail(409,'activity-recovery-control-conflict'));
    finally Doc.Free;end;
  end;
  if Revision<>Expected then Exit(Fail(409,'activity-recovery-control-conflict'));
  Guard:=Guard+' AND EXISTS(SELECT 1 FROM '+IntentTable+' WHERE '+Scope+
    ' AND json_extract(_ferretdb_sjson,''$.state'')=''pending'')';
  Doc:=TJSONObject.Create(['_id',Intent,'revision',Expected+1,'paused',Paused,
    'requestId',RequestId,'actorId',Actor,'changedAt',Stamp]);
  try
    if Cancel then Doc.Add('cancelled',True);
    Sql:=Literal(Raw,TypedDocument(Doc.AsJSON,'','{"changedAt":"date"}'));
  finally Doc.Free;end;
  if Previous='' then
    Sql:='INSERT INTO '+Tbl+'(_ferretdb_sjson) SELECT '+Sql+' WHERE NOT EXISTS(SELECT 1 FROM '+Tbl+' WHERE '+Scope+') AND '+Guard
  else
    Sql:='UPDATE '+Tbl+' SET _ferretdb_sjson='+Sql+' WHERE '+Scope+' AND json(_ferretdb_sjson)='+Q(Previous)+' AND '+Guard;
  CompactSql:='';
  if Cancel then
  begin
    Rows:=Db.Query('SELECT json(_ferretdb_sjson) FROM '+IntentTable+' WHERE '+Scope+' LIMIT 2;');
    if Length(Rows)<>1 then Exit(Fail(409,'activity-recovery-control-conflict'));
    try
      IntentDoc:=ExactObject(PlainDocument(Rows[0][0]));
      try
        Activity:=IntentDoc.Objects['activity'];
        ActivityId:=Activity.Get('_id','');
        ActivityHash:=IntentDoc.Get('activityHash','');
        if (ActivityId='') or (HistoryBoardKey('activity-notification-intent',ActivityId)<>Intent) or
          not IsRecoveryDigest(ActivityHash) or
          (CanonicalTypedDocumentHash(Rows[0][0],'activity')<>ActivityHash) then
          Exit(Fail(409,'activity-recovery-control-conflict'));
        Field:=Activity.Find('createdAt');
        if (Field=nil) or (Field.JSONType<>jtNumber) then Exit(Fail(409,'activity-recovery-control-conflict'));
        Doc:=TJSONObject.Create(['_id',Intent,'activityId',ActivityId,'activityHash',IntentDoc.Get('activityHash',''),
          'state','cancelled','version',1,'writerId',IntentDoc.Get('writerId','')]);
        try
          Doc.Add('createdAt',Field.Clone);
          for Key in ['boardId','cardId'] do
          begin
            Field:=Activity.Find(Key);
            if (Field is TJSONString) and (Length(Field.AsString)<=1024) then Doc.Add(Key,Field.Clone)
            else Doc.Add(Key,TJSONNull.Create);
          end;
          Field:=IntentDoc.Find('dispatchUserId');
          if Field is TJSONString then Doc.Add('dispatchUserId',Field.Clone)
          else Doc.Add('dispatchUserId',TJSONNull.Create);
          Receipt:=Literal(IntentRaw,TypedDocument(Doc.AsJSON,'','{"createdAt":"date"}'));
        finally Doc.Free;end;
      finally IntentDoc.Free;end;
    except Exit(Fail(409,'activity-recovery-control-conflict'));end;
    CompactSql:=' UPDATE '+IntentTable+' SET _ferretdb_sjson='+Receipt+' WHERE '+Scope+
      ' AND json(_ferretdb_sjson)='+Q(Rows[0][0])+
      '; SELECT CASE WHEN changes()=1 THEN 1 ELSE json(''Recovery intent changed'') END;';
    if not EnsureSharedCollection(Db,'activityNotificationPlans') or
      not CollectionTable(Db,'activityNotificationPlans',PlanRaw,PlanTbl) then
      Exit(Fail(409,'activity-recovery-control-conflict'));
    PlanId:=HistoryBoardKey('activity-notification-plan',ActivityId);
    PlanScope:='json_extract(_ferretdb_sjson,''$._id'')='+Q(PlanId);
    Plans:=Db.Query('SELECT json(_ferretdb_sjson) FROM '+PlanTbl+' WHERE '+PlanScope+' LIMIT 2;');
    if Length(Plans)>1 then Exit(Fail(409,'activity-recovery-control-conflict'));
    Checksum:='';
    if Length(Plans)=1 then
      try
        Plan:=DocumentJson(Plans[0][0]);
        try
          Checksum:=Plan.Get('checksum','');
          if Plan.Get('cancelled',False) then
          begin
            if (Plan.Get('compactReceiptVersion',0)<>1) or (Plan.Find('plan')<>nil) or
              (Plan.Get('activityHash','')<>ActivityHash) then Exit(Fail(409,'activity-recovery-control-conflict'));
          end
          else
          begin
            Body:=Plan.Objects['plan'];
            if (Body.Get('activityId','')<>ActivityId) or (Body.Get('activityHash','')<>ActivityHash) or
              not IsRecoveryDigest(Checksum) or (CanonicalTypedDocumentHash(Plans[0][0],'plan')<>Checksum) then
              Exit(Fail(409,'activity-recovery-control-conflict'));
          end;
        finally Plan.Free;end;
      except Exit(Fail(409,'activity-recovery-control-conflict'));end;
    Doc:=TJSONObject.Create(['_id',PlanId,'activityHash',ActivityHash,'compactReceiptVersion',1,'cancelled',True]);
    try
      if Checksum='' then Doc.Add('checksum',TJSONNull.Create) else Doc.Add('checksum',Checksum);
      PlanReceipt:=Literal(PlanRaw,TypedDocument(Doc.AsJSON,'','{}'));
    finally Doc.Free;end;
    if Length(Plans)=0 then
      CompactSql:=CompactSql+' INSERT INTO '+PlanTbl+'(_ferretdb_sjson) SELECT '+PlanReceipt+
        ' WHERE NOT EXISTS(SELECT 1 FROM '+PlanTbl+' WHERE '+PlanScope+');'
    else
      CompactSql:=CompactSql+' UPDATE '+PlanTbl+' SET _ferretdb_sjson='+PlanReceipt+
        ' WHERE '+PlanScope+' AND json(_ferretdb_sjson)='+Q(Plans[0][0])+';';
    CompactSql:=CompactSql+' SELECT CASE WHEN changes()=1 THEN 1 ELSE json(''Recovery plan changed'') END;';
  end;
  if not Db.Exec('BEGIN IMMEDIATE; '+Sql+
    '; SELECT CASE WHEN changes()=1 THEN 1 ELSE json(''Recovery control changed'') END;'+CompactSql+' COMMIT;') then
  begin
    Db.Exec('ROLLBACK;');
    if (LeaseQuery<>'') and (Length(Db.Query(LeaseQuery+' LIMIT 1;'))>0) then
      Exit(Fail(409,'activity-recovery-busy'));
    Exit(Fail(409,'activity-recovery-control-conflict'));
  end;
  Result:=Success;
end;

function ActivityRecoveryAdminGuard(Db:TWLDb; const Actor:string):string;
var Raw,Users:string;
begin
  if not CollectionTable(Db,'users',Raw,Users) then Exit('0');
  Result:='(SELECT count(*) FROM '+Users+' WHERE json_extract(_ferretdb_sjson,''$._id'')='+Q(Actor)+
    ' AND json_type(_ferretdb_sjson,''$.isAdmin'')=''true'' AND COALESCE(json_type(_ferretdb_sjson,''$.loginDisabled''),'''')<>''true'')=1';
end;

function RecoveryPreference(Db:TWLDb; const BoardId,Service:string):string;
var Raw,TableName,BoardPref,DefaultPref:string;
begin
  BoardPref:='NULL';
  DefaultPref:='NULL';
  if (BoardId<>'') and CollectionTable(Db,'boards',Raw,TableName) then
    BoardPref:='(SELECT CASE json_type(_ferretdb_sjson,''$.notifyOverrideTray'') WHEN ''true'' THEN 1 WHEN ''false'' THEN 0 END FROM '+
      TableName+' WHERE json_extract(_ferretdb_sjson,''$._id'')='+Q(BoardId)+' LIMIT 1)';
  if CollectionTable(Db,'settings',Raw,TableName) then
    DefaultPref:='(SELECT CASE json_type(_ferretdb_sjson,''$.notifyDefaultTray'') WHEN ''true'' THEN 1 WHEN ''false'' THEN 0 END FROM '+
      TableName+' LIMIT 1)';
  Result:='COALESCE(CASE json_type(CASE WHEN json_valid(profile_json) THEN profile_json ELSE ''{}'' END,'+
    '''$.notifyOverride'+Service+''') WHEN ''true'' THEN 1 WHEN ''false'' THEN 0 END,'+
    StringReplace(BoardPref,'notifyOverrideTray','notifyOverride'+Service,[])+','+
    StringReplace(DefaultPref,'notifyDefaultTray','notifyDefault'+Service,[])+',1)=1';
end;

function RecoveryMailConfigured(Db:TWLDb):Boolean;
var Url,Raw,TableName:string;
begin
  Url:=GetEnvironmentVariable('MAIL_URL');
  if Url<>'' then Exit(StartsStr('smtp://',Url) or StartsStr('smtps://',Url));
  Result:=CollectionTable(Db,'settings',Raw,TableName) and
    (Length(Db.Query('SELECT 1 FROM '+TableName+
      ' WHERE length(json_extract(_ferretdb_sjson,''$.mailServer.host''))>0 LIMIT 1;'))=1);
end;

function RecoveryClockMinute(const Value:string):Integer;
begin
  Result:=-1;
  if (Length(Value)<>5) or (Value[3]<>':') or
    not (Value[1] in ['0'..'2']) or not (Value[2] in ['0'..'9']) or (Copy(Value,1,2)>'23') or
    not (Value[4] in ['0'..'5']) or not (Value[5] in ['0'..'9']) then Exit;
  Result:=StrToInt(Copy(Value,1,2))*60+StrToInt(Copy(Value,4,2));
end;

function RecoveryEmailSetting(Db:TWLDb; const UserId,BoardId,Key:string;
  const Valid:array of string):string;
var Path,Raw,Tbl:string; Rows:TWLRows; Zone:TWLZone;
  function ValidValue(const Value:string):Boolean;
  begin
    if Key='timezone' then Exit(ReadZone(Value,Zone));
    if Key='dailyTime' then Exit(RecoveryClockMinute(Value)>=0);
    Result:=IndexStr(Value,Valid)>=0;
  end;
  function SharedValue(const Collection,Filter:string):string;
  var Values:TWLRows;
  begin
    Result:='';
    if not CollectionTable(Db,Collection,Raw,Tbl) then Exit;
    Values:=Db.Query('SELECT json_extract(_ferretdb_sjson,'+Q(Path)+') FROM '+Tbl+Filter+' LIMIT 1;');
    if Length(Values)=1 then Result:=Values[0][0];
  end;
begin
  Path:='$.notificationDelivery.email.'+Key;
  Result:='';
  Rows:=Db.Query('SELECT json_extract(profile_json,'+Q(Path)+') FROM users WHERE id='+Q(UserId)+';');
  if Length(Rows)=1 then Result:=Rows[0][0];
  if ValidValue(Result) then Exit;
  if BoardId<>'' then
  begin
    Result:=SharedValue('boards',' WHERE json_extract(_ferretdb_sjson,''$._id'')='+Q(BoardId));
    if ValidValue(Result) then Exit;
  end;
  Result:=SharedValue('settings','');
  if not ValidValue(Result) then Result:='';
end;

procedure RecoveryQuietHours(Db:TWLDb; const UserId,BoardId:string; out StartMinute,EndMinute:Integer);
const Path='$.notificationDelivery.email';
var Raw,Tbl:string; Rows:TWLRows;
  function ReadWindow(const Source,Document,Filter:string):Boolean;
  begin
    Rows:=Db.Query('SELECT json_extract('+Document+','+Q(Path+'.quietStart')+'),json_extract('+
      Document+','+Q(Path+'.quietEnd')+') FROM '+Source+Filter+' LIMIT 1;');
    Result:=(Length(Rows)=1) and (Rows[0][0]<>'');
    if Result then
    begin
      StartMinute:=RecoveryClockMinute(Rows[0][0]);
      EndMinute:=RecoveryClockMinute(Rows[0][1]);
    end;
  end;
begin
  StartMinute:=-1;
  EndMinute:=-1;
  if ReadWindow('users','profile_json',' WHERE id='+Q(UserId)) then Exit;
  if (BoardId<>'') and CollectionTable(Db,'boards',Raw,Tbl) and
    ReadWindow(Tbl,'_ferretdb_sjson',' WHERE json_extract(_ferretdb_sjson,''$._id'')='+Q(BoardId)) then Exit;
  if CollectionTable(Db,'settings',Raw,Tbl) then ReadWindow(Tbl,'_ferretdb_sjson','');
end;

function RecoveryEmailPlan(Db:TWLDb; Activity:TJSONObject; const UserId,Preference:string):TJSONData;
var Rows:TWLRows; Words:TWLTranslator; Language:TWLLanguage;
  BoardId,CardId,Subject,Body,GroupKey,Grouping,Schedule,DailyTime:string; Job:TJSONObject;
  Interval,Stamp,Due,Delay:Int64; Zone:TWLZone; QuietStart,QuietEnd:Integer;
begin
  BoardId:=Activity.Get('boardId','');
  CardId:=Activity.Get('cardId','');
  Rows:=Db.Query('SELECT json_extract(profile_json,''$.language'') FROM users WHERE id='+Q(UserId)+
    ' AND '+Preference+' AND EXISTS(SELECT 1 FROM user_emails WHERE userId=users.id AND address<>'''');');
  if Length(Rows)<>1 then Exit(TJSONNull.Create);
  Language:=ResolveLanguage('',Rows[0][0],'');
  Words:=TWLTranslator.Create(Language);
  try
    Subject:=Words.Text('act-activity-notify','Activity Notification');
    Body:=ActivityRows(Db,Words,BoardId,CardId,1,True,True,Activity.Get('_id',''),True);
  finally Words.Free;end;
  if Body='' then Body:=Subject;
  Job:=TJSONObject.Create(['userId',UserId,'eventId',Activity.Get('_id',''),
    'boardId',BoardId,'cardId',CardId,'language',Language.Tag,'subject',Subject,
    'text',Body,'html','<p>'+HtmlEncode(Body)+'</p>']);
  Grouping:=RecoveryEmailSetting(Db,UserId,BoardId,'grouping',['all','board','card','none']);
  GroupKey:='';
  if Grouping='none' then GroupKey:='single:'+Activity.Get('_id','')
  else if (Grouping='card') and (CardId<>'') then GroupKey:='card:'+CardId
  else if (Grouping='board') or (Grouping='card') then GroupKey:='board:'+BoardId;
  Schedule:=RecoveryEmailSetting(Db,UserId,BoardId,'schedule',['immediate','interval','daily']);
  Stamp:=DateTimeToUnix(Now,False)*1000+MilliSecondOf(Now);
  RecoveryQuietHours(Db,UserId,BoardId,QuietStart,QuietEnd);
  ReadZone(RecoveryEmailSetting(Db,UserId,BoardId,'timezone',[]),Zone);
  Due:=0;
  if Schedule='interval' then
  begin
    Interval:=60000*StrToInt64Def(RecoveryEmailSetting(Db,UserId,BoardId,'intervalMinutes',
      ['5','10','15','30','60','120','240','480','720','1440']),60);
    Due:=ZoneNextInterval(Zone,Stamp,Interval);
  end
  else if Schedule='daily' then
  begin
    DailyTime:=RecoveryEmailSetting(Db,UserId,BoardId,'dailyTime',[]);
    if DailyTime='' then DailyTime:='08:00';
    Due:=ZoneNextDaily(Zone,Stamp,RecoveryClockMinute(DailyTime));
  end;
  if (QuietStart>=0) and (QuietEnd>=0) and (QuietStart<>QuietEnd) then
  begin
    if Due=0 then
    begin
      Delay:=StrToInt64Def(GetEnvironmentVariable('EMAIL_NOTIFICATION_TIMEOUT'),30000);
      if (Delay<=0) or (Delay>High(Int64)-Stamp) then Delay:=30000;
      Due:=Stamp+Delay;
    end;
    Due:=ZoneAfterQuietHours(Zone,Due,QuietStart,QuietEnd);
  end;
  if Due>0 then Job.Add('deliverAt',Due);
  if GroupKey<>'' then Job.Add('groupKey',GroupKey);
  Result:=Job;
end;

// Mirrors WeKan’s notificationActivityGroups.js.
function RecoveryActivityUnmuted(const ActivityType:string):string;
var GroupName:string;
begin
  GroupName:='';
  case ActivityType of
    'addedLabel','removedLabel': GroupName:='labels';
    'joinMember','unjoinMember','addBoardMember','removeBoardMember': GroupName:='members';
    'joinAssignee','unjoinAssignee': GroupName:='assignees';
    'addComment','editComment','deleteComment': GroupName:='comments';
    'moveCard','moveCardToOtherBoard','moveCardBoard': GroupName:='moves';
    'a-dueAt','a-endAt','a-startAt','a-receivedAt': GroupName:='dates';
    'addChecklist','addChecklistItem','removeChecklist','removeChecklistItem','removedChecklistItem','checkedItem','uncheckedItem','completeChecklist','uncompleteChecklist': GroupName:='checklists';
    'addAttachment','deleteAttachment': GroupName:='attachments';
    'setCustomField': GroupName:='customFields';
    'archivedCard','restoredCard','archivedList','archivedSwimlane','deleteCard','restoredList','restoredSwimlane': GroupName:='archive';
    'createCard','createList','createSwimlane','addSubtask','importCard','importList': GroupName:='created';
  end;
  if GroupName='' then Exit('1');
  Result:='NOT EXISTS(SELECT 1 FROM json_each(CASE WHEN json_valid(profile_json) THEN '+
    'CASE WHEN json_type(profile_json,''$.notifyMutedActivities'')=''array'' THEN json_extract(profile_json,''$.notifyMutedActivities'') ELSE ''[]'' END '+
    'ELSE ''[]'' END) muted WHERE muted.type=''text'' AND muted.value='+Q(GroupName)+')';
end;

function RecoveryDeliveryStatements(Db:TWLDb; Activity:TJSONObject; Recipients:TJSONArray; CheckWatch:Boolean; out Sql,Denied:string):Boolean;
var I:Integer; Recipient,Mail,Job:TJSONObject; Field:TJSONData;
  UserId,BoardId,CardId,ListId,ActivityId,Guard,TrayGuard,MailGuard,Profile,TrayPreference,EmailPreference,Jobs,JobRaw,JobId,Key,ListRaw,Lists,WatchGuard:string;
  Stamp,Due,Delay:Int64;
begin
  Result:=False;
  Sql:='';
  Denied:='';
  BoardId:=Activity.Get('boardId','');
  CardId:=Activity.Get('cardId','');
  ListId:=Activity.Get('listId','');
  ActivityId:=Activity.Get('_id','');
  Profile:='CASE WHEN json_valid(profile_json) THEN profile_json ELSE ''{}'' END';
  TrayPreference:='';
  EmailPreference:='';
  if Recipients.Count>0 then
  begin
    TrayPreference:=RecoveryPreference(Db,BoardId,'Tray');
    EmailPreference:=RecoveryPreference(Db,BoardId,'Email');
  end;
  WatchGuard:='';
  if CheckWatch and (BoardId<>'') then
  begin
    WatchGuard:=' AND (EXISTS(SELECT 1 FROM boards b,json_each(b.settings_json,''$.watchers'') w WHERE b.id='+Q(BoardId)+
      ' AND CASE WHEN w.type=''object'' THEN json_extract(w.value,''$.userId'')=users.id AND '+
      'json_extract(w.value,''$.level'') IN (''watching'',''tracking'') ELSE 0 END) OR '+
      'EXISTS(SELECT 1 FROM cards c,json_each(c.extra_json,''$.watchers'') w WHERE c.id='+Q(CardId)+
      ' AND c.boardId='+Q(BoardId)+' AND w.type=''text'' AND w.value=users.id)';
    if ((ListId<>'') or (Activity.Get('oldListId','')<>'')) and CollectionTable(Db,'lists',ListRaw,Lists) then
      WatchGuard:=WatchGuard+' OR EXISTS(SELECT 1 FROM '+Lists+' l,json_each(l._ferretdb_sjson,''$.watchers'') w'+
        ' WHERE json_extract(l._ferretdb_sjson,''$._id'') IN ('+Q(ListId)+','+Q(Activity.Get('oldListId',''))+')'+
        ' AND json_extract(l._ferretdb_sjson,''$.boardId'')='+Q(BoardId)+' AND w.type=''text'' AND w.value=users.id)';
    WatchGuard:=WatchGuard+')';
  end;
  for I:=0 to Recipients.Count-1 do
  begin
    Recipient:=Recipients.Objects[I];
    UserId:=Recipient.Get('userId','');
    if (UserId='') or (Pos(#0,UserId)>0) then Exit;
    Guard:='id='+Q(UserId)+' AND COALESCE(loginDisabled,0)=0 AND '+RecoveryActivityUnmuted(Activity.Get('activityType',''));
    Guard:=Guard+WatchGuard;
    if BoardId<>'' then
      Guard:=Guard+' AND EXISTS(SELECT 1 FROM board_members m WHERE m.userId=users.id AND m.boardId='+Q(BoardId)+
        ' AND m.isActive=1 AND ((COALESCE(m.isReadAssignedOnly,0)=0 AND COALESCE(m.isNormalAssignedOnly,0)=0'+
        ' AND COALESCE(m.isCommentAssignedOnly,0)=0) OR EXISTS(SELECT 1 FROM card_assignees a JOIN cards c ON c.id=a.cardId'+
        ' WHERE a.userId=users.id AND c.id='+Q(CardId)+' AND c.boardId='+Q(BoardId)+' AND c.deletedAt IS NULL)))'+
        ' AND NOT EXISTS(SELECT 1 FROM cards WHERE id='+Q(CardId)+' AND boardId IS NOT '+Q(BoardId)+')'+
        ' AND NOT EXISTS(SELECT 1 FROM lists WHERE id='+Q(ListId)+' AND boardId IS NOT '+Q(BoardId)+')';
    if Recipient.Booleans['tray'] then
    begin
      TrayGuard:=Guard+' AND '+TrayPreference;
      Denied:=Denied+' OR (SELECT count(*) FROM users WHERE '+TrayGuard+')<>1';
      Sql:=Sql+' SELECT CASE WHEN (SELECT count(*) FROM users WHERE '+TrayGuard+')=1 THEN 1 ELSE json(''Recipient denied'') END;'+
        ' UPDATE users SET profile_json=json_set('+Profile+',''$.notifications'',json_insert(COALESCE(json_extract('+Profile+
        ',''$.notifications''),json(''[]'')),''$[#]'',json_object(''activity'','+Q(ActivityId)+',''read'',NULL))) WHERE '+TrayGuard+
        ' AND NOT EXISTS(SELECT 1 FROM json_each('+Profile+',''$.notifications'') n WHERE json_extract(n.value,''$.activity'')='+Q(ActivityId)+');';
    end;
    Field:=Recipient.Find('email');
    if not (Field is TJSONObject) then Continue;
    Mail:=TJSONObject(Field);
    if (Mail.Get('userId','')<>UserId) or (Mail.Get('eventId','')<>ActivityId) or
      (Mail.Get('boardId','')<>BoardId) or (Mail.Get('cardId','')<>CardId) or
      (Mail.Get('language','')='') or (Length(Mail.Get('subject',''))>10000) or
      (Pos(#10,Mail.Get('subject',''))>0) or (Pos(#13,Mail.Get('subject',''))>0) or
      (Length(Mail.AsJSON)>15*1024*1024) then Exit;
    if not EnsureSharedCollection(Db,'notificationEmailJobs') or
      not CollectionTable(Db,'notificationEmailJobs',JobRaw,Jobs) then Exit;
    MailGuard:=Guard+' AND '+EmailPreference;
    Stamp:=DateTimeToUnix(Now,False)*1000+MilliSecondOf(Now);
    Delay:=StrToInt64Def(GetEnvironmentVariable('EMAIL_NOTIFICATION_TIMEOUT'),30000);
    if (Delay<=0) or (Delay>High(Int64)-Stamp) then Delay:=30000;
    Due:=Stamp+Delay;
    Field:=Mail.Find('deliverAt');
    if (Field<>nil) and (Field.JSONType=jtNumber) then Due:=Max(Stamp,Field.AsInt64);
    JobId:=HistoryBoardKey(UserId,ActivityId);
    Job:=TJSONObject.Create(['_id',JobId,'userId',UserId,'eventId',ActivityId,
      'subject',Mail.Get('subject',''),'html',Mail.Get('html',''),'language',Mail.Get('language',''),
      'state','pending','attempts',0,'cycleAttempts',0,'createdAt',Stamp,'nextAttemptAt',Due]);
    try
      if BoardId='' then Job.Add('boardId',TJSONNull.Create) else Job.Add('boardId',BoardId);
      if CardId='' then Job.Add('cardId',TJSONNull.Create) else Job.Add('cardId',CardId);
      for Key in ['text','groupKey'] do
      begin
        Field:=Mail.Find(Key);
        if Field is TJSONString then
        begin
          if (Key='groupKey') and ((Field.AsString='') or (Length(Field.AsString)>300)) then Exit;
          Job.Add(Key,Field.Clone);
        end;
      end;
      Denied:=Denied+' OR (SELECT count(*) FROM users WHERE '+MailGuard+')<>1';
      Sql:=Sql+' SELECT CASE WHEN (SELECT count(*) FROM users WHERE '+MailGuard+')=1 THEN 1 ELSE json(''Recipient denied'') END;'+
        ' INSERT INTO '+Jobs+'(_ferretdb_sjson) SELECT '+Literal(JobRaw,TypedDocument(Job.AsJSON,'',
        '{"createdAt":"date","nextAttemptAt":"date"}'))+' WHERE NOT EXISTS(SELECT 1 FROM '+Jobs+
        ' WHERE json_extract(_ferretdb_sjson,''$._id'')='+Q(JobId)+');';
    finally Job.Free;end;
  end;
  Result:=True;
end;

function RetryActivityRecovery(Db:TWLDb; const Actor:string; Args:TJSONObject; out Answer:string):Integer;
var Id,Raw,IntentRaw,Intents,PlanRaw,Plans,Activities,Controls,Leases,Scope,Guard,
  ActivityId,Hash,Dispatch,PlanId,PlanScope,Checksum,IntentReceipt,PlanReceipt,DeliverySql,Denied,PlanSql,RecipientId,CommentText,TrayPreference,EmailPreference:string;
  IntentRows,PlanRows,SourceRows:TWLRows;
  Intent,Plan,Receipt,Activity,RemovedCard:TJSONObject; Recipients:TJSONArray; Comments:TWLRows; Mail:TJSONData; Field:TJSONData; SupportedPlan:Boolean;
  function Fail(Code:Integer; const Reason:string):Integer;
  begin
    Answer:='{"error":"'+Reason+'"}';
    Result:=Code;
  end;
  function Done(const Status:string):Integer;
  begin
    Answer:='{"result":{"status":"'+Status+'"}}';
    Result:=200;
  end;
begin
  Field:=Args.Find('intentId');
  if (Args.Count<>1) or not (Field is TJSONString) or not IsRecoveryDigest(Field.AsString) then
    Exit(Fail(400,'activity-recovery-invalid-request'));
  Id:=Field.AsString;
  Guard:=ActivityRecoveryAdminGuard(Db,Actor);
  if Length(Db.Query('SELECT 1 WHERE '+Guard+';'))<>1 then Exit(Fail(403,'not-authorized'));
  if not CollectionTable(Db,'activityNotificationIntents',IntentRaw,Intents) then Exit(Done('skipped'));
  Scope:='json_extract(_ferretdb_sjson,''$._id'')='+Q(Id);
  IntentRows:=Db.Query('SELECT json(_ferretdb_sjson) FROM '+Intents+' WHERE '+Scope+' LIMIT 2;');
  if Length(IntentRows)=0 then Exit(Done('skipped'));
  if Length(IntentRows)<>1 then Exit(Fail(409,'activity-recovery-failed'));
  try
    Intent:=DocumentJson(IntentRows[0][0]);
    try
      if Intent.Get('state','')='cancelled' then Exit(Fail(409,'activity-recovery-status-cancelled'));
      if Intent.Get('state','')<>'pending' then Exit(Done('skipped'));
      Field:=Intent.Find('version');
      if (Field=nil) or (Field.JSONType<>jtNumber) or (Field.AsFloat<>1) or
        not (Intent.Find('writerId') is TJSONString) or (Length(Intent.Get('writerId',''))=0) or (Length(Intent.Get('writerId',''))>1024) then
        Exit(Fail(409,'activity-recovery-failed'));
      if Intent.Objects['activity']=nil then Exit(Fail(409,'activity-recovery-source-unavailable'));
      ActivityId:=Intent.Objects['activity'].Get('_id','');
      Hash:=Intent.Get('activityHash','');
      Field:=Intent.Find('dispatchUserId');
      Dispatch:='';
      if Field is TJSONString then Dispatch:=Field.AsString
      else if (Field<>nil) and (Field.JSONType<>jtNull) then Exit(Fail(409,'activity-recovery-failed'));
      if (ActivityId='') or (HistoryBoardKey('activity-notification-intent',ActivityId)<>Id) or
        not IsRecoveryDigest(Hash) or (CanonicalTypedDocumentHash(IntentRows[0][0],'activity')<>Hash) then
        Exit(Fail(409,'activity-recovery-source-unavailable'));
      if not CollectionTable(Db,'activities',Raw,Activities) then Exit(Fail(409,'activity-recovery-source-unavailable'));
      Activities:=' FROM '+Activities+' WHERE json_extract(_ferretdb_sjson,''$._id'')='+Q(ActivityId);
      SourceRows:=Db.Query('SELECT json(_ferretdb_sjson)'+Activities+' LIMIT 2;');
      if (Length(SourceRows)<>1) or (CanonicalTypedDocumentHash(SourceRows[0][0])<>Hash) then
        Exit(Fail(409,'activity-recovery-source-unavailable'));
      if not EnsureSharedCollection(Db,'activityNotificationPlans') or
        not CollectionTable(Db,'activityNotificationPlans',PlanRaw,Plans) then Exit(Fail(409,'activity-recovery-failed'));
      if SharedSettingOn(Db,'disableNotifications') or SharedSettingOn(Db,'disableActivities') then
        Exit(Fail(409,'activity-recovery-disabled'));
      PlanId:=HistoryBoardKey('activity-notification-plan',ActivityId);
      PlanScope:='json_extract(_ferretdb_sjson,''$._id'')='+Q(PlanId);
      PlanRows:=Db.Query('SELECT json(_ferretdb_sjson) FROM '+Plans+' WHERE '+PlanScope+' LIMIT 2;');
      if Length(PlanRows)=0 then
      begin
        Activity:=Intent.Objects['activity'];
        RemovedCard:=nil;
        if Intent.Find('removedCardRecipients') is TJSONObject then
          RemovedCard:=TJSONObject(Intent.Find('removedCardRecipients'));
        CommentText:='';
        if (Activity.Get('commentId','')<>'') and (Activity.Get('cardId','')<>'') and
          CollectionTable(Db,'card_comments',Raw,CommentText) then
        begin
          Comments:=Db.Query('SELECT json_extract(_ferretdb_sjson,''$.text'') FROM '+CommentText+
            ' WHERE json_extract(_ferretdb_sjson,''$._id'')='+Q(Activity.Get('commentId',''))+
            ' AND json_extract(_ferretdb_sjson,''$.boardId'')='+Q(Activity.Get('boardId',''))+
            ' AND json_extract(_ferretdb_sjson,''$.cardId'')='+Q(Activity.Get('cardId',''))+' LIMIT 1;');
          CommentText:='';
          if Length(Comments)=1 then CommentText:=Comments[0][0];
        end;
        Plan:=TJSONObject.Create(['version',1,'activityId',ActivityId,'activityHash',Hash]);
        try
          if Field=nil then Plan.Add('dispatchUserId',TJSONNull.Create)
          else Plan.Add('dispatchUserId',Field.Clone);
          Recipients:=TJSONArray.Create;
          Plan.Add('recipients',Recipients);
          TrayPreference:='';
          if Activity.Get('boardId','')<>'' then TrayPreference:=RecoveryPreference(Db,Activity.Get('boardId',''),'Tray');
          EmailPreference:='';
          if (Activity.Get('boardId','')<>'') and RecoveryMailConfigured(Db) then
            EmailPreference:=RecoveryPreference(Db,Activity.Get('boardId',''),'Email');
          for RecipientId in ActivityTrayRecipients(Db,Dispatch,Activity.Get('boardId',''),
            Activity.Get('listId',''),Activity.Get('cardId',''),CommentText,
            Activity.Get('activityType',''),Activity.Get('memberId',''),Activity.Get('oldListId',''),RemovedCard,
            Activity.Get('assigneeId',''),Activity.Get('oldSwimlaneId','')) do
          begin
            if AssignedOnlyMember(Db,RecipientId,Activity.Get('boardId','')) and
              not CardAssignedTo(Db,RecipientId,Activity.Get('boardId',''),Activity.Get('cardId','')) then Continue;
            if Length(Db.Query('SELECT 1 FROM users WHERE id='+Q(RecipientId)+' AND '+
              RecoveryActivityUnmuted(Activity.Get('activityType',''))+';'))<>1 then Continue;
            if EmailPreference='' then Mail:=TJSONNull.Create
            else Mail:=RecoveryEmailPlan(Db,Activity,RecipientId,EmailPreference);
            Recipients.Add(TJSONObject.Create(['userId',RecipientId,'tray',
              Length(Db.Query('SELECT 1 FROM users WHERE id='+Q(RecipientId)+' AND '+TrayPreference+';'))=1,
              'email',Mail]));
          end;
          if not RecoveryDeliveryStatements(Db,Activity,Recipients,False,DeliverySql,Denied) then
            Exit(Fail(409,'activity-recovery-failed'));
          Checksum:=CanonicalTypedDocumentHash(TypedDocument(Plan.AsJSON,'','{}'));
        finally Plan.Free;end;
      end
      else
      begin
        if (Length(PlanRows)<>1) or not ValidActivityRecoveryPlan(PlanRows[0][0],ActivityId,Hash,Dispatch,SupportedPlan) or not SupportedPlan then
          Exit(Fail(409,'activity-recovery-failed'));
        Plan:=DocumentJson(PlanRows[0][0]);
        try
          if not RecoveryDeliveryStatements(Db,Intent.Objects['activity'],Plan.Objects['plan'].Arrays['recipients'],True,DeliverySql,Denied) then
            Exit(Fail(409,'activity-recovery-failed'));
          Checksum:=Plan.Get('checksum','');
        finally Plan.Free;end;
      end;
      Receipt:=TJSONObject.Create(['_id',Id,'version',1,'state','completed',
        'activityHash',Hash,'writerId',Intent.Get('writerId','')]);
      try
        if Field=nil then Receipt.Add('dispatchUserId',TJSONNull.Create)
        else Receipt.Add('dispatchUserId',Field.Clone);
        IntentReceipt:=Literal(IntentRaw,TypedDocument(Receipt.AsJSON,'','{}'));
      finally Receipt.Free;end;
    finally Intent.Free;end;
  except Exit(Fail(409,'activity-recovery-failed'));end;
  Receipt:=TJSONObject.Create(['_id',PlanId,'activityHash',Hash,'checksum',Checksum,'compactReceiptVersion',1]);
  try PlanReceipt:=Literal(PlanRaw,TypedDocument(Receipt.AsJSON,'','{}'));
  finally Receipt.Free;end;
  if Length(PlanRows)=0 then
    PlanSql:=' INSERT INTO '+Plans+'(_ferretdb_sjson) SELECT '+PlanReceipt+
      ' WHERE NOT EXISTS(SELECT 1 FROM '+Plans+' WHERE '+PlanScope+');'
  else
    PlanSql:=' UPDATE '+Plans+' SET _ferretdb_sjson='+PlanReceipt+' WHERE '+PlanScope+
      ' AND (SELECT count(*) FROM '+Plans+' WHERE '+PlanScope+')=1'+
      ' AND json(_ferretdb_sjson)='+Q(PlanRows[0][0])+';';
  if not EnsureSharedCollection(Db,'activityNotificationControls') or
    not CollectionTable(Db,'activityNotificationControls',Raw,Controls) or
    not EnsureSharedCollection(Db,'activityNotificationLeases') or
    not CollectionTable(Db,'activityNotificationLeases',Raw,Leases) then Exit(Fail(409,'activity-recovery-failed'));
  Guard:=Guard+' AND (SELECT count(*) FROM '+Controls+' WHERE '+Scope+')<=1';
  Controls:='SELECT 1 FROM '+Controls+' WHERE '+Scope+' AND (('+ActivityControlRevisionSQL+
    ') IS NULL OR json_type(_ferretdb_sjson,''$.paused'')=''true'')';
  Leases:='SELECT 1 FROM '+Leases+' WHERE '+Scope+
    ' AND json_extract(_ferretdb_sjson,''$.expiresAt'')>CAST((julianday(''now'')-2440587.5)*86400000 AS INTEGER)';
  if not Db.Exec('BEGIN IMMEDIATE; UPDATE '+Intents+' SET _ferretdb_sjson='+IntentReceipt+
    ' WHERE '+Scope+' AND json(_ferretdb_sjson)='+Q(IntentRows[0][0])+' AND '+Guard+
    ' AND NOT EXISTS('+Controls+') AND NOT EXISTS('+Leases+') AND (SELECT count(*)'+Activities+
    ')=1 AND EXISTS(SELECT 1'+Activities+' AND json(_ferretdb_sjson)='+Q(SourceRows[0][0])+');'+
    ' SELECT CASE WHEN changes()=1 THEN 1 ELSE json(''Recovery intent changed'') END;'+
    PlanSql+
    ' SELECT CASE WHEN changes()=1 THEN 1 ELSE json(''Recovery plan changed'') END;'+DeliverySql+' COMMIT;') then
  begin
    Db.Exec('ROLLBACK;');
    if Length(Db.Query('SELECT 1 WHERE '+ActivityRecoveryAdminGuard(Db,Actor)+';'))<>1 then
      Exit(Fail(403,'not-authorized'));
    if Length(Db.Query(Leases+' LIMIT 1;'))>0 then Exit(Fail(409,'activity-recovery-busy'));
    if Length(Db.Query(Controls+' LIMIT 1;'))>0 then Exit(Fail(409,'activity-recovery-paused'));
    if (Denied<>'') and (Length(Db.Query('SELECT 1 WHERE 0'+Denied+';'))=1) then
      Exit(Fail(409,'activity-recovery-denied'));
    Exit(Fail(409,'activity-recovery-failed'));
  end;
  Result:=Done('completed');
end;

function RetryAllActivityRecovery(Db:TWLDb; const Actor:string; out Answer:string):Integer;
const BatchSize=100; MaxBatches=50;
  IntentKey='CAST(COALESCE(json_extract(_ferretdb_sjson,''$._id''),'''') AS TEXT)';
var Raw,Tbl,Scope,Reply,Cursor,AfterCursor:string; Rows:TWLRows; Row:TWLRow; Args:TJSONObject;
  Visited,Completed,Skipped,Failed,Busy,Cancelled,Remaining,Code,Batch:Integer;
begin
  if Length(Db.Query('SELECT 1 WHERE '+ActivityRecoveryAdminGuard(Db,Actor)+';'))<>1 then
  begin
    Answer:='{"error":"not-authorized"}';
    Exit(403);
  end;
  Visited:=0; Completed:=0; Skipped:=0; Failed:=0; Busy:=0; Cancelled:=0; Remaining:=0;
  if CollectionTable(Db,'activityNotificationIntents',Raw,Tbl) then
  begin
    Scope:=' FROM '+Tbl+' WHERE json_extract(_ferretdb_sjson,''$.state'')=''pending''';
    AfterCursor:='';
    for Batch:=1 to MaxBatches do
    begin
      Rows:=Db.Query('SELECT DISTINCT '+IntentKey+Scope+AfterCursor+' ORDER BY 1 LIMIT '+IntToStr(BatchSize)+';');
      if Length(Rows)=0 then Break;
      for Row in Rows do
      begin
        Inc(Visited);
        Args:=TJSONObject.Create(['intentId',Row[0]]);
        try Code:=RetryActivityRecovery(Db,Actor,Args,Reply);
        finally Args.Free;end;
        if Code=403 then begin Answer:=Reply; Exit(Code);end;
        if Reply='{"result":{"status":"completed"}}' then Inc(Completed)
        else if (Code=200) or (Reply='{"error":"activity-recovery-paused"}') then Inc(Skipped)
        else if Reply='{"error":"activity-recovery-busy"}' then Inc(Busy)
        else if Reply='{"error":"activity-recovery-status-cancelled"}' then Inc(Cancelled)
        else Inc(Failed);
      end;
      if Length(Rows)<BatchSize then Break;
      Cursor:=Rows[High(Rows)][0];
      AfterCursor:=' AND '+IntentKey+'>'+Q(Cursor);
    end;
    Rows:=Db.Query('SELECT count(*)'+Scope+';');
    if Length(Rows)=1 then Remaining:=StrToIntDef(Rows[0][0],0);
  end;
  Args:=TJSONObject.Create(['visited',Visited,'completed',Completed,'skipped',Skipped,
    'failed',Failed,'busy',Busy,'cancelled',Cancelled,'remaining',Remaining]);
  try Answer:='{"result":'+Args.AsJSON+'}';
  finally Args.Free;end;
  Result:=200;
end;

function ReadNotificationRecoveryRequest(Db:TWLDb; Email:Boolean; Args:TJSONObject):string;
var Search,Page:TJSONData; N:Integer; Report:TJSONObject;
begin
  Result:='';
  Search:=Args.Find('search');
  Page:=Args.Find('page');
  if (Args.Count<>2) or not (Search is TJSONString) or (Length(Search.AsString)>100) or
    (Page=nil) or (Page.JSONType<>jtNumber) or not TryStrToInt(Page.AsJSON,N) or (N<1) or (N>100000) then Exit;
  Report:=NotificationRecoveryReport(Db,Email,Search.AsString,N);
  try Result:=Report.AsJSON;finally Report.Free;end;
end;

function NotificationRecoveryCSV(Db:TWLDb; Email:Boolean):string;
var Header,Cell:string; Rows:TWLRows; Row:TWLRow; I:Integer;
begin
  Rows:=NotificationRecoveryRows(Db,Email,'',0,200000,Header);
  Result:=Header+#13#10;
  for Row in Rows do
  begin
    for I:=0 to IfThen(Email,11,6) do
    begin
      if I>0 then Result:=Result+',';
      Cell:=Row[I];
      if (Cell<>'') and (Cell[1] in ['=','+','-','@',#9,#13]) then Cell:=''''+Cell;
      if (Pos(',',Cell)>0) or (Pos('"',Cell)>0) or (Pos(#10,Cell)>0) or (Pos(#13,Cell)>0) then
        Cell:='"'+StringReplace(Cell,'"','""',[rfReplaceAll])+'"';
      Result:=Result+Cell;
    end;
    Result:=Result+#13#10;
  end;
end;

function CancelOldActivityRecovery(Db:TWLDb; const Actor:string; Args:TJSONObject; out Answer:string):Integer;
var Field:TJSONData; Days:Double; Raw,Tbl,Controls,Leases,Id,Filter,Available,Reply:string;
  Stamp,Cutoff,Remaining,Cancelled:Int64; Rows:TWLRows; Row:TWLRow; Command:TJSONObject;
begin
  Field:=Args.Find('days');
  Answer:='{"error":"Match.Error"}';
  Result:=400;
  if (Args.Count<>1) or (Field=nil) or (Field.JSONType<>jtNumber) then Exit;
  Days:=Field.AsFloat;
  Answer:='{"error":"activity-recovery-invalid-request"}';
  if IsNan(Days) or (Days<0) or (Days>3650) then Exit;
  Stamp:=DateTimeToUnix(Now,False)*1000+MilliSecondOf(Now);
  Cutoff:=Stamp-Trunc(Days*86400000);
  Remaining:=0;
  Cancelled:=0;
  if CollectionTable(Db,'activityNotificationIntents',Raw,Tbl) then
  begin
    Id:='json_extract(i._ferretdb_sjson,''$._id'')';
    Filter:=' WHERE json_extract(i._ferretdb_sjson,''$.state'')=''pending'''+
      ' AND json_type(i._ferretdb_sjson,''$.activity.createdAt'')=''integer'''+
      ' AND json_extract(i._ferretdb_sjson,''$.activity.createdAt'')<'+IntToStr(Cutoff);
    if CollectionTable(Db,'activityNotificationControls',Raw,Controls) then
      Controls:='COALESCE((SELECT json_extract(c._ferretdb_sjson,''$.revision'') FROM '+Controls+
        ' c WHERE json_extract(c._ferretdb_sjson,''$._id'')='+Id+'),0)'
    else Controls:='0';
    Available:='';
    if CollectionTable(Db,'activityNotificationLeases',Raw,Leases) then
      Available:=' AND NOT EXISTS(SELECT 1 FROM '+Leases+
        ' l WHERE json_extract(l._ferretdb_sjson,''$._id'')='+Id+
        ' AND json_extract(l._ferretdb_sjson,''$.expiresAt'')>'+IntToStr(Stamp)+')';
    Rows:=Db.Query('SELECT '+Id+','+Controls+' FROM '+Tbl+' i'+Filter+Available+' ORDER BY '+Id+' LIMIT 5000;');
    for Row in Rows do
    begin
      Command:=TJSONObject.Create(['intentId',Row[0],'expectedRevision',StrToInt64Def(Row[1],-1),
        'requestId',NewAuthToken]);
      try
        if ControlActivityRecovery(Db,Actor,Command,True,Reply)=200 then Inc(Cancelled);
      finally Command.Free;end;
    end;
    Rows:=Db.Query('SELECT count(*) FROM '+Tbl+' i'+Filter+';');
    Remaining:=StrToInt64(Rows[0][0]);
  end;
  Answer:='{"result":{"cancelled":'+IntToStr(Cancelled)+',"remaining":'+IntToStr(Remaining)+'}}';
  Result:=200;
end;

function EmailRecoveryFailureLabel(Words:TWLTranslator; const Reason:string):string;
begin
  case Reason of
    'smtp-temporary': Result:=Words.Text('email-failure-smtp-temporary','Temporary SMTP rejection');
    'smtp-rejected': Result:=Words.Text('email-failure-smtp-rejected','Permanent SMTP rejection');
    'smtp-authentication': Result:=Words.Text('email-failure-smtp-authentication','Mail authentication needs attention');
    'smtp-configuration': Result:=Words.Text('email-failure-smtp-configuration','Mail configuration needs attention');
    'recipient-unavailable': Result:=Words.Text('email-failure-recipient-unavailable','Recipient unavailable or account disabled');
    'delivery-unconfirmed': Result:=Words.Text('email-failure-delivery-unconfirmed','Delivery could not be confirmed; review before retrying');
    'acknowledgement-failed': Result:=Words.Text('email-failure-acknowledgement-failed','Delivery receipt could not be saved');
    'delivery-failed': Result:=Words.Text('email-failure-delivery-failed','Delivery or preparation failed');
    'retry-limit': Result:=Words.Text('email-failure-retry-limit','Automatic attempt limit reached');
    else Result:=Reason;
  end;
end;

function NotificationRecoveryPage(Db:TWLDb; Words:TWLTranslator; Email:Boolean; const Search:string; Page:Integer; const OtherSearch:string; OtherPage:Integer):string;
const PageSize=10;
var Header,Dataset,Heading,Description,EmptyMessage,Prefix,OtherPrefix,Link,Value,Failure,LabelText:string; Rows:TWLRows; Columns:TStringArray; I,J,Sep:Integer; Total,LastPage:Int64;
  function PageLink(Target:Integer):string;
  begin
    Result:='/admin/problems/recovery?'+Prefix+'Search='+HTTPEncode(Search)+'&amp;'+Prefix+
      'Page='+IntToStr(Target)+'&amp;'+OtherPrefix+'Search='+HTTPEncode(OtherSearch)+
      '&amp;'+OtherPrefix+'Page='+IntToStr(OtherPage)+'#'+Dataset;
  end;
begin
  if Email then begin Dataset:='email-recovery'; Prefix:='email'; OtherPrefix:='activity'; end
  else begin Dataset:='activity-notification-recovery'; Prefix:='activity'; OtherPrefix:='email'; end;
  if Email then
  begin
    Heading:=Words.Text('email-recovery-heading','Email delivery queue');
    Description:=Words.Text('email-recovery-description','Search by user ID to review and control queued email.');
    EmptyMessage:=Words.Text('email-recovery-empty','No queued messages or paused recipients.');
  end
  else
  begin
    Heading:=Words.Text('activity-recovery-heading','Pending activity notifications');
    Description:=Words.Text('activity-recovery-description','Review missing or changed activities before retrying.');
    EmptyMessage:=Words.Text('activity-recovery-empty','No pending activity notifications.');
  end;
  Page:=Min(Max(Page,1),20000);
  Rows:=NotificationRecoveryRows(Db,Email,Search,(Page-1)*PageSize,PageSize,Header,@Total);
  LastPage:=Max(Int64(1),(Total+PageSize-1) div PageSize);
  Page:=Min(Int64(Page),LastPage);
  Link:='/api/admin/export/'+Dataset+'.csv';
  Result:='<section id="'+Dataset+'" class="'+Dataset+'-summary'+IfThen(Email,' email-recovery-reports',' activity-notification-recovery-reports')+'"><h2>'+HtmlEncode(Heading)+'</h2>'+
    '<p class="quiet">'+HtmlEncode(Description)+'</p>'+
    '<form method="get" action="/admin/problems/recovery#'+Dataset+'">'+
    '<input type="hidden" name="'+OtherPrefix+'Search" value="'+HtmlAttr(OtherSearch)+'">'+
    '<input type="hidden" name="'+OtherPrefix+'Page" value="'+IntToStr(OtherPage)+'">'+
    '<label>'+HtmlEncode(Words.Text('search','Search'))+' <input class="js-table-page-search" type="search" name="'+
    Prefix+'Search" maxlength="100" value="'+HtmlAttr(Search)+'"></label>'+
    '<button type="submit">'+HtmlEncode(Words.Text('search','Search'))+'</button></form>';
  Result:=Result+'<button type="button" class="js-table-page-action js-welite-recovery-refresh" data-action="refresh-'+
    IfThen(Email,'email','activity-notifications')+'">'+
    HtmlEncode(Words.Text('refresh','Refresh'))+'</button>';

  if not SharedSettingOn(Db,'disableAllExport') then
    Result:=Result+'<a href="'+Link+'" data-dataset="'+Dataset+'" download>'+HtmlEncode(Words.Text('export-csv','Export CSV'))+'</a>';
  if not Email then
    Result:=Result+'<button type="button" class="js-welite-activity-retry-all" data-completed="'+
      HtmlAttr(Words.Text('completed','Completed'))+'" data-pending="'+HtmlAttr(Words.Text('pending','Pending'))+'">'+
      HtmlEncode(Words.Text('activity-recovery-retry-all','Retry all'))+'</button> '+
      '<button type="button" class="js-welite-activity-cancel-old" data-prompt="'+
      HtmlAttr(Words.Text('activity-recovery-cancel-older-prompt','Cancel activity delivery older than how many days?'))+
      '" data-result="'+HtmlAttr(Words.Text('activity-recovery-bulk-result','Cancelled %s, delivered %s, %s older still pending.'))+
      '">'+HtmlEncode(Words.Text('activity-recovery-cancel-older','Cancel older'))+
      '</button><p class="js-welite-activity-bulk-result" role="status"></p>';
  Columns:=Header.Split([',']);
  Result:=Result+'<table><thead><tr>';
  for I:=0 to High(Columns) do Result:=Result+'<th scope="col">'+HtmlEncode(Columns[I])+'</th>';
  Result:=Result+'<th scope="col">'+HtmlEncode(Words.Text('actions','Actions'))+'</th>';
  Result:=Result+'</tr></thead><tbody>';
  for I:=0 to Min(High(Rows),PageSize-1) do
  begin
    if Email then Result:=Result+'<tr data-recipient="'+HtmlAttr(Rows[I][0])+'">'
    else if Rows[I][5]='processing' then
      Result:=Result+'<tr data-activity-processing>'
    else Result:=Result+'<tr>';
    for J:=0 to High(Columns) do
    begin
      Value:=Rows[I][J];
      if Email and (J=2) then Value:=Words.Text(Value,IfThen(Value='yes','Yes','No'));
      if Email and (J=7) then
      begin
        LabelText:='';
        for Failure in Value.Split(['; ']) do
        begin
          Sep:=Pos(': ',Failure);
          if Sep=0 then Continue;
          if LabelText<>'' then LabelText:=LabelText+'; ';
          LabelText:=LabelText+EmailRecoveryFailureLabel(Words,Copy(Failure,1,Sep-1))+
            Copy(Failure,Sep,MaxInt);
        end;
        Value:=LabelText;
      end;
      if Email and (J=10) then
      begin
        LabelText:='';
        case Rows[I][12] of
          'pause': LabelText:=Words.Text('email-recovery-pause','Pause delivery');
          'resume': LabelText:=Words.Text('email-recovery-resume','Resume delivery');
          'retry': LabelText:=Words.Text('email-recovery-retry','Retry failed messages');
          'cancel': LabelText:=Words.Text('email-recovery-cancel','Cancel queued messages');
        end;
        if LabelText<>'' then
        begin
          if Value<>'' then LabelText:=LabelText+' ('+Value+')';
          Value:=LabelText;
        end;
      end;
      if (not Email) and (J=5) then
        case Value of
          'changed': Value:=Words.Text('activity-recovery-status-changed','Original activity has changed');
          'preparing': Value:=Words.Text('activity-recovery-status-preparing','Waiting for a recipient plan');
          'inconsistent': Value:=Words.Text('activity-recovery-status-inconsistent','Plan and pending activity do not match');
          'invalid': Value:=Words.Text('activity-recovery-status-invalid','Invalid recovery metadata');
          'missing': Value:=Words.Text('activity-recovery-status-missing','Original activity is missing');
          'processing': Value:=Words.Text('activity-recovery-status-processing','Delivery reservation active');
          'pending':
            if Rows[I][6]='yes' then Value:=Words.Text('activity-recovery-paused','Activity notification delivery is paused.')
            else Value:=Words.Text('activity-recovery-status-pending','Pending delivery');
          'cancelled': Value:=Words.Text('activity-recovery-status-cancelled','Activity notification delivery is cancelled.');
        end;
      LabelText:='';
      if Email then
        case J of
          3: LabelText:=Words.Text('email-recovery-queued','Queued messages');
          4: LabelText:=Words.Text('email-recovery-retrying','Messages retrying');
        end;
      if Email and (J=2) and (Rows[I][2]='yes') then
        Result:=Result+'<td><span class="sr-only">'+HtmlEncode(Words.Text('paused','Paused'))+' </span>'+HtmlEncode(Value)+'</td>'
      else if LabelText<>'' then
        Result:=Result+'<td><span class="sr-only">'+HtmlEncode(LabelText)+': </span>'+HtmlEncode(Value)+'</td>'
      else Result:=Result+'<td>'+HtmlEncode(Value)+'</td>';
    end;
    if Email then
    begin
      if Rows[I][2]='yes' then Value:=Words.Text('email-recovery-resume','Resume delivery')
      else Value:=Words.Text('email-recovery-pause','Pause delivery');
      Result:=Result+'<td><button type="button" class="js-welite-email-control" data-recipient="'+
        HtmlAttr(Rows[I][0])+'" data-action="'+IfThen(Rows[I][2]='yes','resume','pause')+'">'+
        HtmlEncode(Value)+'</button>';
      if StrToInt64Def(Rows[I][3],0)>0 then
        Result:=Result+' <button type="button" class="js-welite-email-control" data-recipient="'+
          HtmlAttr(Rows[I][0])+'" data-action="cancel" data-confirm="'+
          HtmlAttr(Words.Text('email-recovery-confirm-cancel','Cancel queued messages?'))+'">'+
          HtmlEncode(Words.Text('email-recovery-cancel','Cancel queued messages'))+'</button>';
      if StrToInt64Def(Rows[I][5],0)>0 then
        Result:=Result+' <button type="button" class="js-welite-email-control" data-recipient="'+
          HtmlAttr(Rows[I][0])+'" data-action="retry">'+
          HtmlEncode(Words.Text('email-recovery-retry','Retry failed messages'))+'</button>';
      Result:=Result+'</td>';
    end
    else
    begin
      Result:=Result+'<td>';
      Result:=Result+'<button type="button" class="js-welite-activity-retry js-retry-activity-notification" data-intent="'+
        HtmlAttr(Rows[I][0])+'"'+IfThen(Rows[I][8]='yes','',' disabled')+'>'+
        HtmlEncode(Words.Text('activity-recovery-retry','Retry'))+'</button> ';
      if Rows[I][7]<>'' then
      begin
        if Rows[I][6]='yes' then Value:=Words.Text('activity-recovery-resume','Resume delivery')
        else Value:=Words.Text('activity-recovery-pause','Pause delivery');
        Result:=Result+'<button type="button" class="js-welite-activity-control js-control-activity-notification" data-intent="'+HtmlAttr(Rows[I][0])+
          '" data-revision="'+HtmlAttr(Rows[I][7])+'" data-paused="'+Rows[I][6]+'">'+HtmlEncode(Value)+'</button>'+
          ' <button type="button" class="js-welite-activity-control js-cancel-activity-notification" data-intent="'+HtmlAttr(Rows[I][0])+
          '" data-revision="'+HtmlAttr(Rows[I][7])+'" data-confirm="'+
          HtmlAttr(Words.Text('activity-recovery-cancel-confirm','Permanently cancel remaining delivery for this activity? This cannot be resumed. Already queued email and delivered notifications are not recalled.'))+'">'+
          HtmlEncode(Words.Text('activity-recovery-cancel','Cancel delivery'))+'</button>';
      end
      else if Rows[I][5]='cancelled' then
        Result:=Result+'<button type="button" class="js-control-activity-notification" disabled>'+
          HtmlEncode(Words.Text('activity-recovery-resume','Resume delivery'))+'</button>';
      Result:=Result+'</td>';
    end;
    Result:=Result+'</tr>';
  end;
  Result:=Result+'</tbody></table>';
  if Total=0 then Result:=Result+'<p class="quiet table-page-empty">'+HtmlEncode(EmptyMessage)+'</p>';
  if Page>1 then Result:=Result+'<a class="js-table-page-prev" href="'+PageLink(Page-1)+'">'+HtmlEncode(Words.Text('previous','Previous'))+'</a>';
  if Page<LastPage then Result:=Result+'<a class="js-table-page-next" href="'+PageLink(Page+1)+'">'+HtmlEncode(Words.Text('next','Next'))+'</a>';
  if Email then Result:=Result+'<p class="js-welite-email-control-error" role="alert" hidden data-message="'+
    HtmlAttr(Words.Text('email-recovery-failed','The operation could not be confirmed. Refresh the queue and retry the same action if needed.'))+'" data-busy="'+
    HtmlAttr(Words.Text('email-recovery-busy','A delivery or another queue operation is in progress. Refresh and retry shortly.'))+'"></p>'
  else Result:=Result+'<p class="js-welite-activity-control-error" role="alert" hidden data-denied="'+
    HtmlAttr(Words.Text('activity-recovery-denied','Recipient access or notification preferences no longer permit delivery.'))+
    '" data-message="'+
    HtmlAttr(Words.Text('activity-recovery-control-failed','Could not update delivery. Refresh and try again.'))+'" data-busy="'+
    HtmlAttr(Words.Text('activity-recovery-busy','Another worker is handling this notification. Refresh and try again.'))+'" data-conflict="'+
    HtmlAttr(Words.Text('activity-recovery-control-conflict','This notification changed since it was loaded. Review the refreshed state before trying again.'))+'"></p>';
  Result:=Result+'</section>';
end;

function PasswordLengthCSV(Db:TWLDb):string;
var Raw,Tbl:string; Rows:TWLRows; Row:TWLRow;
begin
  Result:='status,accounts,logins,first observed at,last observed at'+#13#10;
  if not CollectionTable(Db,'shortPasswordLogins',Raw,Tbl) then Exit;
  Rows:=Db.Query('SELECT status,count(*),COALESCE(sum(logins),0),'+
    'COALESCE(strftime(''%Y-%m-%dT%H:%M:%fZ'',min(firstAt)/1000.0,''unixepoch''),''''),'+
    'COALESCE(strftime(''%Y-%m-%dT%H:%M:%fZ'',max(lastAt)/1000.0,''unixepoch''),'''') FROM ('+
    'SELECT CASE WHEN json_type(_ferretdb_sjson,''$.fixedAt'') IN (''integer'',''real'') THEN ''fixed'' ELSE ''short'' END AS status,'+
    'CASE WHEN json_type(_ferretdb_sjson,''$.count'') IN (''integer'',''real'') THEN CAST(json_extract(_ferretdb_sjson,''$.count'') AS INTEGER) ELSE 0 END AS logins,'+
    'CASE WHEN json_type(_ferretdb_sjson,''$.firstAt'') IN (''integer'',''real'') THEN json_extract(_ferretdb_sjson,''$.firstAt'') END AS firstAt,'+
    'CASE WHEN json_type(_ferretdb_sjson,''$.at'') IN (''integer'',''real'') THEN json_extract(_ferretdb_sjson,''$.at'') END AS lastAt '+
    'FROM '+Tbl+' WHERE COALESCE(json_type(_ferretdb_sjson,''$.fixedAt''),''null'') IN (''null'',''integer'',''real'')) '+
    'GROUP BY status ORDER BY status;');
  for Row in Rows do Result:=Result+Row[0]+','+Row[1]+','+Row[2]+','+Row[3]+','+Row[4]+#13#10;
end;

function PasswordLengthContent(Db: TWLDb; Words: TWLTranslator; const Lang: string; Query: TStrings): string;
const PER = 10;
var Data, Row, Doc: TJSONObject; Rows, Filters: TJSONArray; Filter, Search, Raw, Tbl, Where, Needle, Value: string;
  MinLength, Page, Pages, Total, i: Integer; Enforce: Boolean; R: TWLRows;
  function Link(P: Integer): string;
  begin
    Result := '/admin/problems/password-length?filter=' + Filter + '&page=' + IntToStr(P);
    if Search <> '' then Result := Result + '&q=' + HTTPEncode(Search);
  end;
begin
  Filter := Query.Values['filter'];
  if (Filter <> 'fixed') and (Filter <> 'all') then Filter := 'short';
  Search := Copy(Trim(Query.Values['q']), 1, 100);
  Page := StrToIntDef(Query.Values['page'], 1);
  if Page < 1 then Page := 1;
  PasswordPolicy(Db, MinLength, Enforce);
  Data := TJSONObject.Create(['L', Lang, 'MinLength', MinLength, 'Enforce', Enforce, 'Saved', Query.Values['saved'] <> '',
    'Filter', Filter, 'Search', Search, 'ExportDisabled', SharedSettingOn(Db,'disableAllExport')]);
  try
    if Query.Values['error'] <> '' then
      Data.Add('SaveError', Words.Text('password-min-length', 'Minimum password length') + ': 1 - 256');
    Filters := TJSONArray.Create;
    for Value in ['short', 'fixed', 'all'] do
      Filters.Add(TJSONObject.Create(['Value', Value, 'Label', Words.Text('password-length-filter-' + Value, Value)]));
    Data.Add('Filters', Filters);
    Rows := TJSONArray.Create;
    Data.Add('Rows', Rows);
    Total := 0;
    if CollectionTable(Db, 'shortPasswordLogins', Raw, Tbl) then
    begin
      if Filter = 'fixed' then Where := 'json_type(_ferretdb_sjson,''$.fixedAt'') IN (''integer'',''real'',''text'')'
      else if Filter = 'all' then Where := '1'
      else Where := 'COALESCE(json_type(_ferretdb_sjson,''$.fixedAt''),''null'')=''null''';
      if Search <> '' then
      begin
        Needle := Q('%' + Utf8Lower(Search) + '%');
        Where := Where + ' AND (lower(COALESCE(json_extract(_ferretdb_sjson,''$.username''),'''')) LIKE ' + Needle +
          ' OR lower(COALESCE(json_extract(_ferretdb_sjson,''$.ipv4''),'''')) LIKE ' + Needle +
          ' OR lower(COALESCE(json_extract(_ferretdb_sjson,''$.ipv6''),'''')) LIKE ' + Needle + ')';
      end;
      R := Db.Query('SELECT count(*) FROM ' + Tbl + ' WHERE ' + Where + ';');
      if Length(R) = 1 then Total := StrToIntDef(R[0][0], 0);
      Pages := Max(1, (Total + PER - 1) div PER);
      if Page > Pages then Page := Pages;
      R := Db.Query('SELECT json(_ferretdb_sjson) FROM ' + Tbl + ' WHERE ' + Where + ' ORDER BY json_extract(_ferretdb_sjson,''$.at'') DESC LIMIT ' +
        IntToStr(PER) + ' OFFSET ' + IntToStr((Page - 1) * PER) + ';');
      for i := 0 to High(R) do
      begin
        try
          Doc := DocumentJson(R[i][0]);
        except
          Continue;
        end;
        try
          Value := Doc.Get('username', '');
          if Value = '' then Value := Doc.Get('userId', '');
          Row := TJSONObject.Create(['Username', Value, 'First', DateOf(Doc, 'firstAt'), 'Last', DateOf(Doc, 'at'),
            'Fixed', DateOf(Doc, 'fixedAt'), 'IPv4', Doc.Get('ipv4', ''), 'IPv6', Doc.Get('ipv6', '')]);
          if (Doc.Find('count') <> nil) and (Doc.Find('count').JSONType = jtNumber) then Row.Add('Count', Doc.Find('count').AsInt64)
          else Row.Add('Count', 0);
          Rows.Add(Row);
        finally
          Doc.Free;
        end;
      end;
    end
    else Pages := 1;
    Data.Add('Total', Total);
    Data.Add('Page', Page);
    Data.Add('Pages', Pages);
    if Page > 1 then Data.Add('Prev', Link(Page - 1)) else Data.Add('Prev', '');
    if Page < Pages then Data.Add('Next', Link(Page + 1)) else Data.Add('Next', '');
    Result := RenderTemplate(TPL_PASSWORDLENGTH, Data, Words, Lang);
  finally
    Data.Free;
  end;
end;

function PasswordChangeRequiredContent(Db: TWLDb; Words: TWLTranslator): string;
var MinLength: Integer; Enforce: Boolean; Min: string;
begin
  // Weddy's profile.pug: WeKan's passwordChangeRequired dialog, its own form.
  PasswordPolicy(Db, MinLength, Enforce);
  Min := IntToStr(MinLength);
  Result := '<div class="setting-content profile"><div class="js-password-change-required password-change-required at-form">' +
    '<h2>' + HtmlEncode(Words.Text('password-change-required-title', 'Change your password')) + '</h2>' +
    '<p>' + HtmlEncode(StringReplace(Words.Text('password-change-required-text', 'Choose a longer password.'), '__min__', Min, [rfReplaceAll])) + '</p>' +
    '<form class="js-password-change-required-form" method="post" action="/profile/password">' +
    '<label for="at-field-current_password">' + HtmlEncode(Words.Text('password', 'Password')) + '</label>' +
    '<input id="at-field-current_password" type="password" name="oldPassword" autocomplete="current-password" required>' +
    '<label for="at-field-password">' + HtmlEncode(Words.Text('change-password', 'Change password')) + '</label>' +
    '<input id="at-field-password" type="password" name="newPassword" autocomplete="new-password" minlength="' + Min + '" required>' +
    '<label for="at-field-password_again">' + HtmlEncode(Words.Text('password-again', 'Password (again)')) + '</label>' +
    '<input id="at-field-password_again" type="password" name="newPassword2" autocomplete="new-password" minlength="' + Min + '" required>' +
    '<button id="at-btn" class="at-btn primary" type="submit">' + HtmlEncode(Words.Text('change-password', 'Change password')) + '</button>' +
    '</form></div></div>';
end;

function SaveAccessibilityFields(Db:TWLDb; Fields:TJSONObject):Boolean;
var InsertDoc:TJSONObject;
begin
  if not EnsureSharedCollection(Db,'accessibilitySettings') then Exit(False);
  InsertDoc:=TJSONObject(Fields.Clone);
  try
    InsertDoc.Add('_id','accessibility-settings');
    Result:=WriteDoc(Db,'accessibilitySettings','1=1',Fields,InsertDoc,'{}',True);
  finally InsertDoc.Free; end;
end;

function SaveBoardPolicySetting(Db: TWLDb; const Id: string; Enabled: Boolean): Boolean;
const Collection = 'tableVisibilityModeSettings';
var Fields, InsertDoc: TJSONObject;
begin
  if not EnsureSharedCollection(Db, Collection) then Exit(False);
  Fields := TJSONObject.Create(['booleanValue', Enabled]);
  InsertDoc := TJSONObject.Create(['_id', Id, 'booleanValue', Enabled]);
  try
    Result := WriteDoc(Db, Collection, 'json_extract(_ferretdb_sjson,''$._id'')=' + Q(Id), Fields, InsertDoc, '{}', True);
  finally
    InsertDoc.Free;
    Fields.Free;
  end;
end;

function SaveAnnouncementFields(Db:TWLDb; Fields:TJSONObject):Boolean;
var InsertDoc:TJSONObject;
begin
  if not EnsureSharedCollection(Db,'announcements') then Exit(False);
  InsertDoc:=TJSONObject(Fields.Clone);
  try
    InsertDoc.Add('_id','site-announcement');
    InsertDoc.Add('sort',0);
    Result:=WriteDoc(Db,'announcements','1=1',Fields,InsertDoc,'{}',True);
  finally InsertDoc.Free; end;
end;

function SaveSettingsFields(Db: TWLDb; const Id: string; Fields: TJSONObject): Boolean;
begin
  Result := False;
  if (Id = '') or (Pos(#0, Id) <> 0) then Exit;
  Result := WriteDoc(Db, 'settings', 'json_extract(_ferretdb_sjson,''$._id'')=' + Q(Id), Fields, nil, '{}', True);
end;

end.
