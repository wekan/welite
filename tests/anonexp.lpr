program anonexp;
{$mode objfpc}{$H+}
uses fpjson,jsonparser,wlanon;
var Transfer,Aliases:TJSONObject;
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
  WriteLn('PASS: Scrum exports rewrite prose and retain planning references');
end.
