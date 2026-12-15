unit wlzipimp;
{$mode objfpc}{$H+}{$CODEPAGE UTF8}

interface

uses Classes, fpjson;

type TOfficeSearchKind = (oskWord, oskPresentation, oskWorkbook);

function ZipAttachmentName(const Value: string; Used: TStringList): string;
function ReadBoardZip(const Bytes: RawByteString): TJSONObject;
function GrainDatabase(Input: TStream; Extract: Boolean; out DatabasePath, SidecarPath, GrainPrefix: string; out RollbackJournal: Boolean): Boolean;
function GrainStoredFile(Input: TStream; const GrainPrefix, Folder: string; Leaves: TStrings; Extract: Boolean;
  out Output: TStream; MaxSize: Int64 = High(Int64)): Boolean;
function BrowseBoardZip(Input: TStream; Names: TStrings; const Member: string; out Download: TStream): TJSONObject;
function ReadWorkbookRows(const Bytes: RawByteString; SheetNames: TStrings = nil; Date1904: PBoolean = nil): TJSONArray;
function ReadZipMember(const Bytes:RawByteString; const Name:string; out Content:RawByteString):Boolean;
function ReadOfficeSearchText(Input: TStream; Limit: Integer; Kind: TOfficeSearchKind): string;
function ReadTrelloZip(const Bytes: RawByteString): TJSONArray;
function ReadMarkdownZip(const Bytes: RawByteString; IncludeTables:Boolean=False; IncludeIssues:Boolean=False): TJSONArray;

implementation

uses SysUtils, StrUtils, zipper, jsonparser, base64, DOM, XMLRead, XMLReader, XMLTextReader, XMLUtils, paszlib, wltmp;

const
  MaxArchive = 64 * 1024 * 1024;
  MaxEntry = 32 * 1024 * 1024;
  MaxEntries = 4096;
  AttachmentPrefix = 'attachments/';

type
  TZipEntryStream = class(TMemoryStream)
    Limit: Int64;
    function Write(const Buffer; Count: Longint): Longint; override;
  end;

  TBoardZipReader = class
    Input: TStringStream;
    Files: TStringList;
    Total: Int64;
    Markdown, Trello: Boolean;
    constructor Create(const Bytes: RawByteString);
    destructor Destroy; override;
    procedure OpenInput(Sender: TObject; var Stream: TStream);
    procedure CloseInput(Sender: TObject; var Stream: TStream);
    procedure CreateEntry(Sender: TObject; var Stream: TStream; Item: TFullZipFileEntry);
    procedure FinishEntry(Sender: TObject; var Stream: TStream; Item: TFullZipFileEntry);
    function ReadEntry(const Name: string; out Bytes: RawByteString): Boolean;
  end;

type
  TArchiveSpool = class(TPrivateTempStream)
    Limit: Int64;
    function Write(const Buffer; Count: Longint): Longint; override;
  end;

  TArchiveZipReader = class
    Input, Output: TStream;
    Selected: string;
    Size: Int64;
    CRC: Cardinal;
    ForceSpool: Boolean;
    destructor Destroy; override;
    procedure OpenInput(Sender: TObject; var Stream: TStream);
    procedure CloseInput(Sender: TObject; var Stream: TStream);
    procedure CreateEntry(Sender: TObject; var Stream: TStream; Item: TFullZipFileEntry);
    procedure FinishEntry(Sender: TObject; var Stream: TStream; Item: TFullZipFileEntry);
    function Extract(Archive: TUnZipper; Item: TFullZipFileEntry): TStream;
  end;

function TArchiveSpool.Write(const Buffer; Count: Longint): Longint;
begin
  if (Count < 0) or (Count > Limit - Position) then raise EConvertError.Create('ZIP entry exceeds its size');
  Result := inherited Write(Buffer, Count);
end;

destructor TArchiveZipReader.Destroy;
begin
  Output.Free;
  inherited Destroy;
end;

procedure TArchiveZipReader.OpenInput(Sender: TObject; var Stream: TStream);
begin
  Input.Position := 0;
  Stream := Input;
end;

procedure TArchiveZipReader.CloseInput(Sender: TObject; var Stream: TStream);
begin
  Stream := nil;
end;

procedure TArchiveZipReader.CreateEntry(Sender: TObject; var Stream: TStream; Item: TFullZipFileEntry);
begin
  if (Output <> nil) or (Item.ArchiveFileName <> Selected) or Item.IsDirectory or Item.IsLink or
    (Item.Size <> Size) or (Item.CRC32 <> CRC) then raise EConvertError.Create('Invalid ZIP entry');
  if not ForceSpool and (Size <= 8 * 1024 * 1024) then
  begin
    Output := TZipEntryStream.Create;
    TZipEntryStream(Output).Limit := Size;
  end
  else
  begin
    Output := TArchiveSpool.Create;
    TArchiveSpool(Output).Limit := Size;
  end;
  Stream := Output;
end;

procedure TArchiveZipReader.FinishEntry(Sender: TObject; var Stream: TStream; Item: TFullZipFileEntry);
begin
  Stream := nil; // Reader owns the result until Extract transfers it.
end;

function TArchiveZipReader.Extract(Archive: TUnZipper; Item: TFullZipFileEntry): TStream;
var Selection: TStringList; Buffer: array[0..65535] of AnsiChar; Count: LongInt; Actual: Cardinal;
begin
  Selected := Item.ArchiveFileName;
  Size := Item.Size;
  CRC := Item.CRC32;
  Selection := TStringList.Create;
  try
    Selection.Add(Selected);
    Archive.UnZipFiles(Selection);
  finally Selection.Free; end;
  if (Output = nil) or (Output.Size <> Size) then raise EConvertError.Create('Incomplete ZIP entry');
  // FPC checks deflated members, but not the CRC of stored members.
  Output.Position := 0;
  Actual := 0;
  repeat
    Count := Output.Read(Buffer, SizeOf(Buffer));
    if Count > 0 then Actual := crc32(Actual, @Buffer[0], Count);
  until Count <= 0;
  if Actual <> CRC then raise EConvertError.Create('Invalid ZIP entry checksum');
  Output.Position := 0;
  Result := Output;
  Output := nil;
end;

function ReadOfficeSearchText(Input: TStream; Limit: Integer; Kind: TOfficeSearchKind): string;
const
  WordMember = 'word/document.xml';
  SharedMember = 'xl/sharedStrings.xml';
  SharedKey = '!';
  MaxParts = 200;
  MaxExpanded = 96 * 1024 * 1024;
  Transitional = 'http://schemas.openxmlformats.org/';
  Strict = 'http://purl.oclc.org/ooxml/';
var Archive: TUnZipper; Zip: TArchiveZipReader; Item: TFullZipFileEntry;
  Selected, Shared: TStringList; Text: TMemoryStream; Settings: TXMLReaderSettings;
  I, Part, Count: Integer; Expanded: Int64; Name, Number, PartPrefix, PartKey: string; Digit: Char;
  RootName, RootNamespace, TextNamespace: XMLString;

  procedure Append(const Value: string);
  begin
    if Length(Value) > Limit - Text.Size then raise EConvertError.Create('Office text exceeds limit');
    if Value <> '' then Text.WriteBuffer(Value[1], Length(Value));
  end;

  function MatchesNamespace(const URI, Suffix: XMLString): Boolean;
  begin
    Result := (URI = Transitional + Suffix + '/2006/main') or (URI = Strict + Suffix + '/main');
  end;

  procedure AppendPart(const Entry: TFullZipFileEntry; IsSharedPart: Boolean);
  var XML: TStream; Reader: TXMLTextReader; Cell: TMemoryStream;
    TextDepth, CellDepth, InlineDepth, Index: Integer; TextNode: Boolean;
    ExpectedRoot: XMLString; CellKind, Value: string;

    procedure WorkbookNode;
    begin
      case Reader.NodeType of
        ntElement:
          begin
            TextDepth := -1;
            if not TextNode then Exit;
            if IsSharedPart then
            begin
              if (Reader.Depth = 1) and (Reader.LocalName = 'si') then
              begin
                CellDepth := Reader.Depth;
                Cell.Clear;
                // Empty items still occupy a shared string index.
                Shared.Add('');
              end
              else if (CellDepth >= 0) and (Reader.LocalName = 't') then
                TextDepth := Reader.Depth;
            end
            else if Reader.LocalName = 'c' then
            begin
              CellDepth := Reader.Depth;
              InlineDepth := -1;
              CellKind := UTF8Encode(Reader.GetAttribute('t'));
              Cell.Clear;
            end
            else if (CellDepth >= 0) and (Reader.Depth = CellDepth + 1) then
            begin
              if (CellKind = 'inlineStr') and (Reader.LocalName = 'is') then InlineDepth := Reader.Depth
              else if (CellKind <> 'inlineStr') and (Reader.LocalName = 'v') then TextDepth := Reader.Depth;
            end
            else if (InlineDepth >= 0) and (Reader.LocalName = 't') then TextDepth := Reader.Depth;
          end;
        ntText, ntWhitespace, ntSignificantWhitespace:
          if (TextDepth >= 0) and (Reader.Depth = TextDepth + 1) then
          begin
            Value := UTF8Encode(Reader.Value);
            if Length(Value) > Limit - Cell.Size then raise EConvertError.Create('Workbook cell exceeds limit');
            if Value <> '' then Cell.WriteBuffer(Value[1], Length(Value));
          end;
        ntEndElement:
          begin
            TextDepth := -1;
            if not TextNode then Exit;
            if Reader.Depth = InlineDepth then InlineDepth := -1;
            if (Reader.Depth <> CellDepth) or
              (IsSharedPart and (Reader.LocalName <> 'si')) or
              (not IsSharedPart and (Reader.LocalName <> 'c')) then Exit;
            CellDepth := -1;
            SetString(Value, PChar(Cell.Memory), Cell.Size);
            if IsSharedPart then Shared[Shared.Count - 1] := Value
            else
            begin
              if CellKind = 's' then
              begin
                if not TryStrToInt(Trim(Value), Index) or (Index < 0) or (Index >= Shared.Count) then Exit;
                Value := Shared[Index];
              end;
              if Value <> '' then
              begin
                Append(Value);
                Append(' ');
              end;
            end;
          end;
      end;
    end;

  begin
    XML := Zip.Extract(Archive, Entry);
    Reader := nil;
    Cell := nil;
    try
      Reader := TXMLTextReader.Create(XML, '', Settings);
      if Kind = oskWorkbook then Cell := TMemoryStream.Create;
      ExpectedRoot := RootName;
      if IsSharedPart then ExpectedRoot := 'sst';
      TextDepth := -1;
      CellDepth := -1;
      InlineDepth := -1;
      while Reader.Read do
      begin
        if Reader.Depth > 128 then raise EConvertError.Create('Office XML nesting exceeds limit');
        TextNode := MatchesNamespace(Reader.NamespaceURI, TextNamespace);
        if (Reader.NodeType = ntElement) and (Reader.Depth = 0) and
          ((Reader.LocalName <> ExpectedRoot) or not MatchesNamespace(Reader.NamespaceURI, RootNamespace)) then
          raise EConvertError.Create('Invalid Office XML root');
        if Kind = oskWorkbook then
        begin
          WorkbookNode;
          Continue;
        end;
        case Reader.NodeType of
          ntElement:
            begin
              TextDepth := -1;
              if not TextNode then Continue;
              if Reader.LocalName = 't' then TextDepth := Reader.Depth
              else if (Reader.LocalName = 'tab') or (Reader.LocalName = 'br') or
                (Reader.LocalName = 'cr') then Append(' ');
            end;
          ntText, ntWhitespace, ntSignificantWhitespace:
            if (TextDepth >= 0) and (Reader.Depth = TextDepth + 1) then Append(UTF8Encode(Reader.Value));
          ntEndElement:
            begin
              TextDepth := -1;
              if TextNode and (Reader.LocalName = 'p') then Append(' ');
            end;
        end;
      end;
    finally
      Cell.Free;
      Reader.Free;
      XML.Free;
    end;
  end;

begin
  Result := '';
  if (Input.Size <= 0) or (Input.Size > MaxArchive) or (Limit <= 0) then Exit;
  case Kind of
    oskWord:
      begin
        RootName := 'document';
        RootNamespace := 'wordprocessingml';
        TextNamespace := RootNamespace;
      end;
    oskPresentation:
      begin
        RootName := 'sld';
        RootNamespace := 'presentationml';
        TextNamespace := 'drawingml';
        PartPrefix := 'ppt/slides/slide';
      end;
    oskWorkbook:
      begin
        RootName := 'worksheet';
        RootNamespace := 'spreadsheetml';
        TextNamespace := RootNamespace;
        PartPrefix := 'xl/worksheets/sheet';
      end;
  end;
  Archive := TUnZipper.Create;
  Zip := TArchiveZipReader.Create;
  Selected := TStringList.Create;
  Shared := TStringList.Create;
  Text := TMemoryStream.Create;
  Settings := TXMLReaderSettings.Create;
  try
    try
      Zip.Input := Input;
      Archive.OnOpenInputStream := @Zip.OpenInput;
      Archive.OnCloseInputStream := @Zip.CloseInput;
      Archive.OnCreateStream := @Zip.CreateEntry;
      Archive.OnDoneStream := @Zip.FinishEntry;
      Archive.Examine;
      if Archive.Entries.Count > MaxEntries then Exit;
      Selected.Sorted := True;
      Selected.Duplicates := dupError;
      for I := 0 to Archive.Entries.Count - 1 do
      begin
        Item := Archive.Entries[I];
        Name := Item.ArchiveFileName;
        if Kind = oskWord then
        begin
          if Name <> WordMember then Continue;
          PartKey := '0';
        end
        else if (Kind = oskWorkbook) and (Name = SharedMember) then PartKey := SharedKey
        else
        begin
          if not AnsiStartsStr(PartPrefix, Name) or not AnsiEndsStr('.xml', Name) then Continue;
          Number := Copy(Name, Length(PartPrefix) + 1, Length(Name) - Length(PartPrefix) - 4);
          for Digit in Number do
            if not (Digit in ['0'..'9']) then begin Number := ''; Break; end;
          if not TryStrToInt(Number, Part) or (Part <= 0) then Continue;
          PartKey := Format('%.10d', [Part]);
        end;
        if Item.IsLink or Item.IsDirectory or (Item.Size <= 0) or (Item.Size > Limit) then Exit;
        Selected.AddObject(PartKey, Item);
      end;
      Settings.Namespaces := True;
      Settings.DisallowDoctype := True;
      Settings.ExpandEntities := True;
      Settings.PreserveWhitespace := True;
      Settings.CDSectionsAsText := True;
      Settings.ConformanceLevel := clDocument;
      Settings.MaxChars := Limit;
      Expanded := 0;
      if (Selected.Count > 0) and (Selected[0] = SharedKey) then
      begin
        Item := TFullZipFileEntry(Selected.Objects[0]);
        Expanded := Item.Size;
        AppendPart(Item, True);
        Selected.Delete(0);
      end;
      Count := Selected.Count;
      if Count > MaxParts then Count := MaxParts;
      for I := 0 to Count - 1 do
      begin
        Item := TFullZipFileEntry(Selected.Objects[I]);
        Inc(Expanded, Item.Size);
        if Expanded > MaxExpanded then Exit;
        AppendPart(Item, False);
        if I < Count - 1 then Append(' ');
      end;
      if Text.Size > 0 then SetString(Result, PChar(Text.Memory), Text.Size);
    except
      on E: Exception do Result := ''; // Keep the original file available even when it cannot be indexed.
    end;
  finally
    Settings.Free;
    Text.Free;
    Shared.Free;
    Selected.Free;
    Archive.Free;
    Zip.Free;
  end;
end;

function ZipAttachmentName(const Value: string; Used: TStringList): string;
var C: Char; Name, Stem, Extension: string; Dot, Number: Integer;
begin
  Name := '';
  for C in Value do
    if (C < ' ') or (C in ['/', '\', ':', '*', '?', '"', '<', '>', '|', #127]) then Name := Name + '-'
    else Name := Name + C;
  Name := Trim(Name);
  while (Name <> '') and (Name[Length(Name)] = '.') do Delete(Name, Length(Name), 1);
  if Name = '' then Name := 'download';
  Dot := RPos('.', Name);
  if Dot > 1 then
  begin
    Stem := Copy(Name, 1, Dot - 1);
    Extension := Copy(Name, Dot, MaxInt);
  end
  else
  begin
    Stem := Name;
    Extension := '';
  end;
  Result := Name;
  Number := 0;
  while Used.IndexOf(Result) >= 0 do
  begin
    Inc(Number);
    Result := Stem + '-' + IntToStr(Number) + Extension;
  end;
  Used.Add(Result);
end;

function TZipEntryStream.Write(const Buffer; Count: Longint): Longint;
begin
  if (Count < 0) or (Position + Count > Limit) then raise EConvertError.Create('ZIP entry exceeds its size');
  Result := inherited Write(Buffer, Count);
end;

constructor TBoardZipReader.Create(const Bytes: RawByteString);
begin
  inherited Create;
  Input := TStringStream.Create(Bytes);
  Files := TStringList.Create;
  Files.OwnsObjects := True;
  Files.CaseSensitive := True;
  Files.Sorted := True;
end;

destructor TBoardZipReader.Destroy;
begin
  Files.Free;
  Input.Free;
  inherited Destroy;
end;

procedure TBoardZipReader.OpenInput(Sender: TObject; var Stream: TStream);
begin
  Input.Position := 0;
  Stream := Input;
end;

procedure TBoardZipReader.CloseInput(Sender: TObject; var Stream: TStream);
begin
  Stream := nil;
end;

procedure TBoardZipReader.CreateEntry(Sender: TObject; var Stream: TStream; Item: TFullZipFileEntry);
var Name, Leaf: string; Data: TZipEntryStream;
begin
  Name := Item.ArchiveFileName;
  if Trello then
  begin
    if Item.IsLink or (Name='') or (Pos(#0,Name)>0) or (Pos('\',Name)>0) or (Pos(':',Name)>0) or
      AnsiStartsStr('/',Name) or (Pos('/../','/'+Name+'/')>0) or (Pos('/./','/'+Name+'/')>0) or
      (Pos('//',Name)>0) then raise EConvertError.Create('Invalid ZIP entry');
  end
  else if Markdown then
  begin
    if Item.IsLink or (Pos(#0,Name)>0) or (Pos('\',Name)>0) or AnsiStartsStr('/',Name) or
      (Pos('/../','/'+Name+'/')>0) then raise EConvertError.Create('Invalid ZIP entry');
  end
  else
  begin
    Leaf := Copy(Name, Length(AttachmentPrefix) + 1, MaxInt);
    if Item.IsLink or (Pos(#0, Name) > 0) or
      ((Name <> 'wekan.json') and (not Trello or (Name <> 'board.json')) and (Name <> AttachmentPrefix) and
        (not AnsiStartsStr(AttachmentPrefix, Name) or (Leaf = '') or
          (Leaf = '.') or (Leaf = '..') or (Pos('/', Leaf) > 0) or
          (Pos('\', Leaf) > 0) or (Pos(':', Leaf) > 0))) then raise EConvertError.Create('Invalid ZIP entry');
  end;
  if (Item.Size < 0) or (Item.Size > MaxEntry) or (Files.Count >= MaxEntries) or
    (Total + Item.Size > MaxArchive) or (Files.IndexOf(Name) >= 0) then
    raise EConvertError.Create('Invalid ZIP entry size or name');
  Inc(Total, Item.Size);
  Data := TZipEntryStream.Create;
  Data.Limit := Item.Size;
  Files.AddObject(Name, Data);
  // The reader must never fall back to extracting an entry to disk.
  Stream := Data;
end;

procedure TBoardZipReader.FinishEntry(Sender: TObject; var Stream: TStream; Item: TFullZipFileEntry);
begin
  if (Stream <> nil) and (Stream.Size <> Item.Size) then raise EConvertError.Create('Incomplete ZIP entry');
end;

function TBoardZipReader.ReadEntry(const Name: string; out Bytes: RawByteString): Boolean;
var Index: Integer; Data: TMemoryStream;
begin
  Bytes := '';
  if not Files.Find(Name, Index) then Exit(False);
  Data := TMemoryStream(Files.Objects[Index]);
  SetLength(Bytes, Data.Size);
  if Data.Size > 0 then Move(Data.Memory^, Bytes[1], Data.Size);
  Result := True;
end;

function ReadMarkdownZip(const Bytes: RawByteString; IncludeTables,IncludeIssues:Boolean): TJSONArray;
var Archive: TUnZipper; Reader: TBoardZipReader; I: Integer; Name, Content: RawByteString;
begin
  if (Length(Bytes)=0) or (Length(Bytes)>MaxArchive) then raise EConvertError.Create('Invalid ZIP size');
  Archive:=TUnZipper.Create;
  Reader:=TBoardZipReader.Create(Bytes);
  Result:=TJSONArray.Create;
  try
    try
      Reader.Markdown:=True;
      Archive.OnOpenInputStream:=@Reader.OpenInput;
      Archive.OnCloseInputStream:=@Reader.CloseInput;
      Archive.OnCreateStream:=@Reader.CreateEntry;
      Archive.OnDoneStream:=@Reader.FinishEntry;
      Archive.UnZipAllFiles;
      for I:=0 to Reader.Files.Count-1 do
      begin
        Name:=Reader.Files[I];
        if AnsiStartsStr('__MACOSX/',Name) or AnsiStartsStr('._',ExtractFileName(Name)) then Continue;
        if not (AnsiEndsText('.md',Name) or AnsiEndsText('.markdown',Name) or
          (IncludeTables and (AnsiEndsText('.csv',Name) or AnsiEndsText('.zip',Name))) or
          (IncludeIssues and (AnsiEndsText('.csv',Name) or AnsiEndsText('.json',Name) or AnsiEndsText('.xlsx',Name)))) then Continue;
        if Reader.ReadEntry(Name,Content) then
          if (IncludeTables and AnsiEndsText('.zip',Name)) or (IncludeIssues and AnsiEndsText('.xlsx',Name)) then
            Result.Add(TJSONObject.Create(['name',Name,'zipBase64',EncodeStringBase64(Content)]))
          else Result.Add(TJSONObject.Create(['name',Name,'text',Content]));
      end;
    except Result.Free; raise; end;
  finally Archive.Free; Reader.Free; end;
end;

function ReadWorkbookRows(const Bytes: RawByteString; SheetNames: TStrings; Date1904: PBoolean): TJSONArray;
var Archive:TUnZipper; Reader:TBoardZipReader; Shared:TStringList; Sheet, Row:TJSONArray;
  Xml:TXMLDocument; Node, Cells, Cell, Value:TDOMNode; I, Column, K:Integer;
  Name,Ref,Text,Kind:string; Raw:RawByteString;
  function XmlOf(const Content:RawByteString):TXMLDocument;
  var Stream:TStringStream;
  begin
    if (Pos(#0,Content)>0) or (Pos('<!DOCTYPE',Content)>0) or (Pos('<!ENTITY',Content)>0) then
      raise EConvertError.Create('Invalid workbook XML');
    Stream:=TStringStream.Create(Content);
    try ReadXMLFile(Result,Stream); finally Stream.Free; end;
  end;
begin
  if (Length(Bytes)=0) or (Length(Bytes)>MaxArchive) then raise EConvertError.Create('Invalid workbook size');
  Archive:=TUnZipper.Create; Reader:=TBoardZipReader.Create(Bytes); Shared:=TStringList.Create;
  Result:=TJSONArray.Create;
  try
    try
      Reader.Markdown:=True;
      Archive.OnOpenInputStream:=@Reader.OpenInput;
      Archive.OnCloseInputStream:=@Reader.CloseInput;
      Archive.OnCreateStream:=@Reader.CreateEntry;
      Archive.OnDoneStream:=@Reader.FinishEntry;
      Archive.UnZipAllFiles;
      if not Reader.ReadEntry('xl/workbook.xml',Raw) then raise EConvertError.Create('Missing workbook');
      if (SheetNames<>nil) or (Date1904<>nil) then
      begin
        if SheetNames<>nil then SheetNames.Clear;
        Xml:=XmlOf(Raw);
        try
          if Date1904<>nil then
          begin
            Date1904^:=False;
            Node:=Xml.DocumentElement.FindNode('workbookPr');
            if Node is TDOMElement then
            begin
              Text:=UTF8Encode(TDOMElement(Node).GetAttribute('date1904'));
              Date1904^:=(Text='1') or SameText(Text,'true');
            end;
          end;
          Cells:=Xml.DocumentElement.FindNode('sheets');
          if (Cells<>nil) and (SheetNames<>nil) then
          begin
            Node:=Cells.FirstChild;
            while Node<>nil do
            begin
              if (Node is TDOMElement) and ((Node.LocalName='sheet') or (Node.NodeName='sheet')) then
                SheetNames.Add(UTF8Encode(TDOMElement(Node).GetAttribute('name')));
              Node:=Node.NextSibling;
            end;
          end;
        finally Xml.Free; end;
      end;
      if Reader.ReadEntry('xl/sharedStrings.xml',Raw) then
      begin
        Xml:=XmlOf(Raw);
        try
          Node:=Xml.DocumentElement.FirstChild;
          while Node<>nil do
          begin
            if ((Node.LocalName='si') or (Node.NodeName='si')) then Shared.Add(UTF8Encode(Node.TextContent));
            Node:=Node.NextSibling;
          end;
        finally Xml.Free; end;
      end;
      for I:=1 to MaxEntries do
      begin
        Name:='xl/worksheets/sheet'+IntToStr(I)+'.xml';
        if not Reader.ReadEntry(Name,Raw) then Break;
        Xml:=XmlOf(Raw);
        try
          Cells:=Xml.DocumentElement.FindNode('sheetData');
          Sheet:=TJSONArray.Create; Result.Add(Sheet);
          if Cells=nil then Continue;
          Node:=Cells.FirstChild;
          while Node<>nil do
          begin
            if ((Node.LocalName='row') or (Node.NodeName='row')) then
            begin
              Row:=TJSONArray.Create; Sheet.Add(Row);
              Cell:=Node.FirstChild;
              while Cell<>nil do
              begin
                if ((Cell.LocalName='c') or (Cell.NodeName='c')) then
                begin
                  Ref:=UTF8Encode(TDOMElement(Cell).GetAttribute('r'));
                  Kind:=UTF8Encode(TDOMElement(Cell).GetAttribute('t'));
                  Column:=0; K:=1;
                  while (K<=Length(Ref)) and (Ref[K] in ['A'..'Z']) do
                  begin
                    Column:=Column*26+Ord(Ref[K])-Ord('A')+1;
                    if Column>16384 then raise EConvertError.Create('Invalid workbook cell');
                    Inc(K);
                  end;
                  if Column=0 then Column:=Row.Count+1;
                  if Column<=Row.Count then raise EConvertError.Create('Unordered workbook cell');
                  while Row.Count<Column-1 do Row.Add('');
                  Text:='';
                  if Kind='inlineStr' then Value:=Cell.FindNode('is') else Value:=Cell.FindNode('v');
                  if Value<>nil then Text:=UTF8Encode(Value.TextContent);
                  if Kind='s' then
                  begin
                    K:=StrToIntDef(Text,-1);
                    if (K<0) or (K>=Shared.Count) then raise EConvertError.Create('Invalid workbook string reference');
                    Text:=Shared[K];
                  end;
                  Row.Add(Text);
                end;
                Cell:=Cell.NextSibling;
              end;
            end;
            Node:=Node.NextSibling;
          end;
        finally Xml.Free; end;
      end;
      if Result.Count=0 then raise EConvertError.Create('Missing workbook sheets');
    except Result.Free; raise; end;
  finally Shared.Free; Reader.Free; Archive.Free; end;
end;

function ReadZipMember(const Bytes:RawByteString; const Name:string; out Content:RawByteString):Boolean;
var Archive:TUnZipper; Reader:TBoardZipReader;
begin
  if (Length(Bytes)=0) or (Length(Bytes)>MaxArchive) then raise EConvertError.Create('Invalid ZIP size');
  Archive:=TUnZipper.Create;
  Reader:=TBoardZipReader.Create(Bytes);
  try
    Reader.Markdown:=True;
    Archive.OnOpenInputStream:=@Reader.OpenInput;
    Archive.OnCloseInputStream:=@Reader.CloseInput;
    Archive.OnCreateStream:=@Reader.CreateEntry;
    Archive.OnDoneStream:=@Reader.FinishEntry;
    Archive.UnZipAllFiles;
    Result:=Reader.ReadEntry(Name,Content);
  finally Reader.Free; Archive.Free; end;
end;

function ReadTrelloZip(const Bytes: RawByteString): TJSONArray;
var Archive: TUnZipper; Reader: TBoardZipReader; Raw: RawByteString;
  Data, Cards, Attachments, Files: TJSONData;
  Board, Card, Attachment: TJSONObject; B, I, J: Integer;
  Name, Id, Member, Directory, Leaf, Candidate, Scope: string;
  Used, Paths, LegacyNames: TStringList; DirectoryCounts, ScopeOwners: TJSONObject; Scopes: TStringArray;

  function Parent(const Entry: string): string;
  var At: Integer;
  begin
    At:=RPos('/',Entry);
    Result:=Copy(Entry,1,At);
  end;

  function ScopesOf(const Entry: string): TStringArray;
  var Dir, Stem: string;
  begin
    Dir:=Parent(Entry);
    Stem:=Copy(Entry,1,Length(Entry)-5)+'/';
    Result:=[];
    if Copy(Entry,Length(Dir)+1,MaxInt)<>'board.json' then Result:=[Stem+AttachmentPrefix,Stem];
    if (DirectoryCounts.Get(Dir,0)=1) and ((Dir<>'') or (Paths.Count=1)) then
    begin
      Result:=Concat(Result,[Dir+AttachmentPrefix]);
      if Dir<>'' then Result:=Concat(Result,[Dir]);
    end;
  end;

  function FindFile(const Entry: string): Boolean;
  var Scope: string;
  begin
    Result:=False;
    if (Entry='') or (Entry='.') or (Entry='..') or (Pos('/',Entry)>0) or (Pos('\',Entry)>0) or
      (Pos(':',Entry)>0) or (Pos(#0,Entry)>0) then Exit;
    for Scope in Scopes do
    begin
      if ScopeOwners.Get(Scope,0)<>1 then Continue;
      Candidate:=Scope+Entry;
      if Used.IndexOf(Candidate)>=0 then Continue;
      if Reader.ReadEntry(Candidate,Raw) then
      begin
        Used.Add(Candidate);
        Exit(True);
      end;
    end;
  end;

begin
  if (Length(Bytes)=0) or (Length(Bytes)>MaxArchive) then raise EConvertError.Create('Invalid Trello ZIP size');
  Archive:=TUnZipper.Create; Reader:=TBoardZipReader.Create(Bytes);
  Used:=TStringList.Create; Paths:=TStringList.Create; LegacyNames:=TStringList.Create; DirectoryCounts:=TJSONObject.Create; ScopeOwners:=TJSONObject.Create;
  Result:=TJSONArray.Create;
  try
    try
      Used.CaseSensitive:=True;
      LegacyNames.CaseSensitive:=False;
      Reader.Trello:=True;
      Archive.OnOpenInputStream:=@Reader.OpenInput;
      Archive.OnCloseInputStream:=@Reader.CloseInput;
      Archive.OnCreateStream:=@Reader.CreateEntry;
      Archive.OnDoneStream:=@Reader.FinishEntry;
      Archive.UnZipAllFiles;
      for B:=0 to Reader.Files.Count-1 do
      begin
        Member:=Reader.Files[B];
        Directory:=Parent(Member);
        if not AnsiEndsText('.json',Member) or (Pos('/attachments/','/'+Directory)>0) then Continue;
        if not Reader.ReadEntry(Member,Raw) then Continue;
        Leaf:=Copy(Member,Length(Directory)+1,MaxInt);
        Data:=nil;
        try
          try Data:=GetJSON(Raw); except on E:EJSONParser do Data:=nil; end;
          if Data is TJSONObject then
          begin
            Board:=TJSONObject(Data);
            if (Trim(Board.Get('name',''))<>'') and (Board.Find('lists') is TJSONArray) and
              (Board.Find('cards') is TJSONArray) then
            begin
              Result.Add(Board);
              Data:=nil;
              Paths.Add(Member);
              DirectoryCounts.Integers[Directory]:=DirectoryCounts.Get(Directory,0)+1;
              Continue;
            end;
          end;
          if Leaf='board.json' then raise EConvertError.Create('Invalid Trello board');
        finally Data.Free; end;
      end;
      if Result.Count=0 then raise EConvertError.Create('Missing Trello board JSON');
      for Member in Paths do
        for Scope in ScopesOf(Member) do
          ScopeOwners.Integers[Scope]:=ScopeOwners.Get(Scope,0)+1;
      for B:=0 to Result.Count-1 do
      begin
        Scopes:=ScopesOf(Paths[B]);
        LegacyNames.Clear;
        Cards:=Result.Objects[B].Find('cards');
        for I:=0 to Cards.Count-1 do
        begin
          if not (Cards.Items[I] is TJSONObject) then raise EConvertError.Create('Invalid Trello card');
          Card:=TJSONObject(Cards.Items[I]); Attachments:=Card.Find('attachments');
          if not (Attachments is TJSONArray) then Continue;
          for J:=0 to Attachments.Count-1 do
          begin
            Files:=Attachments.Items[J];
            if not (Files is TJSONObject) then Continue;
            Attachment:=TJSONObject(Files);
            Name:=Attachment.Get('fileName',Attachment.Get('name',''));
            Attachment.Delete('file');
            if Name='' then Continue;
            Id:=Attachment.Get('id','');
            Leaf:=ZipAttachmentName(Name,LegacyNames);
            if ((Id<>'') and FindFile(Id+'_'+Name)) or FindFile(Name) or FindFile(Leaf) then
              Attachment.Add('file',EncodeStringBase64(Raw));
          end;
        end;
      end;
    except FreeAndNil(Result); raise; end;
  finally ScopeOwners.Free; DirectoryCounts.Free; LegacyNames.Free; Paths.Free; Used.Free; Reader.Free; Archive.Free; end;
end;

// A present super-journal marks an interrupted commit. Validate its
// relationship to the staged rollback journal, then detach the external
// pathname so SQLite only recovers the private copy of WeKan's database.
procedure PrepareGrainRollback(Archive: TUnZipper; Reader: TArchiveZipReader;
  Sidecar: TFullZipFileEntry; const SidecarPath: string);
const Magic = #$D9#$D5#$05#$F9#$20#$A1#$63#$D7;
var Journal, SuperData: TStream; Trailer, SuperName, Target, Entry, Entries, Expected: RawByteString;
  NameLength, Checksum, Actual: Cardinal; I, Start, Stop: Integer;
  SuperEntry, Item: TFullZipFileEntry; Linked: Boolean;
  function WordAt(const Data: RawByteString; Offset: Integer): Cardinal;
  begin
    Result := (Cardinal(Ord(Data[Offset])) shl 24) or (Cardinal(Ord(Data[Offset+1])) shl 16) or
      (Cardinal(Ord(Data[Offset+2])) shl 8) or Cardinal(Ord(Data[Offset+3]));
  end;
begin
  Journal := TFileStream.Create(SidecarPath, fmOpenReadWrite or fmShareExclusive);
  try
    SetLength(Trailer, 16);
    Journal.Position := Journal.Size - Length(Trailer);
    Journal.ReadBuffer(Trailer[1], Length(Trailer));
    if Copy(Trailer, 9, 8) <> Magic then Exit;
    NameLength := WordAt(Trailer, 1);
    Checksum := WordAt(Trailer, 5);
    if (NameLength = 0) or (NameLength > 4096) or (NameLength > Journal.Size-532) then
      raise Exception.Create('Invalid super-journal reference');
    SetLength(SuperName, NameLength);
    Journal.Position := Journal.Size - 16 - NameLength;
    Journal.ReadBuffer(SuperName[1], NameLength);
    Actual := 0;
    for I := 1 to Length(SuperName) do Inc(Actual, Ord(SuperName[I]));
    if (Actual <> Checksum) or (Pos(#0, SuperName) > 0) then
      raise Exception.Create('Invalid super-journal checksum');
    SuperName := StringReplace(SuperName, '\', '/', [rfReplaceAll]);
    Target := ExtractFileName(SuperName);
    Expected := ExtractFilePath(SuperName) + ExtractFileName(Sidecar.ArchiveFileName);
    if ExtractFilePath(SuperName) = '' then Expected := '/data/files/db/' + ExtractFileName(Sidecar.ArchiveFileName);
    if (Pos('-mj', Target) < 2) or (Pos(':', Target) > 0) then
      raise Exception.Create('Invalid super-journal name');
    SuperEntry := nil;
    for I := 0 to Archive.Entries.Count - 1 do
    begin
      Item := Archive.Entries[I];
      if Item.ArchiveFileName <> ExtractFilePath(Sidecar.ArchiveFileName) + Target then Continue;
      if (SuperEntry <> nil) or Item.IsLink or Item.IsDirectory or (Item.Size = 0) or (Item.Size > 65536) then
        raise Exception.Create('Invalid backup super-journal');
      SuperEntry := Item;
    end;
    if SuperEntry = nil then raise Exception.Create('Backup super-journal is missing');
    SuperData := Reader.Extract(Archive, SuperEntry);
    try
      SetLength(Entries, SuperData.Size);
      SuperData.ReadBuffer(Entries[1], Length(Entries));
    finally SuperData.Free; end;
    Start := 1;
    Linked := False;
    for Stop := 1 to Length(Entries) do
      if Entries[Stop] = #0 then
      begin
        Entry := StringReplace(Copy(Entries, Start, Stop - Start), '\', '/', [rfReplaceAll]);
        if (Entry = Expected) or ((ExtractFilePath(SuperName) = '') and
          (Entry = Copy(Expected, 2, MaxInt))) then Linked := True;
        Start := Stop + 1;
      end;
    if not Linked or (Start <> Length(Entries) + 1) then
      raise Exception.Create('Backup super-journal does not list the rollback journal');
    Journal.Size := Journal.Size - 20 - NameLength;
  finally Journal.Free; end;
end;

function GrainDatabase(Input: TStream; Extract: Boolean; out DatabasePath, SidecarPath, GrainPrefix: string; out RollbackJournal: Boolean): Boolean;
const DatabaseBase = 'data/files/db/wekan';
var Archive: TUnZipper; Reader: TArchiveZipReader; Item, Database, Sidecar: TFullZipFileEntry;
  Output: TStream; Name, ShortName, LongName, Wrapper, Prefix, Component, Suffix: string; I: Integer;
begin
  Result := False;
  DatabasePath := '';
  SidecarPath := '';
  GrainPrefix := '';
  Database := nil;
  Sidecar := nil;
  RollbackJournal := False;
  Archive := TUnZipper.Create;
  Reader := TArchiveZipReader.Create;
  try
    Reader.Input := Input;
    Reader.ForceSpool := True;
    Archive.OnOpenInputStream := @Reader.OpenInput;
    Archive.OnCloseInputStream := @Reader.CloseInput;
    Archive.OnCreateStream := @Reader.CreateEntry;
    Archive.OnDoneStream := @Reader.FinishEntry;
    Archive.Examine;
    if Archive.Entries.Count > MaxEntries then Exit;
    for I := 0 to Archive.Entries.Count - 1 do
    begin
      Item := Archive.Entries[I];
      Name := Item.ArchiveFileName;
      Suffix := DatabaseBase + ExtractFileExt(Name);
      if not ((ExtractFileExt(Name) = '.db') or (ExtractFileExt(Name) = '.sqlite')) or
        not AnsiEndsStr(Suffix, Name) then Continue;
      Wrapper := Copy(Name, 1, Length(Name) - Length(Suffix));
      if Wrapper <> '' then
      begin
        if not AnsiEndsStr('/', Wrapper) or (Pos('\', Wrapper) > 0) or
          (Pos(':', Wrapper) > 0) or (Pos(#0, Wrapper) > 0) then Continue;
        SetLength(Wrapper, Length(Wrapper) - 1);
        Component := '';
        for Component in SplitString(Wrapper, '/') do
          if (Component = '') or (Component = '.') or (Component = '..') then Break;
        if (Component = '') or (Component = '.') or (Component = '..') then Continue;
        Wrapper := Wrapper + '/';
      end;
      if (Database <> nil) or Item.IsLink or Item.IsDirectory or (Item.Size < 512) then Exit;
      Database := Item;
      GrainPrefix := Wrapper;
    end;
    if Database = nil then Exit;
    Prefix := GrainPrefix + DatabaseBase;
    ShortName := Prefix + '.wal';
    LongName := Database.ArchiveFileName + '-wal';
    for I := 0 to Archive.Entries.Count - 1 do
    begin
      Item := Archive.Entries[I];
      Name := Item.ArchiveFileName;
      if (Name = ShortName) or (Name = LongName) then
      begin
        if (Sidecar <> nil) or Item.IsLink or Item.IsDirectory or ((Item.Size <> 0) and (Item.Size < 32)) then Exit;
      end
      else if (Name = Prefix + '.nal') or (Name = Database.ArchiveFileName + '-journal') then
      begin
        if (Sidecar <> nil) or Item.IsLink or Item.IsDirectory or ((Item.Size <> 0) and (Item.Size <= 512)) then Exit;
        RollbackJournal := True;
      end
      else
      begin
        if (Name = Prefix + '.sqlite-wal') or (Name = Prefix + '.db-wal') or
           (Name = Prefix + '.sqlite-journal') or (Name = Prefix + '.db-journal') then Exit;
        Continue;
      end;
      Sidecar := Item;
    end;
    if Extract then
    begin
      Output := Reader.Extract(Archive, Database);
      try DatabasePath := TPrivateTempStream(Output).ReleaseFile; finally Output.Free; end;
      try
        if (Sidecar <> nil) and (Sidecar.Size > 0) then
        begin
          Output := Reader.Extract(Archive, Sidecar);
          try SidecarPath := TPrivateTempStream(Output).ReleaseFile; finally Output.Free; end;
          if RollbackJournal then PrepareGrainRollback(Archive, Reader, Sidecar, SidecarPath);
        end;
      except
        if SidecarPath <> '' then
        begin
          DeleteFile(SidecarPath);
          RemoveDir(ExcludeTrailingPathDelimiter(ExtractFilePath(SidecarPath)));
          SidecarPath := '';
        end;
        DeleteFile(DatabasePath);
        RemoveDir(ExcludeTrailingPathDelimiter(ExtractFilePath(DatabasePath)));
        DatabasePath := '';
        raise;
      end;
    end;
    Result := True;
  finally
    Archive.Free;
    Reader.Free;
  end;
end;

function GrainStoredFile(Input: TStream; const GrainPrefix, Folder: string; Leaves: TStrings; Extract: Boolean;
  out Output: TStream; MaxSize: Int64): Boolean;
var Archive: TUnZipper; Reader: TArchiveZipReader; Item, Selected: TFullZipFileEntry;
  Prefix, Name: string; I, Rank, Best: Integer; Duplicate: Boolean;
begin
  Result := False;
  Output := nil;
  Selected := nil;
  Duplicate := False;
  Best := MaxInt;
  Prefix := GrainPrefix + 'data/files/' + Folder + '/';
  Archive := TUnZipper.Create;
  Reader := TArchiveZipReader.Create;
  try
    Reader.Input := Input;
    Archive.OnOpenInputStream := @Reader.OpenInput;
    Archive.OnCloseInputStream := @Reader.CloseInput;
    Archive.OnCreateStream := @Reader.CreateEntry;
    Archive.OnDoneStream := @Reader.FinishEntry;
    Archive.Examine;
    if Archive.Entries.Count > MaxEntries then Exit;
    for I := 0 to Archive.Entries.Count - 1 do
    begin
      Item := Archive.Entries[I];
      Name := Item.ArchiveFileName;
      if not AnsiStartsStr(Prefix, Name) then Continue;
      Rank := Leaves.IndexOf(Copy(Name, Length(Prefix) + 1, MaxInt));
      if (Rank < 0) or (Rank > Best) then Continue;
      if Rank = Best then
      begin
        Duplicate := True;
        Continue;
      end;
      Selected := Item;
      Best := Rank;
      Duplicate := False;
    end;
    if (Selected = nil) or Duplicate or Selected.IsLink or Selected.IsDirectory or (Selected.Size < 0) or (Selected.Size > MaxSize) then Exit;
    if Extract then Output := Reader.Extract(Archive, Selected);
    Result := True;
  finally
    Archive.Free;
    Reader.Free;
  end;
end;

function BrowseBoardZip(Input: TStream; Names: TStrings; const Member: string; out Download: TStream): TJSONObject;
var Archive: TUnZipper; Reader: TArchiveZipReader; Item, Manifest, Payload: TFullZipFileEntry;
  Raw: RawByteString; Parsed: TJSONData; Name, Leaf: string; I: Integer; Contents: TStream;
begin
  Result := nil;
  Download := nil;
  Archive := TUnZipper.Create;
  Reader := TArchiveZipReader.Create;
  Parsed := nil;
  Manifest := nil;
  Payload := nil;
  try
    Reader.Input := Input;
    Archive.OnOpenInputStream := @Reader.OpenInput;
    Archive.OnCloseInputStream := @Reader.CloseInput;
    Archive.OnCreateStream := @Reader.CreateEntry;
    Archive.OnDoneStream := @Reader.FinishEntry;
    Archive.Examine;
    if Archive.Entries.Count > MaxEntries then Exit;
    for I := 0 to Archive.Entries.Count - 1 do
    begin
      Item := Archive.Entries[I];
      Name := Item.ArchiveFileName;
      if Item.IsLink or (Item.Size < 0) then Exit;
      if Name = AttachmentPrefix then
      begin
        if not Item.IsDirectory then Exit;
        Continue;
      end;
      if Item.IsDirectory then Exit;
      if Name = 'wekan.json' then
      begin
        if (Manifest <> nil) or (Item.Size = 0) or (Item.Size > MaxEntry) then Exit;
        Manifest := Item;
        Continue;
      end;
      if not AnsiStartsStr(AttachmentPrefix, Name) then Exit;
      Leaf := Copy(Name, Length(AttachmentPrefix) + 1, MaxInt);
      if (Leaf = '') or (Leaf = '.') or (Leaf = '..') or (Pos(#0, Leaf) > 0) or (Pos('/', Leaf) > 0) or
        (Pos('\', Leaf) > 0) or (Pos(':', Leaf) > 0) or (Names.IndexOf(Leaf) >= 0) then Exit;
      Names.Add(Leaf);
      if Leaf = Member then Payload := Item;
    end;
    if (Manifest = nil) or ((Member <> '') and (Payload = nil)) then Exit;
    Contents := Reader.Extract(Archive, Manifest);
    try
      SetLength(Raw, Contents.Size);
      Contents.ReadBuffer(Raw[1], Length(Raw));
    finally Contents.Free; end;
    Parsed := GetJSON(Raw);
    if not (Parsed is TJSONObject) or not (TJSONObject(Parsed).Find('cards') is TJSONArray) then Exit;
    if Member <> '' then
    begin
      // Resolve the payload against the current directory after reading the manifest.
      Payload := nil;
      for I := 0 to Archive.Entries.Count - 1 do
        if Archive.Entries[I].ArchiveFileName = AttachmentPrefix + Member then
          Payload := Archive.Entries[I];
      if Payload = nil then Exit;
      Download := Reader.Extract(Archive, Payload);
    end;
    Result := TJSONObject(Parsed);
    Parsed := nil;
  finally
    Parsed.Free;
    Archive.Free;
    Reader.Free;
  end;
end;

function ReadBoardZip(const Bytes: RawByteString): TJSONObject;
var Archive: TUnZipper; Reader: TBoardZipReader; Parsed, Data, ArchivePath: TJSONData;
  Board, Entry: TJSONObject; Attachments: TJSONArray; Used: TStringList;
  I: Integer; Content: RawByteString; Member, LegacyName: string;
begin
  Result := nil;
  if (Length(Bytes) = 0) or (Length(Bytes) > MaxArchive) then raise EConvertError.Create('Invalid ZIP size');
  Archive := TUnZipper.Create;
  Reader := TBoardZipReader.Create(Bytes);
  Used := TStringList.Create;
  Parsed := nil;
  try
    Archive.OnOpenInputStream := @Reader.OpenInput;
    Archive.OnCloseInputStream := @Reader.CloseInput;
    Archive.OnCreateStream := @Reader.CreateEntry;
    Archive.OnDoneStream := @Reader.FinishEntry;
    Archive.UnZipAllFiles;
    if not Reader.ReadEntry('wekan.json', Content) then raise EConvertError.Create('Missing board JSON');
    Parsed := GetJSON(Content);
    if not (Parsed is TJSONObject) then raise EConvertError.Create('Invalid board JSON');
    Board := TJSONObject(Parsed);
    Data := Board.Find('attachments');
    if Data <> nil then
    begin
      if not (Data is TJSONArray) then raise EConvertError.Create('Invalid board attachments');
      Attachments := TJSONArray(Data);
      for I := 0 to Attachments.Count - 1 do
      begin
        Entry := Attachments.Objects[I];
        LegacyName := AttachmentPrefix + ZipAttachmentName(Entry.Get('name', ''), Used);
        ArchivePath := Entry.Find('archivePath');
        if ArchivePath = nil then Member := LegacyName
        else if ArchivePath is TJSONString then Member := ArchivePath.AsString
        else raise EConvertError.Create('Invalid attachment archive path');
        if Member = '' then Continue;
        if not AnsiStartsStr(AttachmentPrefix, Member) then raise EConvertError.Create('Invalid attachment archive path');
        if Reader.ReadEntry(Member, Content) then
        begin
          Entry.Delete('file');
          Entry.Add('file', EncodeStringBase64(Content));
        end
        else if ArchivePath <> nil then raise EConvertError.Create('Missing attachment archive entry');
      end;
      for I := Attachments.Count - 1 downto 0 do
        if not (Attachments.Objects[I].Find('file') is TJSONString) then Attachments.Delete(I);
    end;
    Result := TJSONObject.Create;
    Result.Add('board', Board);
    Parsed := nil;
  finally
    Parsed.Free;
    Archive.Free;
    Reader.Free;
    Used.Free;
  end;
end;

end.
