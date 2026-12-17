program tasklists;
{$mode objfpc}{$H+}
uses SysUtils,fpjson,jsonparser,wlh5;
var Calls:Integer; Bad:Boolean;
function Fetch(const Url,Header:string;out Body:string):Boolean;
begin
  Inc(Calls);
  if (Calls>3) or (Header<>'Authorization: Bearer synthetic') then Halt(1);
  case Url of
    'https://app.asana.com/api/1.0/workspaces?limit=100':
      if Bad then Body:='{"data":[{"gid":"../x"}],"next_page":null}'
      else Body:='{"data":[{"gid":"1"}],"next_page":null}';
    'https://app.asana.com/api/1.0/projects?workspace=1&archived=false&limit=100':
      Body:='{"data":[],"next_page":{"offset":"a&b","uri":"https://other.invalid"}}';
    'https://app.asana.com/api/1.0/projects?workspace=1&archived=false&limit=100&offset=a%26b':
      Body:='{"data":[{"gid":"1","name":"Work"}],"next_page":null}';
    'https://graph.microsoft.com/v1.0/me/planner/plans':
      if Bad then Body:='{"value":[],"@odata.nextLink":"https://other.invalid/"}'
      else Body:='{"value":[{"id":"1","title":"Work"}]}';
    'https://api.ticktick.com/open/v1/project':
      if Bad then Body:='[{"id":"1","name":"A"},{"id":"1","name":"B"}]'
      else Body:='[{"id":"1","name":"Work"},{"id":"2","name":"Old","closed":true}]';
    'https://api.todoist.com/api/v1/projects?limit=200':
      if Bad then Body:='{"results":[]}'
      else Body:='{"results":[{"id":"2","is_deleted":true}],"next_cursor":"a&b"}';
    'https://api.todoist.com/api/v1/projects?limit=200&cursor=a%26b':
      Body:='{"results":[{"id":"1","name":"Work"}],"next_cursor":null}';
    else begin WriteLn('Unexpected URL ',Url); Halt(2); end;
  end;
  Result:=True;
end;
procedure Check(const Provider:string; Invalid:Boolean);
var Args,Data:TJSONData; Answer:string;
begin
  Bad:=Invalid;
  Calls:=0;
  Args:=GetJSON('["'+Provider+'",{"token":"synthetic"}]');
  try
    if DiscoverTaskLists(Args,Answer,@Fetch)=Invalid then raise Exception.Create(Provider);
    if Invalid then Exit;
    Data:=GetJSON(Answer);
    try
      if (Data.FindPath('result').Count<>1) or (Data.FindPath('result[0].id').AsString<>'1') or
        (Data.FindPath('result[0].name').AsString<>'Work') then raise Exception.Create(Answer);
    finally Data.Free;end;
  finally Args.Free;end;
end;
var Provider:string;
begin
  for Provider in ['asana','plannerapi','ticktickapi','todoistapi'] do
  begin
    Check(Provider,False);
    Check(Provider,True);
    WriteLn('PASS ',Provider);
  end;
end.
