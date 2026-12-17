unit wloutlineexp;

{$mode objfpc}{$H+}{$CODEPAGE UTF8}

interface

uses Classes, fpjson;

type TExportCheckboxText = (ectJSON, ectYesNo, ectUppercase);

function ExportCardFields(Card:TJSONObject; Definitions:TJSONArray; CheckboxText:TExportCheckboxText = ectJSON; PreserveTypes:Boolean = False):TJSONObject;

function PrimaryScrumReleaseId(Planning:TJSONObject):string;
function OutlineCardBody(Card:TJSONObject; Definitions:TJSONArray):string;
function ExportSprintNames(Board:TJSONObject):TJSONObject;
function NoteBoard(Board: TJSONObject; Evernote, IncludeArchived: Boolean): string;
function OutlineBoard(Board: TJSONObject; Opml, IncludePeople: Boolean): string;

function LeoBoard(Board:TJSONObject; IncludePeople:Boolean):string;
function TaskwarriorBoard(Board:TJSONObject; IncludePeople:Boolean):string;
function TodoistBoard(Board:TJSONObject):string;
function MeisterTaskBoard(Board:TJSONObject):string;
function LinearBoard(Board:TJSONObject; IncludeArchived:Boolean=False; IncludeDates:Boolean=True):string;
function QuireBoard(Board:TJSONObject):string;
function PivotalBoard(Board:TJSONObject):string;
function RedmineBoard(Board:TJSONObject):string;
function ClickUpBoard(Board:TJSONObject):string;
function TickTickBoard(Board:TJSONObject; IncludePeople:Boolean):string;
function TaigaBoard(Board:TJSONObject):string;
function FocalboardBoard(Board:TJSONObject):string;
function SuperProductivityBoard(Board:TJSONObject; IncludePeople:Boolean):string;
function TasksOrgBoard(Board:TJSONObject; IncludePeople:Boolean):string;
function ObsidianBoard(Board:TJSONObject; IncludePeople:Boolean):string;
function NotionBoard(Board:TJSONObject):string;
function MicrosoftListsBoard(Board:TJSONObject):string;
function AzureDevOpsBoard(Board:TJSONObject):string;

function TodoTxtBoard(Board: TJSONObject; IncludePeople, IncludeDescription, IncludeChecklists, IncludeDates, IncludeComments, IncludeParents, IncludeLinks: Boolean): string;
function OrgModeBoard(Board: TJSONObject; IncludePeople: Boolean): string;
function NullboardExport(Board: TJSONObject; const CreatedAt: string; IncludePeople:Boolean): string;

procedure AddTextPlanning(Lines:TStrings; Card,SprintNames,ReleaseNames:TJSONObject;
  ReleaseIds:TStringList; const Indent:string; Marked:Boolean=True);
function ExportTextReleaseNames(Board:TJSONObject):TJSONObject;

procedure IndexNames(Output: TStringList; Rows: TJSONArray; const NameKey: string);
procedure WriteBoardAssignees(Card,Target:TJSONObject; UserNames:TStringList);

implementation

uses SysUtils, DateUtils, RegExpr, Character, StrUtils, Math, MD5;

const WhiteSpace = '\s| | | | | | | | | | | | | | | | | |　|﻿';
  TerminalList = '(?i)done|closed|complete|archiv|finished';

function XmlText(const Value: string; PreserveCR:Boolean=False): string;
begin
  Result := StringReplace(Value, '&', '&amp;', [rfReplaceAll]);
  Result := StringReplace(Result, '<', '&lt;', [rfReplaceAll]);
  Result := StringReplace(Result, '>', '&gt;', [rfReplaceAll]);
  Result := StringReplace(Result, '"', '&quot;', [rfReplaceAll]);
  if PreserveCR then Result:=StringReplace(Result,#13,'&#13;',[rfReplaceAll])
  else
  begin
    Result := StringReplace(Result, #13#10, #10, [rfReplaceAll]);
    Result := StringReplace(Result, #13, #10, [rfReplaceAll]);
  end;
  Result := StringReplace(Result, #10, '&#10;', [rfReplaceAll]);
  Result := StringReplace(Result, #9, '&#9;', [rfReplaceAll]);
end;

function PrimaryScrumReleaseId(Planning:TJSONObject):string;
var Value:TJSONData; Values:TJSONArray; I:Integer;
begin
  Result:='';
  Value:=Planning.Find('releaseId');
  if (Value is TJSONString) and (Value.AsString<>'') then Exit(Value.AsString);
  Values:=Planning.Get('releaseIds',TJSONArray(nil));
  if Values=nil then Exit;
  for I:=0 to Values.Count-1 do
  begin
    Value:=Values.Items[I];
    if (Value is TJSONString) and (Value.AsString<>'') then Exit(Value.AsString);
  end;
end;

function ExportSprintNames(Board:TJSONObject):TJSONObject;
var Sprints:TJSONArray; Sprint:TJSONObject; I:Integer; Id:string;
begin
  Result:=TJSONObject.Create;
  Sprints:=Board.Get('scrumSprints',TJSONArray(nil));
  if Sprints=nil then Exit;
  for I:=0 to Sprints.Count-1 do
  begin
    Sprint:=Sprints.Objects[I];
    Id:=Sprint.Get('_id','');
    if Id<>'' then Result.Add(Id,Sprint.Get('name',''));
  end;
end;

function OutlineCardBody(Card:TJSONObject; Definitions:TJSONArray):string;
var Fields:TJSONObject; I:Integer;
begin
  Result:=Card.Get('description','');
  if Definitions=nil then Exit;
  Fields:=ExportCardFields(Card,Definitions);
  try
    for I:=0 to Fields.Count-1 do
    begin
      if Result<>'' then Result:=Result+#10;
      Result:=Result+Fields.Names[I]+': '+Fields.Items[I].AsString;
    end;
  finally Fields.Free; end;
end;

procedure AddTextPlanning(Lines:TStrings; Card,SprintNames,ReleaseNames:TJSONObject;
  ReleaseIds:TStringList; const Indent:string; Marked:Boolean);
var Planning:TJSONObject; AssignedReleases:TJSONArray; ReleaseName,ReleaseId:string; J:Integer;
begin
  Planning:=Card.Get('scrum',TJSONObject(nil));
  if Planning<>nil then
  begin
    ReleaseName:=SprintNames.Get(Planning.Get('sprintId',''),'');
    if ReleaseName<>'' then
      Lines.Add(Indent+'Sprint: '+StringReplace(StringReplace(StringReplace(ReleaseName,#13#10,' ',[rfReplaceAll]),#13,' ',[rfReplaceAll]),#10,' ',[rfReplaceAll]) + IfThen(Marked,' <!-- wekan:sprint -->',''));
    ReleaseIds.Clear;
    ReleaseId:=Planning.Get('releaseId','');
    if ReleaseId<>'' then ReleaseIds.Add(ReleaseId);
    AssignedReleases:=Planning.Get('releaseIds',TJSONArray(nil));
    if AssignedReleases<>nil then
      for J:=0 to AssignedReleases.Count-1 do
        if (AssignedReleases.Items[J] is TJSONString) and
           (ReleaseIds.IndexOf(AssignedReleases.Strings[J])<0) then
          ReleaseIds.Add(AssignedReleases.Strings[J]);
    for ReleaseId in ReleaseIds do
    begin
      ReleaseName:=ReleaseNames.Get(ReleaseId,'');
      if ReleaseName<>'' then
        Lines.Add(Indent+'Release: '+StringReplace(StringReplace(StringReplace(ReleaseName,#13#10,' ',[rfReplaceAll]),#13,' ',[rfReplaceAll]),#10,' ',[rfReplaceAll]) + IfThen(Marked,' <!-- wekan:release -->',''));
    end;
  end;
end;

function ExportTextReleaseNames(Board:TJSONObject):TJSONObject;
var Releases:TJSONArray; Release:TJSONObject; I:Integer;
begin
  Result:=TJSONObject.Create;
  Releases:=Board.Get('scrumReleases',TJSONArray(nil));
  if Releases<>nil then
    for I:=0 to Releases.Count-1 do
    begin
      Release:=Releases.Objects[I];
      if Release.Get('_id','')<>'' then Result.Add(Release.Get('_id',''),Release.Get('name',''));
    end;
end;


procedure CollectExportPeople(Card:TJSONObject; UserNames,People:TStringList; IncludePeople:Boolean); forward;

procedure WriteBoardAssignees(Card,Target:TJSONObject; UserNames:TStringList);
var Names:TStringList; Assigned:TJSONArray; Name:string;
begin
  if UserNames.Count=0 then Exit;
  Names:=TStringList.Create;
  try
    Names.CaseSensitive:=True;
    CollectExportPeople(Card,UserNames,Names,True);
    if Names.Count=0 then Exit;
    Assigned:=TJSONArray.Create;
    Target.Add('wekanAssignees',Assigned);
    for Name in Names do Assigned.Add(Name);
  finally Names.Free; end;
end;

function OutlinePeopleAttrs(Card:TJSONObject; UserNames,Assigned:TStringList; IncludePeople:Boolean):string;
var I:Integer;
begin
  Result:='';
  CollectExportPeople(Card,UserNames,Assigned,IncludePeople);
  for I:=0 to Assigned.Count-1 do
  begin
    Result:=Result+' _wekanAssignee';
    if I>0 then Result:=Result+IntToStr(I+1);
    Result:=Result+'="'+XmlText(Assigned[I])+'"';
  end;
end;

function LeoBoard(Board:TJSONObject; IncludePeople:Boolean):string;
var UserNames,Assigned,Lines,Bodies,Titles,PlanningLines,ReleaseIds:TStringList; ListNames,SprintNames,ReleaseNames:TJSONObject;
  Lists,Cards,Checks,Items,Definitions:TJSONArray;
  Entry,Card,Check,Item:TJSONObject;
  ClosedList:TRegExpr;
  Sequence,I,J,K,N:Integer;
  Title,ListId,CardId,CheckId,Stamp,NodeId,Description,Line:string;
  At:TDateTime;

  function OpenNode(const Indent, Headline, Timestamp:string; Marked:Boolean; const Extra:string=''):string;
  begin
    Inc(Sequence);
    Result:='wekan.'+Timestamp+'.'+IntToStr(Sequence);
    Lines.Add(Indent+'<v t="'+Result+'"'+IfThen(Marked,' a="M"','')+Extra+
      '><vh>'+XmlText(Headline,True)+'</vh>');
  end;

begin
  UserNames:=TStringList.Create; UserNames.CaseSensitive:=True;
  Assigned:=TStringList.Create; Assigned.CaseSensitive:=True;
  Lines:=TStringList.Create; Bodies:=TStringList.Create; Titles:=TStringList.Create;
  ListNames:=TJSONObject.Create;
  SprintNames:=ExportSprintNames(Board);
  ReleaseNames:=ExportTextReleaseNames(Board);
  PlanningLines:=TStringList.Create;
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  ClosedList:=TRegExpr.Create(TerminalList);
  try
    if IncludePeople then IndexNames(UserNames,Board.Arrays['users'],'username');
    Lines.LineBreak:=#10; Bodies.LineBreak:=#10; Titles.CaseSensitive:=True;
    Lists:=Board.Arrays['lists']; Cards:=Board.Arrays['cards'];
    Definitions:=Board.Get('customFields',TJSONArray(nil));
    Checks:=Board.Arrays['checklists']; Items:=Board.Arrays['checklistItems'];
    for I:=0 to Lists.Count-1 do
    begin
      Entry:=Lists.Objects[I];
      if Entry.Get('archived',False) then Continue;
      Title:=Entry.Get('title','');
      ListNames.Add(Entry.Get('_id',''),Title);
      if Titles.IndexOf(Title)<0 then Titles.Add(Title);
    end;
    Lines.Add('<?xml version="1.0" encoding="utf-8"?>');
    Lines.Add('<leo_file xmlns:leo="http://leoeditor.com/namespaces/leo-python-editor/1.1">');
    Lines.Add('<leo_header file_format="2" wekan_board="'+XmlText(Board.Get('title',''),True)+'"/>');
    Lines.Add('<vnodes>');
    Sequence:=0;
    for I:=0 to Titles.Count-1 do
    begin
      Title:=Titles[I];
      OpenNode('',Title,'1',False);
      for J:=0 to Cards.Count-1 do
      begin
        Card:=Cards.Objects[J]; ListId:=Card.Get('listId','');
        if Card.Get('archived',False) or (ListNames.Find(ListId)=nil) or (ListNames.Get(ListId,'')<>Title) then Continue;
        CardId:=Card.Get('_id',''); Stamp:='1';
        if TryISO8601ToDate(Card.Get('createdAt',''),At,True) then Stamp:=FormatDateTime('yyyymmddhhnnss',At);
        NodeId:=OpenNode('  ',Card.Get('title',''),Stamp,ClosedList.Exec(Title),
          OutlinePeopleAttrs(Card,UserNames,Assigned,IncludePeople));
        Description:=OutlineCardBody(Card,Definitions);
        PlanningLines.Clear;
        AddTextPlanning(PlanningLines,Card,SprintNames,ReleaseNames,ReleaseIds,'');
        for Line in PlanningLines do
        begin
          if Description<>'' then Description:=Description+#10;
          Description:=Description+Line;
        end;
        if Description<>'' then Bodies.Add('<t tx="'+NodeId+'">'+XmlText(Description,True)+'</t>');
        for K:=0 to Checks.Count-1 do
        begin
          Check:=Checks.Objects[K];
          if Check.Get('cardId','')<>CardId then Continue;
          CheckId:=Check.Get('_id','');
          OpenNode('    ',Check.Get('title',''),'1',False);
          for N:=0 to Items.Count-1 do
          begin
            Item:=Items.Objects[N];
            if (Item.Get('cardId','')<>CardId) or (Item.Get('checklistId','')<>CheckId) then Continue;
            OpenNode('      ',Item.Get('title',''),'1',Item.Get('isFinished',False));
            Lines.Add('      </v>');
          end;
          Lines.Add('    </v>');
        end;
        Lines.Add('  </v>');
      end;
      Lines.Add('</v>');
    end;
    Lines.Add('</vnodes>');
    Lines.Add('<tnodes>');
    Lines.AddStrings(Bodies);
    Lines.Add('</tnodes>');
    Lines.Add('</leo_file>');
    Result:=Lines.Text;
  finally
    UserNames.Free; Assigned.Free;
    ClosedList.Free; PlanningLines.Free; ReleaseIds.Free; ReleaseNames.Free;
    SprintNames.Free; ListNames.Free; Titles.Free; Bodies.Free; Lines.Free;
  end;
end;

function RfcDate(const Value: string): string;
const Days: TWeekNameArray = ('Sun','Mon','Tue','Wed','Thu','Fri','Sat');
  Months: TMonthNameArray = ('Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec');
var At: TDateTime; Settings: TFormatSettings;
begin
  Result := '';
  if not TryISO8601ToDate(Value, At, True) then Exit;
  Settings := DefaultFormatSettings;
  Settings.ShortDayNames := Days;
  Settings.ShortMonthNames := Months;
  Result := FormatDateTime('ddd, dd mmm yyyy hh":"nn":"ss "GMT"', At, Settings);
end;


function NoteBoard(Board: TJSONObject; Evernote, IncludeArchived: Boolean): string;
const Sender = 'wekan@wekan.invalid';
var Output, Body, Tags, PlanningLines, ReleaseIds: TStringList; Cards, Comments, Checks, Items, Labels, LabelIds, Lists: TJSONArray;
  Card, Check, Item, Comment, Entry, SprintNames, ReleaseNames: TJSONObject;
  I, J, K: Integer;
  Id, Title, Created, Due, Finished, Content, Line, MessageId: string;

  function NoteBody: string;
  var PlanningLine: string;
  begin
    Result := OutlineCardBody(Card, Board.Get('customFields', TJSONArray(nil)));
    PlanningLines.Clear;
    AddTextPlanning(PlanningLines, Card, SprintNames, ReleaseNames, ReleaseIds, '', False);
    for PlanningLine in PlanningLines do
    begin
      if Result <> '' then Result := Result + #10;
      Result := Result + PlanningLine;
    end;
  end;

  function NoteDate(const Value: string): string;
  var Stamp: TDateTime;
  begin
    Result := '';
    if TryISO8601ToDate(Value, Stamp, True) then
      Result := FormatDateTime('yyyymmdd"T"hhnnss"Z"', Stamp);
  end;

  function NoteXml(const Value: string): string;
  var N: Integer;
  begin
    Result := XmlText(Value);
    for N := Length(Result) downto 1 do
      if Result[N] < #32 then Delete(Result,N,1);
  end;

  procedure AddDate(const Tag, Value: string);
  begin
    if Value <> '' then Output.Add('<'+Tag+'>'+Value+'</'+Tag+'>');
  end;

  function SkipQuotes(const Value: string): Integer;
  begin
    Result := 1;
    while (Result <= Length(Value)) and (Value[Result] = '>') do Inc(Result);
  end;

  procedure AddMessage(const Subject, Value, Date, OwnId, ReplyTo: string);
  var Stamp, MailLine: string;
  begin
    Stamp := RfcDate(Date);
    if Stamp = '' then Stamp := 'Thu, 01 Jan 1970 00:00:00 GMT';
    Output.Add('From '+Sender+' '+Copy(Stamp,1,3)+' '+Copy(Stamp,9,3)+' '+
      Copy(Stamp,6,2)+' '+Copy(Stamp,17,8)+' '+Copy(Stamp,13,4));
    Output.Add('From: '+Sender);
    Output.Add('Subject: '+StringReplace(StringReplace(Subject,#13,' ',[rfReplaceAll]),#10,' ',[rfReplaceAll]));
    Output.Add('Date: '+Stamp);
    Output.Add('Message-ID: <'+OwnId+'>');
    if ReplyTo <> '' then Output.Add('In-Reply-To: <'+ReplyTo+'>');
    Output.Add('MIME-Version: 1.0');
    Output.Add('Content-Type: text/plain; charset=UTF-8');
    Output.Add('Content-Transfer-Encoding: 8bit');
    Output.Add('');
    Body.Text := Value;
    for MailLine in Body do
      if Copy(MailLine, SkipQuotes(MailLine), 5) = 'From ' then Output.Add('>'+MailLine)
      else Output.Add(MailLine);
    Output.Add('');
  end;

begin
  Output := TStringList.Create;
  Body := TStringList.Create;
  Tags := TStringList.Create;
  SprintNames := ExportSprintNames(Board);
  ReleaseNames := ExportTextReleaseNames(Board);
  PlanningLines := TStringList.Create;
  ReleaseIds := TStringList.Create;
  ReleaseIds.CaseSensitive := True;
  try
    Output.LineBreak := #10;
    Cards := Board.Arrays['cards'];
    Comments := Board.Arrays['comments'];
    Checks := Board.Arrays['checklists'];
    Items := Board.Arrays['checklistItems'];
    Lists := Board.Arrays['lists'];
    Labels := Board.Get('labels',TJSONArray(nil));
    Tags.CaseSensitive := True;
    if Evernote then
    begin
      Output.Add('<?xml version="1.0" encoding="UTF-8"?>');
      Output.Add('<!DOCTYPE en-export SYSTEM "http://xml.evernote.com/pub/evernote-export4.dtd">');
      Output.Add('<en-export export-date="'+FormatDateTime('yyyymmdd"T"hhnnss"Z"',
        LocalTimeToUniversal(Now))+'" application="WeKan" version="1">');
    end;
    for I := 0 to Cards.Count-1 do
    begin
      Card := Cards.Objects[I];
      if Card.Get('archived', False) and not IncludeArchived then Continue;
      Id := Card.Get('_id','');
      Title := Card.Get('title','Untitled');
      Created := Card.Get('createdAt','');
      Tags.Clear;
      LabelIds := Card.Get('labelIds',TJSONArray(nil));
      if (Labels <> nil) and (LabelIds <> nil) then
        for J := 0 to Labels.Count-1 do
        begin
          Entry := Labels.Objects[J];
          for K := 0 to LabelIds.Count-1 do
            if (LabelIds.Strings[K] = Entry.Get('_id','')) and (Entry.Get('name','') <> '') then
              Tags.Add(Entry.Get('name',''));
        end;
      if Evernote then
      begin
        for J := 0 to Lists.Count-1 do
        begin
          Entry := Lists.Objects[J];
          Line := Entry.Get('title','');
          if (Entry.Get('_id','') = Card.Get('listId','')) and (Line <> '') and (Tags.IndexOf(Line) < 0) then
            Tags.Add(Line);
        end;
        Content := '<?xml version="1.0" encoding="UTF-8" standalone="no"?>'+
          '<!DOCTYPE en-note SYSTEM "http://xml.evernote.com/pub/enml2.dtd"><en-note>';
        Body.Text := NoteBody;
        for Line in Body do
          if Line = '' then Content := Content + '<div><br/></div>'
          else Content := Content + '<div>'+NoteXml(Line)+'</div>';
        for J := 0 to Checks.Count-1 do
        begin
          Check := Checks.Objects[J];
          if Check.Get('cardId','') <> Id then Continue;
          Content := Content + '<div><b>'+NoteXml(Check.Get('title',''))+'</b></div>';
          for K := 0 to Items.Count-1 do
          begin
            Item := Items.Objects[K];
            if Item.Get('checklistId','') <> Check.Get('_id','') then Continue;
            if Item.Get('isFinished',False) then Line := 'true' else Line := 'false';
            Content := Content + '<div><en-todo checked="'+Line+'"/>'+NoteXml(Item.Get('title',''))+'</div>';
          end;
        end;
        for J := 0 to Comments.Count-1 do
        begin
          Comment := Comments.Objects[J];
          if Comment.Get('cardId','') = Id then Content := Content + '<div>'+NoteXml(Comment.Get('text',''))+'</div>';
        end;
        Output.Add('<note>');
        Output.Add('<title>'+NoteXml(Title)+'</title>');
        Output.Add('<content><![CDATA['+Content+'</en-note>]]></content>');
        AddDate('created', NoteDate(Created));
        AddDate('updated', NoteDate(Card.Get('modifiedAt',Created)));
        for Line in Tags do Output.Add('<tag>'+NoteXml(Line)+'</tag>');
        Due := NoteDate(Card.Get('dueAt',''));
        if Due <> '' then
        begin
          Output.Add('<note-attributes>');
          AddDate('reminder-time',Due);
          if Card.Get('dueComplete',False) then
          begin
            Finished := NoteDate(Card.Get('endAt',''));
            if Finished = '' then Finished := Due;
            AddDate('reminder-done-time',Finished);
          end;
          Output.Add('</note-attributes>');
        end;
        Output.Add('</note>');
      end
      else
      begin
        MessageId := Id+'@wekan.invalid';
        AddMessage(Title,NoteBody,Created,MessageId,'');
        for J := 0 to Comments.Count-1 do
        begin
          Comment := Comments.Objects[J];
          if Comment.Get('cardId','') = Id then
            AddMessage('Re: '+Title,Comment.Get('text',''),Comment.Get('createdAt',Created),
              Id+'.'+IntToStr(J+1)+'@wekan.invalid',MessageId);
        end;
      end;
    end;
    if Evernote then Output.Add('</en-export>');
    Result := Output.Text;
  finally
    ReleaseIds.Free;
    PlanningLines.Free;
    ReleaseNames.Free;
    SprintNames.Free;
    Tags.Free;
    Body.Free;
    Output.Free;
  end;
end;

procedure IndexNames(Output: TStringList; Rows: TJSONArray; const NameKey: string);
var Index: Integer; Row: TJSONObject;
begin
  if Rows = nil then Exit;
  for Index := 0 to Rows.Count - 1 do
  begin
    Row := Rows.Objects[Index];
    if not Row.Get('archived', False) then
      Output.Values[Row.Get('_id', '')] := Row.Get(NameKey, '');
  end;
end;

procedure AddCsvRow(Lines:TStrings; const Cells:array of string; Width:Integer; FormulaPrefixes:string='');
var Column:Integer; Line,Cell:string;
begin
    Line:='';
    for Column:=0 to Width-1 do
    begin
      if Column>0 then Line:=Line+',';
      if Column>High(Cells) then Continue;
      Cell:=Cells[Column];
      if (FormulaPrefixes<>'') and (Cell<>'') and
        (Pos(UTF8Encode(Copy(UTF8Decode(Cell),1,1)),FormulaPrefixes)>0) then Cell:=''''+Cell;
      if (Pos(',',Cell)>0) or (Pos('"',Cell)>0) or (Pos(#10,Cell)>0) or (Pos(#13,Cell)>0) then
        Cell:='"'+StringReplace(Cell,'"','""',[rfReplaceAll])+'"';
      Line:=Line+Cell;
    end;
    Lines.Add(Line);
end;

function TaigaBoard(Board:TJSONObject):string;
var Dump,Refs,StoriesById,EpicsById,Lanes,Lists,Labels,Users,Sprints,Card,Row,
  Entry,Parent,Limit,Planning,FieldDefinitions,MilestoneSlugs,MilestoneNames,MilestoneIds,ReleaseNames:TJSONObject;
  ReleaseIds:TStringList;
  Cards,Milestones,Statuses,Stories,Epics,Issues,Tasks,Rows,Tags,Ids,History,Comments,
  ChecklistItems,Related,PointRows:TJSONArray;
  Closed:TRegExpr;
  I,J,Ref,ParentRef,Suffix:Integer;
  Id,Name,Key,Kind,Stage,Title,Stamp,Start,Finish,Author,Text,PointName:string;
  Done,Blocked,ClientRequirement,TeamRequirement,Iocaine:Boolean;
  BlockedNote,TaskStatus,DueReason:string;

  procedure AddReleases;
  var Planning:TJSONObject; AssignedReleases,Records:TJSONArray; J:Integer;
    ReleaseId,ReleaseName:string;
  begin
    Planning:=Card.Get('scrum',TJSONObject(nil));
    if Planning=nil then Exit;
    ReleaseIds.Clear;
    ReleaseId:=Planning.Get('releaseId','');
    if ReleaseId<>'' then ReleaseIds.Add(ReleaseId);
    AssignedReleases:=Planning.Get('releaseIds',TJSONArray(nil));
    if AssignedReleases<>nil then
      for J:=0 to AssignedReleases.Count-1 do
        if (AssignedReleases.Items[J] is TJSONString) and
           (ReleaseIds.IndexOf(AssignedReleases.Strings[J])<0) then
          ReleaseIds.Add(AssignedReleases.Strings[J]);
    Records:=TJSONArray.Create;
    for ReleaseId in ReleaseIds do
    begin
      ReleaseName:=ReleaseNames.Get(ReleaseId,'');
      if ReleaseName<>'' then Records.Add(TJSONObject.Create(['id',ReleaseId,'name',ReleaseName]));
    end;
    if Records.Count>0 then Entry.Add('wekan_releases',Records) else Records.Free;
  end;

  function DateText(const Value,Pattern:string):string;
  var At:TDateTime;
  begin
    Result:='';
    if TryISO8601ToDate(Value,At,True) then Result:=FormatDateTime(Pattern,At);
  end;

  procedure AddDate(Target:TJSONObject; const Field,Value,Pattern:string);
  var DateValue:string;
  begin
    DateValue:=DateText(Value,Pattern);
    if DateValue='' then Target.Add(Field,TJSONNull.Create)
    else Target.Add(Field,DateValue);
  end;

  function Slug(const Value:string):string;
  var C:Char;
  begin
    Result:='';
    for C in LowerCase(Value) do
      if C in ['a'..'z','0'..'9'] then Result:=Result+C
      else if (Result<>'') and (Result[Length(Result)]<>'-') then Result:=Result+'-';
    Result:=Copy(Result,1,50);
    if (Result<>'') and (Result[Length(Result)]='-') then Delete(Result,Length(Result),1);
    if Result='' then Result:='item';
  end;

  procedure MapRows(const Collection,Field:string; Dest:TJSONObject);
  var Entries:TJSONArray; K:Integer; Data:TJSONObject;
  begin
    Entries:=Board.Get(Collection,TJSONArray(nil));
    if Entries=nil then Exit;
    for K:=0 to Entries.Count-1 do
    begin
      Data:=Entries.Objects[K];
      if not Data.Get('archived',False) then Dest.Add(Data.Get('_id',''),Data.Get(Field,''));
    end;
  end;

  procedure SetMilestone(Target:TJSONObject; const Value:string);
  begin
    if Value='' then Target.Add('milestone',TJSONNull.Create)
    else Target.Add('milestone',Value);
  end;

  function StoryPointName(Data:TJSONData):string;
  var Number:Double; Format:TFormatSettings; K:Integer;
  begin
    Result:='?';
    Format:=DefaultFormatSettings;
    Format.DecimalSeparator:='.';
    Format.ThousandSeparator:=#0;
    if Data.JSONType=jtNumber then Number:=Data.AsFloat
    else if (Data.JSONType<>jtString) or
      not TryStrToFloat(Trim(Data.AsString),Number,Format) then Exit;
    if IsNan(Number) or IsInfinite(Number) or (Number<0) then Exit;
    if Number=0 then Number:=0;
    Result:=FloatToStrF(Number,ffGeneral,17,0,Format);
    for K:=0 to PointRows.Count-1 do
      if PointRows.Objects[K].Get('name','')=Result then Exit;
    PointRows.Add(TJSONObject.Create(['name',Result,'order',PointRows.Count+1,'value',Number]));
  end;

  function CustomAttributes(const ItemKind:string):TJSONObject;
  var Assigned,Options,Definitions:TJSONArray;
    Assignment,Definition,Settings,Attribute,Option:TJSONObject;
    Data:TJSONData;
    K,N:Integer;
    FieldName,FieldType,Text:string;

    function OptionName(const Value:string):string;
    var O:Integer;
    begin
      if Options<>nil then for O:=0 to Options.Count-1 do
      begin
        Option:=Options.Objects[O];
        if Option.Get('_id','')=Value then Exit(Option.Get('name',Value));
      end;
      Result:=Value;
    end;

  begin
    Result:=TJSONObject.Create;
    Assigned:=Card.Get('customFields',TJSONArray(nil));
    if Assigned=nil then Exit;
    if ItemKind='story' then Definitions:=Dump.Arrays['userstorycustomattributes']
    else Definitions:=Dump.Arrays[ItemKind+'customattributes'];
    for K:=0 to Assigned.Count-1 do
    begin
      Assignment:=Assigned.Objects[K];
      Definition:=FieldDefinitions.Get(Assignment.Get('_id',''),TJSONObject(nil));
      Data:=Assignment.Find('value');
      if (Definition=nil) or (Data=nil) or (Data.JSONType in [jtNull,jtObject]) then Continue;
      FieldName:=Definition.Get('name','');
      if FieldName='' then Continue;
      if FieldName='Blocked' then
      begin
        if not Blocked and (Data.JSONType in [jtString,jtBoolean]) then
        begin
          Text:=Data.AsString;
          Blocked:=(Text<>'') and (Text<>'false');
          if Blocked and (Text<>'Blocked') and (Text<>'true') then BlockedNote:=Text;
        end;
        Continue;
      end;
      if (ItemKind='story') and (FieldName='Story points') then
      begin
        PointName:=StoryPointName(Data);
        Continue;
      end;
      Settings:=Definition.Get('settings',TJSONObject(nil));
      Options:=nil;
      if Settings<>nil then Options:=Settings.Get('dropdownItems',TJSONArray(nil));
      if Data.JSONType in [jtString,jtBoolean,jtNumber] then
      begin
        Text:=OptionName(Data.AsString);
        if ((ItemKind='story') or (ItemKind='epic')) and
          ((FieldName='Client requirement') or (FieldName='Team requirement')) then
        begin
          Text:=LowerCase(Text);
          if FieldName='Client requirement' then ClientRequirement:=(Text='true') or (Text='yes') or (Text='1')
          else TeamRequirement:=(Text='true') or (Text='yes') or (Text='1');
          Continue;
        end;
        if (ItemKind<>'epic') and (FieldName='Due date reason') then
        begin DueReason:=Text; Continue; end;
        if ItemKind='task' then
        begin
          if FieldName='Task status' then begin TaskStatus:=Text; Continue; end;
          if FieldName='Iocaine' then
          begin
            Text:=LowerCase(Text);
            Iocaine:=(Text='true') or (Text='yes') or (Text='1');
            Continue;
          end;
        end;
      end;
      FieldType:='text';
      case Data.JSONType of
        jtNumber: FieldType:='number';
        jtBoolean: FieldType:='checkbox';
        jtString: begin
          Text:=OptionName(Data.AsString);
        end;
        jtArray: begin
          Text:='';
          for N:=0 to Data.Count-1 do
          begin
            if N>0 then Text:=Text+', ';
            Text:=Text+OptionName(Data.Items[N].AsString);
          end;
        end;
      end;
      if (FieldType='text') and (Text='') then Continue;
      Result.Delete(FieldName);
      if FieldType='text' then Result.Add(FieldName,Text)
      else Result.Add(FieldName,Data.Clone);
      Attribute:=nil;
      for N:=0 to Definitions.Count-1 do
        if Definitions.Objects[N].Get('name','')=FieldName then
        begin Attribute:=Definitions.Objects[N]; Break; end;
      if Attribute=nil then
        Definitions.Add(TJSONObject.Create(['name',FieldName,'description','','type',FieldType,
          'order',Definitions.Count+1,'created_date',Stamp,'modified_date',Stamp]))
      else if Attribute.Get('type','')<>FieldType then Attribute.Strings['type']:='text';
    end;
  end;

  procedure AddStatus(Target:TJSONArray; const Value:string; IsClosed:Boolean; Wip:TJSONData);
  var K:Integer;
  begin
    for K:=0 to Target.Count-1 do
      if Target.Objects[K].Strings['name']=Value then begin Wip.Free; Exit; end;
    Target.Add(TJSONObject.Create(['name',Value,'slug',Slug(Value),'order',Target.Count+1,
      'is_closed',IsClosed,'is_archived',False,'color','#70728F','wip_limit',Wip]));
  end;

const ISODate='yyyy-mm-dd'; ISOStamp='yyyy-mm-dd"T"hh":"nn":"ss"+0000"';
var StatusTasks,StatusIssues,StatusEpics:TJSONArray; Wip,Rank:TJSONData;
  BacklogOrder:Double;
begin
  Dump:=TJSONObject.Create;
  Refs:=TJSONObject.Create; StoriesById:=TJSONObject.Create; EpicsById:=TJSONObject.Create;
  Lanes:=TJSONObject.Create; Lists:=TJSONObject.Create; Labels:=TJSONObject.Create;
  Users:=TJSONObject.Create; Sprints:=TJSONObject.Create;
  MilestoneSlugs:=TJSONObject.Create; MilestoneNames:=TJSONObject.Create; MilestoneIds:=TJSONObject.Create;
  ReleaseNames:=ExportTextReleaseNames(Board);
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  FieldDefinitions:=TJSONObject.Create;
  Closed:=TRegExpr.Create(TerminalList);
  try
    Stamp:=FormatDateTime(ISOStamp,LocalTimeToUniversal(Now));
    Title:=Board.Get('title','');
    if Title='' then Title:='WeKan board';
    Dump.Add('name',Title); Dump.Add('slug',Slug(Title)); Dump.Add('description',Board.Get('description',Title));
    Dump.Add('created_date',Stamp); Dump.Add('modified_date',Stamp);
    Dump.Add('is_private',True); Dump.Add('is_kanban_activated',True);
    for Name in ['watchers','roles','memberships','swimlanes','tags_colors','wiki_links','wiki_pages',
      'epiccustomattributes','userstorycustomattributes','taskcustomattributes','issuecustomattributes'] do
      Dump.Add(Name,TJSONArray.Create);
    Rows:=Board.Get('customFields',TJSONArray(nil));
    if Rows<>nil then for I:=0 to Rows.Count-1 do
    begin
      Row:=Rows.Objects[I];
      FieldDefinitions.Add(Row.Get('_id',''),Row.Clone);
    end;
    PointRows:=TJSONArray.Create([TJSONObject.Create(['name','?','order',1,'value',TJSONNull.Create])]);
    Dump.Add('points',PointRows);
    Dump.Arrays['roles'].Add(TJSONObject.Create(['name','Team','slug','team','order',10,'computable',True]));
    Dump.Add('default_points','?');
    MapRows('swimlanes','title',Lanes); MapRows('lists','title',Lists);
    MapRows('labels','name',Labels); MapRows('users','username',Users);
    Rows:=Dump.Arrays['swimlanes'];
    for I:=0 to Lanes.Count-1 do
    begin
      Name:=Lanes.Items[I].AsString;
      if (Name='') or (Name='Epics') or (Name='Issues') or ((Lanes.Count=1) and (Name='Default')) then Continue;
      Rows.Add(TJSONObject.Create(['name',Name,'order',Rows.Count+1,'statuses',TJSONArray.Create]));
    end;
    Statuses:=TJSONArray.Create; Dump.Add('us_statuses',Statuses);
    Rows:=Board.Arrays['lists'];
    for I:=0 to Rows.Count-1 do
    begin
      Row:=Rows.Objects[I];
      if Row.Get('archived',False) then Continue;
      Name:=Row.Get('title','');
      if Name='' then Name:='Untitled';
      Limit:=Row.Get('wipLimit',TJSONObject(nil));
      Wip:=TJSONNull.Create;
      if (Limit<>nil) and Limit.Get('enabled',False) and (Limit.Get('value',0)>0) then
      begin Wip.Free; Wip:=Limit.Find('value').Clone; end;
      AddStatus(Statuses,Name,Closed.Exec(Name),Wip);
    end;
    if Statuses.Count=0 then AddStatus(Statuses,'New',False,TJSONNull.Create);
    Dump.Add('default_us_status',Statuses.Objects[0].Strings['name']);
    StatusTasks:=TJSONArray.Create; Dump.Add('task_statuses',StatusTasks);
    StatusIssues:=TJSONArray.Create; Dump.Add('issue_statuses',StatusIssues);
    StatusEpics:=TJSONArray.Create; Dump.Add('epic_statuses',StatusEpics);
    AddStatus(StatusTasks,'New',False,TJSONNull.Create);
    AddStatus(StatusTasks,'Closed',True,TJSONNull.Create);
    AddStatus(StatusIssues,'New',False,TJSONNull.Create);
    AddStatus(StatusEpics,'New',False,TJSONNull.Create);
    Milestones:=TJSONArray.Create; Dump.Add('milestones',Milestones);
    if Board.Get('_taigaScoped',False) then
    begin
      Cards:=Board.Arrays['cards'];
      for I:=0 to Cards.Count-1 do
      begin
        Card:=Cards.Objects[I];
        if Card.Get('archived',False) then Continue;
        Planning:=Card.Get('scrum',TJSONObject(nil));
        if Planning=nil then Continue;
        Key:=Planning.Get('sprintId','');
        if (Key<>'') and (Sprints.Find(Key)=nil) then Sprints.Add(Key,'');
      end;
    end;
    Rows:=Board.Get('scrumSprints',TJSONArray(nil));
    if Rows<>nil then for I:=0 to Rows.Count-1 do
    begin
      Row:=Rows.Objects[I];
      Start:=DateText(Row.Get('plannedStart',''),ISODate);
      Finish:=DateText(Row.Get('plannedEnd',''),ISODate);
      if (Start='') or (Finish='') or (Finish<Start) or (Row.Get('state','')='cancelled') then Continue;
      Key:=Row.Get('taigaSlug','');
      if (Key='') or (Slug(Key)<>Key) or (MilestoneSlugs.Find(Key)<>nil) then Continue;
      MilestoneSlugs.Add(Key,True);
      MilestoneIds.Add(Row.Get('_id',''),Key);
    end;
    if Rows<>nil then for I:=0 to Rows.Count-1 do
    begin
      Row:=Rows.Objects[I];
      Start:=DateText(Row.Get('plannedStart',''),ISODate);
      Finish:=DateText(Row.Get('plannedEnd',''),ISODate);
      if (Start='') or (Finish='') or (Finish<Start) or (Row.Get('state','')='cancelled') then Continue;
      Name:=Row.Get('name','');
      if Name='' then Name:='Untitled';
      Title:=Name; Suffix:=2;
      while MilestoneNames.Find(Name)<>nil do
      begin Name:=Title+' ('+IntToStr(Suffix)+')'; Inc(Suffix); end;
      MilestoneNames.Add(Name,True);
      Key:=MilestoneIds.Get(Row.Get('_id',''),'');
      if Key='' then
      begin
        Title:=Slug(Name); Key:=Title; Suffix:=2;
        while MilestoneSlugs.Find(Key)<>nil do
        begin
          Key:=Copy(Title,1,49-Length(IntToStr(Suffix)));
          if (Key<>'') and (Key[Length(Key)]='-') then Delete(Key,Length(Key),1);
          Key:=Key+'-'+IntToStr(Suffix);
          Inc(Suffix);
        end;
        MilestoneSlugs.Add(Key,True);
      end;
      if Board.Get('_taigaScoped',False) and (Sprints.Find(Row.Get('_id',''))=nil) then Continue;
      Sprints.Strings[Row.Get('_id','')]:=Name;
      Milestones.Add(TJSONObject.Create(['name',Name,'slug',Key,'estimated_start',Start,
        'estimated_finish',Finish,'owner',TJSONNull.Create,'closed',Row.Get('state','')='closed',
        'created_date',Stamp,'modified_date',Stamp,'order',Milestones.Count+1,'disponibility',0,'watchers',TJSONArray.Create]));
    end;
    Dump.Add('is_backlog_activated',Milestones.Count>0);
    if Milestones.Count>0 then Dump.Add('total_milestones',Milestones.Count)
    else Dump.Add('total_milestones',TJSONNull.Create);
    Stories:=TJSONArray.Create; Dump.Add('user_stories',Stories);
    Epics:=TJSONArray.Create; Dump.Add('epics',Epics);
    Issues:=TJSONArray.Create; Dump.Add('issues',Issues);
    Tasks:=TJSONArray.Create; Dump.Add('tasks',Tasks);
    Cards:=Board.Arrays['cards']; Comments:=Board.Arrays['comments']; ChecklistItems:=Board.Arrays['checklistItems'];
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if not Card.Get('archived',False) then Refs.Add(Card.Get('_id',''),I+1);
    end;
    Ref:=Cards.Count+1;
    for Kind in ['epic','story','issue','task'] do
      for I:=0 to Cards.Count-1 do
      begin
        Card:=Cards.Objects[I]; Id:=Card.Get('_id','');
        if Refs.Find(Id)=nil then Continue;
        Name:=Lanes.Get(Card.Get('swimlaneId',''),'Default');
        Key:=Card.Get('parentId',''); ParentRef:=Refs.Get(Key,0);
        if Name='Epics' then Text:='epic'
        else if Name='Issues' then Text:='issue'
        else if (ParentRef>0) and (Key<>Id) and
          (Lanes.Get(Cards.Objects[ParentRef-1].Get('swimlaneId',''),'Default')='Default') then Text:='task'
        else if (ParentRef>0) and (Key<>Id) and
          (Lanes.Get(Cards.Objects[ParentRef-1].Get('swimlaneId',''),'Default')<>'Epics') and
          (Lanes.Get(Cards.Objects[ParentRef-1].Get('swimlaneId',''),'Default')<>'Issues') then Text:='task'
        else Text:='story';
        if Text<>Kind then Continue;
        Stage:=Lists.Get(Card.Get('listId',''),Statuses.Objects[0].Strings['name']);
        if Stage='' then Stage:='Untitled';
        Done:=Closed.Exec(Stage) or (Card.Get('endAt','')<>'');
        if Kind='task' then Stage:=IfThen(Done,'Closed','New');
        Title:=Card.Get('title','');
        if Title='' then Title:='Untitled';
        Planning:=Card.Get('flow',TJSONObject(nil));
        Blocked:=(Planning<>nil) and Planning.Get('blocked',False);
        BlockedNote:='';
        if Blocked then BlockedNote:=Planning.Get('blockedReason','');
        PointName:='?';
        ClientRequirement:=False; TeamRequirement:=False; Iocaine:=False;
        TaskStatus:=''; DueReason:='';
        Tags:=TJSONArray.Create; History:=TJSONArray.Create;
        Entry:=TJSONObject.Create(['ref',I+1,'subject',Title,'status',Stage,
          'description',Card.Get('description',''),'tags',Tags,'history',History,
          'attachments',TJSONArray.Create,'watchers',TJSONArray.Create,'version',1,
          'custom_attributes_values',CustomAttributes(Kind)]);
        AddReleases;
        if (Kind='epic') or (Kind='story') then
        begin
          Entry.Add('client_requirement',ClientRequirement);
          Entry.Add('team_requirement',TeamRequirement);
        end;
        if Kind<>'epic' then Entry.Add('due_date_reason',DueReason);
        if Kind='task' then
        begin
          if TaskStatus<>'' then
          begin
            Stage:=TaskStatus;
            Entry.Strings['status']:=Stage;
            AddStatus(Dump.Arrays['task_statuses'],Stage,Closed.Exec(Stage),TJSONNull.Create);
          end;
          Entry.Add('is_iocaine',Iocaine);
        end;
        AddDate(Entry,'due_date',Card.Get('dueAt',''),ISODate);
        Start:=DateText(Card.Get('createdAt',''),ISOStamp);
        if Start='' then Start:=Stamp;
        Entry.Add('created_date',Start); Entry.Add('modified_date',Start);
        Author:=Card.Get('requestedBy','');
        if Author='' then Author:=Users.Get(Card.Get('userId',''),'');
        if Author<>'' then Entry.Add('owner',Author) else Entry.Add('owner',TJSONNull.Create);
        Entry.Add('is_blocked',Blocked);
        Entry.Add('blocked_note',BlockedNote);
        Planning:=Card.Get('scrum',TJSONObject(nil));
        Finish:='';
        if Planning<>nil then Finish:=Sprints.Get(Planning.Get('sprintId',''),'');
        Ids:=Card.Get('labelIds',TJSONArray(nil));
        if Ids<>nil then for J:=0 to Ids.Count-1 do
        begin
          Text:=Labels.Get(Ids.Strings[J],'');
          if Text='' then Continue;
          if (Kind='issue') and (AnsiStartsStr('type:',Text) or AnsiStartsStr('priority:',Text) or AnsiStartsStr('severity:',Text)) then
            Entry.Strings[Copy(Text,1,Pos(':',Text)-1)]:=Copy(Text,Pos(':',Text)+1,MaxInt)
          else Tags.Add(Text);
        end;
        for J:=0 to Comments.Count-1 do
        begin
          Row:=Comments.Objects[J]; Text:=Row.Get('text','');
          if (Row.Get('cardId','')<>Id) or (Trim(Text)='') then Continue;
          Author:=Users.Get(Row.Get('userId',''),'');
          Parent:=TJSONObject.Create(['comment',Text,'user',TJSONArray.Create([Author,Author]),'type',1]);
          AddDate(Parent,'created_at',Row.Get('createdAt',''),ISOStamp);
          History.Add(Parent);
        end;
        case Kind of
          'epic':
            begin
              Epics.Add(Entry); EpicsById.Add(Id,Epics.Count-1);
              Entry.Add('related_user_stories',TJSONArray.Create);
              AddStatus(StatusEpics,Stage,Done,TJSONNull.Create);
            end;
          'story':
            begin
              Stories.Add(Entry); StoriesById.Add(Id,Stories.Count-1);
              BacklogOrder:=I+1;
              if Planning<>nil then
              begin
                Rank:=Planning.Find('backlogRank');
                if (Rank<>nil) and (Rank.JSONType=jtNumber) and
                  (Rank.AsFloat>=0) and (Rank.AsFloat<=1e12) then BacklogOrder:=Rank.AsFloat;
              end;
              Entry.Add('backlog_order',BacklogOrder);
              Entry.Add('is_closed',Done);
              Entry.Add('role_points',TJSONArray.Create([TJSONObject.Create(['role','Team','points',PointName])]));
              if Name<>'Default' then Entry.Add('swimlane',Name) else Entry.Add('swimlane',TJSONNull.Create);
              SetMilestone(Entry,Finish);
              AddDate(Entry,'finish_date',Card.Get('endAt',''),ISOStamp);
              if EpicsById.Find(Key)<>nil then
              begin
                Related:=Epics.Objects[EpicsById.Integers[Key]].Arrays['related_user_stories'];
                Related.Add(TJSONObject.Create(['user_story',I+1,'order',Related.Count+1,'source_project_slug',TJSONNull.Create]));
              end;
              for J:=0 to ChecklistItems.Count-1 do
              begin
                Row:=ChecklistItems.Objects[J]; Text:=Trim(Row.Get('title',''));
                if (Row.Get('cardId','')<>Id) or (Text='') then Continue;
                Parent:=TJSONObject.Create(['ref',Ref,'subject',Text,'user_story',I+1,
                  'status',IfThen(Row.Get('isFinished',False),'Closed','New'),'description','',
                  'created_date',Start,'modified_date',Stamp,'tags',TJSONArray.Create,
                  'attachments',TJSONArray.Create,'history',TJSONArray.Create]);
                SetMilestone(Parent,Finish);
                Tasks.Add(Parent); Inc(Ref);
              end;
            end;
          'issue':
            begin
              Issues.Add(Entry); SetMilestone(Entry,Finish);
              AddStatus(StatusIssues,Stage,Done,TJSONNull.Create);
            end;
          'task':
            begin
              Tasks.Add(Entry);
              J:=0;
              while (ParentRef>0) and (StoriesById.Find(Key)=nil) and (J<Cards.Count) do
              begin
                Key:=Cards.Objects[ParentRef-1].Get('parentId','');
                ParentRef:=Refs.Get(Key,0); Inc(J);
              end;
              if (ParentRef>0) and (StoriesById.Find(Key)<>nil) then
              begin
                Entry.Add('user_story',ParentRef);
                Finish:=Stories.Objects[StoriesById.Integers[Key]].Get('milestone','');
              end;
              SetMilestone(Entry,Finish);
              AddDate(Entry,'finished_date',Card.Get('endAt',''),ISOStamp);
            end;
        end;
      end;
    Dump.Add('is_epics_activated',Epics.Count>0); Dump.Add('is_issues_activated',Issues.Count>0);
    Result:=Dump.FormatJSON([],2);
  finally
    ReleaseIds.Free; ReleaseNames.Free;
    MilestoneIds.Free; MilestoneNames.Free; MilestoneSlugs.Free; FieldDefinitions.Free; Closed.Free; Sprints.Free; Users.Free; Labels.Free; Lists.Free; Lanes.Free;
    EpicsById.Free; StoriesById.Free; Refs.Free; Dump.Free;
  end;
end;

function FocalboardBoard(Board:TJSONObject):string;
var Output,Statuses,LabelOptions,UserNames,LabelNames,ListNames,PlanningLines,ReleaseIds:TStringList;
  Cards,Comments,Items,Properties,Contents,Order,Ids,Picked:TJSONArray;
  Card,Row,Fields,PropertyValues,DateRange,Header,SprintNames,ReleaseNames:TJSONObject;
  BoardId,CardId,SourceId,Name,Key,Text,Author,PlanningLine:string;
  NowMs,Created,Due,Start,CommentDate:Int64;
  I,J:Integer;

  function BlockId(const Prefix,Source:string):string;
  begin
    Result:=Prefix+Copy(MD5Print(MD5String(Source)),1,26);
  end;

  function Millis(const Value:string):Int64;
  var At:TDateTime;
  begin
    Result:=0;
    if TryISO8601ToDate(Value,At,True) then
      Result:=DateTimeToUnix(At,True)*1000+MilliSecondOf(At);
  end;

  function OptionId(Names:TStringList; const Kind,Title:string):string;
  var Index:Integer;
  begin
    Index:=Names.IndexOf(Title);
    if Index<0 then Index:=Names.Add(Title);
    Result:=BlockId('o',BoardId+':'+Kind+':'+IntToStr(Index));
  end;

  function PropertyDoc(const Id,Title,Kind:string; Choices:TStringList):TJSONObject;
  var Choice:string; Entries:TJSONArray;
  begin
    Entries:=TJSONArray.Create;
    if Choices<>nil then for Choice in Choices do
      Entries.Add(TJSONObject.Create(['id',OptionId(Choices,Id,Choice),
        'value',Choice,'color','propColorDefault']));
    Result:=TJSONObject.Create(['id',Id,'name',Title,'type',Kind,'options',Entries]);
  end;

  function Block(const Id,Parent,Kind,Title:string; Data:TJSONObject; Stamp:Int64):TJSONObject;
  begin
    Result:=TJSONObject.Create(['id',Id,'parentId',Parent,'boardId',BoardId,'createdBy','','modifiedBy','',
      'schema',1,'type',Kind,'title',Title,'fields',Data,'createAt',Stamp,'updateAt',Stamp,'deleteAt',0]);
  end;

  procedure WriteLine(const Kind:string; Data:TJSONObject);
  var Line:TJSONObject;
  begin
    Line:=TJSONObject.Create(['type',Kind,'data',Data]);
    try
      Output.Add(Line.AsJSON);
    finally Line.Free; end;
  end;

  procedure AddContent(const Id,Kind,Title:string; Data:TJSONObject);
  begin
    Contents.Add(Block(Id,CardId,Kind,Title,Data,Created));
    Order.Add(Id);
  end;

var StatusId,LabelsId,DueId:string;
begin
  Output:=TStringList.Create; Statuses:=TStringList.Create; LabelOptions:=TStringList.Create;
  UserNames:=TStringList.Create; LabelNames:=TStringList.Create; ListNames:=TStringList.Create;
  SprintNames:=ExportSprintNames(Board);
  ReleaseNames:=ExportTextReleaseNames(Board);
  PlanningLines:=TStringList.Create;
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  try
    Output.LineBreak:=#10;
    Statuses.CaseSensitive:=True; LabelOptions.CaseSensitive:=True;
    UserNames.CaseSensitive:=True; LabelNames.CaseSensitive:=True; ListNames.CaseSensitive:=True;
    IndexNames(ListNames,Board.Arrays['lists'],'title');
    IndexNames(LabelNames,Board.Get('labels',TJSONArray(nil)),'name');
    IndexNames(UserNames,Board.Arrays['users'],'username');
    Cards:=Board.Arrays['cards']; Comments:=Board.Arrays['comments']; Items:=Board.Arrays['checklistItems'];
    BoardId:=BlockId('b',Board.Get('_id','board'));
    StatusId:=BlockId('p',BoardId+':status'); LabelsId:=BlockId('p',BoardId+':labels');
    DueId:=BlockId('p',BoardId+':due');
    NowMs:=DateTimeToUnix(Now,False)*1000;
    for I:=0 to ListNames.Count-1 do
    begin
      Text:=ListNames.ValueFromIndex[I];
      if Text<>'' then OptionId(Statuses,StatusId,Text);
    end;
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if Card.Get('archived',False) then Continue;
      Ids:=Card.Get('labelIds',TJSONArray(nil));
      if Ids=nil then Continue;
      for J:=0 to Ids.Count-1 do
      begin
        Text:=LabelNames.Values[Ids.Strings[J]];
        if Text<>'' then OptionId(LabelOptions,LabelsId,Text);
      end;
    end;
    Header:=TJSONObject.Create(['version',1,'date',NowMs]);
    try Output.Add(Header.AsJSON); finally Header.Free; end;
    Properties:=TJSONArray.Create([PropertyDoc(StatusId,'Status','select',Statuses),
      PropertyDoc(LabelsId,'Labels','multiSelect',LabelOptions),PropertyDoc(DueId,'Due','date',nil)]);
    WriteLine('board',TJSONObject.Create(['id',BoardId,'teamId','0','channelId','','createdBy','','modifiedBy','',
      'type','P','minimumRole','','title',Board.Get('title','WeKan board'),'description',Board.Get('description',''),
      'icon','','showDescription',False,'isTemplate',False,'templateVersion',0,'properties',TJSONObject.Create,
      'cardProperties',Properties,'createAt',NowMs,'updateAt',NowMs,'deleteAt',0]));
    Fields:=TJSONObject.Create(['viewType','board','groupById',StatusId,'sortOptions',TJSONArray.Create,
      'visiblePropertyIds',TJSONArray.Create([LabelsId,DueId]),'visibleOptionIds',TJSONArray.Create,
      'hiddenOptionIds',TJSONArray.Create,'collapsedOptionIds',TJSONArray.Create,
      'filter',TJSONObject.Create(['operation','and','filters',TJSONArray.Create]),
      'cardOrder',TJSONArray.Create,'columnWidths',TJSONObject.Create,'columnCalculations',TJSONObject.Create,
      'kanbanCalculations',TJSONObject.Create,'defaultTemplateId','']);
    WriteLine('block',Block(BlockId('v',BoardId+':view'),BoardId,'view','Board view',Fields,NowMs));
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if Card.Get('archived',False) then Continue;
      SourceId:=Card.Get('_id','');
      CardId:=BlockId('c',BoardId+':'+SourceId);
      Name:=Card.Get('title','');
      if Name='' then Name:='Untitled';
      Created:=Millis(Card.Get('createdAt',''));
      if Created=0 then Created:=NowMs;
      PropertyValues:=TJSONObject.Create;
      Text:=ListNames.Values[Card.Get('listId','')];
      if Text<>'' then PropertyValues.Add(StatusId,OptionId(Statuses,StatusId,Text));
      Picked:=TJSONArray.Create;
      Ids:=Card.Get('labelIds',TJSONArray(nil));
      if Ids<>nil then for J:=0 to Ids.Count-1 do
      begin
        Text:=LabelNames.Values[Ids.Strings[J]];
        if Text<>'' then Picked.Add(OptionId(LabelOptions,LabelsId,Text));
      end;
      if Picked.Count>0 then PropertyValues.Add(LabelsId,Picked) else Picked.Free;
      Due:=Millis(Card.Get('dueAt','')); Start:=Millis(Card.Get('startAt',''));
      if Due<>0 then
      begin
        DateRange:=TJSONObject.Create;
        try
          if (Start<>0) and (Start<Due) then
          begin
            DateRange.Add('from',Start); DateRange.Add('to',Due);
          end
          else DateRange.Add('from',Due);
          PropertyValues.Add(DueId,DateRange.AsJSON);
        finally DateRange.Free; end;
      end;
      Order:=TJSONArray.Create;
      Fields:=TJSONObject.Create(['icon','','properties',PropertyValues,'contentOrder',Order,'isTemplate',False]);
      Contents:=TJSONArray.Create;
      try
        Text:=Card.Get('description','');
        PlanningLines.Clear;
        AddTextPlanning(PlanningLines,Card,SprintNames,ReleaseNames,ReleaseIds,'');
        for PlanningLine in PlanningLines do
        begin
          if Text<>'' then Text:=Text+#10;
          Text:=Text+PlanningLine;
        end;
        if Text<>'' then AddContent(BlockId('a',CardId), 'text',Text,TJSONObject.Create);
        for J:=0 to Items.Count-1 do
        begin
          Row:=Items.Objects[J];
          if Row.Get('cardId','')<>SourceId then Continue;
          Key:=BlockId('x',CardId+':'+Row.Get('_id',''));
          AddContent(Key,'checkbox',Row.Get('title',''),TJSONObject.Create(['value',Row.Get('isFinished',False)]));
        end;
        WriteLine('block',Block(CardId,BoardId,'card',Name,Fields,Created));
        while Contents.Count>0 do WriteLine('block',TJSONObject(Contents.Extract(0)));
      finally Contents.Free; end;
      for J:=0 to Comments.Count-1 do
      begin
        Row:=Comments.Objects[J]; Text:=Row.Get('text','');
        if (Row.Get('cardId','')<>SourceId) or (Trim(Text)='') then Continue;
        Author:=UserNames.Values[Row.Get('userId','')];
        if Author<>'' then Text:=Author+': '+Text;
        CommentDate:=Millis(Row.Get('createdAt',''));
        if CommentDate=0 then CommentDate:=Created;
        WriteLine('block',Block(BlockId('m',CardId+':'+Row.Get('_id','')),CardId,'comment',Text,
          TJSONObject.Create,CommentDate));
      end;
    end;
    Result:=Output.Text;
  finally
    ReleaseIds.Free; PlanningLines.Free; ReleaseNames.Free; SprintNames.Free; ListNames.Free; LabelNames.Free; UserNames.Free; LabelOptions.Free; Statuses.Free; Output.Free;
  end;
end;

function SuperProductivityBoard(Board:TJSONObject; IncludePeople:Boolean):string;
var Backup,Data,Projects,Tasks,Tags,Notes,Boards,Project,Task,Panel,
  Config,Row,Parent,DayTimes,Archive,Theme,Advanced,Fields,SprintNames,ReleaseNames:TJSONObject;
  TasksIds,Panels,PanelIds,ProjectTaskIds,Selected,Checks,Items,
  Cards,Lists,Lanes,Labels,Ids,Definitions:TJSONArray;
  ListNames,LaneNames,LabelNames,ProjectKeys,TagNames,CardKeys,UsedLanes,Seen,PlanningLines,ReleaseIds,UserNames:TStringList;
  I,J,K,Root,Number,DoneState,BacklogState:Integer;
  Id,ProjectId,ParentId,Title,BoardTitle,LaneId,ListTitle,Kind,Text,CardId,CheckId,Key,PlanningLine:string;
  NowMs,Created,Ended,Due,Spent,Estimate:Int64;
  Hours:Double;
  Priority:Integer;
  Fmt:TFormatSettings;
  Done,HasBacklog:Boolean;

  function State(const Name:string; Container:TJSONObject):TJSONObject;
  begin
    Result:=TJSONObject.Create(['ids',TJSONArray.Create,'entities',TJSONObject.Create]);
    Container.Add(Name,Result);
  end;

  procedure AddEntity(Store:TJSONObject; const Id:string; Entity:TJSONObject);
  begin
    Store.Arrays['ids'].Add(Id);
    Store.Objects['entities'].Add(Id,Entity);
  end;

  function Millis(const Value:string):Int64;
  var At:TDateTime;
  begin
    Result:=0;
    if TryISO8601ToDate(Value,At,True) then
      Result:=DateTimeToUnix(At,True)*1000+MilliSecondOf(At);
  end;

  function TagFor(const Name,FixedId,Color:string):string;
  var Entry:TJSONObject; Index:Integer;
  begin
    if FixedId<>'' then Result:=FixedId
    else
    begin
      Index:=TagNames.IndexOf(Name);
      if Index<0 then Index:=TagNames.Add(Name);
      Result:='wekan-tag-'+IntToStr(Index+1);
    end;
    if Tags.Objects['entities'].Find(Result)<>nil then Exit;
    Entry:=TJSONObject.Create(['id',Result,'title',Name,'created',NowMs,'taskIds',TJSONArray.Create,
      'color',TJSONNull.Create,'icon',TJSONNull.Create]);
    Entry.Add('theme',Theme.Clone);
    Entry.Objects['theme'].Strings['primary']:=Color;
    Entry.Add('advancedCfg',Advanced.Clone);
    if Result='TODAY' then Entry.Strings['icon']:='wb_sunny';
    AddEntity(Tags,Result,Entry);
  end;

  function ListKind(const Title:string):string;
  begin
    case LowerCase(Trim(Title)) of
      'to do','todo': Result:='todo';
      'in progress': Result:='progress';
      'done': Result:='done';
      'backlog': Result:='backlog';
      else Result:='other';
    end;
  end;

  function RootCard(Index:Integer):Integer;
  var Cursor:Integer; ParentKey:string;
  begin
    Result:=Index;
    Seen.Clear;
    while True do
    begin
      ParentKey:=Cards.Objects[Result].Get('parentId','');
      Cursor:=CardKeys.IndexOfName(ParentKey);
      if Cursor<0 then Exit;
      if Seen.IndexOf(ParentKey)>=0 then Exit(Index);
      Seen.Add(ParentKey);
      Result:=StrToInt(CardKeys.ValueFromIndex[Cursor]);
    end;
  end;

begin
  NowMs:=DateTimeToUnix(Now,False)*1000;
  Backup:=TJSONObject.Create(['timestamp',NowMs,'lastUpdate',NowMs,'crossModelVersion',4.5]);
  Theme:=TJSONObject.Create(['isAutoContrast',True,'isDisableBackgroundTint',False,'primary','#29a1aa',
    'huePrimary','500','accent','#ff4081','hueAccent','500','warn','#e11826','hueWarn','500',
    'backgroundImageDark',TJSONNull.Create,'backgroundImageLight',TJSONNull.Create,
    'backgroundOverlayOpacity',20,'backgroundImageBlur',0]);
  Advanced:=TJSONObject.Create(['worklogExportSettings',TJSONObject.Create([
    'cols',TJSONArray.Create(['DATE','START','END','TIME_CLOCK','TITLES_INCLUDING_SUB']),
    'roundWorkTimeTo',TJSONNull.Create,'roundStartTimeTo',TJSONNull.Create,'roundEndTimeTo',TJSONNull.Create,
    'separateTasksBy',' | ','groupBy','DATE'])]);
  ListNames:=TStringList.Create; LaneNames:=TStringList.Create; LabelNames:=TStringList.Create;
  ProjectKeys:=TStringList.Create; TagNames:=TStringList.Create; CardKeys:=TStringList.Create;
  UsedLanes:=TStringList.Create; Seen:=TStringList.Create;
  SprintNames:=ExportSprintNames(Board);
  ReleaseNames:=ExportTextReleaseNames(Board);
  PlanningLines:=TStringList.Create;
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  UserNames:=TStringList.Create; UserNames.CaseSensitive:=True;
  try
    if IncludePeople then IndexNames(UserNames,Board.Arrays['users'],'username');
    ListNames.CaseSensitive:=True; LaneNames.CaseSensitive:=True; LabelNames.CaseSensitive:=True;
    ProjectKeys.CaseSensitive:=True; TagNames.CaseSensitive:=True; CardKeys.CaseSensitive:=True;
    UsedLanes.CaseSensitive:=True; Seen.CaseSensitive:=True;
    Data:=TJSONObject.Create; Backup.Add('data',Data);
    Projects:=State('project',Data); Tasks:=State('task',Data); Tags:=State('tag',Data);
    Notes:=State('note',Data); Notes.Add('todayOrder',TJSONArray.Create);
    for Key in ['currentTaskId','selectedTaskId','lastCurrentTaskId'] do Tasks.Add(Key,TJSONNull.Create);
    Tasks.Add('isDataLoaded',False);
    for Key in ['archiveYoung','archiveOld'] do
    begin
      Archive:=TJSONObject.Create; Data.Add(Key,Archive);
      State('task',Archive);
      Archive.Add('lastTimeTrackingFlush',0);
      Archive.Add('timeTracking',TJSONObject.Create(['project',TJSONObject.Create,'tag',TJSONObject.Create]));
    end;
    Boards:=TJSONObject.Create(['boardCfgs',TJSONArray.Create]); Data.Add('boards',Boards);
    Panels:=TJSONArray.Create;
    BoardTitle:=Trim(Board.Get('title',''));
    if BoardTitle='' then BoardTitle:='WeKan board';
    Config:=TJSONObject.Create(['id','wekan-board','title',BoardTitle,'panels',Panels]);
    Boards.Arrays['boardCfgs'].Add(Config);
    Definitions:=Board.Get('customFields',TJSONArray(nil));
    Fmt:=DefaultFormatSettings; Fmt.DecimalSeparator:='.';
    Lists:=Board.Arrays['lists']; Lanes:=Board.Arrays['swimlanes']; Cards:=Board.Arrays['cards'];
    Labels:=Board.Get('labels',TJSONArray(nil));
    Checks:=Board.Arrays['checklists']; Items:=Board.Arrays['checklistItems'];
    for I:=0 to Lists.Count-1 do
    begin
      Row:=Lists.Objects[I];
      if not Row.Get('archived',False) then
        ListNames.Values['list-'+Row.Get('_id','')]:=Row.Get('title','');
    end;
    IndexNames(LaneNames,Lanes,'title'); IndexNames(LabelNames,Labels,'name');
    for I:=0 to Cards.Count-1 do
    begin
      Row:=Cards.Objects[I]; Id:=Row.Get('_id','');
      if Row.Get('archived',False) then Continue;
      CardKeys.Values[Id]:=IntToStr(I);
      Key:=Row.Get('listId','');
      if ListNames.IndexOfName('list-'+Key)<0 then ListNames.Values['list-'+Key]:='Untitled';
      LaneId:=Row.Get('swimlaneId','');
      if UsedLanes.IndexOf(LaneId)<0 then UsedLanes.Add(LaneId);
    end;
    if UsedLanes.Count=0 then UsedLanes.Add('');
    for I:=0 to UsedLanes.Count-1 do
    begin
      LaneId:=UsedLanes[I];
      Title:=LaneNames.Values[LaneId];
      if Title='' then Title:='Default';
      if UsedLanes.Count=1 then Title:=BoardTitle;
      ProjectId:='wekan-project-'+IntToStr(I+1);
      ProjectKeys.Values['lane-'+LaneId]:=ProjectId;
      Project:=TJSONObject.Create(['id',ProjectId,'title',Title,'created',NowMs,'isHiddenFromMenu',False,
        'isArchived',False,'isEnableBacklog',False,'taskIds',TJSONArray.Create,
        'backlogTaskIds',TJSONArray.Create,'noteIds',TJSONArray.Create,'icon',TJSONNull.Create,
        'theme',Theme.Clone,'advancedCfg',Advanced.Clone]);
      AddEntity(Projects,ProjectId,Project);
    end;
    TagFor('Today','TODAY','#6495ED');
    HasBacklog:=False;
    for I:=0 to CardKeys.Count-1 do
    begin
      CardId:=CardKeys.Names[I]; Number:=StrToInt(CardKeys.ValueFromIndex[I]);
      Row:=Cards.Objects[Number];
      Root:=RootCard(Number); Parent:=Cards.Objects[Root];
      ProjectId:=ProjectKeys.Values['lane-'+Parent.Get('swimlaneId','')];
      Project:=Projects.Objects['entities'].Objects[ProjectId];
      ListTitle:=ListNames.Values['list-'+Row.Get('listId','')];
      if ListTitle='' then ListTitle:='Untitled';
      Kind:=ListKind(ListTitle);
      Ended:=Millis(Row.Get('endAt','')); Created:=Millis(Row.Get('createdAt',''));
      if Created=0 then Created:=NowMs;
      Done:=(Ended<>0) or (Kind='done');
      Title:=Trim(Row.Get('title',''));
      if Title='' then Title:='Untitled';
      Text:=Trim(Row.Get('description',''));
      PlanningLines.Clear;
      AddTextPlanning(PlanningLines,Row,SprintNames,ReleaseNames,ReleaseIds,'');
      for PlanningLine in PlanningLines do
      begin
        if Text<>'' then Text:=Text+#10;
        Text:=Text+PlanningLine;
      end;
      for J:=0 to Checks.Count-1 do
      begin
        Parent:=Checks.Objects[J];
        if Parent.Get('cardId','')<>CardId then Continue;
        CheckId:=Parent.Get('_id','');
        Key:='';
        for K:=0 to Items.Count-1 do
        begin
          Parent:=Items.Objects[K];
          if (Parent.Get('cardId','')=CardId) and (Parent.Get('checklistId','')=CheckId) then
            Key:=Key+#10+IfThen(Parent.Get('isFinished',False),'- [x] ','- [ ] ')+Trim(Parent.Get('title',''));
        end;
        if Key='' then Continue;
        if Text<>'' then Text:=Text+#10#10;
        Text:=Text+'### '+Checks.Objects[J].Get('title','Checklist')+Key;
      end;
      Estimate:=0; Priority:=0;
      if Definitions<>nil then
      begin
        Fields:=ExportCardFields(Row,Definitions);
        try
          case LowerCase(Trim(Fields.Get('Priority',''))) of
            'low','1': Priority:=1;
            'medium','2': Priority:=2;
            'high','3': Priority:=3;
          end;
          Hours:=StrToFloatDef(Fields.Get('Time estimate (hours)',''),0,Fmt);
          if (Hours>0) and (Hours<High(Int64)/3600000) then
            Estimate:=Trunc(Hours*3600000+0.5);
          for J:=0 to Fields.Count-1 do
          begin
            Key:=Fields.Names[J];
            if (Key='Priority') or (Key='Time estimate (hours)') then Continue;
            if Text<>'' then Text:=Text+#10#10;
            Text:=Text+Key+': '+Fields.Items[J].AsString;
          end;
        finally Fields.Free; end;
      end;
      Spent:=Round(Max(0,Row.Get('spentTime',0.0))*3600000);
      DayTimes:=TJSONObject.Create;
      if Spent>0 then
      begin
        Due:=Ended;
        if Due=0 then Due:=Created;
        DayTimes.Add(FormatDateTime('yyyy-mm-dd',UnixToDateTime(Due div 1000,True)),Spent);
      end;
      Selected:=TJSONArray.Create;
      Task:=TJSONObject.Create(['id',CardId,'title',Title,'projectId',ProjectId,'notes',Text,
        'isDone',Done,'created',Created,'subTaskIds',TJSONArray.Create,'tagIds',Selected,
        'timeSpent',Spent,'timeSpentOnDay',DayTimes,'timeEstimate',Estimate,'attachments',TJSONArray.Create]);
      if Priority<>0 then Task.Add('priority',Priority);
      AddEntity(Tasks,CardId,Task);
      WriteBoardAssignees(Row,Task,UserNames);
      if Done then
      begin
        if Ended=0 then Ended:=NowMs;
        Task.Add('doneOn',Ended);
      end;
      Due:=Millis(Row.Get('dueAt',''));
      if Due<>0 then
        if Due mod 86400000=0 then Task.Add('dueDay',FormatDateTime('yyyy-mm-dd',UnixToDateTime(Due div 1000,True)))
        else Task.Add('dueWithTime',Due);
      Seen.Clear;
      Seen.Sorted:=True; Seen.Duplicates:=dupIgnore;
      Ids:=Row.Get('labelIds',TJSONArray(nil));
      if Ids<>nil then for J:=0 to Ids.Count-1 do
      begin
        Title:=Trim(LabelNames.Values[Ids.Strings[J]]);
        if Title<>'' then Seen.Add(TagFor(Title,'','#a05db1'));
      end;
      if Kind='other' then Seen.Add(TagFor(ListTitle,'','#a05db1'));
      if (Kind='progress') and not Done then Seen.Add(TagFor('in-progress','KANBAN_IN_PROGRESS','#ffa726'));
      for Id in Seen do
      begin
        Selected.Add(Id);
        Tags.Objects['entities'].Objects[Id].Arrays['taskIds'].Add(CardId);
      end;
      if Root<>Number then Task.Add('parentId',Cards.Objects[Root].Get('_id',''))
      else
      begin
        ProjectTaskIds:=Project.Arrays['taskIds'];
        if (Kind='backlog') and not Done then
        begin
          HasBacklog:=True;
          Project.Booleans['isEnableBacklog']:=True;
          ProjectTaskIds:=Project.Arrays['backlogTaskIds'];
        end;
        ProjectTaskIds.Add(CardId);
      end;
    end;
    TasksIds:=Tasks.Arrays['ids'];
    for I:=0 to TasksIds.Count-1 do
    begin
      Id:=TasksIds.Strings[I]; Task:=Tasks.Objects['entities'].Objects[Id];
      ParentId:=Task.Get('parentId','');
      if ParentId<>'' then Tasks.Objects['entities'].Objects[ParentId].Arrays['subTaskIds'].Add(Id);
    end;
    for I:=0 to ListNames.Count-1 do
    begin
      ListTitle:=ListNames.ValueFromIndex[I];
      Kind:=ListKind(ListTitle); DoneState:=3; BacklogState:=2;
      Selected:=TJSONArray.Create; Ids:=TJSONArray.Create; PanelIds:=TJSONArray.Create;
      case Kind of
        'done': begin DoneState:=2; BacklogState:=1; end;
        'progress': Selected.Add(TagFor('in-progress','KANBAN_IN_PROGRESS','#ffa726'));
        'backlog': BacklogState:=3;
        'todo':
          begin
            if not HasBacklog then BacklogState:=1;
            for J:=0 to ListNames.Count-1 do
              if ListKind(ListNames.ValueFromIndex[J])='other' then
                Ids.Add(TagFor(ListNames.ValueFromIndex[J],'','#a05db1'));
            for J:=0 to ListNames.Count-1 do
              if ListKind(ListNames.ValueFromIndex[J])='progress' then
              begin
                Ids.Add(TagFor('in-progress','KANBAN_IN_PROGRESS','#ffa726'));
                Break;
              end;
          end;
        else Selected.Add(TagFor(ListTitle,'','#a05db1'));
      end;
      for J:=0 to CardKeys.Count-1 do
        if 'list-'+Cards.Objects[StrToInt(CardKeys.ValueFromIndex[J])].Get('listId','')=ListNames.Names[I] then
          PanelIds.Add(CardKeys.Names[J]);
      Panel:=TJSONObject.Create(['id','wekan-panel-'+IntToStr(I+1),'title',ListTitle,
        'taskIds',PanelIds,'includedTagIds',Selected,'excludedTagIds',Ids,'projectIds',TJSONArray.Create(['']),
        'taskDoneState',DoneState,'scheduledState',1,'backlogState',BacklogState,'isParentTasksOnly',False]);
      Panels.Add(Panel);
    end;
    Config.Add('cols',Min(Panels.Count,4));
    if Panels.Count=0 then Boards.Arrays['boardCfgs'].Clear;
    Result:=Backup.FormatJSON([],2);
  finally
    UserNames.Free; ReleaseIds.Free; PlanningLines.Free; ReleaseNames.Free; SprintNames.Free;
    Seen.Free; UsedLanes.Free; CardKeys.Free; TagNames.Free; ProjectKeys.Free;
    LabelNames.Free; LaneNames.Free; ListNames.Free; Advanced.Free; Theme.Free; Backup.Free;
  end;
end;

function TasksOrgBoard(Board:TJSONObject; IncludePeople:Boolean):string;
var Backup,Data,Task,Card,Entry,Parent,Tag,Fields,SprintNames,ReleaseNames:TJSONObject;
  Tasks,Calendars,Tags,Cards,Comments,Items,Rows,Ids,Values,Definitions:TJSONArray;
  Lists,Labels,CardLists,TagNames,PlanningLines,ReleaseIds,UserNames:TStringList;
  Account,CardId,ListId,Calendar,RemoteId,ParentId,Name,Text,PlanningLine:string;
  I,J:Integer;
  Fmt:TFormatSettings;
  NowMs,Created,Completed:Int64;

  function ExportId(const Kind,Value:string):string;
  var UnitValue:WideChar;
  begin
    Result:='wekan-'+Kind+'-';
    for UnitValue in UTF8Decode(Value) do
      if (UnitValue<=#127) and (Char(UnitValue) in ['A'..'Z','a'..'z','0'..'9','_','-']) then
        Result:=Result+Char(UnitValue)
      else Result:=Result+'_';
  end;

  function Millis(const DateText:string; AllDay:Boolean=False):Int64;
  const DayMs=86400000;
  var At:TDateTime; TimeMs:Int64;
  begin
    Result:=0;
    if not TryISO8601ToDate(DateText,At,True) then Exit;
    Result:=DateTimeToUnix(At,True)*1000+MilliSecondOf(At);
    if Result<=0 then Exit(0);
    if not AllDay then Exit;
    TimeMs:=Result mod DayMs;
    if (TimeMs=0) or (TimeMs=DayMs div 2) then
      Result:=Result-TimeMs+DayMs div 2
    else Result:=Result-Result mod 60000+1000;
  end;

  procedure AddDate(const Source,Target:string; AllDay:Boolean);
  var Value:Int64;
  begin
    Value:=Millis(Card.Get(Source,''),AllDay);
    if Value>0 then Task.Add(Target,Value);
  end;

  function AddTask(const Id,ParentId,Title:string; Completion:Int64):TJSONObject;
  var Link,TaskData:TJSONObject;
  begin
    TaskData:=TJSONObject.Create(['remoteId',Id,'title',Title,'creationDate',Created,'modificationDate',NowMs]);
    if Completion>0 then TaskData.Add('completionDate',Completion);
    Link:=TJSONObject.Create(['calendar',Calendar,'remoteId',Id,'object',Id+'.ics']);
    if ParentId<>'' then Link.Add('remoteParent',ParentId);
    Result:=TJSONObject.Create(['task',TaskData,'caldavTasks',TJSONArray.Create([Link])]);
    Tasks.Add(Result);
  end;

var Timing:Double; CommentTime:Int64;
begin
  NowMs:=DateTimeToUnix(Now,False)*1000;
  Account:=ExportId('board',Board.Get('_id','export'));
  Backup:=TJSONObject.Create(['version',151300,'timestamp',NowMs]);
  Data:=TJSONObject.Create;
  Backup.Add('data',Data);
  Tasks:=TJSONArray.Create; Data.Add('tasks',Tasks);
  Calendars:=TJSONArray.Create; Data.Add('caldavCalendars',Calendars);
  Tags:=TJSONArray.Create; Data.Add('tags',Tags);
  Data.Add('caldavAccounts',TJSONArray.Create([
    TJSONObject.Create(['uuid',Account,'name',Board.Get('title','WeKan board'),'accountType',2])]));
  for Name in ['places','filters','taskListMetadata','taskAttachments'] do Data.Add(Name,TJSONArray.Create);
  for Name in ['intPrefs','longPrefs','stringPrefs','boolPrefs','setPrefs'] do Data.Add(Name,TJSONObject.Create);
  Lists:=TStringList.Create; Labels:=TStringList.Create;
  CardLists:=TStringList.Create; TagNames:=TStringList.Create;
  SprintNames:=ExportSprintNames(Board);
  ReleaseNames:=ExportTextReleaseNames(Board);
  PlanningLines:=TStringList.Create;
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  UserNames:=TStringList.Create; UserNames.CaseSensitive:=True;
  try
    if IncludePeople then IndexNames(UserNames,Board.Arrays['users'],'username');
    Lists.CaseSensitive:=True; Labels.CaseSensitive:=True;
    CardLists.CaseSensitive:=True; TagNames.CaseSensitive:=True;
    IndexNames(Lists,Board.Arrays['lists'],'title');
    IndexNames(Labels,Board.Get('labels',TJSONArray(nil)),'name');
    for I:=0 to Lists.Count-1 do
      Calendars.Add(TJSONObject.Create(['account',Account,'uuid',ExportId('list',Lists.Names[I]),
        'name',Lists.ValueFromIndex[I],'order',I]));
    Fmt:=DefaultFormatSettings; Fmt.DecimalSeparator:='.';
    Definitions:=Board.Get('customFields',TJSONArray(nil));
    Cards:=Board.Arrays['cards']; Comments:=Board.Arrays['comments']; Items:=Board.Arrays['checklistItems'];
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I]; ListId:=Card.Get('listId','');
      if not Card.Get('archived',False) and (Lists.IndexOfName(ListId)>=0) then
        CardLists.Values[Card.Get('_id','')]:=ListId;
    end;
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I]; CardId:=Card.Get('_id',''); ListId:=CardLists.Values[CardId];
      if ListId='' then Continue;
      Calendar:=ExportId('list',ListId);
      RemoteId:=ExportId('card',CardId);
      ParentId:=Card.Get('parentId','');
      if (ParentId<>'') and (CardLists.Values[ParentId]=ListId) then ParentId:=ExportId('card',ParentId)
      else ParentId:='';
      Created:=Millis(Card.Get('createdAt',''));
      if Created=0 then Created:=NowMs;
      Completed:=Millis(Card.Get('endAt',''));
      Name:=Trim(Card.Get('title',''));
      Entry:=AddTask(RemoteId,ParentId,IfThen(Name='','Untitled',Name),Completed);
      Task:=Entry.Objects['task'];
      WriteBoardAssignees(Card,Task,UserNames);
      AddDate('dueAt','dueDate',True);
      AddDate('startAt','hideUntil',True);
      Text:=Card.Get('description','');
      PlanningLines.Clear;
      AddTextPlanning(PlanningLines,Card,SprintNames,ReleaseNames,ReleaseIds,'');
      for PlanningLine in PlanningLines do
      begin
        if Text<>'' then Text:=Text+#10;
        Text:=Text+PlanningLine;
      end;
      if Definitions<>nil then
      begin
        Fields:=ExportCardFields(Card,Definitions);
        try
          case Fields.Get('Priority','') of
            'High': Task.Add('priority',0);
            'Medium': Task.Add('priority',1);
            'Low': Task.Add('priority',2);
          end;
          Timing:=StrToFloatDef(Fields.Get('Estimate (hours)',''),0,Fmt);
          if (Timing>0) and (Timing<High(Int64)/3600) then
            Task.Add('estimatedSeconds',Trunc(Timing*3600+0.5));
          for J:=0 to Fields.Count-1 do
          begin
            Name:=Fields.Names[J];
            if (Name='Priority') or (Name='Estimate (hours)') then Continue;
            if Text<>'' then Text:=Text+#10#10;
            Text:=Text+Name+': '+Fields.Items[J].AsString;
          end;
        finally Fields.Free; end;
      end;
      if Text<>'' then Task.Add('notes',Text);
      Timing:=Card.Get('spentTime',0.0);
      if Timing>0 then Task.Add('elapsedSeconds',Round(Timing*3600));
      Rows:=TJSONArray.Create; Entry.Add('tags',Rows);
      Ids:=Card.Get('labelIds',TJSONArray(nil));
      if Ids<>nil then for J:=0 to Ids.Count-1 do
      begin
        Name:=Trim(Labels.Values[Ids.Strings[J]]);
        if Name='' then Continue;
        Text:=ExportId('tag',Name);
        Tag:=TJSONObject.Create(['name',Name,'tagUid',Text]);
        Rows.Add(Tag);
        if TagNames.IndexOf(Name)>=0 then Continue;
        TagNames.Add(Name);
        Tags.Add(TJSONObject.Create(['name',Name,'remoteId',Text]));
      end;
      if Rows.Count=0 then Entry.Delete('tags');
      Values:=TJSONArray.Create; Entry.Add('comments',Values);
      for J:=0 to Comments.Count-1 do
      begin
        Parent:=Comments.Objects[J]; Text:=Parent.Get('text','');
        if (Parent.Get('cardId','')<>CardId) or (Trim(Text)='') then Continue;
        CommentTime:=Millis(Parent.Get('createdAt',''));
        if CommentTime=0 then CommentTime:=NowMs;
        Values.Add(TJSONObject.Create(['remoteId',ExportId('comment',CardId+'-'+IntToStr(Values.Count)),
          'message',Text,'created',CommentTime]));
      end;
      if Values.Count=0 then Entry.Delete('comments');
      for J:=0 to Items.Count-1 do
      begin
        Parent:=Items.Objects[J]; Name:=Trim(Parent.Get('title',''));
        if (Parent.Get('cardId','')<>CardId) or (Name='') then Continue;
        CommentTime:=0;
        if Parent.Get('isFinished',False) then
        begin
          CommentTime:=Completed;
          if CommentTime=0 then CommentTime:=NowMs;
        end;
        AddTask(ExportId('item',Parent.Get('_id','')),RemoteId,Name,CommentTime);
      end;
    end;
    Result:=Backup.FormatJSON([],2);
  finally
    UserNames.Free; ReleaseIds.Free; PlanningLines.Free; ReleaseNames.Free; SprintNames.Free;
    TagNames.Free; CardLists.Free; Labels.Free; Lists.Free; Backup.Free;
  end;
end;

procedure AddMarkdownPeople(Lines:TStringList; Card:TJSONObject; UserNames:TStringList; IncludePeople:Boolean; const Indent:string);
var Meta:TJSONObject; Data:string;
begin
  if not IncludePeople then Exit;
  Meta:=TJSONObject.Create;
  try
    WriteBoardAssignees(Card,Meta,UserNames);
    if Meta.Find('wekanAssignees')=nil then Exit;
    Data:=Meta.Arrays['wekanAssignees'].AsJSON;
    Data:=StringReplace(Data,'-','\u002d',[rfReplaceAll]);
    Data:=StringReplace(Data,'<','\u003c',[rfReplaceAll]);
    Lines.Add(Indent+'<!-- wekan:assignees '+Data+' -->');
  finally Meta.Free; end;
end;

function ObsidianBoard(Board:TJSONObject; IncludePeople:Boolean):string;
var UserNames,Lines,Body,Names,ReleaseIds:TStringList; Space:TRegExpr;
  Lists,Cards,Labels,Ids,Items:TJSONArray;
  Lane,Card,Limit,Item,SprintNames,ReleaseNames:TJSONObject;
  I,J,K:Integer;
  ListId,CardId,Title,Tag,Line,Due,Start,Finished,Clock:string;
  Done:Boolean;

  function Stamp(const Key,Pattern:string):string;
  var Value:TDateTime;
  begin
    Result:='';
    if TryISO8601ToDate(Card.Get(Key,''),Value,True) then
      Result:=FormatDateTime(Pattern,Value);
  end;

begin
  Lines:=TStringList.Create; Body:=TStringList.Create; Names:=TStringList.Create;
  Space:=TRegExpr.Create('('+WhiteSpace+')+');
  SprintNames:=ExportSprintNames(Board);
  ReleaseNames:=ExportTextReleaseNames(Board);
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  UserNames:=TStringList.Create; UserNames.CaseSensitive:=True;
  try
    if IncludePeople then IndexNames(UserNames,Board.Arrays['users'],'username');
    Lines.LineBreak:=#10;
    Lists:=Board.Arrays['lists']; Cards:=Board.Arrays['cards'];
    Labels:=Board.Get('labels',TJSONArray(nil)); Items:=Board.Arrays['checklistItems'];
    IndexNames(Names,Labels,'name');
    Lines.Add('---'); Lines.Add(''); Lines.Add('kanban-plugin: board');
    Lines.Add(''); Lines.Add('---'); Lines.Add('');
    for I:=0 to Lists.Count-1 do
    begin
      Lane:=Lists.Objects[I];
      if Lane.Get('archived',False) then Continue;
      ListId:=Lane.Get('_id','');
      Title:=Trim(Space.Replace(Lane.Get('title',''),' '));
      Limit:=Lane.Get('wipLimit',TJSONObject(nil));
      if (Limit<>nil) and Limit.Get('enabled',False) and (Limit.Get('value',0)>0) then
        Title:=Title+' ('+IntToStr(Limit.Get('value',0))+')';
      Lines.Add('## '+Title); Lines.Add('');
      for J:=0 to Cards.Count-1 do
      begin
        Card:=Cards.Objects[J];
        if Card.Get('archived',False) or (Card.Get('listId','')<>ListId) then Continue;
        CardId:=Card.Get('_id','');
        Title:=Trim(Space.Replace(Card.Get('title',''),' '));
        if Title='' then Title:='Untitled';
        Finished:=Stamp('endAt','yyyy-mm-dd');
        Done:=Finished<>'';
        Ids:=Card.Get('labelIds',TJSONArray(nil));
        if Ids<>nil then
          for K:=0 to Ids.Count-1 do
          begin
            Tag:=Trim(Names.Values[Ids.Strings[K]]);
            if Tag='done' then Done:=True
            else if Tag<>'' then Title:=Title+' #'+Space.Replace(Tag,'-');
          end;
        Due:=Stamp('dueAt','yyyy-mm-dd');
        if Due<>'' then
        begin
          Title:=Title+' @{'+Due+'}';
          Clock:=Stamp('dueAt','hh":"nn');
          if Clock<>'00:00' then Title:=Title+' @@{'+Clock+'}';
        end;
        Start:=Stamp('startAt','yyyy-mm-dd');
        if Start<>'' then Title:=Title+' 🛫 '+Start;
        if Finished<>'' then Title:=Title+' ✅ '+Finished;
        if not Done then
          case Card.Get('recurrenceInterval','') of
            'daily': Title:=Title+string(' 🔁 every day');
            'weekly': Title:=Title+string(' 🔁 every week');
            'monthly': Title:=Title+string(' 🔁 every month');
          end;
        Lines.Add(IfThen(Done,'- [x] ','- [ ] ')+Title);
        Body.Text:=Card.Get('description','');
        for Line in Body do Lines.Add('    '+Line);
        AddMarkdownPeople(Lines,Card,UserNames,IncludePeople,'    ');
        AddTextPlanning(Lines,Card,SprintNames,ReleaseNames,ReleaseIds,'    ');
        if Items<>nil then
          for K:=0 to Items.Count-1 do
          begin
            Item:=Items.Objects[K];
            if Item.Get('cardId','')=CardId then
              Lines.Add(IfThen(Item.Get('isFinished',False),'    - [x] ','    - [ ] ')+
                Trim(Space.Replace(Item.Get('title',''),' ')));
          end;
      end;
      Lines.Add(''); Lines.Add(''); Lines.Add('');
    end;
    Lines.Add('%% kanban:settings'); Lines.Add('```');
    Lines.Add('{"kanban-plugin":"board"}'); Lines.Add('```'); Lines.Add('%%');
    Result:=Lines.Text;
  finally
    UserNames.Free; ReleaseIds.Free; ReleaseNames.Free; SprintNames.Free; Space.Free; Names.Free; Body.Free; Lines.Free;
  end;
end;

function NotionBoard(Board:TJSONObject):string;
var Lines,ListNames,LaneNames,UserNames,LabelNames,Columns,Reserved,Lanes,People,Tags,PlanningLines,ReleaseIds:TStringList;
  Cards,Definitions:TJSONArray; Card,Fields,SprintNames,ReleaseNames:TJSONObject; Values:TJSONData; Cells:TStringArray;
  I,J,FirstCustom:Integer; Name,Key,Title,Person,PlanningLine:string;

  function Lane:string;
  begin
    Result:=LaneNames.Values[Card.Get('swimlaneId','')];
    if Result='' then Result:='Default';
  end;

  function DateText(const Key:string):string;
  var At:TDateTime;
  begin
    if TryISO8601ToDate(Card.Get(Key,''),At,True) then Result:=FormatDateTime('mm"/"dd"/"yyyy',At)
    else Result:='';
  end;

  function Clean(const Text:string):string;
  begin Result:=Trim(StringReplace(Text,',',' ',[rfReplaceAll])); end;

  function Joined(Target:TStrings):string;
  var K:Integer;
  begin
    Result:='';
    for K:=0 to Target.Count-1 do
    begin
      if K>0 then Result:=Result+', ';
      Result:=Result+Target[K];
    end;
  end;

begin
  Lines:=TStringList.Create; ListNames:=TStringList.Create; LaneNames:=TStringList.Create;
  UserNames:=TStringList.Create; LabelNames:=TStringList.Create;
  Columns:=TStringList.Create; Reserved:=TStringList.Create; Lanes:=TStringList.Create;
  People:=TStringList.Create; Tags:=TStringList.Create;
  SprintNames:=ExportSprintNames(Board);
  ReleaseNames:=ExportTextReleaseNames(Board);
  PlanningLines:=TStringList.Create;
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  try
    Lines.LineBreak:=#13#10;
    ListNames.CaseSensitive:=True; LaneNames.CaseSensitive:=True; UserNames.CaseSensitive:=True;
    LabelNames.CaseSensitive:=True; People.CaseSensitive:=True;
    Columns.CaseSensitive:=True; Lanes.CaseSensitive:=True;
    IndexNames(ListNames,Board.Arrays['lists'],'title'); IndexNames(LaneNames,Board.Arrays['swimlanes'],'title');
    IndexNames(UserNames,Board.Arrays['users'],'username'); IndexNames(LabelNames,Board.Get('labels',TJSONArray(nil)),'name');
    Definitions:=Board.Arrays['customFields'];
    for Name in ['Name','Status','Assignee','Tags','Start','Due','Description'] do
    begin Columns.Add(Name); Reserved.Add(Name); end;
    for Name in ['Swimlane','__proto__','constructor','prototype'] do Reserved.Add(Name);
    Cards:=Board.Arrays['cards'];
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if not Card.Get('archived',False) and (Lanes.IndexOf(Lane)<0) then Lanes.Add(Lane);
    end;
    if Lanes.Count>1 then Columns.Add('Swimlane');
    FirstCustom:=Columns.Count;
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if Card.Get('archived',False) then Continue;
      Fields:=ExportCardFields(Card,Definitions,ectYesNo);
      try
        for J:=0 to Fields.Count-1 do
        begin
          Name:=Fields.Names[J];
          if (Reserved.IndexOf(Name)<0) and (Columns.IndexOf(Name)<0) then Columns.Add(Name);
        end;
      finally Fields.Free; end;
    end;
    SetLength(Cells,Columns.Count);
    for I:=0 to Columns.Count-1 do Cells[I]:=Columns[I];
    AddCsvRow(Lines,Cells,Columns.Count);
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if Card.Get('archived',False) then Continue;
      People.Clear; Tags.Clear;
      for Key in ['assignees','members'] do
      begin
        Values:=Card.Find(Key);
        if Values is TJSONArray then for J:=0 to Values.Count-1 do
        begin
          Person:=Clean(UserNames.Values[Values.Items[J].AsString]);
          if (Person<>'') and (People.IndexOf(Person)<0) then People.Add(Person);
        end;
      end;
      Values:=Card.Find('labelIds');
      if Values is TJSONArray then for J:=0 to Values.Count-1 do
      begin
        Name:=Clean(LabelNames.Values[Values.Items[J].AsString]);
        if Name<>'' then Tags.Add(Name);
      end;
      Title:=Trim(Card.Get('title','')); if Title='' then Title:='Untitled';
      Cells[0]:=Title; Cells[1]:=ListNames.Values[Card.Get('listId','')];
      Cells[2]:=Joined(People); Cells[3]:=Joined(Tags); Cells[4]:=DateText('startAt');
      Cells[5]:=DateText('dueAt'); Cells[6]:=Card.Get('description','');
      PlanningLines.Clear;
      AddTextPlanning(PlanningLines,Card,SprintNames,ReleaseNames,ReleaseIds,'');
      for PlanningLine in PlanningLines do
      begin
        if Cells[6]<>'' then Cells[6]:=Cells[6]+#10;
        Cells[6]:=Cells[6]+PlanningLine;
      end;
      if Lanes.Count>1 then Cells[7]:=Lane;
      Fields:=ExportCardFields(Card,Definitions,ectYesNo);
      try
        for J:=FirstCustom to Columns.Count-1 do Cells[J]:=Fields.Get(Columns[J],'');
        AddCsvRow(Lines,Cells,Columns.Count);
      finally Fields.Free; end;
    end;
    Result:=Lines.Text;
  finally ReleaseIds.Free; PlanningLines.Free; ReleaseNames.Free; SprintNames.Free; Tags.Free; People.Free; Lanes.Free; Reserved.Free; Columns.Free; LabelNames.Free;
    UserNames.Free; LaneNames.Free; ListNames.Free; Lines.Free;
  end;
end;

function ExportFieldValue(Data: TJSONData; Choices: TJSONArray): string;
var Index: Integer; Choice: TJSONObject;
begin
  if Data.JSONType = jtBoolean then Exit(Data.AsJSON);
  Result := Data.AsString;
  if (Choices = nil) or (Data.JSONType <> jtString) then Exit;
  for Index := 0 to Choices.Count - 1 do
  begin
    Choice := Choices.Objects[Index];
    if Choice.Get('_id','') = Result then Exit(Choice.Get('name',''));
  end;
end;

procedure CollectExportPeople(Card:TJSONObject; UserNames,People:TStringList; IncludePeople:Boolean);
var Key, Person:string; IdList:TJSONArray; K:Integer;
begin
  People.Clear;
  if not IncludePeople then Exit;
  for Key in ['assignees','members'] do
  begin
    IdList:=Card.Get(Key,TJSONArray(nil));
    if IdList=nil then Continue;
    for K:=0 to IdList.Count-1 do
    begin
      Person:=UserNames.Values[IdList.Strings[K]];
      if (Person<>'') and (People.IndexOf(Person)<0) then People.Add(Person);
    end;
  end;
end;

function TickTickBoard(Board:TJSONObject; IncludePeople:Boolean):string;
var UserNames,People,Lines,ListNames,Labels,PlanningLines,ReleaseIds:TStringList;
  Cards,Items,Definitions:TJSONArray; Rows:array of TJSONObject;
  Card,Entry,Ids,Fields,SprintNames,ReleaseNames:TJSONObject; Values:TJSONData;
  I,J,Count,ColumnOrder,Width:Integer;
  Name,Id,Title,ColumnTitle,Content,Kind,Check,Tags,Tag,State,StartAt,DueAt,Completed,AllDay,
    RepeatRule,Priority,Folder,PlanningLine,BoardTitle:string;

  procedure Row(const Cells:array of string; Header:Boolean=False);
  var Text,Person:string; K:Integer;
  begin
    Text:='';
    for K:=0 to High(Cells) do
    begin
      if K>0 then Text:=Text+',';
      Text:=Text+'"'+StringReplace(Cells[K],'"','""',[rfReplaceAll])+'"';
    end;
    for K:=0 to Width-1 do
    begin
      Person:='';
      if Header then
      begin
        Person:='Assignee';
        if K>0 then Person:=Person+' '+IntToStr(K+1);
      end
      else if K<People.Count then Person:=People[K];
      Text:=Text+',"'+StringReplace(Person,'"','""',[rfReplaceAll])+'"';
    end;
    Lines.Add(Text);
  end;

  function Stamp(const PropertyName:string):string;
  var At:TDateTime;
  begin
    if not TryISO8601ToDate(Card.Get(PropertyName,''),At,True) then Exit('');
    Result:=FormatDateTime('yyyy-mm-dd"T"hh":"nn":"ss',At)+'+0000';
  end;

begin
  Lines:=TStringList.Create; ListNames:=TStringList.Create; Labels:=TStringList.Create;
  Ids:=TJSONObject.Create;
  SprintNames:=ExportSprintNames(Board);
  ReleaseNames:=ExportTextReleaseNames(Board);
  PlanningLines:=TStringList.Create;
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  People:=TStringList.Create; UserNames:=TStringList.Create;
  try
    People.CaseSensitive:=True; UserNames.CaseSensitive:=True;
    if IncludePeople then IndexNames(UserNames,Board.Arrays['users'],'username');
    Width:=0;
    Lines.LineBreak:=#10; ListNames.CaseSensitive:=True; Labels.CaseSensitive:=True;
    IndexNames(ListNames,Board.Arrays['lists'],'title');
    IndexNames(Labels,Board.Get('labels',TJSONArray(nil)),'name');
    Definitions:=Board.Arrays['customFields'];
    BoardTitle:=Board.Get('title',''); if BoardTitle='' then BoardTitle:='WeKan board';
    Cards:=Board.Arrays['cards']; Items:=Board.Arrays['checklistItems'];
    SetLength(Rows,Cards.Count); Count:=0;
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if Card.Get('archived',False) then Continue;
      Rows[Count]:=Card; Inc(Count);
      Ids.Add(Card.Get('_id',''),IntToStr(Count));
    end;
    Row(['Date: '+FormatDateTime('yyyy-mm-dd',LocalTimeToUniversal(Now))+'+0000']);
    Row(['Version: 7.2']); Row(['Status: '+#10+'0 Normal'+#10+'1 Completed'+#10+'2 Archived']);
    if IncludePeople then
    begin
      Width:=1;
      for I:=0 to Count-1 do
      begin
        Card:=Rows[I];
        CollectExportPeople(Card,UserNames,People,IncludePeople);
        Width:=Max(Width,People.Count);
      end;
    end;
    Row(['Folder Name','List Name','Title','Kind','Tags','Content','Is Check list','Start Date','Due Date','Reminder',
      'Repeat','Priority','Status','Created Time','Completed Time','Order','Timezone','Is All Day','Is Floating',
      'Column Name','Column Order','View Mode','taskId','parentId','projectKind'],True);
    for I:=0 to Count-1 do
    begin
      Card:=Rows[I]; Id:=Card.Get('_id','');
      Title:=Trim(Card.Get('title','')); if Title='' then Title:='Untitled';
      ColumnOrder:=ListNames.IndexOfName(Card.Get('listId',''));
      ColumnTitle:=ListNames.Values[Card.Get('listId','')];
      if ColumnOrder<0 then ColumnOrder:=0;
      if ColumnTitle='' then ColumnTitle:='Tasks';
      Content:=Card.Get('description',''); Kind:='TEXT'; Check:='N';
      Priority:='0'; Folder:='';
      Fields:=ExportCardFields(Card,Definitions);
      try
        Folder:=Fields.Get('Folder','');
        case Fields.Get('Priority','') of
          'Low':Priority:='1';
          'Medium':Priority:='3';
          'High':Priority:='5';
        end;
        for J:=0 to Fields.Count-1 do
        begin
          Name:=Fields.Names[J];
          if (Name='Folder') or ((Name='Priority') and (Priority<>'0')) then Continue;
          if Content<>'' then Content:=Content+#10;
          Content:=Content+Name+': '+Fields.Items[J].AsString;
        end;
      finally Fields.Free; end;
      PlanningLines.Clear;
      AddTextPlanning(PlanningLines,Card,SprintNames,ReleaseNames,ReleaseIds,'');
      for PlanningLine in PlanningLines do
      begin
        if Content<>'' then Content:=Content+#10;
        Content:=Content+PlanningLine;
      end;
      for J:=0 to Items.Count-1 do
      begin
        Entry:=Items.Objects[J];
        if Entry.Get('cardId','')<>Id then Continue;
        if Content<>'' then Content:=Content+#10;
        Content:=Content+IfThen(Entry.Get('isFinished',False),'▪','▫')+Entry.Get('title','');
        Kind:='CHECKLIST'; Check:='Y';
      end;
      StartAt:=Stamp('startAt'); DueAt:=Stamp('dueAt'); Completed:=Stamp('endAt');
      AllDay:='';
      if (StartAt<>'') or (DueAt<>'') then AllDay:=IfThen(
        ((StartAt='') or (Copy(StartAt,12,8)='00:00:00')) and ((DueAt='') or (Copy(DueAt,12,8)='00:00:00')),'true','false');
      State:=IfThen(Completed='','0','1'); Tags:='';
      Values:=Card.Find('labelIds');
      if Values is TJSONArray then for J:=0 to Values.Count-1 do
      begin
        Tag:=Trim(StringReplace(Labels.Values[Values.Items[J].AsString],',',' ',[rfReplaceAll]));
        if Tag='' then Continue;
        if Tag='won''t do' then State:='-1'
        else
        begin
          if Tags<>'' then Tags:=Tags+', ';
          Tags:=Tags+Tag;
        end;
      end;
      RepeatRule:='';
      if Completed='' then
        case Card.Get('recurrenceInterval','') of
          'daily':RepeatRule:='RRULE:FREQ=DAILY;INTERVAL=1';
          'weekly':RepeatRule:='RRULE:FREQ=WEEKLY;INTERVAL=1';
          'monthly':RepeatRule:='RRULE:FREQ=MONTHLY;INTERVAL=1';
        end;
      CollectExportPeople(Card,UserNames,People,IncludePeople);
      Row([Folder,BoardTitle,Title,Kind,Tags,Content,Check,StartAt,DueAt,'',RepeatRule,Priority,State,Stamp('createdAt'),
        Completed,IntToStr(Int64(I)*1099511627776),'UTC',AllDay,'false',ColumnTitle,IntToStr(ColumnOrder),'kanban',
        Ids.Get(Id,''),Ids.Get(Card.Get('parentId',''),''),'TASK']);
    end;
    Result:=Lines.Text;
  finally People.Free; UserNames.Free; ReleaseIds.Free; PlanningLines.Free; ReleaseNames.Free; SprintNames.Free; Ids.Free; Labels.Free; ListNames.Free; Lines.Free; end;
end;

function ExportCardFields(Card:TJSONObject; Definitions:TJSONArray; CheckboxText:TExportCheckboxText; PreserveTypes:Boolean):TJSONObject;
var K,N,L:Integer; Source,Raw:TJSONData; Row,Definition,Settings:TJSONObject;
  Choices:TJSONArray; Field,Text:string;
begin
  Result:=TJSONObject.Create;
  Source:=Card.Find('customFields');
  if not (Source is TJSONArray) then Exit;
  for K:=0 to Source.Count-1 do
  begin
    Row:=TJSONArray(Source).Objects[K];
    Raw:=Row.Find('value');
    if (Raw=nil) or (Raw.JSONType in [jtNull,jtObject]) then Continue;
    for N:=0 to Definitions.Count-1 do
    begin
      Definition:=Definitions.Objects[N];
      if Definition.Get('_id','')<>Row.Get('_id','') then Continue;
      Field:=Definition.Get('name','');
      if (Field='') or (Result.Find(Field)<>nil) then Break;
      Settings:=Definition.Get('settings',TJSONObject(nil));
      Choices:=nil;
      if Settings<>nil then Choices:=Settings.Get('dropdownItems',TJSONArray(nil));
      if Raw is TJSONArray then
      begin
        if Definition.Get('type','')<>'dropdownMultiSelect' then Break;
        Text:='';
        for L:=0 to Raw.Count-1 do
        begin
          if L>0 then Text:=Text+', ';
          Text:=Text+ExportFieldValue(Raw.Items[L],Choices);
        end;
      end
      else if (CheckboxText=ectYesNo) and (Raw.JSONType=jtBoolean) then Text:=IfThen(Raw.AsBoolean,'Yes','No')
      else if (CheckboxText=ectUppercase) and (Raw.JSONType=jtBoolean) then Text:=UpperCase(Raw.AsJSON)
      else Text:=ExportFieldValue(Raw,Choices);
      if PreserveTypes and (Raw.JSONType in [jtNumber,jtBoolean]) then
        Result.Add(Field,Raw.Clone)
      else Result.Add(Field,Text);
      Break;
    end;
  end;
end;

function MicrosoftListsBoard(Board:TJSONObject):string;
const ReservedNames='status,progress,stage,state,bucket,board column,title,name,item,task,description,notes,details,comments,'+
  'assigned to,owner,assignee,assigned,created by,start date,start,due date,date due,end date,target date,due,created,'+
  'completed date,date completed,completed on,tags,category,categories,labels,id';
var PlanningLines,ReleaseIds:TStringList; PlanningLine:string;
  Lines,ListNames,Labels,Users,Columns,Sources,Reserved,People,Tags:TStringList;
  Cards,Definitions:TJSONArray; Card,Fields,SprintNames,ReleaseNames:TJSONObject; Values:TJSONData;
  CleanHeader:TRegExpr; I,J:Integer; Name,Key,Text:string; Cells:TStringArray;
  function Day(const Field:string):string;
  var At:TDateTime;
  begin
    if TryISO8601ToDate(Card.Get(Field,''),At,True) then Result:=FormatDateTime('yyyy-mm-dd',At)
    else Result:='';
  end;
  function Joined(Items:TStringList):string;
  var Value:string;
  begin
    Result:='';
    for Value in Items do
    begin
      if Result<>'' then Result:=Result+'; ';
      Result:=Result+Value;
    end;
  end;
begin
  Lines:=TStringList.Create; ListNames:=TStringList.Create; Labels:=TStringList.Create; Users:=TStringList.Create;
  Columns:=TStringList.Create; Sources:=TStringList.Create; Reserved:=TStringList.Create;
  People:=TStringList.Create; Tags:=TStringList.Create;
  CleanHeader:=TRegExpr.Create('[~"#%&*:<>?/\\{|}\s]+');
  SprintNames:=ExportSprintNames(Board);
  ReleaseNames:=ExportTextReleaseNames(Board);
  PlanningLines:=TStringList.Create;
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  try
    Lines.LineBreak:=#13#10;
    ListNames.CaseSensitive:=True; Labels.CaseSensitive:=True; Users.CaseSensitive:=True;
    People.CaseSensitive:=True; Columns.CaseSensitive:=True;
    Reserved.StrictDelimiter:=True; Reserved.Delimiter:=','; Reserved.DelimitedText:=ReservedNames;
    IndexNames(ListNames,Board.Arrays['lists'],'title');
    IndexNames(Labels,Board.Get('labels',TJSONArray(nil)),'name');
    IndexNames(Users,Board.Arrays['users'],'username');
    Cards:=Board.Arrays['cards']; Definitions:=Board.Arrays['customFields'];
    for Key in ['Title','Status','Assigned to','Start date','Due date','Tags','Description'] do Columns.Add(Key);
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I]; if Card.Get('archived',False) then Continue;
      Fields:=ExportCardFields(Card,Definitions);
      try
        for J:=0 to Fields.Count-1 do
        begin
          Name:=Trim(CleanHeader.Replace(Fields.Names[J],' ',False));
          if (Name='') or (Reserved.IndexOf(Name)>=0) or (Columns.IndexOf(Name)>=0) then Continue;
          Columns.Add(Name); Sources.Add(Fields.Names[J]);
        end;
      finally Fields.Free; end;
    end;
    SetLength(Cells,Columns.Count);
    for I:=0 to Columns.Count-1 do Cells[I]:=Columns[I];
    AddCsvRow(Lines,Cells,Columns.Count);
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I]; if Card.Get('archived',False) then Continue;
      Name:=Trim(Card.Get('title','')); if Name='' then Name:='Untitled';
      People.Clear; Tags.Clear;
      for Key in ['assignees','members'] do
      begin
        Values:=Card.Find(Key);
        if Values is TJSONArray then for J:=0 to Values.Count-1 do
        begin
          Text:=Trim(Users.Values[Values.Items[J].AsString]);
          if (Text<>'') and (People.IndexOf(Text)<0) then People.Add(Text);
        end;
      end;
      Values:=Card.Find('labelIds');
      if Values is TJSONArray then for J:=0 to Values.Count-1 do
      begin
        Text:=Trim(StringReplace(Labels.Values[Values.Items[J].AsString],';',' ',[rfReplaceAll]));
        if Text<>'' then Tags.Add(Text);
      end;
      Cells[0]:=Name; Cells[1]:=Trim(ListNames.Values[Card.Get('listId','')]); Cells[2]:=Joined(People);
      Cells[3]:=Day('startAt'); Cells[4]:=Day('dueAt'); Cells[5]:=Joined(Tags); Cells[6]:=Card.Get('description','');
      PlanningLines.Clear;
      AddTextPlanning(PlanningLines,Card,SprintNames,ReleaseNames,ReleaseIds,'');
      for PlanningLine in PlanningLines do
      begin
        if Cells[6]<>'' then Cells[6]:=Cells[6]+#10;
        Cells[6]:=Cells[6]+PlanningLine;
      end;
      Fields:=ExportCardFields(Card,Definitions,ectUppercase);
      try
        for J:=0 to Sources.Count-1 do Cells[J+7]:=Fields.Get(Sources[J],'');
        AddCsvRow(Lines,Cells,Columns.Count);
      finally Fields.Free; end;
    end;
    Result:=#$EF#$BB#$BF+Lines.Text;
  finally ReleaseIds.Free; PlanningLines.Free; ReleaseNames.Free; SprintNames.Free;
    CleanHeader.Free; Tags.Free; People.Free; Reserved.Free; Sources.Free; Columns.Free;
    Users.Free; Labels.Free; ListNames.Free; Lines.Free;
  end;
end;

function AzureDevOpsBoard(Board:TJSONObject):string;
const ExtraFields:array[0..10] of string=('Priority','Story Points','Effort','Severity','Area Path',
  'Iteration Path','Original Estimate','Remaining Work','Value Area','Risk','Business Value');
  Types:array[0..12] of string=('Epic','Feature','User Story','Product Backlog Item','Requirement','Bug',
    'Task','Issue','Impediment','Test Case','Change Request','Review','Risk');
  States:array[0..11] of string=('New','Active','Resolved','Closed','Removed','To Do','Doing','Done',
    'In Progress','Approved','Committed','Proposed');
var Lines,ListNames,LabelNames,Users,Tags,Columns,PlanningLines,ReleaseIds:TStringList;
  Cards,Definitions,Checks,Items:TJSONArray;
  Card,Fields,SprintNames,ReleaseNames:TJSONObject; Values:TJSONData; Cells:TStringArray;
  I,J:Integer; Key,Kind,State,ListName,Owner,Title,Tag,Description,JoinedTags,PlanningLine:string;

  function Match(const Value:string; const Choices:array of string):string;
  var Choice:string;
  begin
    for Choice in Choices do if SameText(Trim(Value),Choice) then Exit(Choice);
    Result:='';
  end;

  procedure AddTag(const Value:string);
  var Clean:string;
  begin
    Clean:=Trim(StringReplace(StringReplace(Value,',',' ',[rfReplaceAll]),';',' ',[rfReplaceAll]));
    while Pos('  ',Clean)>0 do Clean:=StringReplace(Clean,'  ',' ',[rfReplaceAll]);
    if (Clean<>'') and (Tags.IndexOf(Clean)<0) then Tags.Add(Clean);
  end;

  function CardHtml(const Text,CardId:string):string;
  var A,B:Integer; Check,Item:TJSONObject; CheckId,Name,Children:string;
      ListNames,ListHtml:TStringList; Normalized:string; Breaks:TRegExpr;
  begin
    Normalized:=Trim(StringReplace(StringReplace(Text,#13#10,#10,[rfReplaceAll]),#13,#10,[rfReplaceAll]));
    if Normalized='' then Exit('');
    Breaks:=TRegExpr.Create(#10+'\s*'+#10);
    ListNames:=TStringList.Create;
    ListHtml:=TStringList.Create;
    try
      Result:='<p>'+Breaks.Replace(XmlText(Normalized),'</p><p>',False)+'</p>';
      Result:=StringReplace(Result,#10,'<br>',[rfReplaceAll]);
      for A:=0 to Checks.Count-1 do
      begin
        Check:=Checks.Objects[A];
        if Check.Get('cardId','')<>CardId then Continue;
        CheckId:=Check.Get('_id','');
        Children:='';
        for B:=0 to Items.Count-1 do
        begin
          Item:=Items.Objects[B];
          if Item.Get('checklistId','')<>CheckId then Continue;
          Children:=Children+'<li data-checked="'+IfThen(Item.Get('isFinished',False),'true','false')+
            '" data-type="taskItem"><p>'+XmlText(Trim(Item.Get('title','')))+'</p></li>';
        end;
        if Children='' then Continue;
        ListNames.Add(Trim(Check.Get('title','')));
        ListHtml.Add(Children);
      end;
      for A:=0 to ListNames.Count-1 do
      begin
        Name:=ListNames[A];
        if (Name<>'') and ((ListNames.Count>1) or (Name<>'Checklist')) then Result:=Result+'<h3>'+XmlText(Name)+'</h3>';
        Result:=Result+'<ul data-type="taskList">'+ListHtml[A]+'</ul>';
      end;
    finally
      ListHtml.Free;
      ListNames.Free;
      Breaks.Free;
    end;
  end;

begin
  Lines:=TStringList.Create; ListNames:=TStringList.Create; LabelNames:=TStringList.Create;
  Users:=TStringList.Create; Tags:=TStringList.Create; Columns:=TStringList.Create;
  SprintNames:=ExportSprintNames(Board);
  ReleaseNames:=ExportTextReleaseNames(Board);
  PlanningLines:=TStringList.Create;
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  try
    Lines.LineBreak:=#13#10; ListNames.CaseSensitive:=True; LabelNames.CaseSensitive:=True;
    Users.CaseSensitive:=True; Tags.CaseSensitive:=True;
    IndexNames(ListNames,Board.Arrays['lists'],'title');
    IndexNames(LabelNames,Board.Get('labels',TJSONArray(nil)),'name');
    IndexNames(Users,Board.Arrays['users'],'username');
    Cards:=Board.Arrays['cards']; Definitions:=Board.Arrays['customFields'];
    Checks:=Board.Arrays['checklists']; Items:=Board.Arrays['checklistItems'];
    for Key in ['ID','Work Item Type','Title','Assigned To','State','Tags','Description'] do Columns.Add(Key);
    for Key in ExtraFields do
      for I:=0 to Cards.Count-1 do
      begin
        Card:=Cards.Objects[I];
        if Card.Get('archived',False) then Continue;
        Fields:=ExportCardFields(Card,Definitions);
        try
          if Fields.Get(Key,'')<>'' then begin Columns.Add(Key); Break; end;
        finally Fields.Free; end;
      end;
    SetLength(Cells,Columns.Count);
    for I:=0 to Columns.Count-1 do Cells[I]:=Columns[I];
    AddCsvRow(Lines,Cells,Columns.Count);
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if Card.Get('archived',False) then Continue;
      Values:=Card.Find('labelIds');
      Kind:='';
      if Values is TJSONArray then for J:=0 to Values.Count-1 do
      begin
        Kind:=Match(LabelNames.Values[Values.Items[J].AsString],Types);
        if Kind<>'' then Break;
      end;
      if Kind='' then Kind:='Task';
      ListName:=ListNames.Values[Card.Get('listId','')];
      State:=Match(ListName,States);
      Tags.Clear;
      if Values is TJSONArray then for J:=0 to Values.Count-1 do
      begin
        Tag:=LabelNames.Values[Values.Items[J].AsString];
        if not SameText(Trim(Tag),Kind) then AddTag(Tag);
      end;
      if State='' then AddTag(ListName);
      JoinedTags:='';
      for Tag in Tags do
      begin
        if JoinedTags<>'' then JoinedTags:=JoinedTags+'; ';
        JoinedTags:=JoinedTags+Tag;
      end;
      Owner:='';
      for Key in ['assignees','members'] do
      begin
        Values:=Card.Find(Key);
        if Values is TJSONArray then for J:=0 to Values.Count-1 do
        begin
          Owner:=Trim(Users.Values[Values.Items[J].AsString]);
          if Owner<>'' then Break;
        end;
        if Owner<>'' then Break;
      end;
      Title:=Trim(Card.Get('title','')); if Title='' then Title:='Untitled';
      Description:=Card.Get('description','');
      PlanningLines.Clear;
      AddTextPlanning(PlanningLines,Card,SprintNames,ReleaseNames,ReleaseIds,'');
      for PlanningLine in PlanningLines do
      begin
        if Description<>'' then Description:=Description+#10;
        Description:=Description+PlanningLine;
      end;
      Description:=CardHtml(Description,Card.Get('_id',''));
      Cells[0]:=''; Cells[1]:=Kind; Cells[2]:=Title; Cells[3]:=Owner;
      Cells[4]:=State; Cells[5]:=JoinedTags; Cells[6]:=Description;
      Fields:=ExportCardFields(Card,Definitions);
      try
        for J:=7 to High(Cells) do Cells[J]:=Fields.Get(Columns[J],'');
        AddCsvRow(Lines,Cells,Columns.Count);
      finally Fields.Free; end;
    end;
    Result:=#$EF#$BB#$BF+Lines.Text;
  finally ReleaseIds.Free; PlanningLines.Free; ReleaseNames.Free; SprintNames.Free; Columns.Free; Tags.Free; Users.Free; LabelNames.Free; ListNames.Free; Lines.Free; end;
end;

function ClickUpBoard(Board:TJSONObject):string;
const Headers:array[0..31] of string=('Task ID','Task Link','Task Type','Task Custom ID','Task Name','Task Content','Status',
  'Date created','Date created Text','Due date','Due date Text','Start date','Start date Text','Parent ID','Subtask IDs',
  'Attachments','Assignees','Tags','Priority','List Name','Folder Name/Path','Space Name','Time Estimated',
  'Time Estimated Text','Checklists','Comments','Assigned Comments','Time Spent','Time Spent Text','Rolled Up Time',
  'Rolled Up Time Text','Checklist');
var Lines,ListNames,LaneNames,UserNames,LabelNames,Columns,Reserved,Tokens,PlanningLines,ReleaseIds:TStringList;
  Cards,Items,Definitions:TJSONArray; Card,Entry,Fields,Ids,Children,SprintNames,ReleaseNames:TJSONObject; Values,Value:TJSONData;
  Rows:array of TJSONObject; Cells:TStringArray; Decimal:TFormatSettings;
  I,J,Count:Integer; Key,Name,Title,PlanningLine:string;

  procedure WriteDate(const Key:string; Column:Integer);
  var At:TDateTime;
  begin
    if not TryISO8601ToDate(Card.Get(Key,''),At,True) then Exit;
    Cells[Column]:=IntToStr(DateTimeToUnix(At,True)*1000+MilliSecondOf(At));
    Cells[Column+1]:=FormatDateTime('yyyy-mm-dd"T"hh":"nn":"ss.zzz"Z"',At);
  end;

  function Milliseconds(const Value:string):string;
  var Hours:Double;
  begin
    if TryStrToFloat(Value,Hours,Decimal) and (Hours>0) and (Hours<=9007199254740991/3600000) then
      Result:=IntToStr(Trunc(Hours*3600000+0.5))
    else Result:='';
  end;

  function Joined(Target:TStrings):string;
  var K:Integer;
  begin
    Result:='';
    for K:=0 to Target.Count-1 do
    begin
      if K>0 then Result:=Result+',';
      Result:=Result+Target[K];
    end;
  end;

  function Bracket(Target:TStrings):string;
  begin
    if Target.Count=0 then Exit('');
    Result:='['+Joined(Target)+']';
  end;

  procedure AddToken(const Raw:string);
  var Text:string;
  begin
    Text:=Trim(StringReplace(StringReplace(StringReplace(Raw,',',' ',[rfReplaceAll]),'[',' ',[rfReplaceAll]),']',' ',[rfReplaceAll]));
    if Text<>'' then Tokens.Add(Text);
  end;


begin
  Lines:=TStringList.Create; ListNames:=TStringList.Create; LaneNames:=TStringList.Create;
  UserNames:=TStringList.Create; LabelNames:=TStringList.Create;
  Columns:=TStringList.Create; Reserved:=TStringList.Create; Tokens:=TStringList.Create;
  Ids:=TJSONObject.Create; Children:=TJSONObject.Create;
  SprintNames:=ExportSprintNames(Board);
  ReleaseNames:=ExportTextReleaseNames(Board);
  PlanningLines:=TStringList.Create;
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  try
    Lines.LineBreak:=#13#10;
    ListNames.CaseSensitive:=True; LaneNames.CaseSensitive:=True; UserNames.CaseSensitive:=True;
    LabelNames.CaseSensitive:=True; Columns.CaseSensitive:=True;
    IndexNames(ListNames,Board.Arrays['lists'],'title'); IndexNames(LaneNames,Board.Arrays['swimlanes'],'title');
    IndexNames(UserNames,Board.Arrays['users'],'username'); IndexNames(LabelNames,Board.Get('labels',TJSONArray(nil)),'name');
    Definitions:=Board.Arrays['customFields'];
    for Name in Headers do begin Columns.Add(Name); Reserved.Add(Name); end;
    for Name in ['Custom ID','Folder','Time Estimate (hours)'] do Reserved.Add(Name);
    Decimal:=DefaultFormatSettings; Decimal.DecimalSeparator:='.';
    Cards:=Board.Arrays['cards']; Items:=Board.Arrays['checklistItems'];
    SetLength(Rows,Cards.Count); Count:=0;
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if Card.Get('archived',False) then Continue;
      Rows[Count]:=Card; Inc(Count); Ids.Add(Card.Get('_id',''),True);
      Fields:=ExportCardFields(Card,Definitions);
      try
        for J:=0 to Fields.Count-1 do
        begin
          Name:=Fields.Names[J];
          if (Reserved.IndexOf(Name)<0) and (Columns.IndexOf(Name)<0) then Columns.Add(Name);
        end;
      finally Fields.Free; end;
    end;
    for I:=0 to Count-1 do
    begin
      Card:=Rows[I]; Key:=Card.Get('parentId','');
      if Ids.Find(Key)=nil then Continue;
      Values:=Children.Find(Key);
      if Values=nil then begin Values:=TJSONArray.Create; Children.Add(Key,Values); end;
      TJSONArray(Values).Add(Card.Get('_id',''));
    end;
    SetLength(Cells,Columns.Count);
    for I:=0 to Columns.Count-1 do Cells[I]:=Columns[I];
    AddCsvRow(Lines,Cells,Columns.Count);
    for I:=0 to Count-1 do
    begin
      Card:=Rows[I]; Fields:=ExportCardFields(Card,Definitions);
      try
        for J:=0 to High(Cells) do Cells[J]:='';
        Cells[0]:=Card.Get('_id',''); Cells[2]:=Fields.Get('Task Type','Task'); Cells[3]:=Fields.Get('Custom ID','');
        Title:=Trim(Card.Get('title','')); if Title='' then Title:='Untitled';
        Cells[4]:=Title; Cells[5]:=Card.Get('description','');
        PlanningLines.Clear;
        AddTextPlanning(PlanningLines,Card,SprintNames,ReleaseNames,ReleaseIds,'');
        for PlanningLine in PlanningLines do
        begin
          if Cells[5]<>'' then Cells[5]:=Cells[5]+#10;
          Cells[5]:=Cells[5]+PlanningLine;
        end;
        Cells[6]:=ListNames.Values[Card.Get('listId','')];
        if Cells[6]='' then Cells[6]:='No status';
        WriteDate('createdAt',7); WriteDate('dueAt',9); WriteDate('startAt',11);
        Key:=Card.Get('parentId',''); if Ids.Find(Key)<>nil then Cells[13]:=Key;
        Tokens.Clear; Values:=Children.Find(Cells[0]);
        if Values is TJSONArray then for J:=0 to Values.Count-1 do AddToken(Values.Items[J].AsString);
        Cells[14]:=Bracket(Tokens); Cells[15]:='[]';
        Tokens.Clear;
        for Key in ['assignees','members'] do
        begin
          Values:=Card.Find(Key);
          if Values is TJSONArray then for J:=0 to Values.Count-1 do AddToken(UserNames.Values[Values.Items[J].AsString]);
        end;
        Cells[16]:=Bracket(Tokens); Tokens.Clear;
        Values:=Card.Find('labelIds');
        if Values is TJSONArray then for J:=0 to Values.Count-1 do AddToken(LabelNames.Values[Values.Items[J].AsString]);
        Cells[17]:=Bracket(Tokens);
        Name:=LowerCase(Fields.Get('Priority',''));
        case Name of
          '1':Cells[18]:='urgent';
          '2':Cells[18]:='high';
          '3':Cells[18]:='normal';
          '4':Cells[18]:='low';
          'urgent','high','normal','low':Cells[18]:=Name;
        end;
        Cells[19]:=LaneNames.Values[Card.Get('swimlaneId','')]; if Cells[19]='Default' then Cells[19]:='';
        Cells[20]:=Fields.Get('Folder',''); Cells[21]:=Board.Get('title','');
        Cells[22]:=Milliseconds(Fields.Get('Time Estimate (hours)',''));
        Value:=Card.Find('spentTime'); if (Value<>nil) and (Value.JSONType=jtNumber) then Cells[27]:=Milliseconds(Value.AsString);
        Tokens.Clear;
        for J:=0 to Items.Count-1 do
        begin
          Entry:=Items.Objects[J];
          if Entry.Get('cardId','')=Cells[0] then Tokens.Add(StringReplace(Entry.Get('title',''),',',' ',[rfReplaceAll]));
        end;
        Cells[31]:=Joined(Tokens);
        for J:=Length(Headers) to Columns.Count-1 do Cells[J]:=Fields.Get(Columns[J],'');
        AddCsvRow(Lines,Cells,Columns.Count);
      finally Fields.Free; end;
    end;
    Result:=Lines.Text;
  finally ReleaseIds.Free; PlanningLines.Free; ReleaseNames.Free; SprintNames.Free; Children.Free; Ids.Free; Tokens.Free; Reserved.Free; Columns.Free;
    LabelNames.Free; UserNames.Free; LaneNames.Free; ListNames.Free; Lines.Free;
  end;
end;

function RedmineBoard(Board:TJSONObject):string;
const Headers:array[0..23] of string=('Unique ID','Project','Tracker','Status','Priority','Subject',
  'Description','Author','Assignee','Category','Target version','Start date','Due date','Estimated time',
  '% Done','Spent time','Created','Closed','Parent task','Related to','Blocks','Blocked by','Is duplicate of','Has duplicate');
var Lines,ListNames,LaneNames,UserNames,LabelNames,Columns,Reserved,PlanningLines,ReleaseIds:TStringList;
  Cards,Definitions:TJSONArray; Card,Entry,Fields,Ids,SprintNames,ReleaseNames:TJSONObject; Values,Value:TJSONData;
  Rows:array of TJSONObject; Cells:TStringArray; Decimal:TFormatSettings;
  I,J,Count,Column:Integer; Key,Name,Text,Creator,Owner,Team,Tracker,Title,Status,PlanningLine:string;

  function DateText(const PropertyName,Mask:string):string;
  var At:TDateTime;
  begin
    if not TryISO8601ToDate(Card.Get(PropertyName,''),At,True) then Exit('');
    Result:=FormatDateTime(Mask,At);
  end;

  function NumericText(const Raw:string; Whole:Boolean=False):string;
  var Number:Double;
  begin
    if not TryStrToFloat(Raw,Number,Decimal) or IsNan(Number) or IsInfinite(Number) then Exit('');
    if Whole then Result:=FormatFloat('0',Floor(Number+0.5),Decimal)
    else Result:=FormatFloat('0.00',Number,Decimal);
  end;


begin
  Lines:=TStringList.Create; ListNames:=TStringList.Create; LaneNames:=TStringList.Create;
  UserNames:=TStringList.Create; LabelNames:=TStringList.Create;
  Columns:=TStringList.Create; Reserved:=TStringList.Create; Ids:=TJSONObject.Create;
  SprintNames:=ExportSprintNames(Board);
  ReleaseNames:=ExportTextReleaseNames(Board);
  PlanningLines:=TStringList.Create;
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  try
    Lines.LineBreak:=#13#10; ListNames.CaseSensitive:=True; LaneNames.CaseSensitive:=True;
    UserNames.CaseSensitive:=True; LabelNames.CaseSensitive:=True;
    Columns.CaseSensitive:=True;
    IndexNames(ListNames,Board.Arrays['lists'],'title'); IndexNames(LaneNames,Board.Arrays['swimlanes'],'title');
    IndexNames(UserNames,Board.Arrays['users'],'username'); IndexNames(LabelNames,Board.Get('labels',TJSONArray(nil)),'name');
    Definitions:=Board.Arrays['customFields'];
    for Name in Headers do begin Columns.Add(Name); Reserved.Add(Name); end;
    for Name in ['#','ID','Related issues','Parent ID','Updated','Done ratio','Created on','Closed on'] do Reserved.Add(Name);
    Decimal:=DefaultFormatSettings; Decimal.DecimalSeparator:='.';
    Cards:=Board.Arrays['cards']; SetLength(Rows,Cards.Count); Count:=0;
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if Card.Get('archived',False) then Continue;
      Rows[Count]:=Card; Inc(Count); Ids.Add(Card.Get('_id',''),True);
      Fields:=ExportCardFields(Card,Definitions);
      try
        for J:=0 to Fields.Count-1 do
        begin
          Name:=Fields.Names[J];
          if (Reserved.IndexOf(Name)<0) and (Columns.IndexOf(Name)<0) then Columns.Add(Name);
        end;
      finally Fields.Free; end;
    end;
    SetLength(Cells,Columns.Count);
    for I:=0 to Columns.Count-1 do Cells[I]:=Columns[I];
    AddCsvRow(Lines,Cells,Columns.Count);
    for I:=0 to Count-1 do
    begin
      Card:=Rows[I];
      Team:=LaneNames.Values[Card.Get('swimlaneId','')]; if Team='Default' then Team:='';
      Status:=ListNames.Values[Card.Get('listId','')]; if Status='' then Status:='New';
      Title:=Trim(Card.Get('title','')); if Title='' then Title:='Untitled';
      Creator:=Card.Get('requestedBy',''); if Creator='' then Creator:=UserNames.Values[Card.Get('userId','')];
      Tracker:=''; Values:=Card.Find('labelIds');
      if (Values is TJSONArray) and (Values.Count>0) then Tracker:=LabelNames.Values[Values.Items[0].AsString];
      Owner:='';
      for Key in ['assignees','members'] do
      begin
        Values:=Card.Find(Key);
        if Values is TJSONArray then for J:=0 to Values.Count-1 do
        begin
          Owner:=UserNames.Values[Values.Items[J].AsString];
          if Owner<>'' then Break;
        end;
        if Owner<>'' then Break;
      end;
      Fields:=ExportCardFields(Card,Definitions);
      try
        for J:=0 to High(Cells) do Cells[J]:='';
        Cells[0]:=Card.Get('_id',''); Cells[1]:=Team; Cells[2]:=Tracker; Cells[3]:=Status;
        Cells[4]:=Fields.Get('Priority',''); Cells[5]:=Title; Cells[6]:=Card.Get('description','');
        PlanningLines.Clear;
        AddTextPlanning(PlanningLines,Card,SprintNames,ReleaseNames,ReleaseIds,'');
        for PlanningLine in PlanningLines do
        begin
          if Cells[6]<>'' then Cells[6]:=Cells[6]+#10;
          Cells[6]:=Cells[6]+PlanningLine;
        end;
        Cells[7]:=Creator; Cells[8]:=Owner; Cells[9]:=Fields.Get('Category',''); Cells[10]:=Fields.Get('Target version','');
        Cells[11]:=DateText('startAt','yyyy-mm-dd'); Cells[12]:=DateText('dueAt','yyyy-mm-dd');
        Cells[13]:=NumericText(Fields.Get('Estimated time','')); Cells[14]:=NumericText(Fields.Get('% Done',''),True);
        Value:=Card.Find('spentTime');
        if (Value<>nil) and (Value.JSONType=jtNumber) and (Value.AsFloat>0) then Cells[15]:=NumericText(Value.AsString);
        Cells[16]:=DateText('createdAt','yyyy-mm-dd hh":"nn'); Cells[17]:=DateText('endAt','yyyy-mm-dd hh":"nn');
        Key:=Card.Get('parentId',''); if Ids.Find(Key)<>nil then Cells[18]:=Key;
        Values:=Card.Find('cardDependencies');
        if Values is TJSONArray then for J:=0 to Values.Count-1 do
        begin
          Entry:=TJSONArray(Values).Objects[J]; Key:=Entry.Get('cardId','');
          if Ids.Find(Key)=nil then Continue;
          case Entry.Get('type','') of
            'blocks':Column:=20;
            'is-blocked-by':Column:=21;
            'duplicates':Column:=22;
            'is-duplicated-by':Column:=23;
            else Column:=19;
          end;
          Text:=Cells[Column]; if Text<>'' then Text:=Text+', ';
          Cells[Column]:=Text+Key;
        end;
        for J:=Length(Headers) to Columns.Count-1 do Cells[J]:=Fields.Get(Columns[J],'');
        AddCsvRow(Lines,Cells,Columns.Count);
      finally Fields.Free; end;
    end;
    Result:=#$EF#$BB#$BF+Lines.Text;
  finally ReleaseIds.Free; PlanningLines.Free; ReleaseNames.Free; SprintNames.Free; Ids.Free; Reserved.Free; Columns.Free; LabelNames.Free; UserNames.Free;
    LaneNames.Free; ListNames.Free; Lines.Free;
  end;
end;

function PivotalBoard(Board:TJSONObject):string;
const Months:array[1..12] of string=('Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec');
var ReleaseNames:TJSONObject; Assigned:TStringList; MaxReleases:Integer;
  Lines,ListNames,UserNames,LabelNames,Owners,Notes,Steps:TStringList;
  Cards,Comments,Items,Definitions,Sprints:TJSONArray; Card,Entry,Fields,IterationNumbers,ReservedIterations,IterationLabels:TJSONObject; Values:TJSONData;
  Rows,Iterations:array of TJSONObject; Cells:TStringArray;
  I,J,Count,MaxOwners,MaxNotes,MaxSteps,Width,Offset,OwnerOffset,Iteration,IterationCount:Integer;
  Id,Title,State,Kind,Labels,Name,Key,Creator,Priority,Points,Accepted,Deadline,StartDay,EndDay:string;
  HasIterations:Boolean; PriorityPattern,Commas:TRegExpr; Decimal:TFormatSettings; Number:Double;

  IterationNumber,NextIteration:Int64; IterationLabel:string;

  function DateText(const Value:string):string;
  var At:TDateTime; Year,Month,Day:Word;
  begin
    if not TryISO8601ToDate(Value,At,True) then Exit('');
    DecodeDate(At,Year,Month,Day);
    Result:=Months[Month]+' '+IntToStr(Day)+', '+IntToStr(Year);
  end;

  procedure ReadDetails;
  var K:Integer; Field,Person,Text,When:string; Source:TJSONData; Row:TJSONObject;
  begin
    Owners.Clear; Notes.Clear; Steps.Clear;
    for Field in ['assignees','members'] do
    begin
      Source:=Card.Find(Field);
      if Source is TJSONArray then for K:=0 to Source.Count-1 do
      begin
        Person:=UserNames.Values[Source.Items[K].AsString];
        if (Owners.Count<5) and (Person<>'') and (Owners.IndexOf(Person)<0) then Owners.Add(Person);
      end;
    end;
    for K:=0 to Comments.Count-1 do
    begin
      Row:=Comments.Objects[K];
      Text:=Row.Get('text','');
      if (Row.Get('cardId','')<>Id) or (Trim(Text)='') then Continue;
      Person:=UserNames.Values[Row.Get('userId','')]; When:=DateText(Row.Get('createdAt',''));
      if (When<>'') and (Person<>'') then Text:=Text+' ('+Person+' - '+When+')';
      Notes.Add(Text);
    end;
    for K:=0 to Items.Count-1 do
    begin
      Row:=Items.Objects[K]; Text:=Trim(Row.Get('title',''));
      if (Row.Get('cardId','')<>Id) or (Text='') then Continue;
      Steps.Add(Text); Steps.Add(IfThen(Row.Get('isFinished',False),'completed','not completed'));
    end;
  end;

  procedure ReadReleases(Story:TJSONObject);
  var Plan:TJSONObject; Ids:TJSONArray; N:Integer;
    procedure AppendName(const ReleaseId:string);
    var Value:string;
    begin
      Value:=ReleaseNames.Get(ReleaseId,'');
      if (Value<>'') and (Assigned.IndexOf(Value)<0) then Assigned.Add(Value);
    end;
  begin
    Assigned.Clear;
    Plan:=Story.Get('scrum',TJSONObject(nil));
    if Plan=nil then Exit;
    AppendName(Plan.Get('releaseId',''));
    Ids:=Plan.Get('releaseIds',TJSONArray(nil));
    if Ids<>nil then for N:=0 to Ids.Count-1 do
      if Ids.Items[N] is TJSONString then AppendName(Ids.Strings[N]);
  end;

  function IterationIndex(Story:TJSONObject):Integer;
  var Planning:TJSONObject;
  begin
    Planning:=Story.Get('scrum',TJSONObject(nil));
    if Planning=nil then Exit(0);
    Result:=IterationNumbers.Get(Planning.Get('sprintId',''),0);
  end;

begin
  Lines:=TStringList.Create; ListNames:=TStringList.Create; UserNames:=TStringList.Create; LabelNames:=TStringList.Create;
  Owners:=TStringList.Create; Notes:=TStringList.Create; Steps:=TStringList.Create;
  PriorityPattern:=TRegExpr.Create('(?i)^p[0-3] - \S.*$');
  Commas:=TRegExpr.Create('\s*,\s*');
  IterationNumbers:=TJSONObject.Create;
  ReservedIterations:=TJSONObject.Create;
  IterationLabels:=TJSONObject.Create;
  ReleaseNames:=ExportTextReleaseNames(Board);
  Assigned:=TStringList.Create;
  Assigned.CaseSensitive:=True;
  MaxReleases:=0;
  try
    Lines.LineBreak:=#13#10;
    ListNames.CaseSensitive:=True; UserNames.CaseSensitive:=True; LabelNames.CaseSensitive:=True;
    Owners.CaseSensitive:=True;
    IndexNames(ListNames,Board.Arrays['lists'],'title');
    IndexNames(UserNames,Board.Arrays['users'],'username');
    IndexNames(LabelNames,Board.Get('labels',TJSONArray(nil)),'name');
    Definitions:=Board.Arrays['customFields'];
    Cards:=Board.Arrays['cards']; Comments:=Board.Arrays['comments']; Items:=Board.Arrays['checklistItems'];
    Decimal:=DefaultFormatSettings; Decimal.DecimalSeparator:='.';
    Sprints:=Board.Get('scrumSprints',TJSONArray(nil));
    if Sprints<>nil then
    begin
      SetLength(Iterations,Sprints.Count);
      IterationCount:=0;
      for I:=0 to Sprints.Count-1 do
      begin
        Entry:=Sprints.Objects[I];
        if Entry.Get('state','')='cancelled' then Continue;
        IterationLabel:=Entry.Get('pivotalIteration','');
        if TryStrToInt64(IterationLabel,IterationNumber) and (IterationNumber>0) and
          (IterationNumber<=9007199254740991) and (IntToStr(IterationNumber)=IterationLabel) and
          (ReservedIterations.Find(IterationLabel)=nil) then
        begin
          ReservedIterations.Add(IterationLabel,True);
          IterationLabels.Add(Entry.Get('_id',''),IterationLabel);
        end;
      end;
      NextIteration:=1;
      for I:=0 to Sprints.Count-1 do
      begin
        Entry:=Sprints.Objects[I];
        if Entry.Get('state','')='cancelled' then Continue;
        Iterations[IterationCount]:=Entry;
        Inc(IterationCount);
        Id:=Entry.Get('_id','');
        IterationNumbers.Add(Id,IterationCount);
        if IterationLabels.Find(Id)=nil then
        begin
          while ReservedIterations.Find(IntToStr(NextIteration))<>nil do Inc(NextIteration);
          IterationLabels.Add(Id,IntToStr(NextIteration));
          Inc(NextIteration);
        end;
      end;
    end;
    HasIterations:=False;
    SetLength(Rows,Cards.Count); Count:=0; MaxOwners:=1; MaxNotes:=0; MaxSteps:=0;
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if Card.Get('archived',False) then Continue;
      Rows[Count]:=Card; Inc(Count); Id:=Card.Get('_id','');
      ReadReleases(Card);
      if Assigned.Count>MaxReleases then MaxReleases:=Assigned.Count;
      HasIterations:=HasIterations or (IterationIndex(Card)>0);
      ReadDetails;
      if Owners.Count>MaxOwners then MaxOwners:=Owners.Count;
      if Notes.Count>MaxNotes then MaxNotes:=Notes.Count;
      if Steps.Count>MaxSteps then MaxSteps:=Steps.Count;
    end;
    OwnerOffset:=11+MaxReleases;
    if HasIterations then Inc(OwnerOffset,3);
    Width:=OwnerOffset+MaxOwners+MaxNotes+MaxSteps; SetLength(Cells,Width);
    Cells[0]:='Title'; Cells[1]:='Labels'; Cells[2]:='Type'; Cells[3]:='Estimate'; Cells[4]:='Priority';
    Cells[5]:='Current State'; Cells[6]:='Created at'; Cells[7]:='Accepted at'; Cells[8]:='Deadline';
    Cells[9]:='Requested By'; Cells[10]:='Description';
    if HasIterations then
    begin
      Cells[11]:='Iteration'; Cells[12]:='Iteration Start'; Cells[13]:='Iteration End';
    end;
    for I:=OwnerOffset-MaxReleases to OwnerOffset-1 do Cells[I]:='WeKan Release';
    for I:=OwnerOffset to OwnerOffset+MaxOwners-1 do Cells[I]:='Owned By';
    for I:=OwnerOffset+MaxOwners to OwnerOffset+MaxOwners+MaxNotes-1 do Cells[I]:='Comment';
    Offset:=OwnerOffset+MaxOwners+MaxNotes;
    for I:=0 to MaxSteps-1 do Cells[Offset+I]:=IfThen(Odd(I),'Task Status','Task');
    AddCsvRow(Lines,Cells,Width,'=');
    for I:=0 to Count-1 do
    begin
      Card:=Rows[I]; Id:=Card.Get('_id','');
      Title:=Trim(Card.Get('title','')); if Title='' then Title:='Untitled';
      Kind:=''; Labels:='';
      Values:=Card.Find('labelIds');
      if Values is TJSONArray then for J:=0 to Values.Count-1 do
      begin
        Name:=Trim(LabelNames.Values[Values.Items[J].AsString]); if Name='' then Continue;
        Key:=LowerCase(Name);
        if (Kind='') and ((Key='feature') or (Key='bug') or (Key='chore') or (Key='epic') or (Key='release')) then
        begin Kind:=Key; Continue; end;
        if Labels<>'' then Labels:=Labels+', ';
        Labels:=Labels+Commas.Replace(Name,' ',False);
      end;
      if Kind='' then Kind:='feature';
      State:=LowerCase(Trim(ListNames.Values[Card.Get('listId','')]));
      case State of
        'unscheduled','unstarted','planned','started','finished','delivered','accepted','rejected':;
        else State:=IfThen(Card.Get('endAt','')<>'','accepted','unstarted');
      end;
      Fields:=ExportCardFields(Card,Definitions);
      try
        Priority:=Fields.Get('Priority','');
        if not PriorityPattern.Exec(Priority) then Priority:='';
        Points:=Fields.Get('Story points','');
        if Points='' then Points:=Fields.Get('Estimate','');
      finally Fields.Free; end;
      if TryStrToFloat(Points,Number,Decimal) and not IsNan(Number) and not IsInfinite(Number) and (Number>=0) then
        Points:=FloatToStr(Number,Decimal) else Points:='';
      Creator:=Card.Get('requestedBy',''); if Creator='' then Creator:=UserNames.Values[Card.Get('userId','')];
      Accepted:=''; if State='accepted' then Accepted:=DateText(Card.Get('endAt',''));
      Deadline:=''; if Kind='release' then Deadline:=DateText(Card.Get('dueAt',''));
      Cells[0]:=Title; Cells[1]:=Labels; Cells[2]:=Kind; Cells[3]:=Points; Cells[4]:=Priority; Cells[5]:=State;
      Cells[6]:=DateText(Card.Get('createdAt','')); Cells[7]:=Accepted; Cells[8]:=Deadline;
      Cells[9]:=Creator; Cells[10]:=Card.Get('description','');
      if HasIterations then
      begin
        Cells[11]:=''; Cells[12]:=''; Cells[13]:='';
        Iteration:=IterationIndex(Card);
        if Iteration>0 then
        begin
          Entry:=Iterations[Iteration-1];
          Cells[11]:=IterationLabels.Get(Entry.Get('_id',''),'');
          StartDay:=Entry.Get('plannedStart','');
          EndDay:=Entry.Get('plannedEnd','');
          if (StartDay='') or (EndDay='') or (Copy(StartDay,1,10)<=Copy(EndDay,1,10)) then
          begin
            Cells[12]:=DateText(StartDay);
            Cells[13]:=DateText(EndDay);
          end;
        end;
      end;
      ReadDetails;
      ReadReleases(Card);
      for J:=0 to MaxReleases-1 do
        if J<Assigned.Count then Cells[OwnerOffset-MaxReleases+J]:=Assigned[J]
        else Cells[OwnerOffset-MaxReleases+J]:='';
      for J:=0 to MaxOwners-1 do if J<Owners.Count then Cells[OwnerOffset+J]:=Owners[J] else Cells[OwnerOffset+J]:='';
      for J:=0 to MaxNotes-1 do if J<Notes.Count then Cells[OwnerOffset+MaxOwners+J]:=Notes[J] else Cells[OwnerOffset+MaxOwners+J]:='';
      for J:=0 to MaxSteps-1 do if J<Steps.Count then Cells[Offset+J]:=Steps[J] else Cells[Offset+J]:='';
      AddCsvRow(Lines,Cells,Width,'=');
    end;
    Result:=Lines.Text;
  finally Assigned.Free; ReleaseNames.Free; IterationLabels.Free; ReservedIterations.Free; IterationNumbers.Free; Commas.Free; PriorityPattern.Free; Steps.Free; Notes.Free; Owners.Free;
    LabelNames.Free; UserNames.Free; ListNames.Free; Lines.Free;
  end;
end;

function QuireBoard(Board:TJSONObject):string;
const Months:array[1..12] of string=('Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec');
var Lines,ListNames,UserNames,LabelNames,Who,Tags,PlanningLines,ReleaseIds:TStringList;
  Cards,Definitions:TJSONArray; Card,Numbers,Fields,SprintNames,ReleaseNames:TJSONObject;
  Rows:array of TJSONObject; Cells:TStringArray;
  I,J,CardCount,MaxWho,MaxTags,Width:Integer; Id,Name,Status,Creator,Priority,PlanningLine:string;

  function DateText(const PropertyName:string):string;
  var At:TDateTime; Year,Month,Day:Word;
  begin
    if not TryISO8601ToDate(Card.Get(PropertyName,''),At,True) then Exit('');
    DecodeDate(At,Year,Month,Day);
    Result:=Months[Month]+' '+IntToStr(Day)+', '+IntToStr(Year);
  end;

  procedure AddName(Target:TStringList; const Raw:string);
  var Clean:string;
  begin
    Clean:=Trim(StringReplace(Raw,',',' ',[rfReplaceAll]));
    if (Clean<>'') and (Target.IndexOf(Clean)<0) then Target.Add(Clean);
  end;

  procedure ReadPeopleAndTags;
  var K:Integer; Field:string; Items:TJSONData;
  begin
    Who.Clear; Tags.Clear;
    for Field in ['assignees','members'] do
    begin
      Items:=Card.Find(Field);
      if Items is TJSONArray then for K:=0 to Items.Count-1 do
        AddName(Who,UserNames.Values[Items.Items[K].AsString]);
    end;
    Items:=Card.Find('labelIds');
    if Items is TJSONArray then for K:=0 to Items.Count-1 do
      AddName(Tags,LabelNames.Values[Items.Items[K].AsString]);
  end;

begin
  Lines:=TStringList.Create; ListNames:=TStringList.Create; UserNames:=TStringList.Create;
  LabelNames:=TStringList.Create; Who:=TStringList.Create;
  Tags:=TStringList.Create; Numbers:=TJSONObject.Create;
  SprintNames:=ExportSprintNames(Board);
  ReleaseNames:=ExportTextReleaseNames(Board);
  PlanningLines:=TStringList.Create;
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  try
    Lines.LineBreak:=#13#10;
    ListNames.CaseSensitive:=True; UserNames.CaseSensitive:=True; LabelNames.CaseSensitive:=True;
    Who.CaseSensitive:=True; Tags.CaseSensitive:=True;
    IndexNames(ListNames,Board.Arrays['lists'],'title');
    IndexNames(UserNames,Board.Arrays['users'],'username');
    IndexNames(LabelNames,Board.Get('labels',TJSONArray(nil)),'name');
    Definitions:=Board.Arrays['customFields'];
    Cards:=Board.Arrays['cards'];
    SetLength(Rows,Cards.Count);
    MaxWho:=1; MaxTags:=1; CardCount:=0;
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if Card.Get('archived',False) then Continue;
      Rows[CardCount]:=Card; Inc(CardCount);
      Numbers.Add(Card.Get('_id',''),'#'+IntToStr(CardCount));
      ReadPeopleAndTags;
      if Who.Count>MaxWho then MaxWho:=Who.Count;
      if Tags.Count>MaxTags then MaxTags:=Tags.Count;
    end;
    Width:=11+MaxWho+MaxTags; SetLength(Cells,Width);
    Cells[0]:='ID'; Cells[1]:='Parent'; Cells[2]:='Name'; Cells[3]:='Status';
    Cells[4]:='Completed'; Cells[5]:='Priority'; Cells[6]:='Start'; Cells[7]:='Due';
    for I:=0 to MaxWho-1 do Cells[8+I]:='Assignee';
    for I:=0 to MaxTags-1 do Cells[8+MaxWho+I]:='Tag';
    Cells[Width-3]:='Created'; Cells[Width-2]:='Created by'; Cells[Width-1]:='Description';
    AddCsvRow(Lines,Cells,Width,'+-=@');
    for I:=0 to CardCount-1 do
    begin
      Card:=Rows[I]; Id:=Card.Get('_id','');
      Name:=Trim(Card.Get('title','')); if Name='' then Name:='Untitled';
      Status:=Trim(ListNames.Values[Card.Get('listId','')]); if Status='' then Status:='To-Do';
      Creator:=Card.Get('requestedBy','');
      if Creator='' then Creator:=UserNames.Values[Card.Get('userId','')];
      Priority:='Medium';
      Fields:=ExportCardFields(Card,Definitions);
      try
        case LowerCase(Fields.Get('Priority','')) of
          'low':Priority:='Low';
          'high':Priority:='High';
          'urgent':Priority:='Urgent';
        end;
      finally Fields.Free; end;
      Cells[0]:=Numbers.Get(Id,''); Cells[1]:=Numbers.Get(Card.Get('parentId',''),'');
      Cells[2]:=Name; Cells[3]:=Status; Cells[4]:=DateText('endAt'); Cells[5]:=Priority;
      Cells[6]:=DateText('startAt'); Cells[7]:=DateText('dueAt');
      ReadPeopleAndTags;
      for J:=0 to MaxWho-1 do
        if J<Who.Count then Cells[8+J]:=Who[J] else Cells[8+J]:='';
      for J:=0 to MaxTags-1 do
        if J<Tags.Count then Cells[8+MaxWho+J]:=Tags[J] else Cells[8+MaxWho+J]:='';
      Cells[Width-3]:=DateText('createdAt'); Cells[Width-2]:=Creator; Cells[Width-1]:=Card.Get('description','');
      PlanningLines.Clear;
      AddTextPlanning(PlanningLines,Card,SprintNames,ReleaseNames,ReleaseIds,'');
      for PlanningLine in PlanningLines do
      begin
        if Cells[Width-1]<>'' then Cells[Width-1]:=Cells[Width-1]+#10;
        Cells[Width-1]:=Cells[Width-1]+PlanningLine;
      end;
      AddCsvRow(Lines,Cells,Width,'+-=@');
    end;
    Result:=Lines.Text;
  finally ReleaseIds.Free; PlanningLines.Free; ReleaseNames.Free; SprintNames.Free; Numbers.Free; Tags.Free; Who.Free; LabelNames.Free; UserNames.Free; ListNames.Free; Lines.Free; end;
end;

function LinearBoard(Board:TJSONObject; IncludeArchived,IncludeDates:Boolean):string;
var Lines, ListNames, LaneNames, LabelNames, UserNames:TStringList;
  Cards,Definitions,Sprints,Releases:TJSONArray; Card,Fields,Planning,Sprint,CycleNumbers,ReservedCycles:TJSONObject; Values:TJSONData;
  Title, Team, Status, Owner, Creator, Tags, Key, Name, Finished, CanceledAt, Priority, Estimate,CycleNumber,CycleName,CycleStart,CycleEnd,MilestoneId,MilestoneName:string;
  I,J,NextCycle:Integer; SourceNumber:Int64; Number:Double; Decimal:TFormatSettings;

  function DateText(const Value:string; DayOnly:Boolean=False):string;
  var At:TDateTime;
  begin
    if not TryISO8601ToDate(Value,At,True) then Exit('');
    if DayOnly then Result:=FormatDateTime('yyyy-mm-dd',At)
    else Result:=FormatDateTime('yyyy-mm-dd"T"hh":"nn":"ss.zzz"Z"',At);
  end;

  function PlanningDay(Row:TJSONObject; const Key:string):string;
  var At:TDateTime;
  begin
    if TryISO8601ToDate(Row.Get(Key,''),At,True) then Result:=FormatDateTime('yyyy-mm-dd',At)
    else Result:='';
  end;

  procedure ChooseMilestone(const Id:string);
  var Index:Integer; Milestone:TJSONObject;
  begin
    if (Id='') or (Releases=nil) or (MilestoneName<>'') then Exit;
    for Index:=0 to Releases.Count-1 do
    begin
      Milestone:=Releases.Objects[Index];
      if (Milestone.Get('_id','')<>Id) or (Milestone.Get('state','')='cancelled') then Continue;
      MilestoneName:=Milestone.Get('name','');
      if MilestoneName<>'' then MilestoneId:=Milestone.Get('linearMilestoneId',Id);
      Break;
    end;
  end;

begin
  Lines:=TStringList.Create; ListNames:=TStringList.Create; LaneNames:=TStringList.Create;
  LabelNames:=TStringList.Create; UserNames:=TStringList.Create;
  CycleNumbers:=TJSONObject.Create; ReservedCycles:=TJSONObject.Create;
  try
    Lines.LineBreak:=#13#10;
    ListNames.CaseSensitive:=True; LaneNames.CaseSensitive:=True; LabelNames.CaseSensitive:=True;
    UserNames.CaseSensitive:=True;
    IndexNames(ListNames,Board.Arrays['lists'],'title'); IndexNames(LaneNames,Board.Arrays['swimlanes'],'title');
    IndexNames(LabelNames,Board.Get('labels',TJSONArray(nil)),'name');
    IndexNames(UserNames,Board.Arrays['users'],'username'); Definitions:=Board.Arrays['customFields'];
    AddCsvRow(Lines,['ID','Team','Title','Description','Status','Estimate','Priority','Project ID','Project','Creator',
      'Assignee','Labels','Cycle Number','Cycle Name','Cycle Start','Cycle End','Created','Updated','Started','Triaged',
      'Completed','Canceled','Archived','Due Date','Parent issue','Initiatives','Project Milestone ID','Project Milestone','SLA Status'],29,'+-=@∑√∏<>＜＞≤≥＝≠±÷×');
    Decimal:=DefaultFormatSettings; Decimal.DecimalSeparator:='.';
    Sprints:=Board.Get('scrumSprints',TJSONArray(nil));
    Releases:=Board.Get('scrumReleases',TJSONArray(nil));
    if Sprints<>nil then
    begin
      for J:=0 to Sprints.Count-1 do
      begin
        Sprint:=Sprints.Objects[J];
        if Sprint.Get('state','')='cancelled' then Continue;
        CycleNumber:=Sprint.Get('linearCycleNumber','');
        Delete(CycleNumber,1,RPos('#',CycleNumber));
        if TryStrToInt64(CycleNumber,SourceNumber) and (SourceNumber>0) and
          (SourceNumber<=9007199254740991) and (IntToStr(SourceNumber)=CycleNumber) and
          (ReservedCycles.Find(CycleNumber)=nil) then
        begin
          ReservedCycles.Add(CycleNumber,True);
          CycleNumbers.Add(Sprint.Strings['_id'],CycleNumber);
        end;
      end;
      NextCycle:=1;
      for J:=0 to Sprints.Count-1 do
      begin
        Sprint:=Sprints.Objects[J];
        if Sprint.Get('state','')='cancelled' then Continue;
        Key:=Sprint.Strings['_id'];
        if CycleNumbers.Find(Key)<>nil then Continue;
        while ReservedCycles.Find(IntToStr(NextCycle))<>nil do Inc(NextCycle);
        CycleNumbers.Add(Key,IntToStr(NextCycle));
        Inc(NextCycle);
      end;
    end;
    Cards:=Board.Arrays['cards'];
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if Card.Get('archived',False) and not IncludeArchived then Continue;
      Title:=Trim(Card.Get('title','')); if Title='' then Title:='Untitled';
      Status:=ListNames.Values[Card.Get('listId','')]; if Status='' then Status:='No status';
      Team:=LaneNames.Values[Card.Get('swimlaneId','')]; if Team='Default' then Team:='';
      Creator:=Card.Get('requestedBy',''); if Creator='' then Creator:=UserNames.Values[Card.Get('userId','')];
      Owner:='';
      for Key in ['assignees','members'] do
      begin
        Values:=Card.Find(Key);
        if Values is TJSONArray then for J:=0 to Values.Count-1 do
        begin
          Owner:=UserNames.Values[Values.Items[J].AsString];
          if Owner<>'' then Break;
        end;
        if Owner<>'' then Break;
      end;
      Tags:='';
      Values:=Card.Find('labelIds');
      if Values is TJSONArray then for J:=0 to Values.Count-1 do
      begin
        Name:=StringReplace(LabelNames.Values[Values.Items[J].AsString],',',' ',[rfReplaceAll]);
        if Name='' then Continue;
        if Tags<>'' then Tags:=Tags+', ';
        Tags:=Tags+Name;
      end;
      Fields:=ExportCardFields(Card,Definitions);
      try
        Priority:=Fields.Get('Priority','');
        if (Priority<>'Urgent') and (Priority<>'High') and (Priority<>'Medium') and (Priority<>'Low') then
          Priority:='No priority';
        Estimate:=Fields.Get('Estimate','');
        if TryStrToFloat(Estimate,Number,Decimal) and not IsNan(Number) and not IsInfinite(Number) then
          Estimate:=FloatToStr(Number,Decimal) else Estimate:='';
        Finished:=DateText(Card.Get('endAt','')); CanceledAt:='';
        if Fields.Get('Canceled','')='true' then begin CanceledAt:=Finished; Finished:=''; end;
        CycleName:=Fields.Get('Cycle','');
        CycleNumber:=''; CycleStart:=''; CycleEnd:=''; MilestoneId:=''; MilestoneName:='';
        Planning:=Card.Get('scrum',TJSONObject(nil));
        if Planning<>nil then
        begin
          Key:=Planning.Get('sprintId','');
          if Key<>'' then CycleName:='';
          if (Key<>'') and (Sprints<>nil) then
          begin
            for J:=0 to Sprints.Count-1 do
            begin
              Sprint:=Sprints.Objects[J];
              if Sprint.Get('state','')='cancelled' then Continue;
              if Sprint.Get('_id','')<>Key then Continue;
              CycleNumber:=CycleNumbers.Get(Key,''); CycleName:=Sprint.Get('name','');
              CycleStart:=PlanningDay(Sprint,'plannedStart'); CycleEnd:=PlanningDay(Sprint,'plannedEnd');
              if (CycleStart<>'') and (CycleEnd<>'') and (CycleEnd<CycleStart) then
              begin
                CycleStart:=''; CycleEnd:='';
              end;
              Break;
            end;
          end;
          ChooseMilestone(Planning.Get('releaseId',''));
          Values:=Planning.Find('releaseIds');
          if Values is TJSONArray then
            for J:=0 to Values.Count-1 do
            begin
              if MilestoneName<>'' then Break;
              if Values.Items[J] is TJSONString then ChooseMilestone(Values.Items[J].AsString);
            end;
        end;
        AddCsvRow(Lines,[Card.Get('_id',''),Team,Title,Card.Get('description',''),Status,Estimate,Priority,Fields.Get('Project ID',''),
          Fields.Get('Project',''),Creator,Owner,Tags,CycleNumber,CycleName,CycleStart,CycleEnd,DateText(Card.Get('createdAt','')),DateText(Card.Get('modifiedAt','')),
          DateText(Card.Get('startAt','')),DateText(Fields.Get('Triaged','')),Finished,CanceledAt,IfThen(IncludeDates and Card.Get('archived',False),DateText(Card.Get('archivedAt','')),''),DateText(Card.Get('dueAt',''),True),Card.Get('parentId',''),Fields.Get('Initiatives',''),MilestoneId,MilestoneName,Fields.Get('SLA Status','')],29,'+-=@∑√∏<>＜＞≤≥＝≠±÷×');
      finally Fields.Free; end;
    end;
    Result:=Lines.Text;
  finally ReservedCycles.Free; CycleNumbers.Free; UserNames.Free; LabelNames.Free; LaneNames.Free; ListNames.Free; Lines.Free; end;
end;

function MeisterTaskBoard(Board:TJSONObject):string;
var SprintNames,ReleaseNames:TJSONObject;
  PlanningLines,ReleaseIds:TStringList; Description,PlanningLine:string;
  Lines, ListNames, Labels, Tags:TStringList;
  Cards, Definitions:TJSONArray; Values:TJSONData; Card:TJSONObject;
  Project, Section, Title, Due, Status, Name, TagText:string; At:TDateTime; I,J:Integer;
begin
  Lines:=TStringList.Create; ListNames:=TStringList.Create;
  Labels:=TStringList.Create; Tags:=TStringList.Create;
  SprintNames:=ExportSprintNames(Board);
  ReleaseNames:=ExportTextReleaseNames(Board);
  PlanningLines:=TStringList.Create;
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  try
    Lines.LineBreak:=#13#10; ListNames.CaseSensitive:=True; Labels.CaseSensitive:=True;
    IndexNames(ListNames,Board.Arrays['lists'],'title');
    IndexNames(Labels,Board.Get('labels',TJSONArray(nil)),'name');
    Project:=Board.Get('title','');
    if Project='' then Project:='WeKan board';
    AddCsvRow(Lines,['project','section','name','notes','due_date','status','tags'],7);
    Definitions:=Board.Get('customFields',TJSONArray(nil));
    Cards:=Board.Arrays['cards'];
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if Card.Get('archived',False) then Continue;
      Section:=ListNames.Values[Card.Get('listId','')];
      if Section='' then Section:='No section';
      Title:=Trim(Card.Get('title',''));
      if Title='' then Title:='Untitled';
      Due:='';
      if TryISO8601ToDate(Card.Get('dueAt',''),At,True) then
        Due:=FormatDateTime('yyyy-mm-dd"T"hh":"nn":"ss',At)+'+00:00';
      Status:=IfThen(Card.Get('endAt','')<>'','2','1');
      Tags.Clear;
      Values:=Card.Find('labelIds');
      if Values is TJSONArray then for J:=0 to Values.Count-1 do
      begin
        Name:=Trim(StringReplace(Labels.Values[Values.Items[J].AsString],';',',',[rfReplaceAll]));
        if Name<>'' then Tags.Add(Name);
      end;
      TagText:='';
      for J:=0 to Tags.Count-1 do
      begin
        if J>0 then TagText:=TagText+'; ';
        TagText:=TagText+Tags[J];
      end;
      Description:=OutlineCardBody(Card,Definitions);
      PlanningLines.Clear;
      AddTextPlanning(PlanningLines,Card,SprintNames,ReleaseNames,ReleaseIds,'');
      for PlanningLine in PlanningLines do
      begin
        if Description<>'' then Description:=Description+#10;
        Description:=Description+PlanningLine;
      end;
      AddCsvRow(Lines,[Project,Section,Title,Description,Due,Status,TagText],7);
    end;
    Result:=Lines.Text;
  finally ReleaseIds.Free; PlanningLines.Free; ReleaseNames.Free; SprintNames.Free; Tags.Free; Labels.Free; ListNames.Free; Lines.Free; end;
end;

function TodoistBoard(Board:TJSONObject):string;
var PlanningLines,ReleaseIds:TStringList; Description,PlanningLine:string;
  SprintNames,ReleaseNames:TJSONObject;
  Lines, Sections, ListNames, Labels, Users:TStringList;
  Cards, Items, Comments, Definitions:TJSONArray;
  Card, Entry:TJSONObject;
  Spaces:TRegExpr; Values:TJSONData;
  Section, CardId, Key, Content, Priority, Owner, Name, StartDate, DueDate, DateLang, Zone, Deadline, DeadlineLang:string;
  I,J:Integer;

  procedure Row(const Cells:array of string);
  begin AddCsvRow(Lines,Cells,14); end;

  function CardSection(Entry:TJSONObject):string;
  begin
    Result:=ListNames.Values[Entry.Get('listId','')];
    if Result='' then Result:='No section';
  end;

  function TodoistDate(const Value:string):string;
  var At:TDateTime; Clock:string;
  begin
    if not TryISO8601ToDate(Value,At,True) then Exit('');
    Result:=FormatDateTime('yyyy-mm-dd',At);
    Clock:=FormatDateTime('hh":"nn',At);
    if Clock<>'00:00' then Result:=Result+' '+Clock;
  end;

begin
  Lines:=TStringList.Create; Sections:=TStringList.Create;
  ListNames:=TStringList.Create; Labels:=TStringList.Create; Users:=TStringList.Create;
  Spaces:=TRegExpr.Create('(?:'+WhiteSpace+')+');
  SprintNames:=ExportSprintNames(Board);
  ReleaseNames:=ExportTextReleaseNames(Board);
  PlanningLines:=TStringList.Create;
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  try
    Lines.LineBreak:=#13#10;
    Sections.CaseSensitive:=True; ListNames.CaseSensitive:=True; Labels.CaseSensitive:=True; Users.CaseSensitive:=True;
    IndexNames(ListNames,Board.Arrays['lists'],'title');
    IndexNames(Labels,Board.Get('labels',TJSONArray(nil)),'name');
    IndexNames(Users,Board.Arrays['users'],'username');
    Definitions:=Board.Get('customFields',TJSONArray(nil));
    Cards:=Board.Arrays['cards']; Items:=Board.Arrays['checklistItems']; Comments:=Board.Arrays['comments'];
    Row(['TYPE','CONTENT','DESCRIPTION','PRIORITY','INDENT','AUTHOR','RESPONSIBLE','DATE','DATE_LANG',
      'TIMEZONE','DURATION','DURATION_UNIT','DEADLINE','DEADLINE_LANG']);
    Row(['meta','view_style=board']);
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if Card.Get('archived',False) then Continue;
      Section:=CardSection(Card);
      if Sections.IndexOf(Section)<0 then Sections.Add(Section);
    end;
    for Section in Sections do
    begin
      if Section<>'No section' then Row(['section',Section]);
      for I:=0 to Cards.Count-1 do
      begin
        Card:=Cards.Objects[I];
        if Card.Get('archived',False) or (CardSection(Card)<>Section) then Continue;
        CardId:=Card.Get('_id','');
        Content:=Trim(Spaces.Replace(Card.Get('title',''),' '));
        if Content='' then Content:='Untitled';
        Priority:='4';
        Values:=Card.Find('labelIds');
        if Values is TJSONArray then for J:=0 to Values.Count-1 do
        begin
          Name:=Labels.Values[Values.Items[J].AsString];
          if (Length(Name)=2) and (Name[1]='p') and (Name[2] in ['1'..'3']) then
          begin
            if Priority='4' then Priority:=Name[2];
          end else if Name<>'' then Content:=Content+' @'+Spaces.Replace(Trim(Name),'_');
        end;
        Owner:='';
        for Key in ['assignees','members'] do
        begin
          Values:=Card.Find(Key);
          if Values is TJSONArray then for J:=0 to Values.Count-1 do
          begin
            Owner:=Users.Values[Values.Items[J].AsString];
            if Owner<>'' then Break;
          end;
          if Owner<>'' then Break;
        end;
        StartDate:=TodoistDate(Card.Get('startAt','')); DueDate:=TodoistDate(Card.Get('dueAt',''));
        DateLang:=''; Zone:=''; Deadline:=''; DeadlineLang:='';
        if StartDate='' then
          case Card.Get('recurrenceInterval','') of
            'daily': StartDate:='every day';
            'weekly': StartDate:='every week';
            'monthly': StartDate:='every month';
          end
        else if (DueDate='') and (Card.Get('recurrenceInterval','')='') then StartDate:='';
        if StartDate='' then StartDate:=DueDate
        else if DueDate<>'' then begin Deadline:=DueDate; DeadlineLang:='en'; end;
        if StartDate<>'' then begin DateLang:='en'; Zone:='UTC'; end;
        Description:=OutlineCardBody(Card,Definitions);
        PlanningLines.Clear;
        AddTextPlanning(PlanningLines,Card,SprintNames,ReleaseNames,ReleaseIds,'');
        for PlanningLine in PlanningLines do
        begin
          if Description<>'' then Description:=Description+#10;
          Description:=Description+PlanningLine;
        end;
        Row(['task',Content,Description,Priority,'1','',Owner,StartDate,DateLang,Zone,'','',Deadline,DeadlineLang]);
        for J:=0 to Items.Count-1 do
        begin
          Entry:=Items.Objects[J];
          if (Entry.Get('cardId','')=CardId) and not Entry.Get('isFinished',False) then
            Row(['task',Entry.Get('title',''),'','4','2']);
        end;
        for J:=0 to Comments.Count-1 do
        begin
          Entry:=Comments.Objects[J];
          Name:=Entry.Get('text','');
          if (Entry.Get('cardId','')=CardId) and (Trim(Name)<>'') then
            Row(['note',Name,'','','',Users.Values[Entry.Get('userId','')]]);
        end;
      end;
    end;
    Result:=Lines.Text;
  finally ReleaseIds.Free; PlanningLines.Free; ReleaseNames.Free; SprintNames.Free; Spaces.Free; Users.Free; Labels.Free; ListNames.Free; Sections.Free; Lines.Free; end;
end;

function TaskwarriorUUID(const CardId:string):string;
const VariantBits='89ab';
var Code:UnicodeString; Hex:string; RoundIndex,I:Integer; Hash:Cardinal;
begin
  Code:=UTF8Decode(CardId); Hex:='';
  for RoundIndex:=0 to 3 do
  begin
    Hash:=$811c9dc5 xor Cardinal(RoundIndex);
    for I:=1 to Length(Code) do
      Hash:=Cardinal(((QWord(Hash) xor Ord(Code[I]))*$01000193) and $ffffffff);
    Hex:=Hex+LowerCase(IntToHex(Hash,8));
  end;
  Hex[13]:='4';
  Hex[17]:=VariantBits[(StrToInt('$'+Hex[17]) mod 4)+1];
  Result:=Copy(Hex,1,8)+'-'+Copy(Hex,9,4)+'-'+Copy(Hex,13,4)+'-'+Copy(Hex,17,4)+'-'+Copy(Hex,21,12);
end;

function TaskwarriorBoard(Board:TJSONObject; IncludePeople:Boolean):string;
var ListNames,LabelNames,People,Assigned,PlanningLines,ReleaseIds:TStringList;
  Offsets,Card,Task,Item,Annotation,Fields,SprintNames,ReleaseNames:TJSONObject;
  Cards,Tasks,Comments,Tags,Annotations,Dependencies,Definitions:TJSONArray;
  Values:TJSONData; Spaces,ClosedList:TRegExpr;
  I,J,Offset:Integer; Id,Title,ListTitle,Name,Key,Text,DateValue,FieldValue,Priority,Line:string; Done:Boolean;

  function CompactDate(const Value:string):string;
  var At:TDateTime;
  begin
    if TryISO8601ToDate(Value,At,True) then Result:=FormatDateTime('yyyymmdd"T"hhnnss"Z"',At)
    else Result:='';
  end;

  procedure AddDate(const FromKey,ToKey:string);
  var DateText:string;
  begin
    DateText:=CompactDate(Card.Get(FromKey,''));
    if DateText<>'' then Task.Add(ToKey,DateText);
  end;

  procedure AddWait(const Waiting,Blocking:string);
  var Row:TJSONObject; Depends:TJSONArray; K:Integer; TargetUuid:string;
  begin
    K:=Offsets.Get(Waiting,-1);
    if (K<0) or (Waiting=Blocking) or (Offsets.Find(Blocking)=nil) then Exit;
    Row:=Tasks.Objects[K];
    TargetUuid:=Tasks.Objects[Offsets.Get(Blocking,-1)].Get('uuid','');
    Depends:=Row.Get('depends',TJSONArray(nil));
    if Depends=nil then
    begin
      Depends:=TJSONArray.Create;
      Row.Add('depends',Depends);
    end;
    for K:=0 to Depends.Count-1 do if Depends.Strings[K]=TargetUuid then Exit;
    Depends.Add(TargetUuid);
  end;

begin
  ListNames:=TStringList.Create; LabelNames:=TStringList.Create; People:=TStringList.Create;
  Assigned:=TStringList.Create; Assigned.CaseSensitive:=True;
  Offsets:=TJSONObject.Create; Tasks:=TJSONArray.Create;
  Spaces:=TRegExpr.Create('(?:'+WhiteSpace+')+');
  ClosedList:=TRegExpr.Create(TerminalList);
  SprintNames:=ExportSprintNames(Board);
  ReleaseNames:=ExportTextReleaseNames(Board);
  PlanningLines:=TStringList.Create;
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  try
    ListNames.CaseSensitive:=True; LabelNames.CaseSensitive:=True; People.CaseSensitive:=True;
    IndexNames(ListNames,Board.Arrays['lists'],'title');
    IndexNames(LabelNames,Board.Get('labels',TJSONArray(nil)),'name');
    IndexNames(People,Board.Arrays['users'],'username');
    Cards:=Board.Arrays['cards']; Comments:=Board.Arrays['comments'];
    Definitions:=Board.Get('customFields',TJSONArray(nil));
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I]; Id:=Card.Get('_id','');
      if Card.Get('archived',False) then Continue;
      Offset:=ListNames.IndexOfName(Card.Get('listId',''));
      if Offset<0 then Continue;
      ListTitle:=ListNames.ValueFromIndex[Offset];
      Title:=Trim(Spaces.Replace(Card.Get('title',''),' '));
      Done:=ClosedList.Exec(ListTitle);
      Task:=TJSONObject.Create(['uuid',TaskwarriorUUID(Id),'status',IfThen(Done,'completed','pending'),
        'description',IfThen(Title='','Untitled',Title)]);
      Offsets.Add(Id,Tasks.Count);
      Tasks.Add(Task);
      CollectExportPeople(Card,People,Assigned,IncludePeople);
      for J:=0 to Assigned.Count-1 do
      begin
        Key:='assigned';
        if J>0 then Key:=Key+IntToStr(J+1);
        Task.Add(Key,Assigned[J]);
      end;
      AddDate('createdAt','entry');
      if Done then AddDate('endAt','end');
      AddDate('dueAt','due'); AddDate('startAt','scheduled');
      Tags:=TJSONArray.Create;
      Values:=Card.Find('labelIds');
      if Values is TJSONArray then for J:=0 to Values.Count-1 do
      begin
        Name:=LabelNames.Values[Values.Items[J].AsString];
        if (Length(Name)=10) and AnsiStartsStr('priority:',Name) and (Name[10] in ['H','M','L']) then
        begin
          if Task.Find('priority')=nil then Task.Add('priority',Copy(Name,10,1));
        end else if (Length(Name)>8) and AnsiStartsStr('project:',Name) then
        begin
          if Task.Find('project')=nil then Task.Add('project',Copy(Name,9,MaxInt));
        end else
        begin
          Name:=Spaces.Replace(Trim(Name),'_');
          if Name<>'' then Tags.Add(Name);
        end;
      end;
      if Tags.Count>0 then Task.Add('tags',Tags) else Tags.Free;
      Text:=Card.Get('recurrenceInterval','');
      if not Done and ((Text='daily') or (Text='weekly') or (Text='monthly')) then Task.Add('recur',Text);
      Annotations:=TJSONArray.Create;
      for J:=0 to Comments.Count-1 do
      begin
        Item:=Comments.Objects[J];
        if Item.Get('cardId','')<>Id then Continue;
        Text:=Item.Get('text','');
        if Trim(Spaces.Replace(Text,' '))='' then Continue;
        Name:=People.Values[Item.Get('userId','')];
        if Name<>'' then Text:=Name+': '+Text;
        Annotation:=TJSONObject.Create(['description',Text]);
        DateValue:=CompactDate(Item.Get('createdAt',''));
        if DateValue<>'' then Annotation.Add('entry',DateValue);
        Annotations.Add(Annotation);
      end;
      if Annotations.Count>0 then Task.Add('annotations',Annotations) else Annotations.Free;
      if ListTitle<>'' then Task.Add('wekanlist',ListTitle);
      Text:=Card.Get('description','');
      if Definitions<>nil then
      begin
        Fields:=ExportCardFields(Card,Definitions);
        try
          for J:=0 to Fields.Count-1 do
          begin
            Name:=Fields.Names[J]; FieldValue:=Fields.Items[J].AsString;
            if Name='Priority' then
            begin
              Priority:=UpperCase(Trim(FieldValue));
              case Priority of
                'HIGH': Priority:='H';
                'MEDIUM': Priority:='M';
                'LOW': Priority:='L';
              end;
              if (Priority='H') or (Priority='M') or (Priority='L') then
              begin
                Task.Strings['priority']:=Priority;
                Continue;
              end;
            end;
            if (Name='Project') and (Trim(FieldValue)<>'') then
            begin
              Task.Strings['project']:=Trim(FieldValue);
              Continue;
            end;
            if Text<>'' then Text:=Text+#10;
            Text:=Text+Name+': '+FieldValue;
          end;
        finally Fields.Free; end;
      end;
      PlanningLines.Clear;
      AddTextPlanning(PlanningLines,Card,SprintNames,ReleaseNames,ReleaseIds,'');
      for Line in PlanningLines do
      begin
        if Text<>'' then Text:=Text+#10;
        Text:=Text+Line;
      end;
      if Text<>'' then Task.Add('wekandescription',Text);
    end;
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I]; Id:=Card.Get('_id','');
      if Offsets.Find(Id)=nil then Continue;
      Dependencies:=Card.Get('cardDependencies',TJSONArray(nil));
      if Dependencies=nil then Continue;
      for J:=0 to Dependencies.Count-1 do
      begin
        Item:=Dependencies.Objects[J]; Key:=Item.Get('cardId','');
        case Item.Get('type','') of
          'blocks': AddWait(Key,Id);
          'is-blocked-by': AddWait(Id,Key);
        end;
      end;
    end;
    Result:=Tasks.FormatJSON([],2)+#10;
  finally
    Assigned.Free; PlanningLines.Free; ReleaseIds.Free; ReleaseNames.Free; SprintNames.Free; Tasks.Free; Offsets.Free; ClosedList.Free; Spaces.Free; People.Free; LabelNames.Free; ListNames.Free;
  end;
end;

function OutlineBoard(Board: TJSONObject; Opml, IncludePeople: Boolean): string;
var SprintNames,ReleaseNames:TJSONObject;
  ReleaseIds, PlanningLines:TStringList;
  UserNames, Assigned, Lines, ListTitles, ListNames, LabelNames: TStringList;
  Spaces, TagSeparators, ChecklistText, ClosedList: TRegExpr;
  Lists, Cards, Labels, Checklists, Items, CardLabels, Definitions: TJSONArray;
  Entry, Card, Checklist, Item: TJSONObject;
  I, J, K, N, L, CardLine, CheckLine: Integer;
  Title, ListTitle, Task, Tag, Description, RawLine, DescriptionLine, Clock, Box, Category, Created, ListOfCard: string;
  Due: TDateTime;
  HasCards: Boolean;

  procedure CloseOutline(Index: Integer; const Indent: string);
  begin
    if Lines.Count = Index + 1 then Lines[Index] := Lines[Index] + '/>'
    else
    begin
      Lines[Index] := Lines[Index] + '>';
      Lines.Add(Indent + '</outline>');
    end;
  end;

begin
  UserNames:=TStringList.Create; UserNames.CaseSensitive:=True;
  Assigned:=TStringList.Create; Assigned.CaseSensitive:=True;
  Lines := TStringList.Create;
  ListTitles := TStringList.Create;
  ListNames := TStringList.Create;
  LabelNames := TStringList.Create;
  Spaces := TRegExpr.Create('(' + WhiteSpace + ')+');
  TagSeparators := TRegExpr.Create('(' + WhiteSpace + '|#)+');
  ChecklistText := TRegExpr.Create('^((' + WhiteSpace + ')*)([-*+](' + WhiteSpace + ')+\[)');
  ClosedList := TRegExpr.Create(TerminalList);
  SprintNames:=ExportSprintNames(Board);
  ReleaseNames:=ExportTextReleaseNames(Board);
  PlanningLines:=TStringList.Create;
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  try
    if IncludePeople then IndexNames(UserNames,Board.Arrays['users'],'username');
    ListTitles.CaseSensitive := True;
    ListNames.CaseSensitive := True;
    LabelNames.CaseSensitive := True;
    Lists := Board.Arrays['lists'];
    Cards := Board.Arrays['cards'];
    Labels := Board.Get('labels', TJSONArray(nil));
    Checklists := Board.Arrays['checklists'];
    Items := Board.Arrays['checklistItems'];
    Definitions := Board.Get('customFields', TJSONArray(nil));
    IndexNames(ListNames, Lists, 'title');
    IndexNames(LabelNames, Labels, 'name');
    for I := 0 to Lists.Count - 1 do
    begin
      Entry := Lists.Objects[I];
      ListTitle := Entry.Get('title', '');
      if not Entry.Get('archived', False) and (ListTitles.IndexOf(ListTitle) < 0) then
        ListTitles.Add(ListTitle);
    end;

    Title := Board.Get('title', '');
    if Opml then
    begin
      for I := 0 to Cards.Count - 1 do
        if not Cards.Objects[I].Get('archived', False) and
          (ListNames.IndexOfName(Cards.Objects[I].Get('listId', '')) < 0) and (ListTitles.IndexOf('') < 0) then
          ListTitles.Add('');
      Lines.Add('<?xml version="1.0" encoding="UTF-8"?>');
      Lines.Add('<opml version="2.0">');
      Lines.Add('  <head>');
      Lines.Add('    <title>' + XmlText(Title) + '</title>');
      Lines.Add('  </head>');
      Lines.Add('  <body>');
    end else
    begin
      if Title = '' then Title := 'Imported board';
      Lines.Add('# ' + Title);
      Lines.Add('');
    end;
    for ListTitle in ListTitles do
    begin
      HasCards := False;
      for I := 0 to Cards.Count - 1 do
      begin
        Card := Cards.Objects[I];
        L := ListNames.IndexOfName(Card.Get('listId', ''));
        if Card.Get('archived', False) or ((L < 0) and not Opml) then Continue;
        ListOfCard := '';
        if L >= 0 then ListOfCard := ListNames.ValueFromIndex[L];
        if ListOfCard <> ListTitle then Continue;
        if not HasCards then
        begin
          if Opml then Lines.Add('    <outline text="' + XmlText(ListTitle) + '">')
          else
          begin
            Lines.Add('## ' + ListTitle);
            Lines.Add('');
          end;
          HasCards := True;
        end;
        Box := ' ';
        if ClosedList.Exec(ListTitle) then Box := 'x';
        Task := '- [' + Box + '] ' + Card.Get('title', '');
        Category := '';
        CardLabels := Card.Get('labelIds', TJSONArray(nil));
        if CardLabels <> nil then
          for J := 0 to CardLabels.Count - 1 do
          begin
            Tag := LabelNames.Values[CardLabels.Strings[J]];
            if Tag = 'done' then Continue;
            if Opml then
            begin
              Tag := Trim(StringReplace(Tag, ',', ' ', [rfReplaceAll]));
              if Tag = '' then Continue;
              if Category <> '' then Category := Category + ',';
              Category := Category + Tag;
            end else
            begin
              Tag := TagSeparators.Replace(Trim(Spaces.Replace(Tag, ' ')), '-');
              if (Tag <> '') and (Tag[1] in ['A'..'Z', 'a'..'z']) then Task := Task + ' #' + Tag;
            end;
          end;
        CardLine := Lines.Count;
        if Opml then
        begin
          Task := '      <outline text="' + XmlText(Card.Get('title', '')) + '"';
          Task := Task + OutlinePeopleAttrs(Card,UserNames,Assigned,IncludePeople);
          Description := OutlineCardBody(Card, Definitions);
          PlanningLines.Clear;
          AddTextPlanning(PlanningLines,Card,SprintNames,ReleaseNames,ReleaseIds,'');
          for RawLine in PlanningLines do
          begin
            if Description<>'' then Description:=Description+#10;
            Description:=Description+RawLine;
          end;
          if Description <> '' then Task := Task + ' _note="' + XmlText(Description) + '"';
          if Box = 'x' then Task := Task + ' _complete="true"';
          Created := RfcDate(Card.Get('createdAt', ''));
          if Created <> '' then Task := Task + ' created="' + Created + '"';
          if Category <> '' then Task := Task + ' category="' + XmlText(Category) + '"';
          Lines.Add(Task);
        end else
        begin
          if TryISO8601ToDate(Card.Get('dueAt', ''), Due, True) then
          begin
            Task := Task + ' @{' + FormatDateTime('yyyy-mm-dd', Due) + '}';
            Clock := FormatDateTime('hh":"nn', Due);
            if Clock <> '00:00' then Task := Task + ' @@{' + Clock + '}';
          end;
          Lines.Add(Task);
          Description := OutlineCardBody(Card, Definitions);
          for RawLine in Description.Split([#10]) do
            if RawLine <> '' then
            begin
              DescriptionLine := RawLine;
              if ChecklistText.Exec(DescriptionLine) then
                Insert('\', DescriptionLine, Length(ChecklistText.Match[1]) + 1);
              Lines.Add('  ' + DescriptionLine);
            end;
          AddMarkdownPeople(Lines,Card,UserNames,IncludePeople,'  ');
          AddTextPlanning(Lines,Card,SprintNames,ReleaseNames,ReleaseIds,'  ');
        end;
        for K := 0 to Checklists.Count - 1 do
        begin
          Checklist := Checklists.Objects[K];
          if Checklist.Get('cardId', '') <> Card.Get('_id', '') then Continue;
          CheckLine := Lines.Count;
          if Opml then Lines.Add('        <outline text="' + XmlText(Checklist.Get('title', '')) + '"');
          for N := 0 to Items.Count - 1 do
          begin
            Item := Items.Objects[N];
            if Item.Get('checklistId', '') <> Checklist.Get('_id', '') then Continue;
            Title := Trim(Spaces.Replace(Item.Get('title', ''), ' '));
            if Title = '' then Title := 'Item';
            Box := ' ';
            if Item.Get('isFinished', False) then Box := 'x';
            if Opml then
            begin
              Task := '          <outline text="' + XmlText(Item.Get('title', '')) + '"';
              if Box = 'x' then Task := Task + ' _complete="true"';
              Lines.Add(Task + '/>');
            end else Lines.Add('  - [' + Box + '] ' + Title);
          end;
          if Opml then CloseOutline(CheckLine, '        ');
        end;
        if Opml then CloseOutline(CardLine, '      ');
      end;
      if Opml then
        if HasCards then Lines.Add('    </outline>')
        else Lines.Add('    <outline text="' + XmlText(ListTitle) + '"/>')
      else if HasCards then Lines.Add('');
    end;
    if Opml then
    begin
      Lines.Add('  </body>');
      Lines.Add('</opml>');
      Lines.Add('');
    end;
    Lines.LineBreak := #10;
    Result := Lines.Text;
    Delete(Result, Length(Result), 1);
  finally
    UserNames.Free; Assigned.Free;
    PlanningLines.Free; ReleaseIds.Free; ReleaseNames.Free; SprintNames.Free;
    ClosedList.Free;
    ChecklistText.Free;
    TagSeparators.Free;
    Spaces.Free;
    LabelNames.Free;
    ListNames.Free;
    ListTitles.Free;
    Lines.Free;
  end;
end;

function TodoTxtBoard(Board: TJSONObject; IncludePeople, IncludeDescription, IncludeChecklists, IncludeDates, IncludeComments, IncludeParents, IncludeLinks: Boolean): string;
var UserNames, Assigned, Lines, ListNames, LabelNames, Words, Tags, ReleaseIds: TStringList;
  Spaces, ClosedList: TRegExpr;
  Cards, CardLabels, Definitions, Releases, AssignedReleases: TJSONArray;
  Card, Fields, SprintNames, ReleaseNames, Planning, Release: TJSONObject;
  I, J, K: Integer;
  Checks, Items, Comments: TJSONArray;
  CommentRefs, CardRefs: TStringList;
  Links: TJSONArray;
  Target, Kind: string;
  Parent: Integer;
  Check, Item: TJSONObject;
  ReleaseId, Person: string;
  ListTitle, Title, Created, Finished, Due, StartDay, Tag, Priority, FieldPriority, Sprint: string;
  Done: Boolean;

  function Day(const Key: string): string;
  var At: TDateTime;
  begin
    Result := '';
    if TryISO8601ToDate(Card.Get(Key, ''), At, True) then Result := FormatDateTime('yyyy-mm-dd', At);
  end;

  function Respace(const Value: string): string;
  begin
    Result := StringReplace(Trim(Spaces.Replace(Value, ' ')), ' ', '_', [rfReplaceAll]);
  end;

  function NoteValue(const Value: string): string;
  begin
    Result := Value;
    Result := StringReplace(Result, '%', '%25', [rfReplaceAll]);
    Result := StringReplace(Result, '_', '%5F', [rfReplaceAll]);
    Result := StringReplace(Result, ':', '%3A', [rfReplaceAll]);
    Result := StringReplace(Result, ' ', '%20', [rfReplaceAll]);
    Result := StringReplace(Result, #9, '%09', [rfReplaceAll]);
    Result := StringReplace(Result, #13, '%0D', [rfReplaceAll]);
    Result := StringReplace(Result, #10, '%0A', [rfReplaceAll]);
    Result := Respace(Result);
  end;

  function MetadataValue(const Value:string):string;
  begin
    Result:=StringReplace(Value,'%','%25',[rfReplaceAll]);
    Result:=StringReplace(Result,'_','%5F',[rfReplaceAll]);
    Result:=Respace(StringReplace(Result,':','%3A',[rfReplaceAll]));
  end;

begin
  CardRefs := TStringList.Create;
  CardRefs.CaseSensitive := True;
  Lines := TStringList.Create;
  ListNames := TStringList.Create;
  LabelNames := TStringList.Create;
  Words := TStringList.Create;
  Tags := TStringList.Create;
  Spaces := TRegExpr.Create('(' + WhiteSpace + ')+');
  ClosedList := TRegExpr.Create(TerminalList);
  SprintNames := ExportSprintNames(Board);
  ReleaseNames:=TJSONObject.Create;
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  Releases:=Board.Get('scrumReleases',TJSONArray(nil));
  if Releases<>nil then
    for I:=0 to Releases.Count-1 do
    begin
      Release:=Releases.Objects[I];
      if Release.Get('_id','')<>'' then ReleaseNames.Add(Release.Get('_id',''),Release.Get('name',''));
    end;
  UserNames:=TStringList.Create; UserNames.CaseSensitive:=True;
  Assigned:=TStringList.Create; Assigned.CaseSensitive:=True;
  try
    if IncludePeople then IndexNames(UserNames,Board.Arrays['users'],'username');
    ListNames.CaseSensitive := True;
    LabelNames.CaseSensitive := True;
    IndexNames(ListNames, Board.Arrays['lists'], 'title');
    IndexNames(LabelNames, Board.Get('labels', TJSONArray(nil)), 'name');
    Definitions := Board.Get('customFields', TJSONArray(nil));
    Comments := Board.Get('comments', TJSONArray(nil));
    Checks := Board.Get('checklists', TJSONArray(nil));
    Items := Board.Get('checklistItems', TJSONArray(nil));
    Cards := Board.Arrays['cards'];
    if IncludeParents or IncludeLinks then
      for I := 0 to Cards.Count - 1 do
        if not Cards.Objects[I].Get('archived', False) then
          CardRefs.Values[Cards.Objects[I].Get('_id', '')] := IntToStr(I + 1);
    for I := 0 to Cards.Count - 1 do
    begin
      Card := Cards.Objects[I];
      if Card.Get('archived', False) then Continue;
      ListTitle := ListNames.Values[Card.Get('listId', '')];
      Done := ClosedList.Exec(ListTitle);
      Tags.Clear;
      Words.Clear;
      Priority := '';
      CardLabels := Card.Get('labelIds', TJSONArray(nil));
      if CardLabels <> nil then
        for J := 0 to CardLabels.Count - 1 do
        begin
          Tag := LabelNames.Values[CardLabels.Strings[J]];
          if Tag = '' then Continue;
          if (Length(Tag) = 10) and (Copy(Tag, 1, 9) = 'priority:') and (Tag[10] in ['A'..'Z']) then
          begin
            if Priority = '' then Priority := Tag[10];
          end else if Tag[1] = '@' then Tags.Add('@' + Respace(Copy(Tag, 2, Length(Tag))))
          else Tags.Add('+' + Respace(Tag));
        end;
      if Definitions <> nil then
      begin
        Fields := ExportCardFields(Card, Definitions);
        try
          FieldPriority := UpperCase(Trim(Fields.Get('Priority', '')));
          if (Length(FieldPriority) = 1) and (FieldPriority[1] in ['A'..'Z']) then
            Priority := FieldPriority;
          for J := 0 to Fields.Count - 1 do
          begin
            if (Fields.Names[J] = 'Priority') and (Length(FieldPriority) = 1) and
              (FieldPriority[1] in ['A'..'Z']) then Continue;
            Tag := Fields.Names[J] + ': ' + Fields.Items[J].AsString;
            Tags.Add('wekan-field:' + NoteValue(Tag));
          end;
        finally Fields.Free; end;
      end;
      Created := Day('createdAt');
      Finished := Day('endAt');
      Due := Day('dueAt');
      StartDay := Day('startAt');
      if Done then
      begin
        Words.Add('x');
        if (Finished <> '') and (Created <> '') then Words.Add(Finished);
      end else if Priority <> '' then Words.Add('(' + Priority + ')');
      if Created <> '' then Words.Add(Created);
      Title := Trim(Spaces.Replace(Card.Get('title', ''), ' '));
      if Title = '' then Title := 'Untitled';
      Words.Add(Title);
      if IncludeDescription and (Card.Get('description', '') <> '') then
        Words.Add('wekan-description:' + NoteValue(Card.Get('description', '')));
      if IncludeParents or IncludeLinks then Words.Add('wekan-id:' + IntToStr(I + 1));
      Target := CardRefs.Values[Card.Get('parentId', '')];
      if IncludeParents and (Target <> '') and (Target <> IntToStr(I + 1)) then
        Words.Add('wekan-parent:' + Target);
      Links := Card.Get('cardDependencies', TJSONArray(nil));
      if IncludeLinks and (Links <> nil) then
        for J := 0 to Links.Count - 1 do
        begin
          if not (Links.Items[J] is TJSONObject) then Continue;
          Target := CardRefs.Values[Links.Objects[J].Get('cardId', '')];
          if (Target = '') or (Target = IntToStr(I + 1)) then Continue;
          Kind := Links.Objects[J].Get('type', '');
          if not MatchStr(Kind, ['related-to','blocks','is-blocked-by','fixes','is-fixed-by','duplicates','is-duplicated-by']) then
            Kind := 'related-to';
          Words.Add('wekan-link:' + Target + ',' + Kind);
        end;
      if IncludeComments and (Comments <> nil) then
      begin
        CommentRefs := TStringList.Create;
        try
          CommentRefs.CaseSensitive := True;
          for J := 0 to Comments.Count - 1 do
          begin
            Item := Comments.Objects[J];
            if (Item.Get('cardId', '') = Card.Get('_id', '')) and (Trim(Item.Get('text', '')) <> '') then
              CommentRefs.AddObject(Item.Get('_id', ''), Item);
          end;
          for J := 0 to CommentRefs.Count - 1 do
          begin
            Item := TJSONObject(CommentRefs.Objects[J]);
            Words.Add('wekan-comment:' + NoteValue(Item.Get('text', '')));
            Parent := CommentRefs.IndexOf(Item.Get('parentId', ''));
            if (Parent >= 0) and (Parent <> J) then Words.Add('wekan-reply:' + IntToStr(Parent + 1));
            if IncludePeople then
            begin
              Person := UserNames.Values[Item.Get('userId', '')];
              if Person <> '' then Words.Add('wekan-author:' + NoteValue(Person));
            end;
            if IncludeDates and (Item.Get('createdAt', '') <> '') then
              Words.Add('wekan-posted:' + NoteValue(Item.Get('createdAt', '')));
          end;
        finally CommentRefs.Free; end;
      end;
      if IncludeChecklists and (Checks <> nil) then
        for J := 0 to Checks.Count - 1 do
        begin
          Check := Checks.Objects[J];
          if Check.Get('cardId', '') <> Card.Get('_id', '') then Continue;
          Words.Add('wekan-checklist:' + NoteValue(Check.Get('title', 'Checklist')));
          if Items = nil then Continue;
          for K := 0 to Items.Count - 1 do
          begin
            Item := Items.Objects[K];
            if Item.Get('checklistId', '') <> Check.Get('_id', '') then Continue;
            Words.Add(IfThen(Item.Get('isFinished', False), 'wekan-done:', 'wekan-open:') +
              NoteValue(Item.Get('title', '')));
            if IncludeDates and (Item.Get('dueAt', '') <> '') then
              Words.Add('wekan-item-due:' + NoteValue(Item.Get('dueAt', '')));
            if IncludePeople then
            begin
              Person := UserNames.Values[Item.Get('assigneeId', '')];
              if Person <> '' then Words.Add('wekan-item-assignee:' + NoteValue(Person));
            end;
          end;
        end;
      Words.AddStrings(Tags);
      if Done and (Priority <> '') then Words.Add('pri:' + Priority);
      if Due <> '' then Words.Add('due:' + Due);
      if StartDay <> '' then Words.Add('t:' + StartDay);
      if ListTitle <> '' then Words.Add('list:' + Respace(ListTitle));
      Planning := Card.Get('scrum',TJSONObject(nil));
      CollectExportPeople(Card,UserNames,Assigned,IncludePeople);
      for Person in Assigned do Words.Add('wekan-assignee:'+MetadataValue(Person));
      if Planning<>nil then
      begin
        Sprint := SprintNames.Get(Planning.Get('sprintId',''),'');
        Sprint:=MetadataValue(Sprint);
        if Sprint<>'' then Words.Add('sprint:'+Sprint);
        ReleaseIds.Clear;
        ReleaseId:=Planning.Get('releaseId','');
        if ReleaseId<>'' then ReleaseIds.Add(ReleaseId);
        AssignedReleases:=Planning.Get('releaseIds',TJSONArray(nil));
        if AssignedReleases<>nil then
          for J:=0 to AssignedReleases.Count-1 do
          begin
            ReleaseId:=AssignedReleases.Items[J].AsString;
            if ReleaseIds.IndexOf(ReleaseId)<0 then ReleaseIds.Add(ReleaseId);
          end;
        for ReleaseId in ReleaseIds do
        begin
          Sprint:=ReleaseNames.Get(ReleaseId,'');
          Sprint:=MetadataValue(Sprint);
          if Sprint<>'' then Words.Add('release:'+Sprint);
        end;
      end;
      Title := Words[0];
      for J := 1 to Words.Count - 1 do Title := Title + ' ' + Words[J];
      Lines.Add(Title);
    end;
    Lines.LineBreak := #10;
    Result := Lines.Text;
  finally
    ReleaseIds.Free; ReleaseNames.Free; SprintNames.Free;
    CardRefs.Free; Assigned.Free; UserNames.Free;
    ClosedList.Free;
    Spaces.Free;
    Tags.Free;
    Words.Free;
    LabelNames.Free;
    ListNames.Free;
    Lines.Free;
  end;
end;

function OrgTag(const Value: string): string;
var Text, Tag: UnicodeString; I, Size: Integer; Gap: Boolean;
begin
  Text := UTF8Decode(Value);
  Tag := '';
  I := 1;
  Gap := False;
  while I <= Length(Text) do
  begin
    Size := 1;
    if TCharacter.IsSurrogatePair(Text, I) then Size := 2;
    if (Text[I] in ['_','@','#','%']) or
      TCharacter.IsLetter(Text, I) or TCharacter.IsNumber(Text, I) then
    begin
      if Gap then Tag := Tag + '_';
      Tag := Tag + Copy(Text, I, Size);
      Gap := False;
    end else Gap := True;
    Inc(I, Size);
  end;
  while (Tag <> '') and (Tag[1] = '_') do Delete(Tag, 1, 1);
  while (Tag <> '') and (Tag[Length(Tag)] = '_') do SetLength(Tag, Length(Tag) - 1);
  Result := UTF8Encode(Tag);
end;

function OrgStamp(const Value: string; Active: Boolean; const Repeater: string = ''): string;
const Days: array[1..7] of string = ('Sun','Mon','Tue','Wed','Thu','Fri','Sat');
var At: TDateTime; Clock: string;
begin
  Result := '';
  if not TryISO8601ToDate(Value, At, True) then Exit;
  Result := FormatDateTime('yyyy-mm-dd', At) + ' ' + Days[DayOfWeek(At)];
  Clock := FormatDateTime('hh":"nn', At);
  if Clock <> '00:00' then Result := Result + ' ' + Clock;
  if Repeater <> '' then Result := Result + ' ' + Repeater;
  if Active then Result := '<' + Result + '>' else Result := '[' + Result + ']';
end;

function OrgModeBoard(Board: TJSONObject; IncludePeople: Boolean): string;
var Lines, ListNames, LabelNames, ListTitles, ReleaseIds, UserNames, Assigned: TStringList;
  Spaces, ClosedList, PropertySeparators: TRegExpr;
  Lists, Cards, CardLabels, Checklists, Items, Fields, Values, Options: TJSONArray;
  Card, Checklist, Item, Field, Entry, Settings, SprintNames, ReleaseNames: TJSONObject;
  Value: TJSONData;
  ListTitle, Title, Tag, Tags, Priority, State, Plan, Stamp, Repeater, Description, Line, Name, FieldText: string;
  I, J, K, N, L, FirstItem, PropertyStart: Integer;
  Done: Boolean;

  function OneLine(const Text: string; const Fallback: string = ''): string;
  begin
    Result := Trim(Spaces.Replace(Text, ' '));
    if Result = '' then Result := Fallback;
  end;

  procedure AddPlan(const Kind, Date: string);
  begin
    if Date = '' then Exit;
    if Plan <> '' then Plan := Plan + ' ';
    Plan := Plan + Kind + ': ' + Date;
  end;

begin
  UserNames := TStringList.Create;
  Assigned := TStringList.Create;
  Lines := TStringList.Create;
  ListNames := TStringList.Create;
  LabelNames := TStringList.Create;
  ListTitles := TStringList.Create;
  Spaces := TRegExpr.Create('(' + WhiteSpace + ')+');
  ClosedList := TRegExpr.Create(TerminalList);
  PropertySeparators := TRegExpr.Create('(' + WhiteSpace + '|:)+');
  SprintNames := ExportSprintNames(Board);
  ReleaseNames:=ExportTextReleaseNames(Board);
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  try
    UserNames.CaseSensitive := True;
    Assigned.CaseSensitive := True;
    if IncludePeople then IndexNames(UserNames, Board.Arrays['users'], 'username');
    ListNames.CaseSensitive := True;
    LabelNames.CaseSensitive := True;
    ListTitles.CaseSensitive := True;
    Lists := Board.Arrays['lists'];
    Cards := Board.Arrays['cards'];
    Checklists := Board.Arrays['checklists'];
    Items := Board.Arrays['checklistItems'];
    Fields := Board.Arrays['customFields'];
    IndexNames(ListNames, Lists, 'title');
    IndexNames(LabelNames, Board.Get('labels', TJSONArray(nil)), 'name');
    for I := 0 to Lists.Count - 1 do
    begin
      Item := Lists.Objects[I];
      Title := Item.Get('title', '');
      if not Item.Get('archived', False) and (ListTitles.IndexOf(Title) < 0) then ListTitles.Add(Title);
    end;
    Lines.Add('#+TITLE: ' + OneLine(Board.Get('title', '')));
    Lines.Add('#+TODO: TODO | DONE');
    Lines.Add('');
    for I := 0 to ListTitles.Count do
    begin
      ListTitle := '';
      if I < ListTitles.Count then
      begin
        ListTitle := ListTitles[I];
        Lines.Add('* ' + OneLine(ListTitle, 'List'));
      end;
      for J := 0 to Cards.Count - 1 do
      begin
        Card := Cards.Objects[J];
        if Card.Get('archived', False) then Continue;
        L := ListNames.IndexOfName(Card.Get('listId', ''));
        if L < 0 then
        begin
          if I < ListTitles.Count then Continue;
        end else if (I = ListTitles.Count) or (ListNames.ValueFromIndex[L] <> ListTitle) then Continue;
        Done := ClosedList.Exec(ListTitle);
        Priority := '';
        Tags := '';
        CardLabels := Card.Get('labelIds', TJSONArray(nil));
        if CardLabels <> nil then
          for K := 0 to CardLabels.Count - 1 do
          begin
            Tag := LabelNames.Values[CardLabels.Strings[K]];
            if Tag = 'done' then Done := True
            else if (Length(Tag) = 10) and (Copy(Tag, 1, 9) = 'priority:') and (Tag[10] in ['A'..'Z','0'..'9']) then
            begin
              if Priority = '' then Priority := '[#' + Tag[10] + '] ';
            end else
            begin
              Tag := OrgTag(Tag);
              if Tag <> '' then Tags := Tags + ':' + Tag;
            end;
          end;
        if Tags <> '' then Tags := ' ' + Tags + ':';
        State := 'TODO';
        if Done then State := 'DONE';
        Lines.Add('** ' + State + ' ' + Priority + OneLine(Card.Get('title', ''), 'Untitled') + Tags);

        Repeater := '';
        if not Done then
          case Card.Get('recurrenceInterval', '') of
            'daily': Repeater := '+1d';
            'weekly': Repeater := '+1w';
            'monthly': Repeater := '+1m';
          end;
        Plan := '';
        if Card.Get('dueAt','')='' then
          AddPlan('SCHEDULED', OrgStamp(Card.Get('startAt',''), True, Repeater))
        else AddPlan('SCHEDULED', OrgStamp(Card.Get('startAt',''), True));
        AddPlan('DEADLINE', OrgStamp(Card.Get('dueAt',''), True, Repeater));
        if Done then AddPlan('CLOSED', OrgStamp(Card.Get('endAt',''), False));
        if Plan <> '' then Lines.Add('   ' + Plan);
        PropertyStart := Lines.Count;
        CollectExportPeople(Card, UserNames, Assigned, IncludePeople);
        for K := 0 to Assigned.Count - 1 do
          Lines.Add('   :ASSIGNEE' + IfThen(K > 0, '+', '') + ': ' + OneLine(Assigned[K]));
        Stamp := OrgStamp(Card.Get('createdAt', ''), False);
        if Stamp <> '' then Lines.Add('   :CREATED:  ' + Stamp);
        Values := Card.Get('customFields', TJSONArray(nil));
        if Values <> nil then
          for K := 0 to Values.Count - 1 do
          begin
            Entry := Values.Objects[K];
            Value := Entry.Find('value');
            if (Value = nil) or (Value.JSONType in [jtNull, jtObject]) then Continue;
            for N := 0 to Fields.Count - 1 do
            begin
              Field := Fields.Objects[N];
              if Field.Get('_id','') <> Entry.Get('_id','') then Continue;
              Name := PropertySeparators.Replace(Trim(Field.Get('name','')), '_');
              if SameText(Name, 'ASSIGNEE') or SameText(Name, 'ASSIGNEE+') then Name := 'CUSTOM_' + Name;
              if (Name = '') or SameText(Name, 'CREATED') or SameText(Name, 'ID') or SameText(Name, 'CUSTOM_ID') then Break;
              Settings := Field.Get('settings', TJSONObject(nil));
              Options := nil;
              if Settings <> nil then Options := Settings.Get('dropdownItems', TJSONArray(nil));
              if Field.Get('type','') = 'dropdownMultiSelect' then
              begin
                if not (Value is TJSONArray) then Break;
                FieldText := '';
                for L := 0 to Value.Count - 1 do
                begin
                  if L > 0 then FieldText := FieldText + ', ';
                  FieldText := FieldText + ExportFieldValue(Value.Items[L], Options);
                end;
              end else
              begin
                if Value is TJSONArray then Break;
                FieldText := ExportFieldValue(Value, Options);
              end;
              FieldText := OneLine(FieldText);
              if FieldText <> '' then Lines.Add('   :' + Name + ': ' + FieldText);
              Break;
            end;
          end;
        if Lines.Count > PropertyStart then
        begin
          Lines.Insert(PropertyStart, '   :PROPERTIES:');
          Lines.Add('   :END:');
        end;
        Description := Card.Get('description','');
        if Description <> '' then
        begin
          Description := StringReplace(Description, #13#10, #10, [rfReplaceAll]);
          Description := StringReplace(Description, #13, #10, [rfReplaceAll]);
          for Line in Description.Split([#10]) do
            if Line = '' then Lines.Add('') else Lines.Add('   ' + Line);
        end;
        AddTextPlanning(Lines,Card,SprintNames,ReleaseNames,ReleaseIds,'   ');
        for K := 0 to Checklists.Count - 1 do
        begin
          Checklist := Checklists.Objects[K];
          if Checklist.Get('cardId','') <> Card.Get('_id','') then Continue;
          FirstItem := Lines.Count;
          for N := 0 to Items.Count - 1 do
          begin
            Item := Items.Objects[N];
            if Item.Get('checklistId','') <> Checklist.Get('_id','') then Continue;
            State := 'TODO';
            if Item.Get('isFinished', False) then State := 'DONE';
            Lines.Add('**** ' + State + ' ' + OneLine(Item.Get('title',''), 'Item'));
          end;
          if Lines.Count > FirstItem then
            Lines.Insert(FirstItem, '*** ' + OneLine(Checklist.Get('title',''), 'Checklist'));
        end;
      end;
    end;
    Lines.LineBreak := #10;
    Result := Lines.Text;
  finally
    Assigned.Free; UserNames.Free;
    ReleaseIds.Free; ReleaseNames.Free; SprintNames.Free;
    PropertySeparators.Free;
    ClosedList.Free;
    Spaces.Free;
    ListTitles.Free;
    LabelNames.Free;
    ListNames.Free;
    Lines.Free;
  end;
end;

function NullboardExport(Board: TJSONObject; const CreatedAt: string; IncludePeople:Boolean): string;
var Output, List, Card, Check, Item, SprintNames, ReleaseNames: TJSONObject;
  Lists, Cards, Labels, Checklists, Items, Notes, OutputLists, CardLabels, Fallback, Definitions: TJSONArray;
  UserNames, ListNotes, LabelNames, PlanningLines, ReleaseIds: TStringList;
  FoldLines, TrimEdges, TrimEnd: TRegExpr;
  At: TDateTime;
  Id: Int64;
  I, J, K, Index: Integer;
  Title, Text, Description, Block, Name, Box, Line: string;
  Raw: Boolean;

  function AddList(const ListTitle: string): TJSONArray;
  begin
    Result := TJSONArray.Create;
    OutputLists.Add(TJSONObject.Create(['title', ListTitle, 'notes', Result]));
  end;

begin
  Id := 0;
  if TryISO8601ToDate(CreatedAt, At, True) then
    Id := DateTimeToUnix(At, True) * 1000 + MilliSecondOf(At);
  if Id <= 0 then
  begin
    At := Now;
    Id := DateTimeToUnix(At, False) * 1000 + MilliSecondOf(At);
  end;
  Title := Board.Get('title', '');
  if Title = '' then Title := 'WeKan board';
  OutputLists := TJSONArray.Create;
  Output := TJSONObject.Create(['format', 20190412, 'id', Id, 'revision', 1, 'title', Title, 'lists', OutputLists]);
  UserNames:=TStringList.Create; UserNames.CaseSensitive:=True;
  ListNotes := TStringList.Create;
  LabelNames := TStringList.Create;
  FoldLines := TRegExpr.Create('(' + WhiteSpace + ')*[\r\n]+(' + WhiteSpace + ')*');
  TrimEdges := TRegExpr.Create('^(' + WhiteSpace + ')+|(' + WhiteSpace + ')+$');
  TrimEnd := TRegExpr.Create('(' + WhiteSpace + ')+$');
  SprintNames := ExportSprintNames(Board);
  ReleaseNames:=ExportTextReleaseNames(Board);
  PlanningLines:=TStringList.Create;
  ReleaseIds:=TStringList.Create; ReleaseIds.CaseSensitive:=True;
  try
    if IncludePeople then IndexNames(UserNames,Board.Arrays['users'],'username');
    ListNotes.CaseSensitive := True;
    LabelNames.CaseSensitive := True;
    Lists := Board.Arrays['lists'];
    Cards := Board.Arrays['cards'];
    Labels := Board.Get('labels', TJSONArray(nil));
    Definitions := Board.Get('customFields', TJSONArray(nil));
    Checklists := Board.Arrays['checklists'];
    Items := Board.Arrays['checklistItems'];
    IndexNames(LabelNames, Labels, 'name');
    for I := 0 to Lists.Count - 1 do
    begin
      List := Lists.Objects[I];
      if not List.Get('archived', False) then
        ListNotes.AddObject(List.Get('_id', ''), AddList(List.Get('title', '')));
    end;
    Fallback := nil;
    for I := 0 to Cards.Count - 1 do
    begin
      Card := Cards.Objects[I];
      if Card.Get('archived', False) then Continue;
      Index := ListNotes.IndexOf(Card.Get('listId', ''));
      if Index >= 0 then Notes := TJSONArray(ListNotes.Objects[Index])
      else
      begin
        if Fallback = nil then Fallback := AddList('List');
        Notes := Fallback;
      end;
      Title := TrimEdges.Replace(FoldLines.Replace(Card.Get('title', ''), ' '), '');
      if Title = '' then Title := 'Untitled';
      Description := TrimEnd.Replace(OutlineCardBody(Card, Definitions), '');
      Text := Title;
      if Description <> '' then Text := Text + #10 + Description;
      PlanningLines.Clear;
      AddTextPlanning(PlanningLines,Card,SprintNames,ReleaseNames,ReleaseIds,'');
      for Line in PlanningLines do Text:=Text+#10+Line;
      for J := 0 to Checklists.Count - 1 do
      begin
        Check := Checklists.Objects[J];
        if Check.Get('cardId', '') <> Card.Get('_id', '') then Continue;
        Block := '';
        for K := 0 to Items.Count - 1 do
        begin
          Item := Items.Objects[K];
          if Item.Get('checklistId', '') <> Check.Get('_id', '') then Continue;
          Box := ' ';
          if Item.Get('isFinished', False) then Box := 'x';
          Block := Block + #10 + '[' + Box + '] ' + TrimEdges.Replace(Item.Get('title', ''), '');
        end;
        if Block = '' then Continue;
        Name := TrimEdges.Replace(Check.Get('title', ''), '');
        if Name = '' then Name := 'Checklist';
        if Text = Title then Text := Text + #10 else Text := Text + #10#10;
        Text := Text + Name + Block;
      end;
      Raw := False;
      CardLabels := Card.Get('labelIds', TJSONArray(nil));
      if CardLabels <> nil then
        for J := 0 to CardLabels.Count - 1 do
          if LabelNames.Values[CardLabels.Strings[J]] = 'raw' then
          begin
            Raw := True;
            Break;
          end;
      Notes.Add(TJSONObject.Create(['text', Text, 'raw', Raw, 'min', False]));
      WriteBoardAssignees(Card,Notes.Objects[Notes.Count-1],UserNames);
    end;
    Result := Output.FormatJSON(AsCompressedJSON) + #10;
  finally
    PlanningLines.Free; ReleaseIds.Free; ReleaseNames.Free; SprintNames.Free;
    TrimEnd.Free;
    TrimEdges.Free;
    FoldLines.Free;
    LabelNames.Free;
    UserNames.Free; ListNotes.Free;
    Output.Free;
  end;
end;

end.
