unit wltmp;
{$mode objfpc}{$H+}
interface
uses SysUtils,Classes {$IFDEF UNIX},BaseUnix{$ENDIF};
procedure SetTempRoot(const Root:string);
function NewTempDir:string;

type
  TPrivateTempStream = class(TFileStream)
  private
    FDirectory: string;
  public
    constructor Create;
    destructor Destroy; override;
    function ReleaseFile: string;
  end;

implementation
constructor TPrivateTempStream.Create;
begin
  FDirectory := NewTempDir;
  inherited Create(FDirectory + 'data.tmp', fmCreate);
end;

function TPrivateTempStream.ReleaseFile: string;
begin
  Result := FileName;
  FDirectory := '';
end;

destructor TPrivateTempStream.Destroy;
begin
  inherited Destroy;
  if FDirectory <> '' then
  begin
    DeleteFile(FDirectory + 'data.tmp');
    RemoveDir(ExcludeTrailingPathDelimiter(FDirectory));
  end;
end;

var TempRoot:string='';Counter:LongInt=0;
procedure SetTempRoot(const Root:string);
begin TempRoot:=IncludeTrailingPathDelimiter(ExpandFileName(Root));end;
function NewTempDir:string;
var Root,Name:string;Number:LongInt;Created:Boolean;
begin
  Root:=TempRoot;
  if Root='' then Root:=IncludeTrailingPathDelimiter(GetTempDir)+'wlsql'+PathDelim;
  if not ForceDirectories(Root) and not DirectoryExists(Root) then raise Exception.Create('Could not create temporary root');
  repeat
    Number:=InterLockedIncrement(Counter);
    Name:='t'+LowerCase(IntToHex(Number and $0fffffff,7));
    Result:=Root+Name+PathDelim;
    {$IFDEF UNIX}Created:=fpMkdir(PChar(ExcludeTrailingPathDelimiter(Result)),&700)=0;
    {$ELSE}Created:=CreateDir(ExcludeTrailingPathDelimiter(Result));{$ENDIF}
    if Created then Exit;
    if not DirectoryExists(Result) then raise Exception.Create('Could not reserve private temporary directory');
  until False;
end;
end.
