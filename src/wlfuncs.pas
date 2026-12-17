unit wlfuncs;
{$mode objfpc}{$H+}
interface
uses SysUtils,ctypes,wlsjson,wlproj,wlresume,wlclrel {$IFNDEF WLSQLEXT},sqlite3{$ENDIF};
{$IFDEF WLSQLEXT}
function LoadFunctions(Db,ApiTable:Pointer):cint;
{$ELSE}
function RegisterFunctions(Db:Pointer):Boolean;
{$ENDIF}
implementation
uses fpjson,jsonparser;
type
  TFunc=procedure(Context:Pointer;Count:cint;Args:Pointer);cdecl;
  TCreateFunc=function(Db:Pointer;Name:PAnsiChar;Count,Flags:cint;App:Pointer;
    Func:TFunc;Step,Final,Destroy:Pointer):cint;cdecl;
  TVersion=function:cint;cdecl;
  TContextDb=function(Context:Pointer):Pointer;cdecl;
  TColumnMeta=function(Db:Pointer;Database,TableName,ColumnName:PAnsiChar;DataType,Collation:PPAnsiChar;NotNull,PrimaryKey,AutoInc:Pcint):cint;cdecl;
  TValueText=function(Value:Pointer):PAnsiChar;cdecl;
  TValueBytes=function(Value:Pointer):cint;cdecl;
  TResultText=procedure(Context:Pointer;Value:PAnsiChar;Count:cint;Destroy:Pointer);cdecl;
  TResultError=procedure(Context:Pointer;Value:PAnsiChar;Count:cint);cdecl;
  TResultInt=procedure(Context:Pointer;Value:cint);cdecl;
  TArgs=array[0..32] of Pointer;PArgs=^TArgs;
  TApi=array[0..162] of Pointer;PApi=^TApi;
var
  CreateFunc:TCreateFunc;ValueText:TValueText;ValueBytes:TValueBytes;
  ResultInt:TResultInt;ResultText:TResultText;ResultError:TResultError;ContextDb:TContextDb;ColumnMeta:TColumnMeta;
function ReadArg(Value:Pointer):string;
var Text:PAnsiChar;Count:cint;
begin
  Text:=ValueText(Value);Count:=ValueBytes(Value);
  if Count>16*1024*1024 then raise Exception.Create('Oversized typed document');
  if Text=nil then Result:='' else SetString(Result,Text,Count);
end;
type
  TIndexPath=record
    Node:TJSONData;
    Parts:TStringArray;
    Offset:Integer;
    Expanded:Boolean;
  end;
  TIndexPaths=array of TIndexPath;

// Paths that reach the same array advance together, one element at a time.
// A second, independent array on that branch would create parallel keys.
function WalkIndex(Paths:TIndexPaths; Sparse:Boolean; Depth:Integer):Boolean;
var Branch:TJSONArray; Next:TIndexPaths; I,J,K,Slot:Integer; Field:string;
    Expand:array of Boolean; Selected:Boolean;
begin
  if Depth>128 then raise Exception.Create('Index nesting limit');
  Branch:=nil; Selected:=False;
  SetLength(Expand,Length(Paths));
  for I:=0 to High(Paths) do
    with Paths[I] do
      while Node<>nil do
      begin
        if (Node is TJSONArray) and not Expanded then
        begin
          if (Branch<>nil) and (Branch<>Node) then raise Exception.Create('Parallel index arrays');
          Branch:=TJSONArray(Node);
          if Offset<Length(Parts) then
          begin
            Field:=Parts[Offset];
            if TryStrToInt(Field,Slot) and (Slot>=0) and (Slot<Branch.Count) and (IntToStr(Slot)=Field) then
            begin
              for K:=0 to Branch.Count-1 do
                if (Branch.Items[K] is TJSONObject) and (Branch.Objects[K].Find(Field)<>nil) then
                  raise Exception.Create('Ambiguous index path');
              Node:=Branch.Items[Slot];
              Inc(Offset);
              Expanded:=Offset=Length(Parts);
              Selected:=True;
              Break;
            end;
          end;
          Expand[I]:=True;
          Break;
        end;
        if Offset=Length(Parts) then Break;
        if Node is TJSONObject then Node:=TJSONObject(Node).Find(Parts[Offset]) else Node:=nil;
        Inc(Offset);
        Expanded:=False;
      end;
  if Branch=nil then
  begin
    // JSON null and an empty terminal array are keys. Only nil is missing.
    for I:=0 to High(Paths) do if Paths[I].Node<>nil then Exit(True);
    Exit(False);
  end;
  if Selected then
  begin
    J:=0;
    for I:=0 to High(Expand) do if Expand[I] then Inc(J);
    if J=0 then Exit(WalkIndex(Paths,Sparse,Depth+1));
  end;
  Result:=False;
  J:=0;
  repeat
    Next:=Copy(Paths);
    for I:=0 to High(Paths) do
      if Expand[I] then
      begin
        Next[I].Expanded:=True;
        if Branch.Count>0 then Next[I].Node:=Branch.Items[J]
        else if Next[I].Offset<Length(Next[I].Parts) then Next[I].Node:=nil;
      end;
    if WalkIndex(Next,Sparse,Depth+1) then
    begin
      Result:=True;
      if Sparse then Exit;
    end;
    Inc(J);
  until J>=Branch.Count;
end;

procedure IndexCheck(Context:Pointer;Count:cint;Args:Pointer;Sparse:Boolean);
var Doc:TJSONData; Paths:TIndexPaths; I:Integer; Present:Boolean;
begin
  try
    if (Count<2) or (Count>33) then raise Exception.Create('Invalid index arity');
    Doc:=GetJSON(PlainDocument(ReadArg(PArgs(Args)^[0])));
    try
      SetLength(Paths,Count-1);
      for I:=0 to High(Paths) do
      begin
        Paths[I].Node:=Doc;
        Paths[I].Parts:=ReadArg(PArgs(Args)^[I+1]).Split(['.']);
      end;
      Present:=WalkIndex(Paths,Sparse,0);
      ResultInt(Context,Ord(Present or not Sparse));
    finally Doc.Free; end;
  except ResultError(Context,'Invalid document or ambiguous index paths',-1); end;
end;

procedure SparseIndex(Context:Pointer;Count:cint;Args:Pointer);cdecl;
begin IndexCheck(Context,Count,Args,True); end;
procedure ValidateIndex(Context:Pointer;Count:cint;Args:Pointer);cdecl;
begin IndexCheck(Context,Count,Args,False); end;

procedure TypedFunc(Context:Pointer;Count:cint;Args:Pointer);cdecl;
var Value:string;
begin
  try
    if Count<>3 then raise Exception.Create('Invalid argument count');
    Value:=TypedDocument(ReadArg(PArgs(Args)^[0]),ReadArg(PArgs(Args)^[1]),ReadArg(PArgs(Args)^[2]));
    ResultText(Context,PAnsiChar(Value),Length(Value),Pointer(PtrInt(-1))); // SQLITE_TRANSIENT
  except ResultError(Context,'Invalid typed document',-1);end;
end;
procedure PlainFunc(Context:Pointer;Count:cint;Args:Pointer);cdecl;
var Value:string;
begin
  try
    if Count<>1 then raise Exception.Create('Invalid argument count');
    Value:=PlainDocument(ReadArg(PArgs(Args)^[0]));
    ResultText(Context,PAnsiChar(Value),Length(Value),Pointer(PtrInt(-1)));
  except ResultError(Context,'Invalid typed document',-1);end;
end;
// A policy read can redact malformed rows without aborting its SQLite snapshot.
procedure PolicyPlainFunc(Context:Pointer;Count:cint;Args:Pointer);cdecl;
var Value:string;
begin
  try Value:=PlainDocument(ReadArg(PArgs(Args)^[0]));
  except Value:='null';end;
  ResultText(Context,PAnsiChar(Value),Length(Value),Pointer(PtrInt(-1)));
end;
procedure ModelFunc(Context:Pointer;Count:cint;Args:Pointer);cdecl;
var Value:string;
begin
  try
    if Count<>4 then raise Exception.Create('Invalid argument count');
    Value:=ProjectDocument(ReadArg(PArgs(Args)^[0]),ReadArg(PArgs(Args)^[1]),ReadArg(PArgs(Args)^[2]),ReadArg(PArgs(Args)^[3]));
    ResultText(Context,PAnsiChar(Value),Length(Value),Pointer(PtrInt(-1)));
  except ResultError(Context,'Invalid model projection',-1);end;
end;
procedure RelationFunc(Context:Pointer;Count:cint;Args:Pointer);cdecl;
var Value:string;
begin
  try
    if Count<>3 then raise Exception.Create('Invalid argument count');
    Value:=RelationDocument(ReadArg(PArgs(Args)^[0]),ReadArg(PArgs(Args)^[1]),ReadArg(PArgs(Args)^[2]));
    ResultText(Context,PAnsiChar(Value),Length(Value),Pointer(PtrInt(-1)));
  except ResultError(Context,'Invalid relation projection',-1);end;
end;
procedure CloneRelationsFunc(Context:Pointer;Count:cint;Args:Pointer);cdecl;
var Value:string;
begin
  try
    if Count<>3 then raise Exception.Create('Invalid argument count');
    Value:=CloneCardRelations(ReadArg(PArgs(Args)^[0]),ReadArg(PArgs(Args)^[1]),ReadArg(PArgs(Args)^[2]));
    ResultText(Context,PAnsiChar(Value),Length(Value),Pointer(PtrInt(-1)));
  except ResultError(Context,'Invalid clone relations',-1);end;
end;
procedure ResumeFunc(Context:Pointer;Count:cint;Args:Pointer);cdecl;
var Value:string;
begin
  try
    if Count<>2 then raise Exception.Create('Invalid argument count');
    Value:=ResumeDocument(ReadArg(PArgs(Args)^[0]),ReadArg(PArgs(Args)^[1]));
    ResultText(Context,PAnsiChar(Value),Length(Value),Pointer(PtrInt(-1)));
  except ResultError(Context,'Invalid resume token document',-1);end;
end;
procedure MeteorHashFunc(Context:Pointer;Count:cint;Args:Pointer);cdecl;
var Value:string;
begin
  Value:='';
  try if Count=1 then Value:=MeteorTokenHash(ReadArg(PArgs(Args)^[0]));except Value:='';end;
  // Invalid source raw entries cannot match a canonical digest; do not invent one.
  ResultText(Context,PAnsiChar(Value),Length(Value),Pointer(PtrInt(-1)));
end;
procedure ResumeCheckFunc(Context:Pointer;Count:cint;Args:Pointer);cdecl;
var Value:string;At,Stamp,Expiration:Int64;Life:Double;Settings:TFormatSettings;
begin
  try
    if Count<>4 then raise Exception.Create('Invalid argument count');
    Settings:=DefaultFormatSettings;Settings.DecimalSeparator:='.';
    if not TryStrToInt64(ReadArg(PArgs(Args)^[2]),At) or not TryStrToFloat(ReadArg(PArgs(Args)^[3]),Life,Settings) then raise Exception.Create('Invalid time');
    Value:=ResumeStateName(CheckResumeToken(ReadArg(PArgs(Args)^[0]),ReadArg(PArgs(Args)^[1]),At,Life,Stamp,Expiration));
    ResultText(Context,PAnsiChar(Value),Length(Value),Pointer(PtrInt(-1)));
  except ResultError(Context,'Invalid resume token check',-1);end;
end;
procedure StorageFunc(Context:Pointer;Count:cint;Args:Pointer);cdecl;
var Name,Value:string;DataType:PAnsiChar;Db:Pointer;
begin
  try
    if Count<>1 then raise Exception.Create('Invalid argument count');
    Name:=ReadArg(PArgs(Args)^[0]);if (Name='') or (Pos(#0,Name)>0) then raise Exception.Create('Invalid table name');
    Db:=ContextDb(Context);DataType:=nil;
    if ColumnMeta(Db,'main',PAnsiChar(Name),'_ferretdb_sjson',@DataType,nil,nil,nil,nil)<>0 then
      raise Exception.Create('Missing document column');
    if DataType=nil then raise Exception.Create('Missing declared type');
    Value:=LowerCase(string(DataType));
    if (Value<>'blob') and (Value<>'text') then raise Exception.Create('Unsupported storage');
    ResultText(Context,PAnsiChar(Value),Length(Value),Pointer(PtrInt(-1)));
  except ResultError(Context,'Invalid document storage',-1);end;
end;
function RegisterAll(Db:Pointer):cint;
const Flags=1 or $800 or $200000; // UTF8, deterministic, innocuous (no external state)
begin
  Result:=CreateFunc(Db,'ferret_has_sparse_index_key',-1,Flags,nil,@SparseIndex,nil,nil,nil);
  if Result=0 then Result:=CreateFunc(Db,'ferret_validate_compound_index_paths',-1,Flags,nil,@ValidateIndex,nil,nil,nil);
  if Result=0 then Result:=CreateFunc(Db,'ferret_validate_numeric_index_path',2,Flags,nil,@ValidateIndex,nil,nil,nil);
  if Result=0 then Result:=CreateFunc(Db,'wl_sjson',3,Flags,nil,@TypedFunc,nil,nil,nil);
  if Result=0 then Result:=CreateFunc(Db,'wl_plain',1,Flags,nil,@PlainFunc,nil,nil,nil);
  if Result=0 then Result:=CreateFunc(Db,'wl_policy_plain',1,Flags,nil,@PolicyPlainFunc,nil,nil,nil);
  if Result=0 then Result:=CreateFunc(Db,'wl_model',4,Flags,nil,@ModelFunc,nil,nil,nil);
  if Result=0 then Result:=CreateFunc(Db,'wl_relation',3,Flags,nil,@RelationFunc,nil,nil,nil);
  if Result=0 then Result:=CreateFunc(Db,'wl_clone_rel',3,Flags,nil,@CloneRelationsFunc,nil,nil,nil);
  if Result=0 then Result:=CreateFunc(Db,'wl_resume',2,Flags,nil,@ResumeFunc,nil,nil,nil);
  if Result=0 then Result:=CreateFunc(Db,'wl_rescheck',4,Flags,nil,@ResumeCheckFunc,nil,nil,nil);
  if Result=0 then Result:=CreateFunc(Db,'wl_methash',1,Flags,nil,@MeteorHashFunc,nil,nil,nil);
  // Schema state can change: innocuous, but deliberately NOT deterministic.
  if Result=0 then Result:=CreateFunc(Db,'wl_storage',1,1 or $200000,nil,@StorageFunc,nil,nil,nil);
end;
{$IFDEF WLSQLEXT}
function LoadFunctions(Db,ApiTable:Pointer):cint;
var Version:TVersion;
begin
  if ApiTable=nil then Exit(1);
  Pointer(Version):=PApi(ApiTable)^[67];
  if not Assigned(Version) then Exit(1);
  if Version()<3035000 then Exit(1);
  // Stable sqlite3_api_routines offsets from sqlite3ext.h, verified by the C ABI test.
  // Use the host table, never a separately linked SQLite library on its connection.
  Pointer(CreateFunc):=PApi(ApiTable)^[162];Pointer(ValueText):=PApi(ApiTable)^[109];
  Pointer(ValueBytes):=PApi(ApiTable)^[103];Pointer(ResultText):=PApi(ApiTable)^[85];
  Pointer(ResultInt):=PApi(ApiTable)^[82];
  Pointer(ResultError):=PApi(ApiTable)^[80];
  Pointer(ContextDb):=PApi(ApiTable)^[149];Pointer(ColumnMeta):=PApi(ApiTable)^[95];
  if not Assigned(CreateFunc) or not Assigned(ValueText) or not Assigned(ValueBytes) or
    not Assigned(ResultInt) or not Assigned(ResultText) or not Assigned(ResultError) or not Assigned(ContextDb) or not Assigned(ColumnMeta) then Exit(1);
  Result:=RegisterAll(Db);
end;
{$ELSE}
function RegisterFunctions(Db:Pointer):Boolean;
begin Result:=RegisterAll(Db)=0;end;
initialization
  CreateFunc:=TCreateFunc(@sqlite3_create_function_v2);ValueText:=TValueText(@sqlite3_value_text);
  ValueBytes:=TValueBytes(@sqlite3_value_bytes);ResultText:=TResultText(@sqlite3_result_text);
  ResultInt:=TResultInt(@sqlite3_result_int);
  ResultError:=TResultError(@sqlite3_result_error);ContextDb:=TContextDb(@sqlite3_context_db_handle);
  ColumnMeta:=TColumnMeta(@sqlite3_table_column_metadata);
{$ENDIF}
end.
