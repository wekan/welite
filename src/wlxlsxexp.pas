unit wlxlsxexp;
{$mode objfpc}{$H+}{$modeswitch nestedprocvars}{$CODEPAGE UTF8}

interface
uses Classes, Types, fpjson, wlexploc;
type
  TAttachmentPreview = function(Attachment: TJSONObject; Output: TStream; out Size: TPoint): Boolean is nested;
procedure WriteBoardDocument(Output: TStream; Board: TJSONObject; const Fields: string; Scoped: Boolean; OtherCards: TJSONArray; const LaneId, ListId: string; Preview: TAttachmentPreview; SingleCard, AsPdf: Boolean; Report: TJSONArray = nil; const ReportSheet: string = 'Time'; ReportHeading: Integer = 0; MassBoards:TJSONArray = nil; ReportNotes:TJSONArray = nil; Locale:TExportLocale = nil);
function ReportSheetName(const Title: string): string;
procedure WriteMondayDocument(Output:TStream; Board:TJSONObject);
procedure WriteBusinessmapDocument(Output:TStream; Board:TJSONObject);
procedure WriteTeamworkDocument(Output:TStream; Board:TJSONObject);
procedure WriteWrikeDocument(Output:TStream; Board,Workflow:TJSONObject);
procedure WritePlannerDocument(Output: TStream; Board: TJSONObject);

implementation
uses wltransf, SysUtils, StrUtils, DateUtils, Math, RegExpr, Contnrs, zipper, wlcsvexp, wlselect, wlpdfexp, wlwrike, wlcolors, wlcase, wloutlineexp;

const
  MainNs = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  OfficeRel = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  DrawingNs = 'http://schemas.openxmlformats.org/drawingml/2006/spreadsheetDrawing';
  DrawingMainNs = 'http://schemas.openxmlformats.org/drawingml/2006/main';
  PackageRel = 'http://schemas.openxmlformats.org/package/2006/relationships';

type
  TSheetWriter = class
    Locale: TExportLocale;
    Output: TStream;
    Pdf: TPdfCardWriter;
    Head: TBoardRow;
    RowNumber: Integer;
    BoardTitle: string;
    CardDetails, ShowPoker, ShowStickers, ShowLocations: Boolean;
    Checklists, Items, Comments, Attachments, Subtasks, UsersById, Dependencies, CardsById: TFPHashObjectList;
    LaneRows, ListRows: TJSONArray;
    CurrentLane, NextLane, NextList: Integer;
    LaneScoped: Boolean;
    PageBreaks, ImageAnchors, ImageRelationships: TStringList;
    Zip: TZipper;
    Streams: TList;
    Preview: TAttachmentPreview;
    HasCard: Boolean;
    ShowLaneHeadings, ShowListHeadings: Boolean;
    procedure AddImage(Attachment: TJSONObject);
    procedure WriteHeading(const Text: string);
    procedure GroupHeadings(Card: TJSONObject);
    procedure LaneHeading(Position: Integer);
    procedure ListHeading(Position: Integer; Empty: Boolean);
    procedure FinishGroupHeadings;
    procedure EmptyListsBefore(Position: Integer);
    procedure PrintSetup;
    procedure Line(const Xml: string);
    procedure TableRow(const Row: TBoardRow; Heading: Boolean = False; LabelFirst: Boolean = False);
    destructor Destroy; override;
    procedure DetailRows(Card: TJSONObject);
    procedure Add(const Row: TBoardRow; Card: TJSONObject);
  end;

function XmlText(const Value: string): string;
var I, N: Integer; Ch: Char;
begin
  Result := '';
  N := Length(Value);
  if N > 32767 then
  begin
    N := 32767;
    while (Ord(Value[N + 1]) and $C0) = $80 do Dec(N);
  end;
  for I := 1 to N do
  begin
    Ch := Value[I];
    case Ch of
      '&': Result := Result + '&amp;';
      '<': Result := Result + '&lt;';
      '>': Result := Result + '&gt;';
      #13: Result := Result + '&#13;';
    else
      if Ch in [#9, #10, #32..#255] then Result := Result + Ch;
    end;
  end;
end;

function ReportSheetName(const Title: string): string;
var Name: UnicodeString; I: Integer;
begin
  Name := UTF8Decode(Title);
  for I := 1 to Length(Name) do
    if (Ord(Name[I]) < 32) or (Pos(Name[I], UnicodeString('\/?*[]:')) > 0) then Name[I] := ' ';
  Name := Trim(Copy(Name, 1, 31));
  if (Name <> '') and (Ord(Name[Length(Name)]) >= $D800) and (Ord(Name[Length(Name)]) <= $DBFF) then
    SetLength(Name, Length(Name) - 1);
  while (Name <> '') and (Name[1] = #39) do Name := Trim(Copy(Name, 2, MaxInt));
  while (Name <> '') and (Name[Length(Name)] = #39) do Name := Trim(Copy(Name, 1, Length(Name) - 1));
  if Name = '' then Name := 'Report';
  Result := XmlText(UTF8Encode(Name));
end;


function ColumnName(Index: Integer): string;
begin
  Result := '';
  Inc(Index);
  while Index > 0 do
  begin
    Dec(Index);
    Result := Chr(Ord('A') + (Index mod 26)) + Result;
    Index := Index div 26;
  end;
end;

procedure TSheetWriter.Line(const Xml: string);
begin
  if Xml <> '' then Output.WriteBuffer(Xml[1], Length(Xml));
end;

procedure TSheetWriter.TableRow(const Row: TBoardRow; Heading, LabelFirst: Boolean);
var I: Integer; Ref, Text, Style: string; N: Double; Fmt: TFormatSettings;
begin
  if Pdf <> nil then
  begin
    Pdf.WriteRow(Row, Heading);
    Exit;
  end;
  Inc(RowNumber);
  if (RowNumber > 1048576) or (Length(Row) > 16384) then raise Exception.Create('Excel worksheet is too large');
  Line('<row r="' + IntToStr(RowNumber) + '">');
  Fmt := DefaultFormatSettings;
  Fmt.DecimalSeparator := '.';
  for I := 0 to High(Row) do
  begin
    Ref := ColumnName(I) + IntToStr(RowNumber);
    Text := Row[I].Text;
    if Heading then Style := ' s="1"'
    else if LabelFirst and (I = 0) then Style := ' s="2"'
    else Style := ' s="3"';
    if not Row[I].LiteralText and TryStrToFloat(Text, N, Fmt) then
      Line('<c r="' + Ref + '"' + Style + '><v>' + XmlText(Text) + '</v></c>')
    else if not Row[I].LiteralText and ((Text = 'true') or (Text = 'false')) then
      Line('<c r="' + Ref + '"' + Style + ' t="b"><v>' + IntToStr(Ord(Text = 'true')) + '</v></c>')
    else
      Line('<c r="' + Ref + '"' + Style + ' t="inlineStr"><is><t xml:space="preserve">' + XmlText(Text) + '</t></is></c>');
  end;
  Line('</row>');
end;

procedure GroupEntry(Groups: TFPHashObjectList; const Id: string; Entry: TJSONObject);
var Group: TFPList;
begin
  if Id = '' then Exit;
  Group := TFPList(Groups.Find(Id));
  if Group = nil then
  begin
    Group := TFPList.Create;
    Groups.Add(Id, Group);
  end;
  if Group.IndexOf(Entry) < 0 then Group.Add(Entry);
end;

function GroupRows(Board: TJSONObject; const Source, Key: string): TFPHashObjectList;
var Rows: TJSONArray; Entry: TJSONObject; I: Integer;
begin
  Result := TFPHashObjectList.Create(True);
  try
    Rows := Board.Arrays[Source];
    for I := 0 to Rows.Count - 1 do
    begin
      Entry := Rows.Objects[I];
      GroupEntry(Result, Entry.Get(Key, ''), Entry);
    end;
  except
    Result.Free;
    raise;
  end;
end;

procedure GroupSubtasks(Groups: TFPHashObjectList; Cards: TJSONArray);
var I, J: Integer; Card: TJSONObject; Parents: TJSONData;
begin
  if Cards = nil then Exit;
  for I := 0 to Cards.Count - 1 do
  begin
    Card := Cards.Objects[I];
    if Card.Get('archived', False) or (Card.Get('linkedId', '') <> '') or
      (Card.Get('deletedAt', '') <> '') then Continue;
    GroupEntry(Groups, Card.Get('parentId', ''), Card);
    Parents := Card.Find('parentIds');
    if Parents is TJSONArray then
      for J := 0 to Parents.Count - 1 do
        if Parents.Items[J] is TJSONString then GroupEntry(Groups, Parents.Items[J].AsString, Card);
  end;
end;

destructor TSheetWriter.Destroy;
begin
  Pdf.Free;
  ImageRelationships.Free;
  ImageAnchors.Free;
  PageBreaks.Free;
  CardsById.Free;
  Dependencies.Free;
  UsersById.Free;
  Subtasks.Free;
  Attachments.Free;
  Comments.Free;
  Items.Free;
  Checklists.Free;
  inherited Destroy;
end;

procedure TSheetWriter.AddImage(Attachment: TJSONObject);
var Picture: TMemoryStream; Size: TPoint; Id, Filename: string;
  Fmt: TFormatSettings;
begin
  if not Assigned(Preview) then Exit;
  Picture := TMemoryStream.Create;
  try
    if not Preview(Attachment, Picture, Size) then Exit;
    if Pdf <> nil then
    begin
      Pdf.WriteImage(Picture, Size);
      Exit;
    end;
    Id := IntToStr(ImageAnchors.Count + 1);
    Filename := 'image' + Id + '.png';
    Zip.Entries.AddFileEntry(Picture, 'xl/media/' + Filename);
    Streams.Add(Picture);
    Picture := nil;
    ImageRelationships.Add('<Relationship Id="rId' + Id + '" Type="' + OfficeRel +
      '/image" Target="../media/' + Filename + '"/>');
    ImageAnchors.Add('<xdr:oneCellAnchor><xdr:from><xdr:col>1</xdr:col><xdr:colOff>0</xdr:colOff>' +
      '<xdr:row>' + IntToStr(RowNumber) + '</xdr:row><xdr:rowOff>0</xdr:rowOff></xdr:from>' +
      '<xdr:ext cx="' + IntToStr(Size.X * 9525) + '" cy="' + IntToStr(Size.Y * 9525) + '"/>' +
      '<xdr:pic><xdr:nvPicPr><xdr:cNvPr id="' + Id + '" name="Attachment ' + Id + '"/><xdr:cNvPicPr/></xdr:nvPicPr>' +
      '<xdr:blipFill><a:blip r:embed="rId' + Id + '"/><a:stretch><a:fillRect/></a:stretch></xdr:blipFill>' +
      '<xdr:spPr><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></xdr:spPr></xdr:pic><xdr:clientData/></xdr:oneCellAnchor>');
    Inc(RowNumber);
    Fmt := DefaultFormatSettings;
    Fmt.DecimalSeparator := '.';
    Line('<row r="' + IntToStr(RowNumber) + '" ht="' + FloatToStr(Size.Y * 0.75, Fmt) + '" customHeight="1"/>');
  finally
    Picture.Free;
  end;
end;

function LocalDate(Locale: TExportLocale; const Value: string): string;
begin
  if Locale = nil then Result := Value else Result := Locale.DateText(Value);
end;

function LocalCaption(Locale: TExportLocale; const Key, Fallback: string): string;
begin
  if Locale = nil then Result := Fallback else Result := Locale.Caption(Key, Fallback);
end;

procedure TSheetWriter.DetailRows(Card: TJSONObject);
var Pair: TBoardRow; CardId, State, Author, Created, Name: string; Group, Children: TFPList;
  Entry, Child, User: TJSONObject; Data: TJSONData; I, J: Integer;

  procedure AddDetail(const Caption, Value: string; LiteralText: Boolean = True);
  begin
    Pair[0].Text := Caption;
    Pair[1].Text := Value;
    Pair[1].LiteralText := LiteralText;
    TableRow(Pair, False, True);
  end;

  function UserName(const Id: string): string;
  begin
    Result := Id;
    User := TJSONObject(UsersById.Find(Id));
    if User <> nil then Result := User.Get('username', Id);
  end;

  procedure AddValue(Obj: TJSONObject; const Key, Caption: string);
  var Value: TJSONData;
  begin
    Value := Obj.Find(Key);
    if (Value <> nil) and (Value.JSONType in [jtString, jtNumber, jtBoolean]) and
      (Value.AsString <> '') then AddDetail(Caption, Value.AsString, Value.JSONType = jtString);
  end;


begin
  SetLength(Pair, 2);
  Pair[0].LiteralText := True;
  Pair[1].LiteralText := True;
  CardId := Card.Get('_id', '');
  if Checklists <> nil then
  begin
    Group := TFPList(Checklists.Find(CardId));
    if Group <> nil then
      for I := 0 to Group.Count - 1 do
      begin
        Entry := TJSONObject(Group[I]);
        AddDetail(LocalCaption(Locale, 'checklist', 'Checklist'), Entry.Get('title', ''));
        Children := TFPList(Items.Find(Entry.Get('_id', '')));
        if Children <> nil then
          for J := 0 to Children.Count - 1 do
          begin
            Child := TJSONObject(Children[J]);
            State := '[ ] ';
            if Child.Get('isFinished', False) or (Child.Get('isFinished', 0) = 1) then State := '[x] ';
            AddDetail('', State + Child.Get('title', ''));
          end;
      end;
  end;
  if Subtasks <> nil then
  begin
    Group := TFPList(Subtasks.Find(CardId));
    if Group <> nil then
      for I := 0 to Group.Count - 1 do
      begin
        Entry := TJSONObject(Group[I]);
        State := '[ ] ';
        if Entry.Get('dueComplete', False) or (Entry.Get('dueComplete', 0) = 1) then State := '[x] ';
        AddDetail('Subtask', State + Entry.Get('title', ''));
      end;
  end;
  if Comments <> nil then
  begin
    Group := TFPList(Comments.Find(CardId));
    if Group <> nil then
      for I := 0 to Group.Count - 1 do
      begin
        Entry := TJSONObject(Group[I]);
        Author := UserName(Entry.Get('userId', ''));
        Created := Entry.Get('createdAt', '');
        AddDetail(LocalCaption(Locale, 'comment', 'Comment'), ExportPlainDescription(Entry.Get('text', '')));
        if Author <> '' then AddDetail('Author', Author);
        if Created <> '' then AddDetail(LocalCaption(Locale, 'createdAt', 'Created at'), LocalDate(Locale, Created));
      end;
  end;
  if Attachments <> nil then
  begin
    Group := TFPList(Attachments.Find(CardId));
    if Group <> nil then
      for I := 0 to Group.Count - 1 do
      begin
        Entry := TJSONObject(Group[I]);
        AddValue(Entry, 'name', 'Attachment');
        AddValue(Entry, 'type', 'File type');
        AddValue(Entry, 'size', 'Size (bytes)');
        Created := Entry.Get('uploadedAt', '');
        if Created = '' then Created := Entry.Get('uploadedAtOstrio', '');
        if Created = '' then Created := Entry.Get('createdAt', '');
        if Created <> '' then AddDetail(LocalCaption(Locale, 'export-card-attachment-uploaded-at', 'Uploaded at'), LocalDate(Locale, Created));
        Author := UserName(Entry.Get('userId', ''));
        if Author <> '' then AddDetail(LocalCaption(Locale, 'export-card-attachment-uploaded-by', 'Uploader'), Author);
        AddImage(Entry);
      end;
  end;
  if Dependencies <> nil then
  begin
    Group := TFPList(Dependencies.Find(CardId));
    if Group <> nil then
      for I := 0 to Group.Count - 1 do
      begin
        Entry := TJSONObject(Group[I]);
        Child := TJSONObject(CardsById.Find(Entry.Get('targetCardId', '')));
        if Child = nil then Continue;
        AddValue(Child, 'title', 'Dependency');
        AddValue(Entry, 'type', 'Relationship');
      end;
  end;
  if ShowPoker then
  begin
    Data := Card.Find('poker');
    if Data is TJSONObject then
    begin
      AddValue(TJSONObject(Data), 'question', 'Planning Poker');
      AddValue(TJSONObject(Data), 'estimation', 'Estimation');
    end;
  end;
  if ShowStickers then
  begin
    Data := Card.Find('stickers');
    if Data is TJSONArray then
      for I := 0 to Data.Count - 1 do
        if Data.Items[I] is TJSONObject then
        begin
          Entry := TJSONObject(Data.Items[I]);
          Name := Entry.Get('name', '');
          if Name = '' then Name := Entry.Get('icon', '');
          if Name <> '' then AddDetail('Sticker', Name);
        end;
  end;
  if ShowLocations then
  begin
    Data := Card.Find('locations');
    if (Data is TJSONArray) and (Data.Count > 0) then
    begin
      for I := 0 to Data.Count - 1 do
        if Data.Items[I] is TJSONObject then
        begin
          Entry := TJSONObject(Data.Items[I]);
          AddValue(Entry, 'name', 'Location');
          AddValue(Entry, 'address', 'Address');
          AddValue(Entry, 'latitude', 'Latitude');
          AddValue(Entry, 'longitude', 'Longitude');
        end;
    end
    else
    begin
      AddValue(Card, 'locationName', 'Location');
      AddValue(Card, 'locationAddress', 'Address');
      AddValue(Card, 'locationLatitude', 'Latitude');
      AddValue(Card, 'locationLongitude', 'Longitude');
    end;
  end;
end;

function PositionOf(Rows: TJSONArray; const Id: string): Integer;
var I: Integer;
begin
  for I := 0 to Rows.Count - 1 do
    if Rows.Objects[I].Get('_id', '') = Id then Exit(I);
  Result := Rows.Count;
end;

function TitleOf(Rows: TJSONArray; const Id: string): string;
var Position: Integer;
begin
  Position := PositionOf(Rows, Id);
  if Position < Rows.Count then Result := Rows.Objects[Position].Get('title', '') else Result := '';
end;

procedure TSheetWriter.WriteHeading(const Text: string);
var Row: TBoardRow;
begin
  SetLength(Row, 1);
  Row[0].Text := Text;
  Row[0].LiteralText := True;
  TableRow(Row, True);
end;

procedure TSheetWriter.LaneHeading(Position: Integer);
var Lane: TJSONObject;
begin
  if Position >= LaneRows.Count then Exit;
  Lane := LaneRows.Objects[Position];
  if not ShowLaneHeadings or Lane.Get('archived', False) or
    (Lane.Get('type', '') = 'template-swimlane') then Exit;
  WriteHeading(LocalCaption(Locale, 'swimlane', 'Swimlane') + ': ' + Lane.Get('title', ''));
end;

procedure TSheetWriter.ListHeading(Position: Integer; Empty: Boolean);
var List, Lane: TJSONObject; Home: string;
begin
  if not ShowListHeadings or (Position >= ListRows.Count) then Exit;
  List := ListRows.Objects[Position];
  if List.Get('archived', False) then Exit;
  if Empty then
  begin
    if CurrentLane >= LaneRows.Count then Exit;
    Lane := LaneRows.Objects[CurrentLane];
    if Lane.Get('archived', False) or (Lane.Get('type', '') = 'template-swimlane') then Exit;
    Home := List.Get('swimlaneId', '');
    if (Home <> '') and (Home <> Lane.Get('_id', '')) then Exit;
  end;
  WriteHeading(LocalCaption(Locale, 'list', 'List') + ': ' + List.Get('title', ''));
end;

procedure TSheetWriter.EmptyListsBefore(Position: Integer);
begin
  while NextList < Position do
  begin
    ListHeading(NextList, True);
    Inc(NextList);
  end;
end;

procedure TSheetWriter.GroupHeadings(Card: TJSONObject);
var Lane, List: Integer;
begin
  if not ShowListHeadings then Exit;
  Lane := PositionOf(LaneRows, Card.Get('swimlaneId', ''));
  List := PositionOf(ListRows, Card.Get('listId', ''));
  if Lane <> CurrentLane then
  begin
    if CurrentLane >= 0 then EmptyListsBefore(ListRows.Count);
    while ShowLaneHeadings and (NextLane < Lane) do
    begin
      CurrentLane := NextLane;
      LaneHeading(NextLane);
      NextList := 0;
      EmptyListsBefore(ListRows.Count);
      Inc(NextLane);
    end;
    CurrentLane := Lane;
    LaneHeading(Lane);
    NextLane := Lane + 1;
    NextList := 0;
  end;
  EmptyListsBefore(List);
  if NextList = List then
  begin
    ListHeading(List, False);
    Inc(NextList);
  end;
end;

procedure TSheetWriter.FinishGroupHeadings;
begin
  if not ShowListHeadings then Exit;
  if (CurrentLane >= 0) and (CurrentLane < LaneRows.Count) then EmptyListsBefore(ListRows.Count);
  if LaneScoped then Exit;
  while ShowLaneHeadings and (NextLane < LaneRows.Count) do
  begin
    CurrentLane := NextLane;
    LaneHeading(NextLane);
    NextList := 0;
    EmptyListsBefore(ListRows.Count);
    Inc(NextLane);
  end;
end;

procedure TSheetWriter.PrintSetup;
var Boundary: string;
begin
  Line('<pageMargins left="0.3" right="0.3" top="0.5" bottom="0.5" header="0.2" footer="0.2"/>' +
    '<pageSetup paperSize="9" orientation="portrait"/>');
  if PageBreaks.Count = 0 then Exit;
  Line('<rowBreaks count="' + IntToStr(PageBreaks.Count) +
    '" manualBreakCount="' + IntToStr(PageBreaks.Count) + '">');
  for Boundary in PageBreaks do
    Line('<brk id="' + Boundary + '" min="0" max="16383" man="1"/>');
  Line('</rowBreaks>');
end;

procedure TSheetWriter.Add(const Row: TBoardRow; Card: TJSONObject);
var Pair: TBoardRow; I: Integer;
begin
  if not CardDetails then begin TableRow(Row, RowNumber = 0); Exit; end;
  if Card = nil then begin Head := Copy(Row); Exit; end;
  if HasCard then
  begin
    if Pdf <> nil then Pdf.NewPage else PageBreaks.Add(IntToStr(RowNumber));
  end;
  HasCard := True;
  GroupHeadings(Card);
  SetLength(Pair, 2);
  for I := 0 to High(Row) do
  begin
    Pair[0] := Head[I];
    Pair[1] := Row[I];
    TableRow(Pair, I = 0, True);
    if (I = 0) and (BoardTitle <> '') then
    begin
      Pair[0].Text := LocalCaption(Locale, 'board', 'Board');
      Pair[1].Text := BoardTitle;
      Pair[0].LiteralText := True;
      Pair[1].LiteralText := True;
      TableRow(Pair, False, True);
    end;
  end;
  DetailRows(Card);
  TableRow(nil);
end;

procedure WriteBoardDocument(Output: TStream; Board: TJSONObject; const Fields: string; Scoped: Boolean; OtherCards: TJSONArray; const LaneId, ListId: string; Preview: TAttachmentPreview; SingleCard, AsPdf: Boolean; Report: TJSONArray; const ReportSheet: string; ReportHeading: Integer; MassBoards,ReportNotes:TJSONArray; Locale:TExportLocale);
var Zip: TZipper; Writer: TSheetWriter; Streams: TList; Sheet: TMemoryStream; Part, Section: string;
  I: Integer; Known, CardDetails, ActivitySheet, BoardHeader, WithChecklists, WithComments, WithAttachments, WithSubtasks, WithPoker, WithStickers, WithLocations, WithDependencies, WithBoardInfo: Boolean;
  Users: TJSONArray; User: TJSONObject;
  SheetNames, SheetRelationships, SheetTypes: string;
  SheetCount: Integer;
  SortedCards: TStringList;
  CardOrder: TFPList;
  procedure IndexCards(Cards: TJSONArray);
  var J: Integer; Card: TJSONObject;
  begin
    if Cards = nil then Exit;
    for J := 0 to Cards.Count - 1 do
    begin
      Card := Cards.Objects[J];
      if Card.Get('archived', False) or (Card.Get('deletedAt', '') <> '') or
        (Card.Get('linkedId', '') <> '') then Continue;
      Writer.CardsById.Add(Card.Get('_id', ''), Card);
    end;
  end;

  procedure WriteReport(Rows:TJSONArray; Heading:Integer);
  var I, J: Integer; Entry: TJSONArray; Cells: TBoardRow;
  begin
    if not AsPdf then Writer.Line('<sheetData>');
    for I := 0 to Rows.Count - 1 do
    begin
      Entry := Rows.Arrays[I];
      SetLength(Cells, Entry.Count);
      for J := 0 to Entry.Count - 1 do
      begin
        Cells[J].Text := Entry.Items[J].AsString;
        Cells[J].LiteralText := Entry.Items[J].JSONType = jtString;
      end;
      if AsPdf and (Length(Cells)>2) then
      begin
        for J:=2 to High(Cells) do Cells[1].Text:=Cells[1].Text+' | '+Cells[J].Text;
        SetLength(Cells,2);
      end;
      Writer.TableRow(Cells, I = Heading);
    end;
  end;

  procedure AddXml(const Path, Xml: string);
  var Data: TStringStream;
  begin
    Data := TStringStream.Create(Xml);
    Streams.Add(Data);
    Zip.Entries.AddFileEntry(Data, Path);
  end;
  procedure StartSheet(const Name: string);
  var Id, Path: string;
  begin
    Inc(SheetCount);
    Id := IntToStr(SheetCount);
    Path := 'worksheets/sheet' + Id + '.xml';
    SheetNames := SheetNames + '<sheet name="' + Name + '" sheetId="' + Id + '" r:id="rId' + Id + '"/>';
    SheetRelationships := SheetRelationships + '<Relationship Id="rId' + Id + '" Type="' +
      OfficeRel + '/worksheet" Target="' + Path + '"/>';
    SheetTypes := SheetTypes + '<Override PartName="/xl/' + Path +
      '" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>';
    Sheet := TMemoryStream.Create;
    Streams.Add(Sheet);
    Zip.Entries.AddFileEntry(Sheet, 'xl/' + Path);
    Writer.Output := Sheet;
    Writer.RowNumber := 0;
    Writer.Line('<worksheet xmlns="' + MainNs + '" xmlns:r="' + OfficeRel + '">');
  end;

  procedure EndSheet(CardPrintLayout: Boolean = False);
  begin
    Writer.Line('</sheetData>');
    if CardPrintLayout then
    begin
      Writer.PrintSetup;
      if Writer.ImageAnchors.Count > 0 then
      begin
        Writer.Line('<drawing r:id="rId1"/>');
        AddXml('xl/worksheets/_rels/sheet1.xml.rels', '<Relationships xmlns="' + PackageRel + '">' +
          '<Relationship Id="rId1" Type="' + OfficeRel + '/drawing" Target="../drawings/drawing1.xml"/></Relationships>');
        AddXml('xl/drawings/drawing1.xml', '<xdr:wsDr xmlns:xdr="' + DrawingNs + '" xmlns:a="' + DrawingMainNs +
          '" xmlns:r="' + OfficeRel + '">' + Writer.ImageAnchors.Text + '</xdr:wsDr>');
        AddXml('xl/drawings/_rels/drawing1.xml.rels', '<Relationships xmlns="' + PackageRel + '">' +
          Writer.ImageRelationships.Text + '</Relationships>');
        SheetTypes := SheetTypes + '<Override PartName="/xl/drawings/drawing1.xml" ' +
          'ContentType="application/vnd.openxmlformats-officedocument.drawing+xml"/>';
      end;
    end;
    Writer.Line('</worksheet>');
    Sheet.Position := 0;
  end;
  procedure WriteMassSheets;
  var Names:TStringList; Index,Attempt,CharacterIndex:Integer;
    Item:TJSONObject; Title,ShortTitle:UnicodeString; Suffix,Name:string;
  begin
    Names:=TStringList.Create;
    Names.CaseSensitive:=True;
    Names.Add('history');
    try
      for Index:=0 to MassBoards.Count-1 do
      begin
        Item:=MassBoards.Objects[Index];
        Title:=UTF8Decode(Item.Get('title',''));
        for CharacterIndex:=1 to Length(Title) do
          if (Ord(Title[CharacterIndex])<32) or
            (Pos(Title[CharacterIndex],UnicodeString('\/?*[]:'))>0) then Title[CharacterIndex]:=' ';
        while Pos('  ',Title)>0 do
          Delete(Title,Pos('  ',Title),1);
        Title:=Trim(Title);
        while (Title<>'') and (Title[1]=#39) do Delete(Title,1,1);
        while (Title<>'') and (Title[Length(Title)]=#39) do SetLength(Title,Length(Title)-1);
        Title:=Trim(Title);
        if Title='' then Title:='Board';
        Attempt:=1;
        repeat
          Suffix:='';
          if Attempt>1 then Suffix:=' ('+IntToStr(Attempt)+')';
          ShortTitle:=Copy(Title,1,31-Length(Suffix));
          if (ShortTitle<>'') and (Ord(ShortTitle[Length(ShortTitle)])>=$D800) and
            (Ord(ShortTitle[Length(ShortTitle)])<=$DBFF) then SetLength(ShortTitle,Length(ShortTitle)-1);
          ShortTitle:=Trim(ShortTitle);
          while (ShortTitle<>'') and (ShortTitle[Length(ShortTitle)]=#39) do
            ShortTitle:=Trim(Copy(ShortTitle,1,Length(ShortTitle)-1));
          if ShortTitle='' then ShortTitle:='Board';
          Name:=UTF8Encode(ShortTitle)+Suffix;
          Inc(Attempt);
        until Names.IndexOf(Utf8Lower(Name))<0;
        Names.Add(Utf8Lower(Name));
        StartSheet(XmlText(Name));
        Writer.Line('<sheetData>');
        ReadBoardRows(Item,'',@Writer.Add,False,nil,Locale);
        EndSheet;
      end;
    finally Names.Free; end;
  end;


  procedure BoardColumns;
  begin
    Writer.Line('<cols><col min="1" max="1" width="28" customWidth="1"/>' +
      '<col min="2" max="2" width="72" customWidth="1"/></cols>');
  end;

  procedure WriteBoardTitle;
  var Title: string;
  begin
    if ListId <> '' then
    begin
      Title := TitleOf(Writer.ListRows, ListId);
      if Title = '' then Title := 'List' else Title := 'List: ' + Title;
    end
    else if LaneId <> '' then
    begin
      Title := TitleOf(Writer.LaneRows, LaneId);
      if Title = '' then Title := 'Swimlane' else Title := 'Swimlane: ' + Title;
    end
    else Title := Board.Get('title', '');
    Writer.WriteHeading(Title);
  end;

  procedure OrderCards;
  var Cards: TJSONArray; Card: TJSONObject; J, Lane, List: Integer;
  begin
    Cards := Board.Arrays['cards'];
    for J := 0 to Cards.Count - 1 do
    begin
      Card := Cards.Objects[J];
      Lane := PositionOf(Writer.LaneRows, Card.Get('swimlaneId', ''));
      List := PositionOf(Writer.ListRows, Card.Get('listId', ''));
      SortedCards.AddObject(Format('%.10d/%.10d/%.10d', [Lane, List, J]), Card);
    end;
    SortedCards.Sort;
    CardOrder := TFPList.Create;
    for J := 0 to SortedCards.Count - 1 do CardOrder.Add(SortedCards.Objects[J]);
  end;

  procedure WriteBoardHeader;
  var Row: TBoardRow; Members, Users: TJSONArray; Member, User: TJSONObject;
    Names, Id, Name: string; J, K: Integer;

    procedure Field(const LabelText, Value: string);
    begin
      if Value = '' then Exit;
      Row[0].Text := LabelText;
      Row[1].Text := Value;
      Writer.TableRow(Row, False, True);
    end;

  begin
    SetLength(Row, 2);
    Row[0].LiteralText := True;
    Row[1].LiteralText := True;
    Members := Board.Arrays['members'];
    Users := Board.Arrays['users'];
    Names := '';
    for J := 0 to Members.Count - 1 do
    begin
      Member := Members.Objects[J];
      Id := Member.Get('userId', '');
      if Id = '' then Continue;
      Name := Id;
      for K := 0 to Users.Count - 1 do
      begin
        User := Users.Objects[K];
        if User.Get('_id', '') <> Id then Continue;
        Name := User.Get('username', Id);
        Break;
      end;
      if Names <> '' then Names := Names + ', ';
      Names := Names + Name;
    end;
    Field(LocalCaption(Locale, 'members', 'Members'), Names);
    Field(LocalCaption(Locale, 'createdAt', 'Created at'), LocalDate(Locale, Board.Get('createdAt', '')));
    Field(LocalCaption(Locale, 'last-modified-at', 'Last modified at'), LocalDate(Locale, Board.Get('modifiedAt', '')));
    Field(LocalCaption(Locale, 'description', 'Description'), ExportPlainDescription(Board.Get('description', '')));
    Writer.TableRow(nil);
  end;

  procedure WriteActivity;
  const Captions: array[0..5] of string =
    ('Number', 'Activity', 'Card', 'Owner', 'Created at', 'Last modified at');
    Keys: array[0..5] of string = ('number','activity','card','owner','createdAt','last-modified-at');
  var Cards, Users: TStringList; Comments: TJSONArray; Comment, Card, User: TJSONObject;
    Row: TBoardRow; J, Index, Number: Integer;
    procedure IndexRows(const Key: string; Rows: TStringList; LiveCards: Boolean);
    var Data: TJSONData; Entry: TJSONObject; K: Integer;
    begin
      Rows.CaseSensitive := True;
      Rows.Sorted := True;
      Data := Board.Find(Key);
      if not (Data is TJSONArray) then Exit;
      for K := 0 to Data.Count - 1 do
      begin
        Entry := TJSONArray(Data).Objects[K];
        if LiveCards and ((Entry.Get('linkedId', '') <> '') or
          (Entry.Get('deletedAt', '') <> '') or (CardDetails and Entry.Get('archived', False))) then Continue;
        Rows.AddObject(Entry.Get('_id', ''), Entry);
      end;
    end;
  begin
    StartSheet('Activity');
    Writer.Line('<cols><col min="1" max="1" width="12" customWidth="1"/>' +
      '<col min="2" max="2" width="60" customWidth="1"/>' +
      '<col min="3" max="6" width="28" customWidth="1"/></cols><sheetData>');
    SetLength(Row, Length(Captions));
    for J := Low(Captions) to High(Captions) do
    begin
      Row[J].Text := LocalCaption(Locale, Keys[J], Captions[J]);
      Row[J].LiteralText := True;
    end;
    Writer.TableRow(Row, True);
    Cards := TStringList.Create;
    Users := TStringList.Create;
    try
      IndexRows('cards', Cards, True);
      IndexRows('users', Users, False);
      Comments := Board.Arrays['comments'];
      Number := 0;
      for J := 0 to Comments.Count - 1 do
      begin
        Comment := Comments.Objects[J];
        if not Cards.Find(Comment.Get('cardId', ''), Index) then Continue;
        Card := TJSONObject(Cards.Objects[Index]);
        Inc(Number);
        Row[0].Text := IntToStr(Number);
        Row[0].LiteralText := False;
        Row[1].Text := Comment.Get('text', '');
        Row[2].Text := Card.Get('title', '');
        Row[3].Text := Comment.Get('userId', '');
        if Users.Find(Row[3].Text, Index) then
        begin
          User := TJSONObject(Users.Objects[Index]);
          Row[3].Text := User.Get('username', Row[3].Text);
        end;
        Row[4].Text := LocalDate(Locale, Comment.Get('createdAt', ''));
        Row[5].Text := LocalDate(Locale, Comment.Get('modifiedAt', ''));
        Writer.TableRow(Row);
      end;
    finally
      Users.Free;
      Cards.Free;
    end;
    EndSheet;
  end;

begin
  Known := False;
  ActivitySheet := False;
  BoardHeader := False;
  WithChecklists := False;
  WithComments := False;
  WithAttachments := False;
  WithSubtasks := False;
  WithPoker := False;
  WithStickers := False;
  WithLocations := False;
  WithDependencies := False;
  WithBoardInfo := False;
  SheetCount := 0;
  CardDetails := False;
  for Part in Fields.Split([',']) do
  begin
    Section := Trim(Part);
    if Section = 'checklists' then WithChecklists := True;
    if Section = 'comments' then WithComments := True;
    if Section = 'poker' then WithPoker := True;
    if Section = 'stickers' then WithStickers := True;
    if Section = 'dependencies' then WithDependencies := True;
    if Section = 'locations' then WithLocations := True;
    if Section = 'subtasks' then WithSubtasks := True;
    if Section = 'attachments' then WithAttachments := True;
    if Section = 'board-info' then WithBoardInfo := True;
    if Section = 'board-header' then BoardHeader := True;
    if Section = 'activities' then ActivitySheet := True;
    if Section = 'card-details' then CardDetails := True;
    if Pos('|' + Section + '|', '|card-details|board-header|activities|labels|people|board-info|dates|' +
      'description|custom-fields|checklists|subtasks|comments|attachments|voting|poker|stickers|locations|dependencies|sort|scrum|') > 0 then
      Known := True;
  end;
  CardDetails := AsPdf or SingleCard or CardDetails or not Known;
  if SingleCard then ActivitySheet := False;
  Zip := TZipper.Create;
  Streams := TList.Create;
  Writer := TSheetWriter.Create;
  Writer.Locale := Locale;
  Writer.Zip := Zip;
  Writer.Streams := Streams;
  Writer.Preview := Preview;
  Writer.ImageAnchors := TStringList.Create;
  Writer.ImageRelationships := TStringList.Create;
  SortedCards := TStringList.Create;
  CardOrder := nil;
  try
    if AsPdf then Writer.Pdf := TPdfCardWriter.Create
    else
    begin
      AddXml('xl/styles.xml', '<styleSheet xmlns="' + MainNs + '">' +
        '<fonts count="3"><font><sz val="11"/><name val="Calibri"/></font>' +
        '<font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font>' +
        '<font><b/><sz val="11"/><name val="Calibri"/></font></fonts>' +
        '<fills count="3"><fill><patternFill patternType="none"/></fill>' +
        '<fill><patternFill patternType="gray125"/></fill>' +
        '<fill><patternFill patternType="solid"><fgColor rgb="FF24466B"/><bgColor indexed="64"/></patternFill></fill></fills>' +
        '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>' +
        '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>' +
        '<cellXfs count="4"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>' +
        '<xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1" applyAlignment="1"><alignment vertical="top" wrapText="1"/></xf>' +
        '<xf numFmtId="0" fontId="2" fillId="0" borderId="0" xfId="0" applyFont="1" applyAlignment="1"><alignment vertical="top" wrapText="1"/></xf>' +
        '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0" applyAlignment="1"><alignment vertical="top" wrapText="1"/></xf></cellXfs>' +
        '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>');
      if MassBoards=nil then
      begin
        if Report <> nil then StartSheet(ReportSheet) else StartSheet('Cards');
      end;
    end;
    if MassBoards<>nil then
    begin
      WriteMassSheets;
      CardDetails:=False; BoardHeader:=False; ActivitySheet:=False;
    end
    else if Report <> nil then
    begin
      if AsPdf and (ReportNotes<>nil) then WriteReport(ReportNotes,-1);
      WriteReport(Report,ReportHeading);
      CardDetails := False;
      BoardHeader := False;
      ActivitySheet := False;
    end
    else
    begin
    Writer.CardDetails := CardDetails;
    if SingleCard and (WithBoardInfo or not Known) then Writer.BoardTitle := Board.Get('title', '');
    Writer.LaneRows := Board.Arrays['swimlanes'];
    Writer.ListRows := Board.Arrays['lists'];
    Writer.ShowLaneHeadings := not Scoped;
    Writer.CurrentLane := -1;
    Writer.LaneScoped := LaneId <> '';
    if Writer.LaneScoped then Writer.CurrentLane := PositionOf(Writer.LaneRows, LaneId);
    Writer.ShowListHeadings := not Scoped or ((LaneId <> '') and (ListId = ''));
    Writer.ShowPoker := WithPoker or not Known;
    Writer.ShowStickers := WithStickers or not Known;
    Writer.ShowLocations := WithLocations or not Known;
    if not AsPdf then
    begin
      if CardDetails then
      begin
        Writer.PageBreaks := TStringList.Create;
        BoardColumns;
      end
      else
        Writer.Line('<sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" ' +
          'activePane="bottomLeft" state="frozen"/><selection pane="bottomLeft" activeCell="A2" sqref="A2"/>' +
          '</sheetView></sheetViews><sheetFormatPr defaultColWidth="22" defaultRowHeight="15"/>' +
          '<cols><col min="1" max="1" width="32" customWidth="1"/></cols>');
      Writer.Line('<sheetData>');
    end;
    if CardDetails then
    begin
      if WithChecklists or not Known then
      begin
        Writer.Checklists := GroupRows(Board, 'checklists', 'cardId');
        Writer.Items := GroupRows(Board, 'checklistItems', 'checklistId');
      end;
      if WithComments or not Known then Writer.Comments := GroupRows(Board, 'comments', 'cardId');
      if WithComments or WithAttachments or not Known then
      begin
        Writer.UsersById := TFPHashObjectList.Create(False);
        Users := Board.Arrays['users'];
        for I := 0 to Users.Count - 1 do
        begin
          User := Users.Objects[I];
          Writer.UsersById.Add(User.Get('_id', ''), User);
        end;
      end;
      if WithSubtasks or not Known then
      begin
        Writer.Subtasks := TFPHashObjectList.Create(True);
        GroupSubtasks(Writer.Subtasks, Board.Arrays['cards']);
        GroupSubtasks(Writer.Subtasks, OtherCards);
      end;
      if WithAttachments or not Known then Writer.Attachments := GroupRows(Board, 'attachments', 'cardId');
      if WithDependencies or not Known then
      begin
        Writer.Dependencies := GroupRows(Board, 'cardDependencies', 'cardId');
        Writer.CardsById := TFPHashObjectList.Create(False);
        IndexCards(Board.Arrays['cards']);
        IndexCards(OtherCards);
      end;
      if Writer.ShowLaneHeadings or Writer.ShowListHeadings then OrderCards;
      if not SingleCard then WriteBoardTitle;
      if not Scoped and (BoardHeader or not Known) then WriteBoardHeader;
    end;
    ReadBoardRows(Board, Fields, @Writer.Add, CardDetails and not SingleCard, CardOrder, Locale);
    if CardDetails then Writer.FinishGroupHeadings;
    end;
    if AsPdf then
    begin
      Writer.Pdf.Save(Output);
      Exit;
    end;
    if MassBoards=nil then EndSheet(CardDetails);
    if ReportNotes<>nil then
    begin
      StartSheet('Notes');
      Writer.Line('<cols><col min="1" max="1" width="100" customWidth="1"/></cols>');
      WriteReport(ReportNotes,-1);
      EndSheet;
    end;
    if not CardDetails and not Scoped and BoardHeader then
    begin
      StartSheet('Board');
      BoardColumns;
      Writer.Line('<sheetData>');
      WriteBoardTitle;
      WriteBoardHeader;
      EndSheet;
    end;
    if ActivitySheet then WriteActivity;
    AddXml('[Content_Types].xml', '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">' +
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>' +
      '<Default Extension="xml" ContentType="application/xml"/>' +
      '<Default Extension="png" ContentType="image/png"/>' +
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>' +
      '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>' +
      SheetTypes + '</Types>');
    AddXml('_rels/.rels', '<Relationships xmlns="' + PackageRel + '">' +
      '<Relationship Id="rId1" Type="' + OfficeRel + '/officeDocument" Target="xl/workbook.xml"/></Relationships>');
    AddXml('xl/workbook.xml', '<workbook xmlns="' + MainNs + '" xmlns:r="' + OfficeRel +
      '"><bookViews><workbookView/></bookViews><sheets>' + SheetNames + '</sheets></workbook>');
    AddXml('xl/_rels/workbook.xml.rels', '<Relationships xmlns="' + PackageRel + '">' +
      SheetRelationships +
      '<Relationship Id="styles" Type="' + OfficeRel + '/styles" Target="styles.xml"/></Relationships>');
    Zip.SaveToStream(Output);
  finally
    CardOrder.Free;
    SortedCards.Free;
    Writer.Free;
    Zip.Free;
    for I := 0 to Streams.Count - 1 do TObject(Streams[I]).Free;
    Streams.Free;
  end;
end;
procedure WritePlannerDocument(Output: TStream; Board: TJSONObject);
var Report, Cards, Definitions: TJSONArray; Card, Entry, Fields: TJSONObject;
  Lists, Users, Labels, Checklists, Items: TFPHashObjectList;
  CardChecks, CheckItems: TFPList;
  Id, Title, Bucket, Progress, Assignees, Creator, Completed, Late,
    ChecklistCount, ChecklistText, LabelNames, AssignedNames, Priority, CompletedBy: string;
  NowUtc, Due: TDateTime; I,J,K,Done,Total: Integer;

  function IndexById(const Key:string):TFPHashObjectList;
  var Rows:TJSONArray; N:Integer;
  begin
    Result:=TFPHashObjectList.Create(False);
    Rows:=Board.Get(Key,TJSONArray(nil));
    if Rows=nil then Exit;
    for N:=0 to Rows.Count-1 do
      Result.Add(Rows.Objects[N].Get('_id',''),Rows.Objects[N]);
  end;

  function Lookup(Index:TFPHashObjectList; const Key,Field:string):string;
  var Item:TJSONObject;
  begin
    Result:='';
    if Key='' then Exit;
    Item:=TJSONObject(Index.Find(Key));
    if Item<>nil then Result:=Item.Get(Field,'');
  end;

  procedure Append(var Values:string; const Value:string);
  var Text:string;
  begin
    Text:=Trim(StringReplace(Value,';',',',[rfReplaceAll]));
    if Text='' then Exit;
    if Values<>'' then Values:=Values+';';
    Values:=Values+Text;
  end;

  function JoinNames(Values:TJSONData; Index:TFPHashObjectList; const Field:string):string;
  var N:Integer;
  begin
    Result:='';
    if not (Values is TJSONArray) then Exit;
    for N:=0 to Values.Count-1 do Append(Result,Lookup(Index,Values.Items[N].AsString,Field));
  end;

  function PlannerDay(const Key:string):string;
  var At:TDateTime;
  begin
    Result:='';
    if TryISO8601ToDate(Trim(Card.Get(Key,'')),At,True) then Result:=FormatDateTime('mm"/"dd"/"yyyy',At);
  end;

begin
  NowUtc:=LocalTimeToUniversal(Now);
  Report:=TJSONArray.Create;
  Lists:=nil; Users:=nil; Labels:=nil; Checklists:=nil; Items:=nil;
  try
    Lists:=IndexById('lists'); Users:=IndexById('users'); Labels:=IndexById('labels');
    Checklists:=GroupRows(Board,'checklists','cardId');
    Items:=GroupRows(Board,'checklistItems','checklistId');
    Title:=Board.Get('title','');
    if Title='' then Title:='WeKan board';
    Report.Add(TJSONArray.Create(['Plan name',Title]));
    Report.Add(TJSONArray.Create(['Plan ID',Board.Get('_id','')]));
    Report.Add(TJSONArray.Create(['Date of export',FormatDateTime('mm"/"dd"/"yyyy',NowUtc)]));
    Report.Add(TJSONArray.Create);
    Report.Add(TJSONArray.Create(['Task ID','Task Name','Bucket Name','Progress','Priority','Assigned To',
      'Created By','Created Date','Start Date','Due Date','Late','Completed Date','Completed By',
      'Description','Completed Checklist Items','Checklist Items','Labels']));
    Cards:=Board.Arrays['cards'];
    Definitions:=Board.Get('customFields',TJSONArray(nil));
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if Card.Get('archived',False) or (Card.Get('deletedAt','')<>'') or (Card.Get('linkedId','')<>'') then Continue;
      Id:=Card.Get('_id','');
      Title:=Trim(Card.Get('title','')); if Title='' then Title:='Untitled';
      Bucket:=Lookup(Lists,Card.Get('listId',''),'title'); if Bucket='' then Bucket:='No bucket';
      Completed:=PlannerDay('endAt');
      if Definitions=nil then Fields:=TJSONObject.Create
      else Fields:=ExportCardFields(Card,Definitions);
      try
        Progress:=Fields.Get('Progress','');
        Priority:=Fields.Get('Priority','');
        CompletedBy:=Fields.Get('Completed By','');
      finally Fields.Free; end;
      if not MatchStr(Progress,['Not started','In progress','Completed']) then
        Progress:=IfThen(Completed<>'','Completed','Not started');
      if not MatchStr(Priority,['Urgent','Important','Medium','Low']) then Priority:='Medium';
      if Progress<>'Completed' then
      begin
        Completed:='';
        CompletedBy:='';
      end;
      Late:='false';
      if (Progress<>'Completed') and TryISO8601ToDate(Card.Get('dueAt',''),Due,True) and (Due<NowUtc) then Late:='true';
      Creator:=Lookup(Users,Card.Get('userId',''),'username');
      if Creator='' then Creator:=Card.Get('requestedBy','');
      Assignees:='';
      Append(Assignees,Lookup(Users,Card.Get('userId',''),'username'));
      AssignedNames:=JoinNames(Card.Find('assignees'),Users,'username');
      for LabelNames in AssignedNames.Split([';'],TStringSplitOptions.ExcludeEmpty) do
        Append(Assignees,LabelNames);
      LabelNames:=JoinNames(Card.Find('labelIds'),Labels,'name');
      ChecklistCount:=''; ChecklistText:=''; Done:=0; Total:=0;
      CardChecks:=TFPList(Checklists.Find(Id));
      if CardChecks<>nil then
        for J:=0 to CardChecks.Count-1 do
        begin
          CheckItems:=TFPList(Items.Find(TJSONObject(CardChecks[J]).Get('_id','')));
          if CheckItems=nil then Continue;
          for K:=0 to CheckItems.Count-1 do
          begin
            Entry:=TJSONObject(CheckItems[K]);
            Inc(Total);
            if Entry.Get('isFinished',False) then Inc(Done);
            Append(ChecklistText,Entry.Get('title',''));
          end;
        end;
      if Total>0 then ChecklistCount:=IntToStr(Done)+'/'+IntToStr(Total);
      Report.Add(TJSONArray.Create([Id,Title,Bucket,Progress,Priority,Assignees,Creator,
        PlannerDay('createdAt'),PlannerDay('startAt'),PlannerDay('dueAt'),Late,Completed,CompletedBy,
        Card.Get('description',''),ChecklistCount,ChecklistText,LabelNames]));
    end;
    WriteBoardDocument(Output,nil,'',True,nil,'','',nil,False,False,Report,'Tasks',4);
  finally Items.Free; Checklists.Free; Labels.Free; Users.Free; Lists.Free; Report.Free; end;
end;

procedure WriteWrikeDocument(Output:TStream; Board,Workflow:TJSONObject);
const Reserved = '|key|parent task|title|status|custom status|priority|assigned to|start date|duration|'+
  'end date|depends on|start date constraint|description|default task workflow|default project workflow|workflow|';
var Report,Cards,Lanes,Ids,Members,Dependencies,Predecessors,Definitions,Header,Cells:TJSONArray; Keys,Lists,Users,StatusGroups,DependsByCard:TJSONObject;
  Card,Row,Selected:TJSONObject; LaneNames,People,Columns:TStringList;
  CardFields:TFPHashObjectList; Value:TJSONData;
  Priority,Duration,Column:string;
  I,J,K,NextKey:Integer; LaneName,BoardName,Key,ParentKey,Title,Status,Group,Name,Field,Target,Predecessor,Depends,Ref:string;

  function Day(const DateField:string):string;
  begin
    Result:=ExportDay(Card.Find(DateField));
  end;

  function CardLane(Item:TJSONObject):string;
  var N:Integer;
  begin
    Result:='Default';
    for N:=0 to Lanes.Count-1 do
      if Lanes.Objects[N].Get('_id','')=Item.Get('swimlaneId','') then
      begin
        Name:=Trim(Lanes.Objects[N].Get('title',''));
        if Name<>'' then Result:=Name;
        Exit;
      end;
  end;

  function Active(Item:TJSONObject):Boolean;
  begin
    Result:=not Item.Get('archived',False) and (Item.Get('deletedAt','')='') and (Item.Get('linkedId','')='');
  end;

begin
  Report:=TJSONArray.Create;
  CardFields:=TFPHashObjectList.Create(True);
  Columns:=TStringList.Create; Columns.CaseSensitive:=True;
  Keys:=TJSONObject.Create; Lists:=TJSONObject.Create; Users:=TJSONObject.Create; StatusGroups:=TJSONObject.Create;
  DependsByCard:=TJSONObject.Create;
  LaneNames:=TStringList.Create; People:=TStringList.Create;
  try
    People.Delimiter:=','; People.StrictDelimiter:=True;
    Cards:=Board.Arrays['cards']; Lanes:=Board.Arrays['swimlanes'];
    Definitions:=Board.Get('customFields',TJSONArray(nil));
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if not Active(Card) then Continue;
      if Definitions=nil then Selected:=TJSONObject.Create
      else Selected:=ExportCardFields(Card,Definitions,ectJSON,True);
      CardFields.Add(Card.Get('_id',''),Selected);
      for J:=0 to Selected.Count-1 do
      begin
        Column:=Selected.Names[J]; Field:=LowerCase(Trim(Column));
        if (Pos('|',Field)=0) and (Pos('|'+Field+'|',Reserved)>0) then Continue;
        if Columns.IndexOf(Column)<0 then Columns.Add(Column);
      end;
    end;
    Row:=Workflow.Arrays['data'].Objects[0];
    BoardName:=Row.Get('name','WeKan board');
    Ids:=Row.Arrays['customStatuses'];
    for I:=0 to Ids.Count-1 do
      StatusGroups.Add(Ids.Objects[I].Get('name',''),Ids.Objects[I].Get('group','Active'));
    Ids:=Board.Arrays['lists'];
    for I:=0 to Ids.Count-1 do
      Lists.Add(Ids.Objects[I].Get('_id',''),Trim(Ids.Objects[I].Get('title','')));
    Ids:=Board.Arrays['users'];
    for I:=0 to Ids.Count-1 do
      Users.Add(Ids.Objects[I].Get('_id',''),Ids.Objects[I].Get('username',''));
    LaneNames.Add('Default');
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if not Active(Card) then Continue;
      LaneName:=CardLane(Card);
      if LaneNames.IndexOf(LaneName)<0 then LaneNames.Add(LaneName);
    end;
    NextKey:=1;
    for LaneName in LaneNames do
    begin
      if LaneName<>'Default' then Inc(NextKey);
      for I:=0 to Cards.Count-1 do
      begin
        Card:=Cards.Objects[I];
        if not Active(Card) or (CardLane(Card)<>LaneName) then Continue;
        Keys.Add(Card.Get('_id',''),IntToStr(NextKey));
        Inc(NextKey);
      end;
    end;
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      Key:=Card.Get('_id','');
      if Keys.Find(Key)=nil then Continue;
      Dependencies:=Card.Get('cardDependencies',TJSONArray(nil));
      if Dependencies=nil then Continue;
      for J:=0 to Dependencies.Count-1 do
      begin
        Row:=Dependencies.Objects[J];
        Target:=Key;
        Predecessor:=Row.Get('cardId','');
        if (Predecessor=Target) or (Keys.Find(Predecessor)=nil) then Continue;
        case Row.Get('type','') of
          'blocks': begin Target:=Predecessor; Predecessor:=Key; end;
          'is-blocked-by': ;
          else Continue;
        end;
        Predecessors:=DependsByCard.Get(Target,TJSONArray(nil));
        if Predecessors=nil then
        begin
          Predecessors:=TJSONArray.Create;
          DependsByCard.Add(Target,Predecessors);
        end;
        Ref:=Keys.Get(Predecessor,'')+'FS';
        K:=0;
        while (K<Predecessors.Count) and (Predecessors.Strings[K]<>Ref) do Inc(K);
        if K=Predecessors.Count then Predecessors.Add(Ref);
      end;
    end;
    Header:=TJSONArray.Create(['Key','Parent Task','Title','Default task workflow','Default project workflow',
      'Workflow','Status','Custom Status','Priority','Assigned To','Start Date','Duration','End Date','Depends On',
      'Start Date Constraint','Description']);
    Report.Add(Header);
    for Column in Columns do Header.Add(Column);
    NextKey:=1;
    for LaneName in LaneNames do
    begin
      if LaneName<>'Default' then
      begin
        Report.Add(TJSONArray.Create([NextKey,'','/'+LaneName+'/',BoardName]));
        Inc(NextKey);
      end;
      for I:=0 to Cards.Count-1 do
      begin
        Card:=Cards.Objects[I];
        if not Active(Card) or (CardLane(Card)<>LaneName) then Continue;
        Key:=Keys.Get(Card.Get('_id',''),'');
        ParentKey:=Keys.Get(Card.Get('parentId',''),'');
        Title:=Trim(Card.Get('title',''));
        if Title='' then Title:='Untitled';
        Status:=Lists.Get(Card.Get('listId',''),'');
        Group:=StatusGroups.Get(Status,WrikeGroupForName(Status));
        People.Clear;
        for Field in ['assignees','members'] do
        begin
          Members:=Card.Get(Field,TJSONArray(nil));
          if Members=nil then Continue;
          for J:=0 to Members.Count-1 do
          begin
            Name:=Users.Get(Members.Strings[J],'');
            if (Name<>'') and (People.IndexOf(Name)<0) then People.Add(Name);
          end;
        end;
        Name:='';
        for K:=0 to People.Count-1 do
        begin
          if K>0 then Name:=Name+', ';
          Name:=Name+People[K];
        end;
        Depends:='';
        Predecessors:=DependsByCard.Get(Card.Get('_id',''),TJSONArray(nil));
        if Predecessors<>nil then
          for J:=0 to Predecessors.Count-1 do
          begin
            if J>0 then Depends:=Depends+', ';
            Depends:=Depends+Predecessors.Strings[J];
          end;
        Selected:=TJSONObject(CardFields.Find(Card.Get('_id','')));
        Priority:=''; Duration:='';
        for J:=0 to Selected.Count-1 do
          case LowerCase(Selected.Names[J]) of
            'priority': Priority:=LowerCase(Trim(Selected.Items[J].AsString));
            'duration': Duration:=Selected.Items[J].AsString;
          end;
        if MatchStr(Priority,['urgent','highest','high']) then Priority:='High'
        else if MatchStr(Priority,['medium','normal']) then Priority:='Normal'
        else if MatchStr(Priority,['low','lowest']) then Priority:='Low'
        else Priority:='';
        Cells:=TJSONArray.Create([StrToInt(Key),ParentKey,Title,'','',BoardName,Group,Status,Priority,Name,
          Day('startAt'),Duration,Day('dueAt'),Depends,'',Card.Get('description','')]);
        Report.Add(Cells);
        for Column in Columns do
        begin
          Value:=Selected.Find(Column);
          if Value=nil then Cells.Add('') else Cells.Add(Value.Clone);
        end;
        Inc(NextKey);
      end;
    end;
    WriteBoardDocument(Output,nil,'',True,nil,'','',nil,False,False,Report,'Tasks');
  finally
    Columns.Free; CardFields.Free; DependsByCard.Free;
    People.Free; LaneNames.Free; StatusGroups.Free; Users.Free; Lists.Free; Keys.Free; Report.Free;
  end;
end;

procedure WriteTeamworkDocument(Output:TStream; Board:TJSONObject);
var Report,Cards,Definitions:TJSONArray; Rows,Lists,Users,Labels,Children:TFPHashObjectList;
  Roots:TFPList; Seen:TStringList;
  I:Integer; Card,Parent:TJSONObject; Key,Sheet:string;

  function Lookup(Index:TFPHashObjectList; const Id,Field:string):string;
  var Row:TJSONObject;
  begin
    if Index.Find(Id)=nil then Exit('');
    Row:=TJSONObject(TFPList(Index.Find(Id))[0]);
    Result:='';
    if Row<>nil then Result:=Row.Get(Field,'');
  end;

  function Day(Item:TJSONObject; const Field:string):string;
  begin
    Result:=ExportDay(Item.Find(Field));
  end;

  function ListTitle(Item:TJSONObject):string;
  begin
    Result:=Lookup(Lists,Item.Get('listId',''),'title');
    if Result='' then Result:='Tasks';
  end;

  procedure Append(var Text:string; const Value:string);
  begin
    if Value='' then Exit;
    if Text<>'' then Text:=Text+', ';
    Text:=Text+Value;
  end;

  procedure WriteTask(Item:TJSONObject; Depth:Integer);
  var Id,Title,People,Tags,Field,Name,Priority,Estimate,Status:string;
    Values:TJSONArray; Selected:TJSONObject; Complete,Hours:TJSONData;
    N:Integer; Nested:TFPList; Minutes:Double; Rounded:Int64; Decimal:TFormatSettings;
  begin
    Id:=Item.Get('_id','');
    if Seen.IndexOf(Id)>=0 then Exit;
    Seen.Add(Id);
    Title:=Trim(Item.Get('title',''));
    while (Title<>'') and (Title[1] in ['-','#','>',' ']) do Delete(Title,1,1);
    if Title='' then Title:='Untitled';
    People:=''; Tags:='';
    for Field in ['assignees','members'] do
    begin
      Values:=Item.Get(Field,TJSONArray(nil));
      if Values=nil then Continue;
      for N:=0 to Values.Count-1 do Append(People,Lookup(Users,Values.Strings[N],'username'));
    end;
    Values:=Item.Get('labelIds',TJSONArray(nil));
    if Values<>nil then for N:=0 to Values.Count-1 do
    begin
      Name:=Trim(StringReplace(Lookup(Labels,Values.Strings[N],'name'),',',' ',[rfReplaceAll]));
      Append(Tags,Name);
    end;
    Priority:=''; Estimate:='';
    Status:=IfThen(Item.Get('dueComplete',False) or (Item.Get('endAt','')<>''),'Complete','Active');
    if Definitions<>nil then
    begin
      Selected:=ExportCardFields(Item,Definitions,ectJSON,True);
      try
        Priority:=LowerCase(Selected.Get('Priority',''));
        if not MatchStr(Priority,['low','medium','high']) then Priority:='';
        Complete:=Selected.Find('Complete');
        if (Complete is TJSONBoolean) and Complete.AsBoolean then Status:='Complete';
        Decimal:=DefaultFormatSettings; Decimal.DecimalSeparator:='.';
        Hours:=Selected.Find('Estimated time (hours)');
        if (Hours<>nil) and TryStrToFloat(Hours.AsString,Minutes,Decimal) then
        begin
          Minutes:=Minutes*60;
          if not IsNan(Minutes) and (Minutes>=0.5) and (Minutes<High(Int64)) then
          begin
            Rounded:=Trunc(Minutes+0.5);
            Estimate:=Format('%.2d:%.2d',[Rounded div 60,Rounded mod 60]);
          end;
        end;
      finally Selected.Free; end;
    end;
    Report.Add(TJSONArray.Create([ListTitle(Item),StringOfChar('-',Depth)+Title,Item.Get('description',''),People,
      Day(Item,'startAt'),Day(Item,'dueAt'),Priority,Estimate,Tags,Status]));
    Nested:=TFPList(Children.Find(Id));
    if Nested<>nil then for N:=0 to Nested.Count-1 do WriteTask(TJSONObject(Nested[N]),Depth+1);
  end;

begin
  Report:=TJSONArray.Create; Seen:=TStringList.Create; Roots:=TFPList.Create;
  Rows:=TFPHashObjectList.Create(False); Children:=TFPHashObjectList.Create(True);
  Lists:=GroupRows(Board,'lists','_id'); Users:=GroupRows(Board,'users','_id');
  if Board.Find('labels')<>nil then Labels:=GroupRows(Board,'labels','_id')
  else Labels:=TFPHashObjectList.Create(True);
  try
    Seen.CaseSensitive:=True;
    Cards:=Board.Arrays['cards'];
    Definitions:=Board.Get('customFields',TJSONArray(nil));
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if Card.Get('archived',False) or (Card.Get('deletedAt','')<>'') or (Card.Get('linkedId','')<>'') then Continue;
      Rows.Add(Card.Get('_id',''),Card);
    end;
    for I:=0 to Rows.Count-1 do
    begin
      Card:=TJSONObject(Rows.Items[I]); Key:=Card.Get('parentId','');
      Parent:=TJSONObject(Rows.Find(Key));
      if (Parent=nil) or (Parent=Card) or (ListTitle(Parent)<>ListTitle(Card)) then Roots.Add(Card)
      else GroupEntry(Children,Key,Card);
    end;
    Report.Add(TJSONArray.Create(['Tasklist','Task','Description','Assign to','Start date','Due date',
      'Priority','Estimated time','Tags','Status']));
    for I:=0 to Roots.Count-1 do WriteTask(TJSONObject(Roots[I]),0);
    for I:=0 to Rows.Count-1 do WriteTask(TJSONObject(Rows.Items[I]),0);
    Sheet:=Board.Get('title','');
    for I:=1 to Length(Sheet) do if Sheet[I] in ['\','/','?','*','[',']',':'] then Sheet[I]:=' ';
    Sheet:=Trim(Sheet);
    if Sheet='' then Sheet:='Tasks';
    Sheet:=UTF8Encode(Copy(UTF8Decode(Sheet),1,31));
    WriteBoardDocument(Output,nil,'',True,nil,'','',nil,False,False,Report,XmlText(Sheet));
  finally
    Labels.Free; Users.Free; Lists.Free; Children.Free; Rows.Free; Roots.Free; Seen.Free; Report.Free;
  end;
end;

procedure WriteBusinessmapDocument(Output:TStream; Board:TJSONObject);
const NamedFields:array[0..9] of string=('Card ID','Custom Card ID','Workflow name','Priority','Size',
  'Type','Planned Start','Planned End','Track','Parent');
  Reserved = '|title|description|column|column name|lane|lane name|owner|coowner|coowners|co-owner|co-owners|'+
    'color|colour|tag|tags|deadline|template|type name|board name|board id|links|parent card id|'+
    'created at|creation date|archived at|archivation date|start date|end date|';
var Report,Cards,Values,Header,Cells,Definitions:TJSONArray;
  Fields,ParentFields:TJSONObject; Value:TJSONData;
  CardFields:TFPHashObjectList; Named,Extra:TStringList;
  Decimal:TFormatSettings; Size:Double;
  CommentHeader:TRegExpr;
  Lists,Lanes,Users,Labels,Comments:TFPHashObjectList;
  Card,Comment:TJSONObject;
  Replies:TFPList; I,J,MaxComments,CommentCount:Integer;
  Id,Title,Lane,Owner,CoOwners,Tags,Field,Text,Author,Sheet:string;
  Starts,Ends:Boolean;

  function Lookup(Index:TFPHashObjectList; const Key,Name:string):string;
  var Rows:TFPList;
  begin
    Result:='';
    Rows:=TFPList(Index.Find(Key));
    if Rows<>nil then Result:=TJSONObject(Rows[0]).Get(Name,'');
  end;

  function Day(const Name:string):string;
  begin
    Result:=ExportDay(Card.Find(Name));
  end;

  function Active(Item:TJSONObject):Boolean;
  begin
    Result:=not Item.Get('archived',False) and (Item.Get('deletedAt','')='') and (Item.Get('linkedId','')='');
  end;

  procedure Join(var Text:string; const Value:string);
  begin
    if Value='' then Exit;
    if Text<>'' then Text:=Text+', ';
    Text:=Text+Value;
  end;

begin
  Report:=TJSONArray.Create;
  CardFields:=TFPHashObjectList.Create(True);
  Named:=TStringList.Create; Extra:=TStringList.Create; Extra.CaseSensitive:=True;
  CommentHeader:=TRegExpr.Create('^comments?( [0-9]+)?$'); CommentHeader.ModifierI:=True;
  Decimal:=DefaultFormatSettings; Decimal.DecimalSeparator:='.';
  Lists:=GroupRows(Board,'lists','_id'); Lanes:=GroupRows(Board,'swimlanes','_id');
  Users:=GroupRows(Board,'users','_id'); Comments:=GroupRows(Board,'comments','cardId');
  if Board.Find('labels')<>nil then Labels:=GroupRows(Board,'labels','_id')
  else Labels:=TFPHashObjectList.Create(True);
  try
    Cards:=Board.Arrays['cards'];
    Definitions:=Board.Get('customFields',TJSONArray(nil));
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if not Active(Card) then Continue;
      if Definitions=nil then Fields:=TJSONObject.Create
      else Fields:=ExportCardFields(Card,Definitions,ectJSON,True);
      CardFields.Add(Card.Get('_id',''),Fields);
    end;
    MaxComments:=0; Starts:=False; Ends:=False;
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if not Active(Card) then Continue;
      Fields:=TJSONObject(CardFields.Find(Card.Get('_id','')));
      Text:=LowerCase(Trim(Fields.Get('Priority','')));
      if MatchStr(Text,['low','lowest','minor']) then Text:='low'
      else if MatchStr(Text,['average','medium','normal']) then Text:='average'
      else if MatchStr(Text,['high','major']) then Text:='high'
      else if MatchStr(Text,['critical','urgent','highest','blocker']) then Text:='critical'
      else Text:='';
      Fields.Delete('Priority');
      if Text<>'' then Fields.Add('Priority',Text);
      Value:=Fields.Find('Size');
      if Value<>nil then
      begin
        Text:=Value.AsString;
        Fields.Delete('Size');
        if TryStrToFloat(Text,Size,Decimal) and not IsNan(Size) and not IsInfinite(Size) and (Size>=0) then
          Fields.Add('Size',Size);
      end;
      Fields.Delete('Parent');
      ParentFields:=TJSONObject(CardFields.Find(Card.Get('parentId','')));
      if ParentFields<>nil then
      begin
        Value:=ParentFields.Find('Card ID');
        if Value<>nil then Fields.Add('Parent',Value.Clone);
      end;
      for Field in NamedFields do
      begin
        Value:=Fields.Find(Field);
        if (Value<>nil) and (Value.AsString<>'') and (Named.IndexOf(Field)<0) then Named.Add(Field);
      end;
      for J:=0 to Fields.Count-1 do
      begin
        Field:=Fields.Names[J]; Text:=LowerCase(Trim(Field));
        if MatchText(Text,NamedFields) or CommentHeader.Exec(Text) then Continue;
        if (Pos('|',Text)=0) and (Pos('|'+Text+'|',Reserved)>0) then Continue;
        if Extra.IndexOf(Field)<0 then Extra.Add(Field);
      end;
      Starts:=Starts or (Day('startAt')<>''); Ends:=Ends or (Day('endAt')<>'');
      Replies:=TFPList(Comments.Find(Card.Get('_id','')));
      if Replies=nil then Continue;
      CommentCount:=0;
      for J:=0 to Replies.Count-1 do
        if Trim(TJSONObject(Replies[J]).Get('text',''))<>'' then Inc(CommentCount);
      if CommentCount>MaxComments then MaxComments:=CommentCount;
    end;
    Header:=TJSONArray.Create(['Title','Description','Column','Lane','Owner','Co-Owners','Color','Tags','Deadline']);
    Report.Add(Header);
    if Starts then Header.Add('Start Date');
    if Ends then Header.Add('End Date');
    for Field in NamedFields do if Named.IndexOf(Field)>=0 then Header.Add(Field);
    for I:=1 to MaxComments do Header.Add('Comment');
    for Field in Extra do Header.Add(Field);
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if not Active(Card) then Continue;
      Id:=Card.Get('_id','');
      Title:=Trim(Card.Get('title',''));
      if Title='' then Title:='Untitled';
      Lane:=Lookup(Lanes,Card.Get('swimlaneId',''),'title');
      if Lane='Default' then Lane:='';
      Owner:=''; CoOwners:=''; Tags:='';
      for Field in ['assignees','members'] do
      begin
        Values:=Card.Get(Field,TJSONArray(nil));
        if Values=nil then Continue;
        for J:=0 to Values.Count-1 do
        begin
          Text:=Lookup(Users,Values.Strings[J],'username');
          if Owner='' then Owner:=Text else Join(CoOwners,Text);
        end;
      end;
      Values:=Card.Get('labelIds',TJSONArray(nil));
      if Values<>nil then for J:=0 to Values.Count-1 do
        Join(Tags,Trim(StringReplace(Lookup(Labels,Values.Strings[J],'name'),',',' ',[rfReplaceAll])));
      if (Pos(',',Tags)=0) and (Pos(' ',Tags)>0) then Tags:=Tags+',';
      Text:=UpperCase(ResolveColor(Card.Get('color','')));
      Cells:=TJSONArray.Create([Title,Card.Get('description',''),Lookup(Lists,Card.Get('listId',''),'title'),
        Lane,Owner,CoOwners,Text,Tags,Day('dueAt')]);
      Report.Add(Cells);
      if Starts then Cells.Add(Day('startAt'));
      if Ends then Cells.Add(Day('endAt'));
      Fields:=TJSONObject(CardFields.Find(Id));
      for Field in NamedFields do
        if Named.IndexOf(Field)>=0 then
        begin
          Value:=Fields.Find(Field);
          if Value=nil then Cells.Add('') else Cells.Add(Value.Clone);
        end;
      CommentCount:=0;
      Replies:=TFPList(Comments.Find(Id));
      if Replies<>nil then for J:=0 to Replies.Count-1 do
      begin
        Comment:=TJSONObject(Replies[J]);
        Text:=Trim(Comment.Get('text',''));
        if Text='' then Continue;
        Author:=Lookup(Users,Comment.Get('userId',''),'username');
        if Author<>'' then Text:=Author+': '+Text;
        Cells.Add(Text);
        Inc(CommentCount);
      end;
      for J:=CommentCount+1 to MaxComments do Cells.Add('');
      for Field in Extra do
      begin
        Value:=Fields.Find(Field);
        if Value=nil then Cells.Add('') else Cells.Add(Value.Clone);
      end;
    end;
    Sheet:=Board.Get('title','');
    for I:=1 to Length(Sheet) do if Sheet[I] in ['\','/','?','*','[',']',':'] then Sheet[I]:=' ';
    Sheet:=Trim(Sheet);
    if Sheet='' then Sheet:='Cards';
    WriteBoardDocument(Output,nil,'',True,nil,'','',nil,False,False,Report,XmlText(UTF8Encode(Copy(UTF8Decode(Sheet),1,31))));
  finally
    CommentHeader.Free; Extra.Free; Named.Free; CardFields.Free;
    Labels.Free; Comments.Free; Users.Free; Lanes.Free; Lists.Free; Report.Free;
  end;
end;

procedure WriteMondayDocument(Output:TStream; Board:TJSONObject);
const Reserved = '|name|status|group|person|people|owner|owners|assignee|assignees|date|due date|due|deadline|'+
  'timeline|tag|tags|item id|long text|description|notes|priority|';
var Report,Cards,Values,Definitions,Header,Row:TJSONArray; Card,Fields:TJSONObject; Value:TJSONData;
  Columns:TStringList; CardFields:TFPHashObjectList;
  Lists,Lanes,Labels,Users:TFPHashObjectList;
  I,J:Integer; Title,Lane,People,Tags,Field,Due,Start,Timeline,Sheet:string;

  function Lookup(Index:TFPHashObjectList; const Key,Name:string):string;
  var Rows:TFPList;
  begin
    Result:='';
    Rows:=TFPList(Index.Find(Key));
    if Rows<>nil then Result:=TJSONObject(Rows[0]).Get(Name,'');
  end;

  function Day(const Name:string):string;
  begin
    Result:=ExportDay(Card.Find(Name));
  end;

  procedure Append(var Text:string; const Value:string);
  begin
    if Value='' then Exit;
    if Text<>'' then Text:=Text+', ';
    Text:=Text+Value;
  end;

begin
  Report:=TJSONArray.Create;
  Columns:=TStringList.Create;
  Columns.CaseSensitive:=True;
  CardFields:=TFPHashObjectList.Create(True);
  Lists:=GroupRows(Board,'lists','_id'); Lanes:=GroupRows(Board,'swimlanes','_id');
  Users:=GroupRows(Board,'users','_id');
  if Board.Find('labels')<>nil then Labels:=GroupRows(Board,'labels','_id')
  else Labels:=TFPHashObjectList.Create(True);
  try
    Header:=TJSONArray.Create(['Name','Group','Status','Person','Date','Timeline','Tags','Priority','Description','Item ID']);
    Report.Add(Header);
    Cards:=Board.Arrays['cards'];
    Definitions:=Board.Get('customFields',TJSONArray(nil));
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if Card.Get('archived',False) or (Card.Get('deletedAt','')<>'') or (Card.Get('linkedId','')<>'') then Continue;
      if Definitions=nil then Fields:=TJSONObject.Create
      else Fields:=ExportCardFields(Card,Definitions,ectJSON,True);
      CardFields.Add(Card.Get('_id',''),Fields);
      for J:=0 to Fields.Count-1 do
      begin
        Field:=Fields.Names[J];
        if (((Pos('|',Field)>0) or (Pos('|'+LowerCase(Trim(Field))+'|',Reserved)=0))) and (Columns.IndexOf(Field)<0) then
          Columns.Add(Field);
      end;
    end;
    for Field in Columns do Header.Add(Field);
    for I:=0 to Cards.Count-1 do
    begin
      Card:=Cards.Objects[I];
      if Card.Get('archived',False) or (Card.Get('deletedAt','')<>'') or (Card.Get('linkedId','')<>'') then Continue;
      Title:=Trim(Card.Get('title',''));
      if Title='' then Title:='Untitled';
      Lane:=Lookup(Lanes,Card.Get('swimlaneId',''),'title');
      if Lane='Default' then Lane:='';
      People:=''; Tags:='';
      for Field in ['assignees','members'] do
      begin
        Values:=Card.Get(Field,TJSONArray(nil));
        if Values=nil then Continue;
        for J:=0 to Values.Count-1 do Append(People,Lookup(Users,Values.Strings[J],'username'));
      end;
      Values:=Card.Get('labelIds',TJSONArray(nil));
      if Values<>nil then for J:=0 to Values.Count-1 do
        Append(Tags,StringReplace(Lookup(Labels,Values.Strings[J],'name'),',',' ',[rfReplaceAll]));
      Due:=Day('dueAt'); Start:=Day('startAt'); Timeline:='';
      if (Start<>'') and (Due<>'') then Timeline:=Start+' - '+Due;
      Fields:=TJSONObject(CardFields.Find(Card.Get('_id','')));
      Row:=TJSONArray.Create([Title,Lane,Lookup(Lists,Card.Get('listId',''),'title'),People,Due,Timeline,
        Tags,Fields.Get('Priority',''),Card.Get('description',''),Card.Get('_id','')]);
      Report.Add(Row);
      for Field in Columns do
      begin
        Value:=Fields.Find(Field);
        if Value=nil then Row.Add('') else Row.Add(Value.Clone);
      end;
    end;
    Sheet:=LowerCase(Board.Get('title',''));
    for I:=1 to Length(Sheet) do if Sheet[I] in ['\','/','?','*','[',']',':'] then Sheet[I]:=' ';
    Sheet:=Trim(Sheet);
    if Sheet='' then Sheet:='board';
    WriteBoardDocument(Output,nil,'',True,nil,'','',nil,False,False,Report,XmlText(UTF8Encode(Copy(UTF8Decode(Sheet),1,31))));
  finally
    CardFields.Free; Columns.Free; Labels.Free; Users.Free; Lanes.Free; Lists.Free; Report.Free;
  end;
end;

end.
