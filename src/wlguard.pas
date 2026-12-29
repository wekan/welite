unit wlguard;
{$mode objfpc}{$H+}
interface
uses SysUtils, wldb, wlsec;

// WriteBoard is the whole-list prerequisite used by Meteor listChangeAccess.
// Also enforce the list rule here. Callers bind state and card identity and
// evaluate Guard again after BEGIN IMMEDIATE.
function ListChange(Db:TWLDb; const UserId,BoardId,Source,Destination:string;
  Op:TAction; out Guard:string):Boolean;
implementation
uses wlcfpol;

function ListChange(Db:TWLDb; const UserId,BoardId,Source,Destination:string;
  Op:TAction; out Guard:string):Boolean;
var Policy:TFieldPolicy; F:TFacts; Rows:TWLRows;
    Permission,SourceSql,DestSql,TableName,RoleSql:string;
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
  if not (Op in [WriteBoard,MoveCard,DeleteList]) or (UserId='') or (BoardId='') or
    (Source='') or ((Op<>MoveCard) and (Destination<>'')) or ((Op=MoveCard) and (Destination='')) or
    (Pos(#0,UserId+BoardId+Source+Destination)>0) then Exit;
  Policy:=TFieldPolicy.Create(Db,UserId,BoardId,'');
  try Permission:=Policy.ScopeBoardExpression(True);finally Policy.Free;end;
  TableName:='';
  Rows:=Db.Query('SELECT type FROM sqlite_master WHERE name=''users'';');
  if (Length(Rows)<>1) or not ((Rows[0][0]='table') or (Rows[0][0]='view')) then Exit;
  if Rows[0][0]='view' then
  begin
    Rows:=Db.Query('SELECT table_name FROM _ferretdb_collections WHERE name=''lists'';');
    if (Length(Rows)<>1) or (Rows[0][0]='') then Exit;
    TableName:='"'+StringReplace(Rows[0][0],'"','""',[rfReplaceAll])+'"';
    Permission:='('+Permission+') AND EXISTS(SELECT 1 FROM _ferretdb_collections WHERE name=''lists'' AND table_name='+QuotedStr(Rows[0][0])+')';
    RoleSql:='SELECT CASE WHEN u.isAdmin=1 OR m.isAdmin=1 THEN ''board-admin'' '+
      'WHEN m.isNoComments=1 THEN ''no-comments'' ELSE ''normal'' END FROM users u '+
      'LEFT JOIN board_members m ON m.userId=u.id AND m.boardId='+QuotedStr(BoardId)+
      ' AND m.isActive=1 WHERE u.id='+QuotedStr(UserId)+' AND u.loginDisabled=0';
  end;
  SourceSql:=ListSql(Source);
  DestSql:='0';
  if Op=MoveCard then DestSql:=ListSql(Destination);
  Rows:=Db.Query('SELECT ('+Permission+'),('+SourceSql+'),('+DestSql+');');
  if (Length(Rows)<>1) or (Length(Rows[0])<>3) then Exit;
  // Only unrestricted board editors reach these operations in WeLite.
  // Assigned-only writers never inherit full-list or bulk mutation rights.
  F:=Default(TFacts);
  if Rows[0][0]='1' then
  begin
    F.LiveBoard:=True; F.ActiveGrant:=True; F.Role:=Editor;
    F.CardPermission:=True; F.AllCardsAllowed:=True;
  end;
  F.SourceListPermission:=Rows[0][1]='1';
  F.DestinationListPermission:=Rows[0][2]='1';
  Result:=F.SourceListPermission and Allows(Op,F);
  if not Result then Exit;
  Guard:='('+Permission+') AND ('+SourceSql+')';
  if Op=MoveCard then Guard:=Guard+' AND ('+DestSql+')';
end;
end.
