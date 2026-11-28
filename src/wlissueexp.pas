unit wlissueexp;

{$mode objfpc}{$H+}{$CODEPAGE UTF8}

interface

uses fpjson;

function GitIssueExport(Board:TJSONObject):string;

implementation

uses RegExpr;

function GitIssueExport(Board:TJSONObject):string;
var Issues, Cards, Labels, People, Lists, Comments, Assignees, Tags, Replies:TJSONArray;
  LabelNames, UserNames, ListNames, Issue, Card, Entry, Reply:TJSONObject;
  Values, Value:TJSONData;
  ClosedList:TRegExpr;
  Closed:Boolean;
  I,J:Integer;
  Key, Name, Text, EstimateID:string;
  Estimate:Double;

  procedure IndexNames(Source:TJSONArray; const Field:string; Target:TJSONObject);
  var K:Integer; Row:TJSONObject;
  begin
    if Source=nil then Exit;
    for K:=0 to Source.Count-1 do
    begin
      Row:=Source.Objects[K];
      if not Row.Get('archived',False) then
        Target.Add(Row.Get('_id',''),Row.Get(Field,''));
    end;
  end;

  procedure CopyDate(FromRow, ToRow:TJSONObject; const FromKey, ToKey:string);
  var DateText:string;
  begin
    DateText:=FromRow.Get(FromKey,'');
    if DateText<>'' then ToRow.Add(ToKey,DateText);
  end;

begin
  Issues:=TJSONArray.Create;
  LabelNames:=TJSONObject.Create;
  UserNames:=TJSONObject.Create;
  ListNames:=TJSONObject.Create;
  ClosedList:=TRegExpr.Create('(?i)done|closed|complete|archiv|finished');
  try
    Cards:=Board.Arrays['cards']; Comments:=Board.Arrays['comments'];
    Labels:=Board.Get('labels',TJSONArray(nil)); People:=Board.Arrays['users']; Lists:=Board.Arrays['lists'];
    IndexNames(Labels,'name',LabelNames);
    IndexNames(People,'username',UserNames);
    IndexNames(Lists,'title',ListNames);
    EstimateID:='';
    Values:=Board.Find('customFields');
    if Values is TJSONArray then for I:=0 to Values.Count-1 do
    begin
      Entry:=TJSONArray(Values).Objects[I];
      if Entry.Get('name','')='Time estimate (hours)' then
      begin EstimateID:=Entry.Get('_id',''); Break; end;
    end;
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      Key:=Card.Get('listId','');
      if Card.Get('archived',False) or (ListNames.Find(Key)=nil) then Continue;
      Closed:=ClosedList.Exec(ListNames.Get(Key,''));
      Tags:=TJSONArray.Create;
      Issue:=TJSONObject.Create(['title',Card.Get('title',''),'body',Card.Get('description',''),'labels',Tags,'due_date',Card.Get('dueAt','')]);
      Issues.Add(Issue);
      if Closed then Issue.Add('state','closed') else Issue.Add('state','open');
      Values:=Card.Find('labelIds');
      if Values is TJSONArray then for J:=0 to Values.Count-1 do
      begin
        Name:=LabelNames.Get(Values.Items[J].AsString,'');
        if Name<>'' then Tags.Add(TJSONObject.Create(['name',Name]));
      end;
      Assignees:=TJSONArray.Create;
      for Key in ['assignees','members'] do
      begin
        Values:=Card.Find(Key);
        if Values is TJSONArray then for J:=0 to Values.Count-1 do
        begin
          Name:=UserNames.Get(Values.Items[J].AsString,'');
          if Name<>'' then Assignees.Add(TJSONObject.Create(['login',Name]));
        end;
      end;
      if Assignees.Count>0 then
      begin
        Issue.Add('assignee',Assignees.Items[0].Clone);
        Issue.Add('assignees',Assignees);
      end else Assignees.Free;
      Name:=UserNames.Get(Card.Get('userId',''),'');
      if Name<>'' then Issue.Add('user',TJSONObject.Create(['login',Name]));
      CopyDate(Card,Issue,'createdAt','created_at');
      if Closed then CopyDate(Card,Issue,'endAt','closed_at');
      Values:=Card.Find('customFields');
      if (EstimateID<>'') and (Values is TJSONArray) then for J:=0 to Values.Count-1 do
      begin
        Entry:=TJSONArray(Values).Objects[J];
        if Entry.Get('_id','')<>EstimateID then Continue;
        Value:=Entry.Find('value');
        if (Value<>nil) and (Value.JSONType=jtNumber) then
        begin
          Estimate:=Value.AsFloat;
          if (Estimate>0) and (Estimate<=2501999792983) then Issue.Add('time_estimate',Trunc(Estimate*3600+0.5));
        end;
        Break;
      end;
      Replies:=TJSONArray.Create;
      for J:=0 to Comments.Count-1 do
      begin
        Entry:=Comments.Objects[J];
        if Entry.Get('cardId','')<>Card.Get('_id','') then Continue;
        Text:=Entry.Get('text','');
        if Text='' then Continue;
        Reply:=TJSONObject.Create(['body',Text]);
        Replies.Add(Reply);
        Name:=UserNames.Get(Entry.Get('userId',''),'');
        if Name<>'' then Reply.Add('user',TJSONObject.Create(['login',Name]));
        CopyDate(Entry,Reply,'createdAt','created_at');
      end;
      if Replies.Count>0 then Issue.Add('comments_data',Replies) else Replies.Free;
    end;
    Result:=Issues.AsJSON;
  finally
    ClosedList.Free; ListNames.Free; UserNames.Free; LabelNames.Free; Issues.Free;
  end;
end;

end.
