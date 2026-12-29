unit wlguard;
{$mode objfpc}{$H+}
interface
uses SysUtils, wldb, wlsec;

// WriteBoard is the whole-list prerequisite used by Meteor listChangeAccess.
// Also enforce the list rule here. Callers bind state and card identity and
// evaluate Guard again after BEGIN IMMEDIATE.
function ListChange(Db:TWLDb; const UserId,BoardId,Source,Destination:string;
  Op:TAction; out Guard:string):Boolean;
function CardChange(Db:TWLDb; const UserId,BoardId,Source,CardId:string;
  Op:TAction; AllowAssigned:Boolean; out Guard:string):Boolean;
function AssignedWriterSql(const UserId,BoardId,CardId:string):string;
implementation
uses wlcfpol;

// The same as SQL, for a write's own transaction guard: an assigned-only
// writer (isNormalAssignedOnly) of a live board, on their own card.
function AssignedWriterSql(const UserId,BoardId,CardId:string):string;
begin
  Result:='(EXISTS(SELECT 1 FROM board_members m JOIN boards b ON b.id=m.boardId JOIN users u ON u.id=m.userId WHERE m.boardId='+
    QuotedStr(BoardId)+' AND m.userId='+QuotedStr(UserId)+' AND m.isActive=1 AND COALESCE(m.isNormalAssignedOnly,0)=1 AND '+
    'COALESCE(m.isReadOnly,0)=0 AND COALESCE(m.isCommentOnly,0)=0 AND COALESCE(m.isWorker,0)=0 AND '+
    'COALESCE(m.isReadAssignedOnly,0)=0 AND COALESCE(m.isCommentAssignedOnly,0)=0 AND '+
    'b.archived=0 AND u.loginDisabled=0) AND EXISTS(SELECT 1 FROM card_assignees a WHERE a.cardId='+QuotedStr(CardId)+
    ' AND a.userId='+QuotedStr(UserId)+'))';
end;

function ChangeGuard(Db:TWLDb; const UserId,BoardId,Source,Destination,CardId:string;
  Op:TAction; AllowAssigned:Boolean; out Guard:string):Boolean;
var Policy:TFieldPolicy; F:TFacts; Rows:TWLRows;
    AssignedSql,CardSql,Permission,SourceSql,DestSql,TableName,RoleSql:string;
  function ListSql(const Id:string):string;
  var WhereSql,Doc,Rule:string;
  begin
    WhereSql:='id='+QuotedStr(Id)+' AND boardId='+QuotedStr(BoardId)+' AND deletedAt IS NULL';
    if Op=MoveCard then WhereSql:=WhereSql+' AND archived=0';
    Result:='EXISTS(SELECT 1 FROM lists WHERE '+WhereSql+')';
    if TableName='' then Exit;
    Doc:='wl_plain(json(l._ferretdb_sjson))';
    Rule:='json_type('+Doc+',''$.roleExceptions.''||('+RoleSql+')||''.write'')';
    Result:=Result+' AND EXISTS(SELECT 1 FROM '+TableName+' l WHERE '+
      'json_extract(l._ferretdb_sjson,''$._id'')='+QuotedStr(Id)+
      ' AND json_extract('+Doc+',''$.boardId'')='+QuotedStr(BoardId)+
      ' AND (('+RoleSql+')=''board-admin'' OR COALESCE('+Rule+',''true'')=''true''))';
  end;
begin
  Result:=False;Guard:='0';
  if not (Op in [WriteBoard,MoveCard,DeleteList,EditCard,DeleteCard]) or (UserId='') or (BoardId='') or
    (Source='') or ((Op<>MoveCard) and (Destination<>'')) or ((Op=MoveCard) and (Destination='')) or
    ((Op in [EditCard,DeleteCard])<>(CardId<>'')) or
    (Pos(#0,UserId+BoardId+Source+Destination+CardId)>0) then Exit;
  Policy:=TFieldPolicy.Create(Db,UserId,BoardId,'');
  try Permission:=Policy.ScopeBoardExpression(True);finally Policy.Free;end;
  AssignedSql:='0';
  CardSql:='1';
  if CardId<>'' then
  begin
    CardSql:='EXISTS(SELECT 1 FROM cards WHERE id='+QuotedStr(CardId)+' AND boardId='+QuotedStr(BoardId)+
      ' AND listId='+QuotedStr(Source)+' AND deletedAt IS NULL)';
    if AllowAssigned then AssignedSql:=AssignedWriterSql(UserId,BoardId,CardId);
  end;
  TableName:='';
  Rows:=Db.Query('SELECT type FROM sqlite_master WHERE name=''users'';');
  if (Length(Rows)<>1) or not ((Rows[0][0]='table') or (Rows[0][0]='view')) then Exit;
  if Rows[0][0]='view' then
  begin
    Rows:=Db.Query('SELECT table_name FROM _ferretdb_collections WHERE name=''lists'';');
    if (Length(Rows)<>1) or (Rows[0][0]='') then Exit;
    TableName:='"'+StringReplace(Rows[0][0],'"','""',[rfReplaceAll])+'"';
    CardSql:='('+CardSql+') AND EXISTS(SELECT 1 FROM _ferretdb_collections WHERE name=''lists'' AND table_name='+QuotedStr(Rows[0][0])+')';
    RoleSql:='SELECT CASE WHEN u.isAdmin=1 OR m.isAdmin=1 THEN ''board-admin'' '+
      'WHEN m.isNormalAssignedOnly=1 THEN ''normal-assigned-only'' WHEN m.isNoComments=1 THEN ''no-comments'' ELSE ''normal'' END FROM users u '+
      'LEFT JOIN board_members m ON m.userId=u.id AND m.boardId='+QuotedStr(BoardId)+
      ' AND m.isActive=1 WHERE u.id='+QuotedStr(UserId)+' AND u.loginDisabled=0';
  end;
  SourceSql:=ListSql(Source);
  DestSql:='0';
  if Op=MoveCard then DestSql:=ListSql(Destination);
  Rows:=Db.Query('SELECT ('+Permission+'),('+SourceSql+'),('+DestSql+'),('+AssignedSql+'),('+CardSql+');');
  if (Length(Rows)<>1) or (Length(Rows[0])<>5) then Exit;
  F:=Default(TFacts);
  if Rows[0][0]='1' then
  begin
    F.Role:=Editor;
    F.AllCardsAllowed:=True;
  end
  else if Rows[0][3]='1' then
  begin
    F.Role:=AssignedEditor;
    F.Assigned:=True;
    Permission:=AssignedSql;
  end
  else Exit;
  F.LiveBoard:=True;
  F.ActiveGrant:=True;
  F.CardPermission:=Rows[0][4]='1';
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

function CardChange(Db:TWLDb; const UserId,BoardId,Source,CardId:string;
  Op:TAction; AllowAssigned:Boolean; out Guard:string):Boolean;
begin
  Guard:='0';
  if (CardId='') or not (Op in [EditCard,DeleteCard]) then Exit(False);
  Result:=ChangeGuard(Db,UserId,BoardId,Source,'',CardId,Op,AllowAssigned,Guard);
end;
end.
