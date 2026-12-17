unit wlasanaexp;

{$mode objfpc}{$H+}{$CODEPAGE UTF8}

interface

uses fpjson;

function AsanaExport(Board:TJSONObject):string;

implementation

uses RegExpr, wloutlineexp;

function AsanaExport(Board:TJSONObject):string;
var SprintNames, Plan, Document, Index, Sections, People, Labels, Definitions, Card, Task, Row, Field, Options:TJSONObject;
  Tasks, Cards, Tags, Subtasks, Stories, Fields, Items, Comments, Blockers:TJSONArray;
  Values, Value:TJSONData;
  ClosedList:TRegExpr;
  I,J:Integer;
  Id, Key, Name, Owner, Section, Text:string;
  Hours:Double;

  procedure IndexRows(const Collection:string; Target:TJSONObject);
  var Source:TJSONArray; Entry:TJSONObject; K:Integer;
  begin
    Source:=Board.Get(Collection,TJSONArray(nil));
    if Source=nil then Exit;
    for K:=0 to Source.Count-1 do
    begin
      Entry:=Source.Objects[K];
      if not Entry.Get('archived',False) then Target.Add(Entry.Get('_id',''),Entry.Clone);
    end;
  end;

  function Lookup(Items:TJSONObject; const Id, PropertyName:string):string;
  var Entry:TJSONObject;
  begin
    Entry:=Items.Get(Id,TJSONObject(nil));
    if Entry=nil then Exit('');
    Result:=Entry.Get(PropertyName,'');
  end;

  procedure CopyText(const FromKey, ToKey:string);
  var DateValue:string;
  begin
    DateValue:=Card.Get(FromKey,'');
    if DateValue<>'' then Task.Add(ToKey,DateValue);
  end;

  function FieldText(Data:TJSONData; Choices:TJSONArray):string;
  var K:Integer;
  begin
    if Data.JSONType=jtBoolean then Exit(Data.AsJSON);
    if not (Data.JSONType in [jtString,jtNumber]) then Exit('');
    Result:=Data.AsString;
    if Choices<>nil then for K:=0 to Choices.Count-1 do
      if Choices.Objects[K].Get('_id','')=Result then Exit(Choices.Objects[K].Get('name',''));
  end;

  procedure AddBlocker(const Waiting, Blocking:string);
  var Target:TJSONObject; Existing:TJSONArray; K:Integer;
  begin
    if (Waiting=Blocking) or (Index.Find(Blocking)=nil) then Exit;
    K:=Index.Get(Waiting,-1);
    if K<0 then Exit;
    Target:=Tasks.Objects[K];
    Existing:=Target.Get('dependencies',TJSONArray(nil));
    if Existing=nil then
    begin
      Existing:=TJSONArray.Create;
      Target.Add('dependencies',Existing);
    end;
    for K:=0 to Existing.Count-1 do
      if Existing.Objects[K].Get('gid','')=Blocking then Exit;
    Existing.Add(TJSONObject.Create(['gid',Blocking]));
  end;

  procedure AddMilestones;
  var Releases, Assigned, Links, Order:TJSONArray; Release, Plan, Milestone, Assignments, Provenance, ReleaseGids:TJSONObject;
    CardIndex, ReleaseIndex, AssignmentIndex:Integer; ReleaseId, Gid, Stamp:string;

    procedure AddAssignment(const Id:string; Primary:Boolean);
    var Link:TJSONObject;
    begin
      if Id='' then Exit;
      Links:=Assignments.Get(Id,TJSONArray(nil));
      if Links=nil then
      begin
        Links:=TJSONArray.Create;
        Assignments.Add(Id,Links);
      end;
      if (Links.Count=0) or (Links.Objects[Links.Count-1].Get('gid','')<>Gid) then
      begin
        Link:=TJSONObject.Create(['gid',Gid]);
        Links.Add(Link);
        if Primary then Link.Add('wekan_primary_release',True);
      end;
    end;

    procedure AddDate(const Src, Dest:string);
    begin
      Stamp:=Release.Get(Src,'');
      if Stamp<>'' then Milestone.Add(Dest,Stamp);
    end;

  begin
    Releases:=Board.Get('scrumReleases',TJSONArray(nil));
    if Releases=nil then Exit;
    Assignments:=TJSONObject.Create;
    ReleaseGids:=TJSONObject.Create;
    try
      for CardIndex:=0 to Cards.Count-1 do
      begin
        Card:=Cards.Objects[CardIndex];
        Gid:=Card.Get('_id','');
        if Index.Find(Gid)=nil then Continue;
        Plan:=Card.Get('scrum',TJSONObject(nil));
        if Plan=nil then Continue;
        ReleaseId:=Plan.Get('releaseId','');
        AddAssignment(ReleaseId,True);
        Assigned:=Plan.Get('releaseIds',TJSONArray(nil));
        if Assigned<>nil then
          for AssignmentIndex:=0 to Assigned.Count-1 do
            if Assigned.Strings[AssignmentIndex]<>ReleaseId then AddAssignment(Assigned.Strings[AssignmentIndex],False);
      end;
      for ReleaseIndex:=0 to Releases.Count-1 do
      begin
        Release:=Releases.Objects[ReleaseIndex];
        ReleaseId:=Release.Get('_id','');
        Links:=Assignments.Get(ReleaseId,TJSONArray(nil));
        if (Links=nil) and Board.Get('_asanaScoped',False) then Continue;
        Gid:='release:'+ReleaseId;
        Provenance:=Release.Get('provenance',TJSONObject(nil));
        if (Provenance<>nil) and (Provenance.Get('system','')='asana') then
        begin
          Stamp:=Provenance.Get('recordId','');
          if (Stamp<>'') and (Index.Find(Stamp)=nil) then Gid:=Stamp;
        end;
        while Index.Find(Gid)<>nil do Gid:='release:'+Gid;
        Index.Add(Gid,Tasks.Count);
        ReleaseGids.Add(ReleaseId,Gid);
        Milestone:=TJSONObject.Create(['gid',Gid,'resource_subtype','milestone','wekan_release_only',True,
          'name',Release.Get('name',''),'notes',Release.Get('notes',''),
          'completed',Release.Get('state','')='released',
          'memberships',TJSONArray.Create,'tags',TJSONArray.Create]);
        Tasks.Add(Milestone);
        if Release.Get('state','')='cancelled' then Milestone.Add('wekan_release_cancelled',True);
        if Links<>nil then Milestone.Add('dependencies',Links.Clone);
        AddDate('plannedStart','start_on');
        AddDate('plannedEnd','due_on');
        AddDate('releasedAt','completed_at');
      end;
      for CardIndex:=0 to Cards.Count-1 do
      begin
        Card:=Cards.Objects[CardIndex];
        AssignmentIndex:=Index.Get(Card.Get('_id',''),-1);
        Plan:=Card.Get('scrum',TJSONObject(nil));
        if (AssignmentIndex<0) or (Plan=nil) then Continue;
        Order:=TJSONArray.Create;
        Tasks.Objects[AssignmentIndex].Add('wekan_release_order',Order);
        Gid:=ReleaseGids.Get(Plan.Get('releaseId',''),'');
        if Gid<>'' then Order.Add(Gid);
        Assigned:=Plan.Get('releaseIds',TJSONArray(nil));
        if Assigned<>nil then
          for AssignmentIndex:=0 to Assigned.Count-1 do
          begin
            Stamp:=ReleaseGids.Get(Assigned.Strings[AssignmentIndex],'');
            if (Stamp<>'') and (Stamp<>Gid) then Order.Add(Stamp);
          end;
        if Order.Count=0 then
          Tasks.Objects[Index.Integers[Card.Get('_id','')]].Delete('wekan_release_order');
      end;
    finally ReleaseGids.Free; Assignments.Free; end;
  end;

var K:Integer; Choices:TJSONArray; Entry:TJSONObject;
begin
  Tasks:=TJSONArray.Create;
  Document:=TJSONObject.Create(['project',TJSONObject.Create(['name',Board.Get('title','')]),'data',Tasks]);
  Index:=TJSONObject.Create;
  Sections:=TJSONObject.Create; People:=TJSONObject.Create;
  Labels:=TJSONObject.Create; Definitions:=TJSONObject.Create;
  SprintNames:=nil;
  ClosedList:=TRegExpr.Create('(?i)done|closed|complete|archiv|finished');
  try
    SprintNames:=ExportSprintNames(Board);
    IndexRows('lists',Sections); IndexRows('users',People);
    IndexRows('labels',Labels); IndexRows('customFields',Definitions);
    Cards:=Board.Arrays['cards']; Items:=Board.Arrays['checklistItems']; Comments:=Board.Arrays['comments'];
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if Card.Get('archived',False) or (Sections.Find(Card.Get('listId',''))=nil) then Continue;
      Id:=Card.Get('_id',''); Section:=Lookup(Sections,Card.Get('listId',''),'title');
      Tags:=TJSONArray.Create;
      Task:=TJSONObject.Create(['gid',Id,'name',Card.Get('title',''),'notes',Card.Get('description',''),
        'completed',Card.Get('_asanaCompleted',Card.Get('dueComplete',ClosedList.Exec(Section))),'memberships',TJSONArray.Create([
          TJSONObject.Create(['section',TJSONObject.Create(['gid',Card.Get('listId',''),'name',Section])])]),'tags',Tags]);
      Tasks.Add(Task);
      Plan:=Card.Get('scrum',TJSONObject(nil));
      if Plan<>nil then
      begin
        Key:=Plan.Get('sprintId','');
        Name:=SprintNames.Get(Key,'');
        if Name<>'' then Task.Add('wekan_sprint',TJSONObject.Create(['gid',Key,'name',Name]));
      end;
      Index.Add(Id,Tasks.Count-1);
      if Task.Get('completed',False) then CopyText('endAt','completed_at');
      CopyText('dueAt','due_on'); CopyText('startAt','start_on'); CopyText('createdAt','created_at');
      Hours:=Card.Get('spentTime',0.0);
      if (Hours>0) and (Hours<=9007199254740991/60) then Task.Add('actual_time_minutes',Trunc(Hours*60+0.5));
      Owner:='';
      for Key in ['assignees','members'] do
      begin
        Values:=Card.Find(Key);
        if Values is TJSONArray then for J:=0 to Values.Count-1 do
        begin
          Owner:=Lookup(People,Values.Items[J].AsString,'username');
          if Owner<>'' then Break;
        end;
        if Owner<>'' then Break;
      end;
      if Owner<>'' then Task.Add('assignee',TJSONObject.Create(['name',Owner]));
      Values:=Card.Find('labelIds');
      if Values is TJSONArray then for J:=0 to Values.Count-1 do
      begin
        Name:=Lookup(Labels,Values.Items[J].AsString,'name');
        if Name<>'' then Tags.Add(TJSONObject.Create(['name',Name]));
      end;
      Fields:=TJSONArray.Create;
      Values:=Card.Find('customFields');
      if Values is TJSONArray then for J:=0 to Values.Count-1 do
      begin
        Row:=TJSONArray(Values).Objects[J];
        Field:=Definitions.Get(Row.Get('_id',''),TJSONObject(nil));
        Value:=Row.Find('value');
        if (Field=nil) or (Value=nil) or (Value.JSONType in [jtNull,jtObject]) then Continue;
        Name:=Field.Get('name','');
        if Name='' then Continue;
        if Value.JSONType=jtNumber then
        begin
          Entry:=TJSONObject.Create(['name',Name]);
          Entry.Add('number_value',Value.Clone);
        end else
        begin
          Options:=Field.Get('settings',TJSONObject(nil));
          Choices:=nil;
          if Options<>nil then Choices:=Options.Get('dropdownItems',TJSONArray(nil));
          if Value is TJSONArray then
          begin
            Text:='';
            for K:=0 to Value.Count-1 do
            begin
              if K>0 then Text:=Text+', ';
              Text:=Text+FieldText(Value.Items[K],Choices);
            end;
          end else Text:=FieldText(Value,Choices);
          Entry:=TJSONObject.Create(['name',Name,'text_value',Text]);
        end;
        Fields.Add(Entry);
      end;
      if Fields.Count>0 then Task.Add('custom_fields',Fields) else Fields.Free;
      Subtasks:=TJSONArray.Create;
      for J:=0 to Items.Count-1 do
      begin
        Row:=Items.Objects[J];
        if Row.Get('cardId','')=Id then Subtasks.Add(TJSONObject.Create([
          'name',Row.Get('title',''),'completed',Row.Get('isFinished',False)]));
      end;
      if Subtasks.Count>0 then Task.Add('subtasks',Subtasks) else Subtasks.Free;
      Stories:=TJSONArray.Create;
      for J:=0 to Comments.Count-1 do
      begin
        Row:=Comments.Objects[J];
        if Row.Get('cardId','')<>Id then Continue;
        Stories.Add(TJSONObject.Create(['resource_subtype','comment_added','text',Row.Get('text',''),
          'created_by',TJSONObject.Create(['name',Lookup(People,Row.Get('userId',''),'username')]),
          'created_at',Row.Get('createdAt','')]));
      end;
      if Stories.Count>0 then Task.Add('stories',Stories) else Stories.Free;
    end;
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I]; Id:=Card.Get('_id','');
      J:=Index.Get(Id,-1);
      if J<0 then Continue;
      Task:=Tasks.Objects[J];
      Key:=Card.Get('parentId','');
      if (Key<>Id) and (Index.Find(Key)<>nil) then Task.Add('parent',TJSONObject.Create(['gid',Key]));
      Blockers:=Card.Get('cardDependencies',TJSONArray(nil));
      if Blockers=nil then Continue;
      for J:=0 to Blockers.Count-1 do
      begin
        Row:=Blockers.Objects[J]; Key:=Row.Get('cardId','');
        case Row.Get('type','') of
          'blocks':AddBlocker(Key,Id);
          'is-blocked-by':AddBlocker(Id,Key);
        end;
      end;
    end;
    AddMilestones;
    Result:=Document.AsJSON;
  finally
    SprintNames.Free; ClosedList.Free; Definitions.Free; Labels.Free; People.Free; Sections.Free; Index.Free; Document.Free;
  end;
end;

end.
