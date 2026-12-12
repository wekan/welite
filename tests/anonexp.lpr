program anonexp;
{$mode objfpc}{$H+}
uses fpjson,jsonparser,wlanon;
var Transfer,Aliases,Board:TJSONObject;
begin
  Transfer:=TJSONObject(GetJSON('{"settings":{"productGoal":"Ask @alice and @bob, mail a@alice","productOwnerId":"alice"},'+
    '"cards":[{"scrum":{"acceptanceCriteria":"Ask @bob","sprintId":"alice"}}],'+
    '"swimlanes":[{"scrum":{"purpose":"Ask @alice"}}],'+
    '"releases":[{"name":"Release @alice","updatedBy":"alice"}]}'));
  Aliases:=TJSONObject.Create(['alice','user1','bob','user2']);
  try
    AnonymizeScrumProse(Transfer,Aliases);
    if Transfer.FindPath('settings.productGoal').AsString<>'Ask @user1 and @user2, mail a@alice' then Halt(1);
    if Transfer.FindPath('settings.productOwnerId').AsString<>'alice' then Halt(2);
    if Transfer.Arrays['cards'].Objects[0].FindPath('scrum.acceptanceCriteria').AsString<>'Ask @user2' then Halt(3);
    if Transfer.Arrays['cards'].Objects[0].FindPath('scrum.sprintId').AsString<>'alice' then Halt(4);
    if Transfer.Arrays['swimlanes'].Objects[0].FindPath('scrum.purpose').AsString<>'Ask @user1' then Halt(5);
    if Transfer.Arrays['releases'].Objects[0].Get('name','')<>'Release @user1' then Halt(6);
    if Transfer.Arrays['releases'].Objects[0].Get('updatedBy','')<>'alice' then Halt(7);
  finally Aliases.Free;Transfer.Free;end;
  Board:=TJSONObject(GetJSON('{"cards":[{"title":"Ask @alice","flow":{"blocked":true,"blockedReason":"Waiting for @alice"},"requestedBy":"alice","assignedBy":"unknown","userId":"alice"}],'+
    '"subtaskItems":[{"title":"Ask @alice","parentId":"card-id"}],'+
    '"comments":[{"text":"Ask @alice"}],"scrumTransfer":{"settings":{"definitionOfReady":"Ask @alice"}}}'));
  Aliases:=TJSONObject.Create(['alice','user1']);
  try
    AnonymizeBoardProse(Board,Aliases);
    if Board.Arrays['cards'].Objects[0].Get('title','')<>'Ask @user1' then Halt(8);
    if Board.Arrays['cards'].Objects[0].FindPath('flow.blockedReason').AsString<>'Waiting for @user1' then Halt(19);
    if Board.Arrays['cards'].Objects[0].Get('requestedBy','')<>'user1' then Halt(9);
    if Board.Arrays['cards'].Objects[0].Get('assignedBy','')<>'unknown' then Halt(10);
    if Board.Arrays['cards'].Objects[0].Get('userId','')<>'alice' then Halt(11);
    if Board.Arrays['comments'].Objects[0].Get('text','')<>'Ask @user1' then Halt(12);
    if Board.FindPath('scrumTransfer.settings.definitionOfReady').AsString<>'Ask @user1' then Halt(13);
    if Board.Arrays['subtaskItems'].Objects[0].Get('title','')<>'Ask @user1' then Halt(18);
    if Board.Arrays['subtaskItems'].Objects[0].Get('parentId','')<>'card-id' then Halt(19);
  finally Aliases.Free;Board.Free;end;
  Board:=TJSONObject(GetJSON('{"users":[{"_id":"z","username":"bob"},{"_id":"a","username":"alice","profile":{"avatarUrl":"private"}}],'+
    '"comments":[{"text":"Ask @alice and @bob"}],'+
    '"customFields":[{"_id":"person","name":"Jira assignee","settings":{"dropdownItems":['+
    '{"openProjectHref":"/api/v3/users/1"},{"openProjectHref":"/api/v3/versions/2"}]}}],'+
    '"subtaskItems":[{"title":"Ask @alice","syncLastSource":{"jiraAssignee":"private"},'+
    '"customFields":[{"_id":"person","value":"private"},{"_id":"label","value":"keep"}]}]}'));
  try
    AnonymizeBoardUsers(Board);
    if Board.Arrays['users'].Objects[0].Get('username','')<>'user2' then Halt(14);
    if Board.Arrays['users'].Objects[1].Get('_id','')<>'a' then Halt(15);
    if Board.Arrays['users'].Objects[1].FindPath('profile.avatarUrl')<>nil then Halt(16);
    if Board.Arrays['comments'].Objects[0].Get('text','')<>'Ask @user1 and @user2' then Halt(17);
    if Board.Arrays['subtaskItems'].Objects[0].Find('syncLastSource')<>nil then Halt(20);
    if Board.Arrays['subtaskItems'].Objects[0].Arrays['customFields'].Count<>1 then Halt(21);
    if Board.Arrays['subtaskItems'].Objects[0].Arrays['customFields'].Objects[0].Get('_id','')<>'label' then Halt(22);
    if TJSONArray(Board.Arrays['customFields'].Objects[0].FindPath('settings.dropdownItems')).Objects[0].Find('openProjectHref')<>nil then Halt(23);
    if TJSONArray(Board.Arrays['customFields'].Objects[0].FindPath('settings.dropdownItems')).Objects[1].Get('openProjectHref','')<>'/api/v3/versions/2' then Halt(24);
  finally Board.Free;end;
  WriteLn('PASS: Board and Scrum exports rewrite prose and retain planning references');
end.
