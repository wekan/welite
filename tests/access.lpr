program access;
{$mode objfpc}{$H+}
uses SysUtils, Classes, wldb, wlaccess, wlguard, wlsec, wlsjson;
var Db:TWLDb; P:TStringList; Guard,EditGuard:string; Rows:TWLRows;
procedure Check(B:Boolean; const Msg:string);
begin if not B then raise Exception.Create('FAIL: '+Msg); end;
begin
  Db:=TWLDb.Create(ParamStr(1)); P:=TStringList.Create;
  try
    Check(not BoardCanRead(Db,'','private'),'anonymous private');
    Check(BoardCanRead(Db,'','public'),'anonymous public');
    Check(not BoardCanWrite(Db,'','public'),'anonymous write');
    Check(BoardCanRead(Db,'editor','private'),'member read');
    Check(BoardCanWrite(Db,'editor','private'),'member write');
    Check(BoardCanRead(Db,'reader','private'),'reader read');
    Check(not BoardCanWrite(Db,'reader','private'),'reader write');
    Check(not BoardCanWrite(Db,'comment','private'),'comment write');
    Check(not BoardCanRead(Db,'assigned','private'),'assigned-only full-board read');
    Check(not BoardCanWrite(Db,'assigned','private'),'assigned-only full-board write');
    Check(not BoardCanRead(Db,'inactive','private'),'inactive member');
    Check(not BoardCanWrite(Db,'disabled','private'),'disabled admin');
    Check(BoardCanWrite(Db,'admin','private'),'admin write');
    Check(not BoardCanWrite(Db,'admin','missing'),'missing board');
    Check(not BoardCanWrite(Db,'admin','archived'),'archived board');
    Check(BoardCanManageMembers(Db,'admin','private'),'site administrator membership');
    Check(not BoardCanManageMembers(Db,'disabled','private'),'disabled administrator membership');
    Check(not BoardCanManageMembers(Db,'admin','archived'),'archived board membership');
    Check(not BoardCanManageMembers(Db,'editor','private'),'ordinary editor membership');
    Check(Db.Exec('UPDATE board_members SET isAdmin=1 WHERE userId=''editor'';'),'promote');
    Check(BoardCanManageMembers(Db,'editor','private'),'board administrator membership');
    Check(Db.Exec('UPDATE board_members SET isAdmin=0 WHERE userId=''editor'';'),'demote');
    Check(not BoardCanManageMembers(Db,'editor','private'),'revoked manager');
    Check(BoardCanExport(Db,'reader','private'),'reader can export');
    Check(not BoardCanExport(Db,'assigned','private'),'assigned cannot export');
    Check(not BoardCanExport(Db,'disabled','private'),'disabled cannot export');
    Check(not BoardCanExport(Db,'inactive','private'),'revoked cannot export');
    Check(not BoardCanExport(Db,'admin','archived'),'archived cannot export');
    Check(BoardCanExport(Db,'','public'),'public export');
    Check(Db.Exec('INSERT INTO board_members(boardId,userId,isActive,isNormalAssignedOnly) '+
      'VALUES(''public'',''assigned'',1,1);'),'limited public membership');
    Check(not BoardCanExport(Db,'assigned','public'),'public visibility cannot override assigned role');
    P.Add('sel_card=c');
    Check(BoardSelectionAllowed(Db,'editor','private',P),'own selection');
    P.Add('sel_card=foreign');
    Check(not BoardSelectionAllowed(Db,'editor','private',P),'mixed board selection');
    P.Clear; P.Add('sel_card=missing');
    Check(not BoardSelectionAllowed(Db,'editor','private',P),'missing selection');
    P.Clear; P.Add('sel_list=archlist');
    Check(not BoardSelectionAllowed(Db,'editor','private',P),'archived selection');
    Check(SafeReturnPath('//evil.example')='/','protocol-relative redirect');
    Check(SafeReturnPath('/\evil.example')='/','backslash redirect');
    Check(SafeReturnPath('/ok'+#13+#10+'Header: evil')='/','header injection');
    Check(SafeReturnPath('https://evil.example')='/','absolute redirect');
    Check(SafeReturnPath('/board?id=private')='/board?id=private','local redirect');
    Check(ListChange(Db,'editor','private','src','dest',MoveCard,Guard),'move allowed');
    Check(Db.Exec('UPDATE board_members SET isActive=0 WHERE userId=''editor'';'),'revoke');
    Rows:=Db.Query('SELECT ('+Guard+');');
    Check(Rows[0][0]='0','membership revoked after preflight');
    Check(Db.Exec('UPDATE board_members SET isActive=1 WHERE userId=''editor'';'),'reactivate');
    Check(not ListChange(Db,'editor','private','src','outside',MoveCard,Guard),'cross board');
    Check(not ListChange(Db,'editor','private','archlist','dest',MoveCard,Guard),'archived source');
    Check(not ListChange(Db,'assigned','private','src','',DeleteList,Guard),'assigned list deletion');
    Check(ListChange(Db,'editor','private','src','',DeleteList,Guard),'editor list deletion');
    Check(not ListChange(Db,'assigned','private','src','',WriteBoard,Guard),'assigned list edit');
    Check(not ListChange(Db,'reader','private','src','',WriteBoard,Guard),'reader list edit');
    Check(not ListChange(Db,'editor','private','outside','',WriteBoard,Guard),'foreign list edit');
    Check(not ListChange(Db,'editor','private','src','dest',WriteBoard,Guard),'unexpected destination');
    Check(ListChange(Db,'editor','private','archlist','',WriteBoard,Guard),'restore archived list');
    Check(ListChange(Db,'editor','private','src','',WriteBoard,Guard),'edit active list');
    Check(Db.Exec('UPDATE board_members SET isReadOnly=1 WHERE userId=''editor'';'),'downgrade');
    Rows:=Db.Query('SELECT ('+Guard+');');
    Check(Rows[0][0]='0','role downgraded before list update');
    Check(Db.Exec('UPDATE board_members SET isReadOnly=0 WHERE userId=''editor'';'),'restore writer');
    Check(Db.Exec('UPDATE cards SET listId=''src'' WHERE id=''c'';'+
      'UPDATE board_members SET isReadAssignedOnly=0,isNormalAssignedOnly=1 WHERE userId=''assigned'';'),'card fixture');
    Check(not CardChange(Db,'assigned','private','src','c',EditCard,True,Guard),'unassigned card');
    Check(Db.Exec('INSERT INTO card_assignees VALUES(''c'',''assigned'');'),'assign card');
    Check(not CardChange(Db,'assigned','private','src','c',EditCard,False,Guard),'full access required');
    Check(CardChange(Db,'assigned','private','src','c',EditCard,True,Guard),'assigned archive');
    Check(Db.Exec('DELETE FROM card_assignees WHERE cardId=''c'';'),'revoke assignment');
    Rows:=Db.Query('SELECT ('+Guard+');');
    Check(Rows[0][0]='0','assignment revoked before archive');
    Check(not CardChange(Db,'editor','private','dest','c',EditCard,False,Guard),'wrong list');
    Check(not CardChange(Db,'editor','private','src','foreign',EditCard,False,Guard),'wrong board');
    Check(not CardChange(Db,'editor','private','src','',EditCard,False,Guard),'empty card');
    Check(not CardChange(Db,'editor','private','src','c',WriteBoard,False,Guard),'wrong operation');
    Check(CardChange(Db,'editor','private','src','c',EditCard,False,Guard),'editor archive');
    Check(Db.Exec('UPDATE cards SET listId=''dest'' WHERE id=''c'';'),'move before archive');
    Rows:=Db.Query('SELECT ('+Guard+');');
    Check(Rows[0][0]='0','card moved before archive');
    {$IFNDEF WLDB_CLI}
    // Project the account through a view and use real typed list documents.
    Check(Db.Exec('ALTER TABLE users RENAME TO accounts; CREATE VIEW users AS SELECT * FROM accounts;'+
      'CREATE TABLE _ferretdb_collections(name TEXT,table_name TEXT);'+
      'INSERT INTO _ferretdb_collections VALUES(''lists'',''docs'');'+
      'CREATE TABLE docs(_ferretdb_sjson TEXT);'+
      'INSERT INTO docs VALUES('+QuotedStr(TypedDocument('{"_id":"src","boardId":"private"}','',''))+'),('+
      QuotedStr(TypedDocument('{"_id":"dest","boardId":"private"}','',''))+');'),'shared lists');
    Check(ListChange(Db,'editor','private','src','dest',MoveCard,Guard),'unlocked lists');
    Check(ListChange(Db,'editor','private','dest','',WriteBoard,EditGuard),'unlocked list edit');
    Check(Db.Exec('UPDATE docs SET _ferretdb_sjson='+QuotedStr(TypedDocument(
      '{"_id":"dest","boardId":"private","roleExceptions":{"normal":{"write":false}}}','',''))+
      ' WHERE json_extract(_ferretdb_sjson,''$._id'')=''dest'';'),'lock destination');
    Rows:=Db.Query('SELECT ('+Guard+');');
    Check(Rows[0][0]='0','destination locked after preflight');
    Rows:=Db.Query('SELECT ('+EditGuard+');');
    Check(Rows[0][0]='0','list locked before edit');
    Check(not ListChange(Db,'editor','private','dest','',WriteBoard,EditGuard),'locked list edit');
    Check(EditGuard='0','failed guard denies writes');
    Check(not CardChange(Db,'editor','private','dest','c',EditCard,False,Guard),'locked card archive');
    Check(not ListChange(Db,'editor','private','src','dest',MoveCard,Guard),'destination denied');
    Check(not ListChange(Db,'editor','private','dest','src',MoveCard,Guard),'source denied');
    Check(not ListChange(Db,'editor','private','dest','',DeleteList,Guard),'locked list deletion');
    {$ENDIF}
    Writeln('PASS: board read/write roles, item isolation and safe return URLs');
  finally P.Free; Db.Free; end;
end.
