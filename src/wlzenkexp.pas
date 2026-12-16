unit wlzenkexp;

{$mode objfpc}{$H+}{$CODEPAGE UTF8}

interface

uses fpjson;

function ZenkitExport(Board:TJSONObject):string;

implementation

uses Classes, wloutlineexp;

function ZenkitExport(Board:TJSONObject):string;
var Output, StagesById, UserNames, LabelNames, Definitions, Card, Task, Row, Fields, Definition, Settings, SprintNames,ReleaseNames:TJSONObject;
  PlanningLines,ReleaseIds:TStringList; Description,PlanningLine:string;
  Stages, Tasks, Cards, Comments, Checks, Items, Tags, People, Notes, Checklists, Entries, Choices, Mapped:TJSONArray;
  Values, Value:TJSONData;
  I,J,K:Integer;
  Id, Key, Name, CheckId:string;

  procedure IndexNames(const Collection, PropertyName:string; Index:TJSONObject);
  var Source:TJSONArray; Entry:TJSONObject; Position:Integer;
  begin
    Source:=Board.Get(Collection,TJSONArray(nil));
    if Source=nil then Exit;
    for Position:=0 to Source.Count-1 do
    begin
      Entry:=Source.Objects[Position];
      if Entry.Get('archived',False) then Continue;
      Name:=Entry.Get(PropertyName,'');
      if Collection='customFields' then Index.Add(Entry.Get('_id',''),Entry.Clone)
      else Index.Add(Entry.Get('_id',''),Name);
      if Collection='lists' then Stages.Add(TJSONObject.Create(['name',Name]));
    end;
  end;

  procedure CopyText(const FromKey,ToKey:string);
  var Text:string;
  begin
    Text:=Card.Get(FromKey,'');
    if Text<>'' then Task.Add(ToKey,Text);
  end;

  function ExportField(Value:TJSONData; Choices:TJSONArray):TJSONData;
  var OptionIndex:Integer; Choice:TJSONObject;
  begin
    if (Value.JSONType=jtString) and (Choices<>nil) then
      for OptionIndex:=0 to Choices.Count-1 do
      begin
        Choice:=Choices.Objects[OptionIndex];
        if Choice.Get('_id','')=Value.AsString then Exit(TJSONString.Create(Choice.Get('name','')));
      end;
    Result:=Value.Clone;
  end;

begin
  Stages:=TJSONArray.Create; Tasks:=TJSONArray.Create;
  Output:=TJSONObject.Create(['title',Board.Get('title',''),'stages',Stages,'items',Tasks]);
  StagesById:=TJSONObject.Create; UserNames:=TJSONObject.Create;
  LabelNames:=TJSONObject.Create; Definitions:=TJSONObject.Create;
  SprintNames:=ExportSprintNames(Board);
  ReleaseNames:=ExportTextReleaseNames(Board);
  PlanningLines:=TStringList.Create;
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  try
    IndexNames('lists','title',StagesById); IndexNames('users','username',UserNames);
    IndexNames('labels','name',LabelNames); IndexNames('customFields','name',Definitions);
    Cards:=Board.Arrays['cards']; Comments:=Board.Arrays['comments'];
    Checks:=Board.Arrays['checklists']; Items:=Board.Arrays['checklistItems'];
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I]; Id:=Card.Get('_id',''); Key:=Card.Get('listId','');
      if Card.Get('archived',False) or (StagesById.Find(Key)=nil) then Continue;
      Tags:=TJSONArray.Create;
      Description:=Card.Get('description','');
      PlanningLines.Clear;
      AddTextPlanning(PlanningLines,Card,SprintNames,ReleaseNames,ReleaseIds,'');
      for PlanningLine in PlanningLines do
      begin
        if Description<>'' then Description:=Description+#10;
        Description:=Description+PlanningLine;
      end;
      Task:=TJSONObject.Create(['id',Id,'title',Card.Get('title',''),'description',Description,
        'stage_name',StagesById.Get(Key,''),'tags',Tags]);
      Tasks.Add(Task);
      CopyText('dueAt','due'); CopyText('startAt','start'); CopyText('createdAt','created_at');
      CopyText('parentId','parent_id');
      Values:=Card.Find('labelIds');
      if Values is TJSONArray then for J:=0 to Values.Count-1 do
      begin
        Name:=LabelNames.Get(Values.Items[J].AsString,'');
        if Name<>'' then Tags.Add(Name);
      end;
      People:=TJSONArray.Create;
      for Key in ['assignees','members'] do
      begin
        Values:=Card.Find(Key);
        if Values is TJSONArray then for J:=0 to Values.Count-1 do
        begin
          Name:=UserNames.Get(Values.Items[J].AsString,'');
          if Name<>'' then People.Add(Name);
        end;
      end;
      if People.Count>0 then Task.Add('assignees',People) else People.Free;
      Fields:=TJSONObject.Create;
      Values:=Card.Find('customFields');
      if Values is TJSONArray then for J:=0 to Values.Count-1 do
      begin
        Row:=TJSONArray(Values).Objects[J];
        Definition:=Definitions.Get(Row.Get('_id',''),TJSONObject(nil));
        Value:=Row.Find('value');
        if (Definition=nil) or (Value=nil) or not (Value.JSONType in [jtString,jtNumber,jtBoolean,jtArray]) then Continue;
        Name:=Definition.Get('name','');
        if (Name='') or (Fields.Find(Name)<>nil) then Continue;
        Settings:=Definition.Get('settings',TJSONObject(nil));
        Choices:=nil;
        if Settings<>nil then Choices:=Settings.Get('dropdownItems',TJSONArray(nil));
        if Value is TJSONArray then
        begin
          Mapped:=TJSONArray.Create;
          Fields.Add(Name,Mapped);
          for K:=0 to Value.Count-1 do Mapped.Add(ExportField(Value.Items[K],Choices));
        end else Fields.Add(Name,ExportField(Value,Choices));
      end;
      if Fields.Count>0 then Task.Add('fields',Fields) else Fields.Free;
      Checklists:=TJSONArray.Create;
      for J:=0 to Checks.Count-1 do
      begin
        Row:=Checks.Objects[J];
        if Row.Get('cardId','')<>Id then Continue;
        CheckId:=Row.Get('_id','');
        Entries:=TJSONArray.Create;
        Checklists.Add(TJSONObject.Create(['name',Row.Get('title',''),'items',Entries]));
        for K:=0 to Items.Count-1 do
        begin
          Row:=Items.Objects[K];
          if (Row.Get('cardId','')=Id) and (Row.Get('checklistId','')=CheckId) then
            Entries.Add(TJSONObject.Create(['text',Row.Get('title',''),'checked',Row.Get('isFinished',False)]));
        end;
      end;
      if Checklists.Count>0 then Task.Add('checklists',Checklists) else Checklists.Free;
      Notes:=TJSONArray.Create;
      for J:=0 to Comments.Count-1 do
      begin
        Row:=Comments.Objects[J];
        if Row.Get('cardId','')=Id then Notes.Add(TJSONObject.Create(['text',Row.Get('text',''),
          'author',UserNames.Get(Row.Get('userId',''),''),'date',Row.Get('createdAt','')]));
      end;
      if Notes.Count>0 then Task.Add('comments',Notes) else Notes.Free;
    end;
    Result:=Output.AsJSON;
  finally
    ReleaseIds.Free; PlanningLines.Free; ReleaseNames.Free; SprintNames.Free; Definitions.Free; LabelNames.Free; UserNames.Free; StagesById.Free; Output.Free;
  end;
end;

end.
