unit wlanon;
{$mode objfpc}{$H+}
interface
uses fpjson;

function RewriteMentions(const Text:string; Aliases:TJSONObject):string;

procedure AnonymizeScrumProse(Transfer:TJSONObject; Aliases:TJSONObject);
procedure AnonymizeBoardProse(Board,Aliases:TJSONObject);
procedure RemoveImportedPeople(Board:TJSONObject);
procedure AnonymizeBoardUsers(Board:TJSONObject; WrikeWorkflow:TJSONObject=nil);

implementation
uses Classes,SysUtils;

function RewriteMentions(const Text:string; Aliases:TJSONObject):string;
const WordChars=['a'..'z','A'..'Z','0'..'9','_'];
  NameChars=WordChars+['.','-'];
var I,J,Start:SizeInt; Alias:TJSONData;
begin
  Result:='';I:=1;Start:=1;
  while I<=Length(Text) do
  begin
    if (Text[I]='@') and ((I=1) or not (Text[I-1] in (WordChars+['@']))) then
    begin
      J:=I+1;
      while (J<=Length(Text)) and (Text[J] in NameChars) do Inc(J);
      if J>I+1 then
      begin
        Alias:=Aliases.Find(Copy(Text,I+1,J-I-1));
        if Alias is TJSONString then
        begin
          Result:=Result+Copy(Text,Start,I-Start+1)+Alias.AsString;
          Start:=J;
        end;
        I:=J;
        Continue;
      end;
    end;
    Inc(I);
  end;
  Result:=Result+Copy(Text,Start,MaxInt);
end;

procedure AnonymizeScrumProse(Transfer:TJSONObject; Aliases:TJSONObject);
  procedure Rewrite(Obj:TJSONData;const Keys:array of string);
  var Key:string; Value:TJSONData;
  begin
    if not (Obj is TJSONObject) then Exit;
    for Key in Keys do
    begin
      Value:=TJSONObject(Obj).Find(Key);
      if Value is TJSONString then Value.AsString:=RewriteMentions(Value.AsString,Aliases);
    end;
  end;

  procedure RewriteRows(const Key,Child:string;const Fields:array of string);
  var Rows,Row:TJSONData; I:Integer;
  begin
    Rows:=Transfer.Find(Key);
    if not (Rows is TJSONArray) then Exit;
    for I:=0 to Rows.Count-1 do
    begin
      Row:=Rows.Items[I];
      if (Child<>'') and (Row is TJSONObject) then Row:=TJSONObject(Row).Find(Child);
      Rewrite(Row,Fields);
    end;
  end;

var Key:string;
begin
  Rewrite(Transfer.Find('settings'),['productGoal','definitionOfDone','definitionOfReady']);
  Rewrite(Transfer.Find('scrum'),['productGoal','definitionOfDone','definitionOfReady']);
  RewriteRows('cards','scrum',['issueType','acceptanceCriteria']);
  RewriteRows('swimlanes','scrum',['purpose']);
  for Key in ['sprints','releases','events','scrumSprints','scrumReleases'] do
    RewriteRows(Key,'',['name','goal','notes','cancellationReason']);
end;
procedure AnonymizeBoardProse(Board,Aliases:TJSONObject);
const CardText:array[0..2] of string=('title','description','environment');
  CardIdentities:array[0..1] of string=('requestedBy','assignedBy');
var Rows,Value,Alias:TJSONData; Row:TJSONObject; Key,Collection:string; I:Integer;
begin
  Value:=Board.Find('description');
  if Value is TJSONString then Value.AsString:=RewriteMentions(Value.AsString,Aliases);
  for Collection in ['cards','subtaskItems'] do
  begin
    Rows:=Board.Find(Collection);
    if Rows is TJSONArray then
      for I:=0 to Rows.Count-1 do
        if Rows.Items[I] is TJSONObject then
        begin
          Row:=TJSONObject(Rows.Items[I]);
          Value:=Row.FindPath('flow.blockedReason');
          if Value is TJSONString then Value.AsString:=RewriteMentions(Value.AsString,Aliases);
          for Key in CardText do
          begin
            Value:=Row.Find(Key);
            if Value is TJSONString then Value.AsString:=RewriteMentions(Value.AsString,Aliases);
          end;
          for Key in CardIdentities do
          begin
            Value:=Row.Find(Key);
            if not (Value is TJSONString) then Continue;
            Alias:=Aliases.Find(Value.AsString);
            if Alias is TJSONString then Value.AsString:=Alias.AsString;
          end;
        end;
  end;
  Rows:=Board.Find('comments');
  if Rows is TJSONArray then
    for I:=0 to Rows.Count-1 do
      if Rows.Items[I] is TJSONObject then
      begin
        TJSONObject(Rows.Items[I]).Delete('openProjectJournal');
        TJSONObject(Rows.Items[I]).Delete('openProjectActivityDetailLengths');
        Value:=TJSONObject(Rows.Items[I]).Find('text');
        if Value is TJSONString then Value.AsString:=RewriteMentions(Value.AsString,Aliases);
      end;
  Rows:=Board.Find('jiraWorklogs');
  if Rows is TJSONArray then
    for I:=0 to Rows.Count-1 do
      if Rows.Items[I] is TJSONObject then
      begin
        Value:=TJSONObject(Rows.Items[I]).Find('note');
        if Value is TJSONString then Value.AsString:=RewriteMentions(Value.AsString,Aliases);
      end;
  AnonymizeScrumProse(Board,Aliases);
  Value:=Board.Find('scrumTransfer');
  if Value is TJSONObject then AnonymizeScrumProse(TJSONObject(Value),Aliases);
end;
procedure RemoveImportedPeople(Board:TJSONObject);
var Fields,Cards,Values,Options:TJSONData; Field,Card:TJSONObject; Ids:TStringList; I,J:Integer; Collection,Href:string;
begin
  Fields:=Board.Find('customFields');
  Ids:=TStringList.Create;
  try
    Ids.CaseSensitive:=True;
    if Fields is TJSONArray then
      for I:=0 to Fields.Count-1 do
      begin
        Field:=TJSONArray(Fields).Objects[I];
        case Field.Get('name','') of
          'Jira assignee','Jira reporter','OpenProject author name',
          'OpenProject assignee reference','OpenProject responsible reference','OpenProject source revisions':
            Ids.Add(Field.Get('_id',''));
        end;
        Options:=Field.FindPath('settings.dropdownItems');
        if Options is TJSONArray then
          for J:=0 to Options.Count-1 do
            if Options.Items[J] is TJSONObject then
            begin
              Href:=TJSONArray(Options).Objects[J].Get('openProjectHref','');
              if (Pos('/api/v3/users/',Href)=1) or (Pos('/api/v3/groups/',Href)=1) or
                (Pos('/api/v3/placeholder_users/',Href)=1) then
                TJSONArray(Options).Objects[J].Delete('openProjectHref');
            end;
      end;
    for Collection in ['cards','subtaskItems'] do
    begin
      Cards:=Board.Find(Collection);
      if not (Cards is TJSONArray) then Continue;
      for I:=0 to Cards.Count-1 do
      begin
        Card:=TJSONArray(Cards).Objects[I];
        Card.Delete('syncLastSource');
        Values:=Card.Find('customFields');
        if Values is TJSONArray then
          for J:=Values.Count-1 downto 0 do
            if Ids.IndexOf(TJSONArray(Values).Objects[J].Get('_id',''))>=0 then TJSONArray(Values).Delete(J);
      end;
    end;
  finally Ids.Free;end;
end;

procedure AnonymizeBoardUsers(Board:TJSONObject; WrikeWorkflow:TJSONObject=nil);
var Users:TJSONData; User,Workflow,Status:TJSONObject; Ordered:TStringList; Aliases:TJSONObject;
  I,J:Integer; Id,Name,LabelText:string;
begin
  RemoveImportedPeople(Board);
  Users:=Board.Find('users');
  if not (Users is TJSONArray) then Exit;
  Ordered:=TStringList.Create;
  Aliases:=TJSONObject.Create;
  try
    Ordered.CaseSensitive:=True;
    Ordered.Sorted:=True;
    for I:=0 to Users.Count-1 do
    begin
      User:=TJSONArray(Users).Objects[I];
      Id:=User.Get('_id','');
      if Id='' then raise EConvertError.Create('Missing export user ID');
      Ordered.AddObject(Id,User);
    end;
    for I:=0 to Ordered.Count-1 do
    begin
      User:=TJSONObject(Ordered.Objects[I]);
      LabelText:='user'+IntToStr(I+1);
      Name:=User.Get('username','');
      if (Name<>'') and (Aliases.Find(Name)=nil) then Aliases.Add(Name,LabelText);
      User.Delete('username');User.Add('username',LabelText);
      User.Delete('profile');User.Add('profile',TJSONObject.Create(['fullname',LabelText,'initials','U'+IntToStr(I+1)]));
    end;
    AnonymizeBoardProse(Board,Aliases);
    if WrikeWorkflow<>nil then
    begin
      for I:=0 to Board.Arrays['lists'].Count-1 do
      begin
        Status:=Board.Arrays['lists'].Objects[I];
        Status.Strings['title']:=RewriteMentions(Status.Get('title',''),Aliases);
      end;
      for I:=0 to WrikeWorkflow.Arrays['data'].Count-1 do
      begin
        Workflow:=WrikeWorkflow.Arrays['data'].Objects[I];
        Workflow.Strings['name']:=RewriteMentions(Workflow.Get('name',''),Aliases);
        for J:=0 to Workflow.Arrays['customStatuses'].Count-1 do
        begin
          Status:=Workflow.Arrays['customStatuses'].Objects[J];
          Status.Strings['name']:=RewriteMentions(Status.Get('name',''),Aliases);
        end;
      end;
    end;
  finally Aliases.Free;Ordered.Free;end;
end;
end.
