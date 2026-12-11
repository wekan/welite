unit wlpdfidx;
{$mode objfpc}{$H+}

interface

uses Classes;

function ReadPdfSearchText(Input: TStream; Limit: Integer): string;

implementation

{$IF DEFINED(UNIX) OR DEFINED(WINDOWS)}
uses SysUtils, Process, Pipes, wltmp {$IFDEF UNIX}, BaseUnix{$ENDIF};

function ReadPdfSearchText(Input: TStream; Limit: Integer): string;
const
  MaxInput = 64 * 1024 * 1024;
  MaxPages = 200;
  TimeoutMs = 10000;
var Source: TPrivateTempStream;
  Path, Poppler, MuPDF: string; Started: QWord;
  Buffer: array[0..8191] of Byte;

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
      if Directory = '' then Continue;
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

  function Extract(const Executable: string; IsPoppler: Boolean): string;
  var Child: TProcess; Text: TMemoryStream;
    Active: Boolean; OutBytes, ErrBytes: Integer;
  begin
    Result := '';
    if Executable = '' then Exit;
    Child := nil;
    Text := nil;
    try
      try
        Child := TProcess.Create(nil);
        Child.Executable := Executable;
        Child.Options := [poUsePipes, poNoConsole];
        if IsPoppler then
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
        else
        begin
          Child.Parameters.Add('draw');
          Child.Parameters.Add('-q');
          Child.Parameters.Add('-F');
          Child.Parameters.Add('txt');
          Child.Parameters.Add(Path);
          Child.Parameters.Add('1-' + IntToStr(MaxPages));
        end;
        Text := TMemoryStream.Create;
        Child.Execute;
        repeat
          if GetTickCount64 - Started >= TimeoutMs then Exit;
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
          SetString(Result, PChar(Text.Memory), Text.Size);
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
  if (Poppler = '') and (MuPDF = '') then Exit;
  Source := nil;
  Path := '';
  try
    try
      Source := TPrivateTempStream.Create;
      Input.Position := 0;
      Source.CopyFrom(Input, Input.Size);
      Path := Source.ReleaseFile;
      FreeAndNil(Source);

      Started := GetTickCount64;
      Result := Extract(Poppler, True);
      if (Result = '') and (GetTickCount64 - Started < TimeoutMs) then
        Result := Extract(MuPDF, False);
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
