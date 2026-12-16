unit wlkanbexp;

{$mode objfpc}{$H+}{$CODEPAGE UTF8}

interface

uses fpjson;

function KanboardExport(Board: TJSONObject): string;

implementation

uses SysUtils, Classes, wloutlineexp;

function KanboardExport(Board: TJSONObject): string;
var Doc, Names, People, Labels, Numbers, Fields, Source, Row, Task, ExtraFields, SprintNames, ReleaseNames: TJSONObject;
  Columns, Lanes, Tasks, Cards, Comments, Items, Checks, Tags, Subtasks, Notes, Definitions: TJSONArray;
  IDs, FieldValue: TJSONData;
  I,J,LinkID,Other: Integer;
  Seen, PlanningLines, ReleaseIds: TStringList;
  Key, Title, CardID, CheckID, Value, Description, PlanningLine: string;

  procedure ReadNames(const Collection, NameKey: string; Output: TJSONObject; Sink: TJSONArray; const ExportKey: string);
  var Entries:TJSONArray; Entry, Exported, Limit:TJSONObject; K:Integer; Name:string; LimitValue:Double;
  begin
    Entries:=Board.Get(Collection,TJSONArray(nil));
    if Entries=nil then Exit;
    for K:=0 to Entries.Count-1 do
    begin
      Entry:=Entries.Objects[K];
      if Entry.Get('archived',False) then Continue;
      Name:=Entry.Get(NameKey,'');
      Output.Add(Entry.Get('_id',''),Name);
      if Sink=nil then Continue;
      Exported:=TJSONObject.Create(['id',Entry.Get('_id',''),ExportKey,Name]);
      Sink.Add(Exported);
      if Collection<>'lists' then Continue;
      Limit:=Entry.Get('wipLimit',TJSONObject(nil));
      if Limit<>nil then
      begin
        if not Limit.Get('enabled',False) or Limit.Get('soft',False) then Continue;
        LimitValue:=Limit.Get('value',0.0);
      end
      else
      begin
        if (Entry.Get('wip_enabled',0)<>1) or (Entry.Get('wip_soft',0)<>0) then Continue;
        LimitValue:=Entry.Get('wip_value',0.0);
      end;
      if (LimitValue>=1) and (LimitValue<=9007199254740991.0) and
        (Trunc(LimitValue)=LimitValue) then Exported.Add('task_limit',Trunc(LimitValue));
    end;
  end;

  procedure CopyText(const Original, Exported: string);
  var Text:string;
  begin
    Text:=Source.Get(Original,'');
    if Text<>'' then Task.Add(Exported,Text);
  end;

  procedure Link(FromID, ToID:Integer; const LabelText, Opposite:string);
  var ForwardKey, ReverseKey:string;
    procedure AppendLink(Origin, Destination:Integer; const Caption:string);
    var Entry:TJSONObject; Links:TJSONArray;
    begin
      Entry:=Tasks.Objects[Origin-1];
      Links:=Entry.Get('links',TJSONArray(nil));
      if Links=nil then
      begin
        Links:=TJSONArray.Create;
        Entry.Add('links',Links);
      end;
      Inc(LinkID);
      Links.Add(TJSONObject.Create(['id',LinkID,'task_id',Destination,'label',Caption]));
    end;
  begin
    if (ToID=0) or (FromID=ToID) then Exit;
    ForwardKey:=IntToStr(FromID)+'>'+IntToStr(ToID)+':'+LabelText;
    ReverseKey:=IntToStr(ToID)+'>'+IntToStr(FromID)+':'+Opposite;
    if Seen.IndexOf(ForwardKey)>=0 then Exit;
    Seen.Add(ForwardKey);
    Seen.Add(ReverseKey);
    AppendLink(FromID,ToID,LabelText);
    AppendLink(ToID,FromID,Opposite);
  end;

begin
  Columns:=TJSONArray.Create; Lanes:=TJSONArray.Create; Tasks:=TJSONArray.Create;
  Doc:=TJSONObject.Create(['board',TJSONObject.Create(['name',Board.Get('title','')]),
    'columns',Columns,'swimlanes',Lanes,'tasks',Tasks]);
  Names:=TJSONObject.Create; People:=TJSONObject.Create; Labels:=TJSONObject.Create;
  Numbers:=TJSONObject.Create;
  Fields:=TJSONObject.Create;
  SprintNames:=ExportSprintNames(Board);
  ReleaseNames:=ExportTextReleaseNames(Board);
  PlanningLines:=TStringList.Create;
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  Seen:=TStringList.Create;
  Seen.Sorted:=True;
  try
    ReadNames('lists','title',Names,Columns,'title');
    ReadNames('swimlanes','title',Names,Lanes,'name');
    ReadNames('users','username',People,nil,'');
    ReadNames('labels','name',Labels,nil,'');
    ReadNames('customFields','name',Fields,nil,'');
    Definitions:=Board.Get('customFields',TJSONArray(nil));
    Cards:=Board.Arrays['cards']; Comments:=Board.Arrays['comments'];
    Items:=Board.Arrays['checklistItems']; Checks:=Board.Arrays['checklists'];
    for I:=0 to Cards.Count-1 do
    begin
      Source:=Cards.Objects[I];
      Key:=Source.Get('listId','');
      if Source.Get('archived',False) or (Names.Find(Key)=nil) then Continue;
      CardID:=Source.Get('_id','');
      Tags:=TJSONArray.Create;
      Task:=TJSONObject.Create(['id',Tasks.Count+1,'title',Source.Get('title',''),
        'description',Source.Get('description',''),'column_id',Key,'column_name',Names.Get(Key,''),
        'swimlane_id',Source.Get('swimlaneId',''),'swimlane_name',Names.Get(Source.Get('swimlaneId',''),''),'date_due',Source.Get('dueAt',''),'tags',Tags]);
      Tasks.Add(Task);
      Numbers.Add(CardID,Tasks.Count);
      CopyText('startAt','date_started');
      CopyText('endAt','date_completed');
      CopyText('createdAt','date_creation');
      Value:=People.Get(Source.Get('userId',''),'');
      if Value<>'' then Task.Add('creator_username',Value);
      for Key in ['assignees','members'] do
      begin
        IDs:=Source.Find(Key);
        if not (IDs is TJSONArray) or (IDs.Count=0) then Continue;
        Value:=People.Get(IDs.Items[0].AsString,'');
        if Value<>'' then begin Task.Add('owner_username',Value); Break; end;
      end;
      IDs:=Source.Find('labelIds');
      if IDs is TJSONArray then
        for J:=0 to IDs.Count-1 do
        begin
          Title:=Labels.Get(IDs.Items[J].AsString,'');
          if Title<>'' then Tags.Add(Title);
        end;
      Subtasks:=TJSONArray.Create; Notes:=TJSONArray.Create;
      for J:=0 to Items.Count-1 do
      begin
        Row:=Items.Objects[J];
        if Row.Get('cardId','')<>CardID then Continue;
        CheckID:=Row.Get('checklistId','');
        if CheckID='' then Continue;
        if Row.Get('isFinished',False) then
          Subtasks.Add(TJSONObject.Create(['title',Row.Get('title',''),'status',2]))
        else
          Subtasks.Add(TJSONObject.Create(['title',Row.Get('title',''),'status',0]));
      end;
      if (Checks.Count>0) and (Subtasks.Count>0) then Task.Add('subtasks',Subtasks) else Subtasks.Free;
      for J:=0 to Comments.Count-1 do
      begin
        Row:=Comments.Objects[J];
        if Row.Get('cardId','')<>CardID then Continue;
        Notes.Add(TJSONObject.Create(['comment',Row.Get('text',''),'username',People.Get(Row.Get('userId',''),''),
          'date_creation',Row.Get('createdAt','')]));
      end;
      if Notes.Count>0 then Task.Add('comments',Notes) else Notes.Free;
      if Source.Get('spentTime',0.0)>0 then Task.Add('time_spent',Source.Get('spentTime',0.0));
      Value:=Source.Get('color','');
      case Value of
        'gray':Value:='grey'; 'saddlebrown':Value:='brown'; 'crimson':Value:='deep_orange';
        'black':Value:='dark_grey'; 'paleturquoise':Value:='teal'; 'sky':Value:='cyan';
        'darkgreen':Value:='light_green'; 'gold':Value:='amber';
        'yellow','blue','green','purple','red','orange','pink','lime':;
        else Value:='';
      end;
      if Value<>'' then Task.Add('color_id',Value);
      if Source.Get('endAt','')='' then
      begin
        Value:=Source.Get('recurrenceInterval','');
        case Value of
          'daily','weekly','monthly':
            begin
              Task.Add('recurrence_status',1);
              Task.Add('recurrence_trigger',0);
              if Value='weekly' then Task.Add('recurrence_factor',7) else Task.Add('recurrence_factor',1);
              if Value='monthly' then Task.Add('recurrence_timeframe',1) else Task.Add('recurrence_timeframe',0);
            end;
        end;
      end;
      IDs:=Source.Find('customFields');
      if IDs is TJSONArray then for J:=0 to IDs.Count-1 do
      begin
        Row:=TJSONArray(IDs).Objects[J];
        Value:=Fields.Get(Row.Get('_id',''),'');
        FieldValue:=Row.Find('value');
        if FieldValue=nil then Continue;
        case Value of
          'Time estimate (hours)','Score':
            if (FieldValue.JSONType=jtNumber) and (FieldValue.AsFloat>0) then
            begin
              if Value='Score' then Key:='score' else Key:='time_estimated';
              if Task.Find(Key)=nil then Task.Add(Key,FieldValue.Clone);
            end;
          'Reference':
            if (FieldValue.JSONType in [jtString,jtNumber]) and (FieldValue.AsString<>'') and
              (Task.Find('reference')=nil) then Task.Add('reference',FieldValue.AsString);
        end;
      end;
      if Definitions<>nil then
      begin
        ExtraFields:=ExportCardFields(Source,Definitions);
        try
          Description:=Task.Get('description','');
          for J:=0 to ExtraFields.Count-1 do
          begin
            Key:=ExtraFields.Names[J];
            if (Key='Time estimate (hours)') or (Key='Score') or (Key='Reference') then Continue;
            if Description<>'' then Description:=Description+#10;
            Description:=Description+Key+': '+ExtraFields.Items[J].AsString;
          end;
          Task.Strings['description']:=Description;
        finally ExtraFields.Free; end;
      end;
      PlanningLines.Clear;
      AddTextPlanning(PlanningLines,Source,SprintNames,ReleaseNames,ReleaseIds,'');
      Description:=Task.Get('description','');
      for PlanningLine in PlanningLines do
      begin
        if Description<>'' then Description:=Description+#10;
        Description:=Description+PlanningLine;
      end;
      Task.Strings['description']:=Description;
    end;
    LinkID:=0;
    for I:=0 to Cards.Count-1 do
    begin
      Source:=Cards.Objects[I];
      Other:=Numbers.Get(Source.Get('_id',''),0);
      if Other=0 then Continue;
      Link(Other,Numbers.Get(Source.Get('parentId',''),0),'is a child of','is a parent of');
      IDs:=Source.Find('cardDependencies');
      if IDs is TJSONArray then for J:=0 to IDs.Count-1 do
      begin
        Row:=TJSONArray(IDs).Objects[J];
        Key:=Row.Get('cardId','');
        case Row.Get('type','') of
          'blocks':Link(Other,Numbers.Get(Key,0),'blocks','is blocked by');
          'is-blocked-by':Link(Other,Numbers.Get(Key,0),'is blocked by','blocks');
          'duplicates':Link(Other,Numbers.Get(Key,0),'duplicates','is duplicated by');
          'is-duplicated-by':Link(Other,Numbers.Get(Key,0),'is duplicated by','duplicates');
          'fixes':Link(Other,Numbers.Get(Key,0),'fixes','is fixed by');
          'is-fixed-by':Link(Other,Numbers.Get(Key,0),'is fixed by','fixes');
          else Link(Other,Numbers.Get(Key,0),'relates to','relates to');
        end;
      end;
    end;
    Result:=Doc.AsJSON;
  finally
    Seen.Free; Numbers.Free; ReleaseIds.Free; PlanningLines.Free; ReleaseNames.Free; SprintNames.Free; Fields.Free; Labels.Free; People.Free; Names.Free; Doc.Free;
  end;
end;

end.
