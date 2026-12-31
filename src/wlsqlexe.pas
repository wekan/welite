unit wlsqlexe;
// Runs the external sqlite3 shell for the WLDB_CLI backend.
// AmigaOS, MorphOS and AROS: FPC's TProcess cannot capture a child's output there,
// so the command runs through dos.library SystemTagList with its output in a file.
{$mode objfpc}{$H+}
interface

const
  // Passed as -init so a user's ~/.sqliterc cannot change the output format.
  SqliteNullInit = {$IFDEF HASAMIGA}'NIL:'{$ELSE}{$IFDEF UNIX}'/dev/null'{$ELSE}'NUL'{$ENDIF}{$ENDIF};

function RunSqliteCommand(const Args: array of string; out Output: string): Boolean;
function SqliteAvailable: Boolean;
{$IFDEF HASAMIGA}
function RunSqliteToFile(const Args: array of string; const OutputPath: string): Boolean;
{$ENDIF}

implementation

uses SysUtils, Classes {$IFDEF HASAMIGA}, exec, utility, amigados, wltmp{$ELSE}, Process{$ENDIF};

{$IFDEF HASAMIGA}
// Quoting that both the AmigaDOS shell and releases/amiga/wlsqlite.c understand.
function Quoted(const Value: string): string;
var I: Integer;
begin
  Result := '"';
  for I := 1 to Length(Value) do
    case Value[I] of
      #0: raise Exception.Create('Invalid sqlite3 argument');
      #10: Result := Result + '*N';
      '*', '"', '$', '`': Result := Result + '*' + Value[I];
    else Result := Result + Value[I];
    end;
  Result := Result + '"';
end;

function RunSqliteToFile(const Args: array of string; const OutputPath: string): Boolean;
var
  Command: AnsiString;
  Input, Target: BPTR;
  Tags: array[0..4] of PtrUInt;
  I: Integer;
begin
  Result := False;
  Command := 'sqlite3';
  for I := 0 to High(Args) do Command := Command + ' ' + Quoted(Args[I]);
  Input := DosOpen('NIL:', MODE_OLDFILE);
  Target := DosOpen(PAnsiChar(AnsiString(OutputPath)), MODE_NEWFILE);
  try
    if (PtrUInt(Input) = 0) or (PtrUInt(Target) = 0) then Exit;
    Tags[0] := SYS_Input;  Tags[1] := PtrUInt(Input);
    Tags[2] := SYS_Output; Tags[3] := PtrUInt(Target);
    Tags[4] := TAG_END;
    // Synchronous: returns the command's return code, or -1 if it could not start.
    Result := SystemTagList(PAnsiChar(Command), PTagItem(@Tags)) = 0;
  finally
    if PtrUInt(Input) <> 0 then DosClose(Input);
    if PtrUInt(Target) <> 0 then DosClose(Target);
  end;
end;

function RunSqliteCommand(const Args: array of string; out Output: string): Boolean;
var Directory, Path: string; Stream: TFileStream;
begin
  Output := '';
  Directory := NewTempDir;
  Path := Directory + 'out.txt';
  try
    Result := RunSqliteToFile(Args, Path);
    if FileExists(Path) then
    begin
      Stream := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
      try
        SetLength(Output, Stream.Size);
        if Output <> '' then Stream.ReadBuffer(Output[1], Length(Output));
      finally Stream.Free; end;
    end;
  finally
    DeleteFile(Path);
    RemoveDir(ExcludeTrailingPathDelimiter(Directory));
  end;
end;
{$ELSE}
function RunSqliteCommand(const Args: array of string; out Output: string): Boolean;
begin
  Result := RunCommand('sqlite3', Args, Output, [poNoConsole]);
end;
{$ENDIF}

function SqliteAvailable: Boolean;
var Output: string;
begin
  try
    Result := RunSqliteCommand(['-batch', ':memory:', 'SELECT 1;'], Output) and
      (Trim(Output) = '1');
  except
    Result := False;
  end;
end;

end.
