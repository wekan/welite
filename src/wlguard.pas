unit wlguard;
{$mode objfpc}{$H+}
interface
uses SysUtils, wldb, wlsec;

// WriteBoard is the whole-list prerequisite used by Meteor listChangeAccess.
// Also enforce the list rule here. Callers bind state and card identity and
// evaluate Guard again after BEGIN IMMEDIATE.
function ListChange(Db:TWLDb; const UserId,BoardId,Source,Destination:string;
  Op:TAction; out Guard:string):Boolean;
// Existing list edits may affect cards outside the caller's assignment.
function WholeListChange(Db:TWLDb;const UserId,BoardId,ListId:string;Op:TAction;
  out Guard:string;const ReplayBatch:string=''):Boolean;
function JoinListEditorSql(Db:TWLDb;const UserId,BoardId:string):string;
function ListReplayGrant(Db:TWLDb;const UserId,BoardId,ListId,Batch:string;out Guard:string):Boolean;
function CardChange(Db:TWLDb; const UserId,BoardId,Source,CardId:string;
  Op:TAction; AllowAssigned:Boolean; out Guard:string):Boolean;
// Selection is server-generated SQL returning a single column named listId.
// Run the resulting assertions after BEGIN IMMEDIATE and before any mutation.
function CheckSelectedLists(Db:TWLDb;const Actor,BoardId,Selection:string;
  out Assertions:string):Boolean;
// Additional list restriction for operations with their own role checks.
// This expression alone does not grant access.
function ParentListCondition(Db:TWLDb;const UserId,BoardId,Source:string;ForComment:Boolean=False):string;
function StoredCardPermission(Db:TWLDb;const UserId,BoardId,CardId:string;
  AllowAssigned:Boolean;out Permission:string):Boolean;
implementation
uses wlcfpol,wlshared,wlselscp;

// The same as SQL, for a write's own transaction guard: an assigned-only
// writer (isNormalAssignedOnly) of a live board, on their own card.
function AssignedWriterSql(Db:TWLDb;const UserId,BoardId,CardId:string):string;
var Scope:TSelectionScope; Member,Assignee:string;
begin
  Member:='1';Assignee:='1';
  if SharedStore(Db) then
  begin
    Scope:=TSelectionScope.Create(Db);
    try
      Member:=Scope.StringField('board_members','userId');
      Assignee:=Scope.StringField('card_assignees','userId');
    finally Scope.Free;end;
  end;
  Result:='(EXISTS(SELECT 1 FROM board_members JOIN boards b ON b.id=board_members.boardId JOIN users u ON u.id=board_members.userId WHERE board_members.boardId='+
    QuotedStr(BoardId)+' AND board_members.userId='+QuotedStr(UserId)+' AND board_members.isActive=1 AND COALESCE(board_members.isNormalAssignedOnly,0)=1 AND '+
    'COALESCE(board_members.isReadOnly,0)=0 AND COALESCE(board_members.isCommentOnly,0)=0 AND COALESCE(board_members.isWorker,0)=0 AND '+
    'COALESCE(board_members.isReadAssignedOnly,0)=0 AND COALESCE(board_members.isCommentAssignedOnly,0)=0 AND '+
    'b.archived=0 AND u.loginDisabled=0 AND '+Member+') AND EXISTS(SELECT 1 FROM card_assignees WHERE cardId='+QuotedStr(CardId)+
    ' AND userId='+QuotedStr(UserId)+' AND '+Assignee+'))';
end;

function ListConditions(Db:TWLDb;const UserId,BoardId,Source,Destination:string;
  Op:TAction;ForComment:Boolean;out SourceSql,DestSql,Binding:string;const ReplayBatch:string=''):Boolean;
var Rows:TWLRows;TableName,RoleSql:string;
  function ListSql(const Id:string):string;
  var WhereSql,Doc,Rule,Capability:string;
  begin
    WhereSql:='id='+QuotedStr(Id)+' AND boardId='+QuotedStr(BoardId)+' AND deletedAt IS NULL';
    if (Op=DeleteList) and (ReplayBatch<>'') then
      WhereSql:='id='+QuotedStr(Id)+' AND boardId='+QuotedStr(BoardId)+
        ' AND (deletedAt IS NULL OR deleteBatchId='+QuotedStr(ReplayBatch)+')';
    if Op=MoveCard then WhereSql:=WhereSql+' AND archived=0';
    Result:='EXISTS(SELECT 1 FROM lists WHERE '+WhereSql+')';
    if TableName='' then Exit;
    Doc:='wl_plain(json(l._ferretdb_sjson))';
    if ForComment then Capability:='comment' else Capability:='write';
    Rule:='json_type('+Doc+',''$.roleExceptions.''||('+RoleSql+')||''.'+Capability+''')';
    Result:=Result+' AND EXISTS(SELECT 1 FROM '+TableName+' l WHERE '+
      'json_extract(l._ferretdb_sjson,''$._id'')='+QuotedStr(Id)+
      ' AND json_extract('+Doc+',''$.boardId'')='+QuotedStr(BoardId)+
      ' AND (('+RoleSql+')=''board-admin'' OR COALESCE('+Rule+',''true'')=''true''))';
  end;
begin
  Result:=False;
  Binding:='1';
  TableName:='';
  Rows:=Db.Query('SELECT type FROM sqlite_master WHERE name=''users'';');
  if (Length(Rows)<>1) or not ((Rows[0][0]='table') or (Rows[0][0]='view')) then Exit;
  if Rows[0][0]='view' then
  begin
    Rows:=Db.Query('SELECT table_name FROM _ferretdb_collections WHERE name=''lists'';');
    if (Length(Rows)<>1) or (Rows[0][0]='') then Exit;
    TableName:='"'+StringReplace(Rows[0][0],'"','""',[rfReplaceAll])+'"';
    Binding:='EXISTS(SELECT 1 FROM _ferretdb_collections WHERE name=''lists'' AND table_name='+QuotedStr(Rows[0][0])+')';
    RoleSql:='SELECT CASE WHEN u.isAdmin=1 OR m.isAdmin=1 THEN ''board-admin'' '+
      'WHEN m.isNormalAssignedOnly=1 THEN ''normal-assigned-only'' WHEN m.isNoComments=1 THEN ''no-comments'' '+
      'WHEN m.isCommentOnly=1 THEN ''comment-only'' WHEN m.isCommentAssignedOnly=1 THEN ''comment-assigned-only'' '+
      'WHEN m.isWorker=1 THEN ''worker'' WHEN m.isReadOnly=1 THEN ''read-only'' '+
      'WHEN m.isReadAssignedOnly=1 THEN ''read-assigned-only'' ELSE ''normal'' END FROM users u '+
      'LEFT JOIN board_members m ON m.userId=u.id AND m.boardId='+QuotedStr(BoardId)+
      ' AND m.isActive=1 WHERE u.id='+QuotedStr(UserId)+' AND u.loginDisabled=0';
  end;
  SourceSql:=ListSql(Source);
  DestSql:='0';
  if Op=MoveCard then DestSql:=ListSql(Destination);
  Result:=True;
end;

function ParentListCondition(Db:TWLDb;const UserId,BoardId,Source:string;ForComment:Boolean):string;
var Condition,Unused,Binding:string;
begin
  Result:='0';
  if (Source='') or (Pos(#0,UserId+BoardId+Source)>0) then Exit;
  if ListConditions(Db,UserId,BoardId,Source,'',EditCard,ForComment,Condition,Unused,Binding) then
    Result:='('+Binding+' AND '+Condition+')';
end;

function ChangeGuard(Db:TWLDb; const UserId,BoardId,Source,Destination,CardId:string;
  Op:TAction; AllowAssigned:Boolean; out Guard:string;const ReplayBatch:string=''):Boolean;
var Policy:TFieldPolicy; F:TFacts; Rows:TWLRows;
    CardSql,Permission,SourceSql,DestSql,Binding:string;
begin
  Result:=False;Guard:='0';
  if not (Op in [WriteBoard,MoveCard,DeleteList,EditCard,DeleteCard]) or (UserId='') or (BoardId='') or
    (Source='') or ((Op<>MoveCard) and (Destination<>'')) or ((Op=MoveCard) and (Destination='')) or
    ((Op in [EditCard,DeleteCard])<>(CardId<>'')) or
    (Pos(#0,UserId+BoardId+Source+Destination+CardId)>0) then Exit;
  Policy:=TFieldPolicy.Create(Db,UserId,BoardId,'');
  try Permission:=Policy.ScopeBoardExpression(True);finally Policy.Free;end;
  CardSql:='1';
  if CardId<>'' then
  begin
    CardSql:='EXISTS(SELECT 1 FROM cards WHERE id='+QuotedStr(CardId)+' AND boardId='+QuotedStr(BoardId)+
      ' AND listId='+QuotedStr(Source)+' AND deletedAt IS NULL)';
  end;
  if not ListConditions(Db,UserId,BoardId,Source,Destination,Op,False,SourceSql,DestSql,Binding,ReplayBatch) then Exit;
  CardSql:='('+CardSql+') AND '+Binding;
  Rows:=Db.Query('SELECT ('+Permission+'),('+SourceSql+'),('+DestSql+'),('+CardSql+');');
  if (Length(Rows)<>1) or (Length(Rows[0])<>4) then Exit;
  F:=Default(TFacts);
  if Rows[0][0]='1' then
  begin
    F.Role:=Editor;
    F.AllCardsAllowed:=True;
  end
  else if AllowAssigned and (CardId<>'') then
  begin
    // Resolve the shared relation schemas only for the assignment fallback.
    Permission:=AssignedWriterSql(Db,UserId,BoardId,CardId);
    if Length(Db.Query('SELECT 1 WHERE '+Permission+';'))<>1 then Exit;
    F.Role:=AssignedEditor;
    F.Assigned:=True;
  end
  else Exit;
  F.LiveBoard:=True;
  F.ActiveGrant:=True;
  F.CardPermission:=Rows[0][3]='1';
  F.SourceListPermission:=Rows[0][1]='1';
  F.DestinationListPermission:=Rows[0][2]='1';
  Result:=F.CardPermission and F.SourceListPermission and Allows(Op,F);
  if not Result then Exit;
  Guard:='('+Permission+') AND ('+SourceSql+') AND ('+CardSql+')';
  if Op=MoveCard then Guard:=Guard+' AND ('+DestSql+')';
end;

function ListChange(Db:TWLDb; const UserId,BoardId,Source,Destination:string;
  Op:TAction; out Guard:string):Boolean;
begin
  Result:=ChangeGuard(Db,UserId,BoardId,Source,Destination,'',Op,False,Guard);
end;

// Resolve the current role in the same statement that tests the list.
// A list grant cannot supply the board-wide access needed for a whole list.
// Missing custom roles use the saved built-in flags, as in memberRoleOf.
function WholeListChange(Db:TWLDb;const UserId,BoardId,ListId:string;Op:TAction;
  out Guard:string;const ReplayBatch:string):Boolean;
var Binding,Users,Boards,Lists,Roles,Settings,RoleRows,InstanceGrant,Live,Actor,Board,Item:string;
    Rows:TWLRows;Facts:TFacts;

  function Source(const Collection:string):string;
  var Names:TWLRows;Name:string;
  begin
    Result:='';
    Names:=Db.Query('SELECT table_name FROM _ferretdb_collections WHERE name='+QuotedStr(Collection)+';');
    if Length(Names)=0 then
    begin
      Binding:=Binding+' AND NOT EXISTS(SELECT 1 FROM _ferretdb_collections WHERE name='+QuotedStr(Collection)+')';
      Exit;
    end;
    if (Length(Names)<>1) or (Names[0][0]='') then begin Binding:='0';Exit;end;
    Name:=Names[0][0];
    Binding:=Binding+' AND (SELECT count(*) FROM _ferretdb_collections WHERE name='+QuotedStr(Collection)+
      ' OR table_name='+QuotedStr(Name)+')=1 AND EXISTS(SELECT 1 FROM _ferretdb_collections WHERE name='+
      QuotedStr(Collection)+' AND table_name='+QuotedStr(Name)+')';
    Result:='"'+StringReplace(Name,'"','""',[rfReplaceAll])+'"';
  end;

  function Document(const Tbl,Id:string):string;
  begin
    Result:='SELECT _ferretdb_sjson AS raw,wl_plain(json(_ferretdb_sjson)) AS doc FROM '+Tbl+
      ' WHERE json_extract(_ferretdb_sjson,''$._id'')='+Id+
      ' AND json_extract(_ferretdb_sjson,''$.$s.p._id.t'')=''string''';
  end;

begin
  Result:=False;Guard:='0';
  if not (Op in [WriteBoard,DeleteList]) or (UserId='') or (BoardId='') or (ListId='') or
    (Pos(#0,UserId+BoardId+ListId+ReplayBatch)>0) then Exit;
  Rows:=Db.Query('SELECT type FROM sqlite_master WHERE name=''users'';');
  if Length(Rows)<>1 then Exit;
  if Rows[0][0]='table' then
    Exit(ChangeGuard(Db,UserId,BoardId,ListId,'','',Op,False,Guard,ReplayBatch));
  if Rows[0][0]<>'view' then Exit;
  Actor:=QuotedStr(UserId);Board:=QuotedStr(BoardId);Item:=QuotedStr(ListId);
  Binding:='1';
  Users:=Source('users');Boards:=Source('boards');Lists:=Source('lists');
  Roles:=Source('customBoardRoles');Settings:=Source('tableVisibilityModeSettings');
  if (Users='') or (Boards='') or (Lists='') then Exit;
  RoleRows:='SELECT NULL AS id,0 AS allowed WHERE 0';
  if Roles<>'' then
    RoleRows:='SELECT json_extract(raw,''$._id'') AS id,'+
      'json_type(doc,''$.capabilities.write'') IS ''true'' AND '+
      'json_type(doc,''$.capabilities.seesAllCards'') IS ''true'' AS allowed FROM ('+
      Document(Roles,'(SELECT json_extract(person,''$.customRoleId'') FROM membership)')+')';
  InstanceGrant:='0';
  if Settings<>'' then
    InstanceGrant:='json_extract(b.raw,''$.$s.p.permission.t'')=''string'' AND json_extract(b.doc,''$.permission'') IN (''public'',''instance'') AND '+
      'json_type(b.doc,''$.allowsInstanceEditing'')=''true'' AND EXISTS(SELECT 1 FROM ('+
      Document(Settings,QuotedStr('tableVisibilityMode-allowInstanceEditing'))+
      ') WHERE json_type(doc,''$.booleanValue'')=''true'')';
  Live:='deletedAt IS NULL';
  if ReplayBatch<>'' then Live:='(deletedAt IS NULL OR deleteBatchId='+QuotedStr(ReplayBatch)+')';
  Guard:='('+Binding+' AND EXISTS(SELECT 1 FROM ('+Document(Users,Actor)+
    ') WHERE COALESCE(json_type(doc,''$.loginDisabled''),''false'')=''false'')'+
    ' AND EXISTS(SELECT 1 FROM lists WHERE id='+Item+' AND boardId='+Board+' AND '+Live+')'+
    ' AND EXISTS(WITH b AS ('+Document(Boards,Board)+'), target AS ('+Document(Lists,Item)+'), '+
    'membership AS (SELECT m.value AS person,json_extract(b.raw,''$.$s.p.members.i[''||m.key||'']."$s".p'') AS meta '+
    'FROM b,json_each(b.doc,''$.members'') m WHERE m.type=''object'' AND json_extract(m.value,''$.userId'')='+Actor+'), '+
    'roles AS ('+RoleRows+'), effective AS (SELECT CASE '+
    'WHEN person IS NULL THEN CASE WHEN '+InstanceGrant+' THEN ''signed-in'' END '+
    'WHEN json_extract(meta,''$.userId.t'') IS NOT ''string'' OR json_type(person,''$.isActive'') IS NOT ''true'' THEN NULL '+
    'WHEN EXISTS(SELECT 1 FROM json_each(person) f WHERE f.key IN (''isReadOnly'',''isWorker'',''isCommentOnly'','+
    '''isNormalAssignedOnly'',''isReadAssignedOnly'',''isCommentAssignedOnly'') AND f.type NOT IN (''false'',''true'',''null'')) THEN NULL '+
    'WHEN json_type(person,''$.isNormalAssignedOnly'') IS ''true'' OR json_type(person,''$.isReadAssignedOnly'') IS ''true'' '+
    'OR json_type(person,''$.isCommentAssignedOnly'') IS ''true'' THEN NULL '+
    'WHEN json_type(person,''$.isAdmin'')=''true'' THEN ''board-admin'' '+
    'WHEN json_type(person,''$.customRoleId'') IS NOT NULL AND json_type(person,''$.customRoleId'')<>''null'' '+
    'AND json_extract(meta,''$.customRoleId.t'') IS NOT ''string'' THEN NULL '+
    'WHEN roles.id IS NOT NULL THEN CASE WHEN allowed THEN ''custom:''||roles.id END '+
    'WHEN json_type(person,''$.isNoComments'')=''true'' THEN ''no-comments'' '+
    'WHEN json_type(person,''$.isCommentOnly'') IS ''true'' OR json_type(person,''$.isWorker'') IS ''true'' '+
    'OR json_type(person,''$.isReadOnly'') IS ''true'' THEN NULL ELSE ''normal'' END AS role '+
    'FROM b LEFT JOIN membership ON 1 LEFT JOIN roles ON roles.id=json_extract(person,''$.customRoleId'') '+
    'WHERE json_type(b.doc,''$.members'')=''array'' AND COALESCE(json_type(b.doc,''$.archived''),''false'')=''false'' '+
    'AND COALESCE(json_type(b.doc,''$.deletedAt''),''null'')=''null'') '+
    'SELECT 1 FROM effective,target WHERE (SELECT count(*) FROM effective)=1 AND role IS NOT NULL '+
    'AND json_extract(target.raw,''$.$s.p.boardId.t'')=''string'' AND json_extract(target.doc,''$.boardId'')='+Board+
    ' AND (role=''board-admin'' OR NOT EXISTS(SELECT 1 FROM json_each(target.doc,''$.roleExceptions'') e '+
    'WHERE e.key=effective.role AND e.type=''object'' AND json_type(e.value,''$.write'')=''false''))))';
  Rows:=Db.Query('SELECT 1 WHERE '+Guard+';');
  if Length(Rows)<>1 then Exit;
  Facts:=Default(TFacts);
  Facts.LiveBoard:=True;Facts.ActiveGrant:=True;Facts.AllCardsAllowed:=True;
  Facts.Role:=Editor;Facts.SourceListPermission:=True;Facts.CardPermission:=True;
  Result:=Allows(Op,Facts);
end;

// Like WeKan's joinOnEdit, join a first-time instance editor only after
// the list write and its permission check, under the same write lock.
function JoinListEditorSql(Db:TWLDb;const UserId,BoardId:string):string;
var Member:string;
begin
  if not SharedStore(Db) then Exit('');
  Member:='SELECT 1 FROM board_members WHERE boardId='+QuotedStr(BoardId)+' AND userId='+QuotedStr(UserId);
  Result:='INSERT INTO board_members(boardId,userId,isAdmin,isActive,isNoComments,isCommentOnly,isWorker) '+
    'SELECT '+QuotedStr(BoardId)+','+QuotedStr(UserId)+',0,1,0,0,0 WHERE NOT EXISTS('+Member+'); '+
    'SELECT CASE WHEN EXISTS('+Member+' AND isActive=1) THEN 1 ELSE json(''List editor changed'') END; ';
end;

// Replay checks this grant both before and after the deletion markers change.
// The caller separately pins the exact transition and its batch.
function ListReplayGrant(Db:TWLDb;const UserId,BoardId,ListId,Batch:string;out Guard:string):Boolean;
begin
  Result:=(Batch<>'') and (Pos(#0,Batch)=0) and
    WholeListChange(Db,UserId,BoardId,ListId,DeleteList,Guard,Batch);
end;

// Selection is server-generated SQL returning a single column named listId.
// Run the resulting assertions after BEGIN IMMEDIATE and before any mutation.
function CheckSelectedLists(Db:TWLDb;const Actor,BoardId,Selection:string;
  out Assertions:string):Boolean;
var Parents,Permission,Query:string;Rows:TWLRows;I:Integer;Policy:TFieldPolicy;
begin
  Result:=False;
  Assertions:='';
  Query:='SELECT DISTINCT listId FROM ('+Selection+')';
  Rows:=Db.Query(Query);
  Parents:='';
  // Emit separate statements to avoid the expression depth limit on large boards.
  for I:=0 to High(Rows) do
  begin
    if not ListChange(Db,Actor,BoardId,Rows[I][0],'',wlsec.WriteBoard,Permission) then Exit;
    Assertions:=Assertions+'SELECT CASE WHEN '+Permission+
      ' THEN 1 ELSE json(''List permission changed'') END; ';
    if Parents<>'' then Parents:=Parents+',';
    Parents:=Parents+QuotedStr(Rows[I][0]);
  end;
  if Parents='' then
  begin
    // Empty swimlanes and selections containing only missing cards still
    // require a grant, and must remain empty until the transaction starts.
    Policy:=TFieldPolicy.Create(Db,Actor,BoardId,'');
    try Permission:=Policy.ScopeBoardExpression(True);finally Policy.Free;end;
    Assertions:='SELECT CASE WHEN '+Permission+' AND NOT EXISTS('+Query+
      ') THEN 1 ELSE json(''Empty selection changed'') END; ';
  end
  else
    Assertions:=Assertions+'SELECT CASE WHEN (SELECT count(*) FROM ('+Query+'))='+IntToStr(Length(Rows))+
      ' AND NOT EXISTS(SELECT 1 FROM ('+Query+') WHERE listId IS NULL OR listId NOT IN ('+Parents+
      ')) THEN 1 ELSE json(''List selection changed'') END; ';
  Result:=True;
end;

function CardChange(Db:TWLDb; const UserId,BoardId,Source,CardId:string;
  Op:TAction; AllowAssigned:Boolean; out Guard:string):Boolean;
begin
  Guard:='0';
  if (CardId='') or not (Op in [EditCard,DeleteCard]) then Exit(False);
  Result:=ChangeGuard(Db,UserId,BoardId,Source,'',CardId,Op,AllowAssigned,Guard);
end;
function StoredCardPermission(Db:TWLDb;const UserId,BoardId,CardId:string;
  AllowAssigned:Boolean;out Permission:string):Boolean;
var Rows:TWLRows;
begin
  Permission:='0';
  Rows:=Db.Query('SELECT listId FROM cards WHERE id='+QuotedStr(CardId)+
    ' AND boardId='+QuotedStr(BoardId)+' AND deletedAt IS NULL;');
  if Length(Rows)<>1 then Exit(False);
  Result:=CardChange(Db,UserId,BoardId,Rows[0][0],CardId,wlsec.EditCard,AllowAssigned,Permission);
end;

end.
