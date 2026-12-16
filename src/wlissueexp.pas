unit wlissueexp;

{$mode objfpc}{$H+}{$CODEPAGE UTF8}

interface

uses fpjson;

function ValidJiraCreator(const Value:string):Boolean;
function JiraExport(Board:TJSONObject; IncludePeople,IncludeScrum:Boolean; IncludeDates:Boolean=True; IncludeLabels:Boolean=True; IncludeArchived:Boolean=False; Anonymized:Boolean=False; IncludeDescription:Boolean=True):string;
function OpenProjectExport(Board:TJSONObject; IncludePeople:Boolean; IncludeDates:Boolean=True):string;
function GitIssueExport(Board:TJSONObject; GitLab:Boolean):string;

implementation

uses Classes, Math, RegExpr, StrUtils, SysUtils, wloutlineexp, wlsjson;

function ValidJiraCreator(const Value:string):Boolean;
var C:Char;
begin
  Result:=False;
  if (Value='') or (Value<>Trim(Value)) or (Length(UTF8Decode(Value))>255) then Exit;
  for C in Value do if C in [#0..#31,#127] then Exit;
  Result:=True;
end;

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

function CompareExportBacklogRank(List:TStringList; Left,Right:Integer):Integer;
var LeftRank,RightRank:Double;
begin
  LeftRank:=TJSONObject(List.Objects[Left]).Objects['scrum'].Floats['backlogRank'];
  RightRank:=TJSONObject(List.Objects[Right]).Objects['scrum'].Floats['backlogRank'];
  if LeftRank<RightRank then Exit(-1);
  if LeftRank>RightRank then Exit(1);
  Result:=StrToInt(List[Left])-StrToInt(List[Right]);
end;

procedure CollectRankedCards(Cards:TJSONArray; Ranked:TStringList);
var K:Integer; Item,Meta:TJSONObject; Rank:TJSONData;
begin
  for K:=0 to Cards.Count-1 do
  begin
    Item:=Cards.Objects[K];
    if Item.Get('archived',False) then Continue;
    Meta:=Item.Get('scrum',TJSONObject(nil));
    if Meta=nil then Continue;
    Rank:=Meta.Find('backlogRank');
    if (Rank is TJSONNumber) and (Rank.AsFloat>=0) and (Rank.AsFloat<=1e12) then
      Ranked.AddObject(IntToStr(K),Item);
  end;
  Ranked.CustomSort(@CompareExportBacklogRank);
end;

procedure AddPortableChecklists(Board,Entry,People:TJSONObject; const CardId:string; IncludePeople,IncludeDates:Boolean);
  var Checks, Items, OutChecks, OutItems:TJSONArray; Check, Item:TJSONObject;
    K,N:Integer; CheckId,Assignee:string; Finished:TJSONData;
  begin
    Checks:=Board.Get('checklists',TJSONArray(nil));
    Items:=Board.Get('checklistItems',TJSONArray(nil));
    if Checks=nil then Exit;
    OutChecks:=TJSONArray.Create;
    for K:=0 to Checks.Count-1 do
    begin
      Check:=Checks.Objects[K];
      if Check.Get('cardId','')<>CardId then Continue;
      CheckId:=Check.Get('_id','');
      OutItems:=TJSONArray.Create;
      OutChecks.Add(TJSONObject.Create(['title',Check.Get('title',''),'items',OutItems]));
      if Items=nil then Continue;
      for N:=0 to Items.Count-1 do
      begin
        Item:=Items.Objects[N];
        if Item.Get('checklistId','')<>CheckId then Continue;
        Finished:=Item.Find('isFinished');
        OutItems.Add(TJSONObject.Create(['title',Item.Get('title',''),'done',
          ((Finished is TJSONBoolean) and Finished.AsBoolean) or
          ((Finished is TJSONNumber) and (Finished.AsInteger=1))]));
        if IncludeDates then CopyDate(Item,OutItems.Objects[OutItems.Count-1],'dueAt','due');
        Assignee:=People.Get(Item.Get('assigneeId',''),'');
        if IncludePeople and (Assignee<>'') then OutItems.Objects[OutItems.Count-1].Add('assignee',Assignee);
      end;
    end;
    if OutChecks.Count>0 then Entry.Add('wekanChecklists',OutChecks) else OutChecks.Free;
  end;

function ExportMember(Board:TJSONObject; const Id:string; AllowInactive:Boolean):Boolean;
var Members:TJSONArray; Member:TJSONObject; Active:TJSONData; I:Integer;
begin
  Members:=Board.Get('members',TJSONArray(nil));
  if (Id='') or (Members=nil) then Exit(False);
  for I:=0 to Members.Count-1 do
  begin
    Member:=Members.Objects[I];
    if Member.Get('userId','')<>Id then Continue;
    if AllowInactive then Exit(True);
    Active:=Member.Find('isActive');
    if ((Active is TJSONBoolean) and Active.AsBoolean) or
      ((Active is TJSONNumber) and (Active.AsInteger=1)) then Exit(True);
  end;
  Result:=False;
end;

function ExportPeople(Board, People:TJSONObject; Source:TJSONArray; const NameKey:string; IncludeImported:Boolean=False):TJSONArray;
var I,J:Integer; Id,Name:string; Users:TJSONArray;
begin
  Result:=TJSONArray.Create;
  if Source=nil then Exit;
  Users:=Board.Arrays['users'];
  for I:=0 to Source.Count-1 do
  begin
    if not (Source.Items[I] is TJSONString) then Continue;
    Id:=Source.Strings[I];
    if not ExportMember(Board,Id,False) then
    begin
      if not IncludeImported or not ExportMember(Board,Id,True) then Continue;
      J:=0;
      while (J<Users.Count) and (Users.Objects[J].Get('_id','')<>Id) do Inc(J);
      if (J=Users.Count) or (Users.Objects[J].Get('authenticationMethod','')<>'imported') then Continue;
    end;
    Name:=People.Get(Id,'');
    if Name='' then Continue;
    J:=0;
    while (J<Result.Count) and (Result.Objects[J].Get(NameKey,'')<>Name) do Inc(J);
    if J=Result.Count then Result.Add(TJSONObject.Create([NameKey,Name]));
  end;
end;

function JiraExport(Board:TJSONObject; IncludePeople,IncludeScrum,IncludeDates,IncludeLabels,IncludeArchived,Anonymized,IncludeDescription:Boolean):string;
var Output,Lists,Lanes,People,Labels,Keys,Card,Fields,Row,Issue,Flow,Dates,Comment,Tracking,Definitions,FieldKeys,FieldNames,Categories,Releases,DisplayNames,Profile,Sprints,Schema,Ranks,ComponentIDs:TJSONObject;
  PortableDropdowns:TJSONArray;
  Cards,Issues,Comments,Items,Values,Names,Subtasks,Replies,Links,Watchers,LabelColors,AffectedVersions,Components,IssueComponents:TJSONArray;
  Id,Key,Name,Relation,Direction:string;
  EstimateId,EstimateKey,EstimateUnit,SprintKey,RankKey:string;
  I,J,K,EstimateMappings,NextField:Integer;
  InvalidEstimateMapping:Boolean;
  TimeFieldCounts:array[0..1] of Integer;
  TimeFieldIds:array[0..1] of string;
  Value:TJSONData;

  function IsArchived(Row:TJSONObject):Boolean;
  var Flag:TJSONData;
  begin
    Flag:=Row.Find('archived');
    Result:=((Flag is TJSONBoolean) and Flag.AsBoolean) or
      ((Flag is TJSONNumber) and (Flag.AsInteger=1));
  end;

  function Assignee:string;
  var Field:string; Ids:TJSONArray; K:Integer;
  begin
    Result:='';
    for Field in ['assignees','members'] do
    begin
      Ids:=Card.Get(Field,TJSONArray(nil));
      if Ids=nil then Continue;
      for K:=0 to Ids.Count-1 do
      begin
        Result:=People.Get(Ids.Strings[K],'');
        if Result<>'' then Exit;
      end;
    end;
  end;

  procedure FindEstimate(const Definition:TJSONObject);
  var Settings:TJSONObject; FieldId,UnitName:TJSONData; NativeKey,NativeUnit:string; Index:Integer;
  begin
    if Definition.Get('type','')<>'number' then Exit;
    Settings:=Definition.Get('settings',TJSONObject(nil));
    if Settings=nil then Exit;
    Index:=-1;
    case Settings.Get('jiraTimeField','') of
      'original': Index:=0;
      'remaining': Index:=1;
    end;
    if Index>=0 then
    begin
      Inc(TimeFieldCounts[Index]);
      TimeFieldIds[Index]:=Definition.Get('_id','');
    end;
    if not IncludeScrum then Exit;
    FieldId:=Settings.Find('jiraEstimateFieldId');
    if not (FieldId is TJSONString) then Exit;
    NativeKey:=FieldId.AsString;
    if NativeKey='' then Exit;
    Inc(EstimateMappings);
    NativeUnit:='points';
    UnitName:=Settings.Find('jiraEstimateUnit');
    if UnitName is TJSONString then NativeUnit:=Trim(UnitName.AsString);
    if not ExecRegExpr('^customfield_[0-9]{1,20}$',NativeKey) or
      ((UnitName<>nil) and not (UnitName is TJSONString)) or (NativeUnit='') then
    begin
      InvalidEstimateMapping:=True;
      Exit;
    end;
    if (UnitName<>nil) and (Length(UTF8Decode(UnitName.AsString))>80) then
    begin
      InvalidEstimateMapping:=True;
      Exit;
    end;
    EstimateId:=Definition.Get('_id','');
    EstimateKey:=NativeKey;
    EstimateUnit:=NativeUnit;
  end;

  procedure AddTimeSeconds(const Key:string; Data:TJSONData);
  var Seconds:Double;
  begin
    if not (Data is TJSONNumber) then Exit;
    Seconds:=Data.AsFloat*3600;
    if IsNan(Seconds) or IsInfinite(Seconds) or (Seconds<0) or (Seconds>9007199254740991) then Exit;
    if Tracking=nil then
    begin
      Tracking:=TJSONObject.Create;
      Fields.Add('timetracking',Tracking);
    end;
    Tracking.Add(Key,Trunc(Seconds)+Ord(Frac(Seconds)>=0.5));
  end;

  function NextCustomField:string;
  begin
    repeat
      Result:='customfield_'+IntToStr(NextField);
      Inc(NextField);
    until Result<>EstimateKey;
  end;

  procedure IndexSprints;
  var Records:TJSONArray; Sprint,Exported:TJSONObject; Used:TStringList;
    K,NextId:Integer; Id,Name,State,RecordId:string;
  begin
    Records:=Board.Get('scrumSprints',TJSONArray(nil));
    if Records=nil then Exit;
    Used:=TStringList.Create;
    try
      Used.Sorted:=True;
      for K:=0 to Records.Count-1 do
      begin
        Sprint:=Records.Objects[K];
        Id:=Sprint.Get('_id','');
        Name:=Sprint.Get('name','');
        State:=Sprint.Get('state','');
        if State='planned' then State:='future';
        if (Id='') or (Trim(Name)='') or
          ((State<>'future') and (State<>'active') and (State<>'closed')) then Continue;
        Exported:=TJSONObject.Create(['name',Name,'state',State]);
        Sprints.Add(Id,Exported);
        RecordId:=Sprint.Get('jiraId','');
        if ExecRegExpr('^[0-9]+$',RecordId) and (Used.IndexOf(RecordId)<0) then
        begin
          Exported.Add('id',RecordId);
          Used.Add(RecordId);
        end;
        CopyDate(Sprint,Exported,'plannedStart','startDate');
        if Sprint.Get('startedAt','')<>Sprint.Get('plannedStart','') then
          CopyDate(Sprint,Exported,'startedAt','activatedDate');
        CopyDate(Sprint,Exported,'plannedEnd','endDate');
        CopyDate(Sprint,Exported,'completedAt','completeDate');
        if Sprint.Get('goal','')<>'' then Exported.Add('goal',Sprint.Get('goal',''));
      end;
      NextId:=1;
      for K:=0 to Sprints.Count-1 do
      begin
        Exported:=TJSONObject(Sprints.Items[K]);
        if Exported.Find('id')<>nil then Continue;
        while Used.IndexOf(IntToStr(NextId))>=0 do Inc(NextId);
        Exported.Add('id',IntToStr(NextId));
        Inc(NextId);
      end;
    finally Used.Free; end;
  end;

  procedure IndexRanks;
  const Digits='0123456789abcdefghijklmnopqrstuvwxyz';
  var Ranked:TStringList; K,N,Position:Integer; Token:string;
  begin
    Ranked:=TStringList.Create;
    try
      CollectRankedCards(Cards,Ranked);
      for K:=0 to Ranked.Count-1 do
      begin
        N:=K+1;
        Token:='000000';
        for Position:=Length(Token) downto 1 do
        begin
          Token[Position]:=Digits[1+N mod 36];
          N:=N div 36;
        end;
        Ranks.Add(TJSONObject(Ranked.Objects[K]).Get('_id',''),'0|'+Token+':');
      end;
    finally Ranked.Free; end;
  end;

  procedure AddWorklogs;
  var Source, Logs:TJSONArray; Entry, Log:TJSONObject; Hours:TJSONData;
    N,Y,M,D:Integer; Total,Seconds:Int64; Day,Name:string; Parsed:TDateTime;
  begin
    Source:=Board.Get('jiraWorklogs',TJSONArray(nil));
    if (Source=nil) or (Tracking=nil) then Exit;
    Logs:=TJSONArray.Create;
    Total:=0;
    for N:=0 to Source.Count-1 do
    begin
      Entry:=Source.Objects[N];
      if Entry.Get('cardId','')<>Id then Continue;
      Hours:=Entry.Find('hours');
      if not (Hours is TJSONNumber) or not (Hours.AsFloat>0) or (Hours.AsFloat>1000) then Continue;
      Day:=Entry.Get('date','');
      if not ExecRegExpr('^[0-9]{4}-[0-9]{2}-[0-9]{2}$',Day) then Continue;
      Y:=StrToInt(Copy(Day,1,4)); M:=StrToInt(Copy(Day,6,2)); D:=StrToInt(Copy(Day,9,2));
      if not TryEncodeDate(Y,M,D,Parsed) then Continue;
      Seconds:=Trunc(Hours.AsFloat*3600+0.5);
      if Seconds=0 then Continue;
      Inc(Total,Seconds);
      Log:=TJSONObject.Create(['started',Day+'T00:00:00.000+0000','timeSpentSeconds',Seconds]);
      Logs.Add(Log);
      Name:=People.Get(Entry.Get('userId',''),'');
      if Name<>'' then Log.Add('author',TJSONObject.Create(['name',Name]));
      Name:=Entry.Get('note','');
      if Name<>'' then Log.Add('comment',Name);
    end;
    if (Logs.Count>0) and (Total<=Tracking.Get('timeSpentSeconds',Int64(0))) then
      Fields.Add('worklog',TJSONObject.Create(['startAt',0,'total',Logs.Count,'maxResults',Logs.Count,'worklogs',Logs]))
    else Logs.Free;
  end;

  procedure AddCustomFields;
  var Assigned,Choices,OptionTitles,Selected:TJSONArray; Assignment,Definition,Settings:TJSONObject;
    Data,Estimate:TJSONData; K,N,EstimateCount,TimeIndex:Integer;
    TimeValues:array[0..1] of TJSONData;
    TimeCounts:array[0..1] of Integer; NumericEstimate:Double; Name,ExportKey,Text,Kind:string;
    NewKey:Boolean;

    function OptionName(const Id:string):string;
    var Choice:Integer;
    begin
      Result:=Id;
      if Choices<>nil then for Choice:=0 to Choices.Count-1 do
        if Choices.Objects[Choice].Get('_id','')=Id then
          Exit(Choices.Objects[Choice].Get('name',Id));
    end;

  begin
    Assigned:=Card.Get('customFields',TJSONArray(nil));
    if Assigned=nil then Exit;
    Estimate:=nil;
    EstimateCount:=0;
    FillChar(TimeCounts,SizeOf(TimeCounts),0);
    FillChar(TimeValues,SizeOf(TimeValues),0);
    for K:=0 to Assigned.Count-1 do
    begin
      Assignment:=Assigned.Objects[K];
      Definition:=Definitions.Get(Assignment.Get('_id',''),TJSONObject(nil));
      Data:=Assignment.Find('value');
      if (EstimateKey<>'') and (Assignment.Get('_id','')=EstimateId) then
      begin
        Inc(EstimateCount);
        Estimate:=Data;
        Continue;
      end;
      TimeIndex:=-1;
      for N:=0 to 1 do
        if (TimeFieldCounts[N]=1) and (Assignment.Get('_id','')=TimeFieldIds[N]) then TimeIndex:=N;
      if TimeIndex>=0 then
      begin
        Inc(TimeCounts[TimeIndex]);
        TimeValues[TimeIndex]:=Data;
        Continue;
      end;
      if (Definition=nil) or (Data=nil) or (Data.JSONType in [jtNull,jtObject]) then Continue;
      Name:=Definition.Get('name','');
      if Name='' then Continue;
      if (Name='Jira creator') and (Data is TJSONString) and ValidJiraCreator(Data.AsString) then
      begin
        Fields.Delete('creator');
        Fields.Add('creator',TJSONObject.Create(['displayName',Data.AsString]));
        Continue;
      end;
      if (Name='Jira votes') and (Data is TJSONNumber) then
      begin
        NumericEstimate:=Data.AsFloat;
        if (NumericEstimate>0) and (NumericEstimate<=9007199254740991.0) and
          (Trunc(NumericEstimate)=NumericEstimate) then
        begin
          Fields.Delete('votes');
          Fields.Add('votes',TJSONObject.Create(['votes',Trunc(NumericEstimate)]));
          Continue;
        end;
      end;
      ExportKey:=FieldKeys.Get(Name,'');
      NewKey:=ExportKey='';
      if NewKey then
      begin
        ExportKey:=NextCustomField;
        FieldKeys.Add(Name,ExportKey);
        FieldNames.Add(ExportKey,Name);
      end;
      Fields.Delete(ExportKey);
      Settings:=Definition.Get('settings',TJSONObject(nil));
      Choices:=nil;
      if Settings<>nil then Choices:=Settings.Get('dropdownItems',TJSONArray(nil));
      Kind:=Definition.Get('type','');
      if NewKey and (Choices<>nil) and (Choices.Count>0) and
        MatchStr(Kind,['dropdown','dropdownMultiSelect']) and not Definition.Get('adminOnly',False) then
      begin
        OptionTitles:=TJSONArray.Create;
        for N:=0 to Choices.Count-1 do OptionTitles.Add(Choices.Objects[N].Get('name',''));
        PortableDropdowns.Add(TJSONObject.Create(['name',Name,'type',Kind,'options',OptionTitles]));
        if Kind='dropdownMultiSelect' then Schema.Add(ExportKey,TJSONObject.Create(['type','array','items','option']))
        else Schema.Add(ExportKey,TJSONObject.Create(['type','option']));
      end;
      if Data is TJSONArray then
      begin
        if Kind='dropdownMultiSelect' then
        begin
          Selected:=TJSONArray.Create;
          for N:=0 to Data.Count-1 do Selected.Add(OptionName(Data.Items[N].AsString));
          Fields.Add(ExportKey,Selected);
        end
        else
        begin
          Text:='';
          for N:=0 to Data.Count-1 do
          begin
            if N>0 then Text:=Text+', ';
            Text:=Text+OptionName(Data.Items[N].AsString);
          end;
          Fields.Add(ExportKey,Text);
        end;
      end
      else if (Data is TJSONString) and (Choices<>nil) then Fields.Add(ExportKey,OptionName(Data.AsString))
      else Fields.Add(ExportKey,Data.Clone);
    end;
    if TimeCounts[0]=1 then AddTimeSeconds('originalEstimateSeconds',TimeValues[0]);
    if TimeCounts[1]=1 then AddTimeSeconds('remainingEstimateSeconds',TimeValues[1]);
    if (EstimateCount<>1) or (Estimate=nil) then Exit;
    if Estimate.JSONType=jtNumber then
    begin
      NumericEstimate:=Estimate.AsFloat;
      if IsNan(NumericEstimate) or IsInfinite(NumericEstimate) or
        (NumericEstimate<0) or (NumericEstimate>1e12) then Exit;
    end
    else if Estimate.JSONType<>jtNull then Exit;
    Fields.Add(EstimateKey,Estimate.Clone);
  end;

  procedure AddPlanning;
  var Meta,Release,Version,Sprint:TJSONObject; Versions,Ids,Assigned:TJSONArray; SprintRows:TFPList;
    K:Integer; Key,DateText,Name,ReleaseId,CurrentSprintId:string;
    procedure AddVersion(const Id:string);
    var N:Integer;
    begin
      if Id='' then Exit;
      Release:=Releases.Get(Id,TJSONObject(nil));
      if Release=nil then Exit;
      Name:=Release.Get('name','');
      if Trim(Name)='' then Exit;
      ReleaseId:=Release.Get('jiraId','');
      if ReleaseId='' then ReleaseId:=Id;
      for N:=0 to Versions.Count-1 do
        if Versions.Objects[N].Get('id','')=ReleaseId then Exit;
      Version:=TJSONObject.Create(['id',ReleaseId,'name',Name,'released',Release.Get('state','')='released']);
      DateText:=Release.Get('plannedEnd','');
      if DateText='' then DateText:=Release.Get('releasedAt','');
      if Length(DateText)>=10 then Version.Add('releaseDate',Copy(DateText,1,10));
      DateText:=Release.Get('plannedStart','');
      if Length(DateText)>=10 then Version.Add('startDate',Copy(DateText,1,10));
      if Release.Get('notes','')<>'' then Version.Add('description',Release.Get('notes',''));
      Versions.Add(Version);
    end;
  begin
    Key:=Categories.Get(Card.Get('listId',''),'');
    if Key<>'' then Fields.Objects['status'].Add('statusCategory',TJSONObject.Create(['key',Key]));
    Meta:=Card.Get('scrum',TJSONObject(nil));
    if Meta=nil then Exit;
    CurrentSprintId:=Meta.Get('sprintId','');
    SprintRows:=TFPList.Create;
    try
      Ids:=Meta.Get('pastSprintIds',TJSONArray(nil));
      if Ids<>nil then
        for K:=0 to Ids.Count-1 do
        begin
          if not (Ids.Items[K] is TJSONString) then Continue;
          Sprint:=Sprints.Get(Ids.Strings[K],TJSONObject(nil));
          if (Sprint=nil) or (Sprint.Get('state','')<>'closed') then Continue;
          if SprintRows.IndexOf(Sprint)>=0 then Continue;
          SprintRows.Add(Sprint);
        end;
      if SprintRows.Count>0 then
      begin
        Assigned:=TJSONArray.Create;
        for K:=0 to SprintRows.Count-1 do Assigned.Add(TJSONObject(SprintRows[K]).Clone);
        Issue.Add('wekanPastSprints',Assigned);
      end;
      Sprint:=Sprints.Get(CurrentSprintId,TJSONObject(nil));
      if (Sprint<>nil) and (SprintRows.IndexOf(Sprint)<0) then SprintRows.Add(Sprint);
      if SprintRows.Count>0 then
      begin
        if SprintKey='' then
        begin
          SprintKey:=NextCustomField;
          FieldNames.Add(SprintKey,'Sprint');
          Schema.Add(SprintKey,TJSONObject.Create(['type','array','items','json',
            'custom','com.pyxis.greenhopper.jira:gh-sprint']));
        end;
        Assigned:=TJSONArray.Create;
        for K:=0 to SprintRows.Count-1 do Assigned.Add(TJSONObject(SprintRows[K]).Clone);
        Fields.Add(SprintKey,Assigned);
      end;
    finally SprintRows.Free; end;
    Key:=Ranks.Get(Card.Get('_id',''),'');
    if Key<>'' then
    begin
      if RankKey='' then
      begin
        RankKey:=NextCustomField;
        FieldNames.Add(RankKey,'Rank');
        Schema.Add(RankKey,TJSONObject.Create(['type','string','custom','com.pyxis.greenhopper.jira:gh-lexo-rank']));
      end;
      Fields.Add(RankKey,Key);
    end;
    Name:=Meta.Get('issueType','');
    if Name<>'' then Fields.Add('issuetype',TJSONObject.Create(['name',Name]));
    Versions:=TJSONArray.Create;
    Fields.Add('fixVersions',Versions);
    Ids:=Meta.Get('releaseIds',TJSONArray(nil));
    if Ids<>nil then
      for K:=0 to Ids.Count-1 do AddVersion(Ids.Strings[K])
    else AddVersion(Meta.Get('releaseId',''));
    if Versions.Count=0 then Fields.Delete('fixVersions');
  end;

  procedure AddVersionLabels;
  var Versions:TJSONArray; HasAssignments:Boolean; N,K:Integer; LabelName,VersionName:string;
  begin
    Versions:=Fields.Get('fixVersions',TJSONArray(nil));
    HasAssignments:=Versions<>nil;
    if not HasAssignments then Versions:=TJSONArray.Create;
    N:=0;
    while N<Names.Count do
    begin
      LabelName:=Names.Strings[N];
      if StartsStr('version:',LabelName) then
      begin
        VersionName:=Copy(LabelName,9,MaxInt);
        if Trim(VersionName)<>'' then
        begin
          K:=0;
          while (K<Versions.Count) and (Versions.Objects[K].Get('name','')<>VersionName) do Inc(K);
          if K<Versions.Count then
          begin
            Names.Delete(N);
            Continue;
          end;
          if not HasAssignments then
          begin
            Versions.Add(TJSONObject.Create(['name',VersionName]));
            Names.Delete(N);
            Continue;
          end;
        end;
      end;
      Inc(N);
    end;
    if not HasAssignments then
      if Versions.Count>0 then Fields.Add('fixVersions',Versions) else Versions.Free;
  end;

  procedure AddPortableContainers(const Collection,OutputKey:string);
  var SourceRows,Names,Categories,FlowRows,Colors,Limits:TJSONArray; Container,Row,Limit:TJSONObject; N:Integer; Title,Category,Policy,Color:string; Flag:TJSONData;
  begin
    SourceRows:=Board.Get(Collection,TJSONArray(nil));
    if SourceRows=nil then Exit;
    Names:=TJSONArray.Create;
    Categories:=TJSONArray.Create;
    FlowRows:=TJSONArray.Create;
    Colors:=TJSONArray.Create;
    Limits:=TJSONArray.Create;
    for N:=0 to SourceRows.Count-1 do
    begin
      Container:=SourceRows.Objects[N];
      if Container.Get('archived',False) then Continue;
      Title:=Container.Get('title','');
      if Title='' then Continue;
      Names.Add(Title);
      Color:=Container.Get('color','');
      if Color<>'' then
      begin
        Row:=TJSONObject.Create(['title',Title,'color',Color]);
        Flag:=Container.Find('cardsUseListColor');
        if (Collection='lists') and (Flag is TJSONBoolean) then Row.Add('cardsUseListColor',Flag.Clone);
        Colors.Add(Row);
      end;
      if Collection<>'lists' then Continue;
      Limit:=Container.Get('wipLimit',TJSONObject(nil));
      if (Limit<>nil) and (Limit.Find('value') is TJSONNumber) then
      begin
        Flag:=Limit.Find('value');
        if (Flag.AsFloat>=1) and (Flag.AsFloat<=9007199254740991) then
          Limits.Add(TJSONObject.Create(['title',Title,'value',Flag.Clone,
            'enabled',Limit.Get('enabled',False),'soft',Limit.Get('soft',False)]));
      end;
      Category:='';
      if Container.FindPath('scrum.category') is TJSONString then Category:=Container.FindPath('scrum.category').AsString;
      if IncludeScrum and MatchStr(Category,['todo','doing','done']) then
        Categories.Add(TJSONObject.Create(['title',Title,'category',Category]));
      Policy:=Container.Get('policy','');
      Flag:=Container.Find('split');
      if (Policy<>'') or (Flag is TJSONBoolean) then
      begin
        Row:=TJSONObject.Create(['title',Title]);
        if Policy<>'' then Row.Add('policy',Policy);
        if Flag is TJSONBoolean then Row.Add('split',Flag.Clone);
        FlowRows.Add(Row);
      end;
    end;
    if Names.Count>0 then Output.Add(OutputKey,Names) else Names.Free;
    if Categories.Count>0 then Output.Add('wekanListCategories',Categories) else Categories.Free;
    if FlowRows.Count>0 then Output.Add('wekanListFlow',FlowRows) else FlowRows.Free;
    if Colors.Count>0 then
    begin
      if Collection='lists' then Output.Add('wekanListColors',Colors)
      else Output.Add('wekanSwimlaneColors',Colors);
    end else Colors.Free;
    if Limits.Count>0 then Output.Add('wekanListLimits',Limits) else Limits.Free;
  end;

  function IncludeJiraCard(Row:TJSONObject):Boolean;
  var Records,Rows:TJSONArray; RecordRow,Boundary:TJSONObject; N,M:Integer; Key,Id:string;
  begin
    if IncludeArchived or not IsArchived(Row) then Exit(True);
    if not IncludeScrum or Board.Get('_jiraScoped',False) then Exit(False);
    Records:=Board.Get('scrumSprints',TJSONArray(nil));
    if Records=nil then Exit(False);
    Id:=Row.Get('_id','');
    for N:=0 to Records.Count-1 do
    begin
      RecordRow:=Records.Objects[N];
      for Key in ['startSnapshot','closeSnapshot'] do
      begin
        Boundary:=RecordRow.Get(Key,TJSONObject(nil));
        if Boundary=nil then Continue;
        Rows:=Boundary.Get('cards',TJSONArray(nil));
        if Rows=nil then Continue;
        for M:=0 to Rows.Count-1 do
          if Rows.Objects[M].Get('cardId','')=Id then Exit(True);
      end;
    end;
    Result:=False;
  end;

  procedure AddJiraSprintCatalog;
  var Source,Catalog,Snapshots,LocalSprints:TJSONArray; Sprint,Row,Exported,Portable,Boundary,Card,Historical:TJSONObject;
    N,J,Missing:Integer; Total:Double; Snapshot:TJSONObject; Estimate:TJSONData; Key,ListName,IssueKey:string; Ordered,Archived,History,Current:TStringList; Values,Rows:TJSONArray; Statuses:TJSONData;
    function ScopedSprint(const Id:string):Boolean;
    var Card,Meta:TJSONObject; Cards,Past:TJSONArray; I,J:Integer;
    begin
      if not Board.Get('_jiraScoped',False) then Exit(True);
      Cards:=Board.Get('cards',TJSONArray(nil));
      if Cards<>nil then
        for I:=0 to Cards.Count-1 do
        begin
          Card:=Cards.Objects[I];
          if Keys.Find(Card.Get('_id',''))=nil then Continue;
          Meta:=Card.Get('scrum',TJSONObject(nil));
          if Meta=nil then Continue;
          if Meta.Get('sprintId','')=Id then Exit(True);
          Past:=Meta.Get('pastSprintIds',TJSONArray(nil));
          if Past<>nil then
            for J:=0 to Past.Count-1 do if Past.Items[J].AsString=Id then Exit(True);
        end;
      Result:=False;
    end;
  begin
    Statuses:=Board.Find('jiraProjectStatuses');
    if (Statuses is TJSONArray) and not Board.Get('_jiraScoped',False) then Output.Add('jiraProjectStatuses',Statuses.Clone);
    Source:=Board.Get('scrumSprints',TJSONArray(nil));
    if Source=nil then Exit;
    Catalog:=TJSONArray.Create;
    Snapshots:=TJSONArray.Create;
    LocalSprints:=TJSONArray.Create;
    Historical:=Board.Get('_jiraHistoricalLists',TJSONObject(nil));
    Archived:=TStringList.Create;
    History:=TStringList.Create;
    Current:=TStringList.Create;
    History.Sorted:=True;
    History.Duplicates:=dupIgnore;
    Rows:=Board.Get('cards',TJSONArray(nil));
    if Rows<>nil then
      for N:=0 to Rows.Count-1 do
        if Keys.Find(Rows.Objects[N].Get('_id',''))<>nil then Current.Add(Rows.Objects[N].Get('listId',''));
    Archived.Sorted:=True;
    Archived.Duplicates:=dupIgnore;
    Ordered:=TStringList.Create;
    try
    Ordered.CaseSensitive:=True;
    Ordered.Duplicates:=dupAccept;
    Ordered.Sorted:=True;
    for N:=0 to Source.Count-1 do
    begin
      Sprint:=Source.Objects[N];
      Key:=Sprint.Get('name','')+#1+Sprint.Get('_id','');
      Ordered.AddObject(Key,Sprint);
    end;
    for N:=0 to Ordered.Count-1 do
    begin
      Sprint:=TJSONObject(Ordered.Objects[N]);
      if not ScopedSprint(Sprint.Get('_id','')) then Continue;
      Row:=Sprints.Get(Sprint.Get('_id',''),TJSONObject(nil));
      if Row=nil then Continue;
      if Sprint.Get('jiraId','')='' then
        LocalSprints.Add(TJSONObject.Create(['id',Row.Get('id',''),
          'recordId',Sprint.Get('wekanRecordId',Sprint.Get('_id',''))]));
      if Row.Get('state','')='future' then
      begin
        Exported:=TJSONObject(Row.Clone);
        Exported.Strings['goal']:=Sprint.Get('goal','');
        Catalog.Add(Exported);
      end
      else if MatchStr(Row.Get('state',''),['closed','active']) then
      begin
        Exported:=TJSONObject(Row.Clone);
        Exported.Strings['goal']:=Sprint.Get('goal','');
        Exported.Delete('startDate');
        CopyDate(Sprint,Exported,'plannedStart','startDate');
        Catalog.Add(Exported);
        Portable:=TJSONObject.Create(['id',Row.Get('id','')]);
        for Key in ['startSnapshot','closeSnapshot'] do
        begin
          Boundary:=Sprint.Get(Key,TJSONObject(nil));
          if Boundary=nil then Continue;
          if (Boundary.Get('estimateSource','')='customField') and
            ((EstimateKey='') or (Boundary.Get('estimateCustomFieldId','')<>EstimateId)) then Continue;
          Rows:=Boundary.Get('cards',TJSONArray(nil));
          if Rows=nil then Continue;
          Values:=TJSONArray.Create;
          Snapshot:=TJSONObject.Create(['at',Boundary.Get('at',''),'partial',True,'cards',Values]);
          Portable.Add(Key,Snapshot);
          if Boundary.Get('estimateSource','')='customField' then
          begin
            Snapshot.Add('estimateSource','customField');
            Snapshot.Add('estimateCustomFieldId','jira-estimate');
          end
          else if Boundary.Get('estimateSource','')='poker' then
          begin
            Snapshot.Add('estimateSource','poker');
            Snapshot.Add('estimateCustomFieldId',TJSONNull.Create);
          end;
          if Boundary.Find('unit')<>nil then Snapshot.Add('unit',Boundary.Find('unit').Clone);
          Total:=0; Missing:=0;
          for J:=0 to Rows.Count-1 do
          begin
            Card:=TJSONObject(Rows.Objects[J].Clone);
            IssueKey:=Keys.Get(Card.Get('cardId',''),'');
            ListName:=Lists.Get(Card.Get('listId',''),'');
            if (Historical<>nil) and (Historical.Find(Card.Get('listId',''))<>nil) then
            begin
              ListName:=Historical.Get(Card.Get('listId',''),'');
              if (IssueKey<>'') and (ListName<>'') then Archived.Add(ListName);
            end;
            if (IssueKey='') or (ListName='') then begin Card.Free; Continue; end;
            if (Archived.IndexOf(ListName)>=0) or (Current.IndexOf(Card.Get('listId',''))<0) then History.Add(ListName);
            Card.Strings['cardId']:=IssueKey;
            Card.Strings['listId']:=ListName;
            Estimate:=Card.Find('estimate');
            if Estimate is TJSONNumber then Total:=Total+Estimate.AsFloat else Inc(Missing);
            Values.Add(Card);
          end;
          Snapshot.Add('totalEstimate',Total);
          Snapshot.Add('missingEstimates',Missing);
        end;
        if Portable.Count=1 then
        begin
          if Sprint.Get('metadataOnly',False) then Portable.Add('metadataOnly',True)
          else if Sprint.Get('startOnly',False) then Portable.Add('startSnapshot',TJSONObject.Create(['partial',True]));
        end;
        if Portable.Count>1 then Snapshots.Add(Portable) else Portable.Free;
      end;
    end;
      if Archived.Count>0 then
      begin
        Values:=TJSONArray.Create;
        for N:=0 to Archived.Count-1 do Values.Add(Archived[N]);
        Output.Add('wekanArchivedSprintSnapshotLists',Values);
      end;
      if History.Count>0 then
      begin
        Values:=TJSONArray.Create;
        for N:=0 to History.Count-1 do Values.Add(History[N]);
        Output.Add('wekanSprintSnapshotLists',Values);
      end;
    finally Ordered.Free; Archived.Free; History.Free; Current.Free; end;
    if Catalog.Count>0 then Output.Add('jiraProjectSprints',Catalog) else Catalog.Free;
    if LocalSprints.Count>0 then Output.Add('wekanLocalSprintIds',LocalSprints) else LocalSprints.Free;
    if Snapshots.Count>0 then Output.Add('wekanSprintSnapshots',Snapshots) else Snapshots.Free;
  end;

  procedure AddJiraReleaseCatalog;
  var Source, Catalog:TJSONArray; Release, Version, Metadata:TJSONObject; N:Integer; Id, Key, Value:string;
  begin
    if not IncludeScrum or Board.Get('_jiraScoped',False) then Exit;
    Source:=Board.Get('scrumReleases',TJSONArray(nil));
    if (Source=nil) or (Source.Count=0) then Exit;
    Catalog:=TJSONArray.Create;
    Output.Add('jiraProjectVersions',Catalog);
    for N:=0 to Source.Count-1 do
    begin
      Release:=Source.Objects[N];
      Id:=Release.Get('jiraId','');
      if Id='' then Id:=Release.Get('_id','');
      if (Id='') or (Trim(Release.Get('name',''))='') then Continue;
      Version:=TJSONObject.Create(['id',Id,'name',Release.Get('name',''),'released',Release.Get('state','')='released']);
      Catalog.Add(Version);
      Value:=Release.Get('plannedStart','');
      if Length(Value)>=10 then Version.Add('startDate',Copy(Value,1,10));
      Value:=Release.Get('plannedEnd','');
      if Value='' then Value:=Release.Get('releasedAt','');
      if Length(Value)>=10 then Version.Add('releaseDate',Copy(Value,1,10));
      Value:=Release.Get('notes','');
      if Value<>'' then Version.Add('description',Value);
      if Release.Get('jiraId','')='' then
      begin
        Metadata:=TJSONObject.Create(['recordId',Release.Get('wekanRecordId',Id),'state',Release.Get('state','')]);
        Version.Add('wekanRelease',Metadata);
        for Key in ['plannedStart','plannedEnd','releasedAt'] do
        begin
          Value:=Release.Get(Key,'');
          if Value<>'' then Metadata.Add(Key,Value);
        end;
      end;
    end;
    if Catalog.Count=0 then Output.Delete('jiraProjectVersions');
  end;

  procedure AddPortableBoardSettings;
  var Stored,Theme,Container:TJSONObject; Data,Rows:TJSONData;
    Color,Commitment,Title:string; N,Matches,Limit:Integer;
    function Setting(const Name:string):TJSONData;
    begin
      Result:=Board.Find(Name);
      if Result=nil then Result:=Stored.Find(Name);
    end;
  begin
    Stored:=ExactObject(Board.Get('settings_json','{}'));
    try
      Color:=Board.Get('color','');
      if Color<>'' then
      begin
        Theme:=TJSONObject.Create(['color',Color]);
        Output.Add('wekanBoardTheme',Theme);
        Data:=Setting('customThemeColors');
        if (Data is TJSONArray) and (Data.Count>0) then Theme.Add('customColors',Data.Clone);
      end;
      Data:=Setting('announcement');
      if IncludeDescription and (Data is TJSONObject) then Output.Add('wekanAnnouncement',Data.Clone);
      Data:=Setting('personWipLimit');
      if (Data is TJSONNumber) and TryStrToInt(Data.AsString,Limit) and (Limit>=1) and (Limit<=99) then
        Output.Add('wekanPersonWipLimit',Limit);
      Data:=Setting('allowsListPolicies');
      if Data is TJSONBoolean then Output.Add('wekanAllowsListPolicies',Data.Clone);
      Data:=Setting('allowsSplitLists');
      if Data is TJSONBoolean then Output.Add('wekanAllowsSplitLists',Data.Clone);
      Data:=Setting('commitmentListId');
      if not (Data is TJSONString) or (Data.AsString='') then Exit;
      Commitment:=Data.AsString;
      Rows:=Board.Find('lists');
      if not (Rows is TJSONArray) then Exit;
      Title:='';
      for N:=0 to Rows.Count-1 do
      begin
        Container:=TJSONArray(Rows).Objects[N];
        if (Container.Get('_id','')=Commitment) and not Container.Get('archived',False) then
        begin Title:=Container.Get('title',''); Break; end;
      end;
      if Title='' then Exit;
      Matches:=0;
      for N:=0 to Rows.Count-1 do
      begin
        Container:=TJSONArray(Rows).Objects[N];
        if (Container.Get('title','')=Title) and not Container.Get('archived',False) then Inc(Matches);
      end;
      if Matches=1 then Output.Add('wekanCommitmentList',Title);
    finally Stored.Free; end;
  end;

begin
  Issues:=TJSONArray.Create;
  PortableDropdowns:=TJSONArray.Create;
  Output:=TJSONObject.Create(['board',TJSONObject.Create(['name',Board.Get('title','')]),
    'wekanTextFormat','markdown','issues',Issues,'wekanDropdownCatalogs',PortableDropdowns]);
  Lists:=TJSONObject.Create; Lanes:=TJSONObject.Create; People:=TJSONObject.Create; Labels:=TJSONObject.Create; Keys:=TJSONObject.Create;
  Categories:=TJSONObject.Create; Releases:=TJSONObject.Create; DisplayNames:=TJSONObject.Create;
  Definitions:=TJSONObject.Create; FieldKeys:=TJSONObject.Create;
  Sprints:=TJSONObject.Create; Ranks:=TJSONObject.Create; ComponentIDs:=TJSONObject.Create;
  Schema:=TJSONObject.Create; Output.Add('schema',Schema);
  FieldNames:=TJSONObject.Create; Output.Add('names',FieldNames);
  EstimateMappings:=0;
  FillChar(TimeFieldCounts,SizeOf(TimeFieldCounts),0);
  InvalidEstimateMapping:=False;
  NextField:=90001;
  try
    AddJiraReleaseCatalog;
    if not Board.Get('_jiraScoped',False) then AddPortableBoardSettings;
    if IncludeDescription and not Board.Get('_jiraScoped',False) then
    begin
      Value:=Board.Find('jiraProjectCategory');
      if Value is TJSONObject then Output.Objects['board'].Add('projectCategory',Value.Clone);
      Value:=Board.Find('jiraProjectIdentity');
      if Value is TJSONObject then Output.Objects['board'].Add('projectIdentity',Value.Clone);
    end;
    AddPortableContainers('lists','wekanLists');
    AddPortableContainers('swimlanes','wekanSwimlanes');
    IndexNames(Board.Get('swimlanes',TJSONArray(nil)),'title',Lanes);
    Values:=Board.Arrays['lists'];
    IndexNames(Values,'title',Lists);
    Row:=Board.Get('_jiraHistoricalLists',TJSONObject(nil));
    if Row<>nil then
      for I:=0 to Row.Count-1 do
        if Lists.Find(Row.Names[I])=nil then Lists.Add(Row.Names[I],Row.Items[I].Clone);

    for I:=0 to Values.Count-1 do
    begin
      Row:=Values.Objects[I];
      Tracking:=Row.Get('scrum',TJSONObject(nil));
      if Tracking=nil then Continue;
      Key:='';
      case Tracking.Get('category','') of
        'todo': Key:='new';
        'doing': Key:='indeterminate';
        'done': Key:='done';
      end;
      if Key<>'' then Categories.Add(Row.Get('_id',''),Key);
    end;
    if IncludeScrum then
    begin
      IndexSprints;

    end;
    Values:=Board.Get('scrumReleases',TJSONArray(nil));
    if Values<>nil then for I:=0 to Values.Count-1 do
      Releases.Add(Values.Objects[I].Get('_id',''),Values.Objects[I].Clone);
    if IncludePeople then
    begin
      Values:=Board.Arrays['users'];
      IndexNames(Values,'username',People);
      for I:=0 to Values.Count-1 do
      begin
        Row:=Values.Objects[I];
        Profile:=Row.Get('profile',TJSONObject(nil));
        if (Profile<>nil) and (Profile.Get('fullname','')<>'') then
          DisplayNames.Add(Row.Get('_id',''),Profile.Get('fullname',''));
      end;
    end;
    IndexNames(Board.Get('labels',TJSONArray(nil)),'name',Labels);
    if IncludeLabels then
    begin
      Values:=Board.Get('labels',TJSONArray(nil));
      LabelColors:=TJSONArray.Create;
      Components:=TJSONArray.Create;
      if Values<>nil then for I:=0 to Values.Count-1 do
      begin
        Row:=Values.Objects[I];
        Name:=Row.Get('name','');
        if (Name<>'') and (Row.Get('color','')<>'') then
          LabelColors.Add(TJSONObject.Create(['name',Name,'color',Row.Get('color','')]));
        Value:=Row.Find('jiraComponent');
        if (Name<>'') and (Value is TJSONObject) then
        begin
          Flow:=TJSONObject(Value.Clone);
          for Key in ['leadUserId','assigneeUserId','realAssigneeUserId'] do Flow.Delete(Key);
          ComponentIDs.Strings[Name]:=Flow.Get('id','');
          Flow.Add('name',Name);
          Components.Add(Flow);
        end;
      end;
      if LabelColors.Count>0 then Output.Add('wekanLabelColors',LabelColors) else LabelColors.Free;
      if Components.Count>0 then
      begin
        Output.Add('jiraProjectComponents',Components);
        if not Board.Get('_jiraScoped',False) then
        begin
          Names:=TJSONArray.Create;
          for I:=0 to Values.Count-1 do Names.Add(Values.Objects[I].Get('name',''));
          Output.Objects['board'].Add('labels',Names);
        end;
      end else Components.Free;
    end;
    Values:=Board.Arrays['customFields'];
    for I:=0 to Values.Count-1 do
    begin
      Row:=Values.Objects[I];
      Definitions.Add(Row.Get('_id',''),Row.Clone);
      FindEstimate(Row);
    end;
    if (EstimateMappings=1) and not InvalidEstimateMapping and (EstimateId<>'') then
    begin
      Output.Add('wekanScrumMapping',TJSONObject.Create(['estimateFieldId',EstimateKey,'estimateUnit',EstimateUnit]));
      Schema.Add(EstimateKey,TJSONObject.Create(['type','number']));
      Row:=Definitions.Objects[EstimateId];
      FieldNames.Add(EstimateKey,Row.Get('name',''));
    end
    else EstimateKey:='';
    Cards:=Board.Arrays['cards']; Comments:=Board.Arrays['comments']; Items:=Board.Arrays['checklistItems'];
    if IncludeScrum then IndexRanks;
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if IncludeJiraCard(Card) then
        Keys.Add(Card.Get('_id',''),'WEKAN-'+IntToStr(Keys.Count+1));
    end;
    if IncludeScrum then AddJiraSprintCatalog;
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I]; Id:=Card.Get('_id','');
      if Keys.Find(Id)=nil then Continue;
      Names:=TJSONArray.Create;
      Fields:=TJSONObject.Create(['summary',Card.Get('title',''),'description',Card.Get('description',''),
        'status',TJSONObject.Create(['name',Lists.Get(Card.Get('listId',''),'')]),'labels',Names]);
      Name:=Card.Get('jiraSourceStatus','');
      if Name<>'' then Fields.Objects['status'].Strings['name']:=Name;
      Row:=Card.Get('jiraSourcePriority',TJSONObject(nil));
      if (Row<>nil) and (Row.Get('name','')<>'') and ExecRegExpr('^[0-9]{1,20}$',Row.Get('id','')) then
        Fields.Add('priority',TJSONObject.Create(['id',Row.Strings['id'],'name',Row.Strings['name']]));
      Issue:=TJSONObject.Create(['key',Keys.Get(Id,''),'fields',Fields]);
      Issues.Add(Issue);
      if IsArchived(Card) then Issue.Add('wekanArchived',True);
      AddPortableChecklists(Board,Issue,People,Id,IncludePeople,IncludeDates);
      if IncludeDates then
      begin
        Dates:=TJSONObject.Create;
        for Key in ['startAt','receivedAt','endAt','reminderAt'] do CopyDate(Card,Dates,Key,Key);
        Name:=Card.Get('recurrenceInterval','');
        if (Name='daily') or (Name='weekly') or (Name='monthly') then Dates.Add('recurrence',Name);
        if Dates.Count>0 then Issue.Add('wekanCardDates',Dates) else Dates.Free;
        Value:=Card.Find('dueComplete');
        if Value is TJSONBoolean then Issue.Add('wekanDueComplete',Value.AsBoolean)
        else if Value is TJSONNumber then Issue.Add('wekanDueComplete',Value.AsInteger=1);
      end;
      if IncludePeople then
      begin
        Watchers:=ExportPeople(Board,People,Card.Get('watchers',TJSONArray(nil)),'name');
        if Watchers.Count>0 then Issue.Add('watchers',TJSONObject.Create(['watchers',Watchers]))
        else Watchers.Free;
      end;
      Name:=Lanes.Get(Card.Get('swimlaneId',''),'');
      if Name<>'' then Issue.Add('wekanSwimlane',Name);
      Name:=Lists.Get(Card.Get('listId',''),'');
      if Name<>'' then Issue.Add('wekanListName',Name);
      Name:=Card.Get('color','');
      if Name<>'' then Issue.Add('wekanCardColor',Name);
      Name:=Card.Get('cardKind','');
      if (Name='story') or (Name='task') then Issue.Add('wekanCardKind',Name);
      Value:=Card.Find('splitDone');
      if (Value is TJSONBoolean) and Value.AsBoolean then Issue.Add('wekanSplitDone',True);
      Flow:=Card.Get('flow',TJSONObject(nil));
      if (Flow<>nil) and Flow.Get('blocked',False) then
      begin
        Issue.Add('wekanBlocked',True);
        Name:=Flow.Get('blockedReason','');
        if Name<>'' then Issue.Add('wekanBlockedReason',Name);
      end;
      AffectedVersions:=TJSONArray.Create;
      IssueComponents:=TJSONArray.Create;
      Values:=Card.Get('labelIds',TJSONArray(nil));
      if Values<>nil then
        for J:=0 to Values.Count-1 do
        begin
          Name:=Labels.Get(Values.Strings[J],'');
          if not StartsStr('component:',Name) then Continue;
          Name:=Copy(Name,11,MaxInt);
          if Trim(Name)='' then Continue;
          for K:=0 to Values.Count-1 do
            if Labels.Get(Values.Strings[K],'')=Name then
            begin
              Row:=TJSONObject.Create(['name',Name]);
              Key:=ComponentIDs.Get(Name,'');
              if Key<>'' then Row.Add('id',Key);
              IssueComponents.Add(Row);
              Break;
            end;
        end;
      if Values<>nil then for J:=0 to Values.Count-1 do
      begin
        Name:=Labels.Get(Values.Strings[J],'');
        K:=0;
        while (K<IssueComponents.Count) and (IssueComponents.Objects[K].Get('name','')<>Name) and
          ('component:'+IssueComponents.Objects[K].Get('name','')<>Name) do Inc(K);
        if K<IssueComponents.Count then Continue;
        if StartsStr('affects:',Name) and (Trim(Copy(Name,9,MaxInt))<>'') then
        begin
          Name:=Copy(Name,9,MaxInt);
          K:=0;
          while (K<AffectedVersions.Count) and (AffectedVersions.Objects[K].Get('name','')<>Name) do Inc(K);
          if K=AffectedVersions.Count then AffectedVersions.Add(TJSONObject.Create(['name',Name]));
        end
        else if Name<>'' then Names.Add(Name);
      end;
      if AffectedVersions.Count>0 then Fields.Add('versions',AffectedVersions) else AffectedVersions.Free;
      if IssueComponents.Count>0 then Fields.Add('components',IssueComponents) else IssueComponents.Free;
      CopyDate(Card,Fields,'dueAt','duedate');
      CopyDate(Card,Fields,'endAt','resolutiondate');
      CopyDate(Card,Fields,'createdAt','created');
      CopyDate(Card,Fields,'modifiedAt','updated');
      Tracking:=nil;
      AddTimeSeconds('timeSpentSeconds',Card.Find('spentTime'));
      AddWorklogs;
      if IncludePeople then
      begin
        Name:=Assignee;
        if Name<>'' then Fields.Add('assignee',TJSONObject.Create(['name',Name]));
        Name:=Card.Get('requestedBy','');
        if Name='' then Name:=People.Get(Card.Get('userId',''),'');
        if Name<>'' then Fields.Add('reporter',TJSONObject.Create(['displayName',Name]));
      end;
      Key:=Keys.Get(Card.Get('parentId',''),'');
      if Key<>'' then Fields.Add('parent',TJSONObject.Create(['key',Key]));
      Links:=TJSONArray.Create; Fields.Add('issuelinks',Links);
      Values:=Card.Get('cardDependencies',TJSONArray(nil));
      if Values<>nil then for J:=0 to Values.Count-1 do
      begin
        Row:=Values.Objects[J]; Key:=Keys.Get(Row.Get('cardId',''),'');
        if Key='' then Continue;
        Direction:='outwardIssue';
        case Row.Get('type','') of
          'blocks': Relation:='Blocks';
          'is-blocked-by': begin Relation:='Blocks'; Direction:='inwardIssue'; end;
          'fixes': Relation:='Fixes';
          'is-fixed-by': begin Relation:='Fixes'; Direction:='inwardIssue'; end;
          'duplicates': Relation:='Duplicate';
          'is-duplicated-by': begin Relation:='Duplicate'; Direction:='inwardIssue'; end;
          else Relation:='Relates';
        end;
        Links.Add(TJSONObject.Create(['type',TJSONObject.Create(['name',Relation]),
          Direction,TJSONObject.Create(['key',Key])]));
      end;
      if Links.Count=0 then Fields.Delete('issuelinks');
      Subtasks:=TJSONArray.Create; Fields.Add('subtasks',Subtasks);
      for J:=0 to Items.Count-1 do
      begin
        Row:=Items.Objects[J];
        if Row.Get('cardId','')<>Id then Continue;
        Value:=Row.Find('isFinished');
        Key:=IfThen(((Value is TJSONBoolean) and Value.AsBoolean) or
          ((Value is TJSONNumber) and (Value.AsInteger=1)),'done','new');
        Subtasks.Add(TJSONObject.Create(['fields',TJSONObject.Create(['summary',Row.Get('title',''),
          'status',TJSONObject.Create(['statusCategory',TJSONObject.Create(['key',Key])])])]));
      end;
      if Subtasks.Count=0 then Fields.Delete('subtasks');
      Replies:=TJSONArray.Create; Fields.Add('comment',TJSONObject.Create(['comments',Replies]));
      for J:=0 to Comments.Count-1 do
      begin
        Row:=Comments.Objects[J];
        if Row.Get('cardId','')<>Id then Continue;
        Comment:=TJSONObject.Create(['body',Row.Get('text',''),'author',TJSONObject.Create]);
        Name:=People.Get(Row.Get('userId',''),'');
        if Name<>'' then Comment.Objects['author'].Add('name',Name);
        Name:=DisplayNames.Get(Row.Get('userId',''),'');
        if Name<>'' then Comment.Objects['author'].Add('displayName',Name);
        CopyDate(Row,Comment,'createdAt','created');
        if Row.Get('_id','')<>'' then Comment.Add('wekanCommentId',Row.Strings['_id']);
        if Row.Get('parentId','')<>'' then Comment.Add('wekanParentId',Row.Strings['parentId']);
        if IncludePeople and (Row.Find('wekanReactions') is TJSONArray) then
          Comment.Add('wekanReactions',Row.Find('wekanReactions').Clone);
        Replies.Add(Comment);
      end;
      if Replies.Count=0 then Fields.Delete('comment');
      AddCustomFields;
      if IncludePeople and not Anonymized then
      begin
        Row:=Card.Get('vote',TJSONObject(nil));
        if (Row<>nil) and Row.Get('public',False) then
        begin
          Watchers:=ExportPeople(Board,People,Row.Get('positive',TJSONArray(nil)),'name',True);
          if Watchers.Count>0 then
          begin
            Row:=Fields.Get('votes',TJSONObject(nil));
            if Row=nil then
            begin
              Row:=TJSONObject.Create(['votes',Watchers.Count]);
              Fields.Add('votes',Row);
            end
            else if Row.Get('votes',Int64(0))<Watchers.Count then Row.Integers['votes']:=Watchers.Count;
            Row.Add('voters',Watchers);
          end
          else Watchers.Free;
        end;
      end;
      AddPlanning;
      AddVersionLabels;
    end;
    if PortableDropdowns.Count=0 then Output.Delete('wekanDropdownCatalogs');
    if Schema.Count=0 then Output.Delete('schema');
    if FieldNames.Count=0 then Output.Delete('names');
    Result:=Output.FormatJSON([],2);
  finally
    Ranks.Free; ComponentIDs.Free; Sprints.Free; DisplayNames.Free; Releases.Free; Categories.Free; FieldKeys.Free; Definitions.Free; Keys.Free; Labels.Free; People.Free; Lanes.Free; Lists.Free; Output.Free;
  end;
end;

function OpenProjectExport(Board:TJSONObject; IncludePeople,IncludeDates:Boolean):string;
var Output,Lists,Lanes,People,Ids,Card,Entry,Links,Row,Activity,Embedded,SprintLinks,VersionLinks,Planning,Positions,Schema,FieldKeys,ChoiceKeys,ChoiceCatalogs,Details,Flow,Journal:TJSONObject;
  Cards,Elements,Comments,Activities,Definitions,LaneTitles,ListTitles,ListRows,ListLimits,JournalDetails,SourceDetails,PortableCatalogs:TJSONArray;
  Limit:Double;
  Values:TJSONData; Ranked,SeenRelations:TStringList;
  I,J,K,ParentId,PeopleCount:Integer; JournalId:Int64;
  CardId,Key,Name,Raw,Rendered:string;

  procedure AddLabels;
  var Rows, LabelIds, Names, Colors:TJSONArray; LabelRow:TJSONObject; K,N:Integer; Id,Title,Color:string;

    procedure AddSingleLink(const Key,Prefix:string);
    var Index:Integer; Title,Selected:string;
    begin
      Selected:='';
      for Index:=0 to Names.Count-1 do
      begin
        Title:=Names.Strings[Index];
        if Pos(Prefix,Title)<>1 then Continue;
        Title:=Trim(Copy(Title,Length(Prefix)+1,MaxInt));
        if Title='' then Continue;
        if (Selected<>'') and (Selected<>Title) then Exit;
        Selected:=Title;
      end;
      if Selected<>'' then Links.Add(Key,TJSONObject.Create(['title',Selected]));
    end;
    procedure AddCollectionLinks(const Key,Prefix,Legacy:string; OutputLinks:TJSONObject);
    var Index:Integer; Title:string; Seen:TStringList; Categories:TJSONArray;
    begin
      Seen:=TStringList.Create;
      Seen.CaseSensitive:=True;
      Categories:=TJSONArray.Create;
      try
        for Index:=0 to Names.Count-1 do
        begin
          Title:=Names.Strings[Index];
          if Pos(Prefix,Title)<>1 then Continue;
          Title:=Trim(Copy(Title,Length(Prefix)+1,MaxInt));
          if (Title='') or (Seen.IndexOf(Title)>=0) then Continue;
          Seen.Add(Title);
          Categories.Add(TJSONObject.Create(['title',Title]));
        end;
        if Categories.Count=0 then Exit;
        if (Categories.Count=1) and (Legacy<>'') then
        begin
          if OutputLinks.Find(Legacy)=nil then OutputLinks.Add(Legacy,Categories.Items[0].Clone)
          else if OutputLinks.Objects[Legacy].Get('title','')=Categories.Objects[0].Get('title','') then Exit;
        end;
        OutputLinks.Add(Key,Categories);
        Categories:=nil;
      finally
        Categories.Free;
        Seen.Free;
      end;
    end;

  begin
    Rows:=Board.Get('labels',TJSONArray(nil));
    LabelIds:=Card.Get('labelIds',TJSONArray(nil));
    if (Rows=nil) or (LabelIds=nil) then Exit;
    Names:=TJSONArray.Create;
    Colors:=TJSONArray.Create;
    for K:=0 to LabelIds.Count-1 do
    begin
      Id:=LabelIds.Items[K].AsString;
      for N:=0 to Rows.Count-1 do
      begin
        LabelRow:=Rows.Objects[N];
        if LabelRow.Get('_id','')<>Id then Continue;
        Title:=LabelRow.Get('name','');
        Color:=LabelRow.Get('color','');
        if Title<>'' then
        begin
          Names.Add(Title);
          if Color<>'' then Colors.Add(TJSONObject.Create(['name',Title,'color',Color]));
        end;
        Break;
      end;
    end;
    AddSingleLink('projectPhase','OpenProject phase: ');
    AddSingleLink('priority','priority:');
    AddCollectionLinks('targetVersions','version:','',Links);
    AddCollectionLinks('observedInVersions','observed-in:','',Links);
    AddCollectionLinks('labels','OpenProject label: ','',Links);
    AddCollectionLinks('categories','OpenProject category: ','category',Links);
    if Names.Count>0 then Entry.Add('wekanLabels',Names) else Names.Free;
    if Colors.Count>0 then Entry.Add('wekanLabelColors',Colors) else Colors.Free;
  end;

  procedure AddContainerColors(const Collection, OutputKey:string);
  var Rows, Colors:TJSONArray; Row,ColorRow:TJSONObject; K:Integer; Flag:TJSONData;
  begin
    Rows:=Board.Get(Collection,TJSONArray(nil));
    if Rows=nil then Exit;
    Colors:=TJSONArray.Create;
    for K:=0 to Rows.Count-1 do
    begin
      Row:=Rows.Objects[K];
      if not Row.Get('archived',False) and (Row.Get('color','')<>'') then
      begin
        ColorRow:=TJSONObject.Create(['title',Row.Get('title',''),'color',Row.Get('color','')]);
        Colors.Add(ColorRow);
        Flag:=Row.Find('cardsUseListColor');
        if (Collection='lists') and (Flag is TJSONBoolean) then ColorRow.Add('cardsUseListColor',Flag.Clone);
      end;
    end;
    if Colors.Count>0 then Output.Add(OutputKey,Colors) else Colors.Free;
  end;

  procedure PersonLink(const Relation,UserId:string);
  var UserName:string;
  begin
    UserName:=People.Get(UserId,'');
    if UserName<>'' then Links.Add(Relation,TJSONObject.Create(['title',UserName]));
  end;

  procedure AddPlanning(const SourceKey,Collection,Kind,DescriptionKey,EndKey:string;
    Index:TJSONObject; IsSprint:Boolean);
  var Source,Records:TJSONArray; RecordRow,Item,Link:TJSONObject;
    K,Number:Integer; State,Title,Status,StartDay,EndDay:string;
  begin
    Source:=Board.Get(SourceKey,TJSONArray(nil));
    if (Source=nil) or (Source.Count=0) then Exit;
    Records:=TJSONArray.Create; Embedded.Add(Collection,Records);
    for K:=0 to Source.Count-1 do
    begin
      RecordRow:=Source.Objects[K];
      Number:=Records.Count+1; State:=RecordRow.Get('state','');
      Title:=RecordRow.Get('name','');
      Item:=TJSONObject.Create(['_type',Kind,'id',Number,'name',Title]);
      Records.Add(Item);
      if RecordRow.Get(DescriptionKey,'')<>'' then
        Item.Add('description',TJSONObject.Create(['raw',RecordRow.Get(DescriptionKey,'')]));
      StartDay:=Copy(RecordRow.Get('plannedStart',''),1,10);
      EndDay:=Copy(RecordRow.Get('plannedEnd',''),1,10);
      if (StartDay='') or (EndDay='') or (StartDay<=EndDay) then
      begin
        if StartDay<>'' then Item.Add('startDate',StartDay);
        if EndDay<>'' then Item.Add(EndKey,EndDay);
      end;
      Link:=TJSONObject.Create(['href','/api/v3/'+Collection+'/'+IntToStr(Number),'title',Title]);
      Index.Add(RecordRow.Get('_id',''),Link);
      if IsSprint then
      begin
        Status:='in_planning'; Title:='In planning';
        case State of
          'active':begin Status:='active'; Title:='Active'; end;
          'closed':begin Status:='completed'; Title:='Completed'; end;
        end;
        Item.Add('_links',TJSONObject.Create(['self',Link.Clone,'status',TJSONObject.Create([
          'href','urn:openproject-org:api:v3:sprints:status:'+Status,'title',Title])]));
      end else
      begin
        Status:='open';
        if State='released' then Status:='closed'
        else if RecordRow.Get('openProjectVersionLocked',False) then Status:='locked';
        Item.Add('status',Status);
        if RecordRow.Get('openProjectVersionSharing','')<>'' then
          Item.Add('sharing',RecordRow.Strings['openProjectVersionSharing']);
      end;
    end;
  end;

  procedure PlanningLink(const Field,Relation:string; Index:TJSONObject);
  var Link:TJSONData;
  begin
    Link:=Index.Find(Field);
    if Link<>nil then Links.Add(Relation,Link.Clone);
  end;

  procedure AddTargetVersions;
  var Assigned, Targets:TJSONArray; Seen:TStringList; K:Integer;
    procedure AddVersion(Value:TJSONData);
    var Id:string; Link:TJSONData;
    begin
      if not (Value is TJSONString) then Exit;
      Id:=Value.AsString;
      if (Id='') or (Seen.IndexOf(Id)>=0) then Exit;
      Seen.Add(Id);
      Link:=VersionLinks.Find(Id);
      if Link<>nil then
      begin
        if Links.Find('version')=nil then Links.Add('version',Link.Clone);
        Targets.Add(Link.Clone);
      end;
    end;
  begin
    Targets:=TJSONArray.Create;
    Seen:=TStringList.Create;
    try
      Seen.CaseSensitive:=True;
      AddVersion(Planning.Find('releaseId'));
      Assigned:=Planning.Get('releaseIds',TJSONArray(nil));
      if Assigned<>nil then
        for K:=0 to Assigned.Count-1 do AddVersion(Assigned.Items[K]);
      if Seen.Count>0 then
      begin
        Links.Delete('targetVersions');
        Links.Add('targetVersions',Targets);
        Targets:=nil;
      end;
    finally Seen.Free; Targets.Free; end;
  end;

  procedure AddDuration(const Key,Pattern:string; Value:TJSONData; AllowZero:Boolean);
  var Hours:Double; Decimal:TFormatSettings;
  begin
    if not (Value is TJSONNumber) then Exit;
    Hours:=Value.AsFloat;
    if IsNan(Hours) or IsInfinite(Hours) or (Hours<0) or (Hours>MaxDouble/100) or
      ((Hours=0) and not AllowZero) then Exit;
    Decimal:=DefaultFormatSettings; Decimal.DecimalSeparator:='.';
    Entry.Add(Key,'PT'+FormatFloat(Pattern,Hours,Decimal)+'H');
  end;

  procedure AddNumericField(Fields:TJSONObject; const Name,Key:string; Maximum:Double);
  var Value:TJSONData; Number:Double;
  begin
    Value:=Fields.Find(Name);
    if not (Value is TJSONNumber) then Exit;
    Number:=Value.AsFloat;
    if not IsNan(Number) and (Number>=0) and (Number<=Maximum) then Entry.Add(Key,Value.Clone);
  end;

  function AddChoice(Definition,Settings:TJSONObject; Raw:TJSONData):Boolean;
  var Options,Catalog,Portable,Selected:TJSONArray; Option,Link:TJSONObject;
    K,N,Suffix:Integer; Href,ItemType,ChoiceType,Id,Name,UniqueName,ExportKey,Kind,OptionId:string;
    Local,Multi:Boolean; LinksById:TJSONObject;
    function NameUsed(const Candidate:string):Boolean;
    var N:Integer;
    begin
      for N:=0 to Definitions.Count-1 do
        if Definitions.Objects[N].Get('name','')=Candidate then Exit(True);
      for N:=0 to Schema.Count-1 do
        if Schema.Objects[Schema.Names[N]].Get('name','')=Candidate then Exit(True);
      Result:=False;
    end;
  begin
    Result:=False;
    Kind:=Definition.Get('type','');
    Multi:=Kind='dropdownMultiSelect';
    if not Multi and (Kind<>'dropdown') then Exit;
    if (Multi and not (Raw is TJSONArray)) or (not Multi and not (Raw is TJSONString)) then Exit;
    Options:=Settings.Get('dropdownItems',TJSONArray(nil));
    if (Options=nil) or (Options.Count=0) then Exit;
    LinksById:=TJSONObject.Create;
    Catalog:=TJSONArray.Create;
    Portable:=TJSONArray.Create;
    Selected:=TJSONArray.Create;
    try
      ChoiceType:='';
      Local:=False;
      for K:=0 to Options.Count-1 do
      begin
        Option:=Options.Objects[K];
        Href:=Option.Get('openProjectHref','');
        Name:=Option.Get('name','');
        Link:=TJSONObject.Create(['title',Name]);
        LinksById.Add(Option.Get('_id',''),Link);
        if Href='' then
        begin
          Portable.Add(Name);
          Local:=True;
          Continue;
        end;
        if ExecRegExpr('^/api/v3/custom_options/[1-9][0-9]{0,15}$',Href) then ItemType:='CustomOption'
        else if ExecRegExpr('^/api/v3/versions/[1-9][0-9]{0,15}$',Href) then ItemType:='Version'
        else Exit;
        if (ChoiceType<>'') and (ChoiceType<>ItemType) then Exit;
        ChoiceType:=ItemType;
        Link.Add('href',Href);
        Portable.Add(Link.Clone);
        Catalog.Add(TJSONObject.Create(['_links',TJSONObject.Create(['self',Link.Clone])]));
      end;
      if ChoiceType='' then ChoiceType:='CustomOption';
      if Multi then
      begin
        ChoiceType:='[]'+ChoiceType;
        for N:=0 to Raw.Count-1 do
        begin
          if not (Raw.Items[N] is TJSONString) then Continue;
          OptionId:=Raw.Items[N].AsString;
          if LinksById.Find(OptionId)<>nil then Selected.Add(LinksById.Find(OptionId).Clone);
        end;
      end
      else if LinksById.Find(Raw.AsString)<>nil then Selected.Add(LinksById.Find(Raw.AsString).Clone);
      if Selected.Count=0 then Exit;
      Id:=Definition.Get('_id','');
      ExportKey:=ChoiceKeys.Get(Id,'');
      if ExportKey='' then
      begin
        Name:=Definition.Get('name','');
        UniqueName:=Name;
        for K:=0 to Schema.Count-1 do
          if Schema.Objects[Schema.Names[K]].Get('name','')=UniqueName then
          begin
            Suffix:=2;
            repeat
              UniqueName:=Name+' ('+IntToStr(Suffix)+')';
              Inc(Suffix);
            until not NameUsed(UniqueName);
            Break;
          end;
        ExportKey:='customField'+IntToStr(Schema.Count+1);
        ChoiceKeys.Add(Id,ExportKey);
        Schema.Add(ExportKey,TJSONObject.Create(['name',UniqueName,'type',ChoiceType]));
        if Local then PortableCatalogs.Add(TJSONObject.Create(['name',UniqueName,'type',Kind,'options',Portable.Clone]))
        else ChoiceCatalogs.Add(ExportKey,Catalog.Clone);
      end;
      if Multi then Links.Add(ExportKey,Selected.Clone)
      else Links.Add(ExportKey,Selected.Items[0].Clone);
      Result:=True;
    finally Selected.Free; Portable.Free; Catalog.Free; LinksById.Free; end;
  end;

  procedure AddWorkDuration(Fields:TJSONObject; const Name,Key:string);
  var Value:TJSONData; Hours:Double;
  begin
    Value:=Fields.Find(Name);
    if not (Value is TJSONNumber) then Exit;
    Hours:=Value.AsFloat;
    if IsNan(Hours) or (Hours<0) or (Hours>1e12) then Exit;
    Entry.Add(Key,'PT'+IntToStr(Round(Hours*3600))+'S');
  end;

  procedure AddCustomFields;
  const Flags:array[0..1] of string=('scheduleManually','ignoreNonWorkingDays');
    DerivedDates:array[0..1] of string=('derivedStartDate','derivedDueDate');
    ResourceLinks:array[0..4] of string=('budget','project','status','type','category');
  var Fields:TJSONObject; K,N:Integer; Name,ExportKey,ScalarType,SourceKey,RemoteKey:string; Assignments:TJSONArray; Assignment,Definition,Settings,Spec:TJSONObject; Raw:TJSONData;
  begin
    if Definitions=nil then Exit;
    Fields:=ExportCardFields(Card,Definitions,ectJSON,True);
    try
      AddWorkDuration(Fields,'Estimated time (hours)','estimatedTime');
      AddWorkDuration(Fields,'Remaining time (hours)','remainingTime');
      AddWorkDuration(Fields,'Total estimated time (hours)','derivedEstimatedTime');
      AddWorkDuration(Fields,'Total remaining time (hours)','derivedRemainingTime');
      AddNumericField(Fields,'Total progress (%)','derivedPercentageDone',100);
      AddNumericField(Fields,'OpenProject backlog position','wekanSourceBacklogPosition',1e12);
      for RemoteKey in Flags do
      begin
        SourceKey:=IfThen(RemoteKey='scheduleManually','OpenProject manual scheduling','OpenProject allow non-working days');
        Raw:=Fields.Find(SourceKey);
        if Raw is TJSONBoolean then Entry.Add(RemoteKey,Raw.Clone);
      end;
      for RemoteKey in DerivedDates do
      begin
        SourceKey:=IfThen(RemoteKey='derivedStartDate','Derived start date','Derived due date');
        Name:=Fields.Get(SourceKey,'');
        if Length(Name)>=10 then Entry.Add(RemoteKey,Copy(Name,1,10));
      end;
      Name:=Fields.Get('OpenProject scheduled duration','');
      if Name<>'' then Entry.Add('duration',Name);
      Name:=Fields.Get('OpenProject source workspace path','');
      if ExecRegExpr('^/api/v3/(projects|workspaces)/[1-9][0-9]{0,15}$',Name) then Entry.Add('wekanSourceWorkspace',Name);
      for RemoteKey in ResourceLinks do
      begin
        case RemoteKey of
          'budget': SourceKey:='OpenProject budget name';
          'project': SourceKey:='OpenProject workspace name';
          else SourceKey:='OpenProject work package '+RemoteKey;
        end;
        Name:=Fields.Get(SourceKey,'');
        if Name='' then Continue;
        Links.Delete(RemoteKey);
        Links.Add(RemoteKey,TJSONObject.Create(['title',Name]));
      end;
      Assignments:=Card.Get('customFields',TJSONArray(nil));
      if Assignments<>nil then
        for K:=0 to Assignments.Count-1 do
        begin
          Assignment:=Assignments.Objects[K];
          if not (Assignment.Find('value') is TJSONNull) then Continue;
          for N:=0 to Definitions.Count-1 do
          begin
            if Definitions.Objects[N].Get('_id','')<>Assignment.Get('_id','') then Continue;
            Name:=Definitions.Objects[N].Get('name','');
            if Name='Estimated time (hours)' then Entry.Add('estimatedTime',TJSONNull.Create)
            else if Name='Remaining time (hours)' then Entry.Add('remainingTime',TJSONNull.Create)
            else if Name='Progress (%)' then Entry.Add('percentageDone',TJSONNull.Create);
            Break;
          end;
        end;

      AddNumericField(Fields,'Progress (%)','percentageDone',100);
      AddNumericField(Fields,'Story points','storyPoints',MaxDouble);
      Name:=Fields.Get('OpenProject source parent path','');
      if ExecRegExpr('^/api/v3/work_packages/[1-9][0-9]{0,15}$',Name) then
      begin
        Entry.Add('wekanSourceParent',Name);
        Fields.Delete('OpenProject source parent path');
      end;
      if Assignments<>nil then
        for K:=0 to Assignments.Count-1 do
        begin
          Assignment:=Assignments.Objects[K];
          Raw:=Assignment.Find('value');
          if Raw=nil then Continue;
          for N:=0 to Definitions.Count-1 do
          begin
            Definition:=Definitions.Objects[N];
            if Definition.Get('_id','')<>Assignment.Get('_id','') then Continue;
            Settings:=Definition.Get('settings',TJSONObject(nil));
            if Settings=nil then Break;
            if AddChoice(Definition,Settings,Raw) then
            begin
              Fields.Delete(Definition.Get('name',''));
              Break;
            end;
            ScalarType:=Settings.Get('openProjectScalarType','');
            if Settings.Get('openProjectDateOnly',False) then ScalarType:='Date'
            else if Settings.Get('openProjectLink',False) then ScalarType:='Link'
            else if Settings.Get('openProjectFormattable',False) then ScalarType:='Formattable';
            if ScalarType='' then Break;
            Name:=Definition.Get('name','');
            ExportKey:=FieldKeys.Get(Name,'');
            if ExportKey='' then
            begin
              ExportKey:='customField'+IntToStr(Schema.Count+1);
              FieldKeys.Add(Name,ExportKey);
              Spec:=TJSONObject.Create(['name',Name,'type',ScalarType]);
              Schema.Add(ExportKey,Spec);
            end;
            if Raw is TJSONNull then Entry.Add(ExportKey,TJSONNull.Create)
            else if ScalarType='Date' then Entry.Add(ExportKey,Copy(Raw.AsString,1,10))
            else Entry.Add(ExportKey,Raw.Clone);
            Fields.Delete(Name);
            Break;
          end;
        end;
      if Fields.Get('OpenProject milestone',False) then
      begin
        Fields.Delete('OpenProject milestone');
        if IncludeDates then
        begin
          CopyDate(Card,Entry,'dueAt','date');
          if Entry.Find('date')=nil then Entry.Add('date',TJSONNull.Create)
          else Entry.Strings['date']:=Copy(Entry.Strings['date'],1,10);
        end;
      end;
      for K:=0 to Fields.Count-1 do
      begin
        Name:=Fields.Names[K];
        ExportKey:=FieldKeys.Get(Name,'');
        if ExportKey='' then
        begin
          ExportKey:='customField'+IntToStr(Schema.Count+1);
          FieldKeys.Add(Name,ExportKey);
          Schema.Add(ExportKey,TJSONObject.Create(['name',Name]));
        end;
        Entry.Add(ExportKey,Fields.Items[K].Clone);
      end;
    finally Fields.Free; end;
  end;

  function WorkPackageLink(Number:Integer):TJSONObject;
  begin
    Result:=TJSONObject.Create(['href','/api/v3/work_packages/'+IntToStr(Number)]);
  end;

  procedure AddWatchers;
  var Rows:TJSONArray;
  begin
    if not IncludePeople then Exit;
    Rows:=ExportPeople(Board,People,Card.Get('watchers',TJSONArray(nil)),'login');
    if Rows.Count>0 then Details.Add('watchers',TJSONObject.Create(['elements',Rows]))
    else Rows.Free;
  end;

  procedure AddRelations;
  var Dependencies,Rows:TJSONArray; Dependency:TJSONObject;
    K,Origin,Target,First,Last:Integer; Kind,Identity,RelationKey:string;
  begin
    Dependencies:=Card.Get('cardDependencies',TJSONArray(nil));
    if Dependencies=nil then Exit;
    Origin:=Ids.Integers[CardId];
    Rows:=nil;
    for K:=0 to Dependencies.Count-1 do
    begin
      if not (Dependencies.Items[K] is TJSONObject) then Continue;
      Dependency:=Dependencies.Objects[K];
      Target:=Ids.Get(Dependency.Get('cardId',''),0);
      if (Target=0) or (Origin=Target) then Continue;
      First:=Origin; Last:=Target;
      case Dependency.Get('type','') of
        'blocks': begin Kind:='blocks'; Identity:=Kind; end;
        'is-blocked-by': begin Kind:='blocked'; Identity:='blocks'; First:=Target; Last:=Origin; end;
        'duplicates': begin Kind:='duplicates'; Identity:=Kind; end;
        'is-duplicated-by': begin Kind:='duplicated'; Identity:='duplicates'; First:=Target; Last:=Origin; end;
        'related-to': begin Kind:='relates'; Identity:=Kind; First:=Min(Origin,Target); Last:=Max(Origin,Target); end;
        else Continue;
      end;
      RelationKey:=Identity+':'+IntToStr(First)+':'+IntToStr(Last);
      if SeenRelations.IndexOf(RelationKey)>=0 then Continue;
      SeenRelations.Add(RelationKey);
      if Rows=nil then
      begin
        Rows:=TJSONArray.Create;
        Details.Add('relations',Rows);
      end;
      Rows.Add(TJSONObject.Create(['_type','Relation','type',Kind,
        '_links',TJSONObject.Create(['from',WorkPackageLink(Origin),'to',WorkPackageLink(Target)])]));
    end;
  end;

begin
  Elements:=TJSONArray.Create;
  Embedded:=TJSONObject.Create(['elements',Elements]);
  ChoiceCatalogs:=TJSONObject.Create;
  Embedded.Add('customFieldCatalogs',ChoiceCatalogs);
  PortableCatalogs:=TJSONArray.Create;
  Output:=TJSONObject.Create(['_embedded',Embedded,'wekanDropdownCatalogs',PortableCatalogs]);
  if Board.Get('title','')<>'' then
    Output.Add('_links',TJSONObject.Create(['self',TJSONObject.Create(['title',Board.Strings['title']])]));
  if Board.Get('description','')<>'' then
    Output.Add('description',TJSONObject.Create(['raw',Board.Strings['description']]));
  SprintLinks:=TJSONObject.Create; VersionLinks:=TJSONObject.Create;
  Lists:=TJSONObject.Create; Lanes:=TJSONObject.Create; People:=TJSONObject.Create; Ids:=TJSONObject.Create;
  Ranked:=TStringList.Create; Positions:=TJSONObject.Create;
  Schema:=TJSONObject.Create; FieldKeys:=TJSONObject.Create; ChoiceKeys:=TJSONObject.Create; SeenRelations:=TStringList.Create; SeenRelations.Sorted:=True;
  try
    Definitions:=Board.Get('customFields',TJSONArray(nil));
    AddPlanning('scrumSprints','sprints','Sprint','goal','finishDate',SprintLinks,True);
    AddPlanning('scrumReleases','versions','Version','notes','endDate',VersionLinks,False);
    IndexNames(Board.Arrays['lists'],'title',Lists);
    if Lists.Count>0 then
    begin
      ListTitles:=TJSONArray.Create;
      Output.Add('wekanLists',ListTitles);
      for I:=0 to Lists.Count-1 do ListTitles.Add(Lists.Items[I].AsString);
    end;
    IndexNames(Board.Get('swimlanes',TJSONArray(nil)),'title',Lanes);
    Values:=Board.Find('labels');
    if Values is TJSONArray then
    begin
      ListTitles:=TJSONArray.Create;
      for I:=0 to Values.Count-1 do
      begin
        Row:=TJSONArray(Values).Objects[I];
        Name:=Row.Get('name','');
        if Name<>'' then ListTitles.Add(TJSONObject.Create(['name',Name,'color',Row.Get('color','')]));
      end;
      if ListTitles.Count>0 then Output.Add('wekanBoardLabels',ListTitles) else ListTitles.Free;
    end;
    AddContainerColors('lists','wekanListColors');
    ListRows:=Board.Arrays['lists'];
    ListLimits:=TJSONArray.Create;
    for I:=0 to ListRows.Count-1 do
    begin
      Row:=ListRows.Objects[I];
      Values:=Row.Find('wipLimit');
      if Row.Get('archived',False) then Continue;
      if Values is TJSONObject then
      begin
        Limit:=TJSONObject(Values).Get('value',0.0);
        if (Limit>=1) and (Limit<=9007199254740991) then ListLimits.Add(TJSONObject.Create(['title',Row.Get('title',''),'value',Limit,
          'enabled',TJSONObject(Values).Get('enabled',False),'soft',TJSONObject(Values).Get('soft',False)]));
      end
      else
      begin
        Limit:=Row.Get('wip_value',0.0);
        if (Limit>=1) and (Limit<=9007199254740991) then ListLimits.Add(TJSONObject.Create(['title',Row.Get('title',''),'value',Limit,
          'enabled',Row.Get('wip_enabled',0)=1,'soft',Row.Get('wip_soft',0)=1]));
      end;
    end;
    if ListLimits.Count>0 then Output.Add('wekanListLimits',ListLimits) else ListLimits.Free;
    AddContainerColors('swimlanes','wekanSwimlaneColors');
    if Lanes.Count>0 then
    begin
      LaneTitles:=TJSONArray.Create;
      Output.Add('wekanSwimlanes',LaneTitles);
      for I:=0 to Lanes.Count-1 do LaneTitles.Add(Lanes.Items[I].AsString);
    end;
    IndexNames(Board.Arrays['users'],'username',People);
    Cards:=Board.Arrays['cards']; Comments:=Board.Arrays['comments'];
    CollectRankedCards(Cards,Ranked);
    for I:=0 to Ranked.Count-1 do
      Positions.Add(TJSONObject(Ranked.Objects[I]).Get('_id',''),I+1);
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if not Card.Get('archived',False) then Ids.Add(Card.Get('_id',''),Ids.Count+1);
    end;
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I]; CardId:=Card.Get('_id','');
      if Card.Get('archived',False) then Continue;
      Links:=TJSONObject.Create(['status',TJSONObject.Create(['title',Lists.Get(Card.Get('listId',''),'')])]);
      Entry:=TJSONObject.Create(['id',Ids.Integers[CardId],'subject',Card.Get('title',''),
        'description',TJSONObject.Create(['raw',Card.Get('description','')]),'_links',Links]);
      Elements.Add(Entry);
      AddCustomFields;
      AddPortableChecklists(Board,Entry,People,CardId,IncludePeople,IncludeDates);
      AddLabels;
      Name:=Lanes.Get(Card.Get('swimlaneId',''),'');
      if Name<>'' then Entry.Add('wekanSwimlane',Name);
      AddDuration('spentTime','0.####',Card.Find('spentTime'),False);
      if Positions.Find(CardId)<>nil then Entry.Add('position',Positions.Integers[CardId]);
      Planning:=Card.Get('scrum',TJSONObject(nil));
      if Planning<>nil then
      begin
        if Positions.Find(CardId)<>nil then
        begin
          Values:=Planning.Find('backlogRank');
          if (Entry.Find('wekanSourceBacklogPosition')=nil) and (Values is TJSONNumber) and
            (Values.AsFloat<>Positions.Integers[CardId]) then
            Entry.Add('wekanSourceBacklogPosition',Values.Clone);
        end;
        PlanningLink(Planning.Get('sprintId',''),'sprint',SprintLinks);
        PlanningLink(PrimaryScrumReleaseId(Planning),'version',VersionLinks);
        AddTargetVersions;
      end;
      if Entry.Find('date')=nil then CopyDate(Card,Entry,'dueAt','dueDate');
      CopyDate(Card,Entry,'startAt','startDate');
      CopyDate(Card,Entry,'createdAt','createdAt');
      if IncludeDates and (Card.Get('openProjectSourceUpdated','')<>'') then
        Entry.Add('updatedAt',Card.Strings['openProjectSourceUpdated'])
      else CopyDate(Card,Entry,'modifiedAt','updatedAt');
      Name:=Lists.Get(Card.Get('listId',''),'');
      if Name<>'' then Entry.Add('wekanListName',Name);
      CopyDate(Card,Entry,'endAt','wekanEndAt');
      CopyDate(Card,Entry,'receivedAt','wekanReceivedAt');
      if Card.Get('color','')<>'' then Entry.Add('wekanCardColor',Card.Strings['color']);
      Name:=Card.Get('cardKind','');
      if (Name='story') or (Name='task') then Entry.Add('wekanCardKind',Name);
      Values:=Card.Find('splitDone');
      if (Values is TJSONBoolean) and Values.AsBoolean then Entry.Add('wekanSplitDone',True);
      Flow:=Card.Get('flow',TJSONObject(nil));
      if (Flow<>nil) and Flow.Get('blocked',False) then
      begin
        Entry.Add('wekanBlocked',True);
        Name:=Flow.Get('blockedReason','');
        if Name<>'' then Entry.Add('wekanBlockedReason',Name);
      end;
      if IncludeDates then
      begin
        CopyDate(Card,Entry,'reminderAt','wekanReminderAt');
        if Card.Get('recurrenceInterval','')<>'' then
          Entry.Add('wekanRecurrence',Card.Strings['recurrenceInterval']);
        Values:=Card.Find('dueComplete');
        if Values is TJSONBoolean then Entry.Add('wekanDueComplete',Values.AsBoolean)
        else if Values is TJSONNumber then Entry.Add('wekanDueComplete',Values.AsInteger=1);
      end;
      PeopleCount:=0;
      for Key in ['assignees','members'] do
      begin
        Values:=Card.Find(Key);
        if Values is TJSONArray then for J:=0 to Values.Count-1 do
        begin
          Name:=Values.Items[J].AsString;
          if (PeopleCount>=2) or (People.Get(Name,'')='') then Continue;
          if PeopleCount=0 then PersonLink('assignee',Name)
          else PersonLink('responsible',Name);
          Inc(PeopleCount);
        end;
      end;
      PersonLink('author',Card.Get('userId',''));
      ParentId:=Ids.Get(Card.Get('parentId',''),0);
      if ParentId>0 then
      begin
        if Entry.Find('wekanSourceParent')=nil then Entry.Add('wekanSourceParent',TJSONNull.Create);
        Links.Add('parent',WorkPackageLink(ParentId));
      end;
      Activities:=TJSONArray.Create;
      Details:=TJSONObject.Create(['activities',Activities]);
      Entry.Add('_embedded',Details);
      for J:=0 to Comments.Count-1 do
      begin
        Row:=Comments.Objects[J];
        if Row.Get('cardId','')<>CardId then Continue;
        Name:=People.Get(Row.Get('userId',''),'');
        Links:=TJSONObject.Create(['user',TJSONObject.Create]);
        if Name<>'' then Links.Objects['user'].Add('title',Name);
        Activity:=TJSONObject.Create(['_type','Activity::Comment',
          'comment',TJSONObject.Create(['raw',Row.Get('text','')]),'_links',Links]);
        Journal:=Row.Get('openProjectJournal',TJSONObject(nil));
        if Journal<>nil then
        begin
          SourceDetails:=Journal.Get('details',TJSONArray(nil));
          if (SourceDetails<>nil) and (SourceDetails.Count>0) then
          begin
            Raw:=Journal.Get('comment','');
            Rendered:='**OpenProject activity**';
            for K:=0 to SourceDetails.Count-1 do Rendered:=Rendered+#10#10+SourceDetails.Strings[K];
            if Raw<>'' then Rendered:=Raw+#10#10+Rendered;
            if (Rendered=Row.Get('text','')) or ((Journal.Get('author','')<>'') and
              (Journal.Get('author','')+': '+Rendered=Row.Get('text',''))) then
            begin
              if Raw='' then Activity.Strings['_type']:='Activity';
              Activity.Objects['comment'].Strings['raw']:=Raw;
              JournalDetails:=TJSONArray.Create;
              Activity.Add('details',JournalDetails);
              for K:=0 to SourceDetails.Count-1 do
                JournalDetails.Add(TJSONObject.Create(['format','custom','raw',SourceDetails.Strings[K]]));
              if TryStrToInt64(Journal.Get('id',''),JournalId) and
                (JournalId>0) and (JournalId<=9007199254740991) then Activity.Add('id',JournalId);
            end;
          end;
        end;
        if Row.Get('_id','')<>'' then Activity.Add('wekanCommentId',Row.Strings['_id']);
        if Row.Get('parentId','')<>'' then Activity.Add('wekanParentId',Row.Strings['parentId']);
        if IncludePeople and (Row.Find('wekanReactions') is TJSONArray) then
          Activity.Add('wekanReactions',Row.Find('wekanReactions').Clone);
        CopyDate(Row,Activity,'createdAt','createdAt');
        Activities.Add(Activity);
      end;
      if Activities.Count=0 then Details.Delete('activities');
      AddWatchers;
      AddRelations;
      if Details.Count=0 then Entry.Delete('_embedded');
    end;
    if PortableCatalogs.Count=0 then Output.Delete('wekanDropdownCatalogs');
    if ChoiceCatalogs.Count=0 then Embedded.Delete('customFieldCatalogs');
    if Schema.Count>0 then Embedded.Add('schemas',TJSONArray.Create([Schema.Clone]));
    Result:=Output.FormatJSON([],2);
  finally SeenRelations.Free; Schema.Free; ChoiceKeys.Free; FieldKeys.Free; Positions.Free; Ranked.Free; SprintLinks.Free; VersionLinks.Free;
    Ids.Free; People.Free; Lists.Free; Lanes.Free; Output.Free;
  end;
end;

function GitIssueExport(Board:TJSONObject; GitLab:Boolean):string;
var Issues, Cards, Labels, People, Lists, Comments, Assignees, Tags, Replies:TJSONArray;
  LabelNames, UserNames, ListNames, Issue, Card, Entry, Reply, Meta, TimeStats:TJSONObject;
  Values, Value:TJSONData;
  ClosedList:TRegExpr;
  Closed:Boolean;
  I,J:Integer;
  Key, Name, Text, EstimateID, WeightID, TasksID, PersonKey, ReleaseID:string;
  Estimate:Double;
  Slash:SizeInt;
  TaskDone,TaskCount:Int64;
  Decimal:TFormatSettings;
  SprintExports,ReleaseExports,SprintNames,ReleaseNames:TJSONObject;
  PlanningLines,ReleaseIds:TStringList; PlanningLine:string;

  function SourcePlanningID(RecordData:TJSONObject):Int64;
  var Source:TJSONObject;
  begin
    Result:=0;
    Source:=RecordData.Get('provenance',TJSONObject(nil));
    if (Source=nil) or (Source.Get('system','')<>'gitlab') or
       not TryStrToInt64(Source.Get('recordId',''),Result) or
       (Result<1) or (Result>9007199254740991) then Result:=0;
  end;

  procedure BuildPlanning(const CollectionName:string; Output:TJSONObject; Sprint:Boolean);
  var Data:TJSONArray; Source, Target:TJSONObject; K, StateCode:Integer;
    State, StartDay, EndDay:string;
    PlanID, Candidate, IID:Int64;
    Used,ReservedIIDs:TStringList;
    PlanIDs:array of Int64;
    N:Integer;
    function SourceIID(RecordData:TJSONObject):Int64;
    var Provenance:TJSONObject;
    begin
      Result:=0;
      Provenance:=RecordData.Get('provenance',TJSONObject(nil));
      if (Provenance=nil) or (Provenance.Get('system','')<>'gitlab') or
         not TryStrToInt64(Provenance.Get('gitlabIID',''),Result) or
         (Result<1) or (Result>9007199254740991) then Result:=0;
    end;

  begin
    Data:=Board.Get(CollectionName,TJSONArray(nil));
    if Data=nil then Exit;
    Used:=TStringList.Create;
    ReservedIIDs:=TStringList.Create;
    try
      SetLength(PlanIDs,Data.Count);
      for N:=0 to Data.Count-1 do
      begin
        Candidate:=SourceIID(Data.Objects[N]);
        if Candidate>0 then ReservedIIDs.Add(IntToStr(Candidate));
        Candidate:=SourcePlanningID(Data.Objects[N]);
        if (Candidate=0) or (Used.IndexOf(IntToStr(Candidate))>=0) then Continue;
        Used.Add(IntToStr(Candidate));
        PlanIDs[N]:=Candidate;
      end;
      Candidate:=1;
      for K:=0 to Data.Count-1 do
      begin
        Source:=Data.Objects[K];
        State:=Source.Get('state','');
        if PlanIDs[K]=0 then
        begin
          while Used.IndexOf(IntToStr(Candidate))>=0 do Inc(Candidate);
          PlanIDs[K]:=Candidate;
          Inc(Candidate);
        end;
        PlanID:=PlanIDs[K];
        IID:=SourceIID(Source);
        if IID=0 then
        begin
          IID:=PlanID;
          while ReservedIIDs.IndexOf(IntToStr(IID))>=0 do
            if IID=9007199254740991 then IID:=1 else Inc(IID);
          ReservedIIDs.Add(IntToStr(IID));
        end;
        Target:=TJSONObject.Create(['id',PlanID,'iid',IID,'title',Source.Get('name','')]);
        Output.Add(Source.Get('_id',''),Target);
        if Sprint then
        begin
          StateCode:=1;
          if State='active' then StateCode:=2
          else if State='closed' then StateCode:=3;
          Target.Add('description',Source.Get('goal',''));
          Target.Add('state',StateCode);
        end else
        begin
          Target.Add('description',Source.Get('notes',''));
          Target.Add('state',IfThen(State='released','closed','active'));
        end;
        StartDay:=Copy(Source.Get('plannedStart',''),1,10);
        EndDay:=Copy(Source.Get('plannedEnd',''),1,10);
        if (StartDay='') or (EndDay='') or (StartDay<=EndDay) then
        begin
          if StartDay<>'' then Target.Add('start_date',StartDay);
          if EndDay<>'' then Target.Add('due_date',EndDay);
        end;
      end;
    finally ReservedIIDs.Free; Used.Free; end;
  end;

begin
  Decimal:=DefaultFormatSettings;
  Decimal.DecimalSeparator:='.';
  Decimal.ThousandSeparator:=#0;
  Issues:=TJSONArray.Create;
  LabelNames:=TJSONObject.Create;
  UserNames:=TJSONObject.Create;
  ListNames:=TJSONObject.Create;
  SprintExports:=TJSONObject.Create;
  ReleaseExports:=TJSONObject.Create;
  SprintNames:=nil;
  ReleaseNames:=nil;
  PlanningLines:=TStringList.Create;
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  if not GitLab then
  begin
    SprintNames:=ExportSprintNames(Board);
    ReleaseNames:=ExportTextReleaseNames(Board);
  end;
  ClosedList:=TRegExpr.Create('(?i)done|closed|complete|archiv|finished');
  try
    if GitLab then
    begin
      BuildPlanning('scrumSprints',SprintExports,True);
      BuildPlanning('scrumReleases',ReleaseExports,False);
    end;
    Cards:=Board.Arrays['cards']; Comments:=Board.Arrays['comments'];
    Labels:=Board.Get('labels',TJSONArray(nil)); People:=Board.Arrays['users']; Lists:=Board.Arrays['lists'];
    IndexNames(Labels,'name',LabelNames);
    IndexNames(People,'username',UserNames);
    IndexNames(Lists,'title',ListNames);
    EstimateID:='';
    WeightID:='';
    TasksID:='';
    PersonKey:=IfThen(GitLab,'username','login');
    Values:=Board.Find('customFields');
    if Values is TJSONArray then for I:=0 to Values.Count-1 do
    begin
      Entry:=TJSONArray(Values).Objects[I];
      if Entry.Get('name','')='Time estimate (hours)' then EstimateID:=Entry.Get('_id','');
      if GitLab and (Entry.Get('name','')='Weight') then WeightID:=Entry.Get('_id','');
      if GitLab and (Entry.Get('name','')='Tasks') then TasksID:=Entry.Get('_id','');
    end;
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      Key:=Card.Get('listId','');
      if Card.Get('archived',False) or (ListNames.Find(Key)=nil) then Continue;
      Closed:=ClosedList.Exec(ListNames.Get(Key,''));
      Tags:=TJSONArray.Create;
      Text:=Card.Get('description','');
      if not GitLab then
      begin
        PlanningLines.Clear;
        AddTextPlanning(PlanningLines,Card,SprintNames,ReleaseNames,ReleaseIds,'');
        for PlanningLine in PlanningLines do
        begin
          if Text<>'' then Text:=Text+#10;
          Text:=Text+PlanningLine;
        end;
      end;
      Issue:=TJSONObject.Create(['title',Card.Get('title',''),IfThen(GitLab,'description','body'),Text,'labels',Tags,'due_date',Card.Get('dueAt','')]);
      Issues.Add(Issue);
      if Closed then Issue.Add('state','closed') else Issue.Add('state',IfThen(GitLab,'opened','open'));
      Values:=Card.Find('labelIds');
      if Values is TJSONArray then for J:=0 to Values.Count-1 do
      begin
        Name:=LabelNames.Get(Values.Items[J].AsString,'');
        if Name<>'' then
          if GitLab then Tags.Add(Name) else Tags.Add(TJSONObject.Create(['name',Name]));
      end;
      Assignees:=TJSONArray.Create;
      for Key in ['assignees','members'] do
      begin
        Values:=Card.Find(Key);
        if Values is TJSONArray then for J:=0 to Values.Count-1 do
        begin
          Name:=UserNames.Get(Values.Items[J].AsString,'');
          if Name<>'' then Assignees.Add(TJSONObject.Create([PersonKey,Name]));
        end;
      end;
      if Assignees.Count>0 then
      begin
        if not GitLab then Issue.Add('assignee',Assignees.Items[0].Clone);
        Issue.Add('assignees',Assignees);
      end else Assignees.Free;
      Name:=UserNames.Get(Card.Get('userId',''),'');
      if Name<>'' then Issue.Add(IfThen(GitLab,'author','user'),TJSONObject.Create([PersonKey,Name]));
      CopyDate(Card,Issue,'createdAt','created_at');
      if Closed then CopyDate(Card,Issue,'endAt','closed_at');
      TimeStats:=nil;
      if GitLab then
      begin
        Estimate:=Card.Get('spentTime',0.0);
        if (Estimate>0) and (Estimate<=2501999792983) then
        begin
          TimeStats:=TJSONObject.Create(['total_time_spent',Trunc(Estimate*3600+0.5)]);
          Issue.Add('time_stats',TimeStats);
        end;
      end;
      Values:=Card.Find('customFields');
      if (TasksID<>'') and (Values is TJSONArray) then for J:=0 to Values.Count-1 do
      begin
        Entry:=TJSONArray(Values).Objects[J];
        if Entry.Get('_id','')<>TasksID then Continue;
        Text:=Entry.Get('value','');
        Slash:=Pos('/',Text);
        if (Slash>0) and TryStrToInt64(Copy(Text,1,Slash-1),TaskDone) and
           TryStrToInt64(Copy(Text,Slash+1,MaxInt),TaskCount) and
           (TaskCount>0) and (TaskCount<=9007199254740991) and
           (TaskDone>=0) and (TaskDone<=TaskCount) then
          Issue.Add('task_completion_status',TJSONObject.Create(['count',TaskCount,'completed_count',TaskDone]));
        Break;
      end;
      if (WeightID<>'') and (Values is TJSONArray) then for J:=0 to Values.Count-1 do
      begin
        Entry:=TJSONArray(Values).Objects[J];
        if Entry.Get('_id','')<>WeightID then Continue;
        Value:=Entry.Find('value');
        if Value is TJSONNumber then
        begin
          Estimate:=Value.AsFloat;
          if (Estimate>=0) and (Estimate<=9007199254740991.0) and (Frac(Estimate)=0) then
            Issue.Add('weight',Trunc(Estimate));
        end;
        Break;
      end;
      if (EstimateID<>'') and (Values is TJSONArray) then for J:=0 to Values.Count-1 do
      begin
        Entry:=TJSONArray(Values).Objects[J];
        if Entry.Get('_id','')<>EstimateID then Continue;
        Value:=Entry.Find('value');
        Estimate:=0;
        if Value is TJSONNumber then Estimate:=Value.AsFloat
        else if (Value is TJSONString) and not TryStrToFloat(Trim(Value.AsString),Estimate,Decimal) then Estimate:=0;
        if (Estimate>0) and (Estimate<=9007199254740991.0/3600) then
        begin
          if GitLab then
          begin
            if TimeStats=nil then
            begin
              TimeStats:=TJSONObject.Create;
              Issue.Add('time_stats',TimeStats);
            end;
            TimeStats.Add('time_estimate',Trunc(Estimate*3600+0.5));
          end
          else Issue.Add('time_estimate',Trunc(Estimate*3600+0.5));
        end;
        Break;
      end;
      Replies:=TJSONArray.Create;
      for J:=0 to Comments.Count-1 do
      begin
        Entry:=Comments.Objects[J];
        if Entry.Get('cardId','')<>Card.Get('_id','') then Continue;
        Text:=Entry.Get('text','');
        if (Text='') and not GitLab then Continue;
        Reply:=TJSONObject.Create(['body',Text]);
        Replies.Add(Reply);
        Name:=UserNames.Get(Entry.Get('userId',''),'');
        if GitLab then
        begin
          Reply.Add('author',TJSONObject.Create([PersonKey,Name]));
          Reply.Add('system',False);
        end else if Name<>'' then Reply.Add('user',TJSONObject.Create([PersonKey,Name]));
        CopyDate(Entry,Reply,'createdAt','created_at');
      end;
      if Replies.Count>0 then Issue.Add(IfThen(GitLab,'notes','comments_data'),Replies) else Replies.Free;
      Meta:=Card.Get('scrum',TJSONObject(nil));
      if GitLab and (Meta<>nil) then
      begin
        Value:=SprintExports.Find(Meta.Get('sprintId',''));
        if Value<>nil then Issue.Add('iteration',Value.Clone);
        ReleaseID:=PrimaryScrumReleaseId(Meta);
        Value:=ReleaseExports.Find(ReleaseID);
        if (Value=nil) and (Meta.Find('releaseIds') is TJSONArray) then
          for J:=0 to Meta.Arrays['releaseIds'].Count-1 do
          begin
            if not (Meta.Arrays['releaseIds'].Items[J] is TJSONString) then Continue;
            Value:=ReleaseExports.Find(Meta.Arrays['releaseIds'].Strings[J]);
            if Value<>nil then Break;
          end;
        if Value<>nil then Issue.Add('milestone',Value.Clone);
      end;
    end;
    Result:=Issues.AsJSON;
  finally
    ReleaseIds.Free; PlanningLines.Free; ReleaseNames.Free; SprintNames.Free; ReleaseExports.Free; SprintExports.Free; ClosedList.Free; ListNames.Free; UserNames.Free; LabelNames.Free; Issues.Free;
  end;
end;

end.
