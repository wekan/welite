unit wlrules;

{
  WeKan-Lite — WeKan's Rules in the HTML5 view: the Rules page, the rules.*
  methods it calls, and the engine that runs a board's rules.

  A rule is WeKan's three documents - rules, triggers and actions - in the
  shared store (FerretDB's collections of the same names), as WeKan and
  Weddy keep them: the page is Weddy's rules.pug (src/tpl/rules.inc, drawn by
  wltpl), the methods and the engine follow Weddy's api_rules.go and
  rules_engine.go, which follow WeKan's models/rules.js and
  server/rulesHelper.js.

  The engine runs when a request has written: ArmRules marks the request at
  its start, and before its answer goes (SendResponse, or FlushRules from
  the senders) the activities it wrote are matched against the board's
  triggers, and the actions of each matching rule are done - as the
  activity's own user, and only what that user may do. What an action
  writes is an activity too, so rules start rules, at most MAX_RULE_DEPTH
  deep (WeKan's dos.rule-loop, recorded in Admin Panel / Problems).
}

{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

interface

uses SysUtils, Classes, fpjson, httpdefs, wldb, wltenant, wli18n;

// The Rules page's content for a viewer who can see the board; '' when the
// board is not there for them. BoardTitle is the board's title.
function StopBotRun(const T: TWLTenant; const UserId: string; Args: TJSONArray; out Answer: string): Integer;
function BotIntegrationMethod(const T: TWLTenant; const UserId, Name: string;
  Args: TJSONArray; out Answer: string): Integer;

function RulesPageContent(Db: TWLDb; const UserId, BoardId, View, SelectedCard: string; Words: TWLTranslator;
  const Lang: string; out BoardTitle: string): string;

// A rules.* method (rules.createRule, rules.updateRule, rules.deleteRule,
// rules.setEnabled) with its JSON arguments: the HTTP code and the answer,
// {"result":...} or Meteor's {"error":...,"reason":...}. 0 for any other name.
function RulesMethod(const T: TWLTenant; const UserId, Name: string; Args: TJSONArray; out Answer: string;
  Words: TWLTranslator = nil): Integer;

// The Rules page's downloads (/b/:id/:slug/rules/export?format=json|csv|wrike,
// ids=...): the board's rules as WeKan exports them, or the board as a Wrike
// workflow. False when the user is not the board's admin.
function ExportWrikeWorkflow(Db:TWLDb; const BoardId:string):string;
function RulesExport(Db: TWLDb; const UserId, BoardId, Format, Ids: string; out Body, ContentType, FileName: string; Anonymize:Boolean=False): Boolean;

// WeKan's boardButtons and cardButtons: the board's enabled button rules of
// ButtonType ('board' or 'card') as the board header's links or the opened
// card's buttons; '' when there are none.
function RuleButtonsHtml(Db: TWLDb; const BoardId, ButtonType: string; Words: TWLTranslator; Minicard: Boolean = False): string;

// Rules' history, as WeKan's server/lib/ruleHistory.js: a rule as one
// snapshot - {rule, trigger, action[, extraTriggers, extraActions]} without
// timestamps, {rule: null} when it is not there - before and after each
// write, and one changeHistory row when they differ (wlchhist).
function RuleSnapshot(Db: TWLDb; const RuleId: string): TJSONObject;
procedure RecordRuleHistory(Db: TWLDb; const UserId: string; Before, After: TJSONObject);
// WeKan's changeHistory.undoLast(boardId), redoLast(boardId) and
// restore(rowId), for the rule rows of a board one administers: 0 for any
// other method name.
function TimeAdjustmentRows(Db:TWLDb; const UserId,BoardId:string):TJSONArray;
function CardFieldHistory(Db: TWLDb; const UserId, BoardId, CardId, Field: string;
  Limit, Offset: Integer; out Answer: string): Integer;
function HistoryMethod(const T: TWLTenant; const UserId, Name: string; Args: TJSONArray; out Answer: string;
  const RestoreBoard: string = ''; const RestoreCard: string = '';
  const RestoreList: string = ''; const RestoreLane: string = ''; MemberRestore: Boolean = False): Integer;
// WeKan's board announcement (#1566, models/lib/boardAnnouncement.js): read -
// Version is when it was saved, as WeKan's toISOString, '' without one - and
// written by a board admin, the text trimmed and enabled only with text. In a
// shared store it is the board document's own announcement, its updatedAt a
// date WeKan reads; in WeLite's own store, the board's settings.
function ReadBoardAnnouncement(Db: TWLDb; const BoardId: string; out Enabled: Boolean; out Body, Version: string): Boolean;
function BoardAutoArchiveDays(Db:TWLDb;const BoardId:string):string;
function SetBoardAutoArchiveDays(Db:TWLDb;const UserId,BoardId,Value:string):Integer;
function WriteBoardAnnouncement(Db: TWLDb; const BoardId: string; Enabled: Boolean; const Body: string): Boolean;
// WeKan's searchAttachmentDocumentText: the documents of the board whose
// extracted text has Needle, as a JSON array of {attachmentId, cardId,
// snippet}, at most 50; of an assigned-only member's own cards only.
function SearchDocumentText(Db: TWLDb; const UserId, BoardId, Needle: string; AssignedOnly: Boolean): string;
// A search condition on cards c using the shared attachment text index.
function IndexedAttachmentMatchSql(Db: TWLDb; const Needle: string): string;

// The engine's hooks: arm at the start of a request, flush before it answers.
procedure ArmRules(Request: TRequest);
procedure FlushRules;
// Response.SendContent, with the request's rules run first.
procedure SendResponse(Response: TResponse);

// The page that wrote last (weddy.js' X-Weddy-Page / X-Weddy-Live) if it
// wrote in the last few seconds: a board's live events name it, so that page
// does not draw again what it drew itself.
function RecentWriterPage: string;
// The live board's next change is everybody's, the writer's page too: a
// change other pages draw differently (a rule, a board's date format).
procedure AnnounceToAll;
// What the board's rules are now, as a short text that changes when they do.
function RulesSignature(Db: TWLDb; const BoardId: string): string;

// The rules an activity of a board starts, run now (the engine's own entry,
// for tests and for writes outside a request).
procedure RunRulesSince(const T: TWLTenant; const Stamp: string);
// Scheduled triggers (WeKan's server/scheduledRules.js): each that fires in
// the minute of Local (atTime, calendar) or Utc (cron) runs its rules' actions
// on the cards it chooses, once in that minute.
procedure RunScheduledRules(const T: TWLTenant; Local, Utc: TDateTime);
// A 17-character Meteor-style id; whether the store is a shared FerretDB one;
// the SQL that inserts Doc into Collection there.
function NewId: string;
function IsShared(Db: TWLDb): Boolean;
function CollectionTable(Db: TWLDb; const Name: string; out Raw, Quoted: string): Boolean;
function UpdateDocSql(Db: TWLDb; const Collection, Id: string; Fields: TJSONObject; const Hints: string): string;
function InsertDocSql(Db: TWLDb; const Collection: string; Doc: TJSONObject; const Hints: string): string;

function ReadScrumScopeHistory(Db:TWLDb; const UserId,BoardId,SprintId:string; out Reply:TJSONObject):Integer;

const
  MAX_RULE_DEPTH = 5;

implementation

uses wlselect, wlprof, wldep, wlpreset, wlreact, URIParser, wlguard, wlsec, wlwhurl, wlshared, wlcfspec, wlanon, wlcrypt, Math, StrUtils, DateUtils, jsonparser, wlsjson, wlcfjson, wlferr, wlapi, wlaccess, wlcfpol, wltpl, wlcase, wlwrike, wlh5, wlchhist, wlchhash, wlsched, wlattdel, wlselscp, wlchtxt, wlboard, wlstore, base64, wlwkdir, wlwkweb;

threadvar
  ArmedRequest: TRequest;
  ArmedStamp: string;

function Q(const S: string): string;
begin
  Result := QuotedStr(S);
end;

// A 17-character Mongo-style id, as WeKan's (schema.sql's convention).
function NewId: string;
const A = '23456789ABCDEFGHJKLMNPQRSTWXYZabcdefghijkmnopqrstuvwxyz';
var i: Integer;
begin
  SetLength(Result, 17);
  for i := 1 to 17 do Result[i] := A[Random(Length(A)) + 1];
end;

function NowIso: string;
begin
  Result := FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"', LocalTimeToUniversal(Now));
end;

function NowMs: Int64;
begin
  Result := DateTimeToUnix(LocalTimeToUniversal(Now), True) * 1000 + MilliSecondOf(Now);
end;

// ---- the shared store's collections -----------------------------------------

function IsShared(Db: TWLDb): Boolean;
begin
  Result := Length(Db.Query('SELECT 1 FROM sqlite_master WHERE name=''_ferretdb_collections'';')) = 1;
end;

// A collection's table: its name (for wl_storage) and quoted; False when the
// store has none.
function CollectionTable(Db: TWLDb; const Name: string; out Raw, Quoted: string): Boolean;
var R: TWLRows;
begin
  Raw := ''; Quoted := '';
  if not IsShared(Db) then Exit(False);
  R := Db.Query('SELECT table_name FROM _ferretdb_collections WHERE name=' + Q(Name) + ';');
  Result := Length(R) = 1;
  if Result then
  begin
    Raw := R[0][0];
    Quoted := '"' + StringReplace(Raw, '"', '""', [rfReplaceAll]) + '"';
  end;
end;

function DocField(const Name: string): string;
begin
  Result := 'json_extract(_ferretdb_sjson,''$.' + Name + ''')';
end;

// The collection's documents matching Where (SQL over DocField), as plain JSON.
type
  THistoryHead = record
    Selection, Document: string;
  end;
  PHistoryHead = ^THistoryHead;

function FindDocs(Db: TWLDb; const Collection, Where, Order: string; Head: PHistoryHead = nil): TJSONArray;
var Raw, Tbl, Sql: string; R: TWLRows; i: Integer;
begin
  Result := TJSONArray.Create;
  if (Collection='changeHistory') and not IsShared(Db) then
    Tbl:='(SELECT document AS _ferretdb_sjson, rowid AS historyInsertionOrder FROM _wl_change_history)'
  else if not CollectionTable(Db, Collection, Raw, Tbl) then Exit;
  Sql := 'SELECT json(_ferretdb_sjson) FROM ' + Tbl + ' WHERE ' + DocField('$s.p._id.t') + '=''string''';
  if Where <> '' then Sql := Sql + ' AND (' + Where + ')';
  if Order <> '' then Sql := Sql + ' ORDER BY ' + Order;
  R := Db.Query(Sql + ';');
  if (Head <> nil) and (Length(R) = 1) then
  begin
    Head^.Selection := Sql;
    Head^.Document := R[0][0];
  end;
  for i := 0 to High(R) do
    try
      Result.Add(DocumentJson(R[i][0]));
    except
      // A document this cannot read is not one of the rules it runs.
    end;
end;

function FindDoc(Db: TWLDb; const Collection, Id: string): TJSONObject;
var A: TJSONArray;
begin
  Result := nil;
  if (Id = '') or (Pos(#0, Id) > 0) then Exit;
  A := FindDocs(Db, Collection, DocField('_id') + '=' + Q(Id), '');
  try
    if A.Count = 1 then Result := TJSONObject(A.Extract(0));
  finally
    A.Free;
  end;
end;

function DocLiteral(const Raw, Typed: string): string;
var P: string;
begin
  P := Q(Typed);
  Result := 'CASE WHEN wl_storage(' + Q(Raw) + ')=''blob'' THEN jsonb(' + P + ') ELSE ' + P + ' END';
end;

// The SQL that inserts Doc into the collection (createdAt etc. as dates).
function InsertDocSql(Db: TWLDb; const Collection: string; Doc: TJSONObject; const Hints: string): string;
var Raw, Tbl: string;
begin
  if not (EnsureSharedCollection(Db, Collection) and CollectionTable(Db, Collection, Raw, Tbl)) then
    raise Exception.Create('No ' + Collection + ' collection');
  Result := 'INSERT INTO ' + Tbl + '(_ferretdb_sjson) VALUES(' + DocLiteral(Raw, TypedDocument(Doc.AsJSON, '', Hints)) + '); ';
end;

// The SQL that sets Fields (plain JSON values) on the document Id, keeping its
// other fields and their types.
function BuildDocUpdate(Db: TWLDb; const Collection, Id: string; Fields: TJSONObject; const Hints: string; Head: PHistoryHead): string;
var Raw, Tbl, Previous, Column, Scope, Literal: string; R: TWLRows; Plain: TJSONObject; i: Integer;
begin
  if (Collection='changeHistory') and not IsShared(Db) then
  begin
    Tbl:='_wl_change_history'; Column:='document'; Scope:='id='+Q(Id);
  end
  else
  begin
    if not CollectionTable(Db,Collection,Raw,Tbl) then raise Exception.Create('No '+Collection+' collection');
    Column:='_ferretdb_sjson'; Scope:=DocField('_id')+'='+Q(Id);
  end;
  if Head <> nil then Previous := Head^.Document
  else
  begin
    R:=Db.Query('SELECT json('+Column+') FROM '+Tbl+' WHERE '+Scope+';');
    if Length(R) <> 1 then raise Exception.Create('No such document');
    Previous := R[0][0];
  end;
  Plain := ExactObject(PlainDocument(Previous));
  try
    for i := 0 to Fields.Count - 1 do
    begin
      Plain.Delete(Fields.Names[i]);
      // null is WeKan's $unset: the field goes.
      if Fields.Items[i].JSONType <> jtNull then Plain.Add(Fields.Names[i], Fields.Items[i].Clone);
    end;
    Literal:=TypedDocument(Plain.AsJSON,Previous,Hints);
    if Column='document' then Literal:=Q(Literal) else Literal:=DocLiteral(Raw,Literal);
    Result:='UPDATE '+Tbl+' SET '+Column+'='+Literal+' WHERE '+Scope+'; ';
    if Head <> nil then
    begin
      // The selected entry must still be first, with the same typed payload.
      // An ignored update or a trigger rewriting it must abort the mutation.
      Result := 'SELECT CASE WHEN ('+Head^.Selection+')='+Q(Previous)+
        ' THEN 1 ELSE json(''History head changed'') END; '+Result+
        'SELECT CASE WHEN changes()=1 AND EXISTS(SELECT 1 FROM '+Tbl+' WHERE '+Scope+
        ' AND json('+Column+')=json('+Literal+')) THEN 1 ELSE json(''History flag changed'') END; ';
    end;
  finally
    Plain.Free;
  end;
end;

function UpdateDocSql(Db: TWLDb; const Collection, Id: string; Fields: TJSONObject; const Hints: string): string;
begin
  Result := BuildDocUpdate(Db, Collection, Id, Fields, Hints, nil);
end;

function DeleteDocSql(Db: TWLDb; const Collection, Id: string): string;
var Raw, Tbl: string;
begin
  Result := '';
  if CollectionTable(Db, Collection, Raw, Tbl) then
    Result := 'DELETE FROM ' + Tbl + ' WHERE ' + DocField('_id') + '=' + Q(Id) + '; ';
end;

function Str(Doc: TJSONObject; const Name: string): string;
var V: TJSONData;
begin
  Result := '';
  if Doc = nil then Exit;
  V := Doc.Find(Name);
  if (V <> nil) and (V.JSONType = jtString) then Result := V.AsString;
end;

function HistoryFlagSql(Db: TWLDb; Row: TJSONObject; const Direction: string; const Head: THistoryHead): string;
var Flags: TJSONObject;
begin
  Flags := TJSONObject.Create(['undone', Direction = 'undo']);
  try
    if Direction = 'undo' then Flags.Add('undoneAt', NowMs)
    else Flags.Add('undoneAt', TJSONNull.Create);
    Result := BuildDocUpdate(Db, 'changeHistory', Str(Row, '_id'), Flags,
      '{"undoneAt":"date","createdAt":"date"}', @Head);
  finally
    Flags.Free;
  end;
end;

// ---- the Rules page -----------------------------------------------------------

// ruleDetails.js: a description with a capital first letter.
function CapitalFirst(const S: string): string;
begin
  Result := Utf8CapitalFirst(S);
end;

// WeKan's stripDoc: a trigger or an action without what ties it to a board.
function PortableDoc(Doc: TJSONObject): TJSONObject;
var Key: string;
begin
  Result := TJSONObject(Doc.Clone);
  for Key in ['_id', 'boardId', 'createdAt', 'modifiedAt', 'updatedAt'] do Result.Delete(Key);
end;

function Palette(Words: TWLTranslator; Triggers: Boolean): TJSONArray;
var i: Integer; Doc: TJSONObject; Lbl: string;
  procedure Add(const Key, Json: string);
  begin
    Doc := TJSONObject(GetJSON(Json));
    Lbl := StringReplace(Words.Text(Key, Key), '__time__', Doc.Get('atTime', ''), [rfReplaceAll]);
    Doc.Add('desc', Lbl);
    Result.Add(TJSONObject.Create(['Idx', Result.Count, 'Label', Lbl, 'Doc', Doc.AsJSON]));
    Doc.Free;
  end;
begin
  Result := TJSONArray.Create;
  if Triggers then
    for i := 0 to High(TriggerKeys) do Add(TriggerKeys[i], TriggerDocs[i])
  else
    for i := 0 to High(ActionKeys) do Add(ActionKeys[i], ActionDocs[i]);
end;

{$I tpl/blymsg.inc}

function BlocksPalette(Words: TWLTranslator; Triggers: Boolean): TJSONArray;
var Entries: TJSONArray; i: Integer;
begin
  Result := TJSONArray.Create;
  Entries := Palette(Words, Triggers);
  try
    for i := 0 to Entries.Count - 1 do
      Result.Add(TJSONObject.Create(['label', Entries.Objects[i].Strings['Label'],
        'doc', GetJSON(Entries.Objects[i].Strings['Doc'])]));
  finally
    Entries.Free;
  end;
end;

function BlocksPayload(Words: TWLTranslator; const Lang: string): TJSONObject;
const
  WordKeys: array[0..10] of string = ('r-when', 'r-action', 'r-trigger', 'r-edit-rule-trigger-action',
    'r-blocks-discard', 'r-blocks-unavailable', 'r-blocks-invalid', 'r-blocks-conflict',
    'r-rule-title-required', 'r-blocks-saved', 'r-blocks-unsaved');
var Messages, Fields, Labels: TJSONObject; i: Integer;
begin
  Result := TJSONObject.Create(['rules', TJSONArray.Create, 'rtl', LanguageIsRtl(Lang)]);
  Result.Add('triggers', BlocksPalette(Words, True));
  Result.Add('actions', BlocksPalette(Words, False));
  Messages := TJSONObject.Create;
  Fields := TJSONObject.Create;
  Labels := TJSONObject.Create;
  Result.Add('messages', Messages);
  Result.Add('fields', Fields);
  Result.Add('words', Labels);
  for i := Low(BlocklyMessages) to High(BlocklyMessages) do
    Messages.Add(BlocklyMessages[i].Name, Words.Text(BlocklyMessages[i].Key, ''));
  for i := Low(FieldNames) to High(FieldNames) do
    Fields.Add(FieldNames[i], Words.Text(FieldKeys[i], FieldNames[i]));
  for i := Low(WordKeys) to High(WordKeys) do
    Labels.Add(WordKeys[i], Words.Text(WordKeys[i], ''));
end;

procedure AddBotIntegrations(Db: TWLDb; const BoardId: string; Data: TJSONObject);
var Docs, Bots: TJSONArray; Rows: TWLRows; Doc: TJSONObject; i: Integer; Title, Host: string;
begin
  Bots := TJSONArray.Create;
  Data.Add('Bots', Bots);
  if IsShared(Db) then
    Docs := FindDocs(Db, 'integrations', DocField('boardId') + '=' + Q(BoardId) +
      ' AND ' + DocField('bot') + '=1', DocField('title') + ',' + DocField('_id'))
  else
  begin
    Docs := TJSONArray.Create;
    Rows := Db.Query('SELECT document FROM integrations WHERE boardId=' + Q(BoardId) +
      ' AND json_type(document,''$.bot'')=''true'' ORDER BY json_extract(document,''$.title''),id;');
    for i := 0 to High(Rows) do Docs.Add(GetJSON(Rows[i][0]));
  end;
  try
    for i := 0 to Docs.Count - 1 do
    begin
      Doc := Docs.Objects[i];
      if not Doc.Get('bot', False) then Continue;
      Host := ParseURI(Str(Doc, 'url')).Host;
      Title := Str(Doc, 'title');
      if Title = '' then Title := Host;
      // Only presentation fields reach the browser. Integration credentials
      // and the URL's path and query remain in storage.
      Bots.Add(TJSONObject.Create(['ID', Str(Doc, '_id'), 'Title', Title,
        'Host', Host, 'Enabled', Doc.Get('enabled', True)]));
    end;
  finally
    Docs.Free;
  end;
end;

function BotThreadOrder(Left, Right: Pointer): Integer;
begin
  Result := CompareStr(Str(TJSONObject(Left), 'When'), Str(TJSONObject(Right), 'When'));
end;

procedure AddBotComments(Db: TWLDb; const BoardId, CardId: string; Thread: TJSONArray);
var Rows: TWLRows; Row: TWLRow;
begin
  Rows := Db.Query('SELECT c.text,COALESCE(u.username,''''),COALESCE(c.createdAt,'''') ' +
    'FROM card_comments c LEFT JOIN users u ON u.id=c.userId WHERE c.cardId=' + Q(CardId) +
    ' AND (c.boardId IS NULL OR c.boardId=' + Q(BoardId) + ') ORDER BY c.createdAt,c.id;');
  for Row in Rows do
    Thread.Add(TJSONObject.Create(['Kind', 'comment', 'Who', Row[1],
      'When', StringReplace(Copy(Row[2], 1, 16), 'T', ' ', []), 'Text', Row[0]]));
end;

function BotRunTicker(Run: TJSONObject): string;
var Events: TJSONArray; Event: TJSONObject; Tool: string;
begin
  Result := '';
  if not (Run.Find('events') is TJSONArray) then Exit;
  Events := Run.Arrays['events'];
  if (Events.Count = 0) or not (Events.Items[Events.Count - 1] is TJSONObject) then Exit;
  Event := Events.Objects[Events.Count - 1];
  Result := Str(Event, 'text');
  Tool := Str(Event, 'tool');
  if Tool <> '' then
  begin
    if Result = '' then Result := Tool
    else Result := Tool + ': ' + Result;
  end;
end;

function BotRunCost(Run: TJSONObject): string;
var Tokens, Cost: TJSONData; FormatSettings: TFormatSettings;
begin
  Result := '';
  Tokens := Run.Find('tokens');
  if (Tokens <> nil) and (Tokens.JSONType = jtNumber) and (Tokens.AsInt64 > 0) then
    Result := IntToStr(Tokens.AsInt64) + ' tokens';
  Cost := Run.Find('costUsd');
  if (Cost <> nil) and (Cost.JSONType = jtNumber) then
  begin
    FormatSettings := DefaultFormatSettings;
    FormatSettings.DecimalSeparator := '.';
    if Result <> '' then Result := Result + ' '#$C2#$B7' ';
    Result := Result + '$' + FormatFloat('0.00', Cost.AsFloat, FormatSettings);
  end;
end;

function BotCardAge(const Created: string; NowUtc: TDateTime): string;
var At: TDateTime; Minutes: Int64;
begin
  Result := '';
  if not TryISO8601ToDate(Created, At, True) then Exit;
  Minutes := Max(Int64(0), Trunc((NowUtc - At) * MinsPerDay));
  if Minutes < 60 then Result := IntToStr(Minutes) + ' min'
  else if Minutes < 48 * 60 then Result := IntToStr((Minutes + 30) div 60) + ' h'
  else Result := IntToStr((Minutes + 720) div 1440) + ' d';
end;

function BotActivityOrder(Left, Right: Pointer): Integer;
begin
  Result := BotThreadOrder(Right, Left);
end;

procedure AddBotColumns(Db: TWLDb; const BoardId, SelectedCard: string; Data: TJSONObject; Words: TWLTranslator);
var Rows: TWLRows; Columns, Cards, Runs, Live, Events, Thread, Activity, Bots: TJSONArray;
  Card, Run, View, Drawer, Entry: TJSONObject;
  i, j, k, BotIndex, Running, Waiting: Integer; PreviousList, Status, Summary, Message, Tool, WhenText, BotTitle: string;
  EventAt: TJSONData; NowUtc: TDateTime;
begin
  NowUtc := LocalTimeToUniversal(Now);
  Columns := TJSONArray.Create;
  Data.Add('BotColumns', Columns);
  Rows := Db.Query('SELECT l.id,l.title,COALESCE(c.id,''''),COALESCE(c.title,''''),' +
    'COALESCE(c.swimlaneId,''''),COALESCE(c.sort,0),COALESCE(c.cardNumber,0),c.createdAt,' +
    'COALESCE(label.name,''''),COALESCE(label.color,'''') FROM lists l LEFT JOIN cards c ON c.listId=l.id ' +
    'AND c.boardId=l.boardId AND c.archived=0 AND c.deletedAt IS NULL ' +
    'AND NOT EXISTS (SELECT 1 FROM swimlanes sw WHERE sw.id=c.swimlaneId AND sw.boardId=c.boardId AND sw.archived=1) ' +
    'LEFT JOIN board_labels label ON label.boardId=c.boardId AND label.id=(' +
    'SELECT bl.id FROM card_labels cl JOIN board_labels bl ON bl.id=cl.labelId AND bl.boardId=c.boardId ' +
    'WHERE cl.cardId=c.id ORDER BY bl.id LIMIT 1) WHERE l.boardId=' +
    Q(BoardId) + ' AND l.archived=0 AND l.deletedAt IS NULL ORDER BY l.sort,l.id,c.sort,c.id;');
  Runs := FindDocs(Db, 'botRuns', DocField('boardId') + '=' + Q(BoardId),
    DocField('updatedAt') + ' DESC,' + DocField('_id') + ' DESC LIMIT 300');
  Live := TJSONArray.Create;
  Data.Add('BotLive', Live);
  Activity := TJSONArray.Create;
  Data.Add('BotActivity', Activity);
  Bots := Data.Arrays['Bots'];
  Running := 0;
  Waiting := 0;
  try
    PreviousList := '';
    Cards := nil;
    for i := 0 to High(Rows) do
    begin
      if Rows[i][0] <> PreviousList then
      begin
        PreviousList := Rows[i][0];
        Cards := TJSONArray.Create;
        Columns.Add(TJSONObject.Create(['ID', PreviousList, 'Title', Rows[i][1], 'Cards', Cards]));
      end;
      if (Cards = nil) or (Rows[i][2] = '') then Continue;
      Card := TJSONObject.Create(['ID', Rows[i][2], 'Title', Rows[i][3],
        'SwimlaneID', Rows[i][4], 'Sort', Rows[i][5], 'Age', BotCardAge(Rows[i][7], NowUtc)]);
      if StrToInt64Def(Rows[i][6], 0) > 0 then Card.Add('Number', '#' + Rows[i][6]);
      if Rows[i][8] <> '' then
      begin
        Card.Add('TagName', Rows[i][8]);
        Card.Add('TagColor', Rows[i][9]);
      end;
      Cards.Add(Card);
      Drawer := nil;
      if Rows[i][2] = SelectedCard then
      begin
        Card.Add('Selected', True);
        Drawer := TJSONObject.Create(['ID', Rows[i][2], 'Title', Rows[i][3]]);
        Data.Add('BotDrawer', Drawer);
        Thread := TJSONArray.Create;
        Drawer.Add('Thread', Thread);
        AddBotComments(Db, BoardId, SelectedCard, Thread);
      end;
      for j := 0 to Runs.Count - 1 do
      begin
        Run := Runs.Objects[j];
        if Str(Run, 'cardId') <> Rows[i][2] then Continue;
        Status := Str(Run, 'status');
        if IndexStr(Status, ['queued', 'running', 'awaiting_input', 'review', 'done', 'failed', 'stopped']) < 0 then Continue;
        View := TJSONObject.Create(['ID', Str(Run, '_id'), 'Status', Status, 'StatusKey', 'bots-status-' + Status]);
        if Status = 'running' then View.Add('Ticker', BotRunTicker(Run));
        if j < 20 then
        begin
          BotTitle := Words.Text('bots', 'Bots');
          for BotIndex := 0 to Bots.Count - 1 do
            if Str(Bots.Objects[BotIndex], 'ID') = Str(Run, 'integrationId') then
            begin
              BotTitle := Str(Bots.Objects[BotIndex], 'Title');
              Break;
            end;
          if Run.Find('events') is TJSONArray then
          begin
            Events := Run.Arrays['events'];
            for k := 0 to Events.Count - 1 do
            begin
              if not (Events.Items[k] is TJSONObject) then Continue;
              Entry := Events.Objects[k];
              Message := Str(Entry, 'text');
              Tool := Str(Entry, 'tool');
              if Tool <> '' then
                if Message = '' then Message := Tool else Message := Tool + ': ' + Message;
              EventAt := Entry.Find('at');
              WhenText := '';
              if EventAt <> nil then
                case EventAt.JSONType of
                  jtNumber: WhenText := FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz',
                    UnixToDateTime(EventAt.AsInt64 div 1000) + (EventAt.AsInt64 mod 1000) / MSecsPerDay);
                  jtString: WhenText := StringReplace(Copy(EventAt.AsString, 1, 23), 'T', ' ', []);
                end;
              Activity.Add(TJSONObject.Create(['BotTitle', BotTitle, 'Text', Message, 'When', WhenText]));
            end;
          end;
        end;
        if Status = 'awaiting_input' then View.Add('Question', Str(Run, 'question'));
        if Card.Find('Run') = nil then
        begin
          Card.Add('Run', View.Clone);
          if Drawer <> nil then
          begin
            Drawer.Add('Run', View.Clone);
            Drawer.Objects['Run'].Add('CostText', BotRunCost(Run));
            Drawer.Objects['Run'].Add('Active', IndexStr(Status, ['queued', 'running', 'awaiting_input', 'review']) >= 0);
            if Run.Find('events') is TJSONArray then
            begin
              Events := Run.Arrays['events'];
              for k := 0 to Events.Count - 1 do
              begin
                if not (Events.Items[k] is TJSONObject) then Continue;
                Entry := Events.Objects[k];
                Message := Str(Entry, 'text');
                Tool := Str(Entry, 'tool');
                if Tool <> '' then Message := Trim(Tool + ' ' + Message);
                EventAt := Entry.Find('at');
                WhenText := '';
                if EventAt <> nil then
                  case EventAt.JSONType of
                    jtNumber: if EventAt.AsInt64 > 0 then
                      WhenText := FormatDateTime('yyyy-mm-dd hh:nn', UnixToDateTime(EventAt.AsInt64 div 1000));
                    jtString: WhenText := StringReplace(Copy(EventAt.AsString, 1, 16), 'T', ' ', []);
                  end;
                Thread.Add(TJSONObject.Create(['Kind', 'event', 'IsEvent', True,
                  'Who', Words.Text('bots', 'Bots'), 'When', WhenText, 'Text', Message]));
              end;
            end;
          end;
        end;
        if IndexStr(Status, ['queued', 'running', 'awaiting_input', 'review']) >= 0 then
        begin
          View.Add('CardID', Rows[i][2]);
          View.Add('CardTitle', Rows[i][3]);
          if View.Find('Ticker') = nil then View.Add('Ticker', BotRunTicker(Run));
          Live.Add(View);
          if Status = 'running' then Inc(Running);
          if Status = 'awaiting_input' then Inc(Waiting);
        end
        else View.Free;
      end;
      if Drawer <> nil then Thread.Sort(@BotThreadOrder);
    end;
    Activity.Sort(@BotActivityOrder);
    while Activity.Count > 30 do Activity.Delete(Activity.Count - 1);
    Summary := Words.Text('bots-summary', '%s running, %s awaiting input');
    Summary := StringReplace(Summary, '%s', IntToStr(Running), []);
    Data.Add('BotSummary', StringReplace(Summary, '%s', IntToStr(Waiting), []));
  finally
    Runs.Free;
  end;
end;

{$I tpl/rules.inc}

function RulesPageContent(Db: TWLDb; const UserId, BoardId, View, SelectedCard: string; Words: TWLTranslator;
  const Lang: string; out BoardTitle: string): string;
var R, L: TWLRows; Graph, Data, Board, Row, Trig, Act, Copy_: TJSONObject; Rules, Acts, Labels, Boards, Copies, Lists, Lanes, Tokens: TJSONArray;
  Docs: TJSONArray; i, k: Integer; CanEdit, WebhooksOff: Boolean; Ids: TStringArray; ShownView, Desc: string; BlockData, BlockRule: TJSONObject; BlockRules: TJSONArray;
begin
  Result := ''; BoardTitle := '';
  if (BoardId = '') or (Pos(#0, BoardId) > 0) or not BoardCanRead(Db, UserId, BoardId) then Exit;
  R := Db.Query('SELECT id,title,slug,color FROM boards WHERE id=' + Q(BoardId) + ';');
  if Length(R) <> 1 then Exit;
  BoardTitle := R[0][1];
  CanEdit := BoardCanAdmin(Db, UserId, BoardId);
  ShownView := View;
  WebhooksOff := SharedSettingOn(Db, 'webhooksDisabled');
  if (ShownView = 'bots') and WebhooksOff then ShownView := 'list';
  if not ((View = 'list') or (View = 'workflow') or (View = 'import') or (View = 'bots') or (View = 'blocks')) then ShownView := 'list';
  Data := TJSONObject.Create;
  BlockData := nil;
  try
    Board := TJSONObject.Create(['ID', R[0][0], 'Title', R[0][1], 'Slug', R[0][2], 'Color', R[0][3]]);
    Data.Add('Board', Board);
    Data.Add('L', Lang);
    Data.Add('View', ShownView);
    Data.Add('CanEdit', CanEdit);
    Data.Add('WebhooksOff', WebhooksOff);
    Data.Add('TriggerPalette', Palette(Words, True));
    Data.Add('ActionPalette', Palette(Words, False));
    Tokens := TJSONArray.Create(['{creator}', '{assignees}', '{members}', '{card}', '{list}', '{board}']);
    L := Db.Query('SELECT DISTINCT trim(f.name) FROM custom_fields f JOIN custom_field_boards b ON b.customFieldId=f.id ' +
      'WHERE b.boardId=' + Q(BoardId) + ' AND f.adminOnly=0 AND trim(f.name)<>'''' AND instr(f.name,''{'')=0 AND instr(f.name,''}'')=0 ' +
      'ORDER BY f.name;');
    for i := 0 to High(L) do Tokens.Add('{customField:' + L[i][0] + '}');
    Data.Add('RuleTokens', Tokens);
    Rules := TJSONArray.Create;
    Data.Add('Rules', Rules);
    if CanEdit then
    begin
      if ShownView = 'blocks' then BlockData := BlocksPayload(Words, Lang);
      if ShownView = 'bots' then
      begin
        AddBotIntegrations(Db, BoardId, Data);
        AddBotColumns(Db, BoardId, SelectedCard, Data, Words);
      end;
      Graph := TJSONObject.Create;
      try
        if not ReadBoardRules(Db, BoardId, UserId, '', Graph) then Exit;
        Docs := Graph.Arrays['rules'];
        for i := 0 to Docs.Count - 1 do
        begin
          Row := TJSONObject.Create(['ID', Str(Docs.Objects[i], '_id'), 'Title', Str(Docs.Objects[i], 'title'),
            'Enabled', not ((Docs.Objects[i].Find('enabled') <> nil) and (Docs.Objects[i].Find('enabled').JSONType = jtBoolean) and
            not Docs.Objects[i].Booleans['enabled'])]);
          BlockRule := nil;
          if BlockData <> nil then
          begin
            BlockRule := TJSONObject.Create(['ID', Row.Strings['ID'], 'Title', Row.Strings['Title']]);
            BlockData.Arrays['rules'].Add(BlockRule);
          end;
          Trig := CopyRulePart(Graph.Arrays['triggers'], Str(Docs.Objects[i], 'triggerId'));
          if Trig <> nil then
          try
            Desc := Str(Trig, 'desc');
            if Desc = '' then Desc := Str(Trig, 'activityType');
            Row.Add('Trigger', CapitalFirst(Desc));
            Copy_ := PortableDoc(Trig);
            Row.Add('TriggerDoc', Copy_.AsJSON);
            if BlockRule <> nil then BlockRule.Add('Trigger', Copy_.Clone);
            Copy_.Free;
          finally
            Trig.Free;
          end
          else
          begin
            Row.Add('Trigger', '');
            Row.Add('TriggerDoc', '{}');
          end;
          Acts := TJSONArray.Create;
          Row.Add('Actions', Acts);
          Ids := RuleActionIds(Docs.Objects[i]);
          for k := 0 to High(Ids) do
          begin
            Act := CopyRulePart(Graph.Arrays['actions'], Ids[k]);
            if Act = nil then Continue;
            Desc := Str(Act, 'desc');
            if Desc = '' then Desc := Str(Act, 'actionType');
            Acts.Add(CapitalFirst(Desc));
            if (BlockRule <> nil) and (Length(Ids) = 1) then BlockRule.Add('Action', PortableDoc(Act));
            Act.Free;
          end;
          Rules.Add(Row);
        end;
      finally
        Graph.Free;
      end;
      if BlockData <> nil then
      begin
        BlockRules := BlockData.Arrays['rules'];
        Data.Add('BlockRules', BlockRules.Clone);
        Data.Add('BlocksData', BlockData.AsJSON);
      end;
      Labels := TJSONArray.Create;
      Data.Add('Labels', Labels);
      L := Db.Query('SELECT id,COALESCE(name,'''') FROM board_labels WHERE boardId=' + Q(BoardId) + ' ORDER BY id;');
      for i := 0 to High(L) do Labels.Add(TJSONObject.Create(['ID', L[i][0], 'Name', L[i][1]]));
      // The boards an action may name: those the user may change, not
      // archived, not templates - the current one first (boardActions).
      Boards := TJSONArray.Create;
      Copies := TJSONArray.Create;
      Data.Add('Boards', Boards);
      Data.Add('CopyBoards', Copies);
      L := Db.Query('SELECT b.id,b.title FROM boards b JOIN board_members m ON m.boardId=b.id WHERE m.userId=' + Q(UserId) +
        ' AND m.isActive=1 AND b.archived=0 AND b.type NOT LIKE ''template%'' ORDER BY (b.id<>' + Q(BoardId) + '),b.title LIMIT 500;');
      for i := 0 to High(L) do
      begin
        if not BoardCanWrite(Db, UserId, L[i][0]) then Continue;
        Boards.Add(TJSONObject.Create(['ID', L[i][0], 'Title', L[i][1]]));
        Copy_ := TJSONObject.Create(['ID', L[i][0], 'Title', L[i][1], 'Current', L[i][0] = BoardId]);
        Lists := TJSONArray.Create;
        Lanes := TJSONArray.Create;
        Copy_.Add('Lists', Lists);
        Copy_.Add('Swimlanes', Lanes);
        R := Db.Query('SELECT id,title FROM lists WHERE boardId=' + Q(L[i][0]) + ' AND archived=0 AND deletedAt IS NULL ORDER BY sort LIMIT 500;');
        for k := 0 to High(R) do Lists.Add(TJSONObject.Create(['ID', R[k][0], 'Title', R[k][1], 'Board', L[i][0]]));
        R := Db.Query('SELECT id,title FROM swimlanes WHERE boardId=' + Q(L[i][0]) + ' AND archived=0 ORDER BY sort LIMIT 500;');
        for k := 0 to High(R) do Lanes.Add(TJSONObject.Create(['ID', R[k][0], 'Title', R[k][1], 'Board', L[i][0]]));
        Copies.Add(Copy_);
      end;
    end;
    Result := RenderTemplate(TPL_RULES, Data, Words, Lang);
  finally
    BlockData.Free;
    Data.Free;
  end;
end;

// ---- the methods ----------------------------------------------------------------

function MethodError(Code: Integer; const Error, Reason: string; out Answer: string): Integer;
begin
  Answer := '{"error":"' + StringToJSONString(Error) + '","reason":"' + StringToJSONString(Reason) + '"}';
  Result := Code;
end;

function StopBotRun(const T: TWLTenant; const UserId: string; Args: TJSONArray; out Answer: string): Integer;
var Id, BoardId, Raw, Tbl, Scope, Guard, Status, Snapshot, Sql: string;
  Rows: TWLRows; Run, Hints, Latest: TJSONObject; Events, EventHints: TJSONArray;
  EventAt: TJSONData; Policy: TFieldPolicy; Stamp: Int64; i: Integer;
begin
  if (Args.Count <> 1) or not (Args.Items[0] is TJSONString) then
    Exit(MethodError(400, 'Match.Error', 'Expected a run ID', Answer));
  Id := Args.Strings[0];
  if (Id = '') or (Pos(#0, Id) > 0) or not CollectionTable(T.Db, 'botRuns', Raw, Tbl) then
    Exit(MethodError(404, 'not-found', 'Bot run not found', Answer));
  Scope := DocField('_id') + '=' + Q(Id) + ' AND ' + DocField('$s.p._id.t') + '=''string''';
  Rows := T.Db.Query('SELECT json(_ferretdb_sjson) FROM ' + Tbl + ' WHERE ' + Scope + ';');
  if Length(Rows) <> 1 then Exit(MethodError(404, 'not-found', 'Bot run not found', Answer));
  Snapshot := Rows[0][0];
  Run := ExactObject(PlainDocument(Snapshot));
  try
    BoardId := Str(Run, 'boardId');
    if not BoardCanAdmin(T.Db, UserId, BoardId) then
      Exit(MethodError(403, 'not-authorized', 'Board administration required', Answer));
    Status := Str(Run, 'status');
    if IndexStr(Status, ['queued', 'running', 'awaiting_input', 'review']) >= 0 then
    begin
      Stamp := NowMs;
      Run.Delete('status'); Run.Add('status', 'stopped');
      Run.Delete('updatedAt'); Run.Add('updatedAt', Stamp);
      Run.Delete('finishedAt'); Run.Add('finishedAt', Stamp);
      if not (Run.Find('events') is TJSONArray) then
      begin
        Run.Delete('events');
        Run.Add('events', TJSONArray.Create);
      end;
      Events := Run.Arrays['events'];
      while Events.Count >= 50 do Events.Delete(0);
      Events.Add(TJSONObject.Create(['text', 'stopped', 'status', 'stopped', 'at', Stamp]));
      Policy := TFieldPolicy.Create(T.Db, UserId, BoardId, '');
      try Guard := Policy.ScopeAdminExpression(True); finally Policy.Free; end;
      Scope := Scope + ' AND json(_ferretdb_sjson)=' + Q(Snapshot);
      EventHints := TJSONArray.Create;
      Hints := TJSONObject.Create(['updatedAt', 'date', 'finishedAt', 'date', 'events', EventHints]);
      try
        for i := 0 to Events.Count - 1 do
        begin
          EventAt := nil;
          if Events.Items[i] is TJSONObject then EventAt := Events.Objects[i].Find('at');
          if (EventAt <> nil) and (EventAt.JSONType = jtNumber) then
            EventHints.Add(TJSONObject.Create(['at', 'date']))
          else EventHints.Add(TJSONObject.Create);
        end;
        Sql := 'BEGIN IMMEDIATE; SELECT CASE WHEN (' + Guard + ') AND (SELECT count(*) FROM ' +
          Tbl + ' WHERE ' + Scope + ')=1 THEN 1 ELSE json(''Bot run changed'') END; UPDATE ' + Tbl +
          ' SET _ferretdb_sjson=' + DocLiteral(Raw, TypedDocument(Run.AsJSON, Snapshot, Hints.AsJSON)) +
          ' WHERE ' + Scope + '; COMMIT;';
      finally
        Hints.Free;
      end;
      if not T.Db.Exec(Sql) then
      begin
        T.Db.Exec('ROLLBACK;');
        Latest := FindDoc(T.Db, 'botRuns', Id);
        try
          if (Latest = nil) or (Str(Latest, 'boardId') <> BoardId) or
            not BoardCanAdmin(T.Db, UserId, BoardId) then
            Exit(MethodError(409, 'bot-run-conflict', 'Bot run changed', Answer));
          Status := Str(Latest, 'status');
          if IndexStr(Status, ['stopped', 'done', 'failed']) < 0 then
            Exit(MethodError(409, 'bot-run-conflict', 'Bot run changed', Answer));
        finally
          Latest.Free;
        end;
      end
      else Status := 'stopped';
    end;
    Answer := '{"result":"' + StringToJSONString(Status) + '"}';
    Result := 200;
  finally
    Run.Free;
  end;
end;

function BotIntegrationMethod(const T: TWLTenant; const UserId, Name: string;
  Args: TJSONArray; out Answer: string): Integer;
var Input, Doc: TJSONObject; BoardId, Id, Url, Title, Token, Raw, Tbl, Sql, Scope, Guard: string;
  Policy: TFieldPolicy; Rows: TWLRows; Stamp: Int64; Creating, Shared: Boolean;
begin
  if (Args.Count <> 1) or not (Args.Items[0] is TJSONObject) then
    Exit(MethodError(400, 'Match.Error', 'Expected an integration object', Answer));
  Input := Args.Objects[0];
  BoardId := Str(Input, 'boardId');
  Id := Str(Input, '_id');
  Creating := Name = '/integrations/insert';
  if not BoardCanAdmin(T.Db, UserId, BoardId) then
    Exit(MethodError(403, 'not-authorized', 'Board administration required', Answer));
  Policy := TFieldPolicy.Create(T.Db, UserId, BoardId, '');
  try Guard := Policy.ScopeAdminExpression(True); finally Policy.Free; end;
  Shared := IsShared(T.Db);
  try
    if Creating then
    begin
      if SharedSettingOn(T.Db, 'webhooksDisabled') then
        Exit(MethodError(403, 'webhooks-disabled', 'Webhooks are turned off', Answer));
      if not Input.Get('bot', False) then
        Exit(MethodError(400, 'Match.Error', 'Expected a bot integration', Answer));
      Url := Trim(Str(Input, 'url'));
      Title := Trim(Str(Input, 'title'));
      Token := Str(Input, 'token');
      if not PublicWebhookUrl(Url) then
        Exit(MethodError(400, 'invalid-webhook-url', 'Invalid webhook URL', Answer));
      if (Title = '') or (Pos(#0, Title) > 0) or (Pos(#0, Token) > 0) then
        Exit(MethodError(400, 'Match.Error', 'Invalid bot settings', Answer));
      Id := NewId;
      Stamp := NowMs;
      Doc := TJSONObject.Create(['_id', Id, 'boardId', BoardId, 'userId', UserId, 'title', Title,
        'url', Url, 'enabled', True, 'type', 'outgoing-webhooks', 'bot', True,
        'activities', TJSONArray.Create(['bot-dispatch']), 'createdAt', Stamp, 'modifiedAt', Stamp]);
      try
        if Token <> '' then Doc.Add('token', Token);
        if Shared then
          Sql := InsertDocSql(T.Db, 'integrations', Doc, '{"createdAt":"date","modifiedAt":"date"}')
        else Sql := 'INSERT INTO integrations(id,boardId,document) VALUES(' +
          Q(Id) + ',' + Q(BoardId) + ',' + Q(Doc.AsJSON) + '); ';
      finally
        Doc.Free;
      end;
    end
    else
    begin
      if (Id = '') or (Pos(#0, Id) > 0) then
        Exit(MethodError(404, 'not-found', 'Bot not found', Answer));
      if Shared then
      begin
        if not CollectionTable(T.Db, 'integrations', Raw, Tbl) then
          Exit(MethodError(404, 'not-found', 'Bot not found', Answer));
        Scope := DocField('_id') + '=' + Q(Id) + ' AND ' + DocField('boardId') + '=' + Q(BoardId) +
          ' AND ' + DocField('$s.p.bot.t') + '=''bool'' AND ' + DocField('bot') + '=1';
      end
      else
      begin
        Tbl := 'integrations';
        Scope := 'id=' + Q(Id) + ' AND boardId=' + Q(BoardId) + ' AND json_type(document,''$.bot'')=''true''';
      end;
      Rows := T.Db.Query('SELECT 1 FROM ' + Tbl + ' WHERE ' + Scope + ';');
      if Length(Rows) <> 1 then Exit(MethodError(404, 'not-found', 'Bot not found', Answer));
      Guard := '(' + Guard + ') AND (SELECT count(*) FROM ' + Tbl + ' WHERE ' + Scope + ')=1';
      Sql := 'DELETE FROM ' + Tbl + ' WHERE ' + Scope + '; ';
    end;
    if not T.Db.Exec('BEGIN IMMEDIATE; SELECT CASE WHEN ' + Guard +
      ' THEN 1 ELSE json(''Bot integration scope changed'') END; ' + Sql + 'COMMIT;') then
    begin
      T.Db.Exec('ROLLBACK;');
      Exit(MethodError(409, 'integration-conflict', 'Could not change the bot integration', Answer));
    end;
    Answer := '{"result":{"_id":"' + StringToJSONString(Id) + '"}}';
    Result := 200;
  except
    Result := MethodError(500, 'internal-error', 'Could not change the bot integration', Answer);
  end;
end;

function ValidFieldName(const S: string): Boolean;
var i: Integer;
begin
  Result := (Length(S) >= 1) and (Length(S) <= 64) and (S[1] in ['A'..'Z', 'a'..'z']);
  if Result then
    for i := 2 to Length(S) do
      if not (S[i] in ['A'..'Z', 'a'..'z', '0'..'9', '_', '-']) then Exit(False);
end;

// Weddy's ruleValueAt: text, numbers, booleans, null, lists of them, and
// small objects of them - never an operator or a path as a key.
function ValidValue(V: TJSONData; ListOK: Boolean; Depth: Integer): Boolean;
var i: Integer;
begin
  case V.JSONType of
    jtNull, jtBoolean, jtNumber: Result := True;
    jtString: Result := Length(V.AsString) <= 10000;
    jtArray:
      begin
        Result := ListOK and (V.Count <= 1000);
        if Result then
          for i := 0 to V.Count - 1 do
            if not ValidValue(V.Items[i], False, Depth + 1) then Exit(False);
      end;
    jtObject:
      begin
        Result := (Depth < 3) and (V.Count <= 64);
        if Result then
          for i := 0 to V.Count - 1 do
            if not ValidFieldName(TJSONObject(V).Names[i]) or not ValidValue(V.Items[i], True, Depth + 1) then Exit(False);
      end;
  else Result := False;
  end;
end;

// Weddy's ruleComponent: a trigger or an action from a request.
function RuleComponent(V: TJSONData; const KindField: string; out Doc: TJSONObject; out Error: string): Boolean;
var i: Integer; Name: string;
begin
  Doc := nil; Error := '';
  if not (V is TJSONObject) or (V.Count > 64) then begin Error := 'a trigger and an action are objects'; Exit(False); end;
  Doc := TJSONObject.Create;
  for i := 0 to V.Count - 1 do
  begin
    Name := TJSONObject(V).Names[i];
    if (Name = '_id') or (Name = 'boardId') or (Name = 'createdAt') or (Name = 'modifiedAt') or (Name = 'updatedAt') then Continue;
    if not ValidFieldName(Name) then begin Error := 'a field of a trigger or an action is a plain name: ' + Name; FreeAndNil(Doc); Exit(False); end;
    if not ValidValue(V.Items[i], True, 0) then
    begin Error := 'the value of ' + Name + ' is text, a number, true or false, or a list of them'; FreeAndNil(Doc); Exit(False); end;
    Doc.Add(Name, V.Items[i].Clone);
  end;
  if Str(Doc, KindField) = '' then begin Error := KindField + ' is required'; FreeAndNil(Doc); Exit(False); end;
  Result := True;
end;

// WeKan's trigger matching fields, each unset one made "*".
procedure NormalizeTrigger(Trigger: TJSONObject);
var Fields: string; Parts: TStringArray; F: string; V: TJSONData;
begin
  case Str(Trigger, 'activityType') of
    'createCard': Fields := 'boardId,listName,userId,swimlaneName,cardTitle';
    'moveCard': Fields := 'boardId,listName,oldListName,userId,swimlaneName,cardTitle';
    'archivedCard', 'addComment', 'restoredCard': Fields := 'boardId,userId,cardTitle';
    'joinMember', 'unjoinMember', 'joinAssignee', 'unjoinAssignee': Fields := 'boardId,username,userId';
    'addChecklist', 'removeChecklist', 'completeChecklist', 'uncompleteChecklist': Fields := 'boardId,checklistName,userId';
    'addedChecklistItem', 'removedChecklistItem', 'checkedItem', 'uncheckedItem': Fields := 'boardId,checklistItemName,userId';
    'addedLabel', 'removedLabel': Fields := 'boardId,labelId,userId';
    'addAttachment', 'deleteAttachment', 'a-receivedAt', 'a-startAt', 'a-dueAt', 'a-endAt': Fields := 'boardId,userId';
  else Fields := '';
  end;
  if Fields = '' then Exit;
  Parts := Fields.Split([',']);
  for F in Parts do
  begin
    if F = 'boardId' then Continue;
    V := Trigger.Find(F);
    if (V = nil) or (V.JSONType = jtNull) or ((V.JSONType = jtString) and (V.AsString = '')) then
    begin
      Trigger.Delete(F);
      Trigger.Add(F, '*');
    end;
  end;
end;

procedure RecordRuleBleed(Db: TWLDb; const UserId, Source, Detail: string);
begin
  try
    RecordSecurityEvent(Db, UserId, 'RuleBleed', Source, 'authz', 'high', 'CWE-862', 'blocked', Detail);
  except
    // logging must never break the guard
  end;
end;

procedure RecordPositionHistoryBleed(Db: TWLDb; const UserId, Source, Detail: string);
begin
  try
    RecordSecurityEvent(Db, UserId, 'PositionHistoryBleed', Source, 'authz', 'high', 'CWE-862', 'blocked', Detail);
  except
    // logging must never break the history guard
  end;
end;

// RuleBleed (GHSA-9w4x-hf2r-hc9v): an action naming another board is kept
// only when its creator may change that board.
function RuleBoardWrite(Db: TWLDb; const UserId, BoardId: string): Boolean;
var Policy: TFieldPolicy;
begin
  if (UserId = '') or (BoardId = '') or (Pos(#0, UserId + BoardId) > 0) then Exit(False);
  Policy := TFieldPolicy.Create(Db, UserId, BoardId, '');
  try Result := Length(Db.Query('SELECT 1 WHERE ' + Policy.ScopeBoardExpression(True) + ';')) = 1;
  finally Policy.Free; end;
end;

function DestinationOK(Db: TWLDb; const UserId, BoardId: string; Action: TJSONObject): Boolean;
var Dest: string;
begin
  Dest := Str(Action, 'boardId');
  Result := (Dest = '') or (Dest = BoardId) or RuleBoardWrite(Db, UserId, Dest);
  if not Result then
    RecordRuleBleed(Db, UserId, 'rules.createRule', 'A rule''s action named a board its creator may not change.');
end;

function DateHints: string;
begin
  Result := '{"createdAt":"date","modifiedAt":"date","updatedAt":"date"}';
end;

// Weddy's insertRule: the trigger, the action and the rule, in one transaction.
function InsertRule(const T: TWLTenant; const BoardId, Title: string; Trigger, Action: TJSONObject; out Ids: string): Boolean;
var RuleId, TriggerId, ActionId, Sql: string; Rule: TJSONObject; Stamp: Int64;
begin
  Stamp := NowMs;
  NormalizeTrigger(Trigger);
  TriggerId := NewId; ActionId := NewId; RuleId := NewId;
  Trigger.Delete('_id'); Trigger.Add('_id', TriggerId);
  Trigger.Delete('boardId'); Trigger.Add('boardId', BoardId);
  Trigger.Add('createdAt', Stamp); Trigger.Add('updatedAt', Stamp);
  // #5536: an action's own board is its destination; without one, the rule's.
  if Str(Action, 'boardId') = '' then begin Action.Delete('boardId'); Action.Add('boardId', BoardId); end;
  Action.Delete('_id'); Action.Add('_id', ActionId);
  Action.Add('createdAt', Stamp); Action.Add('modifiedAt', Stamp);
  Rule := TJSONObject.Create(['_id', RuleId, 'title', Title, 'triggerId', TriggerId, 'actionId', ActionId,
    'boardId', BoardId, 'enabled', True, 'createdAt', Stamp, 'modifiedAt', Stamp]);
  try
    if Str(Trigger, 'activityType') = 'button' then
    begin
      if Str(Trigger, 'buttonType') = 'board' then Rule.Add('buttonType', 'board') else Rule.Add('buttonType', 'card');
      if Str(Trigger, 'buttonLabel') <> '' then Rule.Add('buttonLabel', Str(Trigger, 'buttonLabel'))
      else if Title <> '' then Rule.Add('buttonLabel', Title)
      else Rule.Add('buttonLabel', 'Rule');
    end;
    Sql := InsertDocSql(T.Db, 'triggers', Trigger, DateHints) + InsertDocSql(T.Db, 'actions', Action, DateHints) +
      InsertDocSql(T.Db, 'rules', Rule, DateHints);
  finally
    Rule.Free;
  end;
  Result := T.Db.Exec('BEGIN IMMEDIATE; ' + Sql + 'COMMIT;');
  if not Result then T.Db.Exec('ROLLBACK;');
  Ids := '{"_id":"' + RuleId + '","triggerId":"' + TriggerId + '","actionId":"' + ActionId + '"}';
end;

// Weddy's removeRule: the rule, and its trigger and action when no other rule
// shares them.
function RemoveRuleSql(Db: TWLDb; Rule: TJSONObject): string;
var Part, Field, Extra, Coll, Id: string; V: TJSONData; Ids: TStringArray; i: Integer; Others: TJSONArray; RuleId: string;
begin
  RuleId := Str(Rule, '_id');
  Result := DeleteDocSql(Db, 'rules', RuleId);
  for Part in ['trigger', 'action'] do
  begin
    Field := Part + 'Id'; Extra := 'extra' + UpperCase(Part[1]) + Copy(Part, 2, MaxInt) + 'Ids';
    if Part = 'trigger' then Coll := 'triggers' else Coll := 'actions';
    SetLength(Ids, 0);
    if Str(Rule, Field) <> '' then begin SetLength(Ids, 1); Ids[0] := Str(Rule, Field); end;
    V := Rule.Find(Extra);
    if V is TJSONArray then
      for i := 0 to V.Count - 1 do
        if V.Items[i].JSONType = jtString then
        begin SetLength(Ids, Length(Ids) + 1); Ids[High(Ids)] := V.Items[i].AsString; end;
    for Id in Ids do
    begin
      Others := FindDocs(Db, 'rules', DocField('_id') + '<>' + Q(RuleId) + ' AND (' + DocField(Field) + '=' + Q(Id) +
        ' OR EXISTS(SELECT 1 FROM json_each(_ferretdb_sjson,''$.' + Extra + ''') WHERE value=' + Q(Id) + '))', '');
      try
        if Others.Count = 0 then Result := Result + DeleteDocSql(Db, Coll, Id);
      finally
        Others.Free;
      end;
    end;
  end;
end;

// A rule of a board the user administers (Weddy's adminRule).
function AdminRule(Db: TWLDb; const UserId: string; Args: TJSONArray; out Rule: TJSONObject; out Code: Integer; out Answer: string): Boolean;
begin
  Rule := nil;
  Result := False;
  if (Args.Count < 1) or (Args.Items[0].JSONType <> jtString) then
  begin Code := MethodError(400, 'Match.Error', 'Expected a rule id', Answer); Exit; end;
  Rule := FindDoc(Db, 'rules', Args.Strings[0]);
  if Rule = nil then begin Code := MethodError(404, 'not-found', 'Rule not found', Answer); Exit; end;
  if not BoardCanAdmin(Db, UserId, Str(Rule, 'boardId')) then
  begin FreeAndNil(Rule); Code := MethodError(403, 'not-authorized', 'Must be a board admin', Answer); Exit; end;
  Result := True;
end;

// A document without its timestamps (WeKan's document()).
function Untimed(Doc: TJSONObject): TJSONData;
begin
  if Doc = nil then Exit(TJSONNull.Create);
  Result := Doc.Clone;
  TJSONObject(Result).Delete('createdAt');
  TJSONObject(Result).Delete('updatedAt');
  TJSONObject(Result).Delete('modifiedAt');
end;

// Pin each document read for replay, including an absent rule or part.
// A competing writer cannot replace it between the snapshot and BEGIN.
function ReplayRuleDoc(Db:TWLDb;const Collection,Id:string;var Checks:string):TJSONObject;
var Raw,Tbl,Scope,Guard:string; Rows:TWLRows;
begin
  Result:=nil;
  Guard:='0';
  if (Id<>'') and (Pos(#0,Id)=0) and CollectionTable(Db,Collection,Raw,Tbl) then
  begin
    Scope:=' FROM '+Tbl+' WHERE '+DocField('_id')+'='+Q(Id);
    Rows:=Db.Query('SELECT json(_ferretdb_sjson)'+Scope+';');
    if Length(Rows)=0 then Guard:='NOT EXISTS(SELECT 1'+Scope+')'
    else if Length(Rows)=1 then
    begin
      try
        Result:=DocumentJson(Rows[0][0]);
      except
        Checks:=Checks+'SELECT json(''Invalid rule document''); ';
        Exit;
      end;
      Guard:='EXISTS(SELECT 1'+Scope+' AND '+DocField('$s.p._id.t')+'=''string'' AND json(_ferretdb_sjson)='+Q(Rows[0][0])+')';
    end;
    Guard:=Guard+' AND EXISTS(SELECT 1 FROM _ferretdb_collections WHERE name='+Q(Collection)+' AND table_name='+Q(Raw)+')';
  end;
  Checks:=Checks+'SELECT CASE WHEN '+Guard+' THEN 1 ELSE json(''Rule document changed'') END; ';
end;

function ReadRuleSnapshot(Db: TWLDb; const RuleId: string; Checks:PAnsiString): TJSONObject;
var Rule, Part: TJSONObject; V: TJSONData; Docs: TJSONArray; i: Integer; Key, Coll, Field: string;
  function ReadPart(const Collection,Id:string):TJSONObject;
  begin
    if Checks=nil then Exit(FindDoc(Db,Collection,Id));
    Result:=ReplayRuleDoc(Db,Collection,Id,Checks^);
  end;

begin
  Result := TJSONObject.Create;
  Rule := ReadPart('rules', RuleId);
  if Rule = nil then begin Result.Add('rule', TJSONNull.Create); Exit; end;
  try
    Result.Add('rule', Untimed(Rule));
    Part := ReadPart('triggers', Str(Rule, 'triggerId'));
    Result.Add('trigger', Untimed(Part)); Part.Free;
    Part := ReadPart('actions', Str(Rule, 'actionId'));
    Result.Add('action', Untimed(Part)); Part.Free;
    for Key in ['extraTriggers', 'extraActions'] do
    begin
      if Key = 'extraTriggers' then begin Field := 'extraTriggerIds'; Coll := 'triggers'; end
      else begin Field := 'extraActionIds'; Coll := 'actions'; end;
      V := Rule.Find(Field);
      if not (V is TJSONArray) or (V.Count = 0) then Continue;
      Docs := TJSONArray.Create;
      for i := 0 to V.Count - 1 do
      begin
        if V.Items[i].JSONType = jtString then Part := ReadPart(Coll, V.Items[i].AsString) else Part := nil;
        Docs.Add(Untimed(Part));
        Part.Free;
      end;
      Result.Add(Key, Docs);
    end;
  finally
    Rule.Free;
  end;
end;

function RuleSnapshot(Db:TWLDb;const RuleId:string):TJSONObject;
begin
  Result:=ReadRuleSnapshot(Db,RuleId,nil);
end;

procedure RecordRuleHistory(Db: TWLDb; const UserId: string; Before, After: TJSONObject);
var Rule: TJSONData; Kind: string;
begin
  if (UserId = '') or (Before = nil) or (After = nil) then Exit;
  if CanonicalHistoryValue(Before) = CanonicalHistoryValue(After) then Exit;
  AnnounceToAll;
  Rule := After.Find('rule');
  if not (Rule is TJSONObject) then Rule := Before.Find('rule');
  if not (Rule is TJSONObject) then Exit;
  Kind := 'edited';
  if not (Before.Find('rule') is TJSONObject) then Kind := 'added'
  else if not (After.Find('rule') is TJSONObject) then Kind := 'removed';
  try
    RecordHistoryRow(Db, UserId, Str(TJSONObject(Rule), 'boardId'), 'rule', Str(TJSONObject(Rule), '_id'), 'rules', Kind, Before, After);
  except
    // History never fails the write it records.
  end;
end;

function RunButton(const T: TWLTenant; const UserId: string; Args: TJSONArray; out Answer: string): Integer; forward;

function ImportWrike(const T: TWLTenant; const UserId: string; Args: TJSONArray; Words: TWLTranslator; out Answer: string): Integer; forward;

function RulesMethodBody(const T: TWLTenant; const UserId, Name: string; Args: TJSONArray; out Answer: string;
  Words: TWLTranslator): Integer; forward;

// Each write of a rule between two snapshots of it: one history row (WeKan's
// withRuleHistory) when it changed something.
function RulesMethod(const T: TWLTenant; const UserId, Name: string; Args: TJSONArray; out Answer: string;
  Words: TWLTranslator): Integer;
var RuleId: string; Before, After: TJSONObject; Reply: TJSONData;
begin
  if (Name <> 'rules.createRule') and (Name <> 'rules.updateRule') and (Name <> 'rules.deleteRule') and (Name <> 'rules.setEnabled') then
    Exit(RulesMethodBody(T, UserId, Name, Args, Answer, Words));
  RuleId := '';
  if (Name <> 'rules.createRule') and (Args.Count > 0) and (Args.Items[0].JSONType = jtString) then RuleId := Args.Strings[0];
  Before := nil; After := nil;
  try
    if RuleId <> '' then Before := RuleSnapshot(T.Db, RuleId)
    else Before := TJSONObject.Create(['rule', TJSONNull.Create]);
    Result := RulesMethodBody(T, UserId, Name, Args, Answer, Words);
    if Result <> 200 then Exit;
    if Name = 'rules.createRule' then
    begin
      Reply := nil;
      try
        Reply := GetJSON(Answer);
        if (Reply is TJSONObject) and (TJSONObject(Reply).Find('result') is TJSONObject) then
          RuleId := TJSONObject(TJSONObject(Reply).Find('result')).Get('_id', '');
      except
        RuleId := '';
      end;
      Reply.Free;
    end;
    if RuleId = '' then Exit;
    After := RuleSnapshot(T.Db, RuleId);
    RecordRuleHistory(T.Db, UserId, Before, After);
  finally
    Before.Free;
    After.Free;
  end;
end;

function RulesMethodBody(const T: TWLTenant; const UserId, Name: string; Args: TJSONArray; out Answer: string;
  Words: TWLTranslator): Integer;
var BoardId, Title, Error, Ids, Sql, TriggerId, ActionId: string; Trigger, Action, Rule, Fields: TJSONObject;
  Stamp: Int64;
  // The part (trigger or action) the rule's edit writes: in place when only
  // this rule names it, else a new one. Its SQL goes into Sql; its id is the result.
  function PartFor(const Part, Collection: string; Doc: TJSONObject; const CurrentId, Changed: string): string;
  var Others: TJSONArray; Old: TJSONObject; Extra: string; Shared: Boolean;
  begin
    Extra := 'extra' + UpperCase(Part[1]) + Copy(Part, 2, MaxInt) + 'Ids';
    Others := FindDocs(T.Db, 'rules', DocField('_id') + '<>' + Q(Str(Rule, '_id')) + ' AND (' + DocField(Part + 'Id') + '=' +
      Q(CurrentId) + ' OR EXISTS(SELECT 1 FROM json_each(_ferretdb_sjson,''$.' + Extra + ''') WHERE value=' + Q(CurrentId) + '))', '');
    try
      Shared := Others.Count > 0;
    finally
      Others.Free;
    end;
    Old := nil;
    if not Shared then Old := FindDoc(T.Db, Collection, CurrentId);
    try
      if Old = nil then Result := NewId else Result := CurrentId;
      Doc.Delete('_id'); Doc.Add('_id', Result);
      Doc.Delete('boardId');
      if (Part = 'action') and (Str(TJSONObject(Args.Items[3]), 'boardId') <> '') then Doc.Add('boardId', Str(TJSONObject(Args.Items[3]), 'boardId'))
      else Doc.Add('boardId', BoardId);
      Doc.Delete('createdAt'); Doc.Add('createdAt', Stamp);
      Doc.Delete(Changed); Doc.Add(Changed, Stamp);
      if Old <> nil then
      begin
        Sql := Sql + DeleteDocSql(T.Db, Collection, CurrentId);
      end;
      Sql := Sql + InsertDocSql(T.Db, Collection, Doc, DateHints);
    finally
      Old.Free;
    end;
  end;
begin
  Answer := '';
  if (Name <> 'rules.createRule') and (Name <> 'rules.updateRule') and (Name <> 'rules.deleteRule') and
    (Name <> 'rules.setEnabled') and (Name <> 'rules.runButton') and (Name <> 'rules.importWrikeWorkflow') then Exit(0);
  if not IsShared(T.Db) then Exit(MethodError(501, 'not-supported', 'Rules need the shared store', Answer));
  if Name = 'rules.runButton' then Exit(RunButton(T, UserId, Args, Answer));
  if Name = 'rules.importWrikeWorkflow' then Exit(ImportWrike(T, UserId, Args, Words, Answer));
  if Name = 'rules.deleteRule' then
  begin
    if not AdminRule(T.Db, UserId, Args, Rule, Result, Answer) then Exit;
    try
      Sql := RemoveRuleSql(T.Db, Rule);
    finally
      Rule.Free;
    end;
    if not T.Db.Exec('BEGIN IMMEDIATE; ' + Sql + 'COMMIT;') then
    begin T.Db.Exec('ROLLBACK;'); Exit(MethodError(500, 'internal-error', 'Could not delete the rule', Answer)); end;
    Answer := '{"result":true}';
    Exit(200);
  end;
  if Name = 'rules.setEnabled' then
  begin
    if not AdminRule(T.Db, UserId, Args, Rule, Result, Answer) then Exit;
    try
      if (Args.Count < 2) or (Args.Items[1].JSONType <> jtBoolean) then Exit(MethodError(400, 'Match.Error', 'Expected boolean', Answer));
      Fields := TJSONObject.Create(['enabled', Args.Booleans[1], 'modifiedAt', NowMs]);
      try
        Sql := UpdateDocSql(T.Db, 'rules', Str(Rule, '_id'), Fields, DateHints);
      finally
        Fields.Free;
      end;
    finally
      Rule.Free;
    end;
    if not T.Db.Exec('BEGIN IMMEDIATE; ' + Sql + 'COMMIT;') then
    begin T.Db.Exec('ROLLBACK;'); Exit(MethodError(500, 'internal-error', 'Could not change the rule', Answer)); end;
    Answer := '{"result":true}';
    Exit(200);
  end;
  // createRule(boardId, title, trigger, action) / updateRule(ruleId, title, trigger, action)
  if (Args.Count < 4) or (Args.Items[0].JSONType <> jtString) or not (Args.Items[2] is TJSONObject) or
    not (Args.Items[3] is TJSONObject) or not (Args.Items[1].JSONType in [jtString, jtNull]) then
    Exit(MethodError(400, 'Match.Error', 'Expected objects', Answer));
  Title := '';
  if Args.Items[1].JSONType = jtString then Title := Trim(Args.Strings[1]);
  Rule := nil;
  if Name = 'rules.updateRule' then
  begin
    if not AdminRule(T.Db, UserId, Args, Rule, Result, Answer) then Exit;
    BoardId := Str(Rule, 'boardId');
  end
  else
  begin
    BoardId := Args.Strings[0];
    if (Pos(#0, BoardId) > 0) or (Length(T.Db.Query('SELECT 1 FROM boards WHERE id=' + Q(BoardId) + ';')) <> 1) then
      Exit(MethodError(404, 'not-found', 'Board not found', Answer));
    if not BoardCanAdmin(T.Db, UserId, BoardId) then Exit(MethodError(403, 'not-authorized', 'Must be a board admin', Answer));
  end;
  Trigger := nil; Action := nil;
  try
    if not RuleComponent(Args.Items[2], 'activityType', Trigger, Error) then Exit(MethodError(400, 'Match.Error', Error, Answer));
    if not RuleComponent(Args.Items[3], 'actionType', Action, Error) then Exit(MethodError(400, 'Match.Error', Error, Answer));
    // #5536: the Rules page names an action's destination board.
    if (TJSONObject(Args.Items[3]).Find('boardId') <> nil) and (TJSONObject(Args.Items[3]).Find('boardId').JSONType = jtString) and
      (TJSONObject(Args.Items[3]).Strings['boardId'] <> '') then
      Action.Add('boardId', TJSONObject(Args.Items[3]).Strings['boardId']);
    if not DestinationOK(T.Db, UserId, BoardId, Action) then
      Exit(MethodError(403, 'not-authorized', 'Must have write access to the destination board', Answer));
    if Title = '' then
    begin
      Title := Trim(Str(Trigger, 'desc') + ' ' + Str(Action, 'desc'));
      if Title = '' then Title := 'Rule';
    end;
    if Name = 'rules.createRule' then
    begin
      if not InsertRule(T, BoardId, Title, Trigger, Action, Ids) then
        Exit(MethodError(500, 'internal-error', 'Could not create the rule', Answer));
      Answer := '{"result":' + Ids + '}';
      Exit(200);
    end;
    // updateRule: the rule's trigger and action are changed where they are,
    // keeping their ids, as WeKan's; one another rule shares is left as it
    // is and this rule gets a copy of its own - an edit never changes
    // another rule.
    Stamp := NowMs;
    NormalizeTrigger(Trigger);
    Sql := '';
    TriggerId := PartFor('trigger', 'triggers', Trigger, Str(Rule, 'triggerId'), 'updatedAt');
    ActionId := PartFor('action', 'actions', Action, Str(Rule, 'actionId'), 'modifiedAt');
    Fields := TJSONObject.Create(['triggerId', TriggerId, 'actionId', ActionId, 'title', Title, 'modifiedAt', Stamp]);
    try
      if Str(Trigger, 'activityType') = 'button' then
      begin
        if Str(Trigger, 'buttonType') = 'board' then Fields.Add('buttonType', 'board') else Fields.Add('buttonType', 'card');
        if Str(Trigger, 'buttonLabel') <> '' then Fields.Add('buttonLabel', Str(Trigger, 'buttonLabel'))
        else Fields.Add('buttonLabel', Title);
      end
      else
      begin
        // WeKan's ruleButtonMetadata: no button, no button fields.
        Fields.Add('buttonType', TJSONNull.Create);
        Fields.Add('buttonLabel', TJSONNull.Create);
      end;
      Sql := Sql + UpdateDocSql(T.Db, 'rules', Str(Rule, '_id'), Fields, DateHints);
    finally
      Fields.Free;
    end;
    if not T.Db.Exec('BEGIN IMMEDIATE; ' + Sql + 'COMMIT;') then
    begin T.Db.Exec('ROLLBACK;'); Exit(MethodError(500, 'internal-error', 'Could not change the rule', Answer)); end;
    Answer := '{"result":true}';
    Result := 200;
  finally
    Trigger.Free; Action.Free; Rule.Free;
  end;
end;

// ---- the engine -------------------------------------------------------------------

type
  TActivity = record
    Id, Kind, UserId, BoardId, CardId, ListId, SwimlaneId, RuleBoardId: string;
    Data: TJSONObject;
  end;

function DataStr(const A: TActivity; const Name: string): string;
begin
  Result := Str(A.Data, Name);
end;

function TitleOf(Db: TWLDb; const Table, Id: string): string;
var R: TWLRows;
begin
  Result := '';
  if Id = '' then Exit;
  R := Db.Query('SELECT COALESCE(title,'''') FROM ' + Table + ' WHERE id=' + Q(Id) + ';');
  if Length(R) = 1 then Result := R[0][0];
end;

function UsernameOf(Db: TWLDb; const Id: string): string;
var R: TWLRows;
begin
  Result := '';
  if Id = '' then Exit;
  R := Db.Query('SELECT COALESCE(username,'''') FROM users WHERE id=' + Q(Id) + ';');
  if Length(R) = 1 then Result := R[0][0];
end;

// WeKan's cardTitleMatchList: "*", unset, the whole title or one of its words.
function CardTitleMatches(const Want, Title: string): Boolean;
var i, Start: Integer; W: string;
begin
  if (Want = '*') or (Want = Title) then Exit(True);
  if Want = '' then Exit(False);
  Start := 1;
  for i := 1 to Length(Title) + 1 do
    if (i > Length(Title)) or not (Title[i] in ['A'..'Z', 'a'..'z', '0'..'9', '_', #$80..#$FF]) then
    begin
      W := Copy(Title, Start, i - Start);
      if W = Want then Exit(True);
      Start := i + 1;
    end;
  Result := False;
end;

// What a trigger field is for this activity (WeKan's buildMatchingFieldsMap).
function ActivityValue(Db: TWLDb; const A: TActivity; const Field: string): string;
begin
  Result := DataStr(A, Field);
  if Result <> '' then Exit;
  case Field of
    'userId': Result := A.UserId;
    'listName': Result := TitleOf(Db, 'lists', A.ListId);
    'oldListName': Result := TitleOf(Db, 'lists', DataStr(A, 'oldListId'));
    'swimlaneName': Result := TitleOf(Db, 'swimlanes', A.SwimlaneId);
    'cardTitle': Result := TitleOf(Db, 'cards', A.CardId);
    'checklistName': Result := TitleOf(Db, 'checklists', DataStr(A, 'checklistId'));
    'checklistItemName': Result := TitleOf(Db, 'checklist_items', DataStr(A, 'checklistItemId'));
    'labelId': Result := DataStr(A, 'labelId');
    'username':
      begin
        Result := DataStr(A, 'memberId');
        if Result = '' then Result := DataStr(A, 'assigneeId');
        Result := UsernameOf(Db, Result);
      end;
  end;
end;

// The trigger fields of an activity type that a trigger may narrow.
function MatchFields(const Kind: string): TStringArray;
begin
  case Kind of
    'createCard': Result := TStringArray.Create('listName', 'userId', 'swimlaneName', 'cardTitle');
    'moveCard': Result := TStringArray.Create('listName', 'oldListName', 'userId', 'swimlaneName', 'cardTitle');
    'archivedCard', 'addComment', 'restoredCard': Result := TStringArray.Create('userId', 'cardTitle');
    'joinMember', 'unjoinMember', 'joinAssignee', 'unjoinAssignee': Result := TStringArray.Create('username', 'userId');
    'addChecklist', 'removeChecklist', 'completeChecklist', 'uncompleteChecklist':
      Result := TStringArray.Create('checklistName', 'userId');
    'addedChecklistItem', 'removedChecklistItem', 'checkedItem', 'uncheckedItem':
      Result := TStringArray.Create('checklistItemName', 'userId');
    'addedLabel', 'removedLabel': Result := TStringArray.Create('labelId', 'userId');
    'addAttachment', 'deleteAttachment', 'a-receivedAt', 'a-startAt', 'a-dueAt', 'a-endAt': Result := TStringArray.Create('userId');
  else SetLength(Result, 0);
  end;
end;

function RuleVars(Db: TWLDb; const A: TActivity): TStringList; forward;
function SubstituteVars(const Text: string; Vars: TStringList): string; forward;

function TriggerMatches(Db: TWLDb; const A: TActivity; Trigger: TJSONObject; const Fields: TStringArray): Boolean;
var F, Want, Actual, Resolved, Name: string; V: TJSONData; Vars, Names: TStringList;
begin
  V := Trigger.Find('boardId');
  if (V <> nil) and (V.JSONType = jtString) and (V.AsString <> '*') and (V.AsString <> A.BoardId) then Exit(False);
  Vars := nil;
  try
    for F in Fields do
    begin
      V := Trigger.Find(F);
      if (V = nil) or (V.JSONType = jtNull) then Continue;
      if V.JSONType <> jtString then Exit(False);
      Want := V.AsString;
      if Want = '*' then Continue;
      Actual := ActivityValue(Db, A, F);
      if (Pos('{', Want) > 0) and (Pos('}', Want) > Pos('{', Want)) then
      begin
        if Actual = '' then Exit(False);
        if Vars = nil then Vars := RuleVars(Db, A);
        Resolved := SubstituteVars(Want, Vars);
        Name := LowerCase(Trim(Want));
        if (Name = '{creator}') or (Name = '{assignees}') or (Name = '{members}') then
        begin
          Names := TStringList.Create;
          try
            Names.StrictDelimiter := True;
            Names.Delimiter := ',';
            Names.DelimitedText := Resolved;
            Name := '';
            for Name in Names do
              if Trim(Name) = Actual then Break;
            if Trim(Name) <> Actual then Exit(False);
          finally
            Names.Free;
          end;
        end
        else if Resolved <> Actual then Exit(False);
        Continue;
      end;
      if F = 'cardTitle' then
      begin
        if not CardTitleMatches(Want, Actual) then Exit(False);
        Continue;
      end;
      // A trigger names a member by username; the activity its actor by id.
      if (F = 'userId') and (Want <> Actual) and (Want = UsernameOf(Db, Actual)) then Continue;
      if Want <> Actual then Exit(False);
    end;
    Result := True;
  finally
    Vars.Free;
  end;
end;

// WeKan's textContainsMatch: a case-insensitive substring; empty never matches.
function TextContains(const Text, Needle: string): Boolean;
begin
  Result := (Trim(Needle) <> '') and (Text <> '') and
    (Pos(Utf8Lower(Needle), Utf8Lower(Text)) > 0);
end;

// #2076: forward to a later list in the board's list order, back to an earlier.
function MoveDirection(Db: TWLDb; const OldList, NewList: string): string;
var R: TWLRows; A, B: Double;
begin
  Result := '';
  R := Db.Query('SELECT o.sort,n.sort FROM lists o, lists n WHERE o.id=' + Q(OldList) + ' AND n.id=' + Q(NewList) +
    ' AND o.boardId=n.boardId;');
  if (Length(R) <> 1) or (R[0][0] = '') or (R[0][1] = '') then Exit;
  A := StrToFloatDef(R[0][0], NaN, DefaultFormatSettings);
  B := StrToFloatDef(R[0][1], NaN, DefaultFormatSettings);
  if IsNan(A) or IsNan(B) or (A = B) then Exit;
  if B > A then Result := 'forward' else Result := 'back';
end;

// The enabled rules of the activity's own board one of whose triggers it matches.
// Scheduled and activity triggers resolve only string references on
// the board being processed, including each extra trigger's BSON type.
function RulesForTrigger(Db: TWLDb; const BoardId, TriggerId: string): TJSONArray;
var Match: string;
begin
  if (BoardId = '') or (TriggerId = '') or (Pos(#0, BoardId + TriggerId) > 0) then Exit(TJSONArray.Create);
  Match := DocField('$s.p.boardId.t') + '=''string'' AND ' + DocField('boardId') + '=' + Q(BoardId) +
    ' AND ((' + DocField('$s.p.triggerId.t') + '=''string'' AND ' + DocField('triggerId') + '=' + Q(TriggerId) +
    ') OR (' + DocField('$s.p.extraTriggerIds.t') + '=''array'' AND EXISTS(' +
    'SELECT 1 FROM json_each(_ferretdb_sjson,''$.extraTriggerIds'') e WHERE e.value=' + Q(TriggerId) +
    ' AND json_extract(_ferretdb_sjson,''$.$s.p.extraTriggerIds.i[''||e.key||''].t'')=''string'')))';
  // Check action references while the original BSON types are available.
  Match := Match + ' AND (' + DocField('$s.p.actionId.t') + ' IS NULL OR ' +
    DocField('$s.p.actionId.t') + ' IN (''string'',''null'')) AND (' +
    DocField('$s.p.extraActionIds.t') + ' IS NULL OR (' + DocField('$s.p.extraActionIds.t') +
    '=''array'' AND NOT EXISTS(SELECT 1 FROM json_each(_ferretdb_sjson,''$.extraActionIds'') e ' +
    'WHERE json_extract(_ferretdb_sjson,''$.$s.p.extraActionIds.i[''||e.key||''].t'') IS NOT ''string'')))';
  Result := FindDocs(Db, 'rules', Match, DocField('createdAt') + ',' + DocField('_id'));
end;

function StoredRuleAction(Db: TWLDb; const Id: string): TJSONObject;
var Rows: TJSONArray;
begin
  Result := nil;
  if (Id = '') or (Pos(#0, Id) > 0) then Exit;
  Rows := FindDocs(Db, 'actions', DocField('_id') + '=' + Q(Id) + ' AND (' +
    DocField('$s.p.boardId.t') + ' IS NULL OR ' + DocField('$s.p.boardId.t') + ' IN (''string'',''null''))', '');
  try
    if Rows.Count = 1 then Result := TJSONObject(Rows.Extract(0));
  finally Rows.Free; end;
end;

function MatchingRules(Db: TWLDb; const A: TActivity): TJSONArray;
var Triggers, Found: TJSONArray; Fields: TStringArray; i: Integer; Seen: TStringList; Trig, Rule: TJSONObject;
  Card: TWLRows; Direction: string; Matched: Boolean; V: TJSONData; Matches: TStringArray;
  procedure AddRules(const TriggerId: string);
  var j: Integer;
  begin
    Found := RulesForTrigger(Db, A.BoardId, TriggerId);
    try
      for j := 0 to Found.Count - 1 do
      begin
        Rule := Found.Objects[j];
        V := Rule.Find('enabled');
        if (V <> nil) and (V.JSONType = jtBoolean) and not V.AsBoolean then Continue;
        if Seen.IndexOf(Str(Rule, '_id')) >= 0 then Continue;
        Seen.Add(Str(Rule, '_id'));
        Result.Add(Rule.Clone);
      end;
    finally
      Found.Free;
    end;
  end;
begin
  Result := TJSONArray.Create;
  if A.BoardId = '' then Exit;
  Seen := TStringList.Create;
  try
    Fields := MatchFields(A.Kind);
    if Length(Fields) > 0 then
    begin
      Triggers := FindDocs(Db, 'triggers', DocField('activityType') + '=' + Q(A.Kind) + ' AND (' + DocField('boardId') + '=' + Q(A.BoardId) +
        ' OR ' + DocField('boardId') + '=''*'' OR ' + DocField('boardId') + ' IS NULL)', DocField('_id'));
      try
        for i := 0 to Triggers.Count - 1 do
          if TriggerMatches(Db, A, Triggers.Objects[i], Fields) then AddRules(Str(Triggers.Objects[i], '_id'));
      finally
        Triggers.Free;
      end;
    end;
    if A.CardId <> '' then Card := Db.Query('SELECT COALESCE(title,''''),COALESCE(description,'''') FROM cards WHERE id=' + Q(A.CardId) +
      ' AND boardId=' + Q(A.BoardId) + ';')
    else SetLength(Card, 0);
    // #2076: moved forward or back.
    if (A.Kind = 'moveCard') and (DataStr(A, 'oldListId') <> '') and (A.ListId <> '') and (DataStr(A, 'oldListId') <> A.ListId) then
    begin
      Direction := MoveDirection(Db, DataStr(A, 'oldListId'), A.ListId);
      if Direction <> '' then
      begin
        Triggers := FindDocs(Db, 'triggers', DocField('activityType') + '=''moveCardDirection'' AND ' + DocField('boardId') + '=' +
          Q(A.BoardId), DocField('_id'));
        try
          for i := 0 to Triggers.Count - 1 do
          begin
            Trig := Triggers.Objects[i];
            if Str(Trig, 'direction') <> Direction then Continue;
            if (Str(Trig, 'cardTitle') <> '') and (Length(Card) = 1) and not CardTitleMatches(Str(Trig, 'cardTitle'), Card[0][0]) then Continue;
            AddRules(Str(Trig, '_id'));
          end;
        finally
          Triggers.Free;
        end;
      end;
    end;
    // #3092: the card matches the advanced filter - the Filter sidebar's own
    // language, against the card's current state, on any card activity. A
    // filter that does not parse, or names a field the board has not, never
    // matches.
    if (A.CardId <> '') and (Length(Card) = 1) then
    begin
      Triggers := FindDocs(Db, 'triggers', DocField('activityType') + '=''advancedFilterTrigger'' AND ' + DocField('boardId') + '=' +
        Q(A.BoardId), DocField('_id'));
      try
        for i := 0 to Triggers.Count - 1 do
          if AdvancedFilterCards(Db, A.BoardId, Str(Triggers.Objects[i], 'advancedFilter'), Matches) and
            (IndexStr(A.CardId, Matches) >= 0) then AddRules(Str(Triggers.Objects[i], '_id'));
      finally
        Triggers.Free;
      end;
    end;
    // #2194: the card's title or description contains a text.
    if ((A.Kind = 'createCard') or (A.Kind = 'a-changedTitle') or (A.Kind = 'a-changedDescription')) and (Length(Card) = 1) then
    begin
      Triggers := FindDocs(Db, 'triggers', DocField('activityType') + '=''textContainsTrigger'' AND ' + DocField('boardId') + '=' +
        Q(A.BoardId), DocField('_id'));
      try
        for i := 0 to Triggers.Count - 1 do
        begin
          Matched := TextContains(Card[0][0], Str(Triggers.Objects[i], 'textContains')) or
            TextContains(Card[0][1], Str(Triggers.Objects[i], 'textContains'));
          if Matched then AddRules(Str(Triggers.Objects[i], '_id'));
        end;
      finally
        Triggers.Free;
      end;
    end;
  finally
    Seen.Free;
  end;
end;

// WeKan's rule variables: what an action's text may name.
function RuleVars(Db: TWLDb; const A: TActivity): TStringList;
var R: TWLRows; Member: string; i: Integer;
  function Names(const Sql: string): string;
  var N: TWLRows; i: Integer;
  begin
    Result := '';
    N := Db.Query(Sql);
    for i := 0 to High(N) do
      if N[i][0] <> '' then
      begin
        if Result <> '' then Result := Result + ', ';
        Result := Result + N[i][0];
      end;
  end;
begin
  Result := TStringList.Create;
  Result.Values['date'] := FormatDateTime('yyyy-mm-dd', Now);
  Result.Values['time'] := FormatDateTime('hh:nn:ss', Now);
  Result.Values['datetime'] := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now);
  Result.Values['boardname'] := TitleOf(Db, 'boards', A.BoardId);
  Result.Values['board'] := Result.Values['boardname'];
  Result.Values['username'] := UsernameOf(Db, A.UserId);
  Result.Values['user'] := Result.Values['username'];
  Member := DataStr(A, 'memberId');
  if Member = '' then Member := A.UserId;
  Result.Values['membername'] := UsernameOf(Db, Member);
  Result.Values['member'] := Result.Values['membername'];
  if A.CardId = '' then Exit;
  R := Db.Query('SELECT COALESCE(title,''''),COALESCE(description,''''),COALESCE(cardNumber,0),COALESCE(listId,''''),' +
    'COALESCE(swimlaneId,''''),COALESCE(userId,'''') FROM cards WHERE id=' + Q(A.CardId) + ';');
  if Length(R) <> 1 then Exit;
  Result.Values['cardname'] := R[0][0]; Result.Values['cardtitle'] := R[0][0]; Result.Values['card'] := R[0][0];
  Result.Values['description'] := R[0][1];
  Result.Values['cardnumber'] := R[0][2];
  Result.Values['listname'] := TitleOf(Db, 'lists', R[0][3]); Result.Values['list'] := Result.Values['listname'];
  Result.Values['swimlanename'] := TitleOf(Db, 'swimlanes', R[0][4]);
  Result.Values['creator'] := UsernameOf(Db, R[0][5]);
  Result.Values['assignees'] := Names('SELECT u.username FROM card_assignees a JOIN users u ON u.id=a.userId WHERE a.cardId=' +
    Q(A.CardId) + ' ORDER BY u.username;');
  Result.Values['members'] := Names('SELECT u.username FROM card_members m JOIN users u ON u.id=m.userId WHERE m.cardId=' +
    Q(A.CardId) + ' ORDER BY u.username;');
  R := Db.Query('SELECT trim(f.name), CASE f.type ' +
    'WHEN ''dropdown'' THEN (SELECT d.name FROM custom_field_dropdown_items d WHERE d.customFieldId=f.id AND d.id=v.value) ' +
    'WHEN ''dropdownMultiSelect'' THEN (SELECT group_concat(d.name,'', '') FROM ' +
    'json_each(CASE WHEN json_valid(v.value) THEN v.value ELSE ''[]'' END) j ' +
    'JOIN custom_field_dropdown_items d ON d.customFieldId=f.id AND d.id=j.value) ' +
    'ELSE v.value END FROM card_custom_field_values v JOIN cards c ON c.id=v.cardId ' +
    'JOIN custom_fields f ON f.id=v.customFieldId JOIN custom_field_boards b ON b.customFieldId=f.id AND b.boardId=c.boardId ' +
    'WHERE c.id=' + Q(A.CardId) + ' AND c.boardId=' + Q(A.BoardId) + ' AND f.adminOnly=0 ORDER BY f.id;');
  for i := 0 to High(R) do
    if (R[i][0] <> '') and (Pos('=', R[i][0]) = 0) and (R[i][1] <> '') then
      Result.Values['customfield:' + Utf8Lower(R[i][0])] := R[i][1];
end;

// {name} becomes the variable; an unknown one stays as it is.
function SubstituteVars(const Text: string; Vars: TStringList): string;
var i, Close: Integer; Name: string;
begin
  Result := '';
  i := 1;
  while i <= Length(Text) do
  begin
    if Text[i] = '{' then
    begin
      Close := Pos('}', Copy(Text, i + 1, MaxInt));
      if Close > 0 then
      begin
        Name := Utf8Lower(Copy(Text, i + 1, Close - 1));
        if (Name <> '') and (Pos('{', Name) = 0) and (Vars.IndexOfName(Name) >= 0) then
        begin
          Result := Result + Vars.Values[Name];
          i := i + Close + 1;
          Continue;
        end;
      end;
    end;
    Result := Result + Text[i];
    Inc(i);
  end;
end;

// The activity of a rule's change to a card, where the card is - or, for a
// move, at Place ('list','swimlane' quoted), where it goes.
function ActivitySql(const Kind, UserId, CardId, Extra: string; const Place: string = 'listId,swimlaneId'): string;
var Stamp: string;
begin
  Stamp := Q(NowIso);
  Result := 'INSERT INTO activities(id,activityType,userId,boardId,cardId,listId,swimlaneId,createdAt,modifiedAt,data_json) ' +
    'SELECT ' + Q(NewId) + ',' + Q(Kind) + ',' + Q(UserId) + ',boardId,id,' + Place + ',' + Stamp + ',' + Stamp +
    ',json_patch(json_object(''cardTitle'',title),' + Q(Extra) + ') FROM cards WHERE id=' + Q(CardId) + '; ';
end;

// The users an action's username names: the acting user, or usernames - a
// {token} naming several, comma-separated.
function RuleUsers(Db: TWLDb; const A: TActivity; const Value: string; Vars: TStringList): TStringArray;
var Names: TStringArray; N: string; R: TWLRows;
begin
  Result := nil;
  if Value = '_actinguser_' then
  begin
    if A.UserId <> '' then Result := TStringArray.Create(A.UserId);
    Exit;
  end;
  if Pos('{', Value) > 0 then Names := SubstituteVars(Value, Vars).Split([','])
  else Names := TStringArray.Create(Value);
  for N in Names do
  begin
    if (Trim(N) = '') or (Pos('{', N) > 0) then Continue;
    R := Db.Query('SELECT id FROM users WHERE username=' + Q(Trim(N)) + ';');
    if Length(R) = 1 then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := R[0][0];
    end;
  end;
end;

procedure RecordRuleCanary(Db: TWLDb; const UserId: string);
begin
  RecordRuleBleed(Db, UserId, 'canary:rule.cross-board-write', 'A rule action named a board its user may not change.');
end;

// Check the live actor before looking up any destination list or lane.
function RuleTarget(Db: TWLDb; const A: TActivity; Act: TJSONObject; out Dest: string): Boolean;
begin
  Dest := Str(Act, 'boardId');
  if (Dest = '') or (Dest = A.RuleBoardId) then Dest := A.BoardId;
  Result := RuleBoardWrite(Db, A.UserId, Dest);
  if not Result then RecordRuleCanary(Db, A.UserId);
end;

function RuleListId(Db: TWLDb; const BoardId, Title: string): string;
var R: TWLRows;
begin
  Result := '';
  if (Title = '') or (Pos(#0, Title) > 0) then Exit;
  R := Db.Query('SELECT id FROM lists WHERE boardId=' + Q(BoardId) + ' AND title=' + Q(Title) +
    ' AND archived=0 AND deletedAt IS NULL ORDER BY sort,id LIMIT 1;');
  if Length(R) = 1 then Result := R[0][0];
end;

function RuleLaneId(Db: TWLDb; const BoardId, Title: string): string;
var R: TWLRows;
begin
  Result := '';
  if Pos(#0, Title) > 0 then Exit;
  R := Db.Query('SELECT id FROM swimlanes WHERE boardId=' + Q(BoardId) +
    ' AND archived=0 ORDER BY (title=' + Q(Title) + ') DESC,sort,id LIMIT 1;');
  if Length(R) = 1 then Result := R[0][0];
end;

// Reuse the structural move for cross-board transfers so attachments,
// assignments and other board-owned data follow the same rules as manual moves.
function PlaceRuleCard(Db: TWLDb; const A: TActivity; const FromList, FromLane, Dest, ListId, LaneId: string;
  Top: Boolean): Boolean;
var Sort, Guard, Before, Sql, Error, Scope, Target, SourceGrant, TargetGrant: string;
begin
  Result := False;
  if (ListId = '') or (LaneId = '') or (Pos(#0, ListId + LaneId + A.CardId + FromLane) > 0) then Exit;
  if not ListChange(Db, A.UserId, A.BoardId, FromList, '', wlsec.WriteBoard, SourceGrant) or
     not ListChange(Db, A.UserId, Dest, ListId, '', wlsec.WriteBoard, TargetGrant) then Exit;
  Guard := 'SELECT CASE WHEN (' + SourceGrant + ') AND (' + TargetGrant +
    ') AND EXISTS(SELECT 1 FROM lists WHERE id=' + Q(ListId) + ' AND boardId=' + Q(Dest) +
    ' AND archived=0 AND deletedAt IS NULL AND (COALESCE(swimlaneId,'''')='''' OR swimlaneId=' + Q(LaneId) +
    ')) AND EXISTS(SELECT 1 FROM swimlanes WHERE boardId=' + Q(Dest) + ' AND id=' + Q(LaneId) +
    ' AND archived=0) THEN 1 ELSE json(''Rule placement changed'') END; ';
  Scope := 'id=' + Q(A.CardId) + ' AND boardId=' + Q(A.BoardId) + ' AND listId=' + Q(FromList) +
    ' AND COALESCE(swimlaneId,'''')=' + Q(FromLane) + ' AND archived=0 AND deletedAt IS NULL';
  Before := Guard + 'SELECT CASE WHEN EXISTS(SELECT 1 FROM cards WHERE ' + Scope +
    ') THEN 1 ELSE json(''Rule source changed'') END; ';
  Target := 'boardId=' + Q(Dest) + ' AND listId=' + Q(ListId) + ' AND swimlaneId=' + Q(LaneId);
  Sort := '(SELECT ' + IfThen(Top, 'COALESCE(min(sort),0)-1', 'COALESCE(max(sort),0)+1') +
    ' FROM cards WHERE ' + Target + ' AND archived=0 AND deletedAt IS NULL AND id<>' + Q(A.CardId) + ')';
  if Dest <> A.BoardId then
  begin
    if MoveCardToAnotherBoard(Db, A.UserId, A.BoardId, A.CardId, Dest, LaneId, ListId, '',
      Error, Before, Sort, @Sql) <> 200 then Exit;
  end
  else
  begin
    Sql := Before;
    if (ListId <> FromList) or (LaneId <> FromLane) then
      Sql := Sql + ActivitySql('moveCard', A.UserId, A.CardId,
        '{"oldListId":"' + StringToJSONString(FromList) + '","oldSwimlaneId":"' + StringToJSONString(FromLane) + '"}',
        Q(ListId) + ',' + Q(LaneId));
    Sql := Sql + 'UPDATE cards SET listId=' + Q(ListId) + ',swimlaneId=' + Q(LaneId) + ',sort=' + Sort +
      ',modifiedAt=' + Q(NowIso) + ' WHERE ' + Scope + '; ';
  end;
  Result := Db.Exec('BEGIN IMMEDIATE; ' + Sql + Guard + 'SELECT CASE WHEN EXISTS(SELECT 1 FROM cards WHERE ' +
    Target + ' AND id=' + Q(A.CardId) + ' AND deletedAt IS NULL) THEN 1 ELSE json(''Rule move failed'') END; COMMIT;');
  if not Result then Db.Exec('ROLLBACK;');
end;

procedure RuleMoveCard(Db: TWLDb; const A: TActivity; Act: TJSONObject; Vars: TStringList);
var Card: TWLRows; Dest, ListName, ListId, LaneName, LaneId: string;
begin
  if not RuleTarget(Db, A, Act, Dest) then Exit;
  Card := Db.Query('SELECT c.listId,c.swimlaneId,s.title FROM cards c LEFT JOIN swimlanes s ON s.id=c.swimlaneId ' +
    'AND s.boardId=c.boardId WHERE c.id=' + Q(A.CardId) + ' AND c.boardId=' + Q(A.BoardId) +
    ' AND c.archived=0 AND c.deletedAt IS NULL;');
  if Length(Card) <> 1 then Exit;
  ListName := Str(Act, 'listName');
  ListId := '';
  if ListName <> '*' then ListId := RuleListId(Db, Dest, SubstituteVars(ListName, Vars));
  if ListId = '' then
  begin
    // A missing list falls back to the original board, never an unrelated lane.
    Dest := A.BoardId;
    ListId := Card[0][0];
  end;
  LaneName := Str(Act, 'swimlaneName');
  if (LaneName = '') or (LaneName = '*') then
  begin
    if Dest = A.BoardId then LaneId := Card[0][1]
    else LaneId := RuleLaneId(Db, Dest, Card[0][2]);
  end
  else LaneId := RuleLaneId(Db, Dest, SubstituteVars(LaneName, Vars));
  PlaceRuleCard(Db, A, Card[0][0], Card[0][1], Dest, ListId, LaneId, Str(Act, 'actionType') = 'moveCardToTop');
end;

procedure RuleMoveAll(Db: TWLDb; const A: TActivity; Act: TJSONObject);
var Dest, FromList, ListId, Lane, Grant: string; Batch: TWLRows; Item: TActivity; I: Integer; Remaining: Int64;
begin
  if not RuleTarget(Db, A, Act, Dest) then Exit;
  FromList := RuleListId(Db, A.BoardId, Str(Act, 'fromListName'));
  ListId := RuleListId(Db, Dest, Str(Act, 'listName'));
  if (ListId = '') or (FromList = '') or (FromList = ListId) then Exit;
  if not ListChange(Db, A.UserId, A.BoardId, FromList, '', wlsec.WriteBoard, Grant) or
     not ListChange(Db, A.UserId, Dest, ListId, '', wlsec.WriteBoard, Grant) then Exit;
  // Bound this run even if other writers continue adding cards.
  Batch := Db.Query('SELECT count(*) FROM cards WHERE boardId=' + Q(A.BoardId) + ' AND listId=' + Q(FromList) +
    ' AND archived=0 AND deletedAt IS NULL;');
  if Length(Batch) <> 1 then Exit;
  Remaining := StrToInt64Def(Batch[0][0], 0);
  Item := A;
  while Remaining > 0 do
  begin
    Batch := Db.Query('SELECT c.id,c.swimlaneId,s.title FROM cards c LEFT JOIN swimlanes s ON s.id=c.swimlaneId ' +
      'AND s.boardId=c.boardId WHERE c.boardId=' + Q(A.BoardId) + ' AND c.listId=' + Q(FromList) +
      ' AND c.archived=0 AND c.deletedAt IS NULL ORDER BY c.sort,c.id LIMIT ' + IntToStr(Min(Remaining, Int64(100))) + ';');
    if Length(Batch) = 0 then Exit;
    Dec(Remaining, Length(Batch));
    for I := 0 to High(Batch) do
    begin
      Item.CardId := Batch[I][0];
      Lane := Batch[I][1];
      if Dest <> A.BoardId then Lane := RuleLaneId(Db, Dest, Batch[I][2]);
      if not PlaceRuleCard(Db, Item, FromList, Batch[I][1], Dest, ListId, Lane, False) then Exit;
    end;
  end;
end;

function DateField(const F: string): Boolean;
begin
  Result := (F = 'startAt') or (F = 'endAt') or (F = 'dueAt') or (F = 'receivedAt');
end;

// WeKan's relativeDateOffset: now moved by whole units.
function RelativeDate(Act: TJSONObject): string;
var V: TJSONData; Amount: Integer; Base: TDateTime; S: string;
begin
  V := Act.Find('days');
  Amount := 0;
  if V <> nil then
    case V.JSONType of
      jtNumber: Amount := Trunc(V.AsFloat);
      jtString:
        begin
          S := Trim(V.AsString);
          while (S <> '') and not (S[Length(S)] in ['0'..'9']) do Delete(S, Length(S), 1);
          Amount := StrToIntDef(S, 0);
        end;
    end;
  Base := LocalTimeToUniversal(Now);
  case Str(Act, 'unit') of
    'minutes': Base := IncMinute(Base, Amount);
    'hours': Base := IncHour(Base, Amount);
    'weeks': Base := IncWeek(Base, Amount);
    'months': Base := IncMonth(Base, Amount);
  else Base := IncDay(Base, Amount);
  end;
  Result := FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"', Base);
end;

// One action of a rule, on the activity's card, as the activity's user.
// The copy actions that made each card of this run (WeKan's copy chain): a
// card made by a copy action is never copied by that action again, so a rule
// "when a card is added, copy it" copies each new card once.
threadvar
  CopyChain: TStringList;

procedure RuleCopyCard(const T: TWLTenant; const A: TActivity; Act: TJSONObject);
var Key, Chain, Dest, NewCard, Error: string;
begin
  Key := Str(Act, '_id');
  if Key = '' then Key := Str(Act, 'boardId') + '/' + Str(Act, 'listId') + '/' + Str(Act, 'swimlaneId');
  Chain := '';
  if CopyChain <> nil then Chain := CopyChain.Values[A.CardId];
  if Pos('|' + Key + '|', Chain) > 0 then Exit;
  if not RuleTarget(T.Db, A, Act, Dest) then Exit;
  // A stored action's list and swimlane are the destination board's own, not
  // archived: an action edited to name another board's list copies nothing.
  if (Length(T.Db.Query('SELECT 1 FROM lists WHERE id=' + Q(Str(Act, 'listId')) + ' AND boardId=' + Q(Dest) +
    ' AND archived=0 AND deletedAt IS NULL;')) <> 1) or
    (Length(T.Db.Query('SELECT 1 FROM swimlanes WHERE id=' + Q(Str(Act, 'swimlaneId')) + ' AND boardId=' + Q(Dest) +
    ' AND archived=0;')) <> 1) then Exit;
  // CopyViewCard checks the rest: both boards writable, the card on its own.
  if CopyViewCard(T, A.UserId, A.BoardId, A.CardId, Dest, Str(Act, 'swimlaneId'), Str(Act, 'listId'), '', NewCard, Error) <> 200 then Exit;
  if NewCard = '' then Exit;
  if CopyChain = nil then CopyChain := TStringList.Create;
  if Chain = '' then Chain := '|';
  CopyChain.Values[NewCard] := Chain + Key + '|';
end;

// sortList: the cards of a list - named, or the card's own - in the card's
// swimlane, ordered by name, created, modified or (the default) due date.
procedure RuleSortList(Db: TWLDb; const A: TActivity; Act: TJSONObject);
var Card: TWLRows; ListId, Order, Sql, Grant, Guard, Scope, Dest: string;
begin
  if not RuleTarget(Db, A, Act, Dest) then Exit;
  Card := Db.Query('SELECT listId,swimlaneId FROM cards WHERE id=' + Q(A.CardId) +
    ' AND boardId=' + Q(A.BoardId) + ' AND deletedAt IS NULL;');
  if Length(Card) <> 1 then Exit;
  ListId := Card[0][0];
  if (Str(Act, 'listName') <> '') and (Str(Act, 'listName') <> '*') then
    ListId := RuleListId(Db, A.BoardId, Str(Act, 'listName'));
  if (ListId = '') or not ListChange(Db, A.UserId, A.BoardId, ListId, '', wlsec.WriteBoard, Grant) then Exit;
  case Str(Act, 'sortField') of
    'name': Order := 'lower(title)';
    'created': Order := 'createdAt';
    'modified': Order := 'modifiedAt';
  else Order := 'dueAt IS NULL, dueAt';
  end;
  Scope := 'boardId=' + Q(A.BoardId) + ' AND listId=' + Q(ListId) + ' AND swimlaneId=' + Q(Card[0][1]) +
    ' AND archived=0 AND deletedAt IS NULL';
  Guard := 'SELECT CASE WHEN (' + Grant + ') AND EXISTS(SELECT 1 FROM lists WHERE boardId=' + Q(A.BoardId) +
    ' AND id=' + Q(ListId) + ' AND archived=0 AND deletedAt IS NULL) AND EXISTS(SELECT 1 FROM cards WHERE id=' +
    Q(A.CardId) + ' AND boardId=' + Q(A.BoardId) + ' AND listId=' + Q(Card[0][0]) + ' AND swimlaneId=' +
    Q(Card[0][1]) + ' AND deletedAt IS NULL) THEN 1 ELSE json(''Rule sort changed'') END; ';
  Sql := 'WITH ranked AS MATERIALIZED (SELECT id,row_number() OVER (ORDER BY ' + Order +
    ',sort,id)-1 AS position FROM cards WHERE ' + Scope + ') UPDATE cards SET sort=' +
    '(SELECT position FROM ranked WHERE ranked.id=cards.id) WHERE ' + Scope + '; ';
  if not Db.Exec('BEGIN IMMEDIATE; ' + Guard + Sql + Guard + 'COMMIT;') then Db.Exec('ROLLBACK;');
end;

// linkCard: a linked card of this one in a list (by name) and swimlane (by
// name, else the first) of a board its user may change (RuleBleed's canary
// otherwise).
procedure RuleLinkCard(Db: TWLDb; const A: TActivity; Act: TJSONObject);
var Dest, ListId, LaneId, Reply, Error: string;
begin
  if not RuleTarget(Db, A, Act, Dest) then Exit;
  ListId := RuleListId(Db, Dest, Str(Act, 'listName'));
  if ListId = '' then Exit;
  LaneId := RuleLaneId(Db, Dest, Str(Act, 'swimlaneName'));
  if LaneId = '' then Exit;
  CreateLinkedCard(Db, A.UserId, Dest, ListId, LaneId, A.CardId, A.BoardId, False, False, Reply, Error);
end;

// createCard: a card named by the action (its {variables} filled) in a list
// of the rule's board - named, or the triggering card's own - in a swimlane
// named, the card's own, or the board's first.
procedure RuleCreateCard(Db: TWLDb; const A: TActivity; Act: TJSONObject; Vars: TStringList);
var Title, ListId, LaneId, Name: string; R, Card: TWLRows;
begin
  Title := Trim(SubstituteVars(Str(Act, 'cardName'), Vars));
  if (Title = '') or (A.UserId = '') then Exit;
  Card := nil;
  if A.CardId <> '' then Card := Db.Query('SELECT listId,swimlaneId FROM cards WHERE id=' + Q(A.CardId) + ' AND boardId=' + Q(A.BoardId) + ';');
  Name := Str(Act, 'listName');
  if (Name <> '') and (Name <> '*') then
  begin
    R := Db.Query('SELECT id FROM lists WHERE boardId=' + Q(A.BoardId) + ' AND title=' + Q(SubstituteVars(Name, Vars)) +
      ' AND archived=0 AND deletedAt IS NULL ORDER BY sort LIMIT 1;');
    if Length(R) <> 1 then Exit;
    ListId := R[0][0];
  end
  else if Length(Card) = 1 then ListId := Card[0][0]
  else Exit;
  LaneId := '';
  Name := Str(Act, 'swimlaneName');
  if (Name <> '') and (Name <> '*') then
  begin
    R := Db.Query('SELECT id FROM swimlanes WHERE boardId=' + Q(A.BoardId) + ' AND title=' + Q(SubstituteVars(Name, Vars)) +
      ' AND archived=0 LIMIT 1;');
    if Length(R) = 1 then LaneId := R[0][0];
  end
  else if Length(Card) = 1 then LaneId := Card[0][1];
  if LaneId = '' then
  begin
    R := Db.Query('SELECT id FROM swimlanes WHERE boardId=' + Q(A.BoardId) + ' AND archived=0 ORDER BY sort LIMIT 1;');
    if Length(R) <> 1 then Exit;
    LaneId := R[0][0];
  end;
  if not Db.Exec('BEGIN IMMEDIATE; ' + CardCreateSql(Db,A.BoardId, ListId, LaneId, NewId, A.UserId, Title, '', 'NULL',
    '(SELECT COALESCE(max(sort),-1)+1 FROM cards WHERE listId=' + Q(ListId) + ' AND swimlaneId=' + Q(LaneId) + ')') + 'COMMIT;') then
    Db.Exec('ROLLBACK;');
end;

procedure RuleArchiveCard(Db:TWLDb;const Activity:TActivity;Archive:Boolean);
var Scope,Before,After,Stamp,ArchivedAt,Kind:string;
begin
  Scope:='id='+Q(Activity.CardId)+' AND boardId='+Q(Activity.BoardId)+' AND deletedAt IS NULL';
  Before:=IntToStr(Ord(not Archive));
  After:=IntToStr(Ord(Archive));
  Stamp:=Q(NowIso);
  ArchivedAt:='NULL';Kind:='restoredCard';
  if Archive then begin ArchivedAt:=Stamp;Kind:='archivedCard';end;
  if Db.Exec('BEGIN IMMEDIATE; SELECT CASE WHEN EXISTS(SELECT 1 FROM cards WHERE '+Scope+
    ' AND COALESCE(archived,0)='+Before+') THEN 1 ELSE json(''Card archive state changed'') END; '+
    'UPDATE cards SET archived='+After+',archivedAt='+ArchivedAt+',modifiedAt='+Stamp+' WHERE '+Scope+
    '; SELECT CASE WHEN EXISTS(SELECT 1 FROM cards WHERE '+Scope+' AND archived='+After+
    ') THEN 1 ELSE json(''Rule archive failed'') END; '+ActivitySql(Kind,Activity.UserId,Activity.CardId,'{}')+'COMMIT;') then
    RecordCardBooleanHistory(Db,Activity.UserId,Activity.BoardId,Activity.CardId,'archived',not Archive,Archive)
  else Db.Exec('ROLLBACK;');
end;

function RuleMailReactionSummary(Db:TWLDb;const A:TActivity;const CommentId:string):string;
var Row:TWLRow; Source,TableName,Sql,Emoji:string;
begin
  Result:='';
  Source:='';
  if IsShared(Db) then
  begin
    if not CollectionTable(Db,'card_comment_reactions',Source,TableName) then Exit;
  end
  else if Length(Db.Query('SELECT 1 FROM sqlite_master WHERE type=''table'' AND name=''_wl_comment_reactions'';'))=0 then Exit;
  Sql:=ReactionMembersSql(Source,A.BoardId,A.CardId,CommentId);
  for Row in Db.Query('SELECT code,count(DISTINCT person) FROM ('+Sql+
    ') GROUP BY code ORDER BY length(code),code;') do
  begin
    Emoji:=ReactionEmoji(Row[0]);
    if Emoji<>'' then Result:=Result+IfThen(Result<>'',', ','')+Emoji+' '+Row[1];
  end;
end;

function RuleMailDiscussion(Db:TWLDb; const A:TActivity; out Text:string; CommentsOnly:Boolean=False):Boolean;
const MaxDiscussionBytes=768*1024;
var Checks,Items,Comments:TJSONArray; Check,Item,Comment:TJSONObject; Scope,Title,LinkedId:string; Linked:TWLRows; I,J:Integer;
  function AddLine(const Line:string):Boolean;
  begin
    Result:=Length(Text)+Length(Line)+1<=MaxDiscussionBytes;
    if Result then Text:=Text+Line+#10;
  end;
  function AddDate(const Prefix:string; Row:TJSONObject; const Key:string):Boolean;
  var DateValue:TJSONData; Stamp:TDateTime;
  begin
    DateValue:=Row.Find(Key);
    if (DateValue<>nil) and (DateValue.JSONType=jtNumber) then
    begin
      Stamp:=UnixToDateTime(DateValue.AsInt64 div 1000,True)+(DateValue.AsInt64 mod 1000)/MSecsPerDay;
      Exit(AddLine(Prefix+FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"',Stamp)));
    end;
    if (DateValue is TJSONString) and TryISO8601ToDate(DateValue.AsString,Stamp,True) then
      Exit(AddLine(Prefix+FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"',Stamp)));
    Result:=True;
  end;
begin
  Text:='';
  Scope:=DocField('cardId')+'='+Q(A.CardId)+' AND '+DocField('deletedAt')+' IS NULL';
  Checks:=nil; Items:=nil; Comments:=nil;
  try
    if CommentsOnly then
    begin Checks:=TJSONArray.Create; Items:=TJSONArray.Create; end
    else
    begin
      Checks:=FindDocs(Db,'checklists',Scope,DocField('sort')+','+DocField('_id'));
      Items:=FindDocs(Db,'checklistItems',Scope,DocField('sort')+','+DocField('_id'));
    end;
    Comments:=FindDocs(Db,'card_comments',Scope+' AND '+DocField('boardId')+'='+Q(A.BoardId),
      DocField('createdAt')+','+DocField('_id'));
    if (Checks.Count>0) and not AddLine('Checklists:') then Exit(False);
    for I:=0 to Checks.Count-1 do
    begin
      Check:=Checks.Objects[I];
      if not AddLine(Str(Check,'title')) or not AddDate('  Due: ',Check,'dueAt') or
        not AddDate('  Finished: ',Check,'finishedAt') then Exit(False);
      Title:=Str(Check,'resetInterval');
      if (Title<>'') and not AddLine('  Reset interval: '+Title) then Exit(False);
      if not AddDate('  Last reset: ',Check,'lastResetAt') then Exit(False);
      for J:=0 to Items.Count-1 do
      begin
        Item:=Items.Objects[J];
        if Str(Item,'checklistId')<>Str(Check,'_id') then Continue;
        if not AddLine('  ['+IfThen(Item.Get('isFinished',False),'x',' ')+'] '+Str(Item,'title')) or
          not AddDate('    Due: ',Item,'dueAt') then Exit(False);
        LinkedId:=Str(Item,'linkedCardId');
        if LinkedId='' then Continue;
        Linked:=Db.Query('SELECT c.boardId,c.title FROM cards c JOIN boards b ON b.id=c.boardId '+
          'WHERE c.id='+Q(LinkedId)+' AND c.deletedAt IS NULL AND b.archived=0;');
        if (Length(Linked)=1) and (Linked[0][1]<>'') and
          (BoardCanRead(Db,A.UserId,Linked[0][0]) or
           (AssignedOnlyMember(Db,A.UserId,Linked[0][0]) and CardAssignedTo(Db,A.UserId,Linked[0][0],LinkedId))) then
          if not AddLine('    Converted subtask: '+Linked[0][1]) then Exit(False);
      end;
    end;
    if Comments.Count>0 then
    begin
      if (Text<>'') and not AddLine('') then Exit(False);
      if not AddLine('Comments:') then Exit(False);
    end;
    for I:=0 to Comments.Count-1 do
    begin
      Comment:=Comments.Objects[I];
      Title:=UsernameOf(Db,Str(Comment,'userId'));
      if Title='' then Title:='Unknown user';
      if not AddDate('Posted: ',Comment,'createdAt') or not AddLine('Author: '+Title) or
        not AddDate('Edited: ',Comment,'modifiedAt') or not AddLine(Str(Comment,'text')) then Exit(False);
      Title:=RuleMailReactionSummary(Db,A,Str(Comment,'_id'));
      if (Title<>'') and not AddLine('Reactions: '+Title) then Exit(False);
    end;
    Result:=True;
  finally Comments.Free; Items.Free; Checks.Free; end;
end;

function RuleMailBoardDiscussion(Db:TWLDb;const Trigger:TActivity;const BoardId:string;out Text:string):Boolean;
const MaxDiscussionBytes=768*1024;
var Rows:TWLRows; Row:TWLRow; CardActivity:TActivity; Section,Raw,Tbl:string; FullRead:Boolean;
begin
  Text:='';
  FullRead:=BoardCanRead(Db,Trigger.UserId,BoardId);
  if not FullRead and not AssignedOnlyMember(Db,Trigger.UserId,BoardId) then Exit(False);
  if not CollectionTable(Db,'card_comments',Raw,Tbl) then Exit(True);
  Rows:=Db.Query('SELECT count(*) FROM (SELECT 1 FROM '+Tbl+' WHERE '+DocField('boardId')+'='+Q(BoardId)+
    ' AND '+DocField('deletedAt')+' IS NULL LIMIT 1001);');
  if (Length(Rows)<>1) or (StrToIntDef(Rows[0][0],1001)>1000) then Exit(False);
  Rows:=Db.Query('SELECT c.id,c.title FROM cards c JOIN card_comments cm ON cm.cardId=c.id AND cm.boardId=c.boardId '+
    'WHERE c.boardId='+Q(BoardId)+' AND c.deletedAt IS NULL AND c.id<>'+Q(Trigger.CardId)+
    ' GROUP BY c.id,c.title ORDER BY min(cm.createdAt),c.id LIMIT 1001;');
  if Length(Rows)>1000 then Exit(False);
  CardActivity:=Trigger;
  CardActivity.BoardId:=BoardId;
  for Row in Rows do
  begin
    CardActivity.CardId:=Row[0];
    if not FullRead and not CardAssignedTo(Db,Trigger.UserId,BoardId,Row[0]) then Continue;
    if not RuleMailDiscussion(Db,CardActivity,Section,True) then Exit(False);
    if Section='' then Continue;
    if Length(Text)+Length(Section)+Length(Row[1])+32>MaxDiscussionBytes then Exit(False);
    Text:=Text+IfThen(Text='', 'Linked board discussion:'+#10, #10#10)+'Card: '+Row[1]+#10+Section;
  end;
  Result:=BoardCanRead(Db,Trigger.UserId,BoardId) or AssignedOnlyMember(Db,Trigger.UserId,BoardId);
end;

function RuleMailPlanning(Db:TWLDb;const A:TActivity):string;
const Collections:array[0..2] of string=('scrumSprints','scrumSprints','scrumReleases');
  Fields:array[0..2] of string=('sprintId','pastSprintIds','releaseId');
  Visibility:array[0..2] of string=('cardSprint','cardPastSprints','cardRelease');
  ScalarFields:array[0..2] of string=('issueType','acceptanceCriteria','backlogRank');
  ScalarVisibility:array[0..2] of string=('cardIssueType','cardAcceptanceCriteria','cardBacklogRank');
  ScalarLabels:array[0..2] of string=('Scrum issue type','Scrum acceptance criteria','Scrum backlog rank');
  Labels:array[0..2] of string=('Scrum sprint','Past Scrum sprints','Scrum release');
var Rows:TWLRows; Settings,Card:TJSONData; Values:TJSONData; Refs:TJSONArray;
  I,J:Integer; Names,Seen:TStringList; Name:string;
  procedure AddId(const Value:string);
  begin
    if (Value='') or (Seen.IndexOf(Value)>=0) then Exit;
    Seen.Add(Value);
    Refs:=FindDocs(Db,Collections[I],DocField('_id')+'='+Q(Value)+' AND '+DocField('boardId')+'='+Q(A.BoardId)+
      ' AND '+DocField('deletedAt')+' IS NULL','');
    try
      if Refs.Count=1 then
      begin
        Name:=Str(Refs.Objects[0],'name');
        if Name<>'' then Names.Add(Name);
      end;
    finally Refs.Free; end;
  end;
begin
  Result:='';
  Rows:=Db.Query('SELECT json_extract(b.settings_json,''$.scrum.visibility''),json_extract(c.extra_json,''$.scrum'') '+
    'FROM cards c JOIN boards b ON b.id=c.boardId WHERE c.id='+Q(A.CardId)+' AND c.boardId='+Q(A.BoardId)+
    ' AND c.deletedAt IS NULL AND b.archived=0;');
  if (Length(Rows)<>1) or (Rows[0][0]='') or (Rows[0][1]='') then Exit;
  Settings:=nil; Card:=nil; Names:=nil; Seen:=nil;
  try
    try Settings:=GetJSON(Rows[0][0]); Card:=GetJSON(Rows[0][1]); except Exit; end;
    if not (Settings is TJSONObject) or not (Card is TJSONObject) then Exit;
    Names:=TStringList.Create; Seen:=TStringList.Create;
    Seen.CaseSensitive:=True;
    for I:=0 to High(Fields) do
    begin
      Values:=TJSONObject(Settings).Find(Visibility[I]);
      if not (Values is TJSONBoolean) or not Values.AsBoolean then Continue;
      Names.Clear; Seen.Clear;
      Values:=TJSONObject(Card).Find(Fields[I]);
      if Values is TJSONString then AddId(Values.AsString);
      if I=2 then Values:=TJSONObject(Card).Find('releaseIds');
      if Values is TJSONArray then
        for J:=0 to Values.Count-1 do
          if Values.Items[J] is TJSONString then AddId(Values.Items[J].AsString);
      if Names.Count=0 then Continue;
      Result:=Result+#10+Labels[I]+': '+Names[0];
      for J:=1 to Names.Count-1 do Result:=Result+', '+Names[J];
    end;
    for I:=0 to High(ScalarFields) do
    begin
      Values:=TJSONObject(Settings).Find(ScalarVisibility[I]);
      if not (Values is TJSONBoolean) or not Values.AsBoolean then Continue;
      Values:=TJSONObject(Card).Find(ScalarFields[I]);
      if (Values<>nil) and (Values.JSONType in [jtString,jtNumber]) and (Values.AsString<>'') then
        Result:=Result+#10+ScalarLabels[I]+': '+Values.AsString;
    end;
  finally Seen.Free; Names.Free; Card.Free; Settings.Free; end;
end;

function RuleMailLocalDetails(Db:TWLDb;const A:TActivity; ExtraOnly:Boolean=False):string; forward;

function RuleMailRelations(Db:TWLDb;const A:TActivity):string;
var Rows:TWLRows; Row:TWLRow;
begin
  Result:='';
  Rows:=Db.Query('WITH source AS (SELECT id,parentId,extra_json FROM cards WHERE id='+Q(A.CardId)+
    ' AND boardId='+Q(A.BoardId)+' AND deletedAt IS NULL), parents AS ('+
    'SELECT parentId AS id,-1 AS position FROM source UNION ALL SELECT j.value,j.key FROM source s,'+
    'json_each(s.extra_json,''$.parentIds'') j WHERE j.type=''text'' AND json_type(s.extra_json,''$.parentIds'')=''array''), '+
    'links AS (SELECT d.targetCardId AS id,CASE WHEN d.type IN (''blocks'',''is-blocked-by'',''fixes'',''is-fixed-by'',''duplicates'',''is-duplicated-by'') '+
    'THEN d.type ELSE ''related-to'' END AS label,0 AS kind,0 AS position FROM source s JOIN card_dependencies d ON d.cardId=s.id UNION ALL '+
    'SELECT j.value, CASE WHEN json_array_length(s.extra_json,''$.targetId_gantt'')=json_array_length(s.extra_json,''$.linkType_gantt'') '+
    'THEN CASE json_extract(s.extra_json,''$.linkType_gantt[''||j.key||'']'') WHEN 0 THEN ''Gantt finish-to-start'' '+
    'WHEN 1 THEN ''Gantt start-to-start'' WHEN 2 THEN ''Gantt finish-to-finish'' WHEN 3 THEN ''Gantt start-to-finish'' '+
    'ELSE ''Gantt target'' END ELSE ''Gantt target'' END,1,j.key FROM source s,json_each(s.extra_json,''$.targetId_gantt'') j '+
    'WHERE j.type=''text'' AND json_type(s.extra_json,''$.targetId_gantt'')=''array''), '+
    'unique_links AS (SELECT id,label,kind,min(position) AS position FROM links GROUP BY id,label,kind), '+
    'relations AS (SELECT id,''Parent'' AS label,0 AS kind,min(position) AS position FROM parents GROUP BY id UNION ALL '+
    'SELECT id,group_concat(label,'' / ''),1,min(position) FROM (SELECT * FROM unique_links ORDER BY kind,position,label) GROUP BY id UNION ALL '+
    'SELECT c.id,''Subtask'',2,0 FROM cards c,source s WHERE c.deletedAt IS NULL AND (c.parentId=s.id OR EXISTS ('+
    'SELECT 1 FROM json_each(c.extra_json,''$.parentIds'') j WHERE j.type=''text'' AND j.value=s.id '+
    'AND json_type(c.extra_json,''$.parentIds'')=''array''))) '+
    'SELECT c.id,c.boardId,c.title,r.label FROM relations r JOIN cards c ON c.id=r.id JOIN boards b ON b.id=c.boardId '+
    'WHERE c.deletedAt IS NULL AND b.archived=0 ORDER BY r.kind,r.position,c.id;');
  for Row in Rows do
    if (Row[2]<>'') and (BoardCanRead(Db,A.UserId,Row[1]) or
      (AssignedOnlyMember(Db,A.UserId,Row[1]) and CardAssignedTo(Db,A.UserId,Row[1],Row[0]))) then
      Result:=Result+#10+Row[3]+': '+Row[2];
end;

function RuleMailCustomFields(Db:TWLDb;const A:TActivity;Admin:Boolean;const DisplayTitle:string=''):string;
var Field:TWLRow; Items:TJSONData;
  procedure Add(const LabelText,Value:string);
  begin
    if Value<>'' then Result:=Result+#10+LabelText+': '+Value;
  end;
begin
  Result:='';
  for Field in Db.Query('SELECT f.name,CASE f.type '+
    'WHEN ''dropdown'' THEN COALESCE((SELECT d.name FROM custom_field_dropdown_items d WHERE d.customFieldId=f.id AND d.id=v.value),v.value) '+
    'WHEN ''dropdownMultiSelect'' THEN (SELECT group_concat(name,'', '') FROM (SELECT COALESCE(d.name,j.value) AS name '+
    'FROM json_each(CASE WHEN json_valid(v.value) THEN v.value ELSE ''[]'' END) j '+
    'LEFT JOIN custom_field_dropdown_items d ON d.customFieldId=f.id AND d.id=j.value WHERE j.type=''text'' ORDER BY j.key)) '+
    'WHEN ''currency'' THEN CASE WHEN v.value IS NOT NULL THEN trim(v.value||'' ''||COALESCE(f.currencyCode,'''')) END '+
    'WHEN ''checkbox'' THEN CASE lower(CAST(v.value AS TEXT)) WHEN ''1'' THEN ''true'' WHEN ''true'' THEN ''true'' '+
    'WHEN ''0'' THEN ''false'' WHEN ''false'' THEN ''false'' END '+
    'WHEN ''date'' THEN CASE WHEN CAST(v.value AS TEXT) GLOB ''????-??-??*'' THEN strftime(''%Y-%m-%dT%H:%M:%fZ'',v.value) '+
    'WHEN json_valid(v.value) THEN CASE WHEN json_type(v.value) IN (''integer'',''real'') '+
    'THEN strftime(''%Y-%m-%dT%H:%M:%fZ'',CAST(v.value AS REAL)/1000,''unixepoch'') END END '+
    'ELSE v.value END,f.type,f.stringtemplateFormat,f.stringtemplateSeparator FROM card_custom_field_values v JOIN custom_fields f ON f.id=v.customFieldId '+
    'JOIN custom_field_boards b ON b.customFieldId=f.id WHERE v.cardId='+Q(A.CardId)+' AND b.boardId='+Q(A.BoardId)+
    IfThen(Admin,'',' AND COALESCE(f.adminOnly,0)=0')+
    ' AND f.type IN (''text'',''number'',''dropdown'',''dropdownMultiSelect'',''currency'',''checkbox'',''date'',''stringtemplate'') ORDER BY f.sort IS NULL,f.sort,f.name,f.id;') do
  begin
    if Field[2]<>'stringtemplate' then Add(Field[0],Field[1])
    else
    begin
      Items:=nil;
      try
        try Items:=GetJSON(Field[1]); except end;
        if Items is TJSONArray then
          Add(Field[0],RenderStringTemplate(Db,A.BoardId,A.CardId,Field[3],Field[4],TJSONArray(Items),DisplayTitle));
      finally Items.Free; end;
    end;
  end;
end;

function RuleMailStickersAndLocations(Db:TWLDb;const A:TActivity):string;
var Field:TWLRow;
begin
  Result:='';
  for Field in Db.Query('SELECT CASE collection.key WHEN ''stickers'' THEN ''Sticker'' ELSE ''Location'' END,'+
    '(SELECT group_concat(text,'', '') FROM (SELECT CASE f.type WHEN ''true'' THEN ''true'' WHEN ''false'' THEN ''false'' ELSE f.value END AS text '+
    'FROM json_each(CASE WHEN j.type=''object'' THEN j.value ELSE ''{}'' END) f '+
    'WHERE ((collection.key=''stickers'' AND f.key IN (''name'',''icon'',''highlight'',''position'')) OR '+
    '(collection.key=''locations'' AND f.key IN (''name'',''address'',''latitude'',''longitude''))) '+
    'AND f.type IN (''text'',''integer'',''real'',''true'',''false'') AND f.value<>'''' '+
    'ORDER BY CASE f.key WHEN ''name'' THEN 1 WHEN ''icon'' THEN 2 WHEN ''address'' THEN 2 '+
    'WHEN ''highlight'' THEN 3 WHEN ''latitude'' THEN 3 ELSE 4 END)) '+
    'FROM cards c,json_each(c.extra_json) collection,json_each(CASE WHEN collection.type=''array'' THEN collection.value ELSE ''[]'' END) j '+
    'WHERE c.id='+Q(A.CardId)+' AND c.boardId='+Q(A.BoardId)+' AND c.deletedAt IS NULL '+
    'AND collection.key IN (''stickers'',''locations'') AND collection.type=''array'' AND j.type=''object'' '+
    'ORDER BY collection.key DESC,j.key;') do
    if Field[1]<>'' then Result:=Result+#10+Field[0]+': '+Field[1];
end;

function RuleMailPeople(Db:TWLDb;const A:TActivity;LocalOnly:Boolean):string;
var People:TWLRows; I,First:Integer;
const PeopleNames:array[0..3] of string=('Members','Assignees','Requesters','Assigners');
  PeopleFields:array[0..3] of string=('members','assignees','requesters','assigners');
begin
  Result:='';
  First:=0;
  if LocalOnly then First:=2;
  for I:=First to High(PeopleNames) do
  begin
    People:=Db.Query('SELECT group_concat(name,'', '') FROM (SELECT '+
      'COALESCE(NULLIF('+PublicProfileText(pfFullname)+',''''),u.username) AS name FROM users u WHERE u.id IN ('+
      IfThen(I<2,'SELECT userId FROM card_'+PeopleFields[I]+' WHERE cardId='+Q(A.CardId),
        'SELECT j.value FROM cards c,json_each(c.extra_json,'+Q('$.'+PeopleFields[I])+') j WHERE c.id='+Q(A.CardId)+
        ' AND c.boardId='+Q(A.BoardId)+' AND j.type=''text''')+') ORDER BY u.id);');
    if (Length(People)=1) and (People[0][0]<>'') then Result:=Result+#10+PeopleNames[I]+': '+People[0][0];
  end;
end;

function RuleMailNotes(Db:TWLDb;const A:TActivity):string;
var Notes:TJSONArray; Note:TJSONObject; Title:string; I:Integer;
begin
  Result:='';
  Notes:=FindDocs(Db,'card_text_notes',DocField('cardId')+'='+Q(A.CardId)+
    ' AND '+DocField('boardId')+'='+Q(A.BoardId)+' AND '+DocField('deletedAt')+' IS NULL',
    DocField('createdAt')+','+DocField('_id'));
  try
    for I:=0 to Notes.Count-1 do
    begin
      Note:=Notes.Objects[I];
      Title:=Str(Note,'title');
      if Str(Note,'text')<>'' then Result:=Result+#10+IfThen(Title='','Note',Title)+': '+Str(Note,'text');
    end;
  finally Notes.Free; end;
end;

function RuleMailBasicDetails(Db:TWLDb; const A:TActivity; Vars:TStringList; Admin:Boolean):string;
var Rows:TWLRows; I:Integer; DateValue:TDateTime;
const
  DateNames:array[0..7] of string=('Received','Start','Due','End','Created','Modified','Archived at','Last activity');
  ScalarNames:array[0..14] of string=('Card number','Color','Archived','Sort','Subtask sort','Last move reason',
    'Due complete','Spent time (hours)','Overtime','Location','Address','Latitude','Longitude','Requested by','Assigned by');
  procedure Add(const LabelText,Value:string);
  begin
    if Value<>'' then Result:=Result+#10+LabelText+': '+Value;
  end;
begin
  Result:='Card details:';
  Add('Board',Vars.Values['board']);
  Add('List',Vars.Values['list']);
  Add('Swimlane',Vars.Values['swimlanename']);
  Rows:=Db.Query('SELECT c.receivedAt,c.startAt,c.dueAt,c.endAt,c.createdAt,c.modifiedAt,c.archivedAt,c.dateLastActivity,'+
    'CASE WHEN c.userId<>'''' THEN '+
    'COALESCE(NULLIF('+PublicProfileText(pfFullname)+',''''),NULLIF(u.username,''''),''Unknown user'') END,'+
    '(SELECT group_concat(name,'', '') FROM (SELECT COALESCE(NULLIF(bl.name,''''),bl.color) AS name FROM card_labels cl '+
    'JOIN board_labels bl ON bl.id=cl.labelId AND bl.boardId=c.boardId WHERE cl.cardId=c.id ORDER BY bl.id)), '+
    'c.cardNumber,c.color,CASE c.archived WHEN 1 THEN ''true'' WHEN 0 THEN ''false'' END,c.sort,c.subtaskSort,'+
    'json_extract(c.extra_json,''$.lastMoveReason''),CASE c.dueComplete WHEN 1 THEN ''true'' WHEN 0 THEN ''false'' END,'+
    'c.spentTime,CASE c.isOvertime WHEN 1 THEN ''true'' WHEN 0 THEN ''false'' END,c.locationName,c.locationAddress,'+
    'c.locationLatitude,c.locationLongitude,c.requestedBy,c.assignedBy '+
    'FROM cards c LEFT JOIN users u ON u.id=c.userId WHERE c.id='+Q(A.CardId)+' AND c.boardId='+Q(A.BoardId)+
    ' AND c.deletedAt IS NULL;');
  if Length(Rows)<>1 then Exit;
  for I:=0 to High(DateNames) do
    if TryISO8601ToDate(Rows[0][I],DateValue,True) then
      Add(DateNames[I],FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"',DateValue));
  Add('Created by',Rows[0][Length(DateNames)]);
  Add('Labels',Rows[0][Length(DateNames)+1]);
  for I:=0 to High(ScalarNames) do Add(ScalarNames[I],Rows[0][Length(DateNames)+2+I]);
  Result:=Result+RuleMailPeople(Db,A,False);
  Result:=Result+RuleMailCustomFields(Db,A,Admin);

  Result:=Result+RuleMailStickersAndLocations(Db,A);
  Result:=Result+RuleMailNotes(Db,A);
  Result:=Result+RuleMailLocalDetails(Db,A,True);
end;

function RuleMailLocalDetails(Db:TWLDb;const A:TActivity; ExtraOnly:Boolean):string;
const DateNames:array[0..7] of string=('Created','Modified','Archived at','Last activity',
    'Last recurrence','Entered list','Flowtime started','Pomodoro started');
  ScalarNames:array[0..19] of string=('Archived','Sort','Subtask sort','Last move reason','Recurrence',
    'Flowtime interruptions','Pomodoro phase','Pomodoro completed intervals','Pomodoro work interval (minutes)','Flowtime user','Pomodoro user','Requested by','Assigned by','Card number','Created by',
    'Color','Location','Address','Latitude','Longitude');
var Rows:TWLRows; I:Integer; DateValue:TDateTime; Millis:Int64; LinkedCard:Boolean;
  procedure Add(const LabelText,Value:string);
  begin
    if Value<>'' then Result:=Result+#10+LabelText+': '+Value;
  end;
begin
  Result:='';
  Rows:=Db.Query('SELECT b.title,l.title,sw.title,c.createdAt,c.modifiedAt,c.archivedAt,c.dateLastActivity,'+
    'json_extract(c.extra_json,''$.lastRecurrenceAt''),json_extract(c.extra_json,''$.listEnteredAt''),'+
    'json_extract(c.extra_json,''$.flowStartAt''),json_extract(c.extra_json,''$.pomodoroStartAt''),'+
    'CASE c.archived WHEN 1 THEN ''true'' WHEN 0 THEN ''false'' END,c.sort,c.subtaskSort,'+
    'json_extract(c.extra_json,''$.lastMoveReason''),json_extract(c.extra_json,''$.recurrenceInterval''),'+
    'json_extract(c.extra_json,''$.flowInterruptions''),json_extract(c.extra_json,''$.pomodoroPhase''),'+
    'json_extract(c.extra_json,''$.pomodoroCount''),json_extract(c.extra_json,''$.pomodoroWorkMinutes''),'+
    'CASE WHEN json_type(c.extra_json,''$.flowUserId'')=''text'' AND json_extract(c.extra_json,''$.flowUserId'')<>'''' THEN '+
    'COALESCE(NULLIF('+PublicProfileText(pfFullname,'fu')+',''''),NULLIF(fu.username,''''),''Unknown user'') END,'+
    'CASE WHEN json_type(c.extra_json,''$.pomodoroUserId'')=''text'' AND json_extract(c.extra_json,''$.pomodoroUserId'')<>'''' THEN '+
    'COALESCE(NULLIF('+PublicProfileText(pfFullname,'pu')+',''''),NULLIF(pu.username,''''),''Unknown user'') END,c.requestedBy,c.assignedBy,c.cardNumber,'+
    'CASE WHEN c.userId<>'''' THEN '+
    'COALESCE(NULLIF('+PublicProfileText(pfFullname,'creator')+',''''),NULLIF(creator.username,''''),''Unknown user'') END,'+
    'c.color,c.locationName,c.locationAddress,c.locationLatitude,c.locationLongitude,'+
    '(SELECT group_concat(name,'', '') FROM (SELECT COALESCE(NULLIF(bl.name,''''),bl.color) AS name FROM card_labels cl JOIN board_labels bl ON bl.id=cl.labelId AND bl.boardId=c.boardId WHERE cl.cardId=c.id ORDER BY bl.id)),c.type FROM cards c JOIN boards b ON b.id=c.boardId '+
    'LEFT JOIN lists l ON l.id=c.listId AND l.boardId=b.id LEFT JOIN swimlanes sw ON sw.id=c.swimlaneId AND sw.boardId=b.id '+
    'LEFT JOIN users creator ON creator.id=c.userId '+
    'LEFT JOIN users fu ON fu.id=json_extract(c.extra_json,''$.flowUserId'') '+
    'LEFT JOIN users pu ON pu.id=json_extract(c.extra_json,''$.pomodoroUserId'') '+
    'WHERE c.id='+Q(A.CardId)+' AND c.boardId='+Q(A.BoardId)+' AND c.deletedAt IS NULL'+
    IfThen(ExtraOnly,'',' AND c.type IN (''cardType-linkedCard'',''cardType-linkedBoard'')')+';');
  if Length(Rows)<>1 then Exit;
  LinkedCard:=Rows[0][High(Rows[0])]='cardType-linkedCard';
  if not ExtraOnly then
  begin
    Result:='Linked card local details:';
    Add('Board',Rows[0][0]);
    Add('List',Rows[0][1]);
    Add('Swimlane',Rows[0][2]);
  end;
  for I:=0 to High(DateNames) do
  begin
    if ExtraOnly and (I<4) then Continue;
    if TryStrToInt64(Rows[0][3+I],Millis) and (Millis>=-62135596800000) and (Millis<=253402300799999) then
      DateValue:=UnixToDateTime(Millis div 1000,True)+(Millis mod 1000)/MSecsPerDay
    else if not TryISO8601ToDate(Rows[0][3+I],DateValue,True) then Continue;
    Add(DateNames[I],FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"',DateValue));
  end;
  for I:=0 to High(ScalarNames) do
    if (not ExtraOnly or (I>=4)) and ((I<=10) or (not ExtraOnly and not LinkedCard)) then
      Add(ScalarNames[I],Rows[0][3+Length(DateNames)+I]);
  if not ExtraOnly and not LinkedCard then
  begin
    Add('Labels',Rows[0][3+Length(DateNames)+Length(ScalarNames)]);
  end;
end;

function ResolveRuleMailCard(Db:TWLDb;const Trigger:TActivity;out Source:TActivity;out Slug,LinkedBoard:string):Boolean;
var Rows:TWLRows; Seen:TStringList;
begin
  Result:=False;
  Source:=Trigger; LinkedBoard:='';
  Seen:=TStringList.Create;
  try
    Seen.CaseSensitive:=True;
    while (Source.CardId<>'') and (Seen.Count<32) and (Seen.IndexOf(Source.CardId)<0) do
    begin
      Seen.Add(Source.CardId);
      Rows:=Db.Query('SELECT c.boardId,c.type,c.linkedId,b.slug,c.listId,c.swimlaneId FROM cards c '+
        'JOIN boards b ON b.id=c.boardId WHERE c.id='+Q(Source.CardId)+' AND c.deletedAt IS NULL AND b.archived=0;');
      if Length(Rows)<>1 then Exit;
      if (Seen.Count=1) and (Rows[0][0]<>Trigger.BoardId) then Exit;
      Source.BoardId:=Rows[0][0];
      if not (BoardCanRead(Db,Trigger.UserId,Source.BoardId) or
        (AssignedOnlyMember(Db,Trigger.UserId,Source.BoardId) and
         CardAssignedTo(Db,Trigger.UserId,Source.BoardId,Source.CardId))) then Exit;
      if Rows[0][1]='cardType-linkedBoard' then
      begin
        LinkedBoard:=Rows[0][2];
        if (LinkedBoard='') or not (BoardCanRead(Db,Trigger.UserId,LinkedBoard) or
          AssignedOnlyMember(Db,Trigger.UserId,LinkedBoard)) then Exit;
      end;
      if Rows[0][1]<>'cardType-linkedCard' then
      begin
        Slug:=Rows[0][3]; Source.ListId:=Rows[0][4]; Source.SwimlaneId:=Rows[0][5];
        Exit(True);
      end;
      Source.CardId:=Rows[0][2];
    end;
  finally Seen.Free; end;
end;

function RuleMailVoting(Db:TWLDb;const A:TActivity;const LinkedBoard:string):string;
const Choices:array[0..9] of string=('1','2','3','5','8','13','20','40','100','?');
var Rows:TWLRows; Settings,Vote,Poker:TJSONObject; Data,Value:TJSONData; Deadline:TDateTime; I:Integer; Target:string;
  procedure Add(const LabelText,Text:string);
  begin
    if Text<>'' then Result:=Result+#10+LabelText+': '+Text;
  end;
  function ReadEnd(Kind:TJSONObject;const LabelText:string):Boolean;
  var V:TJSONData; Millis:Int64;
  begin
    V:=Kind.Find('end');
    if V is TJSONObject then V:=TJSONObject(V).Find('$date');
    if V=nil then Exit(False);
    if V.JSONType=jtNumber then
    begin
      Millis:=V.AsInt64;
      Deadline:=UnixToDateTime(Millis div 1000,True)+(Millis mod 1000)/MSecsPerDay;
    end
    else if (V.JSONType<>jtString) or not TryISO8601ToDate(V.AsString,Deadline,True) then Exit(False);
    Add(LabelText,FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"',Deadline));
    Result:=True;
  end;
  procedure Ballots(Kind:TJSONObject;const Field,CountLabel,NamesLabel:string);
  var Values:TJSONData; Names:TWLRows; Source:string;
  begin
    Values:=Kind.Find(Field);
    if not (Values is TJSONArray) then
    begin Add(CountLabel,'0'); Exit; end;
    Source:='json_each('+Q(Values.AsJSON)+') j';
    Names:=Db.Query('SELECT count(*) FROM '+Source+' WHERE j.type=''text'' AND j.value<>'''';');
    if Length(Names)=1 then Add(CountLabel,Names[0][0]);
    if NamesLabel='' then Exit;
    Names:=Db.Query('SELECT group_concat(name,'', '') FROM (SELECT '+
      'COALESCE(NULLIF('+PublicProfileText(pfFullname)+',''''),u.username,j.value) AS name FROM '+
      Source+' LEFT JOIN users u ON u.id=j.value WHERE j.type=''text'' AND j.value<>'''' GROUP BY j.value ORDER BY min(j.key));');
    if Length(Names)=1 then Add(NamesLabel,Names[0][0]);
  end;
begin
  Result:='';
  Target:=LinkedBoard;
  if Target='' then
  begin
    Target:=A.BoardId;
    Rows:=Db.Query('SELECT extra_json FROM cards WHERE id='+Q(A.CardId)+' AND boardId='+Q(Target)+
      ' AND deletedAt IS NULL AND json_valid(extra_json);');
  end
  else Rows:=Db.Query('SELECT settings_json FROM boards WHERE id='+Q(Target)+' AND json_valid(settings_json);');
  if Length(Rows)<>1 then Exit;
  Data:=GetJSON(Rows[0][0]);
  try
    if not (Data is TJSONObject) then Exit;
    Settings:=TJSONObject(Data);
    Value:=Settings.Find('vote');
    if (Value is TJSONObject) and BoardAllows(Db,A.BoardId,'allowsVote') and BoardAllows(Db,Target,'allowsVote') then
    begin
      Vote:=TJSONObject(Value);
      if Str(Vote,'question')<>'' then
      begin
        Add('Vote question',Str(Vote,'question'));
        ReadEnd(Vote,'Vote end');
        Ballots(Vote,'positive','Votes for',IfThen(Vote.Get('public',False),'For voters',''));
        Ballots(Vote,'negative','Votes against',IfThen(Vote.Get('public',False),'Against voters',''));
      end;
    end;
    Value:=Settings.Find('poker');
    if (Value is TJSONObject) and BoardAllows(Db,A.BoardId,'allowsPoker') and BoardAllows(Db,Target,'allowsPoker') then
    begin
      Poker:=TJSONObject(Value);
      Value:=Poker.Find('question');
      if (Value<>nil) and (Value.JSONType=jtBoolean) then Add('Poker enabled',Value.AsJSON);
      Value:=Poker.Find('estimation');
      if (Value<>nil) and (Value.JSONType in [jtNumber,jtString]) then Add('Poker estimation',Value.AsString);
      if ReadEnd(Poker,'Poker end') and Poker.Get('question',False) and (Deadline<LocalTimeToUniversal(Now)) then
        for I:=0 to High(Choices) do
          Ballots(Poker,POKER_FIELDS[I],'Poker '+Choices[I]+' votes','Poker '+Choices[I]+' voters');
    end;
  finally Data.Free; end;
end;

function RuleMailLinkedBoardDetails(Db:TWLDb;const BoardId,Title,Description:string):string;
const DateNames:array[0..4] of string=('Received','Start','Due','End','Archived at');
  ScalarNames:array[0..3] of string=('Spent time (hours)','Archived','Due complete','Overtime');
var Rows:TWLRows; I:Integer; DateValue:TDateTime;
begin
  Result:='Linked board: '+Title;
  if Description<>'' then Result:=Result+#10+'Description: '+Description;
  Rows:=Db.Query('SELECT receivedAt,startAt,dueAt,endAt,archivedAt,spentTime,'+
    'CASE archived WHEN 1 THEN ''true'' WHEN 0 THEN ''false'' END,'+
    'CASE json_extract(settings_json,''$.dueComplete'') WHEN 1 THEN ''true'' WHEN 0 THEN ''false'' END,'+
    'CASE isOvertime WHEN 1 THEN ''true'' WHEN 0 THEN ''false'' END FROM boards WHERE id='+Q(BoardId)+';');
  if Length(Rows)=1 then
  begin
    for I:=0 to High(DateNames) do
      if TryISO8601ToDate(Rows[0][I],DateValue,True) then
        Result:=Result+#10+DateNames[I]+': '+FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"',DateValue);
    for I:=0 to High(ScalarNames) do
      if Rows[0][Length(DateNames)+I]<>'' then
        Result:=Result+#10+ScalarNames[I]+': '+Rows[0][Length(DateNames)+I];
  end;
  Rows:=Db.Query('SELECT group_concat(name,'', '') FROM (SELECT '+
    'COALESCE(NULLIF('+PublicProfileText(pfFullname)+',''''),u.username) AS name '+
    'FROM users u WHERE EXISTS(SELECT 1 FROM board_members bm WHERE bm.userId=u.id '+
    'AND bm.boardId='+Q(BoardId)+' AND bm.isActive=1) ORDER BY u.id);');
  if (Length(Rows)=1) and (Rows[0][0]<>'') then
    Result:=Result+#10+'Members: '+Rows[0][0]+#10+'Assignees: '+Rows[0][0];
end;

function RuleMailAttachmentSelect(Db:TWLDb;const A:TActivity):string;
var Raw,Tbl,Uploader:string;
begin
  Result:='SELECT f.id,f.name,f.type,f.size,f.createdAt,COALESCE(NULLIF('+PublicProfileText(pfFullname)+',''''),u.username,f.userId),'+
    'CASE WHEN f.id=c.coverId THEN 1 ELSE 0 END,json_array(f.id,f.name,f.type,f.size,f.createdAt,f.userId,'+
    'u.username,'+PublicProfileText(pfFullname)+',c.coverId,f.storageBackend) AS snapshot, NULL AS gridDoc '+
    'FROM attachments f JOIN cards c ON c.id=f.cardId AND c.boardId=f.boardId '+
    'LEFT JOIN users u ON u.id=f.userId WHERE c.id='+Q(A.CardId)+' AND c.boardId='+Q(A.BoardId)+
    ' AND c.deletedAt IS NULL';
  if CollectionTable(Db,'attachments',Raw,Tbl) then
  begin
    Uploader:='COALESCE(NULLIF('+DocField('userId')+',''''),'+DocField('meta.userId')+')';
    Result:=Result+' UNION ALL SELECT '+DocField('_id')+','+DocField('name')+','+DocField('type')+','+
      DocField('size')+',COALESCE('+DocField('uploadedAt')+','+DocField('uploadedAtOstrio')+','+
      DocField('createdAt')+'),COALESCE(NULLIF('+PublicProfileText(pfFullname)+',''''),u.username,'+Uploader+'),'+
      'CASE WHEN '+DocField('_id')+'=c.coverId THEN 1 ELSE 0 END,json_array(json(_ferretdb_sjson),c.coverId,u.username,u.profile_json),'+
      'json(_ferretdb_sjson) FROM '+Tbl+' JOIN cards c ON c.id='+DocField('meta.cardId')+' AND c.boardId='+Q(A.BoardId)+
      ' LEFT JOIN users u ON u.id='+Uploader+' WHERE c.id='+Q(A.CardId)+' AND c.deletedAt IS NULL AND '+
      DocField('deletedAt')+' IS NULL AND '+DocField('versions.original.storage')+' IN (''gridfs'',''s3'',''azure'',''gcs'',''webdav'') AND ('+
      DocField('meta.boardId')+' IS NULL OR '+DocField('meta.boardId')+'=c.boardId)';
  end;
  Result:='WITH sources AS ('+Result+') SELECT * FROM sources s WHERE s.gridDoc IS NOT NULL OR NOT EXISTS ('+
    'SELECT 1 FROM sources g WHERE g.id=s.id AND g.gridDoc IS NOT NULL) ORDER BY s.id LIMIT 101';
end;

function RuleMailAttachmentGuard(Db:TWLDb;const A:TActivity;const Rows:TWLRows):string;
var Row:TWLRow; Snapshot:string;
begin
  Snapshot:='';
  for Row in Rows do Snapshot:=Snapshot+IfThen(Snapshot='','',',')+Row[7];
  Result:='SELECT CASE WHEN (SELECT json_group_array(json(snapshot)) FROM ('+
    RuleMailAttachmentSelect(Db,A)+'))='+Q('['+Snapshot+']')+
    ' THEN 1 ELSE json(''Rules email attachments changed'') END; ';
end;

function RuleMailFiles(const T:TWLTenant;const Rows:TWLRows;Files:TJSONArray;out Manifest:string):Boolean;
const MaxBytes=8*1024*1024;
  MimeChars=['A'..'Z','a'..'z','0'..'9','!','#','$','&','^','_','.','+','-'];
var Row:TWLRow; Stream:TStream; GridDb:TWKDb; GridDoc:TJSONObject; Bytes,Name,Mime:string; Total,I,Separator:Integer; Stamp:TDateTime; Millis:Int64;
begin
  Manifest:=''; Total:=0;
  if Length(Rows)>100 then Exit(False);
  try
    for Row in Rows do
    begin
      Stream:=nil;
      if Row[8]='' then
        Stream:=TFileStream.Create(StoreFilePath(T.FilesDir,'attachme',Row[0]),fmOpenRead or fmShareDenyWrite)
      else
      begin
        if (StrToInt64Def(Row[3],-1)<0) or (StrToInt64Def(Row[3],-1)>MaxBytes-Total) then Exit(False);
        GridDoc:=DocumentJson(Row[8]);
        try
          if WKStr(GridDoc,'versions.original.storage')='gridfs' then
          begin
            GridDb:=TWKDb.Create(T.Db.Path);
            try Stream:=WKGridFile(GridDb,GridDoc,'attachments',MaxBytes-Total); finally GridDb.Free; end;
            if Stream=nil then Exit(False);
          end
          else if not ReadTenantRuleObject(T.Host,GridDoc,MaxBytes-Total,Bytes) then Exit(False);
        finally GridDoc.Free; end;
      end;
      if Stream<>nil then
      try
        if (Stream.Size>MaxBytes-Total) or (Stream.Size<>StrToInt64Def(Row[3],-1)) then Exit(False);
        SetLength(Bytes,Stream.Size);
        if Bytes<>'' then Stream.ReadBuffer(Bytes[1],Length(Bytes));
      finally Stream.Free; end;
      if Length(Bytes)<>StrToInt64Def(Row[3],-1) then Exit(False);
      Inc(Total,Length(Bytes));
      Name:=Copy(Row[1],LastDelimiter('/'+Chr(92),Row[1])+1,255);
      for I:=Length(Name) downto 1 do
        if Name[I] in [#0,#10,#13] then Delete(Name,I,1);
      if Name='' then Name:='attachment';
      Mime:=Row[2];
      Separator:=Pos('/',Mime);
      if (Separator<=1) or (Separator=Length(Mime)) then Mime:='application/octet-stream'
      else
        for I:=1 to Length(Mime) do
          if (I<>Separator) and not (Mime[I] in MimeChars) then
          begin Mime:='application/octet-stream'; Break; end;
      Files.Add(TJSONObject.Create(['filename',Name,'contenttype',Mime,'base64',EncodeStringBase64(Bytes)]));
      if Manifest='' then Manifest:='Attachments:';
      Manifest:=Manifest+#10+'File: '+Name+#10+'Size (bytes): '+IntToStr(Length(Bytes))+#10+'Type: '+Mime;
      if Row[6]='1' then Manifest:=Manifest+#10+'Cover: true';
      if TryStrToInt64(Row[4],Millis) and (Millis>=-62135596800000) and (Millis<=253402300799999) then
      begin
        Stamp:=UnixToDateTime(Millis div 1000,True)+(Millis mod 1000)/MSecsPerDay;
        Manifest:=Manifest+#10+'Uploaded: '+FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"',Stamp);
      end
      else if TryISO8601ToDate(Row[4],Stamp,True) then
        Manifest:=Manifest+#10+'Uploaded: '+FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"',Stamp);
      if Row[5]<>'' then Manifest:=Manifest+#10+'Uploaded by: '+Row[5];
    end;
  except
    on E: EStreamError do Exit(False);
  end;
  Result:=True;
end;

function RuleMailSubject(const Text:string):string;
var Ch:Char; SpacePending:Boolean;
begin
  Result:=''; SpacePending:=False;
  for Ch in Text do
    if Ch in [#9..#13,' '] then SpacePending:=Result<>''
    else
    begin
      if SpacePending then Result:=Result+' ';
      Result:=Result+Ch;
      SpacePending:=False;
    end;
end;

procedure QueueRuleEmail(const T:TWLTenant; const Trigger:TActivity; Act:TJSONObject);
var Db:TWLDb; Files:TJSONArray; FileRows:TWLRows; Manifest:string; Recipients,AddressVars,Vars:TStringList; A,Current:TActivity; Slug,CurrentSlug,LinkedBoard,CurrentLinkedBoard:string; BoardRows:TWLRows; Part,Address,Subject,Body,Discussion,Sql,Root,Link,BoardVoting,Relations,FieldPolicy,LocalFieldPolicy,LocalRelations,SourcePlanning,LocalPlanning:string;
  Job:TJSONObject; Stamp:Int64; DetailsAdmin,LocalAdmin,HasLocalFields,HasLocalDetails:Boolean;
  function Addresses(const Scope:string):string;
  var Row:TWLRow;
  begin
    Result:='';
    for Row in Db.Query('SELECT MIN(e.address) FROM users u JOIN user_emails e ON e.userId=u.id '+
      'WHERE '+Scope+' GROUP BY u.id ORDER BY u.id;') do
      if Row[0]<>'' then Result:=Result+IfThen(Result<>'',',','')+Row[0];
  end;
  function SourceBoardAdminSql(const Card:TActivity):string;
  begin
    Result:='EXISTS(SELECT 1 FROM board_members WHERE boardId='+Q(Card.BoardId)+' AND userId='+Q(Card.UserId)+
      ' AND isActive=1 AND isAdmin=1)';
  end;
  function FieldPolicySql(const Card:TActivity):string;
  begin
    Result:='(SELECT json_group_array(json_array(id,adminOnly)) FROM ('+
      'SELECT f.id,f.adminOnly FROM custom_fields f JOIN custom_field_boards b ON b.customFieldId=f.id '+
      'WHERE b.boardId='+Q(Card.BoardId)+' ORDER BY f.id))';
  end;

begin
  Db:=T.Db; Files:=nil;
  if not IsShared(Db) or (Trigger.Id='') or not ResolveRuleMailCard(Db,Trigger,A,Slug,LinkedBoard) then Exit;
  Vars:=RuleVars(Db,A);
  try
    if LinkedBoard<>'' then
    begin
      BoardRows:=Db.Query('SELECT title,description FROM boards WHERE id='+Q(LinkedBoard)+' AND archived=0;');
      if Length(BoardRows)<>1 then Exit;
      Vars.Values['card']:=BoardRows[0][0];
      Vars.Values['cardname']:=BoardRows[0][0];
      Vars.Values['cardtitle']:=BoardRows[0][0];
      Vars.Values['description']:=BoardRows[0][1];
    end;
    Root:=GetEnvironmentVariable('ROOT_URL');
    if (Root<>'') and (Root[Length(Root)]='/') then Delete(Root,Length(Root),1);
    Link:=Root+'/b/'+A.BoardId+'/'+Slug+'/'+A.CardId;
    Vars.Values['cardlink']:=Link;
    Subject:=RuleMailSubject(SubstituteVars(Str(Act,'emailSubject'),Vars));
    Body:=SubstituteVars(Str(Act,'emailMsg'),Vars);
    if Body<>'' then Body:=Body+#10#10;
    Body:=Body+'-- '+#10;
    if Vars.Values['card']<>'' then Body:=Body+'Card: '+Vars.Values['card']+#10;
    if Vars.Values['description']<>'' then Body:=Body+'Description: '+Vars.Values['description']+#10;
    Body:=Body+'Link: '+Link;
    BoardVoting:=''; Relations:=''; DetailsAdmin:=False; HasLocalFields:=False; HasLocalDetails:=False;
    if Act.Get('includeCardDetails',False) then
    begin
      BoardVoting:=RuleMailVoting(Db,A,LinkedBoard);
      if LinkedBoard='' then
      begin
        BoardRows:=Db.Query('SELECT '+SourceBoardAdminSql(A)+','+FieldPolicySql(A)+';');
        if Length(BoardRows)<>1 then Exit;
        DetailsAdmin:=BoardRows[0][0]='1';
        FieldPolicy:=BoardRows[0][1];
        Relations:=RuleMailRelations(Db,A);
        SourcePlanning:=RuleMailPlanning(Db,A);
        Body:=Body+#10#10+RuleMailBasicDetails(Db,A,Vars,DetailsAdmin)+SourcePlanning+BoardVoting+Relations;
      end
      else Body:=Body+#10#10+RuleMailLinkedBoardDetails(Db,LinkedBoard,Vars.Values['card'],Vars.Values['description'])+BoardVoting;
      if (A.CardId<>Trigger.CardId) or (LinkedBoard<>'') then
      begin
        Discussion:=RuleMailLocalDetails(Db,Trigger);
        if Discussion<>'' then
        begin
          HasLocalDetails:=True;
          LocalPlanning:=RuleMailPlanning(Db,Trigger);
          Body:=Body+#10#10+Discussion+LocalPlanning;
          if LinkedBoard<>'' then
          begin
            BoardRows:=Db.Query('SELECT '+SourceBoardAdminSql(Trigger)+','+FieldPolicySql(Trigger)+';');
            if Length(BoardRows)<>1 then Exit;
            LocalAdmin:=BoardRows[0][0]='1';
            LocalFieldPolicy:=BoardRows[0][1];
            HasLocalFields:=True;
            LocalRelations:=RuleMailRelations(Db,Trigger);
            Body:=Body+RuleMailPeople(Db,Trigger,True)+RuleMailStickersAndLocations(Db,Trigger)+RuleMailCustomFields(Db,Trigger,LocalAdmin,Vars.Values['card'])+RuleMailNotes(Db,Trigger)+LocalRelations;
          end;
        end;
      end;
      if not BoardCanWrite(Db,Trigger.UserId,Trigger.BoardId) then Exit;
    end;
    if Act.Get('includeChecklistsAndComments',False) then
    begin
      if not RuleMailDiscussion(Db,A,Discussion) then Exit;
      if Discussion<>'' then Body:=Body+#10#10+Discussion;
      if LinkedBoard<>'' then
      begin
        if not RuleMailBoardDiscussion(Db,A,LinkedBoard,Discussion) then Exit;
        if Discussion<>'' then Body:=Body+#10#10+Discussion;
      end;
      if not BoardCanWrite(Db,Trigger.UserId,Trigger.BoardId) then Exit;
    end;
    if Act.Get('includeAttachments',False) then
    begin
      Files:=TJSONArray.Create;
      FileRows:=Db.Query(RuleMailAttachmentSelect(Db,A)+';');
      if not RuleMailFiles(T,FileRows,Files,Manifest) then Exit;
      if Manifest<>'' then Body:=Body+#10#10+Manifest;
    end;
    if (Length(Subject)>10000) or (Length(Body)>1024*1024) or (Pos(#0,Subject+Body)>0) then Exit;
    Stamp:=DateTimeToUnix(Now,False)*1000+MilliSecondOf(Now);
    AddressVars:=TStringList.Create;
    Recipients:=TStringList.Create;
    try
      AddressVars.Assign(Vars);
      AddressVars.Values['creator']:=Addresses('u.id=(SELECT userId FROM cards WHERE id='+Q(A.CardId)+')');
      AddressVars.Values['assignees']:=Addresses('u.id IN (SELECT userId FROM card_assignees WHERE cardId='+Q(A.CardId)+')');
      AddressVars.Values['members']:=Addresses('u.id IN (SELECT userId FROM card_members WHERE cardId='+Q(A.CardId)+')');
      for Part in SubstituteVars(Str(Act,'emailTo'),AddressVars).Split([',']) do
      begin
        Address:=Trim(Part);
        if StartsStr('@',Address) then
          Address:=Addresses('u.username='+Q(Copy(Address,2,MaxInt))+
            ' AND EXISTS(SELECT 1 FROM board_members bm WHERE bm.userId=u.id AND bm.isActive=1 AND bm.boardId='+Q(Trigger.BoardId)+')');
        if (Pos('@',Address)<=1) or (Length(Address)>254) or (Pos(#0,Address)>0) or
          (Pos(#13,Address)>0) or (Pos(#10,Address)>0) or (Recipients.IndexOf(Address)>=0) then Continue;
        Recipients.Add(Address);
      end;
      Sql:='';
      for Address in Recipients do
      begin
        Job:=TJSONObject.Create(['_id',HistoryBoardKey(HistoryBoardKey(A.Id,Str(Act,'_id')),LowerCase(Address)),
          'to',Address,'subject',Subject,'text',Body,'state','pending','attempts',0,'nextAttemptAt',Stamp]);
        try
          if (Files<>nil) and (Files.Count>0) then Job.Add('attachments',Files.Clone);
          Sql:=Sql+StringReplace(InsertDocSql(Db,'ruleEmailJobs',Job,'{"nextAttemptAt":"date"}'),
          'INSERT INTO ','INSERT OR IGNORE INTO ',[]); finally Job.Free; end;
      end;
      if (Sql<>'') and ResolveRuleMailCard(Db,Trigger,Current,CurrentSlug,CurrentLinkedBoard) and
        (Current.CardId=A.CardId) and (Current.BoardId=A.BoardId) and (CurrentLinkedBoard=LinkedBoard) and
        (not Act.Get('includeCardDetails',False) or
          ((RuleMailVoting(Db,A,LinkedBoard)=BoardVoting) and
           ((LinkedBoard<>'') or ((RuleMailRelations(Db,A)=Relations) and
             (RuleMailPlanning(Db,A)=SourcePlanning))) and
           (not HasLocalDetails or (RuleMailPlanning(Db,Trigger)=LocalPlanning)) and
           (not HasLocalFields or (RuleMailRelations(Db,Trigger)=LocalRelations)))) then
      begin
        if (LinkedBoard='') and Act.Get('includeCardDetails',False) then
          Sql:='SELECT CASE WHEN '+SourceBoardAdminSql(A)+'='+IfThen(DetailsAdmin,'1','0')+
            ' AND '+FieldPolicySql(A)+'='+Q(FieldPolicy)+' THEN 1 ELSE json(''Rules email field visibility changed'') END; '+Sql;
        if HasLocalFields then
          Sql:='SELECT CASE WHEN '+SourceBoardAdminSql(Trigger)+'='+IfThen(LocalAdmin,'1','0')+
            ' AND '+FieldPolicySql(Trigger)+'='+Q(LocalFieldPolicy)+
            ' THEN 1 ELSE json(''Rules email local field visibility changed'') END; '+Sql;
        if Files<>nil then Sql:=RuleMailAttachmentGuard(Db,A,FileRows)+Sql;
        if not Db.Exec('BEGIN IMMEDIATE; '+Sql+'COMMIT;') then Db.Exec('ROLLBACK;');
      end;
    finally Recipients.Free; AddressVars.Free; end;
  finally Files.Free; Vars.Free; end;
end;

// Check at the method boundary and again before each button action.
// A previous action may have moved the card or removed an assignment.
function ButtonContext(Db: TWLDb; const A: TActivity; const Kind: string; out Grant: string): Boolean;
var Policy: TFieldPolicy; Source: TSelectionScope; BoardGrant, Identity: string;
begin
  Result := False;
  Grant := '0';
  if (A.BoardId = '') or (A.UserId = '') or (Pos(#0, A.BoardId + A.CardId + A.UserId) > 0) then Exit;
  if A.CardId <> '' then
  begin
    if not StoredCardPermission(Db, A.UserId, A.BoardId, A.CardId, True, Grant) then Exit;
    Source := TSelectionScope.Create(Db);
    try
      Identity := Source.StringField('cards','id') + ' AND ' + Source.StringField('cards','boardId') +
        ' AND ' + Source.StringField('cards','listId');
    finally
      Source.Free;
    end;
    Grant := '(' + Grant + ') AND EXISTS(SELECT 1 FROM cards WHERE id=' + Q(A.CardId) +
      ' AND boardId=' + Q(A.BoardId) + ' AND ' + Identity + ')';
  end
  else Grant := '1';
  // A grant for one assigned card cannot authorize changes to an entire list
  // or board. Only card-local actions can use the assignment fallback.
  if (A.CardId = '') or (IndexStr(Kind, ['', 'setColor', 'archive', 'unarchive',
    'addLabel', 'removeLabel', 'removeAllLabels', 'addMember', 'removeMember',
    'addAssignee', 'removeAssignee', 'checkAll', 'uncheckAll', 'checkItem', 'uncheckItem',
    'addChecklist', 'addChecklistWithItems', 'removeChecklist', 'addComment',
    'markCardComplete', 'markCardIncomplete', 'setDate', 'updateDate', 'removeDate', 'setDateRelative']) < 0) then
  begin
    Policy := TFieldPolicy.Create(Db, A.UserId, A.BoardId, '');
    try BoardGrant := Policy.ScopeBoardExpression(True); finally Policy.Free; end;
    Grant := '(' + Grant + ') AND (' + BoardGrant + ')';
  end;
  Result := Length(Db.Query('SELECT 1 WHERE ' + Grant + ';')) = 1;
end;

procedure PerformAction(const T: TWLTenant; const Trigger: TActivity; Act: TJSONObject);
var A: TActivity; Db: TWLDb; Kind, Field, Text, Id, Checklist, Scope, Stamp, Table, JoinKind, Key, Grant: string; Vars: TStringList;
  Card, R: TWLRows; Users: TStringArray; U: string; i: Integer; Items, AddedItems: TStringArray; Remove: Boolean;
begin
  Db := T.Db;
  A := Trigger;
  A.RuleBoardId := Trigger.BoardId;
  Kind := Str(Act, 'actionType');
  Grant := '1';
  if (A.BoardId = '') or (Pos(#0, A.BoardId + A.CardId) > 0) then Exit;
  Card := Db.Query('SELECT boardId,archived,listId FROM cards WHERE id=' + Q(A.CardId) + ' AND deletedAt IS NULL;');
  if A.Kind = 'button' then
  begin
    if not ButtonContext(Db, A, Kind, Grant) then Exit;
  end
  else
  begin
    if not RuleBoardWrite(Db, A.UserId, A.BoardId) then Exit;
    // A previous action may have moved the card. Resolve local operations
    // on its current board and recheck the actor there before reading fields.
    if (Length(Card) = 1) and (Card[0][0] <> A.BoardId) then
    begin
      if not RuleBoardWrite(Db, A.UserId, Card[0][0]) then Exit;
      A.BoardId := Card[0][0];
    end;
  end;
  if Kind = 'moveAllCardsInList' then
  begin RuleMoveAll(Db, A, Act); Exit; end;
  if (Length(Card) <> 1) and (Kind <> 'addSwimlane') then Exit;
  Vars := RuleVars(Db, A);
  try
    Scope := ' WHERE id=' + Q(A.CardId) + ' AND (' + Grant + ');';
    Stamp := Q(NowIso);
    case Kind of
      'moveCardToTop', 'moveCardToBottom': RuleMoveCard(Db, A, Act, Vars);
      'copyCard': RuleCopyCard(T, A, Act);
      'sendEmail': QueueRuleEmail(T,A,Act);
      'sortList': RuleSortList(Db, A, Act);
      'linkCard': RuleLinkCard(Db, A, Act);
      'createCard': RuleCreateCard(Db, A, Act, Vars);
      'archive', 'unarchive':
        if (Card[0][0]=A.BoardId) and ((Card[0][1]='1')<>(Kind='archive')) then
          RuleArchiveCard(Db,A,Kind='archive');
      'setColor':
        Db.Exec('UPDATE cards SET color=' + Q(Str(Act, 'selectedColor')) + ',modifiedAt=' + Stamp + Scope);
      'addLabel', 'removeLabel':
        begin
          Id := Str(Act, 'labelId');
          if (Id = '') or (Length(Db.Query('SELECT 1 FROM board_labels WHERE boardId=' + Q(Card[0][0]) + ' AND id=' + Q(Id) + ';')) <> 1) then Exit;
          R := Db.Query('SELECT 1 FROM card_labels WHERE cardId=' + Q(A.CardId) + ' AND labelId=' + Q(Id) + ';');
          if (Kind = 'addLabel') and (Length(R) = 0) then
            Db.Exec('BEGIN IMMEDIATE; INSERT INTO card_labels(cardId,labelId) VALUES(' + Q(A.CardId) + ',' + Q(Id) + '); ' +
              ActivitySql('addedLabel', A.UserId, A.CardId, '{"labelId":"' + StringToJSONString(Id) + '"}') + 'COMMIT;');
          if (Kind = 'removeLabel') and (Length(R) = 1) then
            Db.Exec('BEGIN IMMEDIATE; DELETE FROM card_labels WHERE cardId=' + Q(A.CardId) + ' AND labelId=' + Q(Id) + '; ' +
              ActivitySql('removedLabel', A.UserId, A.CardId, '{"labelId":"' + StringToJSONString(Id) + '"}') + 'COMMIT;');
        end;
      'removeAllLabels':
        Db.Exec('DELETE FROM card_labels WHERE cardId=' + Q(A.CardId) + ';');
      'addMember', 'removeMember', 'addAssignee', 'removeAssignee':
        begin
          Remove := Copy(Kind, 1, 6) = 'remove';
          if Pos('Assignee', Kind) > 0 then begin Table := 'card_assignees'; JoinKind := 'Assignee'; Key := 'assigneeId'; end
          else begin Table := 'card_members'; JoinKind := 'Member'; Key := 'memberId'; end;
          if Remove and (Str(Act, 'username') = '*') then
          begin
            R := Db.Query('SELECT userId FROM ' + Table + ' WHERE cardId=' + Q(A.CardId) + ';');
            SetLength(Users, Length(R));
            for i := 0 to High(R) do Users[i] := R[i][0];
          end
          else Users := RuleUsers(Db, A, Str(Act, 'username'), Vars);
          for U in Users do
          begin
            R := Db.Query('SELECT 1 FROM ' + Table + ' WHERE cardId=' + Q(A.CardId) + ' AND userId=' + Q(U) + ';');
            if not Remove and (Length(R) = 0) and
              (Length(Db.Query('SELECT 1 FROM board_members WHERE boardId=' + Q(Card[0][0]) + ' AND userId=' + Q(U) + ' AND isActive=1;')) = 1) then
              Db.Exec('BEGIN IMMEDIATE; INSERT INTO ' + Table + '(cardId,userId) VALUES(' + Q(A.CardId) + ',' + Q(U) + '); ' +
                ActivitySql('join' + JoinKind, A.UserId, A.CardId, '{"' + Key + '":"' + StringToJSONString(U) + '","username":"' +
                StringToJSONString(UsernameOf(Db, U)) + '"}') + 'COMMIT;');
            if Remove and (Length(R) = 1) then
              Db.Exec('BEGIN IMMEDIATE; DELETE FROM ' + Table + ' WHERE cardId=' + Q(A.CardId) + ' AND userId=' + Q(U) + '; ' +
                ActivitySql('unjoin' + JoinKind, A.UserId, A.CardId, '{"' + Key + '":"' + StringToJSONString(U) + '","username":"' +
                StringToJSONString(UsernameOf(Db, U)) + '"}') + 'COMMIT;');
          end;
        end;
      'checkAll', 'uncheckAll', 'checkItem', 'uncheckItem':
        begin
          R := Db.Query('SELECT id FROM checklists WHERE cardId=' + Q(A.CardId) + ' AND title=' + Q(Str(Act, 'checklistName')) + ' LIMIT 1;');
          if Length(R) <> 1 then Exit; // #5283: no such checklist - nothing to do
          Remove := Copy(Kind, 1, 5) = 'check';
          Field := IntToStr(Ord(Remove));
          Text := 'UPDATE checklist_items SET isFinished=' + Field + ',modifiedAt=' + Stamp +
            ' WHERE checklistId=' + Q(R[0][0]) + ' AND cardId=' + Q(A.CardId) + ' AND isFinished<>' + Field;
          if Pos('Item', Kind) > 0 then Text := Text + ' AND title=' + Q(Str(Act, 'checkItemName'));
          R := Db.Query(Text + ' RETURNING id;');
          for i := 0 to High(R) do
            RecordChecklistCompletionEdit(Db,A.UserId,Card[0][0],A.CardId,R[i][0],not Remove,Remove);
        end;
      'addChecklist', 'addChecklistWithItems':
        begin
          Checklist := NewId;
          Text := SubstituteVars(Str(Act, 'checklistName'), Vars);
          Field := 'BEGIN IMMEDIATE; INSERT INTO checklists(id,cardId,boardId,title,sort,createdAt,modifiedAt) VALUES(' + Q(Checklist) + ',' +
            Q(A.CardId) + ',' + Q(Card[0][0]) + ',' + Q(Text) + ',(SELECT COALESCE(max(sort),-1)+1 FROM checklists WHERE cardId=' +
            Q(A.CardId) + '),' + Stamp + ',' + Stamp + '); ' +
            ActivitySql('addChecklist', A.UserId, A.CardId, '{"checklistId":"' + StringToJSONString(Checklist) + '","checklistName":"' +
            StringToJSONString(Text) + '"}');
          AddedItems:=nil;
          if Kind = 'addChecklistWithItems' then
          begin
            Items := SubstituteVars(Str(Act, 'checklistItems'), Vars).Split([',']);
            for i := 0 to High(Items) do
              if Trim(Items[i]) <> '' then
              begin
                Id:=NewId;
                SetLength(AddedItems,Length(AddedItems)+1);
                AddedItems[High(AddedItems)]:=Id;
                Field := Field + 'INSERT INTO checklist_items(id,checklistId,cardId,boardId,title,sort,isFinished,createdAt,modifiedAt) VALUES(' +
                  Q(Id) + ',' + Q(Checklist) + ',' + Q(A.CardId) + ',' + Q(Card[0][0]) + ',' + Q(Trim(Items[i])) + ',' + IntToStr(i) + ',0,' +
                  Stamp + ',' + Stamp + '); ';
              end;
          end;
          if Db.Exec(Field + 'COMMIT;') then
          begin
            RecordAddedChecklist(Db,A.UserId,Card[0][0],A.CardId,Checklist);
            for Id in AddedItems do RecordAddedChecklist(Db,A.UserId,Card[0][0],A.CardId,Id,True);
          end
          else Db.Exec('ROLLBACK;');
        end;
      'removeChecklist':
        begin
          R := Db.Query('SELECT id FROM checklists WHERE cardId=' + Q(A.CardId) + ' AND title=' + Q(Str(Act, 'checklistName')) + ' LIMIT 1;');
          if Length(R) = 1 then
            DeleteChecklistWithHistory(T, A.UserId, Card[0][0], A.CardId, R[0][0], Text, False);
        end;
      'addSwimlane':
        Db.Exec('INSERT INTO swimlanes(id,boardId,title,type,sort,archived,createdAt,modifiedAt) VALUES(' + Q(NewId) + ',' + Q(A.BoardId) +
          ',' + Q(SubstituteVars(Str(Act, 'swimlaneName'), Vars)) + ',''swimlane'',(SELECT COALESCE(max(sort),-1)+1 FROM swimlanes WHERE boardId=' +
          Q(A.BoardId) + '),0,' + Stamp + ',' + Stamp + ');');
      'addComment':
        begin
          Text := Trim(SubstituteVars(Str(Act, 'comment'), Vars));
          if Text = '' then Exit;
          Id := NewId;
          if Db.Exec('BEGIN IMMEDIATE; INSERT INTO card_comments(id,boardId,cardId,userId,text,createdAt,modifiedAt) VALUES(' + Q(Id) + ',' +
            Q(Card[0][0]) + ',' + Q(A.CardId) + ',' + Q(A.UserId) + ',' + Q(Text) + ',' + Stamp + ',' + Stamp + '); ' +
            ActivitySql('addComment', A.UserId, A.CardId, '{"commentId":"' + Id + '"}') + 'COMMIT;') then
            RecordAddedComment(Db,A.UserId,Card[0][0],A.CardId,Id)
          else Db.Exec('ROLLBACK;');
        end;
      'markCardComplete', 'markCardIncomplete':
        Db.Exec('UPDATE cards SET dueComplete=' + IfThen(Kind = 'markCardComplete', '1', '0') + ',modifiedAt=' + Stamp + Scope);
      'setDate', 'updateDate', 'removeDate', 'setDateRelative':
        begin
          Field := Str(Act, 'dateField');
          if not DateField(Field) then Exit;
          if Kind = 'removeDate' then Db.Exec('UPDATE cards SET ' + Field + '=NULL,modifiedAt=' + Stamp + Scope)
          else
          begin
            if Kind = 'setDateRelative' then Text := Q(RelativeDate(Act)) else Text := Stamp;
            Db.Exec('BEGIN IMMEDIATE; UPDATE cards SET ' + Field + '=' + Text + ',modifiedAt=' + Stamp + Scope +
              ActivitySql('a-' + Field, A.UserId, A.CardId, '{}') + 'COMMIT;');
          end;
        end;
    end;
  finally
    Vars.Free;
  end;
end;

function HtmlText(const S: string): string;
begin
  Result := StringReplace(StringReplace(StringReplace(StringReplace(S, '&', '&amp;', [rfReplaceAll]), '<', '&lt;', [rfReplaceAll]),
    '>', '&gt;', [rfReplaceAll]), '"', '&quot;', [rfReplaceAll]);
end;

function RuleButtonsHtml(Db: TWLDb; const BoardId, ButtonType: string; Words: TWLTranslator; Minicard: Boolean): string;
var Docs: TJSONArray; i: Integer; V: TJSONData; Lbl, Items: string;
begin
  Result := '';
  if not IsShared(Db) then Exit;
  Docs := FindDocs(Db, 'rules', DocField('boardId') + '=' + Q(BoardId) + ' AND ' + DocField('buttonType') + '=' + Q(ButtonType),
    DocField('createdAt') + ',' + DocField('_id'));
  try
    Items := '';
    for i := 0 to Docs.Count - 1 do
    begin
      V := Docs.Objects[i].Find('enabled');
      if (V <> nil) and (V.JSONType = jtBoolean) and not V.AsBoolean then Continue;
      Lbl := Str(Docs.Objects[i], 'buttonLabel');
      if Lbl = '' then Lbl := Str(Docs.Objects[i], 'title');
      if ButtonType = 'board' then
        Items := Items + '<a class="board-header-btn js-run-board-button" href="#" data-rule-id="' + HtmlText(Str(Docs.Objects[i], '_id')) +
          '" title="' + HtmlText(Lbl) + '"><i class="fa fa-magic"></i><span>' + HtmlText(Lbl) + '</span></a>'
      else if Minicard then
        Items := Items + '<button class="js-run-minicard-card-button" type="button" data-rule-id="' + HtmlText(Str(Docs.Objects[i], '_id')) +
          '" title="' + HtmlText(Lbl) + '"><i class="fa fa-magic" aria-hidden="true"></i> ' + HtmlText(Lbl) + '</button>'
      else
        Items := Items + '<button class="primary js-run-card-button" type="button" data-rule-id="' + HtmlText(Str(Docs.Objects[i], '_id')) +
          '"><i class="fa fa-magic"></i> ' + HtmlText(Lbl) + '</button>';
    end;
  finally
    Docs.Free;
  end;
  if (Items = '') or (ButtonType = 'board') then Exit(Items);
  if Minicard then Exit('<div class="minicard-card-buttons">' + Items + '</div>');
  Result := '<div class="card-details-item card-details-item-buttons"><h3 class="card-details-item-title">' +
    '<i class="fa fa-hand-pointer-o"></i> ' + HtmlText(Words.Text('r-card-button', 'Card button')) + '</h3>' +
    '<div class="card-details-item-content card-buttons">' + Items + '</div></div>';
end;

// WeKan's rules.runButton(ruleId[, cardId]): an enabled button rule of a board
// the user may change, on the board or on one of its cards; its actions done
// as that user. Anything else is refused and recorded (RuleButtonBleed).
function RunButton(const T: TWLTenant; const UserId: string; Args: TJSONArray; out Answer: string): Integer;
var Graph, Rule, Trigger, Act: TJSONObject; Actions: TJSONArray; V: TJSONData;
  A: TActivity; Ids: TStringArray; k: Integer; Grant: string; Denied: Boolean;
begin
  if (Args.Count < 1) or (Args.Count > 2) or (Args.Items[0].JSONType <> jtString) or
    ((Args.Count > 1) and not (Args.Items[1].JSONType in [jtString, jtNull])) then
    Exit(MethodError(400, 'Match.Error', 'Expected a rule id', Answer));
  A := Default(TActivity);
  A.Kind := 'button'; A.UserId := UserId;
  if (Args.Count > 1) and (Args.Items[1].JSONType = jtString) then A.CardId := Args.Strings[1];
  Graph := TJSONObject.Create;
  Actions := TJSONArray.Create;
  try
    if not T.Db.BeginRead then Exit(MethodError(500, 'internal-error', 'Could not read button', Answer));
    try
      Rule := FindDoc(T.Db, 'rules', Args.Strings[0]);
      if Rule = nil then Exit(MethodError(404, 'not-found', 'Rule not found', Answer));
      try A.BoardId := Str(Rule, 'boardId'); finally Rule.Free; end;
      Denied := not ButtonContext(T.Db, A, '', Grant);
      if not Denied then
      begin
        ReadButtonWorkflows(T.Db, A.BoardId, UserId, Args.Strings[0], Graph);
        if Graph.Arrays['rules'].Count <> 1 then Exit(MethodError(404, 'not-found', 'Rule not found', Answer));
        Rule := Graph.Arrays['rules'].Objects[0];
        V := Rule.Find('enabled');
        if (V <> nil) and (V.JSONType = jtBoolean) and not V.AsBoolean then
          Exit(MethodError(400, 'rule-disabled', 'Rule is disabled', Answer));
        Trigger := CopyRulePart(Graph.Arrays['triggers'], Str(Rule, 'triggerId'));
        try
          if (Trigger = nil) or (Str(Trigger, 'activityType') <> 'button') then
            Exit(MethodError(400, 'not-a-button', 'Rule is not a button rule', Answer));
        finally
          Trigger.Free;
        end;
        Ids := RuleActionIds(Rule);
        Denied := Length(Ids) = 0;
        for k := 0 to High(Ids) do
        begin
          Act := CopyRulePart(Graph.Arrays['actions'], Ids[k]);
          if Act = nil then begin Denied := True; Break; end;
          Actions.Add(Act);
          if not ButtonContext(T.Db, A, Str(Act, 'actionType'), Grant) then
          begin Denied := True; Break; end;
        end;
      end;
    finally
      if not T.Db.EndRead then raise Exception.Create('Could not close button snapshot');
    end;
    if Denied then
    begin
      try
        RecordSecurityEvent(T.Db, UserId, 'RuleButtonBleed', 'rule:button', 'authz', 'high', 'CWE-639', 'blocked',
          'Button rule denied because its caller or card is outside the writable board context.');
      except
        // logging must never break the guard
      end;
      Exit(MethodError(403, 'not-authorized', 'Button rule context is not authorized.', Answer));
    end;
    A.Data := TJSONObject.Create;
    try
      for k := 0 to Actions.Count - 1 do PerformAction(T, A, Actions.Objects[k]);
    finally
      A.Data.Free;
    end;
    Answer := '{"result":true}';
    Result := 200;
  finally
    Actions.Free;
    Graph.Free;
  end;
end;

function BoardRuleParts(Db: TWLDb; const BoardId: string): TJSONArray;
var Graph, Trig, Act: TJSONObject; Rules, Parts: TJSONArray; i, j: Integer; Ids: TStringArray;
begin
  Graph := TJSONObject.Create;
  Result := TJSONArray.Create;
  try
    try
      ReadLocalRuleParts(Db, BoardId, Graph);
      Rules := Graph.Arrays['rules'];
      for i := 0 to Rules.Count - 1 do
      begin
        Trig := CopyRulePart(Graph.Arrays['triggers'], Str(Rules.Objects[i], 'triggerId'));
        if Trig = nil then Continue;
        Ids := RuleActionIds(Rules.Objects[i]);
        Act := nil;
        if Length(Ids) > 0 then Act := CopyRulePart(Graph.Arrays['actions'], Ids[0]);
        if Act = nil then begin Trig.Free; Continue; end;
        Parts := TJSONArray.Create([Rules.Objects[i].Clone, Trig, Act]);
        Result.Add(Parts);
        for j := 1 to High(Ids) do
        begin
          Act := CopyRulePart(Graph.Arrays['actions'], Ids[j]);
          if Act <> nil then Parts.Add(Act);
        end;
      end;
    except
      Result.Free;
      raise;
    end;
  finally
    Graph.Free;
  end;
end;

// WeKan's completionByList: the lists a move rule marks complete or
// incomplete, the last rule winning.
function Completion(Parts: TJSONArray): TStringList;
var i: Integer; Trig, Act: TJSONObject; List: string;
begin
  Result := TStringList.Create;
  for i := 0 to Parts.Count - 1 do
  begin
    Trig := TJSONArray(Parts.Items[i]).Objects[1];
    Act := TJSONArray(Parts.Items[i]).Objects[2];
    List := Str(Trig, 'listName');
    if (Str(Trig, 'activityType') <> 'moveCard') or (List = '') or (List = '*') then Continue;
    if Str(Act, 'actionType') = 'markCardComplete' then Result.Values[List] := 'complete'
    else if Str(Act, 'actionType') = 'markCardIncomplete' then Result.Values[List] := 'incomplete';
  end;
end;

function LowerFirst(const S: string): string;
var U: string; Len: Integer;
begin
  if S = '' then Exit('');
  if Ord(S[1]) < $80 then Len := 1 else if Ord(S[1]) < $E0 then Len := 2 else if Ord(S[1]) < $F0 then Len := 3 else Len := 4;
  U := Copy(S, 1, Len);
  Result := Utf8Lower(U) + Copy(S, Len + 1, MaxInt);
end;

// WeKan's rules.importWrikeWorkflow(boardId, text): a board admin's import - a
// status without a list becomes a list, after the one before it, in its
// color; and each list without a complete or incomplete move rule gets the
// one its group means. A second import adds nothing.
function ImportWrike(const T: TWLTenant; const UserId: string; Args: TJSONArray; Words: TWLTranslator; out Answer: string): Integer;
var BoardId, WName, Error, ListId, Sort, Ids, Kind, Key, TriggerDesc, ActionDesc, Title, Sql: string; Statuses: TWrikeStatuses;
  NotRead, i, k, ListsCreated, RulesCreated: Integer; Lists: TWLRows; Titles, Governed: TStringList; Prev: Double; Found: Boolean;
  Parts: TJSONArray; Trig, Act: TJSONObject; Next, Low: Double; Have: Boolean; Sorts: array of Double;
  function Say(const K, Fallback: string): string;
  begin
    if Words <> nil then Result := Words.Text(K, Fallback) else Result := Fallback;
  end;
begin
  if (Args.Count < 2) or (Args.Items[0].JSONType <> jtString) or (Args.Items[1].JSONType <> jtString) then
    Exit(MethodError(400, 'Match.Error', 'Expected a board id and a text', Answer));
  BoardId := Args.Strings[0];
  if (Pos(#0, BoardId) > 0) or (Length(T.Db.Query('SELECT 1 FROM boards WHERE id=' + Q(BoardId) + ';')) <> 1) then
    Exit(MethodError(404, 'not-found', 'Board not found', Answer));
  if not BoardCanAdmin(T.Db, UserId, BoardId) then Exit(MethodError(403, 'not-authorized', 'Must be a board admin', Answer));
  if not ReadWrikeWorkflow(Args.Strings[1], WName, Statuses, NotRead, Error) then
    Exit(MethodError(400, 'invalid-import-format', Error, Answer));
  Lists := T.Db.Query('SELECT id,title,COALESCE(sort,0) FROM lists WHERE boardId=' + Q(BoardId) +
    ' AND archived=0 AND deletedAt IS NULL ORDER BY sort;');
  Titles := TStringList.Create;
  Governed := TStringList.Create;
  try
    SetLength(Sorts, Length(Lists));
    for i := 0 to High(Lists) do
    begin
      Sorts[i] := StrToFloatDef(Lists[i][2], 0, DefaultFormatSettings);
      if Titles.IndexOfName(Lists[i][1]) < 0 then Titles.Values[Lists[i][1]] := Lists[i][2];
    end;
    ListsCreated := 0;
    Have := False; Prev := 0;
    Sql := '';
    for i := 0 to High(Statuses) do
    begin
      if Titles.IndexOfName(Statuses[i].Name) >= 0 then
      begin
        Have := True;
        Prev := StrToFloatDef(Titles.Values[Statuses[i].Name], 0, DefaultFormatSettings);
        Continue;
      end;
      // WeKan's createListAfter: right after the previous status' list, or
      // before every list.
      if not Have then
      begin
        Low := 0;
        for k := 0 to High(Sorts) do
          if (k = 0) or (Sorts[k] < Low) then Low := Sorts[k];
        Prev := Low - 1;
      end
      else
      begin
        Found := False; Next := 0;
        for k := 0 to High(Sorts) do
          if (Sorts[k] > Prev) and (not Found or (Sorts[k] < Next)) then begin Next := Sorts[k]; Found := True; end;
        if Found then Prev := (Prev + Next) / 2 else Prev := Prev + 1;
      end;
      Have := True;
      Sort := FloatToStr(Prev, DefaultFormatSettings);
      ListId := NewId;
      Sql := Sql + 'INSERT INTO lists(id,boardId,swimlaneId,title,sort,createdAt,color) VALUES(' + Q(ListId) + ',' + Q(BoardId) +
        ','''',' + Q(Statuses[i].Name) + ',' + Sort + ',' + Q(NowIso) + ',' + IfThen(Statuses[i].Color = '', 'NULL', Q(Statuses[i].Color)) + '); ';
      SetLength(Sorts, Length(Sorts) + 1);
      Sorts[High(Sorts)] := Prev;
      Titles.Values[Statuses[i].Name] := Sort;
      Inc(ListsCreated);
    end;
    if (Sql <> '') and not T.Db.Exec('BEGIN IMMEDIATE; ' + Sql + 'COMMIT;') then
    begin T.Db.Exec('ROLLBACK;'); Exit(MethodError(500, 'internal-error', 'Could not add the lists', Answer)); end;
    // The lists that already have a complete or incomplete move rule.
    Parts := BoardRuleParts(T.Db, BoardId);
    try
      for i := 0 to Parts.Count - 1 do
      begin
        Trig := TJSONArray(Parts.Items[i]).Objects[1];
        Act := TJSONArray(Parts.Items[i]).Objects[2];
        if (Str(Trig, 'activityType') = 'moveCard') and ((Str(Act, 'actionType') = 'markCardComplete') or
          (Str(Act, 'actionType') = 'markCardIncomplete')) then Governed.Add(Str(Trig, 'listName'));
      end;
    finally
      Parts.Free;
    end;
    RulesCreated := 0;
    for i := 0 to High(Statuses) do
    begin
      if Governed.IndexOf(Statuses[i].Name) >= 0 then Continue;
      if (Statuses[i].Group = 'Completed') or (Statuses[i].Group = 'Cancelled') then
      begin Kind := 'markCardComplete'; Key := 'r-mark-complete'; end
      else begin Kind := 'markCardIncomplete'; Key := 'r-mark-incomplete'; end;
      TriggerDesc := Say('r-when-a-card-is-moved', 'When a card is moved to another list') + ': ' + Statuses[i].Name;
      ActionDesc := Say(Key, Key);
      Title := 'Wrike ' + Statuses[i].Group + ': When ' + LowerFirst(TriggerDesc) + ', then ' + LowerFirst(ActionDesc);
      Trig := TJSONObject.Create(['activityType', 'moveCard', 'listName', Statuses[i].Name, 'oldListName', '*', 'swimlaneName', '*',
        'cardTitle', '*', 'userId', '*', 'desc', TriggerDesc]);
      Act := TJSONObject.Create(['actionType', Kind, 'desc', ActionDesc]);
      try
        if not InsertRule(T, BoardId, Title, Trig, Act, Ids) then
          Exit(MethodError(500, 'internal-error', 'Could not create the rule', Answer));
      finally
        Trig.Free;
        Act.Free;
      end;
      Governed.Add(Statuses[i].Name);
      Inc(RulesCreated);
    end;
  finally
    Governed.Free;
    Titles.Free;
  end;
  Answer := '{"result":{"name":"' + StringToJSONString(WName) + '","statuses":' + IntToStr(Length(Statuses)) + ',"listsCreated":' +
    IntToStr(ListsCreated) + ',"rulesCreated":' + IntToStr(RulesCreated) + ',"notRead":' + IntToStr(NotRead) + '}}';
  Result := 200;
end;

function CsvField(const S: string): string;
begin
  if (Pos(',', S) > 0) or (Pos('"', S) > 0) or (Pos(#10, S) > 0) or (Pos(#13, S) > 0) then
    Result := '"' + StringReplace(S, '"', '""', [rfReplaceAll]) + '"'
  else Result := S;
end;

function ExportWrikeWorkflow(Db:TWLDb; const BoardId:string):string;
var Rows:TWLRows; Lists:TWrikeLists; Parts:TJSONArray;
  Workflow:TJSONObject; Groups:TStringList; Title:string; I:Integer;
begin
  Rows:=Db.Query('SELECT title,COALESCE(color,'''') FROM lists WHERE boardId='+Q(BoardId)+
    ' AND archived=0 AND deletedAt IS NULL ORDER BY sort,id;');
  SetLength(Lists,Length(Rows));
  for I:=0 to High(Rows) do
  begin
    Lists[I].Title:=Rows[I][0];
    Lists[I].Color:=Rows[I][1];
  end;
  Rows:=Db.Query('SELECT title FROM boards WHERE id='+Q(BoardId)+';');
  Title:='';
  if Length(Rows)=1 then Title:=Rows[0][0];
  Parts:=BoardRuleParts(Db,BoardId);
  try
    Groups:=Completion(Parts);
    try
      Workflow:=WrikeWorkflowFromBoard(Title,Lists,Groups);
      try
        Result:=Workflow.FormatJSON([],2);
      finally
        Workflow.Free;
      end;
    finally
      Groups.Free;
    end;
  finally
    Parts.Free;
  end;
end;

function RulesExport(Db: TWLDb; const UserId, BoardId, Format, Ids: string; out Body, ContentType, FileName: string; Anonymize:Boolean=False): Boolean;
var Parts, Entries, Extra: TJSONArray; Picked: TStringList; i, k: Integer; Rule, Trig, Act, E, Out_, TF, AF: TJSONObject;
  People, Aliases: TJSONObject; Users:TWLRows;
  AliasText:string;

  function ExportPart(Doc:TJSONObject):TJSONObject;
  var I:Integer; Key,Value:string;
  begin
    Result:=PortableDoc(Doc);
    if not Anonymize then Exit;
    for I:=Result.Count-1 downto 0 do
    begin
      Key:=Result.Names[I];
      if Result.Items[I].JSONType<>jtString then
      begin
        if Result.Items[I].JSONType in [jtArray,jtObject] then Result.Delete(I);
        Continue;
      end;
      Value:=Result.Items[I].AsString;
      case LowerCase(Key) of
        'userid','memberid','assigneeid','ownerid','createdby':
          if (Value<>'') and (Value<>'*') then Value:=People.Get(Value,'unknown-user');
        'username','membername','assigneename':
          if (Value<>'') and (Value<>'*') and (Value<>'_actinguser_') then
            Value:=Aliases.Get(Value,'unknown-user');
        'email','emails','recipient','recipients','requestedby','assignedby':
          Value:='';
      else
        Value:=RewriteMentions(Value,Aliases);
      end;
      Result.Items[I].AsString:=Value;
    end;
  end;
begin
  Result := False; Body := ''; ContentType := ''; FileName := '';
  if (BoardId = '') or (Pos(#0, BoardId) > 0) or not IsShared(Db) or not BoardCanAdmin(Db, UserId, BoardId) then Exit;
  Result := True;
  if Format = 'wrike' then
  begin
    Body := ExportWrikeWorkflow(Db, BoardId);
    ContentType := 'application/json';
    FileName := 'wrike-workflow.json';
    Exit;
  end;
  Parts := BoardRuleParts(Db, BoardId);
  People:=nil;
  Aliases:=nil;
  try
    if Anonymize then
    begin
      People:=TJSONObject.Create;
      Aliases:=TJSONObject.Create;
      Users:=Db.Query('SELECT id,COALESCE(username,'''') FROM users ORDER BY id COLLATE BINARY;');
      for i:=0 to High(Users) do
      begin
        AliasText:='user'+IntToStr(i+1);
        People.Add(Users[i][0],AliasText);
        if (Users[i][1]<>'') and (Aliases.Find(Users[i][1])=nil) then Aliases.Add(Users[i][1],AliasText);
      end;
    end;
    Picked := TStringList.Create;
    Entries := TJSONArray.Create;
    try
      if Ids <> '' then Picked.CommaText := Ids;
      for i := 0 to Parts.Count - 1 do
      begin
        Rule := TJSONArray(Parts.Items[i]).Objects[0];
        if (Ids <> '') and (Picked.IndexOf(Str(Rule, '_id')) < 0) then Continue;
        Trig := TJSONArray(Parts.Items[i]).Objects[1];
        Act := TJSONArray(Parts.Items[i]).Objects[2];
        E := TJSONObject.Create(['title', Str(Rule, 'title')]);
        if Anonymize then E.Strings['title']:=RewriteMentions(E.Strings['title'],Aliases);
        E.Add('trigger', ExportPart(Trig));
        E.Add('action', ExportPart(Act));
        if Parts.Items[i].Count > 3 then
        begin
          Extra := TJSONArray.Create;
          for k := 3 to Parts.Items[i].Count - 1 do
            Extra.Add(ExportPart(TJSONArray(Parts.Items[i]).Objects[k]));
          E.Add('extraActions', Extra);
        end;
        Entries.Add(E);
      end;
      if Format = 'csv' then
      begin
        Body := 'title,triggerType,triggerFields,actionType,actionFields'#13#10;
        for i := 0 to Entries.Count - 1 do
        begin
          TF := TJSONObject(Entries.Objects[i].Objects['trigger'].Clone);
          AF := TJSONObject(Entries.Objects[i].Objects['action'].Clone);
          try
            TF.Delete('activityType');
            AF.Delete('actionType');
            Body := Body + CsvField(Str(Entries.Objects[i], 'title')) + ',' +
              CsvField(Str(Entries.Objects[i].Objects['trigger'], 'activityType')) + ',' + CsvField(TF.AsJSON) + ',' +
              CsvField(Str(Entries.Objects[i].Objects['action'], 'actionType')) + ',' + CsvField(AF.AsJSON) + #13#10;
          finally
            TF.Free;
            AF.Free;
          end;
        end;
        ContentType := 'text/csv; charset=utf-8';
        FileName := 'wekan-rules.csv';
        Exit;
      end;
      Out_ := TJSONObject.Create(['_format', 'wekan-rules-1.0.0', 'boardId', BoardId]);
      try
        Out_.Add('rules', Entries.Clone);
        Body := Out_.FormatJSON([], 2);
      finally
        Out_.Free;
      end;
      ContentType := 'application/json';
      FileName := 'wekan-rules.json';
    finally
      Entries.Free;
      Picked.Free;
    end;
  finally
    Aliases.Free; People.Free; Parts.Free;
  end;
end;

// An explicit restore appends a row. Undo and redo change the selected row.
// In either case check the result after the history write, inside its transaction.
function CommitFieldReplay(Db:TWLDb;const UserId,BoardId,Entity,EntityId,Group,RestoreId,
  Guard,Mutation,StackSql,Verify:string;Before,After:TJSONData;const ParentCard:string=''):Boolean;
var CardId:string;
begin
  if RestoreId<>'' then
  begin
    CardId:=ParentCard;
    if Entity='card' then CardId:=EntityId;
    Exit(RecordHistoryRow(Db,UserId,BoardId,Entity,EntityId,Group,'restored',Before,After,
      RestoreId,UserId,CardId,Guard,Mutation,'','',False,'',Verify));
  end;
  if StackSql='' then Exit(False);
  Result:=Db.Exec('BEGIN IMMEDIATE; SELECT CASE WHEN ('+Guard+') THEN 1 ELSE json(''History target changed'') END; '+
    Mutation+StackSql+Verify+'COMMIT;');
  if not Result then Db.Exec('ROLLBACK;');
end;

// Replace a document and verify its typed content after writing history.
function ReplaceDocSql(Db: TWLDb; const Collection: string; Doc: TJSONObject; var Verify:string): string;
var Copy_: TJSONObject; Stamp: Int64; Raw,Tbl:string;
begin
  Stamp := NowMs;
  Copy_ := TJSONObject(Doc.Clone);
  try
    Copy_.Delete('createdAt'); Copy_.Add('createdAt', Stamp);
    if Collection = 'triggers' then begin Copy_.Delete('updatedAt'); Copy_.Add('updatedAt', Stamp); end
    else begin Copy_.Delete('modifiedAt'); Copy_.Add('modifiedAt', Stamp); end;
    if not CollectionTable(Db,Collection,Raw,Tbl) then raise Exception.Create('Missing rule collection');
    Verify:=Verify+'SELECT CASE WHEN EXISTS(SELECT 1 FROM '+Tbl+' WHERE '+DocField('_id')+'='+Q(Str(Doc,'_id'))+
      ' AND json(_ferretdb_sjson)=json('+Q(TypedDocument(Copy_.AsJSON,'',DateHints))+
      ')) THEN 1 ELSE json(''Rule replacement failed'') END; ';
    Result := DeleteDocSql(Db, Collection, Str(Doc, '_id')) + InsertDocSql(Db, Collection, Copy_, DateHints);
  finally
    Copy_.Free;
  end;
end;

// Whether a rule other than RuleId names the part Id (Field: trigger or action).
function RuleUsesPart(const Rules,Field,Id,RuleId:string):string;
var Extra:string;
begin
  Extra:='extra'+UpperCase(Field[1])+Copy(Field,2,MaxInt)+'Ids';
  Result:='EXISTS(SELECT 1 FROM '+Rules+' WHERE '+DocField('_id')+'<>'+Q(RuleId)+
    ' AND ('+DocField(Field+'Id')+'='+Q(Id)+' OR EXISTS(SELECT 1 FROM json_each(_ferretdb_sjson,''$.'+
    Extra+''') WHERE value='+Q(Id)+')))';
end;

// Decide which old parts are unused after replacing the rule, under the write lock.
function UnusedRulePartsSql(Db:TWLDb;const Rules:string;Rule:TJSONObject;var Verify:string):string;
var Field,Coll,Id,Raw,Tbl,Unused,Scope:string;Ids:TStringArray;V:TJSONData;i:Integer;
begin
  Result:='';
  for Field in ['trigger', 'action'] do
  begin
    if Field = 'trigger' then Coll := 'triggers' else Coll := 'actions';
    Ids := TStringArray.Create(Str(Rule, Field + 'Id'));
    V := Rule.Find('extra' + UpperCase(Field[1]) + Copy(Field, 2, MaxInt) + 'Ids');
    if V is TJSONArray then
      for i := 0 to V.Count - 1 do
        if V.Items[i].JSONType = jtString then begin SetLength(Ids, Length(Ids) + 1); Ids[High(Ids)] := V.Items[i].AsString; end;
    for Id in Ids do
      if (Id<>'') and CollectionTable(Db,Coll,Raw,Tbl) then
      begin
        Unused:='NOT '+RuleUsesPart(Rules,Field,Id,'');
        Scope:=' FROM '+Tbl+' WHERE '+DocField('_id')+'='+Q(Id);
        Result:=Result+'DELETE'+Scope+' AND '+Unused+'; ';
        Verify:=Verify+'SELECT CASE WHEN '+Unused+' AND EXISTS(SELECT 1'+Scope+
          ') THEN json(''Unused part retained'') ELSE 1 END; ';
      end;
  end;
end;

// WeKan's applyRuleHistory: a snapshot of the row put back, a board admin's.
// Direction undo puts previousContent back, redo newContent, restore the
// row's content whatever the rule is now. Error is set (Meteor's error) when
// refused; False without one when there is nothing it may write.
function ApplyRuleHistory(Db: TWLDb; const UserId: string; Row: TJSONObject; const Direction: string; out Error: string; const StackSql:string=''): Boolean;
var BoardId, RuleId, Sql, Permission, Checks, Verify, RestoreId, Raw, Rules, Usage, PartChecks: string; Current, Content, Expected, Rule, Trig, Act, CurRule, Part, Existing: TJSONObject;
  Parts: TJSONArray; Colls, Fields: TStringList; V, W: TJSONData; i: Integer; Shared: Boolean; Key, Coll, IdsKey: string;
  function Obj(Data: TJSONData): TJSONObject;
  begin
    if Data is TJSONObject then Result := TJSONObject(Data) else Result := nil;
  end;
  function CommitReplay:Boolean;
  begin
    if CurRule<>nil then Sql:=Sql+UnusedRulePartsSql(Db,Rules,CurRule,Verify);
    Result:=CommitFieldReplay(Db,UserId,BoardId,'rule',RuleId,'rules',RestoreId,
      Permission,Checks+Sql,StackSql,Verify,Current,Content);
    if not Result then Error:='history-conflict';
  end;

begin
  Result := False; Error := '';
  BoardId := Str(Row, 'boardId'); RuleId := Str(Row, 'entityId');
  if not BoardCanAdmin(Db, UserId, BoardId, Permission) then begin Error := 'not-authorized'; Exit; end;
  if not CollectionTable(Db,'rules',Raw,Rules) then Exit;
  Checks:='';RestoreId:='';
  if Direction='restore' then RestoreId:=Str(Row,'_id');
  Verify := 'SELECT CASE WHEN (' + Permission + ') THEN 1 ELSE json(''Rule administration changed'') END; ';
  Current := ReadRuleSnapshot(Db,RuleId,@Checks);
  Parts := TJSONArray.Create; Colls := TStringList.Create; Fields := TStringList.Create;
  try
    CurRule := Obj(Current.Find('rule'));
    if (CurRule <> nil) and (Str(CurRule, 'boardId') <> BoardId) then begin Error := 'not-authorized'; Exit; end;
    Expected := Obj(Row.Find('previousContent'));
    Content := Obj(Row.Find('newContent'));
    if Direction = 'undo' then
    begin
      Expected := Obj(Row.Find('newContent'));
      Content := Obj(Row.Find('previousContent'));
    end
    else if (Direction = 'restore') and (Content = nil) then Content := Obj(Row.Find('previousContent'));
    // Undo and redo never overwrite a later edit by somebody else.
    if (Direction <> 'restore') and ((Expected = nil) or (CanonicalHistoryValue(Current) <> CanonicalHistoryValue(Expected))) then
    begin Error := 'history-conflict'; Exit; end;
    if (Content = nil) or (Content.Find('rule') = nil) then Exit;
    Rule := Obj(Content.Find('rule'));
    if Rule = nil then
    begin
      if CurRule = nil then Exit;
      Sql:=DeleteDocSql(Db,'rules',RuleId);
      Verify:=Verify+'SELECT CASE WHEN NOT EXISTS(SELECT 1 FROM '+Rules+' WHERE '+DocField('_id')+
        '='+Q(RuleId)+') THEN 1 ELSE json(''Rule removal failed'') END; ';
      Exit(CommitReplay);
    end;
    Trig := Obj(Content.Find('trigger')); Act := Obj(Content.Find('action'));
    if (Str(Rule, '_id') <> RuleId) or (Str(Rule, 'boardId') <> BoardId) or (Trig = nil) or (Act = nil) or
      (Str(Trig, '_id') <> Str(Rule, 'triggerId')) or (Str(Act, '_id') <> Str(Rule, 'actionId')) or
      (Str(Trig, 'boardId') <> BoardId) then Exit;
    Parts.Add(Trig.Clone); Colls.Add('triggers'); Fields.Add('trigger');
    Parts.Add(Act.Clone); Colls.Add('actions'); Fields.Add('action');
    for Key in ['extraTriggers', 'extraActions'] do
    begin
      if Key = 'extraTriggers' then begin Coll := 'triggers'; IdsKey := 'extraTriggerIds'; end
      else begin Coll := 'actions'; IdsKey := 'extraActionIds'; end;
      V := Content.Find(Key); W := Rule.Find(IdsKey);
      if (V = nil) and ((W = nil) or (W.Count = 0)) then Continue;
      if not ValidExtraCount(V) or not ValidExtraCount(W) or (V.Count <> W.Count) then Exit;
      for i := 0 to V.Count - 1 do
      begin
        Part := Obj(V.Items[i]);
        if (Part = nil) or (W.Items[i].JSONType <> jtString) or (Str(Part, '_id') <> W.Items[i].AsString) or
          (Str(Part, 'boardId') <> BoardId) then Exit;
        Parts.Add(Part.Clone); Colls.Add(Coll); Fields.Add(Copy(Coll, 1, Length(Coll) - 1));
      end;
    end;
    // Every target checked before the first write: another board's document,
    // or another rule's shared part that differs, is never replaced.
    Sql := '';
    for i := 0 to Parts.Count - 1 do
    begin
      Part := Parts.Objects[i];
      PartChecks:='';
      Existing:=ReplayRuleDoc(Db,Colls[i],Str(Part,'_id'),PartChecks);
      Checks:=Checks+PartChecks;
      try
        if (Existing <> nil) and (Str(Existing, 'boardId') <> Str(Part, 'boardId')) then Exit;
        Usage:=RuleUsesPart(Rules,Fields[i],Str(Part,'_id'),RuleId);
        Shared:=Length(Db.Query('SELECT 1 WHERE '+Usage+';'))=1;
        if Shared then
        begin
          W := Untimed(Existing);
          try
            if (Existing = nil) or (CanonicalHistoryValue(W) <> CanonicalHistoryValue(Part)) then Exit;
          finally
            W.Free;
          end;
          Verify:=Verify+PartChecks;
          Continue;
        end;
        Checks:=Checks+'SELECT CASE WHEN '+Usage+' THEN json(''Rule part became shared'') ELSE 1 END; ';
        Verify:=Verify+'SELECT CASE WHEN '+Usage+' THEN json(''Rule part became shared'') ELSE 1 END; ';
        Sql := Sql + ReplaceDocSql(Db, Colls[i], Part, Verify);
      finally
        Existing.Free;
      end;
    end;
    Sql := Sql + ReplaceDocSql(Db, 'rules', Rule, Verify);
    Result:=CommitReplay;
  finally
    Fields.Free; Colls.Free; Parts.Free; Current.Free;
  end;
end;

// A card's title or description row undone (previousContent back) or redone
// (newContent back): only while the card still has the value the other side
// left - a newer edit is never overwritten (history-conflict).
function HistoryDateLiteral(Content: TJSONData; const Field: string; out Literal: string; AllowAbsent: Boolean = False): Boolean;
var V: TJSONData; Millis: Int64;
begin
  Result := False;
  if AllowAbsent and ((Content = nil) or (Content is TJSONNull)) then
    case Field of
      'dueComplete', 'isOvertime', 'showListOnMinicard':
        begin Literal := '0'; Exit(True); end;
      'recurrenceInterval':
        begin Literal := Q('none'); Exit(True); end;
      'receivedAt', 'startAt', 'dueAt', 'endAt', 'spentTime':
        begin Literal := 'NULL'; Exit(True); end;
    end;
  if not (Content is TJSONObject) or (Str(TJSONObject(Content), 'field') <> Field) then Exit;
  V := TJSONObject(Content).Find('value');
  if V = nil then Exit;
  if (Field = 'dueComplete') or (Field = 'isOvertime') or (Field = 'showListOnMinicard') then
  begin
    if not (V is TJSONBoolean) then Exit;
    Literal := IntToStr(Ord(V.AsBoolean));
    Exit(True);
  end;
  if Field='recurrenceInterval' then
  begin
    if (V.JSONType<>jtString) or not MatchStr(V.AsString,['none','daily','weekly','monthly']) then Exit;
    Literal:=Q(V.AsString);
    Exit(True);
  end;
  if Field = 'spentTime' then
  begin
    if V.JSONType = jtNull then begin Literal := 'NULL'; Exit(True); end;
    if (V.JSONType <> jtNumber) or IsNan(V.AsFloat) or IsInfinite(V.AsFloat) or (V.AsFloat < 0) then Exit;
    Literal := CanonicalHistoryValue(V);
    Exit(True);
  end;
  if TJSONObject(Content).Get('isDate', False) and (V.JSONType <> jtNull) and
    not HistoryDateMillis(V, Millis) then Exit;
  Result := CardDateSql(V, Literal);
end;

// History records describe the old content, not authority to change it.
// Pin the current list and any assignment through the end of the mutation.
function CardReplayGrant(Db:TWLDb;const Actor,BoardId,CardId:string;out Assertion:string):Boolean;
var Permission:string;
begin
  Result:=StoredCardPermission(Db,Actor,BoardId,CardId,True,Permission);
  if Result then Assertion:='SELECT CASE WHEN ('+Permission+
    ') THEN 1 ELSE json(''Card history permission changed'') END; '
  else Assertion:='';
end;

function RestoreCustomFieldSnapshot(Db: TWLDb; const UserId, BoardId, CardId: string; Content, Expected: TJSONData; const StackSql,RestoreId:string): Integer;
var Policy: TFieldPolicy; Current, Def: TWLRows; Row: TWLRow; Values, Paths, Value: TJSONData;
  Entry: TJSONObject; Id, Literal, Sql, Guards, Verify, Kind, ExpectedPath, RawName, TableName, Original: string; I, J, Dates: Integer;
  Ids: TStringList; IsDate, Shared: Boolean; Snapshot: TJSONObject;
begin
  if not (Content is TJSONObject) or (Str(TJSONObject(Content), 'field') <> 'customFields') then Exit(0);
  Values := TJSONObject(Content).Find('value');
  Paths := TJSONObject(Content).Find('datePaths');
  if not (Values is TJSONArray) or ((Paths <> nil) and not (Paths is TJSONArray)) then Exit(0);
  Result := 0;
  if not CardReplayGrant(Db,UserId,BoardId,CardId,Guards) then Exit(-1);
  Policy := nil;
  Ids := TStringList.Create;
  Ids.CaseSensitive := True;
  try
    // Compare the same read that guards the replacement inside the transaction.
    Shared := IsShared(Db);
    Snapshot := ReadCustomFieldHistory(Db, CardId, Original);
    try
      if (Expected = nil) or (Snapshot.AsJSON <> Expected.AsJSON) then Exit(-2);
    finally Snapshot.Free; end;
    if Shared then
    begin
      if not CollectionTable(Db, 'cards', RawName, TableName) then Exit;
      Original := 'SELECT 1 FROM ' + TableName + ' WHERE ' + DocField('_id') + '=' + Q(CardId) +
        ' AND ' + DocField('boardId') + '=' + Q(BoardId) + ' AND json(_ferretdb_sjson)=' + Q(Original);
    end
    else
    begin
      if Paths <> nil then Exit;
      Original := 'SELECT 1 FROM cards WHERE id=' + Q(CardId) + ' AND boardId=' + Q(BoardId) +
        ' AND deletedAt IS NULL AND (' + NativeCustomFieldHistorySql(CardId) + ')=' + Q(Original);
    end;
    Policy := TFieldPolicy.Create(Db, UserId, BoardId, CardId);
    Current := Db.Query('SELECT customFieldId FROM card_custom_field_values WHERE cardId=' + Q(CardId) + ';');
    Sql := ''; Dates := 0;
    Verify:='SELECT CASE WHEN (SELECT count(*) FROM card_custom_field_values WHERE cardId='+Q(CardId)+
      ')='+IntToStr(Values.Count)+' THEN 1 ELSE json(''Field count changed'') END; ';
    for Row in Current do
    begin
      if not Policy.Allowed(Row[0], True) then Exit(-1);
      Guards := Guards + Policy.Guard(Row[0]);
    end;
    for I := 0 to Values.Count - 1 do
    begin
      if not (Values.Items[I] is TJSONObject) then Exit;
      Entry := TJSONObject(Values.Items[I]);
      if (Entry.Count > 2) or ((Entry.Count = 2) and (Entry.Find('value') = nil)) then Exit;
      Id := Str(Entry, '_id');
      if (Id = '') or (Pos(#0, Id) > 0) or (Ids.IndexOf(Id) >= 0) then Exit;
      Ids.Add(Id);
      if not Policy.Allowed(Id, True) then Exit(-1);
      Guards := Guards + Policy.Guard(Id);
      Def := Db.Query('SELECT type FROM custom_fields WHERE id=' + Q(Id) + ';');
      if Length(Def) <> 1 then Exit;
      Kind := Def[0][0];
      Guards:=Guards+'SELECT CASE WHEN EXISTS(SELECT 1 FROM custom_fields WHERE id='+Q(Id)+
        ' AND type='+Q(Kind)+') THEN 1 ELSE json(''Field type changed'') END; ';
      Value := Entry.Find('value');
      ExpectedPath := '["' + IntToStr(I) + '","value"]';
      IsDate := False;
      if Paths <> nil then
        for J := 0 to Paths.Count - 1 do
          if (Paths.Items[J].JSONType = jtString) and (Paths.Items[J].AsString = ExpectedPath) then IsDate := True;
      if not Shared then
      begin
        if (Value = nil) or (Value.JSONType = jtNull) then Literal := 'NULL'
        else if (Value.JSONType = jtString) and (Pos(#0, Value.AsString) = 0) then Literal := Q(Value.AsString)
        else Exit;
      end
      else if IsDate then
      begin
        Inc(Dates);
        if (Kind <> 'date') or (Value = nil) or (Value.JSONType <> jtNumber) or not CardDateSql(Value, Literal) then Exit;
      end
      else if (Value = nil) or (Value.JSONType = jtNull) then Literal := 'NULL'
      else if Kind = 'date' then Exit
      else if (Value.JSONType = jtBoolean) and (Kind = 'checkbox') then Literal := IfThen(Value.AsBoolean, '1', '0')
      else if (Value.JSONType = jtNumber) and (Kind = 'number') then Literal := Value.AsJSON
      else if Value.JSONType = jtString then
      begin
        if Pos(#0, Value.AsString) > 0 then Exit;
        Literal := Q(Value.AsString);
      end
      else if (Value is TJSONArray) and ((Kind = 'dropdownMultiSelect') or (Kind = 'stringtemplate')) then Literal := Q(Value.AsJSON)
      else Exit;
      Sql := Sql + 'INSERT INTO card_custom_field_values(cardId,customFieldId,value) VALUES(' +
        Q(CardId) + ',' + Q(Id) + ',' + Literal + '); ';
      Verify:=Verify+'SELECT CASE WHEN EXISTS(SELECT 1 FROM card_custom_field_values WHERE cardId='+Q(CardId)+
        ' AND customFieldId='+Q(Id);
      if not Shared then Verify:=Verify+' AND value IS '+Literal;
      Verify:=Verify+') THEN 1 ELSE json(''Field replacement failed'') END; ';
    end;
    if (Paths <> nil) and (Dates <> Paths.Count) then Exit;
    Sql:=Guards+'DELETE FROM card_custom_field_values WHERE cardId='+Q(CardId)+'; '+Sql;
    if not CommitFieldReplay(Db,UserId,BoardId,'card',CardId,'customFields',RestoreId,
      'EXISTS('+Original+')',Sql,StackSql,Guards+Verify,Expected,Content) then Exit(-2);
    Result := 1;
  finally Policy.Free; Ids.Free; end;
end;

function ReplayCardPosition(Db:TWLDb; const UserId:string; Row:TJSONObject; Put, Expect:TJSONData; out Error:string;const StackSql:string=''):Boolean;
var BoardId, TargetBoard, RowBoard, CardId, ListId, LaneId, PutSort, ExpectedSort, Reason, Scope, Destination, Stamp, Permission, TargetPermission, Guard, Mutation, Verify, SourceList:string; Code:Integer;
  function SortLiteral(Content:TJSONObject):string;
  var V:TJSONData;
  begin
    Result:='';
    V:=Content.Find('sort');
    if V=nil then Exit;
    if V.JSONType=jtNull then Exit('NULL');
    if (V.JSONType=jtNumber) and not IsNan(V.AsFloat) and not IsInfinite(V.AsFloat) then
      Result:=CanonicalHistoryValue(V);
  end;
begin
  Result:=False; Error:='';
  if not (Put is TJSONObject) or not (Expect is TJSONObject) then Exit;
  RowBoard:=Str(Row,'boardId'); CardId:=Str(Row,'entityId');
  BoardId:=Str(TJSONObject(Expect),'boardId');
  TargetBoard:=Str(TJSONObject(Put),'boardId');
  if (BoardId='') or (TargetBoard='') or (Pos(#0,BoardId+TargetBoard+CardId)>0) or
    ((BoardId<>RowBoard) and (TargetBoard<>RowBoard)) then Exit;
  ListId:=Str(TJSONObject(Put),'listId'); LaneId:=Str(TJSONObject(Put),'swimlaneId');
  Reason:=Str(TJSONObject(Put),'lastMoveReason');
  if (ListId='') or (LaneId='') or (Pos(#0,ListId+LaneId+Reason)>0) then Exit;
  PutSort:=SortLiteral(TJSONObject(Put)); ExpectedSort:=SortLiteral(TJSONObject(Expect));
  if (PutSort='') or (ExpectedSort='') then Exit;
  Scope:='id='+Q(CardId)+' AND boardId='+Q(BoardId)+' AND deletedAt IS NULL'+
    IfThen(TJSONObject(Put).Get('archiveRestore',False) and TJSONObject(Expect).Get('archiveRestore',False),'',' AND archived=0')+
    ' AND listId='+Q(Str(TJSONObject(Expect),'listId'))+' AND swimlaneId='+Q(Str(TJSONObject(Expect),'swimlaneId'))+
    ' AND sort IS '+ExpectedSort+' AND COALESCE(json_extract(extra_json,''$.lastMoveReason''),'''')='+
    Q(Str(TJSONObject(Expect),'lastMoveReason'));
  if (Str(Row,'cardId')<>'') and (Str(Row,'cardId')<>CardId) then
  begin Error:='not-authorized'; Exit; end;
  SourceList:=Str(TJSONObject(Expect),'listId');
  if BoardId<>TargetBoard then
  begin
    if not ListChange(Db,UserId,BoardId,SourceList,'',wlsec.WriteBoard,Permission) or
      not ListChange(Db,UserId,TargetBoard,ListId,'',wlsec.WriteBoard,TargetPermission) then
    begin Error:='not-authorized'; Exit; end;
    Permission:='('+Permission+') AND ('+TargetPermission+')';
    Mutation:='';
    Code:=MoveCardToAnotherBoard(Db,UserId,BoardId,CardId,TargetBoard,LaneId,ListId,Reason,Error,
      '',PutSort,@Mutation);
    if (Code<>200) or (Mutation='') then
    begin
      if Code=403 then Error:='not-authorized' else Error:='history-conflict';
      Exit;
    end;
    Reason:=Trim(Reason);
  end
  else
  begin
    if not ListChange(Db,UserId,BoardId,SourceList,ListId,wlsec.MoveCard,Permission) then
    begin Error:='not-authorized'; Exit; end;
    Stamp:=Q(NowIso);
    Mutation:='UPDATE cards SET listId='+Q(ListId)+',swimlaneId='+Q(LaneId)+
      ',sort='+PutSort+',extra_json=json_set(extra_json,''$.lastMoveReason'','+Q(Reason)+
      IfThen(ListId<>SourceList,',''$.listEnteredAt'','+Stamp,'')+'),modifiedAt='+Stamp+
      ' WHERE '+Scope+'; UPDATE attachments SET listId='+Q(ListId)+',swimlaneId='+Q(LaneId)+
      ' WHERE cardId='+Q(CardId)+' AND boardId='+Q(BoardId)+'; ';
  end;
  Destination:='('+Permission+') AND EXISTS(SELECT 1 FROM lists WHERE id='+Q(ListId)+' AND boardId='+Q(TargetBoard)+
    ' AND archived=0 AND deletedAt IS NULL AND COALESCE(swimlaneId,'''') IN ('''','+Q(LaneId)+
    ')) AND EXISTS(SELECT 1 FROM swimlanes WHERE id='+Q(LaneId)+' AND boardId='+Q(TargetBoard)+' AND archived=0)';
  Guard:=Destination+' AND EXISTS(SELECT 1 FROM cards WHERE '+Scope+')'+
    ' AND NOT EXISTS(SELECT 1 FROM attachments WHERE cardId='+Q(CardId)+' AND boardId IS NOT '+Q(BoardId)+')';
  Verify:='SELECT CASE WHEN '+Destination+' AND EXISTS(SELECT 1 FROM cards WHERE id='+Q(CardId)+
    ' AND boardId='+Q(TargetBoard)+' AND deletedAt IS NULL AND listId='+Q(ListId)+
    ' AND swimlaneId='+Q(LaneId)+' AND sort IS '+PutSort+
    ' AND COALESCE(json_extract(extra_json,''$.lastMoveReason''),'''')='+Q(Reason)+
    ') AND NOT EXISTS(SELECT 1 FROM attachments WHERE cardId='+Q(CardId)+' AND (boardId IS NOT '+Q(TargetBoard)+
    ' OR listId IS NOT '+Q(ListId)+' OR swimlaneId IS NOT '+Q(LaneId)+
    ')) THEN 1 ELSE json(''Card destination changed'') END; ';
  if StackSql<>'' then
    Result:=CommitFieldReplay(Db,UserId,TargetBoard,'card',CardId,'position','',
      Guard,Mutation,StackSql,Verify,Expect,Put)
  else if Str(Row,'_id')<>'' then
    Result:=RecordHistoryRow(Db,UserId,TargetBoard,'card',CardId,'position','restored',
      Expect,Put,Str(Row,'_id'),UserId,CardId,Guard,Mutation,ListId,LaneId,True,'',Verify);
  if not Result then Error:='history-conflict';
end;

function HistoryArchiveLiteral(Content:TJSONData; out Literal:string):Boolean;
var Value:TJSONData;
begin
  Result:=False;
  if not (Content is TJSONObject) or (Str(TJSONObject(Content),'field')<>'archived') then Exit;
  Value:=TJSONObject(Content).Find('value');
  if (Value=nil) or (Value.JSONType<>jtBoolean) then Exit;
  Literal:=IntToStr(Ord(Value.AsBoolean));
  Result:=True;
end;

function ArchiveHistoryAssignment(const Literal,Stamp:string):string;
begin
  Result:='archived='+Literal+',archivedAt=NULL';
  if Literal='1' then Result:='archived=1,archivedAt=COALESCE(archivedAt,'+Stamp+')';
end;

function RestoreCardIdSet(Db:TWLDb;const UserId,BoardId,CardId,RowId,CardScope,Field,Group:string;
  Content:TJSONObject; Expected:TJSONArray = nil;const StackSql:string=''):Integer; forward;

function RestoreCardDependencies(Db:TWLDb;const UserId,BoardId,CardId,RowId:string;
  Content:TJSONObject;Expected:TJSONObject=nil;const StackSql:string=''):Integer; forward;

// A missing side means no image only for an addition or removal.
function HistoryImageValue(Row:TJSONObject; const Side,Field:string; out Text:string):Boolean;
var Content,Value:TJSONData;
begin
  Text:='';
  Content:=Row.Find(Side);
  if (Content=nil) or (Content is TJSONNull) then
    Exit(((Side='previousContent') and (Str(Row,'changeType')='added')) or
      ((Side='newContent') and (Str(Row,'changeType')='removed')));
  if not (Content is TJSONObject) or (Str(TJSONObject(Content),'field')<>Field) then Exit(False);
  Value:=TJSONObject(Content).Find('value');
  if not (Value is TJSONString) or (Pos(#0,Value.AsString)>0) then Exit(False);
  Text:=Value.AsString;
  Result:=True;
end;

function HistoryImageChange(Row:TJSONObject; const Direction,Field:string; out Target,Expected:string):Boolean;
begin
  Expected:='';
  if Direction='undo' then
    Exit(HistoryImageValue(Row,'previousContent',Field,Target) and
      HistoryImageValue(Row,'newContent',Field,Expected));
  if not HistoryImageValue(Row,'newContent',Field,Target) then Exit(False);
  if Direction='restore' then Exit(Row.Find('newContent') is TJSONObject);
  Result:=HistoryImageValue(Row,'previousContent',Field,Expected);
end;

function ReplayCardCover(Db:TWLDb; const UserId,Direction:string; Row:TJSONObject;const StackSql:string=''):Integer;
var Target:TJSONData; Expected:string; BoardId,CardId,Cover,Current,Scope,Guard,Error,Grant,Verify,RestoreId,Live:string;
  Tenant:TWLTenant; Rows:TWLRows; Before:TJSONObject;
begin
  BoardId:=Str(Row,'boardId'); CardId:=Str(Row,'entityId');
  if (CardId='') or (BoardId='') or (Pos(#0,CardId+BoardId)>0) then Exit(0);
  if (AttachmentWriteAllowed(Db,UserId,BoardId,CardId,'history:cover')<>200) or
    not ChecklistListAllowsWrite(Db,nil,UserId,BoardId,CardId,'history:cover') then Exit(-1);
  if not CardReplayGrant(Db,UserId,BoardId,CardId,Grant) then Exit(-1);
  Target:=Row.Find('newContent');
  if not HistoryImageChange(Row,Direction,'coverId',Cover,Expected) then Exit(0);
  Scope:='id='+Q(CardId)+' AND boardId='+Q(BoardId)+' AND deletedAt IS NULL AND archived=0';
  Rows:=Db.Query('SELECT COALESCE(coverId,'''') FROM cards WHERE '+Scope+';');
  if Length(Rows)<>1 then Exit(0);
  Current:=Rows[0][0];
  if (Direction<>'restore') and (Expected<>Current) then Exit(-2);
  if Current=Cover then Exit(0);
  Live:='';
  if Cover<>'' then
  begin
    Tenant:=Default(TWLTenant); Tenant.Db:=Db;
    if ViewImageAttachment(Tenant,BoardId,CardId,Cover,Error)<>200 then Exit(0);
    Live:=' AND EXISTS(SELECT 1 FROM attachments WHERE id='+Q(Cover)+' AND cardId='+Q(CardId)+
      ' AND boardId='+Q(BoardId)+' AND '+LiveAttachmentSQL(Db)+')';
  end;
  Guard:='EXISTS(SELECT 1 FROM cards WHERE '+Scope+' AND COALESCE(coverId,'''')='+Q(Current)+')'+Live;
  Verify:=Grant+'SELECT CASE WHEN EXISTS(SELECT 1 FROM cards WHERE '+Scope+
    ' AND COALESCE(coverId,'''')='+Q(Cover)+')'+Live+' THEN 1 ELSE json(''Cover changed'') END; ';
  RestoreId:='';
  if Direction='restore' then RestoreId:=Str(Row,'_id');
  Before:=TJSONObject.Create(['field','coverId','value',Current]);
  try
    if not CommitFieldReplay(Db,UserId,BoardId,'card',CardId,'attachments',RestoreId,Guard,
      Grant+'UPDATE cards SET coverId='+Q(Cover)+' WHERE '+Scope+'; ',StackSql,Verify,Before,Target) then Exit(-2);
  finally Before.Free;end;
  Result:=1;
end;

function ReplayVotingField(Db:TWLDb;const UserId,Direction,Field:string;Row:TJSONObject;const StackSql:string=''):Integer;
var BoardId,CardId,Scope,Key,Path,BeforeSql,AfterSql,Expected,Expression,Grant,Verify,RestoreId:string; Deadline:Boolean; Before,After:TJSONData; Saved,Next:TJSONObject; Current,PreviousEstimate,NewEstimate:TJSONData; Rows:TWLRows; DisplacedMillis:Int64;

  function ReadValue(const Side,PropertyName:string):TJSONData;
  var Snapshot,Value:TJSONData;
  begin
    Result:=nil;
    Snapshot:=Row.Find(Side);
    if not (Snapshot is TJSONObject) or (Str(TJSONObject(Snapshot),'field')<>Field) then Exit;
    Value:=TJSONObject(Snapshot).Find('value');
    if Deadline then
    begin
      if (Value is TJSONNull) or TJSONObject(Snapshot).Get('isDate',False) then Result:=Value;
      Exit;
    end;
    if Value is TJSONObject then Result:=TJSONObject(Value).Find(PropertyName);
  end;

  function Literal(Value:TJSONData; out Sql:string):Boolean;
  var Millis:Int64;
  begin
    Result:=False;
    if Value=nil then Exit;
    if Deadline then
    begin
      if Value is TJSONNull then Sql:='NULL'
      else
      begin
        if not VotingDeadlineMillis(Value,Millis) or
          (Millis < -62135596800000) or (Millis > 253402300799999) then Exit;
        Sql:=Q(DateToISO8601(UnixToDateTime(Millis div 1000,True)+(Millis mod 1000)/MSecsPerDay,True));
      end;
    end
    else if Key='question' then
    begin
      if Value is TJSONNull then Sql:='NULL'
      else if (Field='poker') and (Value is TJSONBoolean) then Sql:='json('+Q(Value.AsJSON)+')'
      else
      begin
        if not (Value is TJSONString) or (Pos(#0,Value.AsString)>0) then Exit;
        Sql:=Q(Value.AsString);
      end;
    end
    else
    begin
      if Value is TJSONNull then Sql:='NULL'
      else
      begin
        if (Value.JSONType<>jtNumber) or IsNan(Value.AsFloat) or IsInfinite(Value.AsFloat) then Exit;
        Sql:=CanonicalHistoryValue(Value);
      end;
    end;
    Result:=True;
  end;

  function Matches(Value:TJSONData;const Sql:string):string;
  var DeadlineValue:string;Millis:Int64;
  begin
    Result:='json_extract(extra_json,'+Path+')='+Sql;
    if Deadline and not (Value is TJSONNull) then
    begin
      DeadlineValue:='json_extract(extra_json,'+Path+')';
      Result:='CASE json_type(extra_json,'+Path+') '+
        'WHEN ''integer'' THEN '+DeadlineValue+' WHEN ''real'' THEN '+DeadlineValue+
        ' WHEN ''object'' THEN COALESCE(CAST(json_extract('+DeadlineValue+
          ',''$."$date"."$numberLong"'') AS INTEGER),'+
          'CASE json_type('+DeadlineValue+',''$."$date"'') '+
            'WHEN ''integer'' THEN json_extract('+DeadlineValue+',''$."$date"'') '+
            'WHEN ''real'' THEN json_extract('+DeadlineValue+',''$."$date"'') '+
            'ELSE ROUND((julianday(json_extract('+DeadlineValue+',''$."$date"''))-2440587.5)*86400000) END) '+
        'ELSE ROUND((julianday('+DeadlineValue+')-2440587.5)*86400000) END';
      if VotingDeadlineMillis(Value,Millis) then Result:=Result+'='+IntToStr(Millis)
      else Exit('0');
    end;
    if Value is TJSONBoolean then
      Result:='json_type(extra_json,'+Path+')='+Q(Value.AsJSON);
    if Value is TJSONNull then Result:='json_extract(extra_json,'+Path+') IS NULL';
  end;

begin
  BoardId:=Str(Row,'boardId');CardId:=Str(Row,'entityId');
  if (CardId='') or (BoardId='') or (Pos(#0,CardId+BoardId)>0) then Exit(0);
  if (AttachmentWriteAllowed(Db,UserId,BoardId,CardId,'history:voting-field')<>200) or
    not ChecklistListAllowsWrite(Db,nil,UserId,BoardId,CardId,'history:voting-field') then Exit(-1);
  if not CardReplayGrant(Db,UserId,BoardId,CardId,Grant) then Exit(-1);
  Deadline:=MatchStr(Field,['vote.end','poker.end']);
  if Deadline then Key:='end'
  else if Field='vote' then Key:='question'
  else if Field='poker' then
  begin
    Key:='estimation';
    PreviousEstimate:=ReadValue('previousContent','estimation');
    NewEstimate:=ReadValue('newContent','estimation');
    if (((PreviousEstimate=nil) and (NewEstimate=nil)) or
      ((PreviousEstimate<>nil) and (NewEstimate<>nil) and
       (PreviousEstimate.JSONType=jtNumber) and (NewEstimate.JSONType=jtNumber) and
       (PreviousEstimate.AsFloat=NewEstimate.AsFloat))) and
      (ReadValue('previousContent','question')<>nil) and
      (ReadValue('newContent','question')<>nil) then Key:='question';
  end
  else Exit(0);
  if Deadline then Path:=Q('$.'+Field) else Path:=Q('$.'+Field+'.'+Key);
  if Direction='undo' then begin Before:=ReadValue('newContent',Key);After:=ReadValue('previousContent',Key);end
  else begin Before:=ReadValue('previousContent',Key);After:=ReadValue('newContent',Key);end;
  Scope:='id='+Q(CardId)+' AND boardId='+Q(BoardId)+' AND archived=0 AND deletedAt IS NULL';
  Current:=nil;
  try
    if Direction='restore' then
    begin
      Rows:=Db.Query('SELECT COALESCE(extra_json -> '+Path+',''null'') FROM cards WHERE '+Scope+';');
      if (Length(Rows)<>1) or (Rows[0][0]='') then Exit(0);
      Current:=GetJSON(Rows[0][0]);
      Before:=Current;
    end;
    if not Literal(Before,BeforeSql) or not Literal(After,AfterSql) or (BeforeSql=AfterSql) then Exit(0);
    Expected:=Matches(Before,BeforeSql);
    if Deadline and (Direction='restore') then
      Expected:='COALESCE(extra_json -> '+Path+',''null'')='+Q(Rows[0][0]);
    if After is TJSONNull then Expression:='json_remove(extra_json,'+Path+')'
    else Expression:='json_set(extra_json,'+Path+','+AfterSql+')';
    Saved:=nil;Next:=nil;RestoreId:='';
    if Direction='restore' then
    begin
      RestoreId:=Str(Row,'_id');
      if Deadline then
      begin
        Saved:=TJSONObject.Create(['field',Field,'value',Before.Clone]);
        if VotingDeadlineMillis(Before,DisplacedMillis) then
        begin
          Saved.Delete('value');
          Saved.Add('value',DisplacedMillis);
          Saved.Add('isDate',True);
        end;
        Next:=TJSONObject.Create(['field',Field,'value',After.Clone]);
        if After is TJSONNumber then Next.Add('isDate',True);
      end
      else
      begin
      Saved:=TJSONObject.Create(['field',Field,'value',TJSONObject.Create([Key,Before.Clone])]);
      Next:=TJSONObject.Create(['field',Field,'value',TJSONObject.Create([Key,After.Clone])]);
      end;
    end;
    try
      Verify:=Grant+'SELECT CASE WHEN EXISTS(SELECT 1 FROM cards WHERE '+Scope+' AND '+Matches(After,AfterSql)+
        ') THEN 1 ELSE json(''Voting field changed'') END; ';
      if not CommitFieldReplay(Db,UserId,BoardId,'card',CardId,'customFields',RestoreId,
        'EXISTS(SELECT 1 FROM cards WHERE '+Scope+' AND '+Expected+')',
        Grant+'UPDATE cards SET extra_json='+Expression+' WHERE '+Scope+'; ',StackSql,Verify,Saved,Next) then Exit(-2);
    finally Saved.Free;Next.Free;end;
    Result:=1;
  finally Current.Free;end;
end;

// Update the same card version that supplied the before image. Check the
// stored value and current list access again after the history write.
function CommitCardField(Db:TWLDb;const UserId,BoardId,CardId,Group,RestoreId,Scope,
  Grant,Expected,Assignment,Target,StackSql:string;Before,After:TJSONData):Boolean;
var Guard,Mutation,Verify:string;
begin
  Guard:='EXISTS(SELECT 1 FROM cards WHERE '+Scope+' AND '+Expected+')';
  Mutation:=Grant+'UPDATE cards SET '+Assignment+',modifiedAt='+Q(NowIso)+' WHERE '+Scope+'; ';
  Verify:=Grant+'SELECT CASE WHEN EXISTS(SELECT 1 FROM cards WHERE '+Scope+' AND '+Target+
    ') THEN 1 ELSE json(''Card field changed'') END; ';
  Result:=CommitFieldReplay(Db,UserId,BoardId,'card',CardId,Group,RestoreId,Guard,Mutation,StackSql,Verify,Before,After);
end;

function ApplyCardHistory(Db: TWLDb; const UserId: string; Row: TJSONObject; const Direction, StackSql: string; out Error: string): Boolean;
var Prev, Next, Put, Expect, ExpectedIds: TJSONData; Field, CardId, PutSql, ExpectSql, Scope, CurrentField, BoardId, RoleSetting,Assignment: string; ReplayCode:Integer;
  ExpectedText, TargetText, Grant: string;
  EmptyList: TJSONObject;
  function SnapshotText(Content: TJSONData; out Text: string): Boolean;
  var V: TJSONData;
  begin
    Text := '';
    Result := False;
    if (Content = nil) or (Content.JSONType = jtNull) then
      Exit((Field <> 'title') and (((Content = Prev) and (Str(Row, 'changeType') = 'added')) or
        ((Content = Next) and (Str(Row, 'changeType') = 'removed'))));
    if not (Content is TJSONObject) or (Str(TJSONObject(Content), 'field') <> Field) then Exit;
    V := TJSONObject(Content).Find('value');
    if V = nil then Exit;
    if (Field <> 'title') and (V.JSONType = jtNull) then Exit(True);
    if V.JSONType <> jtString then Exit;
    Text := V.AsString;
    Result := Pos(#0, Text) = 0;
  end;
begin
  Result := False; Error := '';
  CardId:=Str(Row,'entityId');
  BoardId:=Str(Row,'boardId');
  if (Str(Row,'cardId')<>'') and (Str(Row,'cardId')<>CardId) then
  begin Error:='not-authorized';Exit;end;
  Prev := Row.Find('previousContent'); Next := Row.Find('newContent');
  if Direction = 'undo' then begin Put := Prev; Expect := Next; end else begin Put := Next; Expect := Prev; end;
  if Str(Row, 'group') = 'position' then Exit(ReplayCardPosition(Db, UserId, Row, Put, Expect, Error, StackSql));
  if Put is TJSONObject then Field := Str(TJSONObject(Put), 'field')
  else if Expect is TJSONObject then Field := Str(TJSONObject(Expect), 'field')
  else Field := '';
  if MatchStr(Field,['vote','poker','vote.end','poker.end']) and (Str(Row,'group')='customFields') then
  begin
    case ReplayVotingField(Db,UserId,Direction,Field,Row,StackSql) of
      1: Exit(True);
      -1: Error:='not-authorized';
      -2: Error:='history-conflict';
    end;
    Exit(False);
  end;
  if (Field='coverId') and (Str(Row,'group')='attachments') then
  begin
    case ReplayCardCover(Db,UserId,Direction,Row,StackSql) of
      1: Exit(True);
      -1: Error:='not-authorized';
      -2: Error:='history-conflict';
    end;
    Exit(False);
  end;
  RoleSetting := '';
  if (Field = 'requesters') and (Str(Row, 'group') = 'members') then RoleSetting := 'allowsRequestedBy'
  else if (Field = 'assigners') and (Str(Row, 'group') = 'assignees') then RoleSetting := 'allowsAssignedBy';
  if ((Field = 'customFields') and (Str(Row, 'group') = 'customFields')) or
    ((Field = 'cardDependencies') and (Str(Row, 'group') = 'dependencies')) or
    ((Field = 'labelIds') and (Str(Row, 'group') = 'labels')) or
    ((Field = Str(Row, 'group')) and ((Field = 'members') or (Field = 'assignees'))) or (RoleSetting <> '') then
  begin
    EmptyList := nil;
    try
      if (((Prev=nil) or (Prev is TJSONNull)) and (Str(Row,'changeType')='added')) or
        (((Next=nil) or (Next is TJSONNull)) and (Str(Row,'changeType')='removed')) then
      begin
        EmptyList := TJSONObject.Create(['field',Field,'value',TJSONArray.Create]);
        if (Put=nil) or (Put is TJSONNull) then Put := EmptyList
        else Expect := EmptyList;
      end;
      if not (Put is TJSONObject) or not (Expect is TJSONObject) or
        (Str(TJSONObject(Expect), 'field') <> Field) then Exit;
      ExpectedIds := TJSONObject(Expect).Find('value');
      if not (ExpectedIds is TJSONArray) then Exit;
      if Field = 'customFields' then
      begin
        case RestoreCustomFieldSnapshot(Db, UserId, BoardId, CardId, Put, Expect, StackSql, '') of
          1: Exit(True);
          -1: Error := 'not-authorized';
          -2: Error := 'history-conflict';
        end;
        Exit(False);
      end;
      if Field = 'cardDependencies' then
      begin
        if not BoardCanWrite(Db, UserId, BoardId) then
        begin Error := 'not-authorized'; Exit; end;
        ReplayCode := RestoreCardDependencies(Db, UserId, BoardId, CardId, Str(Row, '_id'),
          TJSONObject(Put), TJSONObject(Expect), StackSql);
      end
      else
      begin
        if (RoleSetting <> '') and
          (not BoardCanEditCardText(Db, UserId, BoardId) or not BoardAllows(Db, BoardId, RoleSetting)) then
        begin Error := 'not-authorized'; Exit; end;
        Scope := 'id=' + Q(CardId) + ' AND boardId=' + Q(BoardId) + ' AND deletedAt IS NULL';
        ReplayCode := RestoreCardIdSet(Db, UserId, BoardId, CardId, Str(Row, '_id'),
          Scope, Field, Str(Row, 'group'), TJSONObject(Put), TJSONArray(ExpectedIds), StackSql);
      end;
      Result:=ReplayCode=1;
      if ReplayCode=-1 then Error:='not-authorized'
      else if not Result then Error:='history-conflict';
    finally
      EmptyList.Free;
    end;
    Exit;
  end;
  if not CardReplayGrant(Db,UserId,BoardId,CardId,Grant) then
  begin Error:='not-authorized';Exit;end;
  Scope:='id='+Q(CardId)+' AND boardId='+Q(BoardId)+' AND deletedAt IS NULL';
  if (Field='archived') and (Str(Row,'group')='lifecycle') then
  begin
    if not HistoryArchiveLiteral(Put,PutSql) or not HistoryArchiveLiteral(Expect,ExpectSql) then Exit;
    CurrentField:='COALESCE(archived,0)';
    Assignment:=ArchiveHistoryAssignment(PutSql,Q(NowIso));
  end
  else if CardHistoryDateField(Field) or (Field='showListOnMinicard') then
  begin
    if (Str(Row, 'group') <> IfThen(Field='showListOnMinicard','title','dates')) or not HistoryDateLiteral(Put, Field, PutSql,
      ((Direction = 'undo') and (Str(Row, 'changeType') = 'added')) or
      ((Direction = 'redo') and (Str(Row, 'changeType') = 'removed'))) or
      not HistoryDateLiteral(Expect, Field, ExpectSql,
      ((Direction = 'undo') and (Str(Row, 'changeType') = 'removed')) or
      ((Direction = 'redo') and (Str(Row, 'changeType') = 'added'))) then Exit;
    CurrentField:=Field;
    if Field='recurrenceInterval' then CurrentField:=HistoryRecurrenceSql;
    if MatchStr(Field,['dueComplete','isOvertime','showListOnMinicard']) then CurrentField:='COALESCE('+Field+',0)';
    if Field='recurrenceInterval' then
      Assignment:='extra_json=json_set(extra_json,''$.recurrenceInterval'','+PutSql+')'
    else Assignment:=Field+'='+PutSql;
  end
  else
  begin
    if not MatchStr(Field,['title','color','description']) or
      (Str(Row,'group')<>IfThen(Field='description','description','title')) then Exit;
    if not SnapshotText(Put,TargetText) or not SnapshotText(Expect,ExpectedText) then Exit;
    CurrentField:='COALESCE('+Field+','''')';
    PutSql:=Q(TargetText);ExpectSql:=Q(ExpectedText);
    Assignment:=Field+'='+PutSql;
  end;
  Result:=CommitCardField(Db,UserId,BoardId,CardId,Str(Row,'group'),'',Scope,Grant,
    CurrentField+' IS '+ExpectSql,Assignment,CurrentField+' IS '+PutSql,StackSql,nil,nil);
  if not Result then Error:='history-conflict';
end;

function ApplyContainerTextHistory(Db: TWLDb; const UserId: string; Row: TJSONObject; const Direction: string; out Error: string; const StackSql:string=''): Boolean;
var Prior, Next, Put, Expect: TJSONData; BoardId, Scope, Guard, Title, Entity, TableName, Field, ColumnValue, Literal, ExpectedText, Permission, Mutation, Verify, RestoreId: string; Policy:TFieldPolicy;
  Current: TWLRows; Before, After: TJSONObject;
  function SnapshotText(Content: TJSONData; out Text: string): Boolean;
  var Value: TJSONData;
  begin
    Result := False;
    Text := '';
    if not (Content is TJSONObject) or (Str(TJSONObject(Content), 'field') <> Field) then Exit;
    Value := TJSONObject(Content).Find('value');
    if Value = nil then Exit;
    if (Field = 'color') and (Value.JSONType = jtNull) then Exit(True);
    if Value.JSONType <> jtString then Exit;
    Text := Value.AsString;
    Result := Pos(#0, Text) = 0;
  end;
begin
  Result := False; Error := '';
  Entity := Str(Row, 'entityType');
  case Entity of
    'list': TableName := 'lists';
    'swimlane': TableName := 'swimlanes';
  else Exit;
  end;
  BoardId := Str(Row, 'boardId');
  if Entity='list' then
  begin
    if not WholeListChange(Db,UserId,BoardId,Str(Row,'entityId'),wlsec.WriteBoard,Permission) then
    begin Error:='not-authorized';Exit;end;
  end else
  begin
    Policy:=TFieldPolicy.Create(Db,UserId,BoardId,'');
    try Permission:=Policy.ScopeBoardExpression(True);finally Policy.Free;end;
    if Length(Db.Query('SELECT 1 WHERE '+Permission+';'))<>1 then
    begin Error:='not-authorized';Exit;end;
  end;
  Prior := Row.Find('previousContent'); Next := Row.Find('newContent');
  if Direction = 'undo' then begin Put := Prior; Expect := Next; end
  else begin Put := Next; Expect := Prior; end;
  if not (Put is TJSONObject) then Exit;
  Field := Str(TJSONObject(Put), 'field');
  if (Field <> 'title') and (Field <> 'color') then Exit;
  if not SnapshotText(Put, Title) then Exit;
  Scope := 'id=' + Q(Str(Row, 'entityId')) + ' AND boardId=' + Q(BoardId);
  if Entity = 'list' then Scope := Scope + ' AND deletedAt IS NULL';
  ColumnValue := Field;
  Literal := Q(Title);
  if Field = 'color' then
  begin
    ColumnValue := 'COALESCE(color,'''')';
    if Title = '' then Literal := 'NULL';
  end;
  Current := Db.Query('SELECT ' + ColumnValue + ' FROM ' + TableName + ' WHERE ' + Scope + ';');
  if Length(Current) <> 1 then Exit;
  Guard := Scope + ' AND ' + ColumnValue + '=' + Q(Current[0][0]);
  if Direction <> 'restore' then
  begin
    if not SnapshotText(Expect, ExpectedText) then Exit;
    if Current[0][0] <> ExpectedText then begin Error := 'history-conflict'; Exit; end;
  end;
  Mutation:='UPDATE '+TableName+' SET '+Field+'='+Literal+',modifiedAt='+Q(NowIso)+' WHERE '+Guard+'; ';
  Guard:='('+Permission+') AND EXISTS(SELECT 1 FROM '+TableName+' WHERE '+Guard+')';
  Verify:='SELECT CASE WHEN ('+Permission+') AND EXISTS(SELECT 1 FROM '+TableName+' WHERE '+Scope+
    ' AND '+ColumnValue+'='+Q(Title)+') THEN 1 ELSE json(''Container replay failed'') END; ';
  Before:=nil;After:=nil;RestoreId:='';
  try
    if Direction='restore' then
    begin
      RestoreId:=Str(Row,'_id');
      Before:=TJSONObject.Create(['field',Field,'value',Current[0][0]]);
      After:=TJSONObject.Create(['field',Field,'value',Title]);
    end;
    Result:=CommitFieldReplay(Db,UserId,BoardId,Entity,Str(Row,'entityId'),'title',RestoreId,
      Guard,Mutation,StackSql,Verify,Before,After);
    if not Result then Error:='history-conflict';
  finally Before.Free;After.Free;end;
end;

function ApplyListWipHistory(Db: TWLDb; const UserId: string; Row: TJSONObject; const Direction: string; out Error: string; const StackSql:string=''): Boolean;
var Prior, Next, Put, Expect: TJSONData; BoardId, ListId, Scope, Guard, Sets, Expected, Current, Permission, ChangeType, Mutation, Verify, RestoreId: string;
  Policy: TFieldPolicy; Rows: TWLRows; Before, After: TJSONObject;
  function Snapshot(const Values: string): TJSONObject;
  var Parts: TJSONArray;
  begin
    Parts := TJSONArray(GetJSON('[' + Values + ']'));
    try
      Result := TJSONObject.Create(['field', 'wipLimit', 'value', TJSONObject.Create([
        'value', Parts.Items[0].Clone, 'enabled', Parts.Integers[1] = 1, 'soft', Parts.Integers[2] = 1])]);
    finally Parts.Free; end;
  end;
  function WipValues(Content: TJSONData; out Sql: string; AllowAbsent: Boolean): Boolean;
  var Limit, Number, Enabled, Soft: TJSONData; CountSql: string;
  begin
    Result := False;
    if AllowAbsent and ((Content = nil) or (Content is TJSONNull)) then
    begin Sql := '1,0,0'; Exit(True); end;
    if not (Content is TJSONObject) or (Str(TJSONObject(Content), 'field') <> 'wipLimit') then Exit;
    Limit := TJSONObject(Content).Find('value');
    if not (Limit is TJSONObject) then Exit;
    Number := TJSONObject(Limit).Find('value');
    Enabled := TJSONObject(Limit).Find('enabled');
    Soft := TJSONObject(Limit).Find('soft');
    CountSql := '1';
    if Number <> nil then
    begin
      if (Number.JSONType <> jtNumber) or IsNan(Number.AsFloat) or IsInfinite(Number.AsFloat) then Exit;
      CountSql := CanonicalHistoryValue(Number);
    end;
    if ((Enabled <> nil) and not (Enabled is TJSONBoolean)) or
      ((Soft <> nil) and not (Soft is TJSONBoolean)) then Exit;
    Sql := CountSql + ',' + IntToStr(Ord((Enabled <> nil) and Enabled.AsBoolean)) +
      ',' + IntToStr(Ord((Soft <> nil) and Soft.AsBoolean));
    Result := True;
  end;
begin
  Result := False; Error := '';
  BoardId := Str(Row, 'boardId'); ListId := Str(Row, 'entityId');
  if not WholeListChange(Db,UserId,BoardId,ListId,wlsec.WriteBoard,Permission) then
  begin Error:='not-authorized';Exit;end;
  Prior := Row.Find('previousContent'); Next := Row.Find('newContent');
  if Direction = 'undo' then begin Put := Prior; Expect := Next; end
  else begin Put := Next; Expect := Prior; end;
  ChangeType := Str(Row, 'changeType');
  if not WipValues(Put, Sets, ((Direction = 'undo') and (ChangeType = 'added')) or
    ((Direction = 'redo') and (ChangeType = 'removed'))) then Exit;
  Scope := 'id=' + Q(ListId) + ' AND boardId=' + Q(BoardId) + ' AND deletedAt IS NULL';
  Rows := Db.Query('SELECT printf(''%!.26g'',COALESCE(wip_value,1)),COALESCE(wip_enabled,0),COALESCE(wip_soft,0) FROM lists WHERE ' + Scope + ';');
  if Length(Rows) <> 1 then Exit;
  Current := Rows[0][0] + ',' + Rows[0][1] + ',' + Rows[0][2];
  if (Direction <> 'restore') and not WipValues(Expect, Expected,
    ((Direction = 'undo') and (ChangeType = 'removed')) or ((Direction = 'redo') and (ChangeType = 'added'))) then Exit;
  Policy := TFieldPolicy.Create(Db, UserId, BoardId, '');
  try Permission:='('+Permission+') AND ('+Policy.ScopeAdminExpression+')';finally Policy.Free;end;
  if Length(Db.Query('SELECT 1 WHERE '+Permission+';'))<>1 then
  begin Error:='not-authorized';Exit;end;
  Guard := Scope + ' AND ' + Permission + ' AND (COALESCE(wip_value,1),COALESCE(wip_enabled,0),COALESCE(wip_soft,0))';
  if Direction <> 'restore' then
    if Length(Db.Query('SELECT 1 FROM lists WHERE ' + Guard + '=(' + Expected + ');')) <> 1 then
    begin Error := 'history-conflict'; Exit; end;
  Verify:='SELECT CASE WHEN EXISTS(SELECT 1 FROM lists WHERE '+Guard+'=('+Sets+
    ')) THEN 1 ELSE json(''List WIP replay failed'') END; ';
  Guard:=Guard+'=('+Current+')';
  Mutation:='UPDATE lists SET (wip_value,wip_enabled,wip_soft)=('+Sets+'),modifiedAt='+Q(NowIso)+' WHERE '+Guard+'; ';
  Guard:='EXISTS(SELECT 1 FROM lists WHERE '+Guard+')';
  Before:=nil;After:=nil;RestoreId:='';
  try
    if Direction='restore' then
    begin
      RestoreId:=Str(Row,'_id');
      Before:=Snapshot(Current);
      After:=Snapshot(Sets);
    end;
    Result:=CommitFieldReplay(Db,UserId,BoardId,'list',ListId,'title',RestoreId,
      Guard,Mutation,StackSql,Verify,Before,After);
    if not Result then Error:='history-conflict';
  finally Before.Free;After.Free;end;
end;

function ApplyListFieldHistory(Db: TWLDb; const UserId: string; Row: TJSONObject; const Direction: string; out Error: string; const StackSql:string=''): Boolean;
var Content: TJSONData;
begin
  Content := Row.Find('newContent');
  if not (Content is TJSONObject) then Content := Row.Find('previousContent');
  if (Content is TJSONObject) and (Str(TJSONObject(Content), 'field') = 'wipLimit') then
    Exit(ApplyListWipHistory(Db, UserId, Row, Direction, Error, StackSql));
  Result := ApplyContainerTextHistory(Db, UserId, Row, Direction, Error, StackSql);
end;

// A legacy archive flag can be absent while the entity is active.
// Only expand an added or removed flag, never a whole entity deletion.
function MissingArchiveSide(Row:TJSONObject):string;
var Side,Other,Literal:string; Content:TJSONData;
begin
  Result:='';
  if (Str(Row,'group')<>'lifecycle') or
    not MatchStr(Str(Row,'entityType'),['card','list','swimlane']) then Exit;
  case Str(Row,'changeType') of
    'added': begin Side:='previousContent'; Other:='newContent'; end;
    'removed': begin Side:='newContent'; Other:='previousContent'; end;
    else Exit;
  end;
  Content:=Row.Find(Side);
  if ((Content=nil) or (Content is TJSONNull)) and HistoryArchiveLiteral(Row.Find(Other),Literal) then
    Result:=Side;
end;

function ContainerArchiveHistory(Row:TJSONObject):Boolean;
var Literal:string;
begin
  Result:=(Str(Row,'group')='lifecycle') and
    HistoryArchiveLiteral(Row.Find('previousContent'),Literal) and
    HistoryArchiveLiteral(Row.Find('newContent'),Literal);
end;

function ApplyContainerArchiveHistory(Db:TWLDb;const UserId:string;Row:TJSONObject;const Direction:string;out Error:string; const StackSql:string=''):Boolean;
var Entity,TableName,BoardId,EntityId,Scope,Before,After,Stamp,ChildSql,Assignment:string;
  Selection,Checks,Guard,Mutation,Verify,RestoreId,TemplateLists:string;
  Current:TWLRows; Snapshot,Recorded:TJSONObject;
  function ChildUpdate(const ChildTable,Key:string):Boolean;
  var Ids,Item:TJSONData; ChildScope,Count:string; I:Integer;
  begin
    Result:=False;
    Ids:=Snapshot.Find(Key);
    if not (Ids is TJSONArray) then Exit;
    for I:=0 to Ids.Count-1 do
    begin
      Item:=Ids.Items[I];
      if (Item.JSONType<>jtString) or (Item.AsString='') or (Pos(#0,Item.AsString)>0) then Exit;
    end;
    ChildScope:='boardId='+Q(BoardId)+' AND deletedAt IS NULL AND id IN (SELECT value FROM json_each('+Q(Ids.AsJSON)+'))';
    if Ids.Count=0 then Exit(True);
    if Entity='list' then
      ChildScope:=ChildScope+' AND listId='+Q(EntityId)+
        ' AND EXISTS(SELECT 1 FROM lists WHERE '+Scope+' AND type=''template-list'')'
    else if ChildTable='lists' then
    begin
      ChildScope:=ChildScope+' AND (swimlaneId='+Q(EntityId)+' OR COALESCE(swimlaneId,'''')='''')'+
        ' AND EXISTS(SELECT 1 FROM swimlanes WHERE '+Scope+' AND type=''template-swimlane'')';
      TemplateLists:=' OR listId IN (SELECT id FROM lists WHERE '+ChildScope+' AND type=''template-list'')';
      Selection:=Selection+' UNION SELECT id AS listId FROM lists WHERE '+ChildScope;
    end
    else
    begin
      ChildScope:=ChildScope+' AND (swimlaneId='+Q(EntityId)+TemplateLists+')';
      Selection:=Selection+' UNION SELECT listId FROM cards WHERE '+ChildScope;
    end;
    Count:=IntToStr(Ids.Count);
    ChildSql:=ChildSql+'SELECT CASE WHEN (SELECT count(*) FROM '+ChildTable+' WHERE '+ChildScope+
      ' AND COALESCE(archived,0)='+Before+
      IfThen(Before='1',' AND archivedAt IS (SELECT archivedAt FROM '+TableName+' WHERE '+Scope+')')+')='+Count+' THEN 1 ELSE json(''Archive batch changed'') END; '+
      'UPDATE '+ChildTable+' SET '+Assignment+',modifiedAt='+Stamp+' WHERE '+ChildScope+'; ';
    Verify:=Verify+'SELECT CASE WHEN (SELECT count(*) FROM '+ChildTable+' WHERE '+ChildScope+
      ' AND archived='+After+' AND archivedAt IS '+IfThen(After='1',Stamp,'NULL')+
      ')='+Count+' THEN 1 ELSE json(''Archive child changed'') END; ';
    Result:=True;
  end;
begin
  Result:=False;Error:='';
  Entity:=Str(Row,'entityType');BoardId:=Str(Row,'boardId');EntityId:=Str(Row,'entityId');
  if not ContainerArchiveHistory(Row) then Exit;
  if (Entity<>'list') and not BoardCanWrite(Db,UserId,BoardId) then Exit;
  case Entity of
    'list':TableName:='lists';
    'swimlane':TableName:='swimlanes';
  else Exit;
  end;
  Scope:='id='+Q(EntityId)+' AND boardId='+Q(BoardId);
  if Entity='list' then Scope:=Scope+' AND deletedAt IS NULL';
  if Direction='undo' then
  begin
    HistoryArchiveLiteral(Row.Find('newContent'),Before);
    HistoryArchiveLiteral(Row.Find('previousContent'),After);
  end
  else
  begin
    HistoryArchiveLiteral(Row.Find('previousContent'),Before);
    HistoryArchiveLiteral(Row.Find('newContent'),After);
  end;
  if Direction='restore' then
  begin
    Current:=Db.Query('SELECT COALESCE(archived,0) FROM '+TableName+' WHERE '+Scope+';');
    if Length(Current)<>1 then Exit;
    Before:=Current[0][0];
    if Before=After then Exit;
  end;
  Stamp:=Q(NowIso);
  ChildSql:=''; Verify:=''; TemplateLists:='';
  Selection:='SELECT id AS listId FROM lists WHERE 0';
  Assignment:=ArchiveHistoryAssignment(After,Stamp);
  Snapshot:=Row.Objects['newContent'];
  if (Snapshot.Find('archiveLists')<>nil) or (Snapshot.Find('archiveCards')<>nil) then
  begin
    if Entity='list' then
      if not (Snapshot.Find('archiveLists') is TJSONArray) or (Snapshot.Find('archiveLists').Count<>0) then Exit;
    if After='1' then Assignment:='archived=1,archivedAt='+Stamp;
    if not ChildUpdate('lists','archiveLists') or not ChildUpdate('cards','archiveCards') then Exit;
  end;
  if Entity='list' then
  begin
    if not WholeListChange(Db,UserId,BoardId,EntityId,wlsec.WriteBoard,Guard) then
    begin Error:='not-authorized';Exit;end;
    Checks:='SELECT CASE WHEN '+Guard+' THEN 1 ELSE json(''List permission changed'') END; ';
  end
  else if not CheckSelectedLists(Db,UserId,BoardId,Selection,Checks) then
  begin Error:='not-authorized';Exit;end;
  Guard:='EXISTS(SELECT 1 FROM '+TableName+' WHERE '+Scope+' AND COALESCE(archived,0)='+Before+')';
  Mutation:=Checks+ChildSql+'UPDATE '+TableName+' SET '+Assignment+',modifiedAt='+Stamp+' WHERE '+Scope+'; ';
  Verify:=Checks+Verify+'SELECT CASE WHEN EXISTS(SELECT 1 FROM '+TableName+' WHERE '+Scope+
    ' AND archived='+After+IfThen(After='0',' AND archivedAt IS NULL',' AND archivedAt IS NOT NULL')+
    ') THEN 1 ELSE json(''Archive replay failed'') END; ';
  RestoreId:='';
  Recorded:=nil;
  try
    if Direction='restore' then
    begin
      RestoreId:=Str(Row,'_id');
      Recorded:=TJSONObject(Snapshot.Clone);
      Recorded.Delete('archiveCascadeChild');
    end;
    Result:=CommitFieldReplay(Db,UserId,BoardId,Entity,EntityId,'lifecycle',RestoreId,
      Guard,Mutation,StackSql,Verify,Row.Find('previousContent'),Recorded);
    if not Result then Error:='history-conflict';
  finally Recorded.Free;end;
end;

// A list's lifecycle row undone (the list and the cards of its delete batch
// back) or redone (the list and its live cards deleted again, in the same
// batch). A card deleted on its own, in another batch, is not touched.
function ApplyListHistory(Db: TWLDb; const UserId: string; Row: TJSONObject; const Direction: string; out Error: string; const StackSql:string=''): Boolean;
var ListId, BoardId, Batch, Markers, ListScope, Guard, Mutation: string;
  Permission,CardScope,Expected,Target,Verify,Stamp:string;
  State:TWLRows;
  Before, After: TJSONObject; PutBack:Boolean;
begin
  Result := False; Error := '';
  if Str(Row, 'group') = 'title' then Exit(ApplyListFieldHistory(Db, UserId, Row, Direction, Error, StackSql));
  if Str(Row, 'group') <> 'lifecycle' then Exit;
  ListId := Str(Row, 'entityId'); BoardId := Str(Row, 'boardId'); Batch := Str(Row, 'batchId');
  if (ListId = '') or (Batch = '') then Exit;
  ListScope := 'id=' + Q(ListId) + ' AND boardId=' + Q(BoardId);
  // A removal undone and a restore redone put it back; the other two delete it.
  PutBack := (Direction='restore') or ((Direction='undo')=(Str(Row,'changeType')='removed'));
  if PutBack then
  begin
    Expected:='deletedAt IS NOT NULL AND deleteBatchId='+Q(Batch);
    Target:='deletedAt IS NULL AND deleteBatchId IS NULL AND deletedBy IS NULL';
    Markers:='deletedAt=NULL,deletedBy=NULL,deleteBatchId=NULL';
  end
  else
  begin
    Stamp:=Q(NowIso);
    Expected:='deletedAt IS NULL';
    Target:='deletedAt='+Stamp+' AND deletedBy='+Q(UserId)+' AND deleteBatchId='+Q(Batch);
    Markers:='deletedAt='+Stamp+',deletedBy='+Q(UserId)+',deleteBatchId='+Q(Batch);
  end;
  State:=Db.Query('SELECT COALESCE(swimlaneId,''''),COALESCE(deletedAt,'''') FROM lists WHERE '+
    ListScope+' AND '+Expected+';');
  if Length(State)<>1 then begin Error:='history-conflict';Exit;end;
  if not ListReplayGrant(Db,UserId,BoardId,ListId,Batch,Permission) then
  begin Error:='not-authorized';Exit;end;
  ListScope:=ListScope+' AND COALESCE(swimlaneId,'''')='+Q(State[0][0]);
  Guard:='('+Permission+') AND EXISTS(SELECT 1 FROM lists WHERE '+ListScope+' AND '+Expected+
    ' AND COALESCE(deletedAt,'''')='+Q(State[0][1])+')';
  CardScope:='listId='+Q(ListId)+' AND boardId='+Q(BoardId);
  // Only cards from this batch return. Preserve the selected IDs through
  // the history write so a skipped update cannot leave a partial restore.
  Mutation:='CREATE TEMP TABLE replay_list_cards AS SELECT id FROM cards WHERE '+CardScope+' AND '+Expected+
    '; UPDATE cards SET '+Markers+' WHERE id IN (SELECT id FROM replay_list_cards) AND '+CardScope+
    ' AND '+Expected+'; UPDATE lists SET '+Markers+' WHERE '+ListScope+' AND '+Expected+'; '+StackSql;
  Verify:='SELECT CASE WHEN ('+Permission+') AND EXISTS(SELECT 1 FROM lists WHERE '+ListScope+' AND '+Target+
    ') AND (SELECT count(*) FROM cards WHERE '+CardScope+' AND '+Target+
    ' AND id IN (SELECT id FROM replay_list_cards))=(SELECT count(*) FROM replay_list_cards)'+
    ' THEN 1 ELSE json(''List batch changed'') END; DROP TABLE replay_list_cards; ';
  if Direction='restore' then
    Result:=CommitListRestore(Db,UserId,BoardId,ListId,State[0][0],Batch,State[0][1],
      Str(Row,'_id'),Guard,Mutation,Verify)
  else if StackSql<>'' then
  begin
    Before:=TJSONObject.Create(['deleted',PutBack]);
    After:=TJSONObject.Create(['deleted',not PutBack]);
    try
      Result:=RecordHistoryRow(Db,UserId,BoardId,'list',ListId,'lifecycle','restored',
        Before,After,Str(Row,'_id'),UserId,'',Guard,Mutation,ListId,State[0][0],True,'',Verify);
    finally After.Free;Before.Free;end;
  end;
  if not Result then Error:='history-conflict';
end;

// WeKan's server/lib/historyReadScope.js, for one caller: a row is readable
// on a board they can see - BoardCanRead, or an active member's, an
// assigned-only one too (Boards.isVisibleBy) - and, for an assigned-only
// member, only about a card assigned to them. A row whose content holds card
// custom fields is a board or site admin's only: WeKan redacts admin-only
// fields there, and WeLite does not tell them apart in History yet.
type
  THistoryScope = class
    Db: TWLDb;
    UserId: string;
    SiteAdmin: Boolean;
    Boards: TStringList; // boardId=V(isible)A(ssigned only)D(board admin) flags
    constructor Create(ADb: TWLDb; const AUserId: string);
    destructor Destroy; override;
    function Flags(const BoardId: string): string;
    function Readable(Row: TJSONObject): Boolean;
  end;

constructor THistoryScope.Create(ADb: TWLDb; const AUserId: string);
begin
  Db := ADb; UserId := AUserId; SiteAdmin := IsSiteAdmin(Db, UserId);
  Boards := TStringList.Create;
end;

destructor THistoryScope.Destroy;
begin
  Boards.Free;
  inherited Destroy;
end;

function THistoryScope.Flags(const BoardId: string): string;
var i: Integer; M: TWLRows;
begin
  i := Boards.IndexOfName(BoardId);
  if i >= 0 then Exit(Boards.ValueFromIndex[i]);
  Result := '';
  if (BoardId <> '') and (Pos(#0, BoardId) = 0) then
  begin
    M := Db.Query('SELECT COALESCE(isNormalAssignedOnly,0)+COALESCE(isCommentAssignedOnly,0)+COALESCE(isReadAssignedOnly,0) ' +
      'FROM board_members WHERE boardId=' + Q(BoardId) + ' AND userId=' + Q(UserId) + ' AND isActive=1;');
    if BoardCanRead(Db, UserId, BoardId) or (Length(M) = 1) then Result := 'V';
    if (Length(M) = 1) and (M[0][0] <> '0') then Result := Result + 'A';
    if SiteAdmin or BoardCanAdmin(Db, UserId, BoardId) then Result := Result + 'D';
  end;
  Boards.Add(BoardId + '=' + Result);
end;

function HistoryRowCard(Row: TJSONObject): string;
begin
  Result := Str(Row, 'cardId');
  if (Result = '') and (Str(Row, 'entityType') = 'card') then Result := Str(Row, 'entityId');
end;

function THistoryScope.Readable(Row: TJSONObject): Boolean;
var F, CardId: string;
begin
  F := Flags(Str(Row, 'boardId'));
  if Pos('V', F) = 0 then Exit(False);
  if (Pos('D', F) = 0) and (Pos('"customFields"', Row.AsJSON) > 0) then Exit(False);
  if Pos('A', F) = 0 then Exit(True);
  CardId := HistoryRowCard(Row);
  Result := (CardId <> '') and (Length(Db.Query('SELECT 1 FROM card_assignees WHERE cardId=' + Q(CardId) + ' AND userId=' + Q(UserId) + ';')) = 1);
end;

function CardFieldHistorySnapshot(Db: TWLDb; const UserId, BoardId, CardId, Field: string;
  Limit, Offset: Integer; out Answer: string): Integer;
const BatchSize = 128;
var Reader: THistoryScope; ScopeRow, Row, Entry: TJSONObject; Page: TJSONArray; Rows: TWLRows;
  Before, After, OldValue, NewValue, Value: TJSONData; Where, Group, Raw, Tbl, Sql, SortKey, Bound, OrderLimit: string; i: Integer;
  function ForeignList(Content: TJSONData): Boolean;
  var SourceBoard: string;
  begin
    Result := False;
    if not (Content is TJSONObject) then Exit;
    SourceBoard := Str(TJSONObject(Content), 'boardId');
    Result := (SourceBoard <> '') and (SourceBoard <> BoardId);
  end;
  function Serialized(Content: TJSONData): TJSONData;
  var V: TJSONData; Millis: Int64;
  begin
    Result := nil;
    if Content is TJSONObject then
    begin
      if Field = 'listId' then V := TJSONObject(Content).Find('listId')
      else V := TJSONObject(Content).Find('value');
      if (Field <> 'listId') and TJSONObject(Content).Get('isDate', False) then
      begin
        if HistoryDateMillis(V, Millis) then Exit(JsonDate(Millis));
      end
      else if (V <> nil) and (V.JSONType = jtString) then Exit(V.Clone);
    end;
    Result := TJSONNull.Create;
  end;
begin
  Answer := '[]';
  Reader := THistoryScope.Create(Db, UserId);
  ScopeRow := TJSONObject.Create(['boardId', BoardId, 'cardId', CardId]);
  try
    if not Reader.Readable(ScopeRow) then Exit(403);
  finally ScopeRow.Free; Reader.Free; end;
  if Length(Db.Query('SELECT 1 FROM cards WHERE boardId=' + Q(BoardId) +
    ' AND id=' + Q(CardId) + ' AND deletedAt IS NULL;')) <> 1 then Exit(404);
  if ((Field <> 'dueAt') and (Field <> 'startAt') and (Field <> 'endAt') and (Field <> 'listId')) or
    (Limit < 1) or (Limit > 500) or (Offset < 0) then Exit(400);

  Group := 'dates';
  if Field = 'listId' then Group := 'position';
  Where := DocField('boardId') + '=' + Q(BoardId) + ' AND ' + DocField('entityType') + '=''card'' AND ' +
    DocField('entityId') + '=' + Q(CardId) + ' AND ' + DocField('group') + '=' + Q(Group);
  if Field <> 'listId' then Where := Where + ' AND (' + DocField('previousContent.field') + '=' + Q(Field) +
    ' OR ' + DocField('newContent.field') + '=' + Q(Field) + ')';
  if not IsShared(Db) then
    Tbl := '(SELECT document AS _ferretdb_sjson FROM _wl_change_history)'
  else if not CollectionTable(Db, 'changeHistory', Raw, Tbl) then Exit(200);
  // Keep the date's SQLite type and sort missing dates last.
  SortKey := '(' + DocField('createdAt') + ' IS NOT NULL,COALESCE(' +
    DocField('createdAt') + ',0),' + DocField('_id') + ')';
  Sql := 'SELECT json(_ferretdb_sjson),quote(' + DocField('createdAt') +
    ' IS NOT NULL),quote(COALESCE(' + DocField('createdAt') + ',0)),quote(' +
    DocField('_id') + ') FROM ' + Tbl + ' WHERE ' +
    DocField('$s.p._id.t') + '=''string'' AND (' + Where + ')';
  OrderLimit := ' ORDER BY (' + DocField('createdAt') + ' IS NOT NULL) DESC,COALESCE(' +
    DocField('createdAt') + ',0) DESC,' + DocField('_id') + ' DESC LIMIT ' + IntToStr(BatchSize) + ';';
  Page := TJSONArray.Create;
  try
    Bound := '';
    repeat
      Rows := Db.Query(Sql + Bound + OrderLimit);
      if Length(Rows) = 0 then Break;
      i := High(Rows);
      Bound := ' AND ' + SortKey + '<(' + Rows[i][1] + ',' + Rows[i][2] + ',' + Rows[i][3] + ')';
      for i := 0 to High(Rows) do
      begin
        try
          Row := DocumentJson(Rows[i][0]);
        except
          Continue;
        end;
        try
          Before := Row.Find('previousContent'); After := Row.Find('newContent');
          if (Field = 'listId') and (ForeignList(Before) or ForeignList(After)) then Continue;
          OldValue := Serialized(Before); NewValue := Serialized(After);
          try
            if OldValue.AsJSON = NewValue.AsJSON then Continue;
            if Offset > 0 then begin Dec(Offset); Continue; end;
            Entry := TJSONObject.Create;
            Page.Add(Entry);
            Value := Row.Find('createdAt');
            if Value = nil then Entry.Add('date', TJSONNull.Create) else Entry.Add('date', Value.Clone);
            Value := Row.Find('userId');
            if Value = nil then Entry.Add('userId', TJSONNull.Create) else Entry.Add('userId', Value.Clone);
            Entry.Add('oldValue', OldValue.Clone);
            Entry.Add('newValue', NewValue.Clone);
          finally OldValue.Free; NewValue.Free; end;
        finally Row.Free; end;
        if Page.Count = Limit then Break;
      end;
    until (Page.Count = Limit) or (Length(Rows) < BatchSize);
    Answer := Page.AsJSON;
    Result := 200;
  finally Page.Free; end;
end;

function CardFieldHistory(Db: TWLDb; const UserId, BoardId, CardId, Field: string;
  Limit, Offset: Integer; out Answer: string): Integer;
begin
  Answer := '[]';
  if not Db.BeginRead then Exit(500);
  try
    Result := CardFieldHistorySnapshot(Db, UserId, BoardId, CardId, Field, Limit, Offset, Answer);
  finally
    if not Db.EndRead then Result := 500;
  end;
end;

// models/lib/changeHistoryQuery.js matchesSearch: the change type, group,
// entity type and the text of both contents, up to four levels deep.
function TimeAdjustmentRows(Db:TWLDb; const UserId,BoardId:string):TJSONArray;
var Rows:TJSONArray; Reader:THistoryScope; Row:TJSONObject; Before,After:Double; I:Integer; CardId,Title:string; Titles:TWLRows;
  function Hours(Content:TJSONData; out Number:Double):Boolean;
  var Value:TJSONData;
  begin
    Number:=0;
    if (Content=nil) or (Content is TJSONNull) then Exit(True);
    if not (Content is TJSONObject) or (Str(TJSONObject(Content),'field')<>'spentTime') then Exit(False);
    Value:=TJSONObject(Content).Find('value');
    if Value is TJSONNull then Exit(True);
    if (Value=nil) or (Value.JSONType<>jtNumber) then Exit(False);
    Number:=Value.AsFloat;
    Result:=not IsNan(Number) and not IsInfinite(Number);
  end;
begin
  Result:=TJSONArray.Create;
  Reader:=THistoryScope.Create(Db,UserId);
  try
    Rows:=FindDocs(Db,'changeHistory',DocField('boardId')+'='+Q(BoardId)+' AND '+DocField('entityType')+'=''card'' AND ('+
      DocField('newContent.field')+'=''spentTime'' OR '+DocField('previousContent.field')+'=''spentTime'')',
      DocField('createdAt')+' DESC');
    try
      for I:=0 to Rows.Count-1 do
      begin
        Row:=Rows.Objects[I];
        if (Str(Row,'restoredByUserId')<>'') and (Str(Row,'restoredByUserId')<>Str(Row,'userId')) then Continue;
        if not Reader.Readable(Row) or not Hours(Row.Find('previousContent'),Before) or
          not Hours(Row.Find('newContent'),After) or (Before=After) then Continue;
        CardId:=HistoryRowCard(Row);
        Titles:=Db.Query('SELECT title FROM cards WHERE id='+Q(CardId)+' AND boardId='+Q(BoardId)+
          ' UNION ALL SELECT json_extract(data_json,''$.cardTitle'') FROM activities WHERE cardId='+Q(CardId)+
          ' AND boardId='+Q(BoardId)+' AND activityType=''deleteCard'' AND json_extract(data_json,''$.cardTitle'') IS NOT NULL LIMIT 1;');
        Title:=CardId;
        if Length(Titles)=1 then Title:=Titles[0][0];
        Result.Add(TJSONObject.Create(['cardId',CardId,'title',Title,'userId',Str(Row,'userId'),
          'delta',After-Before,'value',After]));
        if Row.Find('createdAt')<>nil then Result.Objects[Result.Count-1].Add('at',Row.Find('createdAt').Clone);
      end;
    finally Rows.Free;end;
  finally Reader.Free;end;
end;

function HistoryMatches(Row: TJSONObject; const Needle: string): Boolean;
var Text: string;
  procedure Collect(V: TJSONData; Depth: Integer);
  var k: Integer;
  begin
    if (V = nil) or (Depth > 4) then Exit;
    case V.JSONType of
      jtString: Text := Text + #10 + V.AsString;
      jtNumber, jtBoolean: Text := Text + #10 + V.AsString;
      jtArray, jtObject: for k := 0 to V.Count - 1 do Collect(V.Items[k], Depth + 1);
    end;
  end;
begin
  if Needle = '' then Exit(True);
  Text := Str(Row, 'changeType') + #10 + Str(Row, 'group') + #10 + Str(Row, 'entityType');
  Collect(Row.Find('newContent'), 0);
  Collect(Row.Find('previousContent'), 0);
  Result := Pos(Needle, LowerCase(Text)) > 0;
end;

// changeHistory.page: one page of the History of a scope - a board, swimlane,
// list or card and what is in it, a user's, an entity's - newest first, with
// search, the total and each author's count, of the rows the caller may read
// (server/models/changeHistory.js, server/lib/historyPageScan.js).
// Older container rows may identify the container only as the changed entity.
function HistoryContainerMatches(Row: TJSONObject; const Entity, Column, Id: string): Boolean;
var ScopeId: string;
begin
  ScopeId := Str(Row, Column);
  Result := (ScopeId = Id) or ((ScopeId = '') and (Str(Row, 'entityType') = Entity) and
    (Str(Row, 'entityId') = Id));
end;

function HistoryPage(Db: TWLDb; const UserId: string; Request: TJSONObject; out Answer: string): Integer;
const Keys: array[0..6] of string = ('scope', 'scopeId', 'group', 'userId', 'entityType', 'entityId', 'search');
var V: TJSONData; i, Size, Want, Total, Last0, Page, Pages: Integer; Scope, ScopeId, Column, Where, Owner, Needle, Who: string;
  Rows: TJSONArray; Row: TJSONObject; Readable: THistoryScope; Selected, LastRows, Contributors: TJSONArray; Counts: TStringList;
  O: TWLRows; Num: Double;
  function Field(const Name: string): string;
  begin
    V := Request.Find(Name);
    if (V <> nil) and (V.JSONType = jtString) then Result := V.AsString else Result := '';
  end;
  function Eq(const Name, Value: string): string;
  begin
    if Value = '' then Result := '' else Result := ' AND ' + DocField(Name) + '=' + Q(Value);
  end;
begin
  for i := 0 to High(Keys) do
  begin
    V := Request.Find(Keys[i]);
    if (V <> nil) and not (V.JSONType in [jtString, jtNull]) then Exit(MethodError(400, 'Match.Error', 'Match failed', Answer));
    if (V <> nil) and (V.JSONType = jtString) and (Pos(#0, V.AsString) > 0) then Exit(MethodError(400, 'Match.Error', 'Match failed', Answer));
  end;
  for i := 0 to 1 do
  begin
    V := Request.Find(IfThen(i = 0, 'page', 'pageSize'));
    if (V <> nil) and (V.JSONType <> jtNumber) then Exit(MethodError(400, 'Match.Error', 'Match failed', Answer));
  end;
  Scope := Field('scope'); ScopeId := Field('scopeId');
  if Scope = 'board' then Column := 'boardId'
  else if Scope = 'swimlane' then Column := 'swimlaneId'
  else if Scope = 'list' then Column := 'listId'
  else if Scope = 'card' then Column := 'cardId'
  else if Scope <> '' then Exit(MethodError(400, 'bad-scope', 'changeHistory: unknown scope', Answer))
  else Column := '';
  if (Column <> '') and (ScopeId = '') then Exit(MethodError(400, 'bad-scope', 'changeHistory: the scope needs a scopeId', Answer));
  if (Column = '') and (ScopeId <> '') then Exit(MethodError(400, 'bad-scope', 'changeHistory: scopeId without a scope', Answer));
  if (Column = '') and (Field('userId') = '') then Exit(MethodError(400, 'bad-scope', 'Ask for a scope or a user.', Answer));
  Readable := THistoryScope.Create(Db, UserId);
  Counts := TStringList.Create;
  Selected := TJSONArray.Create; LastRows := TJSONArray.Create; Contributors := TJSONArray.Create;
  Rows := nil;
  try
    // A scope is checked on its board: whoever cannot see it learns nothing,
    // not even how many rows there are.
    if Scope = 'board' then Owner := ScopeId
    else if Column <> '' then
    begin
      O := Db.Query('SELECT boardId FROM ' + IfThen(Scope = 'card', 'cards', IfThen(Scope = 'list', 'lists', 'swimlanes')) +
        ' WHERE id=' + Q(ScopeId) + ';');
      if Length(O) <> 1 then Exit(MethodError(404, 'not-found', 'No such scope.', Answer));
      Owner := O[0][0];
    end
    else Owner := '';
    if (Column <> '') and (Pos('V', Readable.Flags(Owner)) = 0) then
      Exit(MethodError(403, 'not-authorized', 'You do not have access to this board.', Answer));
    Num := 25;
    V := Request.Find('pageSize');
    if (V <> nil) and (V.AsFloat <> 0) then Num := V.AsFloat;
    if not (Num >= 1) then Num := 1;
    if Num > 200 then Num := 200;
    Size := Trunc(Num);
    Num := 1;
    V := Request.Find('page');
    if (V <> nil) and (V.AsFloat <> 0) then Num := V.AsFloat;
    if not ((Num >= 1) and (Num <= MaxInt)) then if Num > MaxInt then Num := MaxInt else Num := 1;
    Want := Trunc(Num);
    Needle := LowerCase(Trim(Field('search')));
    Where := '1=1';
    if (Scope = 'list') or (Scope = 'swimlane') then
      Where := Where + ' AND (' + DocField(Column) + '=' + Q(ScopeId) + ' OR (COALESCE(' +
        DocField(Column) + ','''')='''' AND ' + DocField('entityType') + '=' + Q(Scope) +
        ' AND ' + DocField('entityId') + '=' + Q(ScopeId) + ' AND ' + DocField('boardId') + '=' + Q(Owner) + '))'
    else if Column <> '' then Where := Where + Eq(Column, ScopeId);
    Where := Where + Eq('entityType', Field('entityType')) + Eq('entityId', Field('entityId')) + Eq('group', Field('group')) +
      Eq('userId', Field('userId'));
    Rows := FindDocs(Db, 'changeHistory', Where, DocField('createdAt') + ' DESC');
    Total := 0;
    for i := 0 to Rows.Count - 1 do
    begin
      Row := Rows.Objects[i];
      if not Readable.Readable(Row) or not HistoryMatches(Row, Needle) then Continue;
      if Total mod Size = 0 then LastRows.Clear;
      LastRows.Add(Row.Clone);
      if (Int64(Total) >= Int64(Want - 1) * Size) and (Int64(Total) < Int64(Want) * Size) then Selected.Add(Row.Clone);
      Inc(Total);
      Who := Str(Row, 'userId');
      if Counts.IndexOfName(Who) < 0 then Counts.Add(Who + '=0');
      Counts.Values[Who] := IntToStr(StrToInt(Counts.Values[Who]) + 1);
    end;
    Pages := Max(1, (Total + Size - 1) div Size);
    Page := Min(Want, Pages);
    // Each author's count, most first; equal counts in the order first met.
    for Last0 := 0 to Counts.Count - 1 do
      for i := Counts.Count - 1 downto Last0 + 1 do
        if StrToInt(Counts.ValueFromIndex[i]) > StrToInt(Counts.ValueFromIndex[i - 1]) then Counts.Exchange(i, i - 1);
    for i := 0 to Counts.Count - 1 do
      Contributors.Add(TJSONObject.Create(['userId', Counts.Names[i], 'count', StrToInt(Counts.ValueFromIndex[i])]));
    if Page = Want then V := Selected else V := LastRows;
    Answer := '{"result":{"rows":' + V.AsJSON + ',"total":' + IntToStr(Total) + ',"page":' + IntToStr(Page) + ',"pageSize":' +
      IntToStr(Size) + ',"contributors":' + Contributors.AsJSON + '}}';
    Result := 200;
  finally
    Rows.Free; Selected.Free; LastRows.Free; Contributors.Free; Counts.Free; Readable.Free;
  end;
end;

function ReplayBoardBackground(Db:TWLDb;const UserId,Direction:string;Row:TJSONObject;const StackSql:string=''):Integer;
const Prefix='/cdn/storage/attachments/';
var BoardId,Target,Current,AttachmentId,CardId,Scope,Guard,Error,Permission,Grant,Verify,RestoreId,Live:string;
  After:TJSONData; Expected:string; Saved:TJSONObject; Rows:TWLRows; Tenant:TWLTenant;
begin
  BoardId:=Str(Row,'boardId');
  if (BoardId='') or (Pos(#0,BoardId)>0) or (Str(Row,'entityId')<>BoardId) then Exit(0);
  if not BoardCanAdmin(Db,UserId,BoardId,Permission) then Exit(-1);
  Grant:='SELECT CASE WHEN ('+Permission+') THEN 1 ELSE json(''Board administration changed'') END; ';
  After:=Row.Find('newContent');
  if not HistoryImageChange(Row,Direction,'backgroundImageURL',Target,Expected) then Exit(0);
  Scope:='id='+Q(BoardId);
  Rows:=Db.Query('SELECT COALESCE(backgroundImageURL,'''') FROM boards WHERE '+Scope+';');
  if Length(Rows)<>1 then Exit(0);
  Current:=Rows[0][0];
  if (Direction<>'restore') and (Expected<>Current) then Exit(-2);
  if Current=Target then Exit(0);
  Live:='';
  AttachmentId:='';
  if Target<>'' then
  begin
    if Copy(Target,1,Length(Prefix))<>Prefix then Exit(0);
    AttachmentId:=Copy(Target,Length(Prefix)+1,MaxInt);
    if AttachmentId='' then Exit(0);
    Rows:=Db.Query('SELECT COALESCE(cardId,'''') FROM attachments WHERE id='+Q(AttachmentId)+
      ' AND boardId='+Q(BoardId)+' AND '+LiveAttachmentSQL(Db)+';');
    if Length(Rows)<>1 then Exit(0);
    CardId:=Rows[0][0];
    Tenant:=Default(TWLTenant);Tenant.Db:=Db;
    if ViewImageAttachment(Tenant,BoardId,CardId,AttachmentId,Error)<>200 then Exit(0);
    Live:=' AND EXISTS(SELECT 1 FROM attachments WHERE id='+Q(AttachmentId)+
      ' AND boardId='+Q(BoardId)+' AND '+LiveAttachmentSQL(Db)+')';
  end;
  Guard:='EXISTS(SELECT 1 FROM boards WHERE '+Scope+' AND COALESCE(backgroundImageURL,'''')='+Q(Current)+')'+Live;
  Verify:=Grant+'SELECT CASE WHEN EXISTS(SELECT 1 FROM boards WHERE '+Scope+
    ' AND COALESCE(backgroundImageURL,'''')='+Q(Target)+' AND COALESCE(backgroundImageId,'''')='+Q(AttachmentId)+
    ')'+Live+' THEN 1 ELSE json(''Background changed'') END; ';
  RestoreId:='';
  if Direction='restore' then RestoreId:=Str(Row,'_id');
  Saved:=TJSONObject.Create(['field','backgroundImageURL','value',Current]);
  try
    if not CommitFieldReplay(Db,UserId,BoardId,'board',BoardId,'attachments',RestoreId,Guard,
      Grant+'UPDATE boards SET backgroundImageURL='+Q(Target)+',backgroundImageId='+Q(AttachmentId)+
      ' WHERE '+Scope+'; ',StackSql,Verify,Saved,After) then Exit(-2);
  finally Saved.Free;end;
  Result:=1;
end;

function ReplayBoardLabel(Db:TWLDb;const UserId,Direction:string;Row:TJSONObject;out Error:string; const StackSql:string=''):Boolean;
var BoardId,LabelId,RowId,Board,LabelKey,Permission,Guard,Mutation,Raw,Tbl,Scope,
    Assignments,CardIds,LabelsQuery,HistoryColumn,HistoryScope,Patch:string;
    Previous,LabelDoc,Existing,Next,Before:TJSONObject;
    Labels,Ids:TJSONArray; Rows:TWLRows; Policy:TFieldPolicy;
    Value:TJSONData; Position,Index,I:Integer; Redo:Boolean; WantedIndex:Int64;
begin
  Result:=False; Error:='';
  BoardId:=Str(Row,'boardId'); LabelId:=Str(Row,'entityId'); RowId:=Str(Row,'_id');
  if (BoardId='') or (LabelId='') or (RowId='') or (Pos(#0,BoardId+LabelId+RowId)>0) or
     (Str(Row,'changeType')<>'removed') or not ValidHistoryRowHash(Row) then Exit;
  Policy:=TFieldPolicy.Create(Db,UserId,BoardId,'');
  try Permission:=Policy.ScopeAdminExpression(True); finally Policy.Free; end;
  if Length(Db.Query('SELECT 1 WHERE '+Permission+';'))<>1 then
  begin Error:='not-authorized'; Exit; end;
  if not (Row.Find('previousContent') is TJSONObject) then Exit;
  Previous:=Row.Objects['previousContent'];
  if not (Previous.Find('label') is TJSONObject) or not (Previous.Find('cardIds') is TJSONArray) then Exit;
  LabelDoc:=Previous.Objects['label']; Ids:=Previous.Arrays['cardIds'];
  Value:=Previous.Find('index');
  if (Str(LabelDoc,'_id')<>LabelId) or (Value=nil) or (Value.JSONType<>jtNumber) or
     not TryStrToInt64(Value.AsJSON,WantedIndex) or (WantedIndex<0) then Exit;
  for I:=0 to Ids.Count-1 do
    if (Ids.Items[I].JSONType<>jtString) or (Ids.Strings[I]='') or (Pos(#0,Ids.Strings[I])>0) then Exit;
  Board:=Q(BoardId); LabelKey:=Q(LabelId); Redo:=Direction='redo';
  Assignments:='labelId='+LabelKey+' AND cardId IN (SELECT id FROM cards WHERE boardId='+Board+')';
  CardIds:='(SELECT json_group_array(cardId) FROM (SELECT cardId FROM card_labels WHERE '+Assignments+' ORDER BY cardId))';
  if IsShared(Db) then
  begin
    if not CollectionTable(Db,'boards',Raw,Tbl) then Exit;
    LabelsQuery:='SELECT COALESCE(json_extract(wl_plain(json(_ferretdb_sjson)),''$.labels''),''[]'') FROM '+
      Tbl+' WHERE '+DocField('_id')+'='+Board;
  end else
    LabelsQuery:='SELECT json_group_array(json_object(''_id'',id,''name'',name,''color'',color)) '+
      'FROM (SELECT id,name,color FROM board_labels WHERE boardId='+Board+' ORDER BY rowid)';
  Rows:=Db.Query('SELECT ('+LabelsQuery+'),'+CardIds+';');
  if Length(Rows)<>1 then Exit;
  Labels:=nil; Before:=nil; Next:=nil;
  try
    Value:=GetJSON(Rows[0][0]);
    if not (Value is TJSONArray) then begin Value.Free; Exit; end;
    Labels:=TJSONArray(Value);
    Index:=-1;
    for I:=0 to Labels.Count-1 do
      if (Labels.Items[I] is TJSONObject) and (Str(Labels.Objects[I],'_id')=LabelId) then
      begin Index:=I; Break; end;
    if Index>=0 then
    begin
      Existing:=Labels.Objects[Index];
      if CanonicalHistoryValue(Existing)<>CanonicalHistoryValue(LabelDoc) then
      begin Error:='history-conflict'; Exit; end;
      Before:=TJSONObject.Create(['label',Existing.Clone,'index',Index,'cardIds',GetJSON(Rows[0][1])]);
    end;
    Guard:=Permission+' AND ('+LabelsQuery+')='+Q(Rows[0][0])+' AND '+CardIds+'='+Q(Rows[0][1]);
    Mutation:='';
    if Redo then
    begin
      Mutation:='DELETE FROM card_labels WHERE '+Assignments+'; ';
      if Index>=0 then Labels.Delete(Index);
    end else
    begin
      if Index<0 then
      begin
        Position:=Labels.Count;
        if WantedIndex<Position then Position:=Integer(WantedIndex);
        Labels.Insert(Position,LabelDoc.Clone);
      end else Position:=Index;
      Mutation:='INSERT INTO card_labels(cardId,labelId) SELECT c.id,'+LabelKey+
        ' FROM cards c WHERE c.boardId='+Board+' AND c.id IN (SELECT value FROM json_each('+Q(Ids.AsJSON)+'))'+
        ' AND NOT EXISTS(SELECT 1 FROM card_labels WHERE cardId=c.id AND labelId='+LabelKey+'); ';
      Next:=TJSONObject.Create(['label',LabelDoc.Clone,'index',Position,'cardIds',Ids.Clone]);
    end;
    if (Redo and (Index>=0)) or (not Redo and (Index<0)) then
    begin
      if IsShared(Db) then
      begin
        Patch:='wl_sjson(json_set(wl_plain(json(_ferretdb_sjson)),''$.labels'',json('+Q(Labels.AsJSON)+
          ')),json(_ferretdb_sjson),''{}'')';
        Mutation:='UPDATE '+Tbl+' SET _ferretdb_sjson=CASE WHEN wl_storage('+Q(Raw)+
          ')=''blob'' THEN jsonb('+Patch+') ELSE '+Patch+' END WHERE '+DocField('_id')+'='+Board+'; '+Mutation;
      end else
        Mutation:='DELETE FROM board_labels WHERE boardId='+Board+'; '+
          'INSERT INTO board_labels(boardId,id,name,color) SELECT '+Board+
          ',json_extract(value,''$._id''),json_extract(value,''$.name''),json_extract(value,''$.color'') FROM json_each('+
          Q(Labels.AsJSON)+') ORDER BY key; '+Mutation;
    end;
    if Direction<>'restore' then
    begin
      if IsShared(Db) then
      begin
        if not CollectionTable(Db,'changeHistory',Raw,Tbl) then Exit;
        HistoryColumn:='_ferretdb_sjson'; HistoryScope:=DocField('_id')+'='+Q(RowId);
      end else
      begin
        Tbl:='_wl_change_history'; HistoryColumn:='document'; HistoryScope:='id='+Q(RowId);
      end;
      Scope:='json_extract('+HistoryColumn+',''$.integrityHash'')='+Q(Str(Row,'integrityHash'));
      Guard:=Guard+' AND EXISTS(SELECT 1 FROM '+Tbl+' WHERE '+HistoryScope+' AND '+Scope+
        ' AND json_type('+HistoryColumn+',''$.undone'')='+IfThen(Redo,'''true''','''false''')+
        ' AND COALESCE(json_type('+HistoryColumn+',''$.superseded''),'''')<>''true'')';
      Mutation:=Mutation+StackSql;
    end;
    Result:=RecordHistoryRow(Db,UserId,BoardId,'board',LabelId,'labels','restored',Before,Next,
      RowId,UserId,'',Guard,Mutation,'','',Direction<>'restore','web');
    if not Result then Error:='history-conflict';
  finally Next.Free; Before.Free; Labels.Free; end;
end;

function ReplayAttachmentRestore(Db:TWLDb;const UserId,Direction:string;
  Row:TJSONObject;Readable:THistoryScope;out Error:string; const StackSql:string=''):Boolean;
var BoardId,CardId,Id,RowId,Scope,BatchScope,Guard,Mutation,Grant,Live,Deleted,Verify,RestoreId,Raw,Tbl:string; Before,After:TJSONObject; Snapshot,Document:TJSONData; Name,BatchId:string; Remove:Boolean;
begin
  Result:=False;Error:='';
  BoardId:=Str(Row,'boardId'); CardId:=HistoryRowCard(Row);
  Id:=Str(Row,'entityId'); RowId:=Str(Row,'_id');
  if (CardId='') or (Id='') or (RowId='') or (Pos(#0,BoardId+CardId+Id+RowId)>0) then Exit;
  if not Readable.Readable(Row) or (AttachmentWriteAllowed(Db,UserId,BoardId,CardId,'history:restore-attachment')<>200) then
  begin Error:='not-authorized'; Exit; end;
  if not CardReplayGrant(Db,UserId,BoardId,CardId,Grant) then
  begin Error:='not-authorized'; Exit; end;
  Scope:='id='+Q(Id)+' AND cardId='+Q(CardId)+' AND boardId='+Q(BoardId);
  BatchId:=RowId;
  Remove:=Direction='undo';
  if Str(Row,'changeType')='removed' then
  begin
    Snapshot:=Row.Find('previousContent');
    if not (Snapshot is TJSONObject) then Exit;
    Name:=Str(TJSONObject(Snapshot),'name');
    BatchId:=Str(Row,'batchId');
    if (Name='') or (BatchId='') or (Pos(#0,Name+BatchId)>0) then Exit;
    Scope:=Scope+' AND name='+Q(Name);
    Remove:=Direction='redo';
  end;
  if Str(Row,'changeType')='added' then
  begin
    Snapshot:=Row.Find('newContent');
    if not (Snapshot is TJSONObject) then Exit;
    Document:=TJSONObject(Snapshot).Find('document');
    if not (Document is TJSONObject) or (Str(TJSONObject(Document),'_id')<>Id) then Exit;
    Name:=Str(TJSONObject(Document),'name');
    if (Name='') or (Pos(#0,Name)>0) then Exit;
    Scope:=Scope+' AND name='+Q(Name);
  end;
  BatchScope:=Scope+' AND batchId='+Q(BatchId);
  Live:='EXISTS(SELECT 1 FROM attachments WHERE '+Scope+' AND '+LiveAttachmentSQL(Db)+')';
  if IsShared(Db) then
  begin
    if not CollectionTable(Db,'attachments',Raw,Tbl) then Exit;
    Deleted:='EXISTS(SELECT 1 FROM attachments WHERE '+Scope+' AND NOT ('+LiveAttachmentSQL(Db)+'))'+
      ' AND EXISTS(SELECT 1 FROM '+Tbl+' WHERE '+DocField('_id')+'='+Q(Id)+
      ' AND '+DocField('deleteBatchId')+'='+Q(BatchId)+')';
    if Remove then Mutation:=SharedAttachmentRemovalSQL(Db,UserId,BoardId,Scope,Q(BatchId),True,False)
    else Mutation:=SharedAttachmentRestoreSQL(Db,BoardId,CardId,Id,BatchId);
    if Mutation='' then Exit;
  end
  else
  begin
    Deleted:='EXISTS(SELECT 1 FROM _wl_removed_attachments WHERE '+BatchScope+')';
    if Remove then Mutation:=NativeAttachmentRemovalSQL(Scope,BatchId)
    else Mutation:=NativeAttachmentRestoreSQL(BatchScope);
  end;
  if Remove then
  begin
    Guard:=Live;
    Verify:='('+Deleted+') AND NOT '+Live;
  end
  else
  begin
    Guard:=Deleted;
    Verify:=Live+' AND NOT ('+Deleted+')';
  end;
  Guard:=Guard+' AND EXISTS(SELECT 1 FROM cards WHERE id='+Q(CardId)+' AND boardId='+Q(BoardId)+
    ' AND archived=0 AND deletedAt IS NULL)';
  Verify:=Grant+'SELECT CASE WHEN '+Verify+' THEN 1 ELSE json(''Attachment state changed'') END; ';
  RestoreId:='';
  if Direction='restore' then
  begin
    if Length(Db.Query('SELECT 1 WHERE '+Guard+';'))<>1 then Exit;
    RestoreId:=RowId;
  end;
  Before:=TJSONObject.Create(['deleted',True,'name',Name]);
  After:=TJSONObject.Create(['deleted',False,'name',Name]);
  try
    Result:=CommitFieldReplay(Db,UserId,BoardId,'attachment',Id,'lifecycle',RestoreId,
      Guard,Grant+Mutation,StackSql,Verify,Before,After,CardId);
    if not Result then Error:='history-conflict';
  finally Before.Free;After.Free;end;
end;

function ReplayAttachmentName(Db:TWLDb;const UserId,Direction:string;Row:TJSONObject;Readable:THistoryScope; const StackSql:string=''):Integer;
var BoardId,CardId,Id,Scope,Guard,Name,Current,Sql,Grant:string;
    Target,Expected,Value:TJSONData; Rows:TWLRows; Before:TJSONObject;
begin
  BoardId:=Str(Row,'boardId'); CardId:=HistoryRowCard(Row); Id:=Str(Row,'entityId');
  if (CardId='') or (Id='') or (Pos(#0,BoardId+CardId+Id)>0) then Exit(0);
  if not Readable.Readable(Row) or (AttachmentWriteAllowed(Db,UserId,BoardId,CardId,'history:rename-attachment')<>200) then Exit(-1);
  if not CardReplayGrant(Db,UserId,BoardId,CardId,Grant) then Exit(-1);
  Target:=Row.Find('newContent'); Expected:=Row.Find('previousContent');
  if Direction='undo' then begin Target:=Expected; Expected:=Row.Find('newContent');end
  else if (Direction='restore') and not (Target is TJSONObject) then Target:=Expected;
  if not (Target is TJSONObject) or (Str(TJSONObject(Target),'field')<>'name') then Exit(0);
  Value:=TJSONObject(Target).Find('value');
  if not (Value is TJSONString) or not ValidAttachmentStem(Value.AsString) then Exit(0);
  Name:=Value.AsString;
  Scope:='id='+Q(Id)+' AND cardId='+Q(CardId)+' AND boardId='+Q(BoardId)+' AND '+LiveAttachmentSQL(Db)+
    ' AND EXISTS(SELECT 1 FROM cards c WHERE c.id='+Q(CardId)+' AND c.boardId='+Q(BoardId)+' AND c.archived=0 AND c.deletedAt IS NULL)';
  Rows:=Db.Query('SELECT name FROM attachments WHERE '+Scope+';');
  if Length(Rows)<>1 then Exit(0);
  Current:=Rows[0][0];
  if Direction<>'restore' then
  begin
    if not (Expected is TJSONObject) or (Str(TJSONObject(Expected),'field')<>'name') then Exit(0);
    Value:=TJSONObject(Expected).Find('value');
    if not (Value is TJSONString) then Exit(0);
    if Value.AsString<>Current then Exit(-2);
  end;
  Scope:=Scope+' AND name='+Q(Current);
  Guard:='(SELECT count(*) FROM attachments WHERE '+Scope+')=1';
  Sql:=Grant+'UPDATE attachments SET name='+Q(Name)+' WHERE '+Scope+';'+Grant+LineEnding;
  if Direction='restore' then
  begin
    Before:=TJSONObject.Create(['field','name','value',Current]);
    try
      if not RecordHistoryRow(Db,UserId,BoardId,'attachment',Id,'attachments','restored',
        Before,Target,Str(Row,'_id'),UserId,CardId,Guard,Sql) then Exit(-2);
    finally Before.Free;end;
  end
  else if not Db.Exec('BEGIN IMMEDIATE;'+LineEnding+'SELECT CASE WHEN '+Guard+
    ' THEN 1 ELSE json(''Attachment name changed'') END;'+LineEnding+Sql+StackSql+Grant+'COMMIT;') then
  begin Db.Exec('ROLLBACK;');Exit(-2);end;
  Result:=1;
end;

// Replay may restore or remove children, but must keep their cards and
// current list permissions intact through the entire transaction.
function ReplayCardGuard(Db:TWLDb;const UserId,BoardId,CardId:string;out Assertion:string;const Author:string=''):Boolean;
var Permission,Admin,ListId,LaneId:string;
begin
  if Author<>'' then Result:=CardCommentPermission(Db,UserId,BoardId,CardId,ListId,LaneId,Permission)
  else Result:=StoredCardPermission(Db,UserId,BoardId,CardId,False,Permission);
  if Result and (Author<>'') and (Author<>UserId) then
  begin
    Result:=CommentModerationPermission(Db,UserId,BoardId,Admin);
    if Result then Permission:='('+Permission+') AND ('+Admin+')';
  end;
  if Result then Assertion:='SELECT CASE WHEN '+Permission+
    ' THEN 1 ELSE json(''History card permission changed'') END; ';
end;

function CommitChildReplay(Db:TWLDb;const UserId,BoardId,CardId,Entity,Id,Group,RowId,
  Direction,Permission,Guard,Mutation,StackSql,Verify:string;Content:TJSONObject):Integer;
var RestoreId:string;
begin
  RestoreId:='';
  if Direction='restore' then
  begin
    if Length(Db.Query('SELECT 1 WHERE '+Guard+';'))<>1 then Exit(0);
    RestoreId:=RowId;
  end;
  if not CommitFieldReplay(Db,UserId,BoardId,Entity,Id,Group,RestoreId,
    Guard,Permission+Mutation,StackSql,Permission+'SELECT CASE WHEN '+Verify+
    ' THEN 1 ELSE json(''Card child changed'') END; ',nil,Content,CardId) then Exit(-2);
  Result:=1;
end;

function ReplayCommentLifecycle(Db:TWLDb;const UserId,BoardId,CardId,CommentId,RowId:string;Content:TJSONObject;const Direction:string;Remove,Added:Boolean; const StackSql:string):Integer;
var Doc:TJSONData; Snapshot:TJSONObject; Author, Text, Created, Modified, Parent, Scope, MatchComment, Permission, Guard, Mutation, Verify:string;
begin
  Doc:=Content.Find('document');
  if not (Doc is TJSONObject) then Exit(0);
  Snapshot:=TJSONObject(Doc);
  if (Str(Snapshot,'_id')<>CommentId) or (Str(Snapshot,'boardId')<>BoardId) or (Str(Snapshot,'cardId')<>CardId) then Exit(0);
  Author:=Str(Snapshot,'userId'); Text:=Str(Snapshot,'text');
  Parent:=Str(Snapshot,'parentId'); Created:=Str(Snapshot,'createdAt'); Modified:=Str(Snapshot,'modifiedAt');
  if (Author='') or (Text='') or (Pos(#0,Author+Text+Parent+Created+Modified)>0) then Exit(0);
  if not ReplayCardGuard(Db,UserId,BoardId,CardId,Permission,Author) then Exit(-1);
  Scope:='id='+Q(CardId)+' AND boardId='+Q(BoardId)+' AND deletedAt IS NULL';
  if Remove then
  begin
    MatchComment:='id='+Q(CommentId)+' AND boardId='+Q(BoardId)+' AND cardId='+Q(CardId)+
      ' AND userId='+Q(Author)+' AND text='+Q(Text)+' AND COALESCE(parentId,'''')='+Q(Parent)+
      ' AND EXISTS(SELECT 1 FROM cards WHERE '+Scope+')';
    if Added then MatchComment:=MatchComment+' AND NOT EXISTS(SELECT 1 FROM card_comments reply WHERE '+
      'reply.boardId='+Q(BoardId)+' AND reply.cardId='+Q(CardId)+' AND reply.parentId='+Q(CommentId)+')';
    if Created<>'' then MatchComment:=MatchComment+' AND createdAt='+Q(Created);
    if Modified='' then Modified:=Created;
    if Modified<>'' then MatchComment:=MatchComment+' AND modifiedAt='+Q(Modified);
    Guard:='EXISTS(SELECT 1 FROM card_comments WHERE '+MatchComment+')';
    Mutation:='DELETE FROM card_comments WHERE '+MatchComment+'; ';
    Verify:='NOT EXISTS(SELECT 1 FROM card_comments WHERE id='+Q(CommentId)+')';
  end
  else
  begin
    if Created='' then Created:=NowIso;
    if Modified='' then Modified:=Created;
    Guard:='EXISTS(SELECT 1 FROM cards WHERE '+Scope+
      ') AND NOT EXISTS(SELECT 1 FROM card_comments WHERE id='+Q(CommentId)+')';
    Mutation:='INSERT INTO card_comments(id,boardId,cardId,userId,text,parentId,createdAt,modifiedAt) VALUES('+
      Q(CommentId)+','+Q(BoardId)+','+Q(CardId)+','+Q(Author)+','+Q(Text)+','+Q(Parent)+','+Q(Created)+','+Q(Modified)+'); ';
    Verify:='EXISTS(SELECT 1 FROM card_comments WHERE id='+Q(CommentId)+' AND boardId='+Q(BoardId)+
      ' AND cardId='+Q(CardId)+' AND userId='+Q(Author)+' AND text='+Q(Text)+' AND COALESCE(parentId,'''')='+Q(Parent)+')';
  end;
  Result:=CommitChildReplay(Db,UserId,BoardId,CardId,'comment',CommentId,'comments',RowId,
    Direction,Permission,Guard,Mutation,StackSql,Verify,Content);
end;

function ReplayChecklistLifecycle(Db: TWLDb; const UserId, BoardId, CardId, ChecklistId, RowId: string;
  Content: TJSONObject; const Direction: string; Remove, Added: Boolean; const StackSql:string): Integer;
var Value: TJSONData; Saved, Item: TJSONObject; Items: TJSONArray;
  Stamp, Created, Due, Finished, ResetInterval, LastReset, ItemId, Assignee, Statement, Permission, Scope, ChecklistMatch, ItemScope, ItemMatch, Guards, ActiveAssignee, Guard, Verify: string; I, ItemCount: Integer;

  function OptionalDate(Value: TJSONData; out Literal: string): Boolean;
  begin
    Literal:='NULL';
    Result:=(Value=nil) or CardDateSql(Value,Literal);
  end;

  function ReadDates(Doc: TJSONObject; out Created, Due: string): Boolean;
  begin
    Result:=OptionalDate(Doc.Find('createdAt'),Created) and OptionalDate(Doc.Find('dueAt'),Due);
  end;

  function ValidDocument(Doc: TJSONObject): Boolean;
  var Sort: TJSONData;
  begin
    Sort:=Doc.Find('sort');
    Result:=(Sort<>nil) and (Sort.JSONType=jtNumber) and (Trim(Str(Doc,'title'))<>'') and
      (Pos(#0,Str(Doc,'title'))=0) and (Str(Doc,'cardId')=CardId) and
      ((Str(Doc,'boardId')='') or (Str(Doc,'boardId')=BoardId));
  end;

begin
  Value:=Content.Find('document');
  if not (Value is TJSONObject) then Exit(0);
  Saved:=TJSONObject(Value);
  Value:=Saved.Find('items');
  if (not Added and not (Value is TJSONArray)) or (Str(Saved,'_id')<>ChecklistId) or not ValidDocument(Saved) then Exit(0);
  Items:=nil; ItemCount:=0;
  if Value is TJSONArray then
  begin Items:=TJSONArray(Value); ItemCount:=Items.Count; end;
  if not ReadDates(Saved,Created,Due) or not OptionalDate(Saved.Find('finishedAt'),Finished) or
    not OptionalDate(Saved.Find('lastResetAt'),LastReset) then Exit(0);
  ResetInterval:='NULL';
  if Str(Saved,'resetInterval')<>'' then ResetInterval:=Q(Str(Saved,'resetInterval'));
  Stamp:=Q(NowIso);
  Scope:='id='+Q(CardId)+' AND boardId='+Q(BoardId)+' AND deletedAt IS NULL';
  if not ReplayCardGuard(Db,UserId,BoardId,CardId,Permission) then Exit(-1);
  Statement:='';
  Guard:='EXISTS(SELECT 1 FROM cards WHERE '+Scope+')';
  ChecklistMatch:='id='+Q(ChecklistId)+' AND boardId='+Q(BoardId)+' AND cardId='+Q(CardId);
  ItemScope:='checklistId='+Q(ChecklistId);
  ChecklistMatch:=ChecklistMatch+' AND title='+Q(Str(Saved,'title'))+
    ' AND sort='+CanonicalHistoryValue(Saved.Find('sort'))+' AND dueAt IS '+Due+' AND finishedAt IS '+Finished+
    ' AND COALESCE(hideCheckedChecklistItems,0)='+IntToStr(Ord(Saved.Get('hideCheckedChecklistItems',False)))+
    ' AND COALESCE(hideAllChecklistItems,0)='+IntToStr(Ord(Saved.Get('hideAllChecklistItems',False)))+
    ' AND COALESCE(showChecklistAtMinicard,0)='+IntToStr(Ord(Saved.Get('showChecklistAtMinicard',False)));
  if Saved.Find('resetInterval')<>nil then ChecklistMatch:=ChecklistMatch+' AND resetInterval IS '+ResetInterval;
  if Saved.Find('lastResetAt')<>nil then ChecklistMatch:=ChecklistMatch+' AND lastResetAt IS '+LastReset;
  if Created<>'NULL' then ChecklistMatch:=ChecklistMatch+' AND createdAt IS '+Created;
  Guards:='EXISTS(SELECT 1 FROM checklists WHERE '+ChecklistMatch+') AND '+
    '(SELECT count(*) FROM checklist_items WHERE '+ItemScope+')='+IntToStr(ItemCount);
  if not Remove then
    Statement:=Statement+'INSERT INTO checklists(id,boardId,cardId,title,sort,createdAt,modifiedAt,dueAt,finishedAt,'+
      'hideCheckedChecklistItems,hideAllChecklistItems,showChecklistAtMinicard,resetInterval,lastResetAt) VALUES('+
      Q(ChecklistId)+','+Q(BoardId)+','+Q(CardId)+','+Q(Str(Saved,'title'))+','+
      CanonicalHistoryValue(Saved.Find('sort'))+',COALESCE('+Created+','+Stamp+'),'+Stamp+','+Due+','+Finished+','+
      IntToStr(Ord(Saved.Get('hideCheckedChecklistItems',False)))+','+
      IntToStr(Ord(Saved.Get('hideAllChecklistItems',False)))+','+
      IntToStr(Ord(Saved.Get('showChecklistAtMinicard',False)))+','+ResetInterval+','+LastReset+'); ';
  for I:=0 to ItemCount-1 do
  begin
    if not (Items.Items[I] is TJSONObject) then Exit(0);
    Item:=TJSONObject(Items.Items[I]);
    ItemId:=Str(Item,'_id');
    Assignee:=Str(Item,'assigneeId');
    if (ItemId='') or (Pos(#0,ItemId+Assignee)>0) or (Str(Item,'checklistId')<>ChecklistId) or
      not ValidDocument(Item) or not ReadDates(Item,Created,Due) then Exit(0);
    ActiveAssignee:='(SELECT userId FROM board_members WHERE boardId='+Q(BoardId)+
      ' AND userId='+Q(Assignee)+' AND isActive=1)';
    ItemMatch:=ItemScope+' AND id='+Q(ItemId)+' AND boardId='+Q(BoardId)+' AND cardId='+Q(CardId)+
      ' AND title='+Q(Str(Item,'title'))+' AND sort='+CanonicalHistoryValue(Item.Find('sort'))+
      ' AND isFinished='+IntToStr(Ord(Item.Get('isFinished',False)))+' AND createdAt IS '+Created+
      ' AND dueAt IS '+Due+' AND assigneeId IS '+ActiveAssignee;
    Guards:=Guards+' AND EXISTS(SELECT 1 FROM checklist_items WHERE '+ItemMatch+')';
    if not Remove then
      Statement:=Statement+
        'INSERT INTO checklist_items(id,boardId,cardId,checklistId,title,sort,isFinished,createdAt,dueAt,assigneeId,modifiedAt) VALUES('+
        Q(ItemId)+','+Q(BoardId)+','+Q(CardId)+','+Q(ChecklistId)+','+Q(Str(Item,'title'))+','+
        CanonicalHistoryValue(Item.Find('sort'))+','+IntToStr(Ord(Item.Get('isFinished',False)))+','+Created+','+Due+
        ','+ActiveAssignee+','+Stamp+'); ';
  end;
  Verify:='NOT EXISTS(SELECT 1 FROM checklists WHERE id='+Q(ChecklistId)+
    ') AND NOT EXISTS(SELECT 1 FROM checklist_items WHERE '+ItemScope+')';
  if Remove then
  begin
    Guard:=Guard+' AND '+Guards;
    Statement:='DELETE FROM checklist_items WHERE '+ItemScope+'; DELETE FROM checklists WHERE '+ChecklistMatch+'; ';
  end
  else
  begin
    Guard:=Guard+' AND '+Verify;
    Verify:=Guards;
  end;
  Result:=CommitChildReplay(Db,UserId,BoardId,CardId,'checklist',ChecklistId,'checklists',RowId,
    Direction,Permission,Guard,Statement,StackSql,Verify,Content);
end;

function ReplayChecklistItemLifecycle(Db: TWLDb; const UserId, BoardId, CardId, ItemId, RowId: string;
  Content: TJSONObject; const Direction: string; Remove: Boolean; const StackSql:string): Integer;
var Document, Value: TJSONData; Saved: TJSONObject; ChecklistId, Title, Assignee, Created, Due, Permission, Scope, MatchItem, ActiveAssignee, Guard, Mutation, Verify: string;
  SortOrder: Double;
begin
  Document := Content.Find('document');
  if not (Document is TJSONObject) then Exit(0);
  Saved := TJSONObject(Document);
  ChecklistId := Str(Saved, 'checklistId');
  Title := Str(Saved, 'title');
  if (Str(Saved, '_id') <> ItemId) or (Str(Saved, 'cardId') <> CardId) or
    ((Str(Saved, 'boardId') <> '') and (Str(Saved, 'boardId') <> BoardId)) or
    (ChecklistId = '') or (Trim(Title) = '') or (Pos(#0, ChecklistId + Title) > 0) then Exit(0);
  Value := Saved.Find('sort');
  if (Value = nil) or (Value.JSONType <> jtNumber) then Exit(0);
  SortOrder := Value.AsFloat;
  if IsNan(SortOrder) or IsInfinite(SortOrder) then Exit(0);
  Created := 'NULL';
  Due := 'NULL';
  Value := Saved.Find('createdAt');
  if (Value <> nil) and not CardDateSql(Value, Created) then Exit(0);
  Value := Saved.Find('dueAt');
  if (Value <> nil) and not CardDateSql(Value, Due) then Exit(0);
  Assignee := Str(Saved, 'assigneeId');
  if Pos(#0, Assignee) > 0 then Exit(0);
  Scope := 'l.id=' + Q(ChecklistId) + ' AND l.cardId=' + Q(CardId) + ' AND (l.boardId IS NULL OR l.boardId=' +
    Q(BoardId) + ') AND c.boardId=' + Q(BoardId) + ' AND c.deletedAt IS NULL';
  ActiveAssignee := '(SELECT userId FROM board_members WHERE boardId=' + Q(BoardId) +
    ' AND userId=' + Q(Assignee) + ' AND isActive=1)';
  if not ReplayCardGuard(Db,UserId,BoardId,CardId,Permission) then Exit(-1);
  MatchItem := 'id=' + Q(ItemId) + ' AND boardId=' + Q(BoardId) + ' AND cardId=' + Q(CardId) +
      ' AND checklistId=' + Q(ChecklistId) + ' AND title=' + Q(Title) +
      ' AND sort=' + CanonicalHistoryValue(Saved.Find('sort')) +
      ' AND isFinished=' + IntToStr(Ord(Saved.Get('isFinished', False))) +
      ' AND createdAt IS ' + Created + ' AND dueAt IS ' + Due + ' AND assigneeId IS ' + ActiveAssignee +
      ' AND EXISTS(SELECT 1 FROM checklists l JOIN cards c ON c.id=l.cardId WHERE ' + Scope + ')';
  Guard:='EXISTS(SELECT 1 FROM checklists l JOIN cards c ON c.id=l.cardId WHERE '+Scope+')';
  Verify:='NOT EXISTS(SELECT 1 FROM checklist_items WHERE id='+Q(ItemId)+')';
  if Remove then
  begin
    Guard:=Guard+' AND EXISTS(SELECT 1 FROM checklist_items WHERE '+MatchItem+')';
    Mutation:='DELETE FROM checklist_items WHERE '+MatchItem+'; ';
  end
  else
  begin
    Guard:=Guard+' AND '+Verify;
    Verify:='EXISTS(SELECT 1 FROM checklist_items WHERE '+MatchItem+')';
    Mutation:=
    'INSERT INTO checklist_items(id,boardId,cardId,checklistId,title,sort,isFinished,createdAt,dueAt,assigneeId,modifiedAt) VALUES(' +
    Q(ItemId) + ',' + Q(BoardId) + ',' + Q(CardId) + ',' + Q(ChecklistId) + ',' + Q(Title) + ',' +
    CanonicalHistoryValue(Saved.Find('sort')) + ',' + IntToStr(Ord(Saved.Get('isFinished', False))) + ',' +
    Created + ',' + Due + ',' + ActiveAssignee + ',' + Q(NowIso) + '); ';
  end;
  Result:=CommitChildReplay(Db,UserId,BoardId,CardId,'checklistItem',ItemId,'checklists',RowId,
    Direction,Permission,Guard,Mutation,StackSql,Verify,Content);
end;

function ReplayChecklistTextHistory(Db: TWLDb; const UserId, BoardId, CardId, ChecklistId: string;
  Row: TJSONObject; Content, Expected: TJSONData; const Direction: string; const StackSql:string): Integer;
var Target, Source: TChecklistTextEntries;
    Before, Entry, Live: TJSONObject;
    Values: TJSONArray;
    Items: TWLRows;
    i: Integer;
    Scope, Guard, Permission, CheckSql, WriteSql, Query, Stamp, Id, CardFilter, RestoreId, Verify: string;
    TargetSort, TargetFinished, TargetTitle, TargetCreated, TargetDue, TargetAssignee, TargetBoard: string;
    SourceSort, SourceFinished, SourceTitle, SourceCreated, SourceDue, SourceAssignee, SourceBoard: string;

  function TextLiteral(Value: TJSONData; out Literal: string): Boolean;
  begin
    Literal := 'NULL';
    if (Value = nil) or (Value.JSONType = jtNull) then Exit(True);
    Result := (Value.JSONType = jtString) and (Pos(#0, Value.AsString) = 0);
    if Result then Literal := Q(Value.AsString);
  end;

  function DateLiteral(Value: TJSONData; out Literal: string): Boolean;
  var Millis: Int64;
  begin
    Literal := 'NULL';
    if (Value = nil) or (Value.JSONType = jtNull) then Exit(True);
    if Value.JSONType = jtNumber then
    begin
      if not HistoryDateMillis(Value, Millis) then Exit(False);
      Exit(CardDateSql(Value, Literal));
    end;
    Result := CardDateSql(Value, Literal);
  end;

  function Literals(const Item: TChecklistTextEntry; out Sort, Finished, Title, Created, Due, Assignee, Board: string): Boolean;
  var Value: TJSONData;
  begin
    Result := False;
    if Item.Value = nil then Exit(True);
    Sort := CanonicalHistoryValue(Item.Value.Find('sort'));
    Finished := '0';
    Value := Item.Value.Find('isFinished');
    if (Value <> nil) and Value.AsBoolean then Finished := '1';
    if not Item.Lifecycle then Exit(True);
    Result := TextLiteral(Item.Value.Find('title'), Title) and
      TextLiteral(Item.Value.Find('assigneeId'), Assignee) and TextLiteral(Item.Value.Find('boardId'), Board) and
      DateLiteral(Item.Value.Find('createdAt'), Created) and DateLiteral(Item.Value.Find('dueAt'), Due);
  end;

  function SameDue(const Literal: string): string;
  begin
    Result := '(dueAt IS ' + Literal + ' OR julianday(dueAt)=julianday(' + Literal + '))';
  end;

  function Require(const Predicate: string): string;
  begin
    // The sqlite3 CLI applies .bail between input lines. Give every guard
    // its own line so a failed SELECT cannot reach writes on the same line.
    Result := 'SELECT CASE WHEN ' + Predicate + ' THEN 1 ELSE json(''Checklist History conflict'') END;' + LineEnding;
  end;

begin
  Result := 0;
  if not ReadChecklistTextEntries(Content, BoardId, CardId, ChecklistId, Target) then Exit;
  if Direction <> 'restore' then
  begin
    if not ReadChecklistTextEntries(Expected, BoardId, CardId, ChecklistId, Source) or
      (Length(Source) <> Length(Target)) then Exit;
    for i := 0 to High(Target) do
      if (Source[i].Id <> Target[i].Id) or (Source[i].Lifecycle <> Target[i].Lifecycle) then Exit;
  end;
  CardFilter := 'c.id=' + Q(CardId) + ' AND c.boardId=' + Q(BoardId) + ' AND c.archived=0 AND c.deletedAt IS NULL';
  Scope := 'l.id=' + Q(ChecklistId) + ' AND l.cardId=c.id AND (l.boardId IS NULL OR l.boardId=' + Q(BoardId) + ')';
  Query := 'SELECT 1 FROM checklists l JOIN cards c ON ' + CardFilter + ' WHERE ' + Scope;
  if Length(Db.Query(Query + ';')) <> 1 then Exit;
  if not ReplayCardGuard(Db,UserId,BoardId,CardId,Permission) then Exit(-1);
  CheckSql := Require('EXISTS(' + Query + ')');
  Verify := Permission + Require('EXISTS(' + Query + ')');
  WriteSql := '';
  Stamp := Q(NowIso);
  Before := TJSONObject.Create(['field', ChecklistTextHistoryField]);
  try
    Values := TJSONArray.Create;
    Before.Add('value', Values);
    for i := 0 to High(Target) do
    begin
      Id := Q(Target[i].Id);
      Scope := 'id=' + Id + ' AND checklistId=' + Q(ChecklistId) + ' AND cardId=' + Q(CardId) +
        ' AND (boardId IS NULL OR boardId=' + Q(BoardId) + ')';
      Items := Db.Query('SELECT id,quote(title),quote(sort),quote(COALESCE(isFinished,0)),quote(createdAt),quote(dueAt),' +
        'quote(assigneeId),quote(boardId),quote(modifiedAt),title,sort,COALESCE(isFinished,0),createdAt,dueAt,assigneeId,boardId ' +
        'FROM checklist_items WHERE ' + Scope + ';');
      if not Literals(Target[i], TargetSort, TargetFinished, TargetTitle, TargetCreated, TargetDue, TargetAssignee, TargetBoard) then Exit;
      if Target[i].Value = nil then
        Verify := Verify + Require('NOT EXISTS(SELECT 1 FROM checklist_items WHERE id=' + Id + ')')
      else
      begin
        Guard := Scope + ' AND sort=' + TargetSort + ' AND COALESCE(isFinished,0)=' + TargetFinished;
        if Target[i].Lifecycle then Guard := Guard + ' AND title IS ' + TargetTitle + ' AND ' +
          SameDue(TargetDue) + ' AND assigneeId IS ' + TargetAssignee + ' AND boardId IS ' + TargetBoard;
        Verify := Verify + Require('EXISTS(SELECT 1 FROM checklist_items WHERE ' + Guard + ')');
      end;
      if Direction <> 'restore' then
      begin
        if not Literals(Source[i], SourceSort, SourceFinished, SourceTitle, SourceCreated, SourceDue, SourceAssignee, SourceBoard) then Exit;
        if Source[i].Value = nil then
          CheckSql := CheckSql + Require('NOT EXISTS(SELECT 1 FROM checklist_items WHERE id=' + Id + ')')
        else
        begin
          Guard := Scope + ' AND sort=' + SourceSort + ' AND COALESCE(isFinished,0)=' + SourceFinished;
          if Source[i].Lifecycle then Guard := Guard + ' AND title IS ' + SourceTitle + ' AND ' +
            SameDue(SourceDue) + ' AND assigneeId IS ' + SourceAssignee + ' AND boardId IS ' + SourceBoard;
          CheckSql := CheckSql + Require('EXISTS(SELECT 1 FROM checklist_items WHERE ' + Guard + ')');
        end;
      end;
      Entry := TJSONObject.Create(['id', Target[i].Id, 'title', Target[i].Title, 'lifecycle', Target[i].Lifecycle]);
      Values.Add(Entry);
      if Length(Items) = 0 then
      begin
        Entry.Add('value', TJSONNull.Create);
        if not Target[i].Lifecycle then Exit(-2);
        CheckSql := CheckSql + Require('NOT EXISTS(SELECT 1 FROM checklist_items WHERE id=' + Id + ')');
        if Target[i].Value <> nil then
          WriteSql := WriteSql + 'INSERT INTO checklist_items(id,checklistId,cardId,boardId,title,sort,isFinished,createdAt,dueAt,assigneeId,modifiedAt) VALUES(' +
            Id + ',' + Q(ChecklistId) + ',' + Q(CardId) + ',' + TargetBoard + ',' + TargetTitle + ',' + TargetSort + ',' +
            TargetFinished + ',' + TargetCreated + ',' + TargetDue + ',' + TargetAssignee + ',' + Stamp + ');' + LineEnding;
        Continue;
      end;
      Live := TJSONObject.Create;
      Entry.Add('value', Live);
      Live.Add('sort', GetJSON(Items[0][10]));
      Live.Add('isFinished', Items[0][11] = '1');
      if Target[i].Lifecycle then
      begin
        Live.Add('_id', Target[i].Id);
        Live.Add('cardId', CardId);
        Live.Add('checklistId', ChecklistId);
        Live.Add('title', Items[0][9]);
        if Items[0][12] <> '' then Live.Add('createdAt', Items[0][12]);
        if Items[0][13] <> '' then Live.Add('dueAt', Items[0][13]);
        if Items[0][14] <> '' then Live.Add('assigneeId', Items[0][14]);
        if Items[0][15] <> '' then Live.Add('boardId', Items[0][15]);
      end;
      Guard := Scope + ' AND title IS ' + Items[0][1] + ' AND sort IS ' + Items[0][2] +
        ' AND COALESCE(isFinished,0) IS ' + Items[0][3] + ' AND createdAt IS ' + Items[0][4] +
        ' AND dueAt IS ' + Items[0][5] + ' AND assigneeId IS ' + Items[0][6] + ' AND boardId IS ' +
        Items[0][7] + ' AND modifiedAt IS ' + Items[0][8];
      CheckSql := CheckSql + Require('EXISTS(SELECT 1 FROM checklist_items WHERE ' + Guard + ')');
      if not Target[i].Lifecycle then
        WriteSql := WriteSql + 'UPDATE checklist_items SET sort=' + TargetSort + ',isFinished=' + TargetFinished +
          ',modifiedAt=' + Stamp + ' WHERE ' + Scope + ';' + LineEnding
      else if Target[i].Value = nil then
        WriteSql := WriteSql + 'DELETE FROM checklist_items WHERE ' + Scope + ';' + LineEnding
      else
        CheckSql := CheckSql + Require('EXISTS(SELECT 1 FROM checklist_items WHERE ' + Scope + ' AND title IS ' +
          TargetTitle + ' AND sort=' + TargetSort + ' AND COALESCE(isFinished,0)=' + TargetFinished +
          ' AND ' + SameDue(TargetDue) + ' AND assigneeId IS ' + TargetAssignee + ' AND boardId IS ' + TargetBoard + ')');
    end;
    RestoreId := '';
    if Direction = 'restore' then RestoreId := Str(Row, '_id');
    if not CommitFieldReplay(Db, UserId, BoardId, 'checklist', ChecklistId, 'checklists', RestoreId,
      '1', Permission + CheckSql + WriteSql, StackSql, Verify, Before, Content, CardId) then Exit(-2);
    Result := 1;
  finally
    Before.Free;
  end;
end;

function ReplayChecklistCard(Db:TWLDb; const UserId,BoardId,ChecklistId,Direction:string;
  Row:TJSONObject; Readable:THistoryScope; const StackSql:string):Integer;
var Source,Destination:TJSONData; SourceCard,DestinationCard,Error,RestoreId:string; Tenant:TWLTenant;

  function ReadCard(Snapshot:TJSONData; out CardId:string):Integer;
  var ScopeRow:TJSONObject;
  begin
    if not (Snapshot is TJSONObject) or (Str(TJSONObject(Snapshot),'field')<>'checklistCard') then Exit(0);
    CardId:=Str(TJSONObject(Snapshot),'value');
    if (CardId='') or (Pos(#0,CardId)>0) then Exit(0);
    ScopeRow:=TJSONObject.Create(['boardId',BoardId,'cardId',CardId]);
    try
      if not Readable.Readable(ScopeRow) then Exit(-1);
    finally ScopeRow.Free;end;
    if not ChecklistListAllowsWrite(Db,nil,UserId,BoardId,CardId,'history:checklist-card') then Exit(-1);
    Result:=1;
  end;

begin
  Source:=Row.Find('previousContent'); Destination:=Row.Find('newContent');
  if Direction='undo' then
  begin Source:=Row.Find('newContent'); Destination:=Row.Find('previousContent'); end;
  Result:=ReadCard(Source,SourceCard);
  if Result<>1 then Exit;
  Result:=ReadCard(Destination,DestinationCard);
  if Result<>1 then Exit;
  if SourceCard=DestinationCard then Exit(0);
  Tenant:=Default(TWLTenant); Tenant.Db:=Db;
  RestoreId:='';
  if Direction='restore' then RestoreId:=Str(Row,'_id');
  case TransferViewChecklist(Tenant,UserId,BoardId,SourceCard,ChecklistId,BoardId,DestinationCard,False,Error,False,StackSql,RestoreId) of
    200: Result:=1;
    403: Result:=-1;
    else Result:=-2;
  end;
end;

function ReplayChecklistItemPosition(Db:TWLDb; const UserId,BoardId,ItemId,Direction:string;
  Row:TJSONObject; Readable:THistoryScope; const StackSql:string):Integer;
var SourceCard,DestinationCard,SourceList,DestinationList,SourceSort,DestinationSort,Scope,Guard,SourceGuard,TargetGuard,Mutation,Verify,RestoreId:string;
  Source,Destination:TJSONData;

  function ReadPosition(Snapshot:TJSONData; out CardId,ChecklistId,Sort:string):Integer;
  var Value, Number:TJSONData; Position, ScopeRow:TJSONObject;
  begin
    if not (Snapshot is TJSONObject) or (Str(TJSONObject(Snapshot),'field')<>'checklistPosition') then Exit(0);
    Value:=TJSONObject(Snapshot).Find('value');
    if not (Value is TJSONObject) then Exit(0);
    Position:=TJSONObject(Value);
    CardId:=Str(Position,'cardId'); ChecklistId:=Str(Position,'checklistId'); Number:=Position.Find('sort');
    if (CardId='') or (ChecklistId='') or (Pos(#0,CardId+ChecklistId)>0) or (Number=nil) or
      (Number.JSONType<>jtNumber) or IsNan(Number.AsFloat) or IsInfinite(Number.AsFloat) then Exit(0);
    Sort:=CanonicalHistoryValue(Number);
    ScopeRow:=TJSONObject.Create(['boardId',BoardId,'cardId',CardId]);
    try
      if not Readable.Readable(ScopeRow) then Exit(-1);
    finally ScopeRow.Free;end;
    if not ChecklistListAllowsWrite(Db,nil,UserId,BoardId,CardId,'history:checklist-position') then Exit(-1);
    Result:=1;
  end;

  function ChecklistExists(const CardId,ChecklistId:string):string;
  begin
    Result:='EXISTS(SELECT 1 FROM checklists l JOIN cards c ON c.id=l.cardId WHERE l.id='+Q(ChecklistId)+
      ' AND l.cardId='+Q(CardId)+' AND (l.boardId IS NULL OR l.boardId='+Q(BoardId)+') AND c.boardId='+Q(BoardId)+
      ' AND c.deletedAt IS NULL AND c.archived=0 AND c.type<>''cardType-linkedCard'')';
  end;

begin
  Source:=Row.Find('previousContent'); Destination:=Row.Find('newContent');
  if Direction='undo' then
  begin Source:=Row.Find('newContent'); Destination:=Row.Find('previousContent'); end;
  Result:=ReadPosition(Source,SourceCard,SourceList,SourceSort);
  if Result<>1 then Exit;
  Result:=ReadPosition(Destination,DestinationCard,DestinationList,DestinationSort);
  if Result<>1 then Exit;
  if not ReplayCardGuard(Db,UserId,BoardId,SourceCard,SourceGuard) or
    not ReplayCardGuard(Db,UserId,BoardId,DestinationCard,TargetGuard) then Exit(-1);
  Scope:='id='+Q(ItemId)+' AND cardId='+Q(SourceCard)+' AND checklistId='+Q(SourceList)+' AND sort='+SourceSort+
    ' AND (boardId IS NULL OR boardId='+Q(BoardId)+')';
  Guard:=ChecklistExists(SourceCard,SourceList)+' AND '+ChecklistExists(DestinationCard,DestinationList);
  Verify:=SourceGuard+TargetGuard+'SELECT CASE WHEN '+Guard+
    ' AND EXISTS(SELECT 1 FROM checklist_items WHERE id='+Q(ItemId)+' AND cardId='+Q(DestinationCard)+
    ' AND checklistId='+Q(DestinationList)+' AND sort='+DestinationSort+
    ' AND (boardId IS NULL OR boardId='+Q(BoardId)+')) THEN 1 ELSE json(''Checklist item move failed'') END; ';
  Guard:=Guard+' AND EXISTS(SELECT 1 FROM checklist_items WHERE '+Scope+')';
  Mutation:=SourceGuard+TargetGuard+'UPDATE checklist_items SET cardId='+Q(DestinationCard)+
    ',checklistId='+Q(DestinationList)+',sort='+DestinationSort+',modifiedAt='+Q(NowIso)+' WHERE '+Scope+'; ';
  RestoreId:='';
  if Direction='restore' then RestoreId:=Str(Row,'_id');
  if not CommitFieldReplay(Db,UserId,BoardId,'checklistItem',ItemId,'checklists',RestoreId,
    Guard,Mutation,StackSql,Verify,Source,Destination,DestinationCard) then Exit(-2);
  Result:=1;
end;

function RestoreChildField(Db: TWLDb; const UserId: string; Row: TJSONObject; Readable: THistoryScope; const Direction: string = 'restore'; const StackSql:string=''): Integer;
var Content, Value, Expected: TJSONData; BoardId, CardId, EntityId, EntityType, Group, Field, TableName, Scope, CurrentValue, OldValue, NewValue, ExpectedDate: string;
  Items: TWLRows; Before: TJSONObject; Stamp: TDateTime; OldSort: Double; Decimal: TFormatSettings;
  Normalized: TJSONObject; MissingSide, Permission, Author, Guard, Mutation, Verify, RestoreId: string;
begin
  BoardId := Str(Row, 'boardId');
  if not Readable.Readable(Row) or not BoardCanWrite(Db, UserId, BoardId) then Exit(-1);
  CardId := HistoryRowCard(Row);
  EntityId := Str(Row, 'entityId');
  EntityType := Str(Row, 'entityType');
  Group := Str(Row, 'group');
  if (CardId = '') or (EntityId = '') or (Pos(#0, BoardId + CardId + EntityId) > 0) then Exit(0);
  // Replay legacy checklist field changes as field edits, keeping the signed
  // row unchanged and separate from whole checklist creation or removal.
  if (Direction <> 'restore') and (Group = 'checklists') and
    MatchStr(EntityType, ['checklist', 'checklistItem']) and MatchStr(Str(Row,'changeType'), ['added','removed']) then
  begin
    MissingSide := IfThen(Str(Row,'changeType')='added','previousContent','newContent');
    Content := Row.Find(IfThen(MissingSide='previousContent','newContent','previousContent'));
    if Content is TJSONObject then Field := Str(TJSONObject(Content),'field') else Field := '';
    if ((Field='dueAt') or
      ((EntityType='checklistItem') and MatchStr(Field,['assigneeId','isFinished'])) or
      ((EntityType='checklist') and MatchStr(Field,['resetInterval','hideCheckedChecklistItems',
        'hideAllChecklistItems','showChecklistAtMinicard']))) and
      ((Row.Find(MissingSide)=nil) or (Row.Find(MissingSide) is TJSONNull)) then
    begin
      Normalized := TJSONObject(Row.Clone);
      try
        Normalized.Strings['changeType'] := 'edited';
        if Normalized.Find(MissingSide)<>nil then Normalized.Delete(MissingSide);
        case Field of
          'dueAt', 'assigneeId': Value := TJSONNull.Create;
          'resetInterval': Value := TJSONString.Create('none');
          else Value := TJSONBoolean.Create(False);
        end;
        Normalized.Add(MissingSide,TJSONObject.Create(['field',Field,'value',Value]));
        Exit(RestoreChildField(Db,UserId,Normalized,Readable,Direction,StackSql));
      finally
        Normalized.Free;
      end;
    end;
  end;
  Content := Row.Find('newContent');
  Expected := Row.Find('previousContent');
  if Direction = 'undo' then
  begin
    Content := Expected;
    Expected := Row.Find('newContent');
  end
  else if not (Content is TJSONObject) and ((Direction = 'restore') or
    ((Direction = 'redo') and (Str(Row, 'changeType') = 'removed') and
      ((((EntityType = 'checklistItem') or (EntityType = 'checklist')) and (Group = 'checklists')) or
       ((EntityType = 'comment') and (Group = 'comments'))))) then Content := Expected;
  if (EntityType='comment') and (Group='comments') and (Str(Row,'changeType')='added') and (Direction<>'restore') then
  begin
    Content:=Row.Find('newContent');
    if not (Content is TJSONObject) then Exit(0);
    Exit(ReplayCommentLifecycle(Db,UserId,BoardId,CardId,EntityId,Str(Row,'_id'),TJSONObject(Content),
      Direction,Direction='undo',True,StackSql));
  end;
  if (EntityType='checklistItem') and (Group='checklists') and (Str(Row,'changeType')='added') and (Direction<>'restore') then
  begin
    Content:=Row.Find('newContent');
    if not (Content is TJSONObject) then Exit(0);
    Exit(ReplayChecklistItemLifecycle(Db,UserId,BoardId,CardId,EntityId,Str(Row,'_id'),TJSONObject(Content),
      Direction,Direction='undo',StackSql));
  end;
  if (EntityType='checklist') and (Group='checklists') and (Str(Row,'changeType')='added') and (Direction<>'restore') then
  begin
    Content:=Row.Find('newContent');
    if not (Content is TJSONObject) then Exit(0);
    Exit(ReplayChecklistLifecycle(Db,UserId,BoardId,CardId,EntityId,Str(Row,'_id'),TJSONObject(Content),
      Direction,Direction='undo',True,StackSql));
  end;
  if not (Content is TJSONObject) then Exit(0);
  if (EntityType='comment') and (Group='comments') and (Str(Row,'changeType')='removed') and
    (TJSONObject(Content).Find('document') is TJSONObject) then
    Exit(ReplayCommentLifecycle(Db,UserId,BoardId,CardId,EntityId,Str(Row,'_id'),TJSONObject(Content),
      Direction,Direction='redo',False,StackSql));
  if (EntityType='checklist') and
    (Group='checklists') and (Str(Row,'changeType')='removed') then
    Exit(ReplayChecklistLifecycle(Db,UserId,BoardId,CardId,EntityId,Str(Row,'_id'),TJSONObject(Content),
      Direction,Direction='redo',False,StackSql));
  if (EntityType = 'checklistItem') and (Group = 'checklists') and
    (Str(Row, 'changeType') = 'removed') and (TJSONObject(Content).Find('document') is TJSONObject) then
    Exit(ReplayChecklistItemLifecycle(Db, UserId, BoardId, CardId, EntityId, Str(Row, '_id'), TJSONObject(Content), Direction, Direction='redo',StackSql));
  Field := Str(TJSONObject(Content), 'field');
  if (EntityType='checklist') and (Group='checklists') and (Field='checklistCard') then
    Exit(ReplayChecklistCard(Db,UserId,BoardId,EntityId,Direction,Row,Readable,StackSql));
  if (EntityType='checklistItem') and (Group='checklists') and (Field='checklistPosition') then
    Exit(ReplayChecklistItemPosition(Db,UserId,BoardId,EntityId,Direction,Row,Readable,StackSql));
  if (EntityType = 'checklist') and (Group = 'checklists') and (Field = ChecklistTextHistoryField) then
    Exit(ReplayChecklistTextHistory(Db, UserId, BoardId, CardId, EntityId, Row, Content, Expected, Direction,StackSql));
  if MatchStr(EntityType, ['checklist', 'checklistItem']) and (Group <> 'checklists') then Exit(0);
  if (EntityType = 'checklistItem') and ((Field = 'isFinished') or (Field = 'title') or (Field = 'dueAt') or (Field = 'assigneeId') or (Field = 'sort')) then TableName := 'checklist_items'
  else if (EntityType = 'checklist') and
    ((Field = 'title') or (Field = 'resetInterval') or (Field = 'dueAt') or (Field = 'hideCheckedChecklistItems') or (Field = 'hideAllChecklistItems') or (Field = 'showChecklistAtMinicard')) then TableName := 'checklists'
  else if (EntityType = 'comment') and (Group = 'comments') and (Field = 'text') then TableName := 'card_comments'
  else Exit(0);
  Value := TJSONObject(Content).Find('value');
  if Value = nil then Exit(0);
  if Field = 'resetInterval' then
  begin
    if (Group<>'checklists') or (Value.JSONType<>jtString) or
      not MatchStr(Value.AsString,['none','daily','weekly','monthly']) then Exit(0);
    NewValue:=Q(Value.AsString);
    CurrentValue:='COALESCE(resetInterval,''none'')';
  end
  else if Field = 'sort' then
  begin
    if (Group<>'checklists') or (Value.JSONType<>jtNumber) or IsNan(Value.AsFloat) or IsInfinite(Value.AsFloat) then Exit(0);
    NewValue:=CanonicalHistoryValue(Value);
    CurrentValue:='sort';
  end
  else
  if Field = 'assigneeId' then
  begin
    if (Group <> 'checklists') or not (Value.JSONType in [jtString, jtNull]) then Exit(0);
    NewValue := 'NULL';
    if (Value.JSONType = jtString) and (Value.AsString <> '') then
    begin
      if Pos(#0, Value.AsString) > 0 then Exit(0);
      NewValue := Q(Value.AsString);
    end;
    CurrentValue := 'assigneeId';
  end
  else
  if Field = 'dueAt' then
  begin
    if (Group <> 'checklists') or not HistoryDateLiteral(Content, Field, NewValue) then Exit(0);
    CurrentValue := 'dueAt';
  end
  else if (Field = 'title') or (Field = 'text') or (Field = 'resetInterval') then
  begin
    if (Value.JSONType <> jtString) or (Trim(Value.AsString) = '') or (Pos(#0, Value.AsString) > 0) then Exit(0);
    NewValue := Q(Value.AsString);
    CurrentValue := Field;
  end
  else
  begin
    if Value.JSONType <> jtBoolean then Exit(0);
    NewValue := IfThen(Value.AsBoolean, '1', '0');
    CurrentValue := 'COALESCE(' + Field + ',0)';
  end;
  Scope := 'id=' + Q(EntityId) + ' AND cardId=' + Q(CardId) +
    ' AND (boardId IS NULL OR boardId=' + Q(BoardId) + ')' +
    ' AND EXISTS(SELECT 1 FROM cards c WHERE c.id=' + TableName + '.cardId' +
    ' AND c.boardId=' + Q(BoardId) + ' AND c.deletedAt IS NULL)';
  Author:='';
  if EntityType='comment' then
  begin
    Items:=Db.Query('SELECT userId FROM card_comments WHERE '+Scope+';');
    if (Length(Items)<>1) or (Items[0][0]='') then Exit(0);
    Author:=Items[0][0];
    Scope:=Scope+' AND userId='+Q(Author);
  end;
  if not ReplayCardGuard(Db,UserId,BoardId,CardId,Permission,Author) then Exit(-1);
  if EntityType = 'checklistItem' then
    Scope := Scope + ' AND EXISTS(SELECT 1 FROM checklists l WHERE l.cardId=checklist_items.cardId' +
      ' AND l.id=checklist_items.checklistId AND (l.boardId IS NULL OR l.boardId=' + Q(BoardId) + '))';
  if (Field = 'assigneeId') and (NewValue <> 'NULL') then
    Scope := Scope + ' AND EXISTS(SELECT 1 FROM board_members WHERE boardId=' + Q(BoardId) +
      ' AND userId=' + NewValue + ' AND isActive=1)';
  Items := Db.Query('SELECT ' + CurrentValue + ' FROM ' + TableName + ' WHERE ' + Scope + ';');
  if Length(Items) <> 1 then Exit(0);
  if Field = 'sort' then
  begin
    Decimal:=DefaultFormatSettings; Decimal.DecimalSeparator:='.';
    if not TryStrToFloat(Items[0][0],OldSort,Decimal) then Exit(0);
    OldValue:=FloatToStr(OldSort,Decimal);
  end
  else if Field = 'assigneeId' then OldValue := Q(Items[0][0])
  else if Field = 'dueAt' then OldValue := IfThen(Items[0][0] = '', 'NULL', Q(Items[0][0]))
  else if (Field = 'title') or (Field = 'text') or (Field = 'resetInterval') then OldValue := Q(Items[0][0])
  else OldValue := IfThen(Items[0][0] = '1', '1', '0');
  if (Direction <> 'restore') and (Field = 'assigneeId') then
  begin
    if not (Expected is TJSONObject) or (Str(TJSONObject(Expected), 'field') <> Field) then Exit(0);
    Expected := TJSONObject(Expected).Find('value');
    if (Expected = nil) or not (Expected.JSONType in [jtString, jtNull]) then Exit(0);
    if (Expected.JSONType = jtNull) then ExpectedDate := ''
    else ExpectedDate := Expected.AsString;
    if ExpectedDate <> Items[0][0] then Exit(-2);
  end
  else if (Direction <> 'restore') and (Field = 'dueAt') then
  begin
    if not HistoryDateLiteral(Expected, Field, ExpectedDate) then Exit(0);
    if ExpectedDate <> OldValue then Exit(-2);
  end
  else if Direction <> 'restore' then
  begin
    if not (Expected is TJSONObject) or (Str(TJSONObject(Expected), 'field') <> Field) then Exit(0);
    Expected := TJSONObject(Expected).Find('value');
    if (Expected = nil) or (Expected.JSONType <> Value.JSONType) then Exit(0);
    if Value.JSONType = jtBoolean then
    begin
      if IfThen(Expected.AsBoolean, '1', '0') <> OldValue then Exit(-2);
    end
    else if Field = 'sort' then
    begin
      if Expected.AsFloat <> OldSort then Exit(-2);
    end
    else if Expected.AsString <> Items[0][0] then Exit(-2);
  end;
  Verify:=Permission+'SELECT CASE WHEN EXISTS(SELECT 1 FROM '+TableName+' WHERE '+Scope+
    ' AND '+CurrentValue+' IS '+NewValue+') THEN 1 ELSE json(''Card entry changed'') END; ';
  if Field='assigneeId' then Scope:=Scope+' AND COALESCE(assigneeId,'''')='+OldValue
  else Scope:=Scope+' AND '+CurrentValue+' IS '+OldValue;
  Guard:='EXISTS(SELECT 1 FROM '+TableName+' WHERE '+Scope+')';
  Mutation:=Permission+'UPDATE '+TableName+' SET '+Field+'='+NewValue+',modifiedAt='+Q(NowIso)+' WHERE '+Scope+'; ';
  RestoreId:='';
  if Direction='restore' then RestoreId:=Str(Row,'_id');
  if Field = 'dueAt' then
  begin
    Before := TJSONObject.Create(['field', Field]);
    if TryISO8601ToDate(Items[0][0], Stamp, True) then
    begin
      Before.Add('value', DateTimeToUnix(Stamp, True) * 1000 + MilliSecondOf(Stamp));
      Before.Add('isDate', True);
    end
    else Before.Add('value', TJSONNull.Create);
  end
  else if (Field = 'title') or (Field = 'text') or (Field = 'resetInterval') or (Field = 'assigneeId') then Before := TJSONObject.Create(['field', Field, 'value', Items[0][0]])
  else if Field = 'sort' then Before := TJSONObject.Create(['field',Field,'value',OldSort])
  else Before := TJSONObject.Create(['field', Field, 'value', OldValue = '1']);
  try
    if not CommitFieldReplay(Db,UserId,BoardId,EntityType,EntityId,Group,RestoreId,
      Guard,Mutation,StackSql,Verify,Before,Content,CardId) then Exit(-2);
  finally
    Before.Free;
  end;
  Result := 1;
end;

function RestoreCardIdSet(Db:TWLDb;const UserId,BoardId,CardId,RowId,CardScope,Field,Group:string;
  Content:TJSONObject; Expected:TJSONArray;const StackSql:string):Integer;
var Value, Item:TJSONData; Rows:TWLRows; Before:TJSONObject; Snapshot, Ids, Desired, Guard, TableName, ColumnName, TargetScope, Mutation, Permission, Live, Verify, RestoreId:string; Index:Integer; PeopleInExtra:Boolean;
begin
  Value:=Content.Find('value');
  if not (Value is TJSONArray) then Exit(0);
  for Index:=0 to Value.Count-1 do
  begin
    Item:=Value.Items[Index];
    if (Item.JSONType<>jtString) or (Item.AsString='') or (Pos(#0,Item.AsString)>0) then Exit(0);
  end;
  Ids:=Q(Value.AsJSON);
  PeopleInExtra:=(Field='requesters') or (Field='assigners');
  if not StoredCardPermission(Db,UserId,BoardId,CardId,Field='labelIds',Permission) then Exit(-1);
  if PeopleInExtra then
    Permission:='('+Permission+') AND NOT EXISTS(SELECT 1 FROM board_members WHERE boardId='+Q(BoardId)+
      ' AND userId='+Q(UserId)+' AND isActive=1 AND isWorker=1) AND EXISTS(SELECT 1 FROM boards WHERE id='+
      Q(BoardId)+' AND CAST(COALESCE(json_extract(settings_json,'+
      Q('$.'+IfThen(Field='requesters','allowsRequestedBy','allowsAssignedBy'))+'),1) AS TEXT) NOT IN (''0'',''''))';
  if Field='labelIds' then
  begin
    TableName:='card_labels'; ColumnName:='labelId';
    TargetScope:='SELECT 1 FROM board_labels l WHERE l.boardId='+Q(BoardId)+' AND l.id=j.value';
  end
  else
  begin
    if Field='members' then TableName:='card_members' else TableName:='card_assignees';
    ColumnName:='userId';
    TargetScope:='SELECT 1 FROM board_members m JOIN users u ON u.id=m.userId WHERE m.boardId='+Q(BoardId)+
      ' AND m.userId=j.value AND m.isActive=1 AND COALESCE(u.loginDisabled,0)=0';
  end;
  if PeopleInExtra then
  begin
    Snapshot:='(SELECT CASE WHEN json_type(extra_json,''$.'+Field+''')=''array'' THEN '+
      'json_extract(extra_json,''$.'+Field+''') ELSE ''[]'' END FROM cards WHERE '+CardScope+')';
    Desired:='(SELECT json_group_array(value) FROM (SELECT value FROM json_each('+Ids+') GROUP BY value ORDER BY min(key)))';
    Mutation:='UPDATE cards SET extra_json=json_set(extra_json,''$.'+Field+''',json('+Desired+')),modifiedAt='+Q(NowIso);
  end
  else
  begin
    Snapshot:='(SELECT json_group_array('+ColumnName+') FROM (SELECT '+ColumnName+' FROM '+TableName+
      ' WHERE cardId='+Q(CardId)+' ORDER BY '+ColumnName+'))';
    Desired:='(SELECT json_group_array(value) FROM (SELECT DISTINCT value FROM json_each('+Ids+') ORDER BY value))';
    Mutation:='DELETE FROM '+TableName+' WHERE cardId='+Q(CardId)+'; INSERT INTO '+TableName+'(cardId,'+ColumnName+
      ') SELECT DISTINCT '+Q(CardId)+',value FROM json_each('+Ids+');';
  end;
  Rows:=Db.Query('SELECT '+Snapshot+';');
  if Length(Rows)<>1 then Exit(0);
  Live:='('+Permission+') AND EXISTS(SELECT 1 FROM cards WHERE '+CardScope+')'+
    ' AND NOT EXISTS(SELECT 1 FROM json_each('+Ids+') j WHERE NOT EXISTS('+TargetScope+'))';
  if Length(Db.Query('SELECT 1 WHERE '+Live+';'))<>1 then Exit(0);
  Guard:=Live+' AND '+Snapshot+'='+Q(Rows[0][0]);
  if Expected <> nil then
  begin
    if PeopleInExtra then Guard:=Guard+' AND json('+Snapshot+')=json('+Q(Expected.AsJSON)+')'
    else Guard:=Guard+' AND '+Snapshot+'=(SELECT json_group_array(value) FROM (SELECT DISTINCT value FROM json_each('+
      Q(Expected.AsJSON)+') ORDER BY value))';
  end;
  if PeopleInExtra then Mutation:=Mutation+' WHERE '+CardScope+'; ';
  Verify:='SELECT CASE WHEN '+Live+' AND json('+Snapshot+')='+Desired+
    ' THEN 1 ELSE json(''Card assignments changed'') END; ';
  RestoreId:='';
  if Expected=nil then RestoreId:=RowId;
  Before:=TJSONObject.Create(['field',Field,'value',GetJSON(Rows[0][0])]);
  try
    if not CommitFieldReplay(Db,UserId,BoardId,'card',CardId,Group,RestoreId,
      Guard,Mutation,StackSql,Verify,Before,Content) then Exit(-2);
  finally Before.Free;end;
  Result:=1;
end;

function RestoreCardDependencies(Db:TWLDb;const UserId,BoardId,CardId,RowId:string;Content,Expected:TJSONObject;const StackSql:string):Integer;
const Types='|related-to|blocks|is-blocked-by|fixes|is-fixed-by|duplicates|is-duplicated-by|';
var Wanted,Prior:TJSONArray;Before,After:TJSONObject;Selector:TSelectionScope;
  CardScope,EdgeScope,Snapshot,Projection,Bindings,Guard,Targets,Sql,Permission,Live,Verify,RestoreId:string;
  Rows:TWLRows;I:Integer;
  function OptionalString(Edge:TJSONObject;const Key,Default:string;out Text:string):Boolean;
  var Prop:TJSONData;
  begin
    Prop:=Edge.Find(Key);
    if Prop=nil then begin Text:=Default;Exit(True);end;
    Result:=Prop is TJSONString;
    if Result then Text:=Prop.AsString;
  end;
  function DecodeSnapshot(Source:TJSONObject;Output:TJSONArray):Boolean;
  var Value,Entry:TJSONData;Ids:TStringList;Target,Kind,Color,Icon:string;I:Integer;
  begin
    Result:=False;
    Value:=Source.Find('value');
    if not (Value is TJSONArray) then Exit;
    Ids:=TStringList.Create;
    Ids.CaseSensitive:=True;
    try
      for I:=0 to Value.Count-1 do
      begin
        Entry:=Value.Items[I];
        Kind:='related-to';Color:='#eb144c';Icon:='link';
        if Entry is TJSONString then Target:=Entry.AsString
        else if Entry is TJSONObject then
        begin
          if not OptionalString(TJSONObject(Entry),'cardId','',Target) or
            not OptionalString(TJSONObject(Entry),'type','related-to',Kind) or
            not OptionalString(TJSONObject(Entry),'color','#eb144c',Color) or
            not OptionalString(TJSONObject(Entry),'icon','link',Icon) then Exit;
        end
        else Exit;
        if (Target='') or (Target=CardId) or (Ids.IndexOf(Target)>=0) or (Pos(#0,Target+Kind+Color+Icon)>0) then Exit;
        if (Kind<>'') and ((Pos('|',Kind)>0) or (Pos('|'+Kind+'|',Types)=0)) then Exit;
        Ids.Add(Target);
        Output.Add(TJSONObject.Create(['cardId',Target,'type',Kind,'color',EdgeColor(Color),'icon',EdgeIcon(Icon)]));
      end;
      Result:=True;
    finally Ids.Free;end;
  end;
  function ProjectEdges(Edges:TJSONArray):string;
  begin
    Result:='SELECT json_extract(value,''$.cardId'') AS targetId,json_extract(value,''$.type'') AS kind,'+
      'json_extract(value,''$.color'') AS color,json_extract(value,''$.icon'') AS icon FROM json_each('+Q(Edges.AsJSON)+')';
  end;
  function ProjectedSnapshot(const Edges:string):string;
  begin
    Result:='(SELECT json_group_array(json_object(''cardId'',targetId,''type'',kind,''color'',color,''icon'',icon)) '+
      'FROM (SELECT * FROM ('+Edges+') ORDER BY targetId))';
  end;
begin
  Result:=0;
  if not StoredCardPermission(Db,UserId,BoardId,CardId,False,Permission) then Exit(-1);
  if (CardId='') or (Pos(#0,BoardId+CardId)>0) then Exit;
  Wanted:=TJSONArray.Create;Prior:=nil;Selector:=TSelectionScope.Create(Db);
  try
    if not DecodeSnapshot(Content,Wanted) then Exit;
    if Expected<>nil then
    begin
      Prior:=TJSONArray.Create;
      if not DecodeSnapshot(Expected,Prior) then Exit;
    end;
    CardScope:='boardId='+Q(BoardId)+' AND deletedAt IS NULL AND archived=0 AND '+
      Selector.StringField('cards','id')+' AND '+Selector.StringField('cards','boardId');
    EdgeScope:='cardId='+Q(CardId);
    Snapshot:='(SELECT json_group_array(json_object(''cardId'',targetCardId,''type'',type,''color'',color,''icon'',icon)) FROM '+
      '(SELECT targetCardId,COALESCE(type,'''') AS type,'+EdgeColorSql('color')+' AS color,'+EdgeIconSql('icon')+' AS icon '+
      'FROM card_dependencies WHERE '+EdgeScope+' ORDER BY targetCardId))';
    Rows:=Db.Query('SELECT '+Snapshot+';');
    if Length(Rows)<>1 then Exit;
    Projection:=ProjectEdges(Wanted);
    Targets:='SELECT targetId FROM ('+Projection+')';
    Live:='('+Permission+') AND EXISTS(SELECT 1 FROM cards WHERE id='+Q(CardId)+' AND '+CardScope+')'+
      ' AND NOT EXISTS(SELECT 1 FROM ('+Projection+') target WHERE NOT EXISTS(SELECT 1 FROM cards WHERE id=target.targetId AND '+CardScope+'))'+
      ' AND NOT EXISTS(SELECT 1 FROM card_dependencies WHERE '+EdgeScope+' AND NOT ('+
      Selector.StringField('card_dependencies','cardId')+' AND '+Selector.StringField('card_dependencies','targetCardId')+'))'+
      ' AND NOT EXISTS(SELECT 1 FROM card_dependencies WHERE '+EdgeScope+' GROUP BY targetCardId HAVING count(*)>1)';
    Guard:=Live+' AND '+Snapshot+'='+Q(Rows[0][0]);
    if Prior<>nil then Guard:=Guard+' AND '+Snapshot+'='+ProjectedSnapshot(ProjectEdges(Prior));
    if Length(Db.Query('SELECT 1 WHERE '+Guard+';'))<>1 then Exit;
    Bindings:='';for I:=0 to Selector.Bindings.Count-1 do Bindings:=Bindings+Selector.Bindings[I];
    Sql:=Bindings+
      'DELETE FROM card_dependencies WHERE '+EdgeScope+' AND targetCardId NOT IN ('+Targets+'); '+
      'UPDATE card_dependencies SET (type,color,icon)=(SELECT want.kind,want.color,want.icon FROM ('+Projection+') want '+
      'WHERE want.targetId=card_dependencies.targetCardId) WHERE '+EdgeScope+' AND targetCardId IN ('+Targets+'); '+
      'INSERT INTO card_dependencies(cardId,targetCardId,type,color,icon) SELECT '+Q(CardId)+',want.targetId,want.kind,want.color,want.icon '+
      'FROM ('+Projection+') want WHERE NOT EXISTS(SELECT 1 FROM card_dependencies WHERE '+EdgeScope+' AND targetCardId=want.targetId); ';
    Verify:=Bindings+'SELECT CASE WHEN '+Live+' AND '+Snapshot+'='+ProjectedSnapshot(Projection)+
      ' THEN 1 ELSE json(''Dependency restore failed'') END; ';
    RestoreId:='';
    if Expected=nil then RestoreId:=RowId;
    Before:=TJSONObject.Create(['field','cardDependencies','value',GetJSON(Rows[0][0])]);
    After:=TJSONObject.Create(['field','cardDependencies','value',Wanted.Clone]);
    try
      if not CommitFieldReplay(Db,UserId,BoardId,'card',CardId,'dependencies',RestoreId,
        Guard,Sql,StackSql,Verify,Before,After) then Exit(-2);
    finally Before.Free;After.Free;end;
    Result:=1;
  finally Wanted.Free;Prior.Free;Selector.Free;end;
end;

function RestoreCardRow(Db: TWLDb; const UserId: string; Row: TJSONObject; Readable: THistoryScope): Integer;
var Content: TJSONData; Field, CardId, Value, Literal, Group, Scope, ReadField, ReplayError, Grant, Assignment, Target: string; R: TWLRows; Before, After: TJSONObject;
  function MayChange(const BoardId: string): Boolean;
  begin
    Result := BoardCanWrite(Db, UserId, BoardId) or (Length(Db.Query('SELECT 1 FROM board_members WHERE boardId=' + Q(BoardId) +
      ' AND userId=' + Q(UserId) + ' AND isActive=1 AND COALESCE(isNormalAssignedOnly,0)=1;')) = 1);
  end;
begin
  if not Readable.Readable(Row) or not MayChange(Str(Row, 'boardId')) then Exit(-1);
  CardId := HistoryRowCard(Row);
  if (CardId='') or (CardId<>Str(Row,'entityId')) or (Str(Row,'_id')='') then Exit(-1);
  R := Db.Query('SELECT boardId FROM cards WHERE id=' + Q(CardId) + ' AND deletedAt IS NULL;');
  if Length(R) <> 1 then Exit(0);
  if not (BoardCanWrite(Db, UserId, R[0][0]) or (MayChange(R[0][0]) and (Length(Db.Query('SELECT 1 FROM card_assignees WHERE cardId=' +
    Q(CardId) + ' AND userId=' + Q(UserId) + ';')) = 1))) then Exit(-1);
  Content := Row.Find('newContent');
  if not (Content is TJSONObject) then Content := Row.Find('previousContent');
  if (Str(Row,'group')='dates') and (Str(Row,'changeType')='removed') and
    (Content is TJSONObject) and (TJSONObject(Content).Find('value') is TJSONNull) and
    MatchStr(Str(TJSONObject(Content),'field'),['receivedAt','startAt','dueAt','endAt']) then
    Content:=Row.Find('previousContent');
  if not (Content is TJSONObject) then Exit(0);
  Field := Str(TJSONObject(Content), 'field');
  Group := Str(Row, 'group');
  Scope := 'id=' + Q(CardId) + ' AND boardId=' + Q(R[0][0]) + ' AND deletedAt IS NULL';

  if Group = 'position' then
  begin
    if not BoardCanWrite(Db, UserId, R[0][0]) or
      not BoardCanWrite(Db, UserId, Str(TJSONObject(Content), 'boardId')) then Exit(-1);
    R := Db.Query('SELECT boardId,swimlaneId,listId,json_quote(sort),' +
      'COALESCE(json_extract(extra_json,''$.lastMoveReason''),'''') FROM cards WHERE ' + Scope);
    if Length(R) <> 1 then Exit(0);
    Before := TJSONObject.Create(['boardId', R[0][0], 'swimlaneId', R[0][1], 'listId', R[0][2],
      'sort', GetJSON(R[0][3]), 'lastMoveReason', R[0][4]]);
    try
      if CanonicalHistoryValue(Before) = CanonicalHistoryValue(Content) then Exit(0);
      if not ReplayCardPosition(Db, UserId, Row, Content, Before, ReplayError) then
      begin
        if ReplayError = 'not-authorized' then Exit(-1);
        if ReplayError = 'history-conflict' then Exit(-2);
        Exit(0);
      end;
      Exit(1);
    finally
      Before.Free;
    end;
  end;
  if MatchStr(Field,['vote','poker','vote.end','poker.end']) and (Group='customFields') then Exit(ReplayVotingField(Db,UserId,'restore',Field,Row));
  if (Field='coverId') and (Group='attachments') then Exit(ReplayCardCover(Db,UserId,'restore',Row));
  if (Field='cardDependencies') and (Group='dependencies') then
  begin
    if R[0][0]<>Str(Row,'boardId') then Exit(0);
    Exit(RestoreCardDependencies(Db,UserId,R[0][0],CardId,Str(Row,'_id'),TJSONObject(Content)));
  end;
  if ((Field='labelIds') and (Group='labels')) or
    ((Field=Group) and ((Field='members') or (Field='assignees'))) or
    ((Field='requesters') and (Group='members')) or ((Field='assigners') and (Group='assignees')) then
  begin
    if R[0][0]<>Str(Row,'boardId') then Exit(0);
    if (Field<>'labelIds') and not BoardCanWrite(Db,UserId,R[0][0]) then Exit(-1);
    if ((Field='requesters') or (Field='assigners')) and
      (not BoardCanEditCardText(Db,UserId,R[0][0]) or
        not BoardAllows(Db,R[0][0],IfThen(Field='requesters','allowsRequestedBy','allowsAssignedBy'))) then Exit(-1);
    Exit(RestoreCardIdSet(Db,UserId,R[0][0],CardId,Str(Row,'_id'),Scope,Field,Group,TJSONObject(Content)));
  end;
  if (Field = 'customFields') and (Group = 'customFields') then
  begin
    if (R[0][0]<>Str(Row,'boardId')) or (Str(Row,'_id')='') or
      (Str(Row,'entityId')<>CardId) then Exit(-1);
    Before := CustomFieldHistorySnapshot(Db, CardId);
    try
      Result := RestoreCustomFieldSnapshot(Db, UserId, R[0][0], CardId, Content, Before, '', Str(Row,'_id'));
    finally Before.Free; end;
    Exit;
  end;
  if R[0][0]<>Str(Row,'boardId') then Exit(-1);
  if not CardReplayGrant(Db,UserId,R[0][0],CardId,Grant) then Exit(-1);
  if (Field='archived') and (Group='lifecycle') then
  begin
    if (R[0][0]<>Str(Row,'boardId')) or not HistoryArchiveLiteral(Content,Literal) then Exit(0);
    R:=Db.Query('SELECT boardId,COALESCE(archived,0) FROM cards WHERE '+Scope+';');
    if Length(R)<>1 then Exit(0);
    ReadField:='COALESCE(archived,0)';
    Before:=TJSONObject.Create(['field',Field,'value',R[0][1]='1']);
    After:=TJSONObject(Content.Clone);
    After.Delete('archiveCascadeChild');
    Assignment:=ArchiveHistoryAssignment(Literal,Q(NowIso));
  end
  else
  if CardHistoryDateField(Field) or (Field='showListOnMinicard') then
  begin
    if (Group <> IfThen(Field='showListOnMinicard','title','dates')) or not HistoryDateLiteral(Content, Field, Literal) then Exit(0);
    if Field='recurrenceInterval' then ReadField:=HistoryRecurrenceSql
    else if Field = 'spentTime' then ReadField := HistorySpentTimeSql
    else ReadField := 'COALESCE(' + Field + ','''')';
    R := Db.Query('SELECT boardId,' + ReadField + ' FROM cards WHERE ' + Scope + ';');
    if Length(R) <> 1 then Exit(0);
    Before := CardHistoryDateValue(Field, R[0][1]);
    After := TJSONObject(Content.Clone);
  end
  else
  begin
    if (Field <> 'title') and (Field <> 'description') and
      ((Field <> 'color') or (Group <> 'title')) then Exit(0);
    if (TJSONObject(Content).Find('value') = nil) or (TJSONObject(Content).Find('value').JSONType <> jtString) then Exit(0);
    Value := TJSONObject(Content).Strings['value'];
    if Pos(#0,Value)>0 then Exit(0);
    Literal := Q(Value);
    ReadField:='COALESCE('+Field+','''')';
    R := Db.Query('SELECT boardId,COALESCE(' + Field + ','''') FROM cards WHERE ' + Scope + ';');
    if Length(R) <> 1 then Exit(0);
    Before := TJSONObject.Create(['field', Field, 'value', R[0][1]]);
    After := TJSONObject.Create(['field', Field, 'value', Value]);
    if Field <> 'color' then Group := Field;
  end;
  Target:=Field;
  if Field='recurrenceInterval' then
  begin
    Assignment:='extra_json=json_set(extra_json,''$.recurrenceInterval'','+Literal+')';
    Target:=HistoryRecurrenceSql;
  end
  else if Field<>'archived' then Assignment:=Field+'='+Literal;
  try
    if not CommitCardField(Db,UserId,R[0][0],CardId,Group,Str(Row,'_id'),Scope,Grant,
      'CAST('+ReadField+' AS TEXT)='+Q(R[0][1]),Assignment,Target+' IS '+Literal,'',Before,After) then Exit(-2);
  finally
    Before.Free; After.Free;
  end;
  Result := 1;
end;

function IndexedAttachmentMatchSql(Db: TWLDb; const Needle: string): string;
var Raw, Tbl: string;
  function Field(const Name: string): string;
  begin
    Result := 'json_extract(p._ferretdb_sjson,''$.' + Name + ''')';
  end;
begin
  Result := '';
  if Needle = '' then Exit;
  if not IsShared(Db) then
  begin
    if Length(Db.Query('SELECT 1 FROM sqlite_master WHERE type=''table'' AND name=''attachment_search_text'';')) = 1 then
      Result := ' OR EXISTS(SELECT 1 FROM attachment_search_text p JOIN attachments ON attachments.id=p.attachmentId ' +
        'WHERE attachments.cardId=c.id AND attachments.boardId=c.boardId AND instr(lower(p.searchText),lower(' + Q(Needle) + '))>0)';
    Exit;
  end;
  if not CollectionTable(Db, 'documentPreviews', Raw, Tbl) then Exit;
  Result := ' OR EXISTS(SELECT 1 FROM ' + Tbl + ' p JOIN attachments ON attachments.id=' + Field('attachmentId') +
    ' AND attachments.cardId=c.id AND attachments.boardId=c.boardId WHERE ' + Field('cardId') + '=c.id AND ' +
    Field('boardId') + '=c.boardId AND ' + Field('"$s".p.attachmentId.t') + '=''string'' AND ' +
    Field('"$s".p.cardId.t') + '=''string'' AND ' + Field('"$s".p.boardId.t') + '=''string'' AND ' +
    Field('"$s".p.searchText.t') + '=''string'' AND instr(lower(' + Field('searchText') + '),lower(' + Q(Needle) + '))>0 AND ' +
    LiveAttachmentSQL(Db) + ')';
end;

function SearchDocumentText(Db: TWLDb; const UserId, BoardId, Needle: string; AssignedOnly: Boolean): string;
var Raw, Tbl, Text, Low, Like: string; Rows, Found: TJSONArray; i, At, From: Integer; Row: TJSONObject;
begin
  Result := '[]';
  if (Length(Needle) < 2) or not CollectionTable(Db, 'documentPreviews', Raw, Tbl) then Exit;
  // A LIKE pattern of the needle as it is: its \, % and _ escaped.
  Like := StringReplace(StringReplace(StringReplace(LowerCase(Needle), '\', '\\', [rfReplaceAll]), '%', '\%', [rfReplaceAll]),
    '_', '\_', [rfReplaceAll]);
  Rows := FindDocs(Db, 'documentPreviews', DocField('boardId') + '=' + Q(BoardId) + ' AND lower(' + DocField('searchText') + ') LIKE ' +
    Q('%' + Like + '%') + ' ESCAPE ''\''' + IfThen(AssignedOnly, ' AND ' + DocField('cardId') + ' IN (SELECT cardId FROM card_assignees WHERE userId=' +
    Q(UserId) + ')', ''), DocField('_id') + ' LIMIT 50');
  Found := TJSONArray.Create;
  try
    for i := 0 to Rows.Count - 1 do
    begin
      Row := Rows.Objects[i];
      Text := Str(Row, 'searchText');
      Low := LowerCase(Text);
      At := Pos(LowerCase(Needle), Low) - 1;
      From := At - 80;
      if From < 0 then From := 0;
      Found.Add(TJSONObject.Create(['attachmentId', Str(Row, 'attachmentId'), 'cardId', Str(Row, 'cardId'), 'snippet', Copy(Text, From + 1, 240)]));
    end;
    Result := Found.AsJSON;
  finally
    Found.Free;
    Rows.Free;
  end;
end;

function AnnouncementIso(V: TJSONData): string;
begin
  Result := '';
  if V = nil then Exit;
  if V.JSONType = jtNumber then
    Result := FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"', UnixToDateTime(V.AsInt64 div 1000, True) + (V.AsInt64 mod 1000) / MSecsPerDay)
  else if V.JSONType = jtString then Result := V.AsString;
end;

function ReadBoardAnnouncement(Db: TWLDb; const BoardId: string; out Enabled: Boolean; out Body, Version: string): Boolean;
var Doc: TJSONObject; A: TJSONData; R: TWLRows;
begin
  Enabled := False; Body := ''; Version := ''; Result := False;
  if (BoardId = '') or (Pos(#0, BoardId) > 0) then Exit;
  Doc := nil;
  try
    if IsShared(Db) then Doc := FindDoc(Db, 'boards', BoardId)
    else
    begin
      R := Db.Query('SELECT CASE WHEN json_valid(settings_json) THEN settings_json ELSE ''{}'' END FROM boards WHERE id=' + Q(BoardId) + ';');
      if Length(R) = 1 then Doc := TJSONObject(GetJSON(R[0][0]));
    end;
    if Doc = nil then Exit;
    A := Doc.Find('announcement');
    if not (A is TJSONObject) then Exit;
    Enabled := (TJSONObject(A).Find('enabled') <> nil) and (TJSONObject(A).Find('enabled').JSONType = jtBoolean) and
      TJSONObject(A).Booleans['enabled'];
    if (TJSONObject(A).Find('body') <> nil) and (TJSONObject(A).Find('body').JSONType = jtString) then Body := TJSONObject(A).Strings['body'];
    Version := AnnouncementIso(TJSONObject(A).Find('updatedAt'));
    Result := True;
  finally
    Doc.Free;
  end;
end;

function BoardAutoArchiveDays(Db:TWLDb;const BoardId:string):string;
var Doc:TJSONObject;Value:TJSONData;
begin
  Result:='';
  Doc:=FindDoc(Db,'boards',BoardId);
  if Doc=nil then Exit;
  try
    Value:=Doc.Find('autoArchiveInactiveDays');
    if (Value<>nil) and (Value.JSONType=jtNumber) then Result:=Value.AsString;
  finally Doc.Free;end;
end;

function SetBoardAutoArchiveDays(Db:TWLDb;const UserId,BoardId,Value:string):Integer;
var Days:Integer;C:Char;Fields:TJSONObject;Text,Permission,Raw,TableName,Scope,Sql:string;Rows:TWLRows;
begin
  Text:=Trim(Value);
  if not IsShared(Db) or not BoardCanAdmin(Db,UserId,BoardId) then Exit(403);
  for C in Text do if not (C in ['0'..'9']) then Exit(400);
  Days:=0;
  if (Text<>'') and (not TryStrToInt(Text,Days) or (Days<1) or (Days>3650)) then Exit(400);
  Fields:=TJSONObject.Create;
  try
    if Days=0 then Fields.Add('autoArchiveInactiveDays',TJSONNull.Create)
    else Fields.Add('autoArchiveInactiveDays',Days);
    if not CollectionTable(Db,'boards',Raw,TableName) or
      not BoardAdminPermission(Db,UserId,BoardId,Permission) then Exit(403);
    Scope:=DocField('_id')+'='+Q(BoardId);
    Rows:=Db.Query('SELECT json(_ferretdb_sjson) FROM '+TableName+' WHERE '+Scope+';');
    if Length(Rows)<>1 then Exit(500);
    try
      Sql:=UpdateDocSql(Db,'boards',BoardId,Fields,'{}');
    except
      Exit(500);
    end;
    if Db.Exec('BEGIN IMMEDIATE; SELECT CASE WHEN '+Permission+
      ' AND EXISTS(SELECT 1 FROM '+TableName+' WHERE '+Scope+' AND json(_ferretdb_sjson)='+Q(Rows[0][0])+')'+
      ' THEN 1 ELSE json(''Board archive setting changed concurrently'') END; '+Sql+'COMMIT;') then Exit(200);
    Db.Exec('ROLLBACK;');
    Result:=500;
  finally Fields.Free;end;
end;

function WriteBoardAnnouncement(Db: TWLDb; const BoardId: string; Enabled: Boolean; const Body: string): Boolean;
var Fields: TJSONObject; Text: string;
begin
  Text := Trim(Body);
  Enabled := Enabled and (Text <> '');
  if IsShared(Db) then
  begin
    Fields := TJSONObject.Create(['announcement', TJSONObject.Create(['enabled', Enabled, 'body', Text, 'updatedAt', NowMs])]);
    try
      Result := Db.Exec('BEGIN IMMEDIATE; ' + UpdateDocSql(Db, 'boards', BoardId, Fields, '{"announcement":{"updatedAt":"date"}}') + 'COMMIT;');
      if not Result then Db.Exec('ROLLBACK;');
    finally
      Fields.Free;
    end;
  end
  else
    Result := Db.Exec('UPDATE boards SET settings_json=json_set(CASE WHEN json_valid(settings_json) THEN settings_json ELSE ''{}'' END,' +
      '''$.announcement'',json_object(''enabled'',json(' + Q(IfThen(Enabled, 'true', 'false')) + '),''body'',' + Q(Text) +
      ',''updatedAt'',' + Q(NowIso) + ')),modifiedAt=' + Q(NowIso) + ' WHERE id=' + Q(BoardId) + ';');
end;

function ScopeHistorySnapshot(Db:TWLDb; const UserId,BoardId,SprintId:string; out Reply:TJSONObject):Integer;
const Limit=20000;
type TScopeTotal=record Scope,Completed:Double; Unknown,Cards:Integer; end;
var Sprint,Start,Close,Entry,History:TJSONObject; Data:TJSONData;
  Points,Issues,HistoryRows,StartCards,FinalCards:TJSONArray;
  Cards,DoneLists:TStringList; Rows:TWLRows; Row:TWLRow;
  Partial,Shared,Truncated,CustomField,ByList,Admin,Ended:Boolean; I:Integer;
  StartAt,EndAt,At:Int64; Last,Current,Next:TScopeTotal;
  SprintTable,ChunkTable,ColumnName,RawTable,Filter,EstimateField,CustomValues,Stamp:string;
  DecimalFormat:TFormatSettings;

  function TableFor(const Collection,Native:string):string;
  var Raw:string;
  begin
    Result:='';
    if Shared then
    begin
      if not CollectionTable(Db,Collection,Raw,Result) then Result:='';
    end
    else if (Native<>'') and (Length(Db.Query('SELECT 1 FROM sqlite_master WHERE name='+Q(Native)))=1) then Result:=Native;
  end;

  function ObjectOf(Value:TJSONData):TJSONObject;
  begin
    if Value is TJSONObject then Result:=TJSONObject(Value) else Result:=nil;
  end;

  function Millis(Value:TJSONData):Int64;
  var D:TDateTime;
  begin
    Result:=0;
    if Value is TJSONNumber then Exit(Value.AsInt64);
    if (Value is TJSONString) and TryISO8601ToDate(Value.AsString,D,True) then
      Result:=DateTimeToUnix(D,True)*1000+MilliSecondOf(D);
  end;

  function Estimate(Value:TJSONData; out Number:Double):Boolean;
  var Text:string; C:Char; Dots:Integer;
  begin
    if Value is TJSONNumber then Number:=Value.AsFloat
    else
    begin
      if not (Value is TJSONString) then Exit(False);
      Text:=Value.AsString;
      if (Text='') or (Text[1]='.') or (Text[Length(Text)]='.') then Exit(False);
      Dots:=0;
      for C in Text do
        if C='.' then Inc(Dots) else if not (C in ['0'..'9']) then Exit(False);
      if (Dots>1) or not TryStrToFloat(Text,Number,DecimalFormat) then Exit(False);
    end;
    Result:=not IsNan(Number) and not IsInfinite(Number) and (Number>=0);
  end;

  function Totals:TScopeTotal;
  var I,J:Integer; Card,Field:TJSONObject; Value,Fields:TJSONData; Number:Double;
  begin
    Result:=Default(TScopeTotal);
    for I:=0 to Cards.Count-1 do
    begin
      Card:=TJSONObject(Cards.Objects[I]);
      if (Str(Card,'sprintId')<>SprintId) or Card.Get('archived',False) then Continue;
      Inc(Result.Cards);
      Value:=nil;
      if CustomField then
      begin
        Fields:=Card.Find('customFields');
        if Fields is TJSONArray then
          for J:=0 to Fields.Count-1 do
          begin
            Field:=ObjectOf(Fields.Items[J]);
            if Str(Field,'_id')<>EstimateField then Continue;
            Value:=Field.Find('value');
            Break;
          end;
      end
      else Value:=Card.FindPath('poker.estimation');
      if not Estimate(Value,Number) then begin Inc(Result.Unknown); Continue; end;
      Result.Scope:=Result.Scope+Number;
      if (ByList and (DoneLists.IndexOf(Str(Card,'listId'))>=0)) or
        (not ByList and Card.Get('dueComplete',False)) then Result.Completed:=Result.Completed+Number;
    end;
  end;

  function Different(const A,B:TScopeTotal):Boolean;
  begin
    Result:=(A.Scope<>B.Scope) or (A.Completed<>B.Completed) or (A.Unknown<>B.Unknown) or (A.Cards<>B.Cards);
  end;

  procedure Point(Time:Int64; const Total:TScopeTotal; const Cause:string);
  begin
    Points.Add(TJSONObject.Create(['at',JsonDate(Time),'scope',Total.Scope,'completed',Total.Completed,
      'remaining',Total.Scope-Total.Completed,'unknown',Total.Unknown,'cards',Total.Cards,'cause',Cause]));
  end;

  function Apply(History:TJSONObject; const Side:string):Boolean;
  var Content,RecordDoc:TJSONObject; Records,Value:TJSONData; Group,Field,Id:string; I:Integer;
    procedure SetValue(const Id,Field:string; Value:TJSONData);
    var Index:Integer; Card:TJSONObject;
    begin
      Index:=Cards.IndexOf(Id);
      if Index<0 then Exit;
      Card:=TJSONObject(Cards.Objects[Index]);
      if Field='sprintId' then
        Result:=Result or (Str(Card,'sprintId')=SprintId) or
          ((Value is TJSONString) and (Value.AsString=SprintId))
      else Result:=Result or (Str(Card,'sprintId')=SprintId);
      Card.Delete(Field);
      if Value<>nil then Card.Add(Field,Value.Clone);
    end;
  begin
    Result:=False;
    Group:=Str(History,'group');
    Content:=ObjectOf(History.Find(Side));
    if Content=nil then Exit;
    if Group='scrum' then
    begin
      Records:=Content.Find('records');
      if not (Records is TJSONArray) then Exit;
      for I:=0 to Records.Count-1 do
      begin
        RecordDoc:=ObjectOf(Records.Items[I]);
        if Str(RecordDoc,'type')<>'card' then Continue;
        Id:=Str(RecordDoc,'id');
        SetValue(Id,'sprintId',RecordDoc.FindPath('document.scrum.sprintId'));
      end;
    end
    else
    begin
      if Str(History,'entityType')<>'card' then Exit;
      Id:=Str(History,'entityId');
      if Group='position' then SetValue(Id,'listId',Content.Find('listId'))
      else
      begin
        Field:=Str(Content,'field');
        if (Field='customFields') or (Field='poker') or (Field='dueComplete') or
          (Field='archived') then SetValue(Id,Field,Content.Find('value'));
      end;
    end;
  end;

begin
  Reply:=nil;
  Partial:=AssignedOnlyMember(Db,UserId,BoardId);
  if not BoardCanRead(Db,UserId,BoardId) and not Partial then Exit(403);
  Shared:=IsShared(Db);
  if Shared then ColumnName:='_ferretdb_sjson' else ColumnName:='document';
  RawTable:=TableFor('scrumImportPending','');
  if (RawTable<>'') and (Length(Db.Query('SELECT 1 FROM '+RawTable+' WHERE '+DocField('_id')+'='+Q(BoardId)))>0) then Exit(409);
  SprintTable:=TableFor('scrumSprints','_wl_scrum_sprints');
  if SprintTable='' then Exit(404);
  Filter:='json_extract('+ColumnName+',''$.boardId'')='+Q(BoardId);
  if Length(Db.Query('SELECT 1 FROM '+SprintTable+' WHERE '+Filter+
    ' AND json_type('+ColumnName+',''$.scrumImportPending'')=''true'' LIMIT 1'))>0 then Exit(409);
  Rows:=Db.Query('SELECT json('+ColumnName+') FROM '+SprintTable+' WHERE '+Filter+
    ' AND json_extract('+ColumnName+',''$._id'')='+Q(SprintId));
  if Length(Rows)<>1 then Exit(404);
  Stamp:=Rows[0][0];
  if Shared then Sprint:=ExactObject(PlainDocument(Stamp)) else Sprint:=ExactObject(Stamp);
  Cards:=TStringList.Create; Cards.OwnsObjects:=True; Cards.Sorted:=True; Cards.CaseSensitive:=True;
  DoneLists:=TStringList.Create; DoneLists.Sorted:=True; DoneLists.CaseSensitive:=True;
  HistoryRows:=nil; StartCards:=nil; FinalCards:=nil;
  try
    Reply:=TJSONObject.Create(['sprintName',Str(Sprint,'name'),'partial',Partial]);
    Points:=TJSONArray.Create; Reply.Add('points',Points);
    Start:=ObjectOf(Sprint.Find('startSnapshot'));
    StartAt:=Millis(Sprint.Find('startedAt'));
    if (Start=nil) or (StartAt=0) then Exit(200);
    Close:=ObjectOf(Sprint.Find('closeSnapshot'));
    EndAt:=Millis(Sprint.Find('completedAt')); Ended:=EndAt<>0;
    if not Ended then EndAt:=NowMs;
    CustomField:=Str(Start,'estimateSource')='customField';
    EstimateField:=Str(Start,'estimateCustomFieldId');
    ByList:=Str(Start,'completionPolicy')='doneLists';
    CustomValues:='NULL';
    if CustomField then
    begin
      Admin:=Length(Db.Query('SELECT 1 FROM board_members WHERE boardId='+Q(BoardId)+
        ' AND userId='+Q(UserId)+' AND isActive=1 AND isAdmin=1'))=1;
      if (EstimateField='') or (Length(Db.Query('SELECT 1 FROM custom_fields f JOIN custom_field_boards b '+
        'ON b.customFieldId=f.id WHERE b.boardId='+Q(BoardId)+' AND f.id='+Q(EstimateField)+
        IfThen(Admin,'',' AND COALESCE(f.adminOnly,1)=0')))<>1) then
      begin FreeAndNil(Reply); Exit(403); end;
      CustomValues:='(SELECT json_group_array(json_object(''_id'',v.customFieldId,''value'',v.value)) FROM '+
        'card_custom_field_values v WHERE v.cardId=c.id AND v.customFieldId='+Q(EstimateField)+')';
    end;
    ChunkTable:=TableFor('scrumSnapshotRows','');
    if Close<>nil then FinalCards:=ReadScrumSnapshotCards(Db,Close,BoardId,SprintId,'close',ChunkTable,
      'json_extract('+Q(Stamp)+',''$.closeSnapshot.at'')');
    StartCards:=ReadScrumSnapshotCards(Db,Start,BoardId,SprintId,'start',ChunkTable,
      'json_extract('+Q(Stamp)+',''$.startSnapshot.at'')');
    Filter:='c.boardId='+Q(BoardId)+' AND c.deletedAt IS NULL';
    if Partial then Filter:=Filter+' AND EXISTS(SELECT 1 FROM card_assignees a WHERE a.cardId=c.id AND a.userId='+Q(UserId)+')';
    Rows:=Db.Query('SELECT c.id,json_object(''sprintId'',json_extract(c.extra_json,''$.scrum.sprintId''),'+
      '''poker'',json_extract(c.extra_json,''$.poker''),''listId'',c.listId,''archived'',json(CASE WHEN c.archived=1 '+
      'THEN ''true'' ELSE ''false'' END),''dueComplete'',json(CASE WHEN c.dueComplete=1 THEN ''true'' ELSE ''false'' END),'+
      '''customFields'',json('+CustomValues+')) FROM cards c WHERE '+Filter+' ORDER BY c.id');
    for Row in Rows do Cards.AddObject(Row[0],ExactObject(Row[1]));
    if ByList then
    begin
      Rows:=Db.Query('SELECT id FROM lists WHERE boardId='+Q(BoardId)+' AND scrum_category=''done''');
      for Row in Rows do DoneLists.Add(Row[0]);
    end;
    HistoryRows:=FindDocs(Db,'changeHistory',DocField('boardId')+'='+Q(BoardId)+
      ' AND '+DocField('createdAt')+'>='+IntToStr(StartAt)+' AND ('+DocField('group')+'=''scrum'' OR ('+
      DocField('entityType')+'=''card'' AND '+DocField('group')+' IN (''customFields'',''dates'',''position'',''lifecycle'')))',
      DocField('createdAt')+','+DocField('_id')+' LIMIT '+IntToStr(Limit+1));
    Truncated:=HistoryRows.Count>Limit;
    DecimalFormat:=DefaultFormatSettings; DecimalFormat.DecimalSeparator:='.';
    Current:=Totals;
    for I:=Min(Limit,HistoryRows.Count)-1 downto 0 do Apply(HistoryRows.Objects[I],'previousContent');
    Last:=Totals;
    Point(StartAt,Last,'start');
    Issues:=TJSONArray.Create; Reply.Add('inconsistentAt',Issues);
    Next:=Default(TScopeTotal);
    for I:=0 to StartCards.Count-1 do
    begin
      Entry:=StartCards.Objects[I];
      if Partial and (Cards.IndexOf(Str(Entry,'cardId'))<0) then Continue;
      Data:=Entry.Find('estimate');
      if Estimate(Data,Next.Completed) then Next.Scope:=Next.Scope+Next.Completed else Inc(Next.Unknown);
    end;
    if (Last.Scope<>Next.Scope) or (Last.Unknown<>Next.Unknown) then Issues.Add('start');
    for I:=0 to Min(Limit,HistoryRows.Count)-1 do
    begin
      History:=HistoryRows.Objects[I];
      At:=Millis(History.Find('createdAt'));
      if At>EndAt then Break;
      if At<StartAt then Continue;
      if not Apply(History,'newContent') then Continue;
      Next:=Totals;
      if Different(Next,Last) then begin Point(At,Next,Str(History,'group')); Last:=Next; end;
    end;
    if FinalCards<>nil then
    begin
      Next:=Default(TScopeTotal);
      for I:=0 to FinalCards.Count-1 do
      begin
        Entry:=FinalCards.Objects[I];
        if Entry.Get('archived',False) or (Partial and (Cards.IndexOf(Str(Entry,'cardId'))<0)) then Continue;
        Data:=Entry.Find('estimate');
        if Estimate(Data,Next.Scope) then
        begin
          Last.Scope:=Last.Scope-Next.Scope;
          if Entry.Get('done',False) then Last.Completed:=Last.Completed-Next.Scope;
        end;
      end;
      if (Abs(Last.Scope)>1e-9) or (Abs(Last.Completed)>1e-9) then Issues.Add('close');
    end
    else if not Ended and Different(Current,Last) then Issues.Add('now');
    if Truncated then Issues.Add('truncated');
    Reply.Add('truncated',Truncated);
    Reply.Add('consistent',Issues.Count=0);
    Reply.Add('unit',Str(Start,'unit'));
    Reply.Add('from',JsonDate(StartAt));
    Reply.Add('until',JsonDate(EndAt));
    Result:=200;
  finally FinalCards.Free; StartCards.Free; HistoryRows.Free; DoneLists.Free; Cards.Free; Sprint.Free; end;
end;

function ReadScrumScopeHistory(Db:TWLDb; const UserId,BoardId,SprintId:string; out Reply:TJSONObject):Integer;
begin
  Reply:=nil;
  if (BoardId='') or (SprintId='') or (Length(UTF8Decode(SprintId))>200) or (Pos(#0,BoardId+SprintId)>0) then Exit(400);
  if not Db.BeginRead then Exit(409);
  try
    try Result:=ScopeHistorySnapshot(Db,UserId,BoardId,SprintId,Reply);
    except FreeAndNil(Reply); Result:=409; end;
  finally
    if not Db.EndRead then begin FreeAndNil(Reply); Result:=409; end;
  end;
end;

function ReplayScrumMetadata(Db:TWLDb; const UserId,Direction:string; Row:TJSONObject; out Error:string; const ReceiptSql:string=''; Pending:TJSONObject=nil; const PendingRaw:string=''):Boolean;
const PlanningHints='{"revision":"int","createdAt":"date","updatedAt":"date","plannedStart":"date",'+
  '"plannedEnd":"date","releasedAt":"date","startsAt":"date","startedAt":"date","cancelledAt":"date",'+
  '"completedAt":"date","startSnapshot":{"at":"date","rowCount":"int","chunks":"int"},'+
  '"closeSnapshot":{"at":"date","rowCount":"int","chunks":"int"},"provenance":{"sourceTimestamp":"date"}}';
var VerifySql,ContainerGuard,TargetScope:string;
  Before,After,Put,Expected,Current,Flags,BeforeSide,AfterSide:TJSONObject;
  Kind,OtherKind,Id,OtherId,BoardId,TableName,ColumnName,Guard,Scope,Original,Sql,RawTable,HistoryTable,HistoryColumn,Key,Condition,HistoryGuard:string;
  Value:TJSONData; Rows:TWLRows; Policy:TFieldPolicy;
  Planning,Missing,Remove,BeforeNull,AfterNull,Closing,CardsOnly,WholeBatch,Container,ImportedCreation:Boolean;
  ContainerRevision,SprintRevision:Int64;
  SprintApplied:Boolean;
  NativeTable,Collection,Mutation,Predicate,CardSql,CardChecks,BatchId,BatchScope,HistoryChecks,DailySql:string;
  PriorRecords,NextRecords,LiveCards,TargetCards,Parts:TJSONArray;
  CardRevisions:TJSONObject;
  SprintIndex,Index,PendingOffset,PendingCount:Integer;
  CompletedRecords,CompletedParts,OperationId,NewIncarnation:string;

  function CompletionSql(Plan:TJSONObject):string;
  var Receipt,Hints,SideHints,EntryHints,DocumentHints,Doc,DateHints:TJSONObject;
    Side,Field:string; Records,RecordHints:TJSONArray; Entry,Value:TJSONData; RecordIndex:Integer;
    Stamp:Int64;

    procedure EncodeDate(Target,Types:TJSONObject; const Name:string);
    var Parsed:TDateTime;
    begin
      Value:=Target.Find(Name);
      if (Value is TJSONString) and TryISO8601ToDate(Value.AsString,Parsed,True) then
      begin
        Target.Delete(Name);
        Target.Add(Name,DateTimeToUnix(Parsed,True)*1000+MilliSecondOf(Parsed));
        Types.Add(Name,'date');
      end;
    end;
  begin
    Hints:=TJSONObject.Create;
    try
      for Side in ['before','content'] do
      begin
        SideHints:=TJSONObject.Create; Hints.Add(Side,SideHints);
        RecordHints:=TJSONArray.Create; SideHints.Add('records',RecordHints);
        Records:=Plan.Objects[Side].Arrays['records'];
        for RecordIndex:=0 to Records.Count-1 do
        begin
          Entry:=Records.Items[RecordIndex];
          EntryHints:=TJSONObject.Create; RecordHints.Add(EntryHints);
          if Pos('scrum-',Str(TJSONObject(Entry),'type'))<>1 then Continue;
          Value:=TJSONObject(Entry).Find('document');
          if not (Value is TJSONObject) then Continue;
          Doc:=TJSONObject(Value);
          DocumentHints:=TJSONObject.Create; EntryHints.Add('document',DocumentHints);
          for Field in ['createdAt','plannedStart','plannedEnd','releasedAt','startsAt','startedAt','cancelledAt','completedAt'] do
            EncodeDate(Doc,DocumentHints,Field);
          for Field in ['startSnapshot','closeSnapshot','provenance'] do
            if Doc.Find(Field) is TJSONObject then
            begin
              DateHints:=TJSONObject.Create; DocumentHints.Add(Field,DateHints);
              EncodeDate(Doc.Objects[Field],DateHints,IfThen(Field='provenance','sourceTimestamp','at'));
            end;
        end;
      end;
      Stamp:=NowMs;
      Receipt:=TJSONObject.Create(['_id',OperationId,'version',1,'boardId',BoardId,
        'rowId',Str(Row,'_id'),'userId',UserId,'direction',Direction,'sourceHash',Str(Row,'integrityHash'),
        'planHash',ScrumCompletionPlanHash(TypedDocument(Plan.AsJSON,'',Hints.AsJSON)),'completedAt',Stamp]);
      try
        Receipt.Add('checksum',ScrumCompletionChecksum(Receipt,Stamp));
        Result:=InsertDocSql(Db,'scrumHistoryCompletions',Receipt,'{"version":"int","completedAt":"date"}');
      finally Receipt.Free; end;
    finally Hints.Free; end;
  end;

  function InitialCompletionSql:string;
  var Plan,Stored:TJSONObject; Revision,PriorIncarnation,NextIncarnation:TJSONData;
    Entry:TJSONObject; RecordIndex:Integer;
  begin
    PriorIncarnation:=TJSONNull.Create;
    if CardsOnly or (Planning and Missing) then Revision:=TJSONNull.Create
    else if Container then Revision:=TJSONInt64Number.Create(ContainerRevision)
    else
    begin
      if Planning then Stored:=ExactObject(PlainDocument(Original))
      else Stored:=ExactObject(Original);
      try
        if Planning then
        begin
          Revision:=TJSONInt64Number.Create(Stored.Get('revision',Int64(0)));
          if Str(Stored,'incarnation')<>'' then
          begin
            PriorIncarnation.Free;
            PriorIncarnation:=Stored.Find('incarnation').Clone;
          end;
        end
        else Revision:=TJSONInt64Number.Create(Stored.Get('scrumRevision',Int64(0)));
      finally Stored.Free; end;
    end;
    Plan:=TJSONObject.Create(['_id',BoardId,'rowId',Str(Row,'_id'),'userId',UserId,
      'direction',Direction,'operationId',OperationId,'before',Row.Find(IfThen(Direction='undo',
      'newContent','previousContent')).Clone,'content',Row.Find(IfThen(Direction='undo',
      'previousContent','newContent')).Clone,'revisions',TJSONArray.Create]);
    try
      if Planning or CardsOnly then Plan.Add('incarnations',TJSONArray.Create);
      for RecordIndex:=0 to Plan.Objects['content'].Arrays['records'].Count-1 do
      begin
        Entry:=Plan.Objects['content'].Arrays['records'].Objects[RecordIndex];
        if (Closing or CardsOnly) and (Str(Entry,'type')='card') then
        begin
          Plan.Arrays['revisions'].Add(CardRevisions.Find(Str(Entry,'id')).Clone);
          Plan.Arrays['incarnations'].Add(TJSONObject.Create(['before',TJSONNull.Create,'after',TJSONNull.Create]));
        end
        else
        begin
          Plan.Arrays['revisions'].Add(Revision.Clone);
          if Planning then
          begin
            if Remove then NextIncarnation:=TJSONNull.Create
            else if Missing then NextIncarnation:=TJSONString.Create(NewIncarnation)
            else NextIncarnation:=PriorIncarnation.Clone;
            Plan.Arrays['incarnations'].Add(TJSONObject.Create(
              ['before',PriorIncarnation.Clone,'after',NextIncarnation]));
          end;
        end;
      end;
      Result:=CompletionSql(Plan);
    finally Plan.Free; PriorIncarnation.Free; Revision.Free; end;
  end;

  function NormalizeDates(Doc:TJSONObject; const Keys:array of string):Boolean;
  var Field:string; Date:TJSONData; Stamp:TDateTime; Millis:Int64;
  begin
    for Field in Keys do
    begin
      Date:=Doc.Find(Field);
      if (Date=nil) or (Date.JSONType=jtNull) then Continue;
      if Date is TJSONNumber then
      begin
        if not TryStrToInt64(Date.AsJSON,Millis) then Exit(False);
        Continue;
      end;
      if not (Date is TJSONString) or not TryISO8601ToDate(Date.AsString,Stamp,True) then Exit(False);
      Millis:=DateTimeToUnix(Stamp,True)*1000+MilliSecondOf(Stamp);
      Doc.Delete(Field); Doc.Add(Field,Millis);
    end;
    Result:=True;
  end;

  // Check the resulting revision even for views with INSTEAD OF triggers,
  // where SQLite changes() cannot tell us whether the document was stored.
  procedure VerifyRevision(const Tbl,Col,WhereSql,Field:string; Revision:Int64);
  begin
    if Direction<>'restore' then Exit;
    VerifySql:=VerifySql+'SELECT CASE WHEN EXISTS(SELECT 1 FROM '+Tbl+' WHERE '+WhereSql+
      ' AND json_extract('+Col+','+Q('$.'+Field)+')='+IntToStr(Revision)+
      ') THEN 1 ELSE json(''Scrum revision changed'') END; '+LineEnding;
  end;

  function NormalizePlanning(Doc:TJSONObject):Boolean;
  var Provenance,Snapshot:TJSONData; SnapshotKey:string;
  begin
    StripScrumPlanningRuntime(Doc);
    if not NormalizeDates(Doc,['createdAt','plannedStart','plannedEnd','releasedAt','startsAt','startedAt','cancelledAt','completedAt']) then Exit(False);
    for SnapshotKey in ['startSnapshot','closeSnapshot'] do
    begin
      Snapshot:=Doc.Find(SnapshotKey);
      if (Snapshot is TJSONObject) and not NormalizeDates(TJSONObject(Snapshot),['at']) then Exit(False);
    end;
    Provenance:=Doc.Find('provenance');
    Result:=not (Provenance is TJSONObject) or NormalizeDates(TJSONObject(Provenance),['sourceTimestamp']);
  end;

  function RequireActiveSprintSettings(Target:TJSONObject):Boolean;
  const Settings:array[0..3] of string=('estimateSource','estimateCustomFieldId','estimateUnit','completionPolicy');
    SnapshotFields:array[0..3] of string=('estimateSource','estimateCustomFieldId','unit','completionPolicy');
    Defaults:array[0..3] of string=('poker','','points','dueComplete');
  var Setting,Default,Constraints:string; Snapshot:TJSONObject; Entry:TJSONData; I:Integer;
  begin
    Entry:=Target.Find('startSnapshot');
    Snapshot:=nil;
    if Entry is TJSONObject then Snapshot:=TJSONObject(Entry);
    if Snapshot=nil then Exit(False);
    Constraints:='EXISTS(SELECT 1 FROM boards WHERE id='+Q(BoardId);
    for I:=Low(Settings) to High(Settings) do
    begin
      Setting:=Settings[I]; Default:=Defaults[I];
      Constraints:=Constraints+' AND COALESCE(json_extract(settings_json,'+
        Q('$.scrum.'+Setting)+'),'+Q(Default)+')='+Q(Snapshot.Get(SnapshotFields[I],Default));
    end;
    Guard:=Guard+' AND '+Constraints+')';
    Result:=True;
  end;

  function SprintTransitionAllowed(Stored,Target:TJSONObject):Boolean;
  var FromState,ToState,OriginalState,RecordedState,SnapshotRaw,SnapshotTable,SnapshotKind:string;
    Snapshot:TJSONObject; Entry:TJSONData; Chunks:Integer; AtMs:Int64;
  begin
    FromState:=Str(Stored,'state'); ToState:=Str(Target,'state');
    if (FromState='planned') and (ToState='planned') then Exit(True);
    if (Before=nil) or (After=nil) or Remove then Exit(False);
    OriginalState:=Str(Before,'state'); RecordedState:=Str(After,'state');
    if not (((OriginalState='planned') and (RecordedState='active')) or
      (((OriginalState='planned') or (OriginalState='active')) and (RecordedState='cancelled')) or
      (Closing and (OriginalState='active') and (RecordedState='closed'))) then Exit(False);
    if ((FromState<>OriginalState) and (FromState<>RecordedState)) or
      ((ToState<>OriginalState) and (ToState<>RecordedState)) then Exit(False);
    for SnapshotKind in ['start','close'] do
    begin
      Entry:=Target.Find(SnapshotKind+'Snapshot');
      Snapshot:=nil;
      if Entry is TJSONObject then Snapshot:=TJSONObject(Entry);
      if (Snapshot<>nil) and (Str(Snapshot,'stored')='rows') then
      begin
        Chunks:=Snapshot.Get('chunks',-1);
        if (Chunks<0) or (Chunks>100000) then Exit(False);
        if Chunks>0 then
        begin
          Entry:=Snapshot.Find('at');
          if (Entry=nil) or not TryStrToInt64(Entry.AsJSON,AtMs) or
            not CollectionTable(Db,'scrumSnapshotRows',SnapshotRaw,SnapshotTable) then Exit(False);
          Guard:=Guard+' AND (SELECT count(DISTINCT json_extract(_ferretdb_sjson,''$.chunk'')) FROM '+
            SnapshotTable+' WHERE '+DocField('boardId')+'='+Q(BoardId)+' AND '+DocField('sprintId')+
            '='+Q(Id)+' AND '+DocField('kind')+'='+Q(SnapshotKind)+' AND '+DocField('at')+'='+IntToStr(AtMs)+
            ' AND '+DocField('chunk')+' BETWEEN 0 AND '+IntToStr(Chunks-1)+')='+IntToStr(Chunks);
        end;
      end;
    end;
    Result:=(ToState<>'active') or RequireActiveSprintSettings(Target);
  end;

  function PreparePlanningUpdate(out Literal:string):Boolean;
  var Stored,Comparable,Target,Source:TJSONObject; Field:string; Entry:TJSONData; Revision:Int64;
  begin
    Result:=False;
    if IsShared(Db) then Stored:=ExactObject(PlainDocument(Original)) else Stored:=ExactObject(Original);
    Comparable:=TJSONObject(Stored.Clone);
    Target:=TJSONObject(Put.Clone);
    Source:=nil;
    try
      if not NormalizePlanning(Comparable) or not NormalizePlanning(Target) then Exit;
      if (Direction<>'restore') or Closing then
      begin
        Source:=TJSONObject(Expected.Clone);
        if not NormalizePlanning(Source) then Exit;
        if (CanonicalHistoryValue(Comparable)<>CanonicalHistoryValue(Source)) and
          ((Direction<>'restore') or (CanonicalHistoryValue(Comparable)<>CanonicalHistoryValue(Target))) then Exit;
      end;
      if (Kind='scrum-sprint') and not (ImportedCreation and Remove and
        (Str(Stored,'state')=Str(Target,'state'))) and not SprintTransitionAllowed(Stored,Target) then Exit;
      for Field in ['createdAt','createdBy'] do
        if CanonicalHistoryValue(Comparable.Find(Field))<>CanonicalHistoryValue(Target.Find(Field)) then Exit;
      Entry:=Stored.Find('revision');
      if (Entry=nil) or not TryStrToInt64(Entry.AsJSON,Revision) or (Revision<0) or (Revision>=High(LongInt)) then Exit;
      for Field in ['incarnation','rolloverPending','rolloverTotal','rolloverDone','rolloverError','rolloverLease'] do
      begin
        Entry:=Stored.Find(Field);
        if Entry<>nil then Target.Add(Field,Entry.Clone);
      end;
      Target.Add('revision',Revision+1);
      VerifyRevision(TableName,ColumnName,Scope,'revision',Revision+1);
      Target.Add('updatedAt',NowMs);
      Target.Add('updatedBy',UserId);
      if IsShared(Db) then
      begin
        Literal:=Q(TypedDocument(Target.AsJSON,Original,PlanningHints));
        Literal:='CASE WHEN typeof('+ColumnName+')=''blob'' THEN jsonb('+Literal+') ELSE '+Literal+' END';
      end
      else Literal:=Q(Target.AsJSON);
      Result:=True;
    finally Source.Free; Target.Free; Comparable.Free; Stored.Free; end;
  end;

  function Metadata(Records:TJSONArray; out Kind,Id:string; out IsNull:Boolean; Index:Integer=0):TJSONObject;
  var RecordData,Document,V:TJSONData;
  begin
    Result:=nil; IsNull:=False;
    if (Index<0) or (Index>=Records.Count) then Exit;
    RecordData:=Records.Items[Index];
    if not (RecordData is TJSONObject) then Exit;
    Kind:=Str(TJSONObject(RecordData),'type');
    Id:=Str(TJSONObject(RecordData),'id');
    Document:=TJSONObject(RecordData).Find('document');
    IsNull:=(Document<>nil) and (Document.JSONType=jtNull);
    if not (Document is TJSONObject) or (Str(TJSONObject(Document),'_id')<>Id) or
      (Str(TJSONObject(Document),'boardId')<>BoardId) then Exit;
    if (Kind='scrum-sprint') or (Kind='scrum-release') or (Kind='scrum-event') then Exit(TJSONObject(Document));
    V:=TJSONObject(Document).Find('scrum');
    if V is TJSONObject then Result:=TJSONObject(V);
  end;

  function RequireReferences(const Single,Multiple,Collection,NativeTable:string;
    BatchRecords:TStringList=nil; RemovingBatch:Boolean=False):Boolean;
  var RefNames:TStringList; Entry:TJSONData; Id,Refs,Raw,Tbl,Col,Check:string; J:Integer;
    function Add(Value:TJSONData):Boolean;
    begin
      if (Value=nil) or (Value.JSONType=jtNull) then Exit(True);
      Result:=(Value is TJSONString) and (Value.AsString<>'') and (Pos(#0,Value.AsString)=0);
      if not Result then Exit;
      if (BatchRecords<>nil) and (BatchRecords.IndexOf(Value.AsString)>=0) then Exit(not RemovingBatch);
      RefNames.Add(Value.AsString);
    end;
  begin
    RefNames:=TStringList.Create;
    try
      RefNames.CaseSensitive:=True; RefNames.Sorted:=True; RefNames.Duplicates:=dupIgnore;
      if (Single<>'') and not Add(Put.Find(Single)) then Exit(False);
      Entry:=Put.Find(Multiple);
      if (Entry<>nil) and (Entry.JSONType<>jtNull) then
      begin
        if not (Entry is TJSONArray) or (Entry.Count>1000) then Exit(False);
        for J:=0 to Entry.Count-1 do if not Add(Entry.Items[J]) then Exit(False);
      end;
      if RefNames.Count=0 then Exit(True);
      Refs:='';
      for Id in RefNames do
      begin
        if Refs<>'' then Refs:=Refs+',';
        Refs:=Refs+Q(Id);
      end;
      if Collection='cards' then
      begin
        Check:='(SELECT count(*) FROM cards WHERE boardId='+Q(BoardId)+
          ' AND archived=0 AND deletedAt IS NULL AND id IN ('+Refs+'))='+IntToStr(RefNames.Count);
        Guard:=Guard+' AND '+Check;
        Exit(Length(Db.Query('SELECT 1 WHERE '+Check))=1);
      end;
      if IsShared(Db) then
      begin
        if not CollectionTable(Db,Collection,Raw,Tbl) then Exit(False);
        Col:='_ferretdb_sjson';
      end
      else
      begin
        if Length(Db.Query('SELECT 1 FROM sqlite_master WHERE name='+Q(NativeTable)))<>1 then Exit(False);
        Tbl:=NativeTable; Col:='document';
      end;
      Check:='(SELECT count(DISTINCT json_extract('+Col+',''$._id'')) FROM '+Tbl+' WHERE json_extract('+Col+
        ',''$.boardId'')='+Q(BoardId)+' AND json_extract('+Col+',''$._id'') IN ('+Refs+'))='+IntToStr(RefNames.Count);
      Guard:=Guard+' AND '+Check;
      Result:=Length(Db.Query('SELECT 1 WHERE '+Check))=1;
    finally RefNames.Free; end;
  end;

  function RecordsOnSide(Part:TJSONObject; const Field:string):TJSONArray;
  var Content,Records:TJSONData;
  begin
    Result:=nil;
    Content:=Part.Find(Field);
    if not (Content is TJSONObject) then Exit;
    Records:=TJSONObject(Content).Find('records');
    if Records is TJSONArray then Result:=TJSONArray(Records);
  end;

  function BatchFilter(const Column:string):string;
  begin
    Result:='json_extract('+Column+',''$.boardId'')='+Q(BoardId)+
      ' AND json_extract('+Column+',''$.group'')=''scrum'''+
      ' AND json_extract('+Column+',''$.entityType'')=''scrum'''+
      ' AND json_extract('+Column+',''$.batchId'')='+Q(BatchId);
  end;

  function LoadParts:Boolean;
  var Part:TJSONObject; PreviousSide,NextSide:TJSONArray; I,J:Integer; Selected,Completed:Boolean;
  begin
    Result:=False;
    if not WholeBatch then Parts.Add(Row.Clone)
    else
    begin
      if Pos(#0,BatchId)>0 then Exit;
      Parts.Free;
      Parts:=FindDocs(Db,'changeHistory',BatchFilter('_ferretdb_sjson'),DocField('createdAt'));
    end;
    Selected:=False;
    for I:=0 to Parts.Count-1 do
    begin
      Part:=Parts.Objects[I];
      if not ValidHistoryRowHash(Part) then Exit;
      if Str(Part,'_id')=Str(Row,'_id') then
      begin
        if Str(Part,'integrityHash')<>Str(Row,'integrityHash') then Exit;
        Selected:=True;
        PendingOffset:=PriorRecords.Count;
      end;
      if BatchId<>'' then
        if (Str(Part,'entityId')<>BoardId) or (Str(Part,'userId')<>Str(Row,'userId')) or
          (Str(Part,'changeType')<>Str(Row,'changeType')) then Exit;
      PreviousSide:=RecordsOnSide(Part,'previousContent');
      NextSide:=RecordsOnSide(Part,'newContent');
      if (PreviousSide=nil) or (NextSide=nil) or (PreviousSide.Count=0) or
        (PreviousSide.Count<>NextSide.Count) or (PreviousSide.Count>1000) then Exit;
      if Str(Part,'_id')=Str(Row,'_id') then PendingCount:=PreviousSide.Count;
      Completed:=(Pending<>nil) and WholeBatch and (Str(Part,'_id')<>Str(Row,'_id')) and
        (Part.Get('undone',False)=(Direction='undo'));
      CompletedParts:=CompletedParts+IfThen(Completed,'1','0');
      for J:=0 to PreviousSide.Count-1 do
      begin
        CompletedRecords:=CompletedRecords+IfThen(Completed,'1','0');
        PriorRecords.Add(PreviousSide.Items[J].Clone);
        NextRecords.Add(NextSide.Items[J].Clone);
      end;
    end;
    Result:=Selected;
  end;

  function BatchComplete:Boolean;
  var Snapshot,Cards:TJSONData; Count:Integer;
  begin
    Snapshot:=After.Find('closeSnapshot');
    if not (Snapshot is TJSONObject) then Exit(False);
    Cards:=TJSONObject(Snapshot).Find('cards');
    if Cards is TJSONArray then Count:=Cards.Count
    else Count:=TJSONObject(Snapshot).Get('rowCount',-1);
    Result:=Count=PriorRecords.Count-1;
  end;

  function PartGuard(Part:TJSONObject; Completed:Boolean=False):string;
  begin
    Result:='EXISTS(SELECT 1 FROM '+HistoryTable+' WHERE json_extract('+HistoryColumn+
      ',''$._id'')='+Q(Str(Part,'_id'))+' AND json_extract('+HistoryColumn+',''$.boardId'')='+Q(BoardId)+
      ' AND json_extract('+HistoryColumn+',''$.integrityHash'')='+Q(Str(Part,'integrityHash'));
    if BatchId<>'' then Result:=Result+' AND '+BatchScope;
    if Direction<>'restore' then
      Result:=Result+' AND json_type('+HistoryColumn+',''$.undone'')='+IfThen((Direction='redo')<>Completed,'''true''','''false''')+
        ' AND COALESCE(json_type('+HistoryColumn+',''$.superseded''),'''')<>''true''';
    Result:=Result+')';
  end;

  function PrepareCloseCards:Boolean;
  var Index:Integer; OldMeta,NewMeta,StoredMeta,Extra,SprintTarget:TJSONObject;
    OldKind,NewKind,CardId,NewId,CardScope,SprintGuard:string; IsNull:Boolean; CardRows:TWLRows;
    Seen:TStringList; Entry:TJSONData; Applied:Boolean; SavedRevision,LiveRevision:Int64;
  begin
    Result:=False;
    SprintTarget:=Put; SprintGuard:=Guard;
    Seen:=TStringList.Create;
    try
      Seen.Sorted:=True; Seen.CaseSensitive:=True;
      for Index:=0 to PriorRecords.Count-1 do
      begin
        if Index=SprintIndex then Continue;
        OldMeta:=Metadata(PriorRecords,OldKind,CardId,IsNull,Index);
        NewMeta:=Metadata(NextRecords,NewKind,NewId,IsNull,Index);
        if (OldMeta=nil) or (NewMeta=nil) or (OldKind<>'card') or (NewKind<>'card') or
          (CardId='') or (CardId<>NewId) or (Pos(#0,CardId)>0) or (Seen.IndexOf(CardId)>=0) then Exit;
        Seen.Add(CardId);
        if not CardsOnly and ((Str(OldMeta,'sprintId')<>Id) or
          ((Str(NewMeta,'sprintId')<>'') and (Str(NewMeta,'sprintId')<>Str(After,'rolloverSprintId')))) then Exit;
        if Direction='undo' then begin Put:=OldMeta; OldMeta:=NewMeta; end else Put:=NewMeta;
        Guard:='1';
        if not RequireReferences('sprintId','pastSprintIds','scrumSprints','_wl_scrum_sprints') or
          not RequireReferences('releaseId','releaseIds','scrumReleases','_wl_scrum_releases') then Exit;
        CardScope:='id='+Q(CardId)+' AND boardId='+Q(BoardId)+' AND deletedAt IS NULL';
        CardRows:=Db.Query('SELECT extra_json FROM cards WHERE '+CardScope);
        if Length(CardRows)<>1 then Exit;
        Extra:=ExactObject(CardRows[0][0]);
        try
          Entry:=Extra.Find('scrum');
          if not (Entry is TJSONObject) then Exit;
          StoredMeta:=TJSONObject(Entry);
          CardRevisions.Add(CardId,Extra.Get('scrumRevision',Int64(0)));
          Applied:=CompletedRecords[Index+1]='1';
          if Applied and (CanonicalHistoryValue(StoredMeta)<>CanonicalHistoryValue(Put)) then
          begin Error:='scrum-conflict'; Exit; end;
          if (Pending<>nil) and (Index>=PendingOffset) and (Index<PendingOffset+PendingCount) then
          begin
            Entry:=Pending.Arrays['revisions'].Items[Index-PendingOffset];
            if not (Entry is TJSONNumber) or not TryStrToInt64(Entry.AsJSON,SavedRevision) or
              (SavedRevision<0) or (SavedRevision>=High(LongInt)) then Exit;
            LiveRevision:=Extra.Get('scrumRevision',Int64(0));
            Applied:=(LiveRevision=SavedRevision+1) and
              (CanonicalHistoryValue(StoredMeta)=CanonicalHistoryValue(Put));
            if not Applied and (LiveRevision<>SavedRevision) then Exit;
          end;
          if not Applied and (CanonicalHistoryValue(StoredMeta)<>CanonicalHistoryValue(OldMeta)) and
            ((Direction<>'restore') or (CanonicalHistoryValue(StoredMeta)<>CanonicalHistoryValue(Put))) then Exit;
          LiveCards.Add(TJSONObject.Create(['type','card','id',CardId,'document',
            TJSONObject.Create(['_id',CardId,'boardId',BoardId,'scrum',StoredMeta.Clone])]));
          TargetCards.Add(TJSONObject.Create(['type','card','id',CardId,'document',
            TJSONObject.Create(['_id',CardId,'boardId',BoardId,'scrum',Put.Clone])]));
          if not Applied then VerifyRevision('cards','extra_json',CardScope,'scrumRevision',
            Extra.Get('scrumRevision',Int64(0))+1);
          CardScope:=CardScope+' AND extra_json='+Q(CardRows[0][0]);
          CardChecks:=CardChecks+'SELECT CASE WHEN '+Guard+' AND EXISTS(SELECT 1 FROM cards WHERE '+CardScope+
            ') THEN 1 ELSE json(''Scrum card changed'') END; ';
          if not Applied then CardSql:=CardSql+'UPDATE cards SET extra_json=json_set(extra_json,''$.scrum'',json('+Q(Put.AsJSON)+
            '),''$.scrumRevision'',COALESCE(json_extract(extra_json,''$.scrumRevision''),0)+1) WHERE '+CardScope+'; ';
        finally Extra.Free; end;
      end;
      Result:=True;
    finally Put:=SprintTarget; Guard:=SprintGuard; Seen.Free; end;
  end;

  function ReplayableImportedSprint(Doc:TJSONObject):Boolean;
  var State:string; StartSnap,CloseSnap:TJSONData;
  begin
    State:=Str(Doc,'state');
    if State='planned' then Exit(True);
    if Direction='restore' then Exit(False);
    StartSnap:=Doc.Find('startSnapshot');
    CloseSnap:=Doc.Find('closeSnapshot');
    if State='cancelled' then
      Exit((CloseSnap=nil) and ((StartSnap=nil) or
        ((StartSnap is TJSONObject) and (Str(TJSONObject(StartSnap),'stored')=''))));
    if State='active' then
      Exit((CloseSnap=nil) and (StartSnap is TJSONObject) and (Str(TJSONObject(StartSnap),'stored')=''));
    Result:=(State='closed') and (StartSnap is TJSONObject) and (CloseSnap is TJSONObject) and
      (Str(TJSONObject(StartSnap),'stored')='') and (Str(TJSONObject(CloseSnap),'stored')='');
  end;

  function PrepareImportedObservations(BatchItems:TJSONArray=nil):Boolean;
  const Hints='{"startedAt":"date","capturedAt":"date","snapshot":{"at":"date"}}';
  var Content,Observations,RecordData:TJSONData; Expected,Stored:TJSONObject;
    Seen:TStringList; Tbl,Raw,Col,DailyScope,ObservationId,RowScope,Snapshot:string;
    J:Integer; Found:TWLRows;
  begin
    Result:=False;
    Content:=Row.Find('newContent');
    Observations:=nil;
    if BatchItems<>nil then Observations:=BatchItems
    else if Content is TJSONObject then Observations:=TJSONObject(Content).Find('dailyObservations');
    if Observations=nil then Exit(True);
    if not (Observations is TJSONArray) or (Observations.Count=0) or (Observations.Count>10000) or
      (Direction='restore') then Exit;
    if IsShared(Db) then
    begin
      if not CollectionTable(Db,'scrumDailySnapshots',Raw,Tbl) then Exit;
      Col:='_ferretdb_sjson';
    end
    else
    begin
      Tbl:='_wl_scrum_daily_snapshots'; Col:='document';
      if Length(Db.Query('SELECT 1 FROM sqlite_master WHERE name='+Q(Tbl)))<>1 then Exit;
    end;
    DailyScope:='json_extract('+Col+',''$.boardId'')='+Q(BoardId)+
      ' AND json_extract('+Col+',''$.sprintId'')='+Q(Id);
    DailySql:='SELECT CASE WHEN (SELECT count(*) FROM '+Tbl+' WHERE '+DailyScope+')='+
      IfThen(Remove,IntToStr(Observations.Count),'0')+' THEN 1 ELSE json(''Scrum observations changed'') END; ';
    Seen:=TStringList.Create;
    try
      Seen.Sorted:=True; Seen.CaseSensitive:=True;
      for J:=0 to Observations.Count-1 do
      begin
        RecordData:=Observations.Items[J];
        if not (RecordData is TJSONObject) then Exit;
        Expected:=TJSONObject(RecordData);
        ObservationId:=Str(Expected,'_id');
        if (ObservationId='') or (Pos(#0,ObservationId)>0) or (Seen.IndexOf(ObservationId)>=0) or
          (Str(Expected,'boardId')<>BoardId) or (Str(Expected,'sprintId')<>Id) then Exit;
        Seen.Add(ObservationId);
        if Remove then
        begin
          RowScope:=DailyScope+' AND json_extract('+Col+',''$._id'')='+Q(ObservationId);
          Found:=Db.Query('SELECT json('+Col+') FROM '+Tbl+' WHERE '+RowScope);
          if Length(Found)<>1 then Exit;
          Snapshot:=Found[0][0];
          if IsShared(Db) then Stored:=ExactObject(PlainDocument(Snapshot)) else Stored:=ExactObject(Snapshot);
          try
            if CanonicalHistoryValue(Stored)<>CanonicalHistoryValue(Expected) then Exit;
          finally Stored.Free; end;
          DailySql:=DailySql+'SELECT CASE WHEN EXISTS(SELECT 1 FROM '+Tbl+' WHERE '+RowScope+
            ' AND json('+Col+')='+Q(Snapshot)+') THEN 1 ELSE json(''Scrum observation changed'') END; ';
        end
        else if IsShared(Db) then DailySql:=DailySql+InsertDocSql(Db,'scrumDailySnapshots',Expected,Hints)
        else DailySql:=DailySql+'INSERT INTO '+Tbl+'(id,boardId,document) VALUES('+Q(ObservationId)+','+
          Q(BoardId)+','+Q(Expected.AsJSON)+'); ';
      end;
      if Remove then DailySql:=DailySql+'DELETE FROM '+Tbl+' WHERE '+DailyScope+'; ';
      Result:=True;
    finally Seen.Free; end;
  end;

  procedure GuardPlanningRemoval(const ImportedEventIds:string='NULL'; const ImportedCardIds:string=''; const ImportedSprintIds:string='');
  var Single,Multiple,Tbl,Raw,Col,Source,Excluded:string;

    procedure ExcludeReferences(const Collection,NativeTable,Path:string);
    begin
      if IsShared(Db) then
      begin
        if not CollectionTable(Db,Collection,Raw,Tbl) then Exit;
        Col:='_ferretdb_sjson';
      end
      else
      begin
        if (NativeTable='') or (Length(Db.Query('SELECT 1 FROM sqlite_master WHERE name='+Q(NativeTable)))<>1) then Exit;
        Tbl:=NativeTable; Col:='document';
      end;
      Excluded:='';
      if (Collection='scrumEvents') and (ImportedEventIds<>'NULL') then Excluded:=' AND json_extract('+Col+',''$._id'') NOT IN ('+ImportedEventIds+')';
      if (Collection='scrumSprints') and (ImportedSprintIds<>'') then
        Excluded:=' AND json_extract('+Col+',''$._id'') NOT IN ('+ImportedSprintIds+')';
      Guard:=Guard+' AND NOT EXISTS(SELECT 1 FROM '+Tbl+' WHERE json_extract('+Col+
        ',''$.boardId'')='+Q(BoardId)+' AND json_extract('+Col+','+Q(Path)+')='+Q(Id)+Excluded+')';
    end;

  begin
    if Kind='scrum-event' then Exit;
    if Kind='scrum-sprint' then begin Single:='sprintId'; Multiple:='pastSprintIds'; end
    else begin Single:='releaseId'; Multiple:='releaseIds'; end;
    Source:='cards.extra_json';
    Excluded:='';
    if ImportedCardIds<>'' then Excluded:=' AND id NOT IN ('+ImportedCardIds+')';
    Guard:=Guard+' AND NOT EXISTS(SELECT 1 FROM cards WHERE boardId='+Q(BoardId)+Excluded+
      ' AND (json_extract('+Source+','+Q('$.scrum.'+Single)+')='+Q(Id)+
      ' OR EXISTS(SELECT 1 FROM json_each('+Source+','+Q('$.scrum.'+Multiple)+') WHERE value='+Q(Id)+')))';
    ExcludeReferences('swimlanes','','$.scrum.'+Single);
    if Kind='scrum-sprint' then
    begin
      ExcludeReferences('scrumEvents','_wl_scrum_events','$.sprintId');
      ExcludeReferences('scrumSprints','_wl_scrum_sprints','$.rolloverSprintId');
      if DailySql='' then ExcludeReferences('scrumDailySnapshots','_wl_scrum_daily_snapshots','$.sprintId');
    end;
  end;

  function ReplayImportedPlanningBatch:Boolean;
  var Changed,Checks,Statements,Raw,LiveSql,EventIds,CardIds,SprintIds,SprintRef,RefTable,RefCol,RefRaw:string;
    J,K:Integer; Seen,AddedSprints,AddedReleases:TStringList; FollowUps,StoredMeta,Content,Observations,Observation:TJSONData;
    BySprint,Plan,Stored:TJSONObject; DailyItems:TJSONArray;
    PriorIncarnation,NextIncarnation,Revision:TJSONData;
    Shared:Boolean;

    procedure AddPlanRecord(Revision,PriorIncarnation,NextIncarnation:TJSONData);
    begin
      Plan.Arrays['revisions'].Add(Revision);
      Plan.Arrays['incarnations'].Add(TJSONObject.Create(['before',PriorIncarnation,'after',NextIncarnation]));
    end;
  begin
    Result:=False;
    Error:='history-conflict';
    Shared:=IsShared(Db);
    Remove:=Direction='undo';
    ImportedCreation:=True; Closing:=False;
    DailySql:='';
    Policy:=TFieldPolicy.Create(Db,UserId,BoardId,'');
    try Checks:=Policy.ScopeAdminExpression(False); finally Policy.Free; end;
    if Length(Db.Query('SELECT 1 WHERE '+Checks))<>1 then
    begin Error:='not-authorized'; Exit; end;
    Changed:='SELECT CASE WHEN '+Checks+' THEN 1 ELSE json(''Scrum import permission changed'') END; ';
    if IsShared(Db) then
    begin
      if not CollectionTable(Db,'changeHistory',Raw,HistoryTable) then Exit;
      HistoryColumn:='_ferretdb_sjson';
      for Key in ['scrumImportPending','scrumHistoryPending'] do
        if CollectionTable(Db,Key,Raw,TableName) then
          Changed:=Changed+'SELECT CASE WHEN NOT EXISTS(SELECT 1 FROM '+TableName+' WHERE '+DocField('_id')+
            '='+Q(BoardId)+') THEN 1 ELSE json(''Scrum operation pending'') END; ';
    end
    else begin HistoryTable:='_wl_change_history'; HistoryColumn:='document'; end;
    Changed:=Changed+'SELECT CASE WHEN '+PartGuard(Row)+' THEN 1 ELSE json(''Scrum History changed'') END; ';
    Statements:='';
    EventIds:=''; CardIds:=''; SprintIds:='';
    Seen:=TStringList.Create;
    AddedSprints:=TStringList.Create; AddedReleases:=TStringList.Create; BySprint:=TJSONObject.Create;
    Plan:=nil;
    try
      if Shared and (Direction<>'restore') then
      begin
        OperationId:=NewId;
        Plan:=TJSONObject.Create(['_id',BoardId,'rowId',Str(Row,'_id'),'userId',UserId,
          'direction',Direction,'operationId',OperationId,'before',Row.Find(IfThen(Remove,'newContent','previousContent')).Clone,
          'content',Row.Find(IfThen(Remove,'previousContent','newContent')).Clone,
          'revisions',TJSONArray.Create,'incarnations',TJSONArray.Create]);
      end;
      Seen.CaseSensitive:=True; Seen.Sorted:=True;
      AddedSprints.CaseSensitive:=True; AddedSprints.Sorted:=True;
      AddedReleases.CaseSensitive:=True; AddedReleases.Sorted:=True;
      for J:=0 to PriorRecords.Count-1 do
      begin
        Before:=Metadata(PriorRecords,Kind,Id,BeforeNull,J);
        After:=Metadata(NextRecords,OtherKind,OtherId,AfterNull,J);
        if (After=nil) or (Kind<>OtherKind) or (Id<>OtherId) or
          (Id='') or (Pos(#0,Id)>0) or (Seen.IndexOf(Kind+':'+Id)>=0) then Exit;
        if Kind='card' then
        begin
          if Before=nil then Exit;
          if CardIds<>'' then CardIds:=CardIds+',';
          CardIds:=CardIds+Q(Id);
        end
        else if not BeforeNull then Exit;
        if Kind='scrum-sprint' then
        begin
          if not ReplayableImportedSprint(After) then Exit;
          AddedSprints.Add(Id);
          if SprintIds<>'' then SprintIds:=SprintIds+',';
          SprintIds:=SprintIds+Q(Id);
        end;
        if Kind='scrum-release' then AddedReleases.Add(Id);
        if Kind='scrum-event' then
        begin
          if EventIds<>'' then EventIds:=EventIds+',';
          EventIds:=EventIds+Q(Id);
        end;
        Seen.Add(Kind+':'+Id);
      end;
      Content:=Row.Find('newContent');
      Observations:=TJSONObject(Content).Find('dailyObservations');
      if Observations<>nil then
      begin
        if not (Observations is TJSONArray) or (Observations.Count>10000) then Exit;
        for J:=0 to Observations.Count-1 do
        begin
          Observation:=Observations.Items[J];
          if not (Observation is TJSONObject) then Exit;
          SprintRef:=Str(TJSONObject(Observation),'sprintId');
          if AddedSprints.IndexOf(SprintRef)<0 then Exit;
          if BySprint.Find(SprintRef)=nil then BySprint.Add(SprintRef,TJSONArray.Create);
          BySprint.Arrays[SprintRef].Add(Observation.Clone);
        end;
      end;
      if EventIds='' then EventIds:='NULL';
      for J:=0 to NextRecords.Count-1 do
      begin
        After:=Metadata(NextRecords,Kind,Id,AfterNull,J);
        if Kind='card' then
        begin
          Before:=Metadata(PriorRecords,OtherKind,OtherId,BeforeNull,J);
          if Remove then begin Put:=Before; Expected:=After; end
          else begin Put:=After; Expected:=Before; end;
          Policy:=TFieldPolicy.Create(Db,UserId,BoardId,Id);
          try Guard:=Policy.ScopeBoardExpression(True); finally Policy.Free; end;
          if not RequireReferences('sprintId','pastSprintIds','scrumSprints','_wl_scrum_sprints',AddedSprints,Remove) or
            not RequireReferences('releaseId','releaseIds','scrumReleases','_wl_scrum_releases',AddedReleases,Remove) then Exit;
          Scope:='id='+Q(Id)+' AND boardId='+Q(BoardId)+' AND deletedAt IS NULL';
          Rows:=Db.Query('SELECT extra_json FROM cards WHERE '+Scope+' AND '+Guard);
          if Length(Rows)<>1 then Exit;
          Original:=Rows[0][0];
          Current:=ExactObject(Original);
          try
            StoredMeta:=Current.Find('scrum');
            if not (StoredMeta is TJSONObject) then
              if Expected.Count<>0 then Exit
              else
              begin
                Current.Delete('scrum');
                StoredMeta:=TJSONObject.Create;
                Current.Add('scrum',StoredMeta);
              end;
            if CanonicalHistoryValue(StoredMeta)<>CanonicalHistoryValue(Expected) then Exit;
            if Plan<>nil then AddPlanRecord(TJSONInt64Number.Create(Current.Get('scrumRevision',Int64(0))),
              TJSONNull.Create,TJSONNull.Create);
          finally Current.Free; end;
          Changed:=Changed+'SELECT CASE WHEN '+Guard+' AND EXISTS(SELECT 1 FROM cards WHERE '+Scope+
            ' AND extra_json='+Q(Original)+') THEN 1 ELSE json(''Scrum import card changed'') END; ';
          Statements:=Statements+'UPDATE cards SET extra_json=json_set(extra_json,''$.scrum'',json('+Q(Put.AsJSON)+
            '),''$.scrumRevision'',COALESCE(json_extract(extra_json,''$.scrumRevision''),0)+1) WHERE '+Scope+'; ';
          Continue;
        end;
        case Kind of
          'scrum-sprint': begin Collection:='scrumSprints'; NativeTable:='_wl_scrum_sprints'; end;
          'scrum-release': begin Collection:='scrumReleases'; NativeTable:='_wl_scrum_releases'; end;
          'scrum-event': begin Collection:='scrumEvents'; NativeTable:='_wl_scrum_events'; end;
          else Exit;
        end;
        if IsShared(Db) then
        begin
          if not CollectionTable(Db,Collection,Raw,TableName) then Exit;
          ColumnName:='_ferretdb_sjson';
        end
        else
        begin
          if Length(Db.Query('SELECT 1 FROM sqlite_master WHERE name='+Q(NativeTable)))<>1 then Exit;
          TableName:=NativeTable; ColumnName:='document';
        end;
        DailySql:='';
        if Kind='scrum-sprint' then
        begin
          DailyItems:=TJSONArray(BySprint.Find(Id));
          if (DailyItems<>nil) and not PrepareImportedObservations(DailyItems) then Exit;
        end;
        Scope:='json_extract('+ColumnName+',''$._id'')='+Q(Id)+' AND json_extract('+ColumnName+',''$.boardId'')='+Q(BoardId);
        LiveSql:='SELECT 1 FROM '+TableName+' WHERE '+Scope;
        Guard:='1';
        if Remove then
        begin
          Rows:=Db.Query('SELECT json('+ColumnName+') FROM '+TableName+' WHERE '+Scope);
          if Length(Rows)<>1 then Exit;
          Original:=Rows[0][0];
          Expected:=After; Put:=After;
          if not PreparePlanningUpdate(Mutation) then Exit;
          if Plan<>nil then
          begin
            Stored:=ExactObject(PlainDocument(Original));
            try
              Revision:=TJSONInt64Number.Create(Stored.Get('revision',Int64(0)));
              if Str(Stored,'incarnation')='' then PriorIncarnation:=TJSONNull.Create
              else PriorIncarnation:=Stored.Find('incarnation').Clone;
              AddPlanRecord(Revision,PriorIncarnation,TJSONNull.Create);
            finally Stored.Free; end;
          end;
          GuardPlanningRemoval(EventIds,CardIds,SprintIds);
          Guard:=Guard+' AND EXISTS('+LiveSql+' AND json('+ColumnName+')='+Q(Original)+')';
          Statements:=Statements+DailySql+'DELETE FROM '+TableName+' WHERE '+Scope+'; ';
        end
        else
        begin
          Guard:='NOT EXISTS(SELECT 1 FROM '+TableName+' WHERE json_extract('+ColumnName+',''$._id'')='+Q(Id)+')';
          if Kind='scrum-sprint' then
          begin
            Put:=After;
            if (Str(After,'state')='active') and not RequireActiveSprintSettings(After) then Exit;
            if not RequireReferences('rolloverSprintId','','scrumSprints','_wl_scrum_sprints',AddedSprints) then Exit;
          end;
          if Kind='scrum-event' then
          begin
            SprintRef:=Str(After,'sprintId');
            if SprintRef='' then Exit;
            if AddedSprints.IndexOf(SprintRef)<0 then
            begin
              if IsShared(Db) then
              begin
                if not CollectionTable(Db,'scrumSprints',RefRaw,RefTable) then Exit;
                RefCol:='_ferretdb_sjson';
              end
              else
              begin
                RefTable:='_wl_scrum_sprints'; RefCol:='document';
                if Length(Db.Query('SELECT 1 FROM sqlite_master WHERE name='+Q(RefTable)))<>1 then Exit;
              end;
              Guard:=Guard+' AND EXISTS(SELECT 1 FROM '+RefTable+' WHERE json_extract('+RefCol+
                ',''$._id'')='+Q(SprintRef)+' AND json_extract('+RefCol+',''$.boardId'')='+Q(BoardId)+')';
            end;
            FollowUps:=After.Find('followUpCardIds');
            if FollowUps<>nil then
            begin
              if not (FollowUps is TJSONArray) then Exit;
              for K:=0 to FollowUps.Count-1 do
                Changed:=Changed+'SELECT CASE WHEN EXISTS(SELECT 1 FROM cards WHERE id='+Q(FollowUps.Items[K].AsString)+
                  ' AND boardId='+Q(BoardId)+' AND deletedAt IS NULL) THEN 1 ELSE json(''Scrum follow-up card missing'') END; ';
            end;
          end;
          Current:=TJSONObject(After.Clone);
          try
            if not NormalizePlanning(Current) then Exit;
            NewIncarnation:=NewId;
            Current.Add('incarnation',NewIncarnation);
            if Plan<>nil then
            begin
              NextIncarnation:=TJSONString.Create(NewIncarnation);
              AddPlanRecord(TJSONNull.Create,TJSONNull.Create,NextIncarnation);
            end;
            Current.Add('revision',1);
            Current.Add('updatedAt',NowMs);
            Current.Add('updatedBy',UserId);
            if IsShared(Db) then Statements:=Statements+InsertDocSql(Db,Collection,Current,PlanningHints)
            else Statements:=Statements+'INSERT INTO '+TableName+'(id,boardId,document) VALUES('+Q(Id)+','+
              Q(BoardId)+','+Q(Current.AsJSON)+'); ';
          finally Current.Free; end;
          Statements:=Statements+DailySql;
        end;
        Changed:=Changed+'SELECT CASE WHEN '+Guard+' THEN 1 ELSE json(''Scrum import record changed'') END; ';
      end;
      Flags:=TJSONObject.Create(['undone',Remove]);
      try
        if Remove then Flags.Add('undoneAt',NowMs) else Flags.Add('undoneAt',TJSONNull.Create);
        Statements:=Statements+UpdateDocSql(Db,'changeHistory',Str(Row,'_id'),Flags,'{"undoneAt":"date","createdAt":"date"}');
      finally Flags.Free; end;
      if Plan<>nil then
        SprintApplied:=RecordScrumReplayCheckpoint(Db,UserId,Direction,OperationId,
          Changed+Statements+ReceiptSql+CompletionSql(Plan),Row)
      else SprintApplied:=Db.Exec('BEGIN IMMEDIATE; '+Changed+Statements+ReceiptSql+'COMMIT;');
      if not SprintApplied then
      begin Db.Exec('ROLLBACK;'); Exit; end;
      Error:='';
      Result:=True;
    finally Plan.Free; BySprint.Free; AddedReleases.Free; AddedSprints.Free; Seen.Free; end;
  end;

begin
  VerifySql:='';
  Result:=False; Error:=''; SprintApplied:=False; PendingOffset:=0; PendingCount:=0;
  BoardId:=Str(Row,'boardId');
  BatchId:=Str(Row,'batchId');
  WholeBatch:=(BatchId<>'') and (Direction<>'restore');
  Parts:=TJSONArray.Create;
  CardRevisions:=TJSONObject.Create;
  PriorRecords:=TJSONArray.Create;
  NextRecords:=TJSONArray.Create;
  LiveCards:=TJSONArray.Create;
  TargetCards:=TJSONArray.Create;
  try
  if not LoadParts then begin Error:='history-conflict'; Exit; end;
  SprintIndex:=0;
  if (PriorRecords.Count>1) or (BatchId<>'') or
    ((Str(Row,'changeType')='restored') and (Str(Row,'entityId')=BoardId) and
    (PriorRecords.Items[0] is TJSONObject) and (Str(PriorRecords.Objects[0],'type')='card')) then
  begin
    SprintIndex:=-1;
    for Index:=0 to PriorRecords.Count-1 do
      if (PriorRecords.Items[Index] is TJSONObject) and
        (Str(TJSONObject(PriorRecords.Items[Index]),'type')='scrum-sprint') then
      begin
        if SprintIndex>=0 then
        begin
          // Multi-sprint transfer rows must reach batch replay before
          // the single-sprint close path validates its record layout.
          if (BatchId='') and (Pending=nil) and (Direction<>'restore') and
            (Str(Row,'entityId')=BoardId) and (Str(Row,'changeType')='edited') then
            Exit(ReplayImportedPlanningBatch);
          Exit;
        end;
        SprintIndex:=Index;
      end;
  end;
  CardsOnly:=(SprintIndex<0) and (Str(Row,'entityId')=BoardId) and
    (((BatchId<>'') and not WholeBatch) or (Str(Row,'changeType')='restored'));
  Before:=Metadata(PriorRecords,Kind,Id,BeforeNull,SprintIndex);
  After:=Metadata(NextRecords,OtherKind,OtherId,AfterNull,SprintIndex);
  Closing:=(Kind='scrum-sprint') and (Str(Before,'state')='active') and (Str(After,'state')='closed');
  if not Closing and (BatchId='') and (Direction<>'restore') and
    (Str(Row,'entityId')=BoardId) and (Str(Row,'changeType')='edited') then
  begin
    Value:=Row.Find('newContent');
    if Value is TJSONObject then
    begin
      Before:=Metadata(PriorRecords,Kind,Id,BeforeNull,0);
      if (Kind='card') or ((PriorRecords.Count>1) and BeforeNull) then Exit(ReplayImportedPlanningBatch);
      Before:=Metadata(PriorRecords,Kind,Id,BeforeNull,SprintIndex);
    end;
  end;
  if Pending<>nil then
  begin
    Value:=Pending.Find('revisions');
    if not Closing or not (Value is TJSONArray) or
      (Value.Count<>PendingCount) or
      (CanonicalHistoryValue(Pending.Find('content'))<>
        CanonicalHistoryValue(Row.Find(IfThen(Direction='undo','previousContent','newContent')))) or
      (CanonicalHistoryValue(Pending.Find('before'))<>
        CanonicalHistoryValue(Row.Find(IfThen(Direction='undo','newContent','previousContent')))) then
    begin Error:='history-conflict'; Exit; end;
  end;
  if WholeBatch and (not Closing or not BatchComplete) then
  begin Error:='history-conflict'; Exit; end;
  if (PriorRecords.Count>1) and not (Closing or CardsOnly) then Exit;
  Container:=(Kind='list') or (Kind='swimlane');
  Planning:=(Kind='scrum-sprint') or (Kind='scrum-release') or (Kind='scrum-event');
  ImportedCreation:=Planning and (PriorRecords.Count=1) and BeforeNull and
    (Str(Row,'entityId')=BoardId) and (Str(Row,'changeType')='edited') and
    ((Kind<>'scrum-sprint') or ((After<>nil) and ReplayableImportedSprint(After)));
  if not CardsOnly and (((Before=nil) and not (Planning and BeforeNull and
    ((Str(Row,'changeType')='added') or (Str(Row,'changeType')='restored') or ImportedCreation))) or
    (After=nil) or (Kind<>OtherKind) or (Id<>OtherId) or (Id='') or
    ((Id<>Str(Row,'entityId')) and not (ImportedCreation or (Closing and (BoardId=Str(Row,'entityId'))))) or (Pos(#0,Id+BoardId)>0)) then Exit;
  if not (CardsOnly or Planning or Container or (Kind='card') or ((Kind='board') and (Id=BoardId))) then Exit;
  if Direction='undo' then begin Put:=Before; Expected:=After; end
  else begin Put:=After; Expected:=Before; end;
  Remove:=Planning and (Put=nil);
  DailySql:='';
  if ImportedCreation and (Kind='scrum-sprint') and (Direction<>'restore') and not PrepareImportedObservations then
  begin Error:='history-conflict'; Exit; end;
  Missing:=False;
  if Container then
  begin
    Policy:=TFieldPolicy.Create(Db,UserId,BoardId,'');
    try Guard:=Policy.ScopeBoardExpression(True); finally Policy.Free; end;
    if Length(Db.Query('SELECT 1 WHERE '+Guard))<>1 then begin Error:='not-authorized'; Exit; end;
    Scope:='id='+Q(Id)+' AND boardId='+Q(BoardId);
    if Kind='list' then Scope:=Scope+' AND deletedAt IS NULL';
    Guard:=Guard+' AND EXISTS(SELECT 1 FROM '+Kind+'s WHERE '+Scope+')';
    Current:=ReadScrumContainer(Db,BoardId,Kind,Id,TableName,ColumnName,Original);
    if Current=nil then begin Error:='history-conflict'; Exit; end;
    try
      Value:=Current.Find('scrum');
      if (Direction<>'restore') and ((Value=nil) or (CanonicalHistoryValue(Value)<>CanonicalHistoryValue(Expected))) then
      begin Error:='history-conflict'; Exit; end;
      ContainerRevision:=Current.Get('scrumRevision',Int64(0));
      if (ContainerRevision<0) or (ContainerRevision>=High(LongInt)) then begin Error:='history-conflict'; Exit; end;
      TargetScope:='json_extract('+ColumnName+',''$._id'')='+Q(Id)+
        ' AND json_extract('+ColumnName+',''$.boardId'')='+Q(BoardId);
      if not IsShared(Db) then TargetScope:=TargetScope+' AND kind='+Q(Kind);
      VerifyRevision(TableName,ColumnName,TargetScope,'scrumRevision',ContainerRevision+1);
      if (Direction='restore') and (Kind='list') and not IsShared(Db) then
        VerifySql:=VerifySql+'SELECT CASE WHEN EXISTS(SELECT 1 FROM lists WHERE '+Scope+
          ' AND COALESCE(scrum_category,'''')='+Q(Str(Put,'category'))+
          ') THEN 1 ELSE json(''Scrum list category changed'') END; '+LineEnding;
      ContainerGuard:=Guard;
      Mutation:=ScrumContainerStorageSql(Db,BoardId,Kind,Id,TableName,ColumnName,Original,
        Current,Put,ContainerRevision+1,ContainerGuard);
    finally Current.Free; end;
  end
  else
  if CardsOnly then
  begin
    Policy:=TFieldPolicy.Create(Db,UserId,BoardId,'');
    try Guard:=Policy.ScopeAdminExpression(False); finally Policy.Free; end;
    if Length(Db.Query('SELECT 1 WHERE '+Guard))<>1 then begin Error:='not-authorized'; Exit; end;
  end
  else
  begin
  if Planning then
  begin
    if Kind='scrum-sprint' then begin Collection:='scrumSprints'; NativeTable:='_wl_scrum_sprints'; end
    else if Kind='scrum-release' then begin Collection:='scrumReleases'; NativeTable:='_wl_scrum_releases'; end
    else begin Collection:='scrumEvents'; NativeTable:='_wl_scrum_events'; end;
    if IsShared(Db) then
    begin
      if not CollectionTable(Db,Collection,RawTable,TableName) then Exit;
      ColumnName:='_ferretdb_sjson';
    end
    else
    begin
      if Length(Db.Query('SELECT 1 FROM sqlite_master WHERE name='+Q(NativeTable)))<>1 then Exit;
      TableName:=NativeTable; ColumnName:='document';
    end;
    Scope:='json_extract('+ColumnName+',''$._id'')='+Q(Id)+' AND json_extract('+ColumnName+',''$.boardId'')='+Q(BoardId);
    Policy:=TFieldPolicy.Create(Db,UserId,BoardId,'');
    try Guard:=Policy.ScopeAdminExpression(False); finally Policy.Free; end;
  end
  else if Kind='board' then
  begin
    TableName:='boards'; ColumnName:='settings_json';
    Scope:='id='+Q(Id)+' AND archived=0';
    Policy:=TFieldPolicy.Create(Db,UserId,BoardId,'');
    try Guard:=Policy.ScopeAdminExpression(False); finally Policy.Free; end;
  end
  else
  begin
    TableName:='cards'; ColumnName:='extra_json';
    Scope:='id='+Q(Id)+' AND boardId='+Q(BoardId)+' AND archived=0 AND deletedAt IS NULL';
    Policy:=TFieldPolicy.Create(Db,UserId,BoardId,Id);
    try Guard:=Policy.ScopeBoardExpression(True); finally Policy.Free; end;
  end;
  if Planning then Key:='json('+ColumnName+')' else Key:=ColumnName;
  Rows:=Db.Query('SELECT '+Key+' FROM '+TableName+' WHERE '+Scope+' AND '+Guard);
  if Planning then
  begin
    if Length(Db.Query('SELECT 1 WHERE '+Guard))<>1 then begin Error:='not-authorized'; Exit; end;
    Missing:=Length(Rows)=0;
    if (Length(Rows)>1) or ((Direction<>'restore') and (Missing<>(Expected=nil))) then
    begin Error:='history-conflict'; Exit; end;
    if not Missing then Original:=Rows[0][0];
    if (Pending<>nil) and (SprintIndex>=PendingOffset) and (SprintIndex<PendingOffset+PendingCount) then
    begin
      Value:=Pending.Arrays['revisions'].Items[SprintIndex-PendingOffset];
      if not (Value is TJSONNumber) or not TryStrToInt64(Value.AsJSON,SprintRevision) or
        (SprintRevision<0) or (SprintRevision>=High(LongInt)) then begin Error:='history-conflict'; Exit; end;
      Current:=ExactObject(PlainDocument(Original));
      try
        ContainerRevision:=Current.Get('revision',Int64(-1));
        if ContainerRevision=SprintRevision+1 then
        begin
          BeforeSide:=TJSONObject(Put.Clone);
          try
            SprintApplied:=NormalizePlanning(Current) and NormalizePlanning(BeforeSide) and
              (CanonicalHistoryValue(Current)=CanonicalHistoryValue(BeforeSide));
          finally BeforeSide.Free; end;
        end;
        if not SprintApplied and (ContainerRevision<>SprintRevision) then
        begin Error:='scrum-conflict'; Exit; end;
      finally Current.Free; end;
    end;
    if Closing and (CompletedRecords[SprintIndex+1]='1') then
    begin
      Current:=ExactObject(PlainDocument(Original));
      BeforeSide:=TJSONObject(Put.Clone);
      try
        SprintApplied:=NormalizePlanning(Current) and NormalizePlanning(BeforeSide) and
          (CanonicalHistoryValue(Current)=CanonicalHistoryValue(BeforeSide));
        if not SprintApplied then begin Error:='scrum-conflict'; Exit; end;
      finally BeforeSide.Free; Current.Free; end;
    end;
    if Remove then
    begin
      // Compare the live record with the snapshot before deleting it.
      Put:=Expected;
      if not PreparePlanningUpdate(Mutation) then begin Error:='history-conflict'; Exit; end;
      Put:=nil;
      GuardPlanningRemoval;
    end
    else if Missing then
    begin
      Current:=TJSONObject(Put.Clone);
      try
        if not NormalizePlanning(Current) or ((Kind='scrum-sprint') and (Str(Current,'state')<>'planned') and not ImportedCreation) then
        begin Error:='history-conflict'; Exit; end;
        NewIncarnation:=NewId;
        Current.Add('incarnation',NewIncarnation);
        Current.Add('revision',1);
        VerifyRevision(TableName,ColumnName,Scope,'revision',1);
        Current.Add('updatedAt',NowMs);
        Current.Add('updatedBy',UserId);
        if IsShared(Db) then Mutation:=InsertDocSql(Db,Collection,Current,PlanningHints)
        else Mutation:='INSERT INTO '+TableName+'(id,boardId,document) VALUES('+Q(Id)+','+
          Q(BoardId)+','+Q(Current.AsJSON)+'); ';
      finally Current.Free; end;
    end
    else if not SprintApplied and (((Expected=nil) and (Direction<>'restore')) or not PreparePlanningUpdate(Mutation)) then
    begin Error:='history-conflict'; Exit; end;
  end
  else
  begin
    if Length(Rows)<>1 then begin Error:='not-authorized'; Exit; end;
    Original:=Rows[0][0];
    Current:=ExactObject(Original);
    try
      VerifyRevision(TableName,ColumnName,Scope,'scrumRevision',Current.Get('scrumRevision',Int64(0))+1);
      Value:=Current.Find('scrum');
      if (Direction<>'restore') and ((Value=nil) or (CanonicalHistoryValue(Value)<>CanonicalHistoryValue(Expected))) then
      begin Error:='history-conflict'; Exit; end;
    finally Current.Free; end;
  end;
  end;

  if IsShared(Db) then
  begin
    if not CollectionTable(Db,'changeHistory',RawTable,HistoryTable) then Exit;
    HistoryColumn:='_ferretdb_sjson';
  end
  else begin HistoryTable:='_wl_change_history'; HistoryColumn:='document'; end;
  if (Kind='card') or (Kind='swimlane') then
  begin
    if not RequireReferences('sprintId','pastSprintIds','scrumSprints','_wl_scrum_sprints') or
      not RequireReferences('releaseId','releaseIds','scrumReleases','_wl_scrum_releases') then
    begin Error:='history-conflict'; Exit; end;
  end
  else if (Kind='scrum-event') and not Remove then
  begin
    if (Str(Put,'sprintId')='') or
      not RequireReferences('sprintId','','scrumSprints','_wl_scrum_sprints') or
      not RequireReferences('','followUpCardIds','cards','') then
    begin Error:='history-conflict'; Exit; end;
  end
  else if (Kind='board') and (Str(Put,'estimateSource')='customField') then
  begin
    Condition:='EXISTS(SELECT 1 FROM custom_fields f JOIN custom_field_boards b ON b.customFieldId=f.id '+
      'WHERE b.boardId='+Q(BoardId)+' AND f.id='+Q(Str(Put,'estimateCustomFieldId'))+' AND f.type=''number'')';
    if Length(Db.Query('SELECT 1 WHERE '+Condition))<>1 then begin Error:='history-conflict'; Exit; end;
    Guard:=Guard+' AND '+Condition;
  end;
  if CardsOnly and not PrepareCloseCards then
  begin Error:='history-conflict'; Exit; end;
  if ImportedCreation and Missing and (Kind='scrum-sprint') and
    (Str(Put,'state')='active') and not RequireActiveSprintSettings(Put) then
  begin Error:='history-conflict'; Exit; end;
  if ImportedCreation and Missing and (Kind='scrum-sprint') and
    not RequireReferences('rolloverSprintId','','scrumSprints','_wl_scrum_sprints') then
  begin Error:='history-conflict'; Exit; end;
  if Closing then
  begin
    if not RequireReferences('rolloverSprintId','','scrumSprints','_wl_scrum_sprints') or not PrepareCloseCards then
    begin if Error='' then Error:='history-conflict'; Exit; end;
  end;
  if IsShared(Db) then
    for Key in ['scrumImportPending','scrumHistoryPending'] do
      if CollectionTable(Db,Key,RawTable,Condition) then
      begin
        if (Key<>'scrumHistoryPending') or (Pending=nil) then
          Guard:=Guard+' AND NOT EXISTS(SELECT 1 FROM '+Condition+' WHERE '+DocField('_id')+'='+Q(BoardId)+')';
      end;
  // Replay writes Scrum metadata too, so it must honor the same sprint
  // rollover and import markers as the ordinary Scrum write methods.
  Condition:='';
  if IsShared(Db) then
  begin
    if CollectionTable(Db,'scrumSprints',RawTable,Condition) then Key:='_ferretdb_sjson'
    else Condition:='';
  end
  else if Length(Db.Query('SELECT 1 FROM sqlite_master WHERE name=''_wl_scrum_sprints'''))=1 then
  begin Condition:='_wl_scrum_sprints'; Key:='document'; end;
  if Condition<>'' then
    Guard:=Guard+' AND NOT EXISTS(SELECT 1 FROM '+Condition+' WHERE json_extract('+Key+
      ',''$.boardId'')='+Q(BoardId)+' AND (json_type('+Key+',''$.scrumImportPending'')=''true'' OR '+
      'json_type('+Key+',''$.rolloverPending'')=''true'' OR json_array_length('+Key+',''$.rolloverPending'')>0))';
  if Planning then Key:='json('+ColumnName+')' else Key:=ColumnName;
  if Container then Predicate:='('+ContainerGuard+') AND ('+Guard+')'
  else if CardsOnly then Predicate:=Guard
  else if Missing then Predicate:='NOT EXISTS(SELECT 1 FROM '+TableName+' WHERE json_extract('+ColumnName+
      ',''$._id'')='+Q(Id)+') AND '+Guard
  else
  begin
    Scope:=Scope+' AND '+Key+'='+Q(Original)+' AND '+Guard;
    Predicate:='EXISTS(SELECT 1 FROM '+TableName+' WHERE '+Scope+')';
  end;
  HistoryGuard:='1';
  if BatchId<>'' then
  begin
    BatchScope:=BatchFilter(HistoryColumn);
    if WholeBatch then HistoryGuard:='(SELECT count(*) FROM '+HistoryTable+' WHERE '+BatchScope+')='+IntToStr(Parts.Count);
  end;
  for Index:=0 to Parts.Count-1 do
    HistoryChecks:=HistoryChecks+'SELECT CASE WHEN '+PartGuard(Parts.Objects[Index],CompletedParts[Index+1]='1')+
      ' THEN 1 ELSE json(''Scrum History part changed'') END; ';
  if not (Planning or CardsOnly or Container) then
    Mutation:='json_set('+ColumnName+',''$.scrum'',json('+Q(Put.AsJSON)+'),''$.scrumRevision'',COALESCE(json_extract('+
      ColumnName+',''$.scrumRevision''),0)+1)';
  if Remove then Mutation:='DELETE FROM '+TableName+' WHERE '+Scope+'; '
  else if SprintApplied then Mutation:=''
  else if not (Missing or CardsOnly or Container) then Mutation:='UPDATE '+TableName+' SET '+ColumnName+'='+Mutation+' WHERE '+Scope+'; ';
  Sql:='SELECT CASE WHEN '+Predicate+' AND '+HistoryGuard+
    ' THEN 1 ELSE json(''Scrum History changed'') END; '+HistoryChecks+CardChecks+IfThen(Remove,DailySql+Mutation,Mutation+DailySql)+CardSql;
  if Direction<>'restore' then
  begin
    Flags:=TJSONObject.Create(['undone',Direction='undo']);
    try
      if Direction='undo' then Flags.Add('undoneAt',NowMs) else Flags.Add('undoneAt',TJSONNull.Create);
      for Index:=0 to Parts.Count-1 do
        if CompletedParts[Index+1]<>'1' then
          Sql:=Sql+UpdateDocSql(Db,'changeHistory',Str(Parts.Objects[Index],'_id'),Flags,'{"undoneAt":"date","createdAt":"date"}');
    finally Flags.Free; end;
  end;
  if Pending<>nil then
  begin
    if not CollectionTable(Db,'scrumHistoryPending',RawTable,Condition) then Exit;
    Sql:=Sql+'DELETE FROM '+Condition+' WHERE '+DocField('_id')+'='+Q(BoardId)+
      ' AND json(_ferretdb_sjson)='+Q(PendingRaw)+
      '; SELECT CASE WHEN changes()=1 THEN 1 ELSE json(''Scrum checkpoint changed'') END; ';
  end;
  Sql:=Sql+ReceiptSql;
  if Direction<>'restore' then
  begin
    OperationId:=NewId;
    if IsShared(Db) and (Pending=nil) then
      Sql:=Sql+InitialCompletionSql;
    SprintApplied:=RecordScrumReplayCheckpoint(Db,UserId,Direction,OperationId,Sql,Row);
  end
  else
  begin
    VerifySql:=VerifySql+'SELECT CASE WHEN '+Guard+' THEN 1 ELSE json(''Scrum permission changed'') END; ';
    if CardsOnly then
    begin
      BeforeSide:=TJSONObject.Create(['records',LiveCards.Clone]);
      AfterSide:=TJSONObject.Create(['records',TargetCards.Clone]);
      try
        SprintApplied:=RecordHistoryRow(Db,UserId,BoardId,'scrum',BoardId,'scrum','restored',
          BeforeSide,AfterSide,Str(Row,'_id'),UserId,'','1',Sql,'','',False,'',VerifySql);
      finally AfterSide.Free; BeforeSide.Free; end;
    end
    else if Planning then
    begin
      Current:=nil;
      if not Missing then
        if IsShared(Db) then Current:=ExactObject(PlainDocument(Original)) else Current:=ExactObject(Original);
      try
        if Closing then
          SprintApplied:=RecordScrumCloseHistory(Db,UserId,BoardId,Id,NewId,Current,Put,
            LiveCards,TargetCards,Str(Row,'_id'),Sql,VerifySql)
        else SprintApplied:=RecordScrumPlanningHistory(Db,UserId,BoardId,Kind,Id,Current,Put,Str(Row,'_id'),Sql,VerifySql);
      finally Current.Free; end;
    end
    else
    begin
      if Container and IsShared(Db) then Current:=ExactObject(PlainDocument(Original))
      else Current:=ExactObject(Original);
      try
        Value:=Current.Find('scrum');
        if Value is TJSONObject then Before:=TJSONObject(Value)
        else
        begin
          Current.Delete('scrum');
          Before:=TJSONObject.Create;
          Current.Add('scrum',Before);
        end;
        SprintApplied:=RecordScrumMetadataHistory(Db,UserId,BoardId,Kind,Id,Before,Put,Str(Row,'_id'),Sql,VerifySql);
      finally Current.Free; end;
    end;
  end;
  if not SprintApplied then
  begin Db.Exec('ROLLBACK;'); Error:='history-conflict'; Exit; end;
  Result:=True;
  finally CardRevisions.Free; TargetCards.Free; LiveCards.Free; NextRecords.Free; PriorRecords.Free; Parts.Free; end;
end;

function HistoryMethod(const T: TWLTenant; const UserId, Name: string; Args: TJSONArray; out Answer: string;
  const RestoreBoard, RestoreCard, RestoreList, RestoreLane: string; MemberRestore: Boolean): Integer;
var BoardId, Direction, Key, Error, Sort, RequestId, ReceiptId, ReceiptSql: string; Rows: TJSONArray; Row: TJSONObject; Ids: TStringList;
  ArchiveSide, StackSql: string; ArchiveRow: TJSONObject; Head: THistoryHead;
  i, Restored, Skipped, Done, ReceiptCode: Integer; Applied: Boolean; Readable: THistoryScope;

  function ReadReceipt: Integer;
  var Receipt:TJSONObject;
  begin
    Result:=0;
    if ReceiptId='' then Exit;
    Receipt:=FindDoc(T.Db,'scrumHistoryRequests',ReceiptId);
    if Receipt=nil then Exit;
    try
      if (Str(Receipt,'direction')<>Direction) or (Str(Receipt,'boardId')<>BoardId) then
        Exit(MethodError(409,'scrum-history-request-conflict','History request direction changed',Answer));
      Answer:=Str(Receipt,'answer');
      Result:=Receipt.Get('status',500);
    finally Receipt.Free; end;
  end;

  function MakeReceipt(Code:Integer; const Response:string):string;
  var Receipt:TJSONObject;
  begin
    Result:='';
    if ReceiptId='' then Exit;
    Receipt:=TJSONObject.Create(['_id',ReceiptId,'requestId',RequestId,'boardId',BoardId,
      'userId',UserId,'direction',Direction,'status',Code,'answer',Response]);
    try Result:=InsertDocSql(T.Db,'scrumHistoryRequests',Receipt,'');
    finally Receipt.Free; end;
  end;

  function SaveReceipt(Code:Integer):Integer;
  begin
    Result:=Code;
    if (ReceiptId='') or T.Db.Exec(MakeReceipt(Code,Answer)) then Exit;
    Result:=ReadReceipt;
    if Result=0 then Result:=MethodError(503,'history-request-unavailable','Could not save History request',Answer);
  end;

  function PendingCardRevisionConflict(Pending:TJSONObject):Boolean;
  var Content,Entry:TJSONObject; Records,Revisions:TJSONArray; Value:TJSONData;
    Rows:TWLRows; I:Integer; Expected,Current:Int64;
  begin
    Result:=False;
    Value:=Pending.Find('content');
    if not (Value is TJSONObject) then Exit;
    Content:=TJSONObject(Value);
    Value:=Content.Find('records');
    if not (Value is TJSONArray) then Exit;
    Records:=TJSONArray(Value);
    Value:=Pending.Find('revisions');
    if not (Value is TJSONArray) then Exit;
    Revisions:=TJSONArray(Value);
    if Records.Count<>Revisions.Count then Exit;
    for I:=0 to Records.Count-1 do
    begin
      if not (Records.Items[I] is TJSONObject) then Continue;
      Entry:=Records.Objects[I];
      if (Str(Entry,'type')<>'card') or (Str(Entry,'id')='') or
         not (Revisions.Items[I] is TJSONNumber) or
         not TryStrToInt64(Revisions.Items[I].AsJSON,Expected) or
         (Expected<0) or (Expected=High(Int64)) then Continue;
      Rows:=T.Db.Query('SELECT COALESCE(json_extract(extra_json,''$.scrumRevision''),0) FROM cards WHERE id='+
        Q(Str(Entry,'id'))+' AND boardId='+Q(BoardId)+' AND deletedAt IS NULL;');
      if (Length(Rows)<>1) or not TryStrToInt64(Rows[0][0],Current) then Continue;
      if (Current<Expected) or (Current>Expected+1) then Exit(True);
    end;
  end;

  function ReplayAnswer(Row:TJSONObject; Applied:Boolean):string; forward;

  function AcknowledgeScrumCheckpoint(Pending,Source:TJSONObject; const TableName,PendingRaw:string):Boolean;
  var Identity:TJSONArray; Timeline:TJSONObject; OperationId,TimelineId,BeforeKey,AfterKey,Field,RawHistory,HistoryTable:string;
    Stamp:Int64; StampDate:TDateTime; Evidence,ReceiptRows:TWLRows; SavedSource,Receipt,SavedReceipt:TJSONObject;
    CompletionSql,ReceiptRaw,ReceiptTable:string;
    function SameValue(Left,Right:TJSONData):Boolean;
    begin
      Result:=CanonicalHistoryValue(Left)=CanonicalHistoryValue(Right);
    end;
  begin
    Result:=False;
    OperationId:=Str(Pending,'operationId');
    if (OperationId='') or (Pending.Find('worker')<>nil) or (Pending.Find('resolving')<>nil) or
       not ValidHistoryRowHash(Source) or
       (Source.Get('undone',False)<>(Direction='undo')) then Exit;
    BeforeKey:='previousContent'; AfterKey:='newContent';
    if Direction='undo' then
    begin
      if not HistoryDateMillis(Source.Find('undoneAt'),Stamp) and
         not TryISO8601ToDate(Str(Source,'undoneAt'),StampDate,True) then Exit;
      BeforeKey:='newContent'; AfterKey:='previousContent';
    end
    else if (Source.Find('undoneAt')<>nil) and (Source.Find('undoneAt').JSONType<>jtNull) then Exit;
    if not SameValue(Pending.Find('before'),Source.Find(BeforeKey)) or
       not SameValue(Pending.Find('content'),Source.Find(AfterKey)) then Exit;
    Identity:=TJSONArray.Create([BoardId,OperationId,UserId]);
    try TimelineId:='scrum-restore-'+Sha256Hex(CanonicalHistoryValue(Identity));
    finally Identity.Free; end;
    if not CollectionTable(T.Db,'changeHistory',RawHistory,HistoryTable) then Exit;
    Evidence:=T.Db.Query('SELECT t.doc,s.doc FROM (SELECT '+DocField('_id')+
      ' AS id,json(_ferretdb_sjson) AS doc FROM '+HistoryTable+') t CROSS JOIN (SELECT '+
      DocField('_id')+' AS id,json(_ferretdb_sjson) AS doc FROM '+HistoryTable+
      ') s WHERE t.id='+Q(TimelineId)+' AND s.id='+Q(Str(Source,'_id')));
    if Length(Evidence)<>1 then Exit;
    SavedSource:=DocumentJson(Evidence[0][1]);
    try
      if not SameValue(SavedSource,Source) then Exit;
    finally SavedSource.Free; end;
    Receipt:=nil; SavedReceipt:=nil;
    Timeline:=DocumentJson(Evidence[0][0]);
    try
      if (Timeline=nil) or not ValidHistoryRowHash(Timeline) or
         not Timeline.Get('isCheckpoint',False) or (Str(Timeline,'changeType')<>'restored') or
         (Str(Timeline,'restoredFromId')<>Str(Source,'_id')) or (Str(Timeline,'restoredByUserId')<>UserId) or
         (Str(Timeline,'batchId')<>OperationId) or
         not SameValue(Timeline.Find('previousContent'),Pending.Find('before')) or
         not SameValue(Timeline.Find('newContent'),Pending.Find('content')) then Exit;
      for Field in ['boardId','entityId','entityType','group','userId','listId','swimlaneId','cardId'] do
        if not SameValue(Timeline.Find(Field),Source.Find(Field)) then Exit;
      Receipt:=nil; SavedReceipt:=nil;
      try
        if not EnsureSharedCollection(T.Db,'scrumHistoryCompletions') or
           not CollectionTable(T.Db,'scrumHistoryCompletions',ReceiptRaw,ReceiptTable) then Exit;
        Receipt:=TJSONObject.Create(['_id',OperationId,'version',1,'boardId',BoardId,
          'rowId',Str(Source,'_id'),'userId',UserId,'direction',Direction,
          'sourceHash',Str(Source,'integrityHash'),'planHash',ScrumCompletionPlanHash(PendingRaw)]);
        ReceiptRows:=T.Db.Query('SELECT json(_ferretdb_sjson) FROM '+ReceiptTable+
          ' WHERE '+DocField('_id')+'='+Q(OperationId));
        if Length(ReceiptRows)=0 then
        begin
          Stamp:=NowMs;
          Receipt.Add('completedAt',Stamp);
          Receipt.Add('checksum',ScrumCompletionChecksum(Receipt,Stamp));
          CompletionSql:=InsertDocSql(T.Db,'scrumHistoryCompletions',Receipt,
            '{"version":"int","completedAt":"date"}');
        end
        else
        begin
          if Length(ReceiptRows)<>1 then Exit;
          SavedReceipt:=ExactObject(ReceiptRows[0][0]);
          if (SavedReceipt.Objects['$s'].Objects['p'].Objects['completedAt'].Get('t','')<>'date') or
             not HistoryDateMillis(SavedReceipt.Find('completedAt'),Stamp) then Exit;
          SavedReceipt.Delete('$s');
          Receipt.Add('completedAt',Stamp);
          Receipt.Add('checksum',ScrumCompletionChecksum(Receipt,Stamp));
          if not SameValue(Receipt,SavedReceipt) then Exit;
          CompletionSql:='SELECT CASE WHEN EXISTS(SELECT 1 FROM '+ReceiptTable+
            ' WHERE '+DocField('_id')+'='+Q(OperationId)+' AND json(_ferretdb_sjson)='+Q(ReceiptRows[0][0])+
            ') THEN 1 ELSE json(''Scrum completion changed'') END; ';
        end;
      except
        on E:Exception do Exit;
      end;
      // Guard the evidence and pending document against concurrent edits.
      Answer:=ReplayAnswer(Source,True);
      Result:=T.Db.Exec('BEGIN IMMEDIATE; SELECT CASE WHEN EXISTS(SELECT 1 FROM '+HistoryTable+
        ' WHERE '+DocField('_id')+'='+Q(TimelineId)+' AND json(_ferretdb_sjson)='+Q(Evidence[0][0])+
        ') AND EXISTS(SELECT 1 FROM '+HistoryTable+' WHERE '+DocField('_id')+'='+Q(Str(Source,'_id'))+
        ' AND json(_ferretdb_sjson)='+Q(Evidence[0][1])+
        ') THEN 1 ELSE json(''Scrum History evidence changed'') END; DELETE FROM '+TableName+
        ' WHERE '+DocField('_id')+'='+Q(BoardId)+' AND json(_ferretdb_sjson)='+Q(PendingRaw)+
        '; SELECT CASE WHEN changes()=1 THEN 1 ELSE json(''Scrum checkpoint changed'') END; '+
        CompletionSql+MakeReceipt(200,Answer)+'COMMIT;');
      if not Result then T.Db.Exec('ROLLBACK;');
    finally SavedReceipt.Free; Receipt.Free; Timeline.Free; end;
  end;

  function PendingHistoryError:Integer;
  var Pending,Source:TJSONObject; Raw,Tbl:string; Checkpoint:TWLRows;
  begin
    Result:=0;
    if not CollectionTable(T.Db,'scrumHistoryPending',Raw,Tbl) then Exit;
    Checkpoint:=T.Db.Query('SELECT json(_ferretdb_sjson) FROM '+Tbl+' WHERE '+DocField('_id')+'='+Q(BoardId));
    if Length(Checkpoint)<>1 then Exit;
    Pending:=DocumentJson(Checkpoint[0][0]);
    try
      Source:=FindDoc(T.Db,'changeHistory',Str(Pending,'rowId'));
      try
        if (Str(Pending,'direction')=Direction) and (Str(Pending,'userId')=UserId) and
           (Source<>nil) and (Str(Source,'boardId')=BoardId) and (Str(Source,'userId')=UserId) and
           (Str(Source,'entityType')='scrum') and (Str(Source,'group')='scrum') then
        begin
          if AcknowledgeScrumCheckpoint(Pending,Source,Tbl,Checkpoint[0][0]) then Exit(200);
          if (Direction='redo') and Source.Get('superseded',False) then
            Exit(MethodError(409,'scrum-conflict','A newer change superseded this Scrum redo',Answer));
          if PendingCardRevisionConflict(Pending) then
            Exit(MethodError(409,'scrum-conflict','A Scrum card revision changed after the checkpoint',Answer));
          if (Source.Get('undone',False)=(Direction='redo')) and
            (Str(Pending,'operationId')='') and (Pending.Find('worker')=nil) then
          begin
            Answer:=ReplayAnswer(Source,True);
            if ReplayScrumMetadata(T.Db,UserId,Direction,Source,Error,MakeReceipt(200,Answer),Pending,Checkpoint[0][0]) then
            begin AnnounceToAll; Exit(200); end;
            if Error='scrum-conflict' then
              Exit(MethodError(409,Error,'Scrum data changed after the checkpoint',Answer));
          end;
        end;
        Result:=MethodError(409,'scrum-history-pending','A Scrum History operation is pending',Answer);
      finally Source.Free; end;
    finally Pending.Free; end;
  end;

  function ReplayAnswer(Row:TJSONObject; Applied:Boolean):string;
  begin
    Result:='{"result":{"'+Key+'":'+IfThen(Applied,'true','false')+',"entityType":"'+
      StringToJSONString(Str(Row,'entityType'))+'","entityId":"'+StringToJSONString(Str(Row,'entityId'))+
      '","group":"'+StringToJSONString(Str(Row,'group'))+'"}}';
  end;
begin
  Answer := '';
  if (Name <> 'changeHistory.undoLast') and (Name <> 'changeHistory.redoLast') and (Name <> 'changeHistory.restore') and
    (Name <> 'changeHistory.page') then Exit(0);
  if Name = 'changeHistory.page' then
  begin
    if (Args.Count < 1) or not (Args.Items[0] is TJSONObject) then Exit(MethodError(400, 'Match.Error', 'Match failed', Answer));
    Exit(HistoryPage(T.Db, UserId, TJSONObject(Args.Items[0]), Answer));
  end;
  if Name = 'changeHistory.restore' then
  begin
    Ids := TStringList.Create;
    try
      Ids.CaseSensitive:=True;
      Ids.Sorted:=True;
      Ids.Duplicates:=dupIgnore;
      if (Args.Count >= 1) and (Args.Items[0].JSONType = jtString) then Ids.Add(Args.Strings[0])
      else if (Args.Count >= 1) and (Args.Items[0] is TJSONArray) then
      begin
        for i := 0 to Args.Items[0].Count - 1 do
          if Args.Items[0].Items[i].JSONType = jtString then Ids.Add(Args.Items[0].Items[i].AsString);
      end
      else Exit(MethodError(400, 'Match.Error', 'Match failed', Answer));
      Restored := 0; Skipped := 0;
      if Ids.Count=0 then
      begin
        Answer:='{"result":{"restored":0,"skipped":0}}';
        Exit(200);
      end;
      // The form lists newest first. Replay each selected row once,
      // oldest first, so the latest selected value survives.
      Sort:='';
      for i:=0 to Ids.Count-1 do
      begin
        if Pos(#0,Ids[i])>0 then Exit(MethodError(400,'Match.Error','Invalid history selection',Answer));
        if i>0 then Sort:=Sort+',';
        Sort:=Sort+Q(Ids[i]);
      end;
      Rows:=nil;
      Readable := THistoryScope.Create(T.Db, UserId);
      try
      Rows:=FindDocs(T.Db,'changeHistory',DocField('_id')+' IN ('+Sort+')',
        DocField('createdAt')+' ASC,'+DocField('_id')+' ASC');
      Skipped:=Ids.Count-Rows.Count;
      if (RestoreBoard <> '') or MemberRestore then
      begin
        if Skipped<>0 then
        begin
          RecordPositionHistoryBleed(T.Db, UserId, 'changeHistory.restore', 'Position history restore refused: entry outside current access.');
          Exit(MethodError(403, 'not-authorized', 'This history entry is outside your current access.', Answer));
        end;
        for i := 0 to Rows.Count - 1 do
        begin
          Row := Rows.Objects[i];
          if (Row = nil) or ((RestoreBoard <> '') and (Str(Row, 'boardId') <> RestoreBoard)) or
            (MemberRestore and (Str(Row, 'userId') <> UserId)) or
            ((RestoreCard <> '') and (HistoryRowCard(Row) <> RestoreCard)) or
            ((RestoreList <> '') and (not HistoryContainerMatches(Row, 'list', 'listId', RestoreList))) or
            ((RestoreLane <> '') and (not HistoryContainerMatches(Row, 'swimlane', 'swimlaneId', RestoreLane))) or not Readable.Readable(Row) then
          begin
            RecordPositionHistoryBleed(T.Db, UserId, 'changeHistory.restore', 'Position history restore refused: entry outside current access.');
            Exit(MethodError(403, 'not-authorized', 'This history entry is outside your current access.', Answer));
          end;
        end;
      end;
      for i := 0 to Rows.Count - 1 do
      begin
        Row := Rows.Objects[i];
          if (Str(Row,'entityType')='board') and (Str(Row,'group')='attachments') then
          begin
            Done:=ReplayBoardBackground(T.Db,UserId,'restore',Row);
            if Done=-2 then Exit(MethodError(409,'history-conflict','It changed after this history entry',Answer));
            if Done=-1 then Exit(MethodError(403,'not-authorized','Only a board admin can change the background.',Answer));
            if Done=1 then begin Inc(Restored);AnnounceToAll;end else Inc(Skipped);
            Continue;
          end;
          if (Str(Row,'entityType')='board') and (Str(Row,'group')='labels') then
          begin
            Applied:=ReplayBoardLabel(T.Db,UserId,'restore',Row,Error);
            if Error='history-conflict' then Exit(MethodError(409,Error,'It changed after this history entry',Answer));
            if Error<>'' then Exit(MethodError(403,Error,Error,Answer));
            if Applied then begin Inc(Restored); AnnounceToAll; end else Inc(Skipped);
            Continue;
          end;
          if (Str(Row,'entityType')='scrum') and (Str(Row,'group')='scrum') then
          begin
            if not Readable.Readable(Row) then
              Exit(MethodError(403,'not-authorized','This history entry is outside your current access.',Answer));
            Applied:=ReplayScrumMetadata(T.Db,UserId,'restore',Row,Error);
            if Error='history-conflict' then Exit(MethodError(409,Error,'Scrum History could not be restored',Answer));
            if Error<>'' then Exit(MethodError(403,Error,Error,Answer));
            if Applied then begin Inc(Restored); AnnounceToAll; end else Inc(Skipped);
            Continue;
          end;
          if (Str(Row,'entityType')='attachment') and
            (((Str(Row,'group')='attachments') and (Str(Row,'changeType')='added')) or
             ((Str(Row,'group')='lifecycle') and (Str(Row,'changeType')='removed'))) then
          begin
            Error:='';
            Applied:=ReplayAttachmentRestore(T.Db,UserId,'restore',Row,Readable,Error);
            if Error='history-conflict' then Exit(MethodError(409,Error,'Attachment changed during restore',Answer));
            if Error='not-authorized' then Exit(MethodError(403,Error,'This history entry is outside your current access.',Answer));
            if Applied then begin Inc(Restored); AnnounceToAll; end else Inc(Skipped);
            Continue;
          end;
          if (Str(Row,'entityType')='attachment') and (Str(Row,'group')='attachments') then
          begin
            Done:=ReplayAttachmentName(T.Db,UserId,'restore',Row,Readable);
            if Done=-2 then Exit(MethodError(409,'history-conflict','It changed after this history entry',Answer));
            if Done=-1 then Exit(MethodError(403,'not-authorized','This history entry is outside your current access.',Answer));
            if Done=1 then begin Inc(Restored); AnnounceToAll; end else Inc(Skipped);
            Continue;
          end;
          if ((Str(Row, 'entityType') = 'checklistItem') or (Str(Row, 'entityType') = 'checklist')) and
            (Str(Row, 'group') = 'checklists') or
            ((Str(Row,'entityType')='comment') and (Str(Row,'group')='comments')) then
          begin
            Done := RestoreChildField(T.Db, UserId, Row, Readable);
            if Done = -2 then Exit(MethodError(409, 'history-conflict', 'It changed after this history entry', Answer));
            if Done < 0 then Exit(MethodError(403, 'not-authorized', 'This history entry is outside your current access.', Answer));
            if Done = 0 then Inc(Skipped) else begin Inc(Restored); AnnounceToAll; end;
            Continue;
          end;
          // A card's title or description: whoever may edit that card now.
          if (Str(Row, 'entityType') = 'card') and ((Str(Row, 'group') = 'title') or (Str(Row, 'group') = 'description') or (Str(Row, 'group') = 'dates') or (Str(Row, 'group') = 'customFields') or
            (Str(Row, 'group') = 'lifecycle') or (Str(Row, 'group') = 'labels') or
            (Str(Row, 'group') = 'members') or (Str(Row, 'group') = 'assignees') or (Str(Row, 'group') = 'dependencies') or
            (Str(Row, 'group') = 'attachments') or (Str(Row, 'group') = 'position')) then
          begin
            Done := RestoreCardRow(T.Db, UserId, Row, Readable);
            if Done=-2 then Exit(MethodError(409,'history-conflict','It changed after this history entry',Answer));
            if Done < 0 then Exit(MethodError(403, 'not-authorized', 'This history entry is outside your current access.', Answer));
            if Done = 0 then Inc(Skipped) else begin Inc(Restored); AnnounceToAll; end;
            Continue;
          end;
          if ((Str(Row,'entityType')='list') or (Str(Row,'entityType')='swimlane')) and ContainerArchiveHistory(Row) then
          begin
            if not Readable.Readable(Row) or not BoardCanWrite(T.Db,UserId,Str(Row,'boardId')) then
              Exit(MethodError(403,'not-authorized','This history entry is outside your current access.',Answer));
            Applied:=ApplyContainerArchiveHistory(T.Db,UserId,Row,'restore',Error);
            if Error='not-authorized' then Exit(MethodError(403,Error,'This history entry is outside your current access.',Answer));
            if Error='history-conflict' then Exit(MethodError(409,Error,'It changed after this history entry',Answer));
            if Applied then begin Inc(Restored);AnnounceToAll;end else Inc(Skipped);
            Continue;
          end;
          if ((Str(Row, 'entityType') = 'list') or (Str(Row, 'entityType') = 'swimlane')) and
            (Str(Row, 'group') = 'title') then
          begin
            if not Readable.Readable(Row) or not BoardCanWrite(T.Db, UserId, Str(Row, 'boardId')) then
              Exit(MethodError(403, 'not-authorized', 'You cannot restore this list.', Answer));
            if Str(Row, 'entityType') = 'list' then
              Applied := ApplyListFieldHistory(T.Db, UserId, Row, 'restore', Error)
            else Applied := ApplyContainerTextHistory(T.Db, UserId, Row, 'restore', Error);
            if Error='not-authorized' then Exit(MethodError(403,Error,'You cannot restore this list.',Answer));
            if Error='history-conflict' then Exit(MethodError(409,Error,'It changed after this history entry',Answer));
            if Applied then
            begin Inc(Restored); AnnounceToAll; end
            else Inc(Skipped);
            Continue;
          end;
          if (Str(Row, 'entityType') = 'list') and (Str(Row, 'group') = 'lifecycle') and
            (Str(Row, 'changeType') = 'removed') then
          begin
            BoardId := Str(Row, 'boardId');
            if not Readable.Readable(Row) or not BoardCanWrite(T.Db, UserId, BoardId) then
              Exit(MethodError(403, 'not-authorized', 'You cannot restore this list.', Answer));
            Applied := ApplyListHistory(T.Db, UserId, Row, 'restore', Error);
            if Error='not-authorized' then Exit(MethodError(403,Error,'You cannot restore this list.',Answer));
            if Error='history-conflict' then Exit(MethodError(409,Error,'It changed after this history entry',Answer));
            if not Applied then begin Inc(Skipped); Continue; end;
            AnnounceToAll;
            Inc(Restored);
            Continue;
          end;
          if not BoardCanAdmin(T.Db, UserId, Str(Row, 'boardId')) then Exit(MethodError(403, 'not-authorized', 'Must be a board admin', Answer));
          if Str(Row, 'entityType') <> 'rule' then begin Inc(Skipped); Continue; end;
          Applied := ApplyRuleHistory(T.Db, UserId, Row, 'restore', Error);
          if Error='history-conflict' then Exit(MethodError(409,Error,'Rule changed during restore',Answer));
          if Error <> '' then Exit(MethodError(403, Error, Error, Answer));
          if not Applied then begin Inc(Skipped); Continue; end;
          AnnounceToAll;
          Inc(Restored);
      end;
      finally
        Readable.Free;
        Rows.Free;
      end;
    finally
      Ids.Free;
    end;
    Answer := '{"result":{"restored":' + IntToStr(Restored) + ',"skipped":' + IntToStr(Skipped) + '}}';
    Exit(200);
  end;
  // undoLast / redoLast: the user's newest change on the board, or the one
  // most recently undone.
  if (Args.Count < 1) or (Args.Items[0].JSONType <> jtString) then Exit(MethodError(400, 'Match.Error', 'Match failed', Answer));
  BoardId := Args.Strings[0];
  if (Pos(#0, BoardId) > 0) or not BoardCanWrite(T.Db, UserId, BoardId) then
  begin
    RecordPositionHistoryBleed(T.Db, UserId, 'changeHistory.'+Direction, 'Position history replay refused: board write access changed.');
    Exit(MethodError(403, 'not-authorized', 'not-authorized', Answer));
  end;
  if Name = 'changeHistory.undoLast' then begin Direction := 'undo'; Key := 'undone'; Sort := 'createdAt'; end
  else begin Direction := 'redo'; Key := 'redone'; Sort := 'undoneAt'; end;
  ReceiptId:='';
  if (Args.Count>=2) and (Args.Items[1].JSONType<>jtNull) then
  begin
    if Args.Items[1].JSONType<>jtString then
      Exit(MethodError(409,'scrum-history-request-conflict','Invalid History request ID',Answer));
    RequestId:=Args.Strings[1];
    if (Length(RequestId)<16) or (Length(RequestId)>128) then
      Exit(MethodError(409,'scrum-history-request-conflict','Invalid History request ID',Answer));
    for i:=1 to Length(RequestId) do
      if not (RequestId[i] in ['a'..'z','A'..'Z','0'..'9','_','-']) then
        Exit(MethodError(409,'scrum-history-request-conflict','Invalid History request ID',Answer));
    if not IsShared(T.Db) then
      Exit(MethodError(409,'scrum-history-request-unsupported','Keyed History is unavailable',Answer));
    ReceiptId:='welite:'+IntToStr(Length(UserId))+':'+UserId+RequestId;
    ReceiptCode:=ReadReceipt;
    if ReceiptCode<>0 then Exit(ReceiptCode);
  end;
  if ScrumImportIncomplete(T.Db,BoardId) then
    Exit(MethodError(409,'scrum-import-pending','The Scrum import is incomplete.',Answer));
  ReceiptCode:=PendingHistoryError;
  if ReceiptCode=200 then Exit(ReceiptCode);
  // A concurrent retry may have finished while this request loaded the
  // checkpoint or tried to commit its replay.
  if ReceiptId<>'' then
  begin
    Done:=ReadReceipt;
    if Done<>0 then Exit(Done);
  end;
  if ReceiptCode<>0 then Exit(ReceiptCode);
  Rows := FindDocs(T.Db, 'changeHistory', DocField('boardId') + '=' + Q(BoardId) + ' AND ' + DocField('userId') + '=' + Q(UserId) +
    ' AND json_type(_ferretdb_sjson,''$.undone'')=' + IfThen(Direction = 'redo', '''true''', '''false''') +
    ' AND COALESCE(json_type(_ferretdb_sjson,''$.isCheckpoint''),'''')<>''true''' +
    ' AND COALESCE(json_type(_ferretdb_sjson,''$.newContent.archiveCascadeChild''),'''')<>''true''' +
    ' AND COALESCE(json_type(_ferretdb_sjson,''$.superseded''),'''')<>''true''', DocField(Sort) + ' DESC' +
    IfThen(Direction='undo', IfThen(IsShared(T.Db), ', rowid DESC', ', historyInsertionOrder DESC'), '') + ' LIMIT 1', @Head);
  try
    if Rows.Count = 0 then begin Answer := '{"result":{"' + Key + '":false}}'; Exit(SaveReceipt(200)); end;
    Row := Rows.Objects[0];
    ArchiveSide:=MissingArchiveSide(Row);
    // Scrum records its operation and receipt together. Every other
    // handler must execute the guarded flag update in its own transaction.
    StackSql := '';
    if Str(Row,'entityType')<>'scrum' then
      StackSql := HistoryFlagSql(T.Db, Row, Direction, Head);
    if (Str(Row,'entityType')='scrum') and (Str(Row,'group')='scrum') then
    begin
      // The receipt and replay commit together. A duplicate receipt ID
      // rolls back the replay if a concurrent retry already committed.
      ReceiptSql:=MakeReceipt(200,ReplayAnswer(Row,True));
      Applied:=ReplayScrumMetadata(T.Db,UserId,Direction,Row,Error,ReceiptSql);
      if not Applied and (ReceiptId<>'') then
      begin
        ReceiptCode:=ReadReceipt;
        if ReceiptCode<>0 then Exit(ReceiptCode);
        if Error='' then
        begin
          Answer:=ReplayAnswer(Row,False);
          Exit(SaveReceipt(200));
        end;
      end;
    end
    else if ReceiptId<>'' then
    begin
      MethodError(409,'scrum-history-request-unsupported','Selected History entry is not Scrum',Answer);
      Exit(SaveReceipt(409));
    end
    else if (Str(Row,'entityType')='board') and (Str(Row,'group')='attachments') then
    begin
      Done:=ReplayBoardBackground(T.Db,UserId,Direction,Row,StackSql);
      Applied:=Done=1;
      if Done=-2 then Error:='history-conflict';
      if Done=-1 then Error:='not-authorized';
    end
    else if (Str(Row,'entityType')='board') and (Str(Row,'group')='labels') then
    begin
      Applied:=ReplayBoardLabel(T.Db,UserId,Direction,Row,Error,StackSql);
    end
    else if ArchiveSide<>'' then
    begin
      ArchiveRow:=TJSONObject(Row.Clone);
      try
        if ArchiveRow.Find(ArchiveSide)<>nil then ArchiveRow.Delete(ArchiveSide);
        ArchiveRow.Add(ArchiveSide,TJSONObject.Create(['field','archived','value',False]));
        if Str(Row,'entityType')='card' then
          Applied:=ApplyCardHistory(T.Db,UserId,ArchiveRow,Direction,StackSql,Error)
        else Applied:=ApplyContainerArchiveHistory(T.Db,UserId,ArchiveRow,Direction,Error,StackSql);
      finally
        ArchiveRow.Free;
      end;
    end
    else if Str(Row, 'entityType') = 'card' then Applied := ApplyCardHistory(T.Db, UserId, Row, Direction, StackSql, Error)
    else if ((Str(Row,'entityType')='list') or (Str(Row,'entityType')='swimlane')) and ContainerArchiveHistory(Row) then
      Applied:=ApplyContainerArchiveHistory(T.Db,UserId,Row,Direction,Error,StackSql)
    else if (Str(Row, 'entityType') = 'swimlane') and (Str(Row, 'group') = 'title') then
      Applied := ApplyContainerTextHistory(T.Db, UserId, Row, Direction, Error, StackSql)
    else if Str(Row, 'entityType') = 'list' then
    begin
      Applied:=ApplyListHistory(T.Db, UserId, Row, Direction, Error, StackSql);
    end
    else if (((Str(Row, 'entityType') = 'checklistItem') or (Str(Row, 'entityType') = 'checklist')) and
      (Str(Row, 'group') = 'checklists')) or
      ((Str(Row, 'entityType') = 'comment') and (Str(Row, 'group') = 'comments')) then
    begin
      Readable := THistoryScope.Create(T.Db, UserId);
      try
        Done := RestoreChildField(T.Db, UserId, Row, Readable, Direction, StackSql);
        Applied := Done = 1;
        if Done = -2 then Error := 'history-conflict';
        if Done = -1 then Error := 'not-authorized';
      finally
        Readable.Free;
      end;
    end
    else if (Str(Row,'entityType')='attachment') and
      (((Str(Row,'group')='lifecycle') and ((Str(Row,'changeType')='restored') or (Str(Row,'changeType')='removed'))) or
       ((Str(Row,'group')='attachments') and (Str(Row,'changeType')='added'))) then
    begin
      Readable:=THistoryScope.Create(T.Db,UserId);
      try Applied:=ReplayAttachmentRestore(T.Db,UserId,Direction,Row,Readable,Error,StackSql);
      finally Readable.Free;end;
    end
    else if (Str(Row,'entityType')='attachment') and (Str(Row,'group')='attachments') then
    begin
      Readable:=THistoryScope.Create(T.Db,UserId);
      try
        Done:=ReplayAttachmentName(T.Db,UserId,Direction,Row,Readable,StackSql);
        Applied:=Done=1;
        if Done=-2 then Error:='history-conflict';
        if Done=-1 then Error:='not-authorized';
      finally Readable.Free;end;
    end
    else if Str(Row, 'entityType') = 'rule' then Applied := ApplyRuleHistory(T.Db, UserId, Row, Direction, Error, StackSql)
    else begin Answer := '{"result":{"' + Key + '":false}}'; Exit(200); end;
    if Error = 'history-conflict' then
    begin
      if Str(Row,'entityType')='scrum' then Error:='scrum-conflict';
      MethodError(409, Error, 'It changed after this history entry', Answer);
      Exit(SaveReceipt(409));
    end;
    if Error <> '' then
    begin
      MethodError(403, Error, Error, Answer);
      Exit(SaveReceipt(403));
    end;
    if Applied then AnnounceToAll;
    Answer := ReplayAnswer(Row,Applied);
    Result := 200;
  finally
    Rows.Free;
  end;
end;

function ReadActivities(Db: TWLDb; const Stamp: string): TWLRows;
begin
  Result := Db.Query('SELECT id,activityType,COALESCE(userId,''''),COALESCE(boardId,''''),COALESCE(cardId,''''),COALESCE(listId,''''),' +
    'COALESCE(swimlaneId,''''),COALESCE(data_json,''{}'') FROM activities WHERE createdAt>=' + Q(Stamp) +
    ' AND id NOT IN (SELECT id FROM _wl_rule_seen) ORDER BY createdAt,id;');
end;

// An activity claimed for this run: the first request to write it into
// _wl_rule_seen runs its rules, and nobody else does.
function Claim(Db: TWLDb; const Id: string): Boolean;
begin
  Result := Length(Db.Query('INSERT OR IGNORE INTO _wl_rule_seen(id,at) VALUES(' + Q(Id) + ',' + Q(NowIso) + ') RETURNING id;')) = 1;
end;

procedure RunRulesSince(const T: TWLTenant; const Stamp: string);
var Rows: TWLRows; i, j, k, Depth: Integer; A: TActivity; Rules: TJSONArray; Ids: TStringArray; Act: TJSONObject; Any: Boolean;
  Raw, Tbl: string;
begin
  if (T.Db = nil) or (Stamp = '') then Exit;
  // No rule anywhere: nothing to run, and nothing to claim.
  if not CollectionTable(T.Db, 'rules', Raw, Tbl) or (Length(T.Db.Query('SELECT 1 FROM ' + Tbl + ' LIMIT 1;')) = 0) then Exit;
  T.Db.Exec('CREATE TABLE IF NOT EXISTS _wl_rule_seen(id TEXT PRIMARY KEY, at TEXT NOT NULL);');
  FreeAndNil(CopyChain);
  for Depth := 0 to MAX_RULE_DEPTH do
  begin
    Rows := ReadActivities(T.Db, Stamp);
    if Length(Rows) = 0 then Break;
    if Depth = MAX_RULE_DEPTH then
    begin
      try
        RecordSecurityEvent(T.Db, Rows[0][2], 'BypassBleed', 'rules', 'dos', 'medium', 'CWE-674', 'detected',
          'rules started by rules ' + IntToStr(Depth) + ' deep on board ' + Rows[0][3] + '; stopped');
      except
        // logging must never break the guard
      end;
      for i := 0 to High(Rows) do Claim(T.Db, Rows[i][0]);
      Break;
    end;
    Any := False;
    for i := 0 to High(Rows) do
    begin
      if not Claim(T.Db, Rows[i][0]) then Continue;
      A.Id := Rows[i][0]; A.Kind := Rows[i][1]; A.UserId := Rows[i][2]; A.BoardId := Rows[i][3];
      A.CardId := Rows[i][4]; A.ListId := Rows[i][5]; A.SwimlaneId := Rows[i][6];
      try
        A.Data := TJSONObject(GetJSON(Rows[i][7]));
      except
        A.Data := TJSONObject.Create;
      end;
      if not (A.Data is TJSONObject) then begin A.Data.Free; A.Data := TJSONObject.Create; end;
      try
        Rules := MatchingRules(T.Db, A);
        try
          for j := 0 to Rules.Count - 1 do
          begin
            Ids := RuleActionIds(Rules.Objects[j]);
            for k := 0 to High(Ids) do
            begin
              Act := StoredRuleAction(T.Db, Ids[k]);
              if Act = nil then Continue;
              try
                PerformAction(T, A, Act);
                Any := True;
              finally
                Act.Free;
              end;
            end;
          end;
        finally
          Rules.Free;
        end;
      finally
        A.Data.Free;
      end;
    end;
    if not Any then Break;
  end;
  FreeAndNil(CopyChain);
  // What was claimed a day ago is never read again.
  T.Db.Exec('DELETE FROM _wl_rule_seen WHERE at<' + Q(FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"', IncDay(LocalTimeToUniversal(Now), -1))) + ';');
end;

// A number of a document (days, weekday...) as text, also when stored as a
// string; '' without one.
function NumText(Doc: TJSONObject; const Name: string): string;
var V: TJSONData;
begin
  Result := '';
  V := Doc.Find(Name);
  if V = nil then Exit;
  case V.JSONType of
    jtNumber: Result := IntToStr(Round(V.AsFloat));
    jtString: Result := V.AsString;
  end;
end;

function NumOf(Doc: TJSONObject; const Name: string): Double;
var V: TJSONData;
begin
  Result := 0;
  V := Doc.Find(Name);
  if V = nil then Exit;
  case V.JSONType of
    jtNumber: Result := V.AsFloat;
    jtString: Result := StrToFloatDef(V.AsString, 0, DefaultFormatSettings);
  end;
end;

// WeKan's boardActorId (models/lib/boardActor.js): who a board's own timed
// work acts as - its first active admin, else its first active member.
function BoardActor(Db: TWLDb; const BoardId: string): string;
var R: TWLRows;
begin
  R := Db.Query('SELECT userId FROM board_members WHERE boardId=' + Q(BoardId) + ' AND isActive=1 ORDER BY isAdmin DESC,userId LIMIT 1;');
  if Length(R) = 1 then Result := R[0][0] else Result := '';
end;

// The cards a scheduled trigger acts on (scheduledRules.js selectCards):
// the board's open cards - of the trigger's list, unless '*' - and of them
// those whose due or start date meets dueCondition, or that have been in
// their list for at least `days` days.
function ScheduledCards(Db: TWLDb; Trig: TJSONObject; NowMs: Int64): TStringArray;
var R, Since, Lists: TWLRows; Where, ListName, Field: string; i: Integer; Keep: Boolean; At: Int64; Days: Double;
begin
  Result := nil;
  Where := 'boardId=' + Q(Str(Trig, 'boardId')) + ' AND archived=0 AND deletedAt IS NULL';
  ListName := Str(Trig, 'listName');
  if (ListName <> '') and (ListName <> '*') then
  begin
    Lists := Db.Query('SELECT id FROM lists WHERE boardId=' + Q(Str(Trig, 'boardId')) + ' AND title=' + Q(ListName) + ' LIMIT 1;');
    if Length(Lists) = 0 then Exit;
    Where := Where + ' AND listId=' + Q(Lists[0][0]);
  end;
  if Str(Trig, 'dateField') = 'startAt' then Field := 'startAt' else Field := 'dueAt';
  R := Db.Query('SELECT id,COALESCE(' + Field + ',''''),COALESCE(createdAt,'''') FROM cards WHERE ' + Where + ' ORDER BY sort,id;');
  Days := NumOf(Trig, 'days');
  for i := 0 to High(R) do
  begin
    Keep := True;
    if Str(Trig, 'scheduleKind') = 'due' then
      Keep := MatchesScheduledDate(R[i][1], Str(Trig, 'dueCondition'), Days, NowMs)
    else if Str(Trig, 'scheduleKind') = 'aging' then
    begin
      // daysInList: since its newest move or creation, else since created.
      Since := Db.Query('SELECT createdAt FROM activities WHERE cardId=' + Q(R[i][0]) +
        ' AND activityType IN (''moveCard'',''createCard'') ORDER BY createdAt DESC LIMIT 1;');
      if (Length(Since) = 1) and (Since[0][0] <> '') then Keep := MatchesScheduledDate(Since[0][0], 'overdue', Days, NowMs)
      else Keep := MatchesScheduledDate(R[i][2], 'overdue', Days, NowMs);
    end;
    if Keep then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := R[i][0];
    end;
  end;
end;

procedure ArchiveInactiveCard(Db:TWLDb;const Activity:TActivity;const Eligibility:string);
var CardScope,RootScope,Tree,Stamp,Sql,Selection,Permission:string;Changed:TWLRows;Expected:TJSONArray;I:Integer;
begin
  CardScope:='deletedAt IS NULL AND COALESCE(type,'''')<>''template-card''';
  RootScope:=CardScope+' AND boardId='+Q(Activity.BoardId)+' AND id='+Q(Activity.CardId)+' AND archived=0'+Eligibility;
  Permission:='SELECT b.id FROM boards b JOIN users u ON u.id='+Q(Activity.UserId)+
    ' AND u.loginDisabled=0 WHERE b.archived=0 AND (u.isAdmin=1 OR EXISTS('+
    'SELECT 1 FROM board_members m WHERE m.boardId=b.id AND m.userId=u.id AND m.isActive=1'+
    ' AND COALESCE(m.isReadOnly,0)=0 AND COALESCE(m.isCommentOnly,0)=0'+
    ' AND COALESCE(m.isReadAssignedOnly,0)=0 AND COALESCE(m.isCommentAssignedOnly,0)=0'+
    ' AND COALESCE(m.isNormalAssignedOnly,0)=0 AND COALESCE(m.isWorker,0)=0))';
  RootScope:=RootScope+' AND boardId IN ('+Permission+')';
  Tree:='WITH RECURSIVE subtree(id) AS (SELECT id FROM cards WHERE '+RootScope+
    ' UNION SELECT c.id FROM cards c JOIN subtree p ON c.parentId=p.id WHERE c.'+CardScope+
    ' AND c.boardId IN ('+Permission+')'+
    ' AND COALESCE(json_array_length(CASE WHEN json_valid(c.extra_json) THEN c.extra_json ELSE ''{}'' END,'+
    '''$.parentIds''),0)<=1) ';
  Selection:='SELECT c.id,c.boardId FROM cards c JOIN subtree s ON s.id=c.id WHERE c.archived=0 ORDER BY c.id';
  Changed:=Db.Query(Tree+Selection+';');
  if Length(Changed)=0 then Exit;
  Expected:=TJSONArray.Create;
  try
    for I:=0 to High(Changed) do Expected.Add(TJSONArray.Create([Changed[I][0],Changed[I][1]]));
    Sql:=Tree+'SELECT CASE WHEN (SELECT json_group_array(json_array(id,boardId)) FROM ('+Selection+
      '))=json('+Q(Expected.AsJSON)+') THEN 1 ELSE json(''Inactive archive scope changed'') END; ';
  finally Expected.Free; end;
  Stamp:=Q(NowIso);
  Sql:=Sql+Tree+'UPDATE cards SET archived=1,archivedAt='+Stamp+',modifiedAt='+Stamp+
    ' WHERE archived=0 AND '+CardScope+' AND id IN (SELECT id FROM subtree); ';
  for I:=0 to High(Changed) do
    Sql:=Sql+ActivitySql('archivedCard',Activity.UserId,Changed[I][0],'{}');
  if not Db.Exec('BEGIN IMMEDIATE; '+Sql+'COMMIT;') then begin Db.Exec('ROLLBACK;');Exit;end;
  for I:=0 to High(Changed) do
    RecordArchiveHistory(Db,Activity.UserId,Changed[I][1],'card',Changed[I][0],True);
end;

// The shared board setting is opt-in. The hourly scan uses the same scoped
// update and History writer as a rule-driven card archive.
procedure RunInactiveCardArchive(Db:TWLDb;Utc:TDateTime);
var Boards:TJSONArray; Board:TJSONObject; Setting:TJSONData; Days:Double; Cutoff,Eligibility:string;
  Cards:TWLRows; I,J:Integer; A:TActivity;
begin
  Boards:=FindDocs(Db,'boards',DocField('type')+'=''board'' AND '+DocField('archived')+'=0 AND '+
    DocField('autoArchiveInactiveDays')+'>=1',DocField('_id'));
  try
    for I:=0 to Boards.Count-1 do
    begin
      Board:=Boards.Objects[I];
      Setting:=Board.Find('autoArchiveInactiveDays');
      if (Setting=nil) or (Setting.JSONType<>jtNumber) then Continue;
      Days:=Setting.AsFloat;
      if IsNan(Days) or (Days<1) or (Days>3650) or (Frac(Days)<>0) then Continue;
      A:=Default(TActivity);
      A.BoardId:=Str(Board,'_id');
      A.UserId:=BoardActor(Db,A.BoardId);
      if (A.UserId='') or not BoardCanWrite(Db,A.UserId,A.BoardId) then Continue;
      Cutoff:=Q(FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"',Utc-Days));
      Eligibility:=' AND COALESCE(type,'''')<>''template-card'' AND julianday(dateLastActivity)<julianday('+Cutoff+')';
      Cards:=Db.Query('SELECT id FROM cards WHERE boardId='+Q(A.BoardId)+
        ' AND archived=0 AND deletedAt IS NULL'+Eligibility+' ORDER BY dateLastActivity,id LIMIT 200;');
      for J:=0 to High(Cards) do
      begin
        A.CardId:=Cards[J][0];
        ArchiveInactiveCard(Db,A,Eligibility);
      end;
    end;
  finally Boards.Free;end;
end;

procedure RunScheduledRules(const T: TWLTenant; Local, Utc: TDateTime);
var Triggers, Rules: TJSONArray; Trig, Rule, Act, Fields: TJSONObject; i, j, k, c: Integer; Slot, Kind, At, Stamp, Sql: string;
  Cards, Ids: TStringArray; A: TActivity; NowMs: Int64; V: TJSONData; Ran: Boolean;
begin
  if (T.Db = nil) or not IsShared(T.Db) then Exit;
  if MinuteOf(Utc)=0 then RunInactiveCardArchive(T.Db,Utc);
  Triggers := FindDocs(T.Db, 'triggers', DocField('activityType') + '=''scheduledTrigger'' AND ' +
    DocField('$s.p.boardId.t') + '=''string''', DocField('_id'));
  try
    if Triggers.Count = 0 then Exit;
    Slot := SlotKey(Local);
    NowMs := DateTimeToUnix(Utc, True) * 1000;
    Stamp := FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"', Utc);
    for i := 0 to Triggers.Count - 1 do
    try
      Trig := Triggers.Objects[i];
      // Once a minute at most (lastRunKey).
      if Str(Trig, 'lastRunKey') = Slot then Continue;
      Kind := Str(Trig, 'scheduleKind');
      if Kind = 'cron' then
      begin
        if not CronMatches(Str(Trig, 'cron'), Utc) then Continue;
      end
      else
      begin
        At := Str(Trig, 'atTime');
        if (At <> '') and (At <> HourMinute(Local)) then Continue;
        if (Kind = 'calendar') and not CalendarDue(Str(Trig, 'scheduleType'), Str(Trig, 'onDate'), NumText(Trig, 'weekday'),
          NumText(Trig, 'dayOfMonth'), Local) then Continue;
      end;
      Ran := False;
      Rules := RulesForTrigger(T.Db, Str(Trig, 'boardId'), Str(Trig, '_id'));
      try
        for j := 0 to Rules.Count - 1 do
        begin
          Rule := Rules.Objects[j];
          // A disabled rule never fires (#2322), on a schedule too.
          V := Rule.Find('enabled');
          if (V <> nil) and (V.JSONType = jtBoolean) and not V.AsBoolean then Continue;
          Ids := RuleActionIds(Rule);
          if Length(Ids) = 0 then Continue;
          Cards := ScheduledCards(T.Db, Trig, NowMs);
          A.Id := ''; A.Kind := 'scheduledTrigger'; A.UserId := BoardActor(T.Db, Str(Trig, 'boardId'));
          A.BoardId := Str(Trig, 'boardId'); A.ListId := ''; A.SwimlaneId := '';
          for k := 0 to High(Ids) do
          begin
            Act := StoredRuleAction(T.Db, Ids[k]);
            if Act = nil then Continue;
            A.Data := TJSONObject.Create;
            try
              // A board-level action runs once when no card is chosen.
              if (Length(Cards) = 0) and ((Str(Act, 'actionType') = 'createCard') or (Str(Act, 'actionType') = 'addSwimlane') or
                (Str(Act, 'actionType') = 'moveAllCardsInList')) then
              begin
                A.CardId := '';
                PerformAction(T, A, Act);
              end
              else
                for c := 0 to High(Cards) do
                begin
                  A.CardId := Cards[c];
                  PerformAction(T, A, Act);
                end;
              Ran := True;
            finally
              A.Data.Free;
              Act.Free;
            end;
          end;
        end;
      finally
        Rules.Free;
      end;
      // The minute is the trigger's: it does not run again in it.
      Fields := TJSONObject.Create(['lastRunKey', Slot, 'lastRunAt', NowMs]);
      try
        Sql := UpdateDocSql(T.Db, 'triggers', Str(Trig, '_id'), Fields, '{"lastRunAt":"date"}');
      finally
        Fields.Free;
      end;
      if not T.Db.Exec('BEGIN IMMEDIATE; ' + Sql + 'COMMIT;') then T.Db.Exec('ROLLBACK;');
      // What the actions did starts the board's other rules, as a request's
      // writes do.
      if Ran then RunRulesSince(T, Stamp);
    except
      // One bad rule never stops the scan.
    end;
  finally
    Triggers.Free;
  end;
end;

var
  WriterLock: TRTLCriticalSection;
  WriterPage: string;
  WriterAt: TDateTime;

function RecentWriterPage: string;
begin
  EnterCriticalSection(WriterLock);
  try
    if (WriterPage <> '') and (SecondsBetween(Now, WriterAt) <= 5) then Result := WriterPage else Result := '';
  finally
    LeaveCriticalSection(WriterLock);
  end;
end;

function RulesSignature(Db: TWLDb; const BoardId: string): string;
var Raw, Tbl: string; R: TWLRows;
begin
  Result := '';
  if not CollectionTable(Db, 'rules', Raw, Tbl) then Exit;
  // What a rule is, not when it was written: a REST edit keeps modifiedAt.
  R := Db.Query('SELECT COALESCE(group_concat(COALESCE(' + DocField('_id') + ','''')||'':''||COALESCE(' + DocField('triggerId') +
    ','''')||'':''||COALESCE(' + DocField('actionId') + ','''')||'':''||COALESCE(' + DocField('buttonType') + ','''')||'':''||' +
    'COALESCE(' + DocField('buttonLabel') + ','''')||'':''||COALESCE(json_type(_ferretdb_sjson,''$.enabled''),'''')||'':''||' +
    'COALESCE(' + DocField('title') + ',''''),char(10)),'''') FROM ' + Tbl + ' WHERE ' + DocField('boardId') + '=' + Q(BoardId) + ';');
  if Length(R) = 1 then Result := R[0][0];
end;

// A change every page draws again, the one that made it too: a rule's
// buttons are drawn by the server (Weddy's hub.publish, not publishFrom).
procedure AnnounceToAll;
begin
  EnterCriticalSection(WriterLock);
  try
    WriterPage := '';
  finally
    LeaveCriticalSection(WriterLock);
  end;
end;

procedure NoteWriter(Request: TRequest);
var Page: string; i: Integer;
begin
  Page := Request.GetCustomHeader('X-Weddy-Page');
  if Page = '' then Page := Request.GetCustomHeader('X-Weddy-Live');
  if (Page = '') or (Length(Page) > 64) then Exit;
  for i := 1 to Length(Page) do
    if not (Page[i] in ['0'..'9', 'a'..'z', 'A'..'Z', '-', '_']) then Exit;
  EnterCriticalSection(WriterLock);
  try
    WriterPage := Page;
    WriterAt := Now;
  finally
    LeaveCriticalSection(WriterLock);
  end;
end;

procedure ArmRules(Request: TRequest);
begin
  if (Request <> nil) and (Request.Method <> 'GET') and (Request.Method <> 'HEAD') then NoteWriter(Request);
  ArmedRequest := nil;
  ArmedStamp := '';
  if (Request = nil) or (Request.Method = 'GET') or (Request.Method = 'HEAD') or (Request.Method = 'OPTIONS') then Exit;
  ArmedRequest := Request;
  // A millisecond before: an activity of this request is never older.
  ArmedStamp := FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"', IncMilliSecond(LocalTimeToUniversal(Now), -1));
end;

procedure FlushRules;
var Request: TRequest; Stamp: string; T: TWLTenant;
begin
  Request := ArmedRequest;
  Stamp := ArmedStamp;
  ArmedRequest := nil;
  ArmedStamp := '';
  if Request = nil then Exit;
  try
    if ResolveTenant(Request, T) and TenantOpen(T) then RunRulesSince(T, Stamp);
  except
    // A rule that fails never fails the request that started it.
  end;
end;

procedure SendResponse(Response: TResponse);
begin
  FlushRules;
  Response.SendContent;
end;

initialization
  InitCriticalSection(WriterLock);
finalization
  DoneCriticalSection(WriterLock);
end.
