unit wlpdfidx;
{$mode objfpc}{$H+}
{$IFDEF DARWIN}{$modeswitch objectivec1}{$ENDIF}

interface

uses Classes;

{$IFDEF DARWIN}
function ExtractPdfWithPDFKit(const FileName: string; Limit: Integer): string;
{$ENDIF}

function ReadPdfSearchText(Input: TStream; Limit: Integer): string;

implementation

{$IF DEFINED(UNIX) OR DEFINED(WINDOWS)}
uses SysUtils, Character, Process, Pipes, wltmp, wlsjson {$IFDEF UNIX}, BaseUnix{$ENDIF}
  {$IFDEF DARWIN}, CocoaAll, PDFKit{$ENDIF};

const
  MaxInput = 64 * 1024 * 1024;
  MaxPages = 200;

{$IFDEF DARWIN}
function ExtractPdfWithPDFKit(const FileName: string; Limit: Integer): string;
var Pool: NSAutoreleasePool; Data: NSData; Document: PDFDocument;
  Page: PDFPage; Text, Name: NSString; Count, Index, Bytes: NSUInteger;
  Utf8: PAnsiChar; Chunk: string;
begin
  Result := '';
  if Limit <= 0 then Exit;
  Pool := NSAutoreleasePool.alloc.init;
  try
    Name := NSString(NSString.stringWithUTF8String(PChar(FileName)));
    if Name = nil then Exit;
    Data := NSData(NSData.dataWithContentsOfFile(Name));
    if (Data = nil) or (Data.length > MaxInput) then Exit;
    Document := PDFDocument.alloc.initWithData(Data);
    if Document = nil then Exit;
    try
      if Document.isLocked then Exit;
      Count := Document.pageCount;
      if Count > MaxPages then Count := MaxPages;
      Index := 0;
      while Index < Count do
      begin
        Page := Document.pageAtIndex(Index);
        Inc(Index);
        if Page = nil then Continue;
        Text := Page.string_;
        if Text = nil then Continue;
        if Text.stringByTrimmingCharactersInSet(NSCharacterSet.whitespaceAndNewlineCharacterSet).length = 0 then Continue;
        Bytes := Text.lengthOfBytesUsingEncoding(NSUTF8StringEncoding);
        if Bytes = 0 then Continue;
        if Bytes + Ord(Result <> '') > NSUInteger(Limit - Length(Result)) then Exit('');
        Utf8 := Text.UTF8String;
        if Utf8 = nil then Exit('');
        SetString(Chunk, Utf8, Bytes);
        if Result <> '' then Result := Result + #10;
        Result := Result + Chunk;
      end;
    finally
      Document.release;
    end;
  finally
    Pool.drain;
  end;
end;
{$ENDIF}

type
  TPdfExtractor = (pePoppler, peMuPDF, pePDFKit);

function ReadPdfSearchText(Input: TStream; Limit: Integer): string;
const
  TimeoutMs = 10000;
var Source: TPrivateTempStream;
  Path, Poppler, MuPDF, Header: string; Deadline: QWord;
  RemainingExtractors: Integer;
  Buffer: array[0..8191] of Byte;

  function AttemptDeadline(Count: Integer): QWord;
  var NowTick: QWord;
  begin
    NowTick := GetTickCount64;
    if NowTick >= Deadline then Exit(Deadline);
    Result := NowTick + (Deadline - NowTick) div Count;
  end;

  function FindExtractor(const Name: string): string;
  {$IFDEF UNIX}
  var Paths, Directory, Candidate: string; Separator: SizeInt;
  {$ENDIF}
  begin
    {$IFDEF UNIX}
    Result := '';
    Paths := GetEnvironmentVariable('PATH');
    while Paths <> '' do
    begin
      Separator := Pos(':', Paths);
      if Separator = 0 then Separator := Length(Paths) + 1;
      Directory := Copy(Paths, 1, Separator - 1);
      Delete(Paths, 1, Separator);
      if (Directory = '') or (Directory[1] <> '/') then Continue;
      Candidate := ExpandFileName(IncludeTrailingPathDelimiter(Directory) + Name);
      if FileExists(Candidate) and (fpAccess(PChar(Candidate), X_OK) = 0) then Exit(Candidate);
    end;
    {$ELSE}
    Result := FileSearch(Name + '.exe', GetEnvironmentVariable('PATH'), False);
    {$ENDIF}
  end;

  function ReadAvailable(Pipe: TInputPipeStream): Integer;
  begin
    Result := Pipe.NumBytesAvailable;
    if Result > SizeOf(Buffer) then Result := SizeOf(Buffer);
    if Result > 0 then Result := Pipe.Read(Buffer, Result);
  end;

  function Extract(const Executable: string; Engine: TPdfExtractor; Deadline: QWord): string;
  var Child: TProcess; Text: TMemoryStream;
    Active: Boolean; OutBytes, ErrBytes, Index: Integer;
    UnicodeText: UnicodeString;
  begin
    Result := '';
    if (Executable = '') or (GetTickCount64 >= Deadline) then Exit;
    Child := nil;
    Text := nil;
    try
      try
        Child := TProcess.Create(nil);
        Child.Executable := Executable;
        Child.Options := [poUsePipes, poNoConsole];
        if Engine = pePoppler then
        begin
          Child.Parameters.Add('-q');
          Child.Parameters.Add('-f');
          Child.Parameters.Add('1');
          Child.Parameters.Add('-l');
          Child.Parameters.Add(IntToStr(MaxPages));
          Child.Parameters.Add('-enc');
          Child.Parameters.Add('UTF-8');
          Child.Parameters.Add('-nopgbrk');
          Child.Parameters.Add(Path);
          Child.Parameters.Add('-');
        end
        else if Engine = peMuPDF then
        begin
          Child.Parameters.Add('draw');
          Child.Parameters.Add('-q');
          Child.Parameters.Add('-F');
          Child.Parameters.Add('txt');
          Child.Parameters.Add(Path);
          Child.Parameters.Add('1-' + IntToStr(MaxPages));
        end
        else
        begin
          Child.Parameters.Add('--extract-pdfkit');
          Child.Parameters.Add(Path);
          Child.Parameters.Add(IntToStr(Limit));
        end;
        Text := TMemoryStream.Create;
        Child.Execute;
        repeat
          if GetTickCount64 >= Deadline then Exit;
          Active := Child.Running;
          OutBytes := ReadAvailable(Child.Output);
          if OutBytes > Limit - Text.Size then Exit;
          if OutBytes > 0 then Text.WriteBuffer(Buffer, OutBytes);
          ErrBytes := ReadAvailable(Child.Stderr);
          if (OutBytes <= 0) and (ErrBytes <= 0) then
          begin
            if not Active then Break;
            Sleep(5);
          end;
        until False;
        if (Child.ExitStatus = 0) and (Text.Size > 0) then
        begin
          SetString(Result, PChar(Text.Memory), Text.Size);
          if Pos(#0, Result) > 0 then Exit('');
          CheckUtf8(Result);
          UnicodeText := UTF8Decode(Result);
          for Index := 1 to Length(UnicodeText) do
            if not TCharacter.IsWhiteSpace(UnicodeText[Index]) then Exit;
          Result := '';
        end;
      except
        on E: Exception do Result := '';
      end;
    finally
      if (Child <> nil) and Child.Running then
      begin
        {$IFDEF UNIX}
        fpKill(Child.ProcessID, SIGKILL);
        {$ELSE}
        Child.Terminate(1);
        {$ENDIF}
        Child.WaitOnExit;
      end;
      Child.Free;
      Text.Free;
    end;
  end;

begin
  Result := '';
  if (Input.Size <= 0) or (Input.Size > MaxInput) or (Limit <= 0) then Exit;
  Poppler := FindExtractor('pdftotext');
  MuPDF := FindExtractor('mutool');
  {$IFNDEF DARWIN}
  if (Poppler = '') and (MuPDF = '') then Exit;
  {$ENDIF}
  Source := nil;
  Path := '';
  try
    try
      // Some producers place the PDF header after a short preamble.
      SetLength(Header, 1024);
      Input.Position := 0;
      SetLength(Header, Input.Read(Header[1], Length(Header)));
      if Pos('%PDF-', Header) = 0 then Exit;
      Source := TPrivateTempStream.Create;
      Input.Position := 0;
      Source.CopyFrom(Input, Input.Size);
      Path := Source.ReleaseFile;
      FreeAndNil(Source);

      Deadline := GetTickCount64 + TimeoutMs;
      RemainingExtractors := Ord(Poppler <> '') + Ord(MuPDF <> '') {$IFDEF DARWIN}+ 1{$ENDIF};
      if Poppler <> '' then
      begin
        Result := Extract(Poppler, pePoppler, AttemptDeadline(RemainingExtractors));
        Dec(RemainingExtractors);
      end;
      if (Result = '') and (MuPDF <> '') then
        Result := Extract(MuPDF, peMuPDF, AttemptDeadline(RemainingExtractors));
      {$IFDEF DARWIN}
      if (Result = '') and (GetTickCount64 < Deadline) then
        Result := Extract(ExpandFileName(ParamStr(0)), pePDFKit, Deadline);
      {$ENDIF}
    except
      on E: Exception do Result := ''; // The original upload remains available.
    end;
  finally
    Source.Free;
    if Path <> '' then
    begin
      DeleteFile(Path);
      RemoveDir(ExcludeTrailingPathDelimiter(ExtractFileDir(Path)));
    end;
  end;
end;
{$ELSE}
function ReadPdfSearchText(Input: TStream; Limit: Integer): string;
begin
  Result := '';
end;
{$ENDIF}

end.
