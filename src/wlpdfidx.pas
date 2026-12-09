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
var Child: TProcess; Source: TPrivateTempStream; Text: TMemoryStream;
  Path: string; Started: QWord; Active: Boolean; OutBytes, ErrBytes: Integer;
  Buffer: array[0..8191] of Byte;

  function ReadAvailable(Pipe: TInputPipeStream): Integer;
  begin
    Result := Pipe.NumBytesAvailable;
    if Result > SizeOf(Buffer) then Result := SizeOf(Buffer);
    if Result > 0 then Result := Pipe.Read(Buffer, Result);
  end;

begin
  Result := '';
  if (Input.Size <= 0) or (Input.Size > MaxInput) or (Limit <= 0) then Exit;
  Source := nil;
  Child := nil;
  Text := nil;
  Path := '';
  try
    try
      Source := TPrivateTempStream.Create;
      Input.Position := 0;
      Source.CopyFrom(Input, Input.Size);
      Path := Source.ReleaseFile;
      FreeAndNil(Source);

      Child := TProcess.Create(nil);
      Child.Executable := 'pdftotext';
      Child.Options := [poUsePipes, poNoConsole];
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
      Text := TMemoryStream.Create;
      Started := GetTickCount64;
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
      on E: Exception do Result := ''; // The original upload remains available.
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
