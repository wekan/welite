unit wlstore;
{$mode objfpc}{$H+}
interface
uses SysUtils,Classes,HTTPDefs,HTTPProtocol,fpsha256,wlcrypt,wlsvg;
procedure PrivateFileHeaders(Response:TResponse;Revalidate:Boolean=False);
// Full SHA-256 IDs split into 8-character components: stable across platforms,
// case-sensitive database IDs remain distinct on case-insensitive filesystems.
function StoreFilePath(const FilesDir,Kind,Id:string):string;
function SendStoredDownload(Response:TResponse;const Path:string;const Name:string='';const PreviewType:string='';Request:TRequest=nil; Revalidate:Boolean=False):Boolean;
procedure SendStoredStream(Response:TResponse;var Stream:TStream;const Name,PreviewType:string; Request:TRequest=nil);
function RasterAttachment(const FileType:string):Boolean;
function AttachmentTagMatches(const Header,Tag:string):Boolean;
// An SVG attachment as an image (server/lib/svgResponse.js): the whole file
// sanitized on its way out, whatever is stored, under a policy that lets
// nothing run or load, inline unless Download - a download is sanitized too.
// False when it is not a well-formed SVG (then it is only downloaded) or not
// there. Changed and Removed say whether the stored file had active content.
function SendSvgImage(Response:TResponse;const Path,Name:string;Download:Boolean;out Changed:Boolean;out Removed:string):Boolean;
implementation
procedure PrivateFileHeaders(Response:TResponse;Revalidate:Boolean);
begin
  if Revalidate then Response.SetCustomHeader('Cache-Control','private, no-cache')
  else Response.SetCustomHeader('Cache-Control','private, no-store');
  Response.SetCustomHeader('Vary','Cookie, Authorization, X-Auth-Token');
end;

function AttachmentTagMatches(const Header,Tag:string):Boolean;
var I, Start:Integer; Quoted:Boolean; Candidate:string;
begin
  if Trim(Header)='*' then Exit(True);
  Start:=1;
  Quoted:=False;
  for I:=1 to Length(Header)+1 do
  begin
    if I<=Length(Header) then
    begin
      if Header[I]='"' then Quoted:=not Quoted;
      if (Header[I]<>',') or Quoted then Continue;
    end;
    Candidate:=Trim(Copy(Header,Start,I-Start));
    if Copy(Candidate,1,2)='W/' then Delete(Candidate,1,2);
    if Candidate=Tag then Exit(True);
    Start:=I+1;
  end;
  Result:=False;
end;

function RasterAttachment(const FileType:string):Boolean;
begin
  Result:=(FileType='image/png') or (FileType='image/jpeg') or (FileType='image/pjpeg') or
    (FileType='image/gif') or (FileType='image/webp') or (FileType='image/bmp');
end;
function StoreFilePath(const FilesDir,Kind,Id:string):string;
var Digest:string;i:Integer;
begin
  if (Id='') or not ((Kind='attachme') or (Kind='avatars')) then
    raise Exception.Create('Invalid file-store key');
  Digest:=Sha256Hex(RawByteString(Id));
  Result:=IncludeTrailingPathDelimiter(FilesDir)+Kind+PathDelim;
  for i:=0 to 6 do Result:=Result+Copy(Digest,i*8+1,8)+PathDelim;
  Result:=Result+Copy(Digest,57,8)+'.bin';
end;
function DispositionName(const Name:string):string;
var Encoded:string;C:Char;
begin
  Result:='';
  if (Name='') or (Length(Name)>255) then Exit;
  Encoded:='';
  for C in Name do
    case C of
      'A'..'Z','a'..'z','0'..'9','-','.','_':Encoded:=Encoded+C;
      #0..#31,#127,'/','\':Encoded:=Encoded+'_';
    else Encoded:=Encoded+'%'+IntToHex(Ord(C),2);end;
  Result:='; filename="attachment"; filename*=UTF-8'+Chr(39)+Chr(39)+Encoded;
end;
function SendSvgImage(Response:TResponse;const Path,Name:string;Download:Boolean;out Changed:Boolean;out Removed:string):Boolean;
var Stream:TFileStream;Raw,Clean:string;
begin
  Result:=False;Changed:=False;Removed:='';
  try Stream:=TFileStream.Create(Path,fmOpenRead or fmShareDenyWrite);
  except on EFOpenError do Exit;end;
  try
    if Stream.Size>MAX_SVG_BYTES then Exit;
    SetLength(Raw,Stream.Size);
    if Length(Raw)>0 then Stream.ReadBuffer(Raw[1],Length(Raw));
  finally Stream.Free;end;
  if not SanitizeSvg(Raw,Clean,Changed,Removed) then Exit;
  Response.Code:=200;
  Response.ContentType:='image/svg+xml';
  Response.Content:=Clean;
  Response.ContentLength:=Length(Clean);
  if Download then Response.SetCustomHeader('Content-Disposition','attachment'+DispositionName(Name))
  else Response.SetCustomHeader('Content-Disposition','inline');
  Response.SetCustomHeader('Content-Security-Policy',SVG_POLICY);
  Response.SetCustomHeader('X-Content-Type-Options','nosniff');
  Response.SetCustomHeader('X-Frame-Options','DENY');
  PrivateFileHeaders(Response);
  Response.SendContent;
  Result:=True;
end;
type
  TDownloadSlice = class(TStream)
  private
    Source: TStream;
    First, Count, Offset: Int64;
  protected
    function GetSize: Int64; override;
  public
    constructor Create(AStream: TStream; Start, Length: Int64);
    destructor Destroy; override;
    function Read(var Buffer; Bytes: LongInt): LongInt; override;
    function Write(const Buffer; Bytes: LongInt): LongInt; override;
    function Seek(const Displacement: Int64; Origin: TSeekOrigin): Int64; override;
  end;

constructor TDownloadSlice.Create(AStream: TStream; Start, Length: Int64);
begin
  inherited Create;
  Source := AStream;
  First := Start;
  Count := Length;
end;

destructor TDownloadSlice.Destroy;
begin
  Source.Free;
  inherited Destroy;
end;

function TDownloadSlice.GetSize: Int64;
begin
  Result := Count;
end;

function TDownloadSlice.Read(var Buffer; Bytes: LongInt): LongInt;
begin
  if (Offset >= Count) or (Bytes <= 0) then Exit(0);
  if Bytes > Count - Offset then Bytes := Count - Offset;
  Source.Position := First + Offset;
  Result := Source.Read(Buffer, Bytes);
  Inc(Offset, Result);
end;

function TDownloadSlice.Write(const Buffer; Bytes: LongInt): LongInt;
begin
  raise EStreamError.Create('Download stream is read only');
end;

function TDownloadSlice.Seek(const Displacement: Int64; Origin: TSeekOrigin): Int64;
begin
  case Origin of
    soBeginning: Result := Displacement;
    soCurrent: Result := Offset + Displacement;
    soEnd: Result := Count + Displacement;
  end;
  if Result < 0 then raise EStreamError.Create('Negative download offset');
  Offset := Result;
end;

// 200 for unrecognized or compound ranges, 416 for an empty selection.
function DownloadRange(const Header: string; Size: Int64; out First, Last: Int64): Integer;
var At: Integer; Spec, StartText, EndText: string;
  function Decimal(const Value: string; out Number: Int64): Boolean;
  var C: Char;
  begin
    for C in Value do if not (C in ['0'..'9']) then Exit(False);
    Result := TryStrToInt64(Value, Number) and (Number <= 9007199254740991);
  end;
begin
  Result := 200;
  At := Pos('=', Header);
  if (At = 0) or not SameText(Trim(Copy(Header, 1, At - 1)), 'bytes') then Exit;
  Spec := Copy(Header, At + 1, MaxInt);
  At := Pos('-', Spec);
  if At = 0 then Exit;
  StartText := Trim(Copy(Spec, 1, At - 1));
  EndText := Trim(Copy(Spec, At + 1, MaxInt));
  if StartText = '' then
  begin
    if not Decimal(EndText, First) then Exit;
    if First = 0 then Exit(416);
    if First >= Size then First := 0 else First := Size - First;
    Last := Size - 1;
  end
  else
  begin
    if not Decimal(StartText, First) then Exit;
    Last := Size - 1;
    if EndText <> '' then
    begin
      if not Decimal(EndText, Last) or (Last < First) then Exit;
      if Last >= Size then Last := Size - 1;
    end;
  end;
  if (Size = 0) or (First >= Size) then Exit(416);
  Result := 206;
end;

procedure SendDownload(Response:TResponse;var Stream:TStream;const Name,PreviewType,RangeHeader:string); forward;

procedure SendStoredStream(Response:TResponse;var Stream:TStream;const Name,PreviewType:string; Request:TRequest);
var RangeHeader: string;
begin
  RangeHeader := '';
  if Request <> nil then
  begin
    Response.SetCustomHeader('Accept-Ranges', 'bytes');
    if (Request.Method = 'GET') and (Request.GetHeader(hhIfRange) = '') then
      RangeHeader := Request.GetHeader(hhRange);
  end;
  SendDownload(Response,Stream,Name,PreviewType,RangeHeader);
end;

function SendStoredDownload(Response:TResponse;const Path,Name,PreviewType:string;Request:TRequest; Revalidate:Boolean):Boolean;
var Stream:TStream; RangeHeader, Tag:string;
  Hash:TSHA256; Buffer:array[0..16383] of Byte; Count:LongInt;
begin
  try Stream:=TFileStream.Create(Path,fmOpenRead or fmShareDenyWrite);
  except on EFOpenError do Exit(False);end;
  if Revalidate and (Request<>nil) then
  begin
    try
      Hash.Init;
      repeat
        Count:=Stream.Read(Buffer,SizeOf(Buffer));
        if Count>0 then Hash.Update(@Buffer[0],Count);
      until Count=0;
      Hash.Final;
      Hash.OutputHexa(Tag);
      Tag:='"'+LowerCase(Tag)+'"';
      Stream.Position:=0;
      PrivateFileHeaders(Response,True);
      Response.SetCustomHeader('ETag',Tag);
      if AttachmentTagMatches(Request.IfNoneMatch,Tag) then
      begin
        Response.Code:=304;
        Response.SendContent;
        Stream.Free;
        Exit(True);
      end;
    except
      Stream.Free;
      raise;
    end;
  end;
  RangeHeader:='';
  if Request<>nil then
  begin
    Response.SetCustomHeader('Accept-Ranges','bytes');
    if (Request.Method='GET') and ((Request.GetHeader(hhIfRange)='') or
       (Revalidate and (Request.GetHeader(hhIfRange)=Tag))) then
      RangeHeader:=Request.GetHeader(hhRange);
  end;
  SendDownload(Response,Stream,Name,PreviewType,RangeHeader);
  Result:=True;
end;

procedure SendDownload(Response:TResponse;var Stream:TStream;const Name,PreviewType,RangeHeader:string);
var Header: string; Size, First, Last: Int64;
begin
  Size := Stream.Size;
  Response.Code := DownloadRange(RangeHeader, Size, First, Last);
  if Response.Code = 416 then
  begin
    FreeAndNil(Stream);
    Response.SetCustomHeader('Content-Range', 'bytes */' + IntToStr(Size));
    PrivateFileHeaders(Response);
    Response.ContentLength := 0;
    Response.SendContent;
    Exit;
  end;
  if Response.Code = 206 then
  begin
    Stream := TDownloadSlice.Create(Stream, First, Last - First + 1);
    Response.SetCustomHeader('Content-Range', 'bytes ' + IntToStr(First) + '-' + IntToStr(Last) + '/' + IntToStr(Size));
  end;
  Response.FreeContentStream:=True;
  Response.ContentStream:=Stream;
  Stream:=nil;
  // FPC 3.2 stores the numeric ContentLength as an Integer.
  Response.SetHeader(hhContentLength,IntToStr(Response.ContentStream.Size));
  Response.ContentType:='application/octet-stream';
  Header:='attachment';
  if RasterAttachment(PreviewType) then
  begin
    Response.ContentType:=PreviewType;
    Header:='inline';
  end;
  Response.SetCustomHeader('X-Frame-Options','DENY');
  Response.SetCustomHeader('Content-Security-Policy','default-src ''none''; sandbox');
  Response.SetCustomHeader('Content-Disposition',Header+DispositionName(Name));
  if Response.CustomHeaders.Values['Cache-Control']='' then
    PrivateFileHeaders(Response);
  Response.SetCustomHeader('X-Content-Type-Options','nosniff');
  Response.SendContent;
end;
end.
