unit wlaccess;
{$mode objfpc}{$H+}
interface
uses SysUtils, Classes, wldb;
function BoardCanRead(Db: TWLDb; const UserId, BoardId: string): Boolean;
function BoardCanManageMembers(Db:TWLDb; const UserId,BoardId:string):Boolean;
function BoardCanExport(Db:TWLDb; const UserId,BoardId:string):Boolean;
function BoardCanWrite(Db: TWLDb; const UserId, BoardId: string): Boolean;
function BoardSelectionAllowed(Db: TWLDb; const UserId, BoardId: string; Params: TStrings): Boolean;
function SafeReturnPath(const Value: string): string;
implementation
uses wlsec;

function BoardFacts(Db: TWLDb; const UserId, BoardId: string): TFacts;
var B, U, M: TWLRows;
begin
  Result:=Default(TFacts);
  if (BoardId='') or (Pos(#0,BoardId+UserId)>0) then Exit;
  B:=Db.Query('SELECT permission FROM boards WHERE id='+QuotedStr(BoardId)+' AND archived=0;');
  if Length(B)<>1 then Exit;
  Result.LiveBoard:=True;
  U:=Db.Query('SELECT isAdmin FROM users WHERE id='+QuotedStr(UserId)+' AND loginDisabled=0;');
  Result.VisibleBoard:=(B[0][0]='public') or ((B[0][0]='instance') and (UserId<>'') and (Length(U)=1));
  if (UserId='') or (Length(U)<>1) then Exit;
  if U[0][0]='1' then
  begin Result.Role:=Manager;Result.ActiveGrant:=True;Exit;end;
  M:=Db.Query('SELECT COALESCE(isReadOnly,0),COALESCE(isCommentOnly,0),'+
    'COALESCE(isReadAssignedOnly,0),COALESCE(isCommentAssignedOnly,0),'+
    'COALESCE(isNormalAssignedOnly,0),COALESCE(isWorker,0),COALESCE(isAdmin,0) FROM board_members WHERE boardId='+
    QuotedStr(BoardId)+' AND userId='+QuotedStr(UserId)+' AND isActive=1;');
  if Length(M)=0 then Exit;
  Result.VisibleBoard:=False;
  if Length(M)<>1 then Exit;
  Result.ActiveGrant:=True;
  if (M[0][2]<>'0') or (M[0][3]<>'0') then Result.Role:=AssignedReader
  else if M[0][4]<>'0' then
  begin
    Result.Role:=AssignedReader;
    if (M[0][4]='1') and (M[0][0]='0') and (M[0][1]='0') and (M[0][5]='0') then
      Result.Role:=AssignedEditor;
  end
  else if (M[0][0]<>'0') or (M[0][1]<>'0') or (M[0][5]<>'0') then Result.Role:=Reader
  else if M[0][6]='1' then Result.Role:=Manager
  else Result.Role:=Editor;
end;

function BoardCanRead(Db: TWLDb; const UserId, BoardId: string): Boolean;
begin Result:=Allows(ReadBoard,BoardFacts(Db,UserId,BoardId));end;
function BoardCanManageMembers(Db:TWLDb; const UserId,BoardId:string):Boolean;
begin
  Result:=Allows(ManageMembers,BoardFacts(Db,UserId,BoardId));
end;
function BoardCanExport(Db:TWLDb; const UserId,BoardId:string):Boolean;
var F:TFacts;
begin
  F:=BoardFacts(Db,UserId,BoardId);
  // A visibility grant can supply read access to a non-member. A limited
  // member must never fall back to visibility, even on a public board.
  if (F.Role=NoRole) and F.VisibleBoard then
  begin
    F.Role:=Reader;
    F.ActiveGrant:=True;
  end;
  F.AllCardsAllowed:=F.Role in [Reader,Editor,Manager];
  Result:=Allows(ExportBoard,F);
end;
function BoardCanWrite(Db: TWLDb; const UserId, BoardId: string): Boolean;
begin Result:=Allows(WriteBoard,BoardFacts(Db,UserId,BoardId));end;
function BoardSelectionAllowed(Db: TWLDb; const UserId, BoardId: string; Params: TStrings): Boolean;
var i: Integer; TableName, Id: string; R: TWLRows;
begin
  Result:=False;
  if (Params=nil) or not BoardCanWrite(Db,UserId,BoardId) then Exit;
  for i:=0 to Params.Count-1 do
  begin
    case LowerCase(Params.Names[i]) of
      'sel_card': TableName:='cards';
      'sel_list': TableName:='lists';
      'sel_swimlane': TableName:='swimlanes';
    else Continue;
    end;
    Id:=Params.ValueFromIndex[i];
    R:=Db.Query('SELECT id FROM '+TableName+' WHERE id='+QuotedStr(Id)+
      ' AND boardId='+QuotedStr(BoardId)+' AND archived=0;');
    if Length(R)=0 then Exit;
  end;
  Result:=True;
end;
function SafeReturnPath(const Value: string): string;
var i: Integer;
begin
  Result:='/';
  if (Value='') or (Value[1]<>'/') or (Copy(Value,1,2)='//') or (Pos('\',Value)>0) then Exit;
  for i:=1 to Length(Value) do if Ord(Value[i])<32 then Exit;
  Result:=Value;
end;
end.
