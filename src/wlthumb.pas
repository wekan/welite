unit wlthumb;
{$mode objfpc}{$H+}
interface

uses HTTPDefs, Classes, Types;

function AttachmentThumbnailUploadType(Input: TStream; const FileName, MimeType, StoredPath: string): string;
function SupportsAttachmentThumbnail(const MimeType: string): Boolean;
function RenderAttachmentThumbnail(Output: TStream; const Path, MimeType: string;
  PreferWebP: Boolean; out Size: TPoint; out OutputType: string): Boolean;
function SendAttachmentThumbnail(Request: TRequest; Response: TResponse; const Path, MimeType: string): Boolean;

implementation

uses SysUtils, StrUtils, Math, FPImage, FPReadPNG, FPReadJPEG, FPReadPNM, FPWritePNG, wldynlib, CTypes, wlcrypt, wlstore, Process, wltmp, wldxfthumb, wlwordthumb, wlexcelthumb, wlpptthumb;

const
  MaxInputBytes = 32 * 1024 * 1024;
  MaxPixels = 16000000;
  Edge = 512;

type
  TBoundedPNMImage = class(TFPMemoryImage)
    procedure SetSize(AWidth, AHeight: Integer); override;
  end;

  TBoundedPNMReader = class(TFPReaderPNM)
  protected
    {$IF FPC_FULLVERSION >= 30300}
    procedure ReadHeader(Stream: TStream); override;
    {$ELSE}
    procedure ReadHeader(Stream: TStream);
    {$ENDIF}
  end;

  TWebPCodec = record
    Lib: TLibHandle;
    GetInfo: function(Data: PByte; Length: SizeUInt; W, H: Pcint): cint; cdecl;
    DecodeRGBA: function(Data: PByte; Length: SizeUInt; Pixels: PByte; Capacity: SizeUInt; Stride: cint): PByte; cdecl;
    EncodeRGBA: function(Pixels: PByte; W, H, Stride: cint; Quality: cfloat; out Data: PByte): SizeUInt; cdecl;
    EncodeLosslessRGBA: function(Pixels: PByte; W, H, Stride: cint; out Data: PByte): SizeUInt; cdecl;
    Release: procedure(Data: Pointer); cdecl;
  end;

function LoadWebP: TWebPCodec;
begin
  Result := Default(TWebPCodec);
  {$IF DEFINED(LINUX) OR DEFINED(FREEBSD)}
  Result.Lib := LoadLibrary('libwebp.so.7');
  {$ELSEIF DEFINED(OPENBSD)}
  Result.Lib := LoadLibrary('libwebp.so');
  if Result.Lib = NilHandle then
    Result.Lib := LoadLibrary('/usr/local/lib/libwebp.so');
  {$ELSEIF DEFINED(NETBSD)}
  Result.Lib := LoadLibrary('libwebp.so.7');
  if Result.Lib = NilHandle then
    Result.Lib := LoadLibrary('/usr/pkg/lib/libwebp.so.7');
  {$ELSEIF DEFINED(WINDOWS)}
  Result.Lib := LoadLibrary(ExtractFilePath(ExpandFileName(ParamStr(0))) + 'libwebp.dll');
  {$ELSEIF DEFINED(DARWIN)}
  Result.Lib := LoadLibrary('libwebp.7.dylib');
  if Result.Lib = NilHandle then
    Result.Lib := LoadLibrary('/opt/homebrew/opt/webp/lib/libwebp.7.dylib');
  if Result.Lib = NilHandle then
    Result.Lib := LoadLibrary('/usr/local/opt/webp/lib/libwebp.7.dylib');
  {$ENDIF}
  if Result.Lib = NilHandle then Exit;
  Pointer(Result.GetInfo) := GetProcedureAddress(Result.Lib, 'WebPGetInfo');
  Pointer(Result.DecodeRGBA) := GetProcedureAddress(Result.Lib, 'WebPDecodeRGBAInto');
  Pointer(Result.EncodeRGBA) := GetProcedureAddress(Result.Lib, 'WebPEncodeRGBA');
  Pointer(Result.EncodeLosslessRGBA) := GetProcedureAddress(Result.Lib, 'WebPEncodeLosslessRGBA');
  Pointer(Result.Release) := GetProcedureAddress(Result.Lib, 'WebPFree');
  if not (Assigned(Result.GetInfo) and Assigned(Result.DecodeRGBA) and Assigned(Result.EncodeRGBA) and Assigned(Result.Release)) then
  begin
    UnloadLibrary(Result.Lib);
    Result := Default(TWebPCodec);
  end;
end;

function ValidSize(const Size: TPoint): Boolean;
begin
  Result := (Size.X > 0) and (Size.Y > 0) and (Int64(Size.X) * Size.Y <= MaxPixels);
end;

procedure TBoundedPNMImage.SetSize(AWidth, AHeight: Integer);
begin
  if ((AWidth <> 0) or (AHeight <> 0)) and not ValidSize(Point(AWidth, AHeight)) then
    raise EReadError.Create('Invalid Netpbm dimensions');
  inherited SetSize(AWidth, AHeight);
end;

procedure TBoundedPNMReader.ReadHeader(Stream: TStream);
begin
  {$IF FPC_FULLVERSION >= 30300}
  inherited ReadHeader(Stream);
  {$ENDIF}
  if FMaxVal > 65535 then raise EReadError.Create('Invalid Netpbm sample range');
end;

function IsNetpbm(const MimeType: string): Boolean;
begin
  Result := (MimeType = 'image/x-portable-anymap') or (MimeType = 'image/x-portable-bitmap') or
    (MimeType = 'image/x-portable-graymap') or (MimeType = 'image/x-portable-pixmap');
end;

function IsXBM(const MimeType: string): Boolean;
begin
  Result := (MimeType = 'image/x-xbitmap') or (MimeType = 'image/x-xbm');
end;

function ReadXBM(Stream: TStream; out Size: TPoint; out Pixels: TBytes): Boolean;
var Input, Name, Token: RawByteString;
  At, Width, Height, X, Y, Bits, UnitBits, BitIndex, Dest: Integer;
  Value: Byte;

  function NextToken: RawByteString;
  var Start, Closing: Integer;
  begin
    Result := '';
    while At <= Length(Input) do
    begin
      if Input[At] in [#9..#13, ' '] then Inc(At)
      else if Copy(Input, At, 2) = '/*' then
      begin
        Closing := Pos('*/', Input, At + 2);
        if Closing = 0 then begin Result := '/'; At := Length(Input) + 1; Exit; end;
        At := Closing + 2;
      end
      else Break;
    end;
    if At > Length(Input) then Exit;
    Start := At;
    if Input[At] in ['a'..'z', 'A'..'Z', '0'..'9', '_'] then
      repeat Inc(At) until (At > Length(Input)) or
        not (Input[At] in ['a'..'z', 'A'..'Z', '0'..'9', '_'])
    else Inc(At);
    Result := Copy(Input, Start, At - Start);
  end;

begin
  Result := False;
  SetLength(Input, Stream.Size);
  Stream.ReadBuffer(Input[1], Length(Input));
  At := 1;
  Width := 0;
  Height := 0;
  Token := NextToken;
  while Token = '#' do
  begin
    if NextToken <> 'define' then Exit;
    Name := NextToken;
    if not TryStrToInt(NextToken, Bits) then Exit;
    if Copy(Name, Length(Name) - 5, 6) = '_width' then Width := Bits
    else if Copy(Name, Length(Name) - 6, 7) = '_height' then Height := Bits;
    Token := NextToken;
  end;
  Size := Point(Width, Height);
  if not ValidSize(Size) or (Token <> 'static') then Exit;
  Token := NextToken;
  if Token = 'unsigned' then Token := NextToken;
  case Token of
    'char': UnitBits := 8;
    'short': UnitBits := 16;
    else Exit;
  end;
  Name := NextToken;
  if (Copy(Name, Length(Name) - 4, 5) <> '_bits') or
    (NextToken <> '[') or (NextToken <> ']') or (NextToken <> '=') or (NextToken <> '{') then Exit;
  // Each padded row needs at least one hexadecimal token per storage unit.
  if Int64((Width + UnitBits - 1) div UnitBits) * Height * 3 > Length(Input) - At + 1 then Exit;
  SetLength(Pixels, Width * Height * 4);
  Dest := 0;
  for Y := 0 to Height - 1 do
    for X := 0 to Width - 1 do
    begin
      BitIndex := X mod UnitBits;
      if BitIndex = 0 then
      begin
        Token := NextToken;
        if (X <> 0) or (Y <> 0) then
        begin
          if Token <> ',' then Exit;
          Token := NextToken;
        end;
        if (Length(Token) < 3) or (Length(Token) > 2 + UnitBits div 4) or (LowerCase(Copy(Token, 1, 2)) <> '0x') or
          not TryStrToInt('$' + Copy(Token, 3, UnitBits div 4), Bits) then Exit;
      end;
      Value := 255 * Ord((Bits and (1 shl BitIndex)) = 0);
      FillByte(Pixels[Dest], 3, Value);
      Pixels[Dest + 3] := 255;
      Inc(Dest, 4);
    end;
  Token := NextToken;
  if Token = ',' then Token := NextToken;
  Result := (Token = '}') and (NextToken = ';') and (NextToken = '');
end;

function IsWBMP(const MimeType: string): Boolean;
begin
  Result := MimeType = 'image/vnd.wap.wbmp';
end;

function ReadWBMP(Stream: TStream; out Size: TPoint; out Pixels: TBytes): Boolean;
var Header, Value: Byte;
  Width, Height, Stride, X, Y, Dest: Integer;
  Row: TBytes;

  function Dimension: Integer;
  var I: Integer; B: Byte;
  begin
    Result := 0;
    for I := 1 to 5 do
    begin
      if Stream.Position >= Stream.Size then Exit(0);
      B := Stream.ReadByte;
      if Result > MaxPixels div 128 then Exit(0);
      Result := Result * 128 + (B and $7F);
      if Result > MaxPixels then Exit(0);
      if B and $80 = 0 then Exit;
    end;
    Result := 0;
  end;

begin
  Result := False;
  if (Stream.Size < 5) or (Stream.ReadByte <> 0) then Exit;
  Header := Stream.ReadByte;
  // Type 0 permits the two extension-type bits with no extension header.
  if Header and $9F <> 0 then Exit;
  Width := Dimension;
  Height := Dimension;
  Size := Point(Width, Height);
  if not ValidSize(Size) then Exit;
  Stride := (Width + 7) div 8;
  if Stream.Size - Stream.Position <> Int64(Stride) * Height then Exit;
  SetLength(Row, Stride);
  SetLength(Pixels, Width * Height * 4);
  Dest := 0;
  for Y := 0 to Height - 1 do
  begin
    Stream.ReadBuffer(Row[0], Stride);
    for X := 0 to Width - 1 do
    begin
      Value := 255 * Ord(Row[X div 8] and ($80 shr (X and 7)) <> 0);
      FillByte(Pixels[Dest], 3, Value);
      Pixels[Dest + 3] := 255;
      Inc(Dest, 4);
    end;
  end;
  Result := True;
end;

function IsPAM(const MimeType: string): Boolean;
begin
  Result := MimeType = 'image/x-portable-arbitrarymap';
end;

function ReadPAM(Stream: TStream; out Size: TPoint; out Pixels: TBytes): Boolean;
const MaxHeaderBytes = 8192;
var Line, Key, Value, TupleType: string;
  Width, Height, Depth, MaxValue, Split, ColorPlanes, RequiredPlanes: Integer;
  SampleBytes, X, Y, Plane, Sample, Dest, Offset: Integer;
  Row: TBytes;
  Samples: array[0..3] of Byte;

  function HeaderLine(out S: string): Boolean;
  var C: Char;
  begin
    S := '';
    while (Stream.Position < Stream.Size) and (Stream.Position < MaxHeaderBytes) do
    begin
      C := Chr(Stream.ReadByte);
      if C = #10 then Exit(True);
      S := S + C;
    end;
    Result := False;
  end;

  function ReadNumber(var Number: Integer): Boolean;
  var C: Char;
  begin
    if (Number <> 0) or (Value = '') then Exit(False);
    for C in Value do
      if not (C in ['0'..'9']) then Exit(False);
    Result := TryStrToInt(Value, Number) and (Number > 0);
  end;

begin
  Result := False;
  if not HeaderLine(Line) or (TrimRight(Line) <> 'P7') then Exit;
  Width := 0;
  Height := 0;
  Depth := 0;
  MaxValue := 0;
  TupleType := '';
  repeat
    if not HeaderLine(Line) then Exit;
    Line := Trim(Line);
    if (Line = '') or (Line[1] = '#') then Continue;
    if Line = 'ENDHDR' then Break;
    Split := 1;
    while (Split <= Length(Line)) and (Line[Split] > ' ') do Inc(Split);
    Key := Copy(Line, 1, Split - 1);
    Value := Trim(Copy(Line, Split, MaxInt));
    case Key of
      'WIDTH': if not ReadNumber(Width) then Exit;
      'HEIGHT': if not ReadNumber(Height) then Exit;
      'DEPTH': if not ReadNumber(Depth) then Exit;
      'MAXVAL': if not ReadNumber(MaxValue) then Exit;
      'TUPLTYPE':
        begin
          if Value = '' then Exit;
          if TupleType <> '' then TupleType := TupleType + ' ';
          TupleType := TupleType + Value;
        end;
      else Exit;
    end;
  until False;
  Size := Point(Width, Height);
  if not ValidSize(Size) or (Depth = 0) or (MaxValue = 0) or (MaxValue > 65535) then Exit;
  if TupleType = '' then
    case Depth of
      1: TupleType := 'GRAYSCALE';
      2: TupleType := 'GRAYSCALE_ALPHA';
      3: TupleType := 'RGB';
      4: TupleType := 'RGB_ALPHA';
      else Exit;
    end;
  case TupleType of
    'BLACKANDWHITE', 'BLACKANDWHITE_ALPHA':
      begin
        if MaxValue <> 1 then Exit;
        ColorPlanes := 1;
      end;
    'GRAYSCALE', 'GRAYSCALE_ALPHA': ColorPlanes := 1;
    'RGB', 'RGB_ALPHA': ColorPlanes := 3;
    else Exit;
  end;
  RequiredPlanes := ColorPlanes;
  if Copy(TupleType, Length(TupleType) - 5, 6) = '_ALPHA' then Inc(RequiredPlanes);
  if Depth < RequiredPlanes then Exit;
  SampleBytes := 1 + Ord(MaxValue > 255);
  // Divide before multiplying so an untrusted depth cannot overflow.
  if Depth > (Stream.Size - Stream.Position) div SampleBytes div Width div Height then Exit;
  SetLength(Row, Width * Depth * SampleBytes);
  SetLength(Pixels, Width * Height * 4);
  Dest := 0;
  for Y := 0 to Height - 1 do
  begin
    Stream.ReadBuffer(Row[0], Length(Row));
    Offset := 0;
    for X := 0 to Width - 1 do
    begin
      for Plane := 0 to Depth - 1 do
      begin
        Sample := Row[Offset];
        Inc(Offset);
        if SampleBytes = 2 then
        begin
          Sample := Sample * 256 + Row[Offset];
          Inc(Offset);
        end;
        if Sample > MaxValue then Exit;
        if Plane < RequiredPlanes then Samples[Plane] := (Sample * 255 + MaxValue div 2) div MaxValue;
      end;
      if ColorPlanes = 1 then FillByte(Pixels[Dest], 3, Samples[0])
      else Move(Samples[0], Pixels[Dest], 3);
      Pixels[Dest + 3] := 255;
      if RequiredPlanes > ColorPlanes then Pixels[Dest + 3] := Samples[ColorPlanes];
      Inc(Dest, 4);
    end;
  end;
  Result := True;
end;

function ReadWebP(const Codec: TWebPCodec; Stream: TStream; out Size: TPoint; out Pixels: TBytes): Boolean;
var Data: TBytes; W, H: cint;
begin
  Result := False;
  if Codec.Lib = NilHandle then Exit;
  SetLength(Data, Stream.Size);
  Stream.ReadBuffer(Data[0], Length(Data));
  if Codec.GetInfo(@Data[0], Length(Data), @W, @H) = 0 then Exit;
  Size := Point(W, H);
  if not ValidSize(Size) then Exit;
  SetLength(Pixels, W * H * 4);
  Result := Codec.DecodeRGBA(@Data[0], Length(Data), @Pixels[0], Length(Pixels), W * 4) <> nil;
end;

function WriteWebP(const Codec: TWebPCodec; Image: TFPMemoryImage; Output: TStream): Boolean;
var Pixels: TBytes; Color: TFPColor; Data: PByte; Count: SizeUInt; X, Y, Offset: Integer; HasAlpha: Boolean;
begin
  Result := False;
  if Codec.Lib = NilHandle then Exit;
  SetLength(Pixels, Image.Width * Image.Height * 4);
  Offset := 0;
  HasAlpha := False;
  for Y := 0 to Image.Height - 1 do
    for X := 0 to Image.Width - 1 do
    begin
      Color := Image.Colors[X, Y];
      Pixels[Offset] := Color.Red shr 8;
      Pixels[Offset + 1] := Color.Green shr 8;
      Pixels[Offset + 2] := Color.Blue shr 8;
      Pixels[Offset + 3] := Color.Alpha shr 8;
      HasAlpha := HasAlpha or (Pixels[Offset + 3] <> 255);
      Inc(Offset, 4);
    end;
  Data := nil;
  try
    if HasAlpha then
    begin
      if not Assigned(Codec.EncodeLosslessRGBA) then Exit;
      Count := Codec.EncodeLosslessRGBA(@Pixels[0], Image.Width, Image.Height, Image.Width * 4, Data);
    end
    else
      Count := Codec.EncodeRGBA(@Pixels[0], Image.Width, Image.Height, Image.Width * 4, 80, Data);
    if (Count = 0) or (Data = nil) then Exit;
    Output.WriteBuffer(Data^, Count);
    Result := True;
  finally
    if Data <> nil then Codec.Release(Data);
  end;
end;

{$IF DEFINED(LINUX) OR DEFINED(DARWIN)}
{$PUSH}
{$PACKRECORDS C}
type
  TGifColor = record Red, Green, Blue: Byte; end;
  PGifPalette = ^TGifPalette;
  TGifPalette = record
    Count, BitsPerPixel: cint;
    Sorted: Boolean;
    Colors: ^TGifColor;
  end;
  TGifImage = record
    Left, Top, Width, Height: cint;
    Interlace: Boolean;
    Palette: PGifPalette;
  end;
  PGifFile = ^TGifFile;
  TGifFile = record
    ScreenWidth, ScreenHeight, Resolution, Background: cint;
    Aspect: Byte;
    Palette: PGifPalette;
    ImageCount: cint;
    Image: TGifImage;
  end;
{$POP}

function ReadGif(const Path: string; out Size: TPoint; out Image: TFPMemoryImage): Boolean;
const Starts: array[0..3] of Integer = (0, 4, 2, 1);
  Steps: array[0..3] of Integer = (8, 8, 4, 2);
var Lib: TLibHandle; Gif: PGifFile; Palette: PGifPalette;
  OpenFile: function(Name: PChar; Error: Pcint): PGifFile; cdecl;
  CloseFile: function(FileHandle: PGifFile; Error: Pcint): cint; cdecl;
  ReadRecord: function(FileHandle: PGifFile; Kind: Pcint): cint; cdecl;
  ReadImage: function(FileHandle: PGifFile): cint; cdecl;
  ReadLine: function(FileHandle: PGifFile; Pixels: PByte; Width: cint): cint; cdecl;
  ReadExtension: function(FileHandle: PGifFile; Kind: Pcint; out Block: PByte): cint; cdecl;
  ReadExtensionNext: function(FileHandle: PGifFile; out Block: PByte): cint; cdecl;
  Error, Kind, ExtensionKind: cint; Block: PByte;
  Scan: TBytes; Pass, Y, Transparent: Integer;

  function LoadRow(Row: Integer): Boolean;
  var X, Index: Integer; Color: TFPColor; GifColor: TGifColor;
  begin
    if ReadLine(Gif, @Scan[0], Size.X) <> 1 then Exit(False);
    for X := 0 to Size.X - 1 do
    begin
      Index := Scan[X];
      if Index >= Palette^.Count then Exit(False);
      GifColor := Palette^.Colors[Index];
      Color.Red := GifColor.Red * 257;
      Color.Green := GifColor.Green * 257;
      Color.Blue := GifColor.Blue * 257;
      if Index = Transparent then Color.Alpha := 0 else Color.Alpha := $FFFF;
      Image.Colors[X, Row] := Color;
    end;
    Result := True;
  end;

begin
  Result := False;
  {$IFDEF DARWIN}
  Lib := LoadLibrary('libgif.7.dylib');
  if Lib = NilHandle then
    Lib := LoadLibrary('/opt/homebrew/opt/giflib/lib/libgif.7.dylib');
  if Lib = NilHandle then
    Lib := LoadLibrary('/usr/local/opt/giflib/lib/libgif.7.dylib');
  {$ELSE}
  Lib := LoadLibrary('libgif.so.7');
  {$ENDIF}
  if Lib = NilHandle then Exit;
  Gif := nil;
  try
    Pointer(OpenFile) := GetProcedureAddress(Lib, 'DGifOpenFileName');
    Pointer(CloseFile) := GetProcedureAddress(Lib, 'DGifCloseFile');
    Pointer(ReadRecord) := GetProcedureAddress(Lib, 'DGifGetRecordType');
    Pointer(ReadImage) := GetProcedureAddress(Lib, 'DGifGetImageDesc');
    Pointer(ReadLine) := GetProcedureAddress(Lib, 'DGifGetLine');
    Pointer(ReadExtension) := GetProcedureAddress(Lib, 'DGifGetExtension');
    Pointer(ReadExtensionNext) := GetProcedureAddress(Lib, 'DGifGetExtensionNext');
    if not (Assigned(OpenFile) and Assigned(CloseFile) and Assigned(ReadRecord) and Assigned(ReadImage) and
      Assigned(ReadLine) and Assigned(ReadExtension) and Assigned(ReadExtensionNext)) then Exit;
    Gif := OpenFile(PChar(Path), @Error);
    if Gif = nil then Exit;
    Transparent := -1;
    repeat
      if ReadRecord(Gif, @Kind) <> 1 then Exit;
      case Kind of
        2: Break;
        3: begin
          if ReadExtension(Gif, @ExtensionKind, Block) <> 1 then Exit;
          if (ExtensionKind = $F9) and (Block <> nil) and (Block[0] = 4) then
          begin
            Transparent := -1;
            if Block[1] and 1 <> 0 then Transparent := Block[4];
          end;
          while Block <> nil do
            if ReadExtensionNext(Gif, Block) <> 1 then Exit;
        end;
      else
        Exit;
      end;
    until False;
    if ReadImage(Gif) <> 1 then Exit;
    Size := Point(Gif^.Image.Width, Gif^.Image.Height);
    if not ValidSize(Size) then Exit;
    Palette := Gif^.Image.Palette;
    if Palette = nil then Palette := Gif^.Palette;
    if (Palette = nil) or (Palette^.Colors = nil) then Exit;
    Image := TFPMemoryImage.Create(Size.X, Size.Y);
    SetLength(Scan, Size.X);
    if Gif^.Image.Interlace then
    begin
      for Pass := Low(Starts) to High(Starts) do
      begin
        Y := Starts[Pass];
        while Y < Size.Y do
        begin
          if not LoadRow(Y) then Exit;
          Inc(Y, Steps[Pass]);
        end;
      end;
    end
    else
      for Y := 0 to Size.Y - 1 do
        if not LoadRow(Y) then Exit;
    Result := True;
  finally
    if Gif <> nil then CloseFile(Gif, @Error);
    UnloadLibrary(Lib);
  end;
end;
{$ENDIF}

function IsPCX(const MimeType: string): Boolean;
begin
  Result := (MimeType = 'image/x-pcx') or (MimeType = 'image/pcx') or (MimeType = 'image/vnd.zbrush.pcx');
end;

function ReadPCX(Stream: TStream; out Size: TPoint; out Pixels: TBytes): Boolean;
var Header: array[0..127] of Byte; Palette: array[0..767] of Byte;
  Data, Row: TBytes;
  Width, Height, Planes, Stride, Offset, Limit, X, Y, PosInRow, Count, Dest, Index: Integer;
  Bits, Plane, BitOffset, SampleMask: Integer;
  Value: Byte;
  function HeaderWord(Index: Integer): Integer;
  begin
    Result := Header[Index] + 256 * Header[Index + 1];
  end;
begin
  Result := False;
  if Stream.Size < SizeOf(Header) then Exit;
  Stream.ReadBuffer(Header, SizeOf(Header));
  if (Header[0] <> 10) or (Header[2] > 1) or not (Header[3] in [1, 2, 4, 8]) then Exit;
  Bits := Header[3];
  Width := HeaderWord(8) - HeaderWord(4) + 1;
  Height := HeaderWord(10) - HeaderWord(6) + 1;
  Size := Point(Width, Height);
  if not ValidSize(Size) then Exit;
  Planes := Header[65];
  Stride := HeaderWord(66);
  if (Stride < (Width * Bits + 7) div 8) or Odd(Stride) then Exit;
  if Bits = 8 then
  begin
    if not (Planes in [1, 3]) then Exit;
  end
  else if (Planes = 0) or (Bits * Planes > 4) then Exit;
  SampleMask := (1 shl Bits) - 1;
  // Padding counts against the decoded byte budget too.
  if Int64(Stride) * Planes * Height > Int64(MaxPixels) * 4 then Exit;
  Limit := Stream.Size - SizeOf(Header);
  if Bits < 8 then
  begin
    Move(Header[16], Palette[0], 48);
    // Monochrome files may leave both header palette entries unset.
    if (Bits * Planes = 1) and (Palette[0] = 0) and (Palette[1] = 0) and
      (Palette[2] = 0) and (Palette[3] = 0) and (Palette[4] = 0) and (Palette[5] = 0) then
      FillByte(Palette[3], 3, 255);
  end
  else if Planes = 1 then
  begin
    // Eight-bit indexed PCX files end with a marker and 256 RGB entries.
    Dec(Limit, SizeOf(Palette) + 1);
    if Limit <= 0 then Exit;
    Stream.Position := SizeOf(Header) + Limit;
    if Stream.ReadByte <> 12 then Exit;
    Stream.ReadBuffer(Palette, SizeOf(Palette));
    Stream.Position := SizeOf(Header);
  end;
  SetLength(Data, Limit);
  if Limit = 0 then Exit;
  Stream.ReadBuffer(Data[0], Limit);
  SetLength(Row, Stride * Planes);
  SetLength(Pixels, Width * Height * 4);
  Offset := 0;
  for Y := 0 to Height - 1 do
  begin
    PosInRow := 0;
    while PosInRow < Length(Row) do
    begin
      if Offset >= Limit then Exit;
      Value := Data[Offset];
      Inc(Offset);
      Count := 1;
      if (Header[2] = 1) and (Value >= $C0) then
      begin
        Count := Value and $3F;
        if (Count = 0) or (Offset >= Limit) then Exit;
        Value := Data[Offset];
        Inc(Offset);
      end;
      if Count > Length(Row) - PosInRow then Exit;
      FillByte(Row[PosInRow], Count, Value);
      Inc(PosInRow, Count);
    end;
    for X := 0 to Width - 1 do
    begin
      Dest := (Y * Width + X) * 4;
      if Bits < 8 then
      begin
        BitOffset := X * Bits;
        Index := 0;
        for Plane := 0 to Planes - 1 do
          Index := Index or (((Row[Plane * Stride + BitOffset div 8] shr
            (8 - Bits - (BitOffset and 7))) and SampleMask) shl (Plane * Bits));
        Move(Palette[Index * 3], Pixels[Dest], 3);
      end
      else if Planes = 1 then Move(Palette[Row[X] * 3], Pixels[Dest], 3)
      else
      begin
        Pixels[Dest] := Row[X];
        Pixels[Dest + 1] := Row[Stride + X];
        Pixels[Dest + 2] := Row[2 * Stride + X];
      end;
      Pixels[Dest + 3] := 255;
    end;
  end;
  Result := Offset = Limit;
end;

function IsQOI(const MimeType: string): Boolean;
begin
  Result := (MimeType = 'image/qoi') or (MimeType = 'image/x-qoi');
end;

function ReadQOI(Stream: TStream; out Size: TPoint; out Pixels: TBytes): Boolean;
type TPixel = array[0..3] of Byte;
const EndMarker: array[0..7] of Byte = (0, 0, 0, 0, 0, 0, 0, 1);
var Data: TBytes; Seen: array[0..63] of TPixel; Pixel: TPixel;
  W, H: Cardinal; Offset, Limit, I, Count, Remaining, Tag, Green, Delta: Integer;

  function BE32(At: Integer): Cardinal;
  begin
    Result := (Cardinal(Data[At]) shl 24) or (Cardinal(Data[At+1]) shl 16) or
      (Cardinal(Data[At+2]) shl 8) or Data[At+3];
  end;

begin
  Result := False;
  if Stream.Size < 23 then Exit;
  SetLength(Data, Stream.Size);
  Stream.ReadBuffer(Data[0], Length(Data));
  Limit := Length(Data) - SizeOf(EndMarker);
  if (BE32(0) <> $716F6966) or not (Data[12] in [3, 4]) or (Data[13] > 1) or
    not CompareMem(@Data[Limit], @EndMarker[0], SizeOf(EndMarker)) then Exit;
  W := BE32(4);
  H := BE32(8);
  if (W > MaxPixels) or (H > MaxPixels) then Exit;
  Size := Point(W, H);
  if not ValidSize(Size) then Exit;
  Remaining := Size.X * Size.Y;
  Offset := 14;
  if Remaining > Int64(Limit - Offset) * 62 then Exit;
  SetLength(Pixels, Remaining * 4);
  FillChar(Seen, SizeOf(Seen), 0);
  FillChar(Pixel, SizeOf(Pixel), 0);
  Pixel[3] := 255;
  I := 0;
  while Remaining > 0 do
  begin
    if Offset >= Limit then Exit;
    Tag := Data[Offset];
    Inc(Offset);
    Count := 1;
    case Tag of
      $FE, $FF:
        begin
          Delta := 3 + Ord(Tag = $FF);
          if Delta > Limit - Offset then Exit;
          Move(Data[Offset], Pixel[0], Delta);
          Inc(Offset, Delta);
        end;
      else
        case Tag and $C0 of
          $00: Pixel := Seen[Tag and $3F];
          $40:
            begin
              Pixel[0] := (Pixel[0] + ((Tag shr 4) and 3) - 2) and $FF;
              Pixel[1] := (Pixel[1] + ((Tag shr 2) and 3) - 2) and $FF;
              Pixel[2] := (Pixel[2] + (Tag and 3) - 2) and $FF;
            end;
          $80:
            begin
              if Offset >= Limit then Exit;
              Green := (Tag and $3F) - 32;
              Delta := Data[Offset];
              Inc(Offset);
              Pixel[0] := (Pixel[0] + Green + (Delta shr 4) - 8) and $FF;
              Pixel[1] := (Pixel[1] + Green) and $FF;
              Pixel[2] := (Pixel[2] + Green + (Delta and 15) - 8) and $FF;
            end;
          $C0: Count := (Tag and $3F) + 1;
        end;
    end;
    if Count > Remaining then Exit;
    Seen[(Pixel[0]*3 + Pixel[1]*5 + Pixel[2]*7 + Pixel[3]*11) and 63] := Pixel;
    Dec(Remaining, Count);
    while Count > 0 do
    begin
      Move(Pixel[0], Pixels[I], SizeOf(Pixel));
      Inc(I, SizeOf(Pixel));
      Dec(Count);
    end;
  end;
  Result := Offset = Limit;
end;

function IsTarga(const MimeType: string): Boolean;
begin
  Result := (MimeType = 'image/x-tga') or (MimeType = 'image/x-targa');
end;

function Expand5(Value: Word): Byte;
  begin
    Value:=Value and 31;
    Result:=(Value shl 3) or (Value shr 2);
  end;

function ReadTarga(Stream: TStream; out Size: TPoint; out Pixels: TBytes): Boolean;
var Header: array[0..17] of Byte; Sample: array[0..3] of Byte;
  Palette: TBytes; SampleIndex: array[0..1] of Byte;
  PaletteStart, PaletteCount, PaletteIndex, InputDepth, ColorBits: Integer;
  Packet: Byte; Depth, Attributes, Count, K, Index, Total, X, Y, Offset: Integer;
  RepeatPixel, Grayscale, Compressed, Indexed: Boolean;
  PackedColor: Word;


begin
  Result := False;
  if Stream.Read(Header, SizeOf(Header)) <> SizeOf(Header) then Exit;
  ColorBits := Header[16];
  InputDepth := (ColorBits + 7) div 8;
  Indexed := Header[2] in [1, 9];
  if Indexed then ColorBits := Header[7];
  Depth := (ColorBits + 7) div 8;
  Attributes := Header[17] and $0F;
  Grayscale := Header[2] in [3, 11];
  Compressed := Header[2] in [9, 10, 11];
  if ((Header[17] and $C0) <> 0) or (Header[1] <> Ord(Indexed)) then Exit;
  if Indexed and not (Header[16] in [8, 16]) then Exit;
  if Grayscale then
  begin
    if not (((Header[16] = 8) and (Attributes = 0)) or
      ((Header[16] = 16) and (Attributes = 8))) then Exit;
  end
  else if not (Header[2] in [1, 2, 9, 10]) or not (ColorBits in [15, 16, 24, 32]) or
    ((Attributes <> 0) and not (((ColorBits = 16) and (Attributes = 1)) or
      ((ColorBits = 32) and (Attributes = 8)))) then Exit;
  Size := Point(Header[12] + 256 * Header[13], Header[14] + 256 * Header[15]);
  if not ValidSize(Size) then Exit;
  Total := Size.X * Size.Y;
  Stream.Position := SizeOf(Header) + Header[0];
  if Stream.Position > Stream.Size then Exit;
  PaletteStart := 0;
  PaletteCount := 0;
  if Indexed then
  begin
    PaletteStart := Header[3] + 256 * Header[4];
    PaletteCount := Header[5] + 256 * Header[6];
    if (PaletteCount = 0) or (PaletteStart + PaletteCount > 1 shl Header[16]) or
      (PaletteCount * Depth > Stream.Size - Stream.Position) then Exit;
    SetLength(Palette, PaletteCount * Depth);
    Stream.ReadBuffer(Palette[0], Length(Palette));
  end;
  if not Compressed and (Int64(Total) * InputDepth > Stream.Size - Stream.Position) then Exit;
  SetLength(Pixels, Total * 4);
  Index := 0;
  while Index < Total do
  begin
    RepeatPixel := False;
    if Compressed then
    begin
      if Stream.Read(Packet, SizeOf(Packet)) <> SizeOf(Packet) then Exit;
      Count := (Packet and $7F) + 1;
      RepeatPixel := (Packet and $80) <> 0;
    end
    else Count := Total;
    if Count > Total - Index then Exit;
    for K := 0 to Count - 1 do
    begin
      if (K = 0) or not RepeatPixel then
      begin
        if Indexed then
        begin
          if Stream.Read(SampleIndex, InputDepth) <> InputDepth then Exit;
          PaletteIndex := SampleIndex[0] - PaletteStart;
          if InputDepth = 2 then Inc(PaletteIndex, 256 * SampleIndex[1]);
          if (PaletteIndex < 0) or (PaletteIndex >= PaletteCount) then Exit;
          Move(Palette[PaletteIndex * Depth], Sample[0], Depth);
        end else if Stream.Read(Sample, Depth) <> Depth then Exit;
      end;
      X := Index mod Size.X;
      Y := Index div Size.X;
      if (Header[17] and $10) <> 0 then X := Size.X - 1 - X;
      if (Header[17] and $20) = 0 then Y := Size.Y - 1 - Y;
      Offset := (Y * Size.X + X) * 4;
      Pixels[Offset + 3] := 255;
      if Grayscale then
      begin
        Pixels[Offset] := Sample[0];
        Pixels[Offset + 1] := Sample[0];
        Pixels[Offset + 2] := Sample[0];
        if Depth = 2 then Pixels[Offset + 3] := Sample[1];
      end
      else if Depth = 2 then
      begin
        PackedColor := Sample[0] or (Word(Sample[1]) shl 8);
        Pixels[Offset] := Expand5(PackedColor shr 10);
        Pixels[Offset + 1] := Expand5(PackedColor shr 5);
        Pixels[Offset + 2] := Expand5(PackedColor);
        if (Attributes = 1) and ((PackedColor and $8000) = 0) then Pixels[Offset + 3] := 0;
      end
      else
      begin
        Pixels[Offset] := Sample[2];
        Pixels[Offset + 1] := Sample[1];
        Pixels[Offset + 2] := Sample[0];
        if (Attributes = 8) or (Indexed and (Depth = 4)) then Pixels[Offset + 3] := Sample[3];
      end;
      Inc(Index);
    end;
  end;
  Result := True;
end;

{$IF DEFINED(LINUX) OR DEFINED(DARWIN)}
function IsTIFF(const MimeType: string): Boolean;
begin
  Result := (MimeType = 'image/tiff') or (MimeType = 'image/x-tiff');
end;

function ReadTIFF(const Path: string; out Size: TPoint; out Pixels: TBytes): Boolean;
var Lib: TLibHandle; Options, Image: Pointer; W, H, I, A, ColorWord: Cardinal; P: PCardinal;
  NewOptions: function: Pointer; cdecl;
  FreeOptions: procedure(Options: Pointer); cdecl;
  SetSingleLimit, SetTotalLimit: procedure(Options: Pointer; Limit: PtrInt); cdecl;
  OpenImage: function(Path, Mode: PChar; Options: Pointer): Pointer; cdecl;
  CloseImage: procedure(Image: Pointer); cdecl;
  GetField: function(Image: Pointer; Tag: Cardinal): cint; cdecl; varargs;
  ReadRGBA: function(Image: Pointer; W, H: Cardinal; Raster: PCardinal; Orientation, StopOnError: cint): cint; cdecl;
begin
  Result := False;
  {$IFDEF DARWIN}
  Lib := LoadLibrary('libtiff.6.dylib');
  if Lib = NilHandle then
    Lib := LoadLibrary('/opt/homebrew/opt/libtiff/lib/libtiff.6.dylib');
  if Lib = NilHandle then
    Lib := LoadLibrary('/usr/local/opt/libtiff/lib/libtiff.6.dylib');
  {$ELSE}
  Lib := LoadLibrary('libtiff.so.6');
  {$ENDIF}
  if Lib = NilHandle then Exit;
  try
    Pointer(NewOptions) := GetProcedureAddress(Lib, 'TIFFOpenOptionsAlloc');
    Pointer(FreeOptions) := GetProcedureAddress(Lib, 'TIFFOpenOptionsFree');
    Pointer(SetSingleLimit) := GetProcedureAddress(Lib, 'TIFFOpenOptionsSetMaxSingleMemAlloc');
    Pointer(SetTotalLimit) := GetProcedureAddress(Lib, 'TIFFOpenOptionsSetMaxCumulatedMemAlloc');
    Pointer(OpenImage) := GetProcedureAddress(Lib, 'TIFFOpenExt');
    Pointer(CloseImage) := GetProcedureAddress(Lib, 'TIFFClose');
    Pointer(GetField) := GetProcedureAddress(Lib, 'TIFFGetField');
    Pointer(ReadRGBA) := GetProcedureAddress(Lib, 'TIFFReadRGBAImageOriented');
    if not (Assigned(NewOptions) and Assigned(FreeOptions) and Assigned(SetSingleLimit) and
      Assigned(SetTotalLimit) and Assigned(OpenImage) and Assigned(CloseImage) and
      Assigned(GetField) and Assigned(ReadRGBA)) then Exit;
    Options := NewOptions();
    if Options = nil then Exit;
    try
      SetSingleLimit(Options, 32 * 1024 * 1024);
      SetTotalLimit(Options, 64 * 1024 * 1024);
      Image := OpenImage(PChar(Path), 'rm', Options);
    finally FreeOptions(Options); end;
    if Image = nil then Exit;
    try
      if (GetField(Image, 256, @W) = 0) or (GetField(Image, 257, @H) = 0) or
        (W > MaxPixels) or (H > MaxPixels) then Exit;
      Size := Point(W, H);
      if not ValidSize(Size) then Exit;
      SetLength(Pixels, W * H * 4);
      if ReadRGBA(Image, W, H, PCardinal(@Pixels[0]), 1, 1) = 0 then Exit;
      // libtiff returns native-endian ABGR words with associated alpha.
      for I := 0 to W * H - 1 do
      begin
        P := PCardinal(@Pixels[I * 4]);
        A := P^ shr 24;
        if A > 0 then
        begin
          ColorWord := P^;
          Pixels[I * 4] := Min(255, (ColorWord and 255) * 255 div A);
          Pixels[I * 4 + 1] := Min(255, ((ColorWord shr 8) and 255) * 255 div A);
          Pixels[I * 4 + 2] := Min(255, ((ColorWord shr 16) and 255) * 255 div A);
        end;
        Pixels[I * 4 + 3] := A;
      end;
      Result := True;
    finally CloseImage(Image); end;
  finally UnloadLibrary(Lib); end;
end;
{$ENDIF}

function ThumbnailMediaType(const MimeType: string): string;
var Separator: Integer;
begin
  Separator := Pos(';', MimeType);
  if Separator > 0 then Result := Copy(MimeType, 1, Separator - 1)
  else Result := MimeType;
  Result := LowerCase(Trim(Result));
  if Result = 'image/x-png' then Result := 'image/png'
  else if (Result = 'image/jpg') or (Result = 'image/x-jpeg') then Result := 'image/jpeg'
  else if Result = 'image/x-bmp' then Result := 'image/bmp';
end;

function IsIcon(const MimeType: string): Boolean;
begin
  Result := (MimeType = 'image/x-icon') or (MimeType = 'image/vnd.microsoft.icon') or (MimeType = 'image/x-win-bitmap');
end;

function HasFarbfeldHeader(Input: TStream): Boolean;
const Signature: array[0..7] of Char = ('f','a','r','b','f','e','l','d');
var Header: array[0..7] of Char;
begin
  Result := (Input.Read(Header, SizeOf(Header)) = SizeOf(Header)) and
    CompareMem(@Header[0], @Signature[0], SizeOf(Signature));
end;

function ReadIcon(Input: TStream; out Size: TPoint; out Image: TFPMemoryImage;
  out Pixels: TBytes): Boolean; forward;

function ReadFarbfeldSize(Stream: TStream; out Size: TPoint): Boolean; forward;
function ReadSunRasterSize(Stream: TStream; out Size: TPoint; out Stride, Depth, Format, MapLength: Cardinal): Boolean; forward;

function ReadBMP(Stream: TStream; out Size: TPoint; out Pixels: TBytes;
  IconWidth: Integer = 0; IconHeight: Integer = 0): Boolean; forward;

function LoadNetpbm(Input: TStream; Image: TFPMemoryImage): TPoint;
var Reader: TBoundedPNMReader;
begin
  Reader := TBoundedPNMReader.Create;
  try
    Image.LoadFromStream(Input, Reader);
    Result := Point(Image.Width, Image.Height);
  finally
    Reader.Free;
  end;
end;

function DetectNetpbm(Input: TStream; const Ext: string): string;
const
  Extensions: array[0..2] of string = ('.pbm', '.pgm', '.ppm');
  MimeTypes: array[0..2] of string = ('image/x-portable-bitmap', 'image/x-portable-graymap', 'image/x-portable-pixmap');
var Header: array[0..2] of Char; Kind: Integer; Image: TFPMemoryImage;
begin
  Result := '';
  if (Input.Size > MaxInputBytes) or (Input.Read(Header, SizeOf(Header)) <> SizeOf(Header)) then Exit;
  if (Header[0] <> 'P') or not (Header[1] in ['1'..'6']) or not (Header[2] in [#9..#13, ' ']) then Exit;
  Kind := (Ord(Header[1]) - Ord('1')) mod 3;
  if (Ext <> '.pnm') and (Ext <> Extensions[Kind]) then Exit;
  Input.Position := 0;
  Image := TBoundedPNMImage.Create(0, 0);
  try
    try
      if ValidSize(LoadNetpbm(Input, Image)) then Result := MimeTypes[Kind];
    except
      on FPImageException do ; // Keep malformed uploads available as downloads.
      on EReadError do ;
    end;
  finally
    Image.Free;
  end;
end;

function PNGSize(Stream: TStream): TPoint; forward;

function ValidatePhoto(Input: TStream; const MediaType: string): Boolean;
var Size: TPoint; Reader: TFPCustomImageReader; Image: TFPMemoryImage; Signature: array[0..1] of Byte;
begin
  Result := False;
  if (Input.Size < 8) or (Input.Size > MaxInputBytes) then Exit;
  try
    if MediaType = 'image/png' then Size := PNGSize(Input)
    else
    begin
      if Input.Read(Signature, SizeOf(Signature)) <> SizeOf(Signature) then Exit;
      if (Signature[0] <> $FF) or (Signature[1] <> $D8) then Exit;
      Input.Position := Input.Position - SizeOf(Signature);
      Size := TFPReaderJPEG.ImageSize(Input);
    end;
    if not ValidSize(Size) then Exit;
    Input.Position := 0;
    if MediaType = 'image/png' then Reader := TFPReaderPNG.Create
    else Reader := TFPReaderJPEG.Create;
    try
      Image := TFPMemoryImage.Create(0, 0);
      try
        Image.LoadFromStream(Input, Reader);
        Result := ((Image.Width = Size.X) and (Image.Height = Size.Y)) or
          ((MediaType = 'image/jpeg') and (Image.Width = Size.Y) and (Image.Height = Size.X));
      finally
        Image.Free;
      end;
    finally
      Reader.Free;
    end;
  except
    on FPImageException do ;
    on EReadError do ;
  end;
end;

function IsSunRasterExtension(const Ext: string): Boolean;
begin
  Result := (Ext = '.ras') or (Ext = '.sun') or (Ext = '.sunras') or
    (Ext = '.im1') or (Ext = '.im8') or (Ext = '.im24');
end;

function ReadPFM(Stream: TStream; out Size: TPoint; out Image: TFPMemoryImage): Boolean; forward;

function ReadSGI(Input:TStream; out Size:TPoint; out Pixels:TBytes):Boolean;
var Data,Row:TBytes;
  Bpc,Planes,Rows,I,X,Y,Channel,Target,Offset:Integer;
  Start,Count:Cardinal;

  function BigWord(At:Integer):Integer;
  begin
    Result:=Integer(Data[At]) shl 8 or Data[At+1];
  end;

  function BigCardinal(At:Integer):Cardinal;
  begin
    Result:=Cardinal(BigWord(At)) shl 16 or BigWord(At+2);
  end;

  function Unpack(Pos,Limit:Integer):Boolean;
  var Code,N,J,Written:Integer;
  begin
    Result:=False;
    Written:=0;
    while Pos+Bpc<=Limit do
    begin
      Code:=Data[Pos+Bpc-1];
      Inc(Pos,Bpc);
      N:=Code and 127;
      if N=0 then Exit((Written=Size.X) and (Pos=Limit));
      if (Written+N>Size.X) or (Pos+Bpc>Limit) then Exit;
      if (Code and 128)<>0 then
      begin
        if Pos+N*Bpc>Limit then Exit;
        for J:=0 to N-1 do Row[Written+J]:=Data[Pos+J*Bpc];
        Inc(Pos,N*Bpc);
      end
      else
      begin
        FillChar(Row[Written],N,Data[Pos]);
        Inc(Pos,Bpc);
      end;
      Inc(Written,N);
    end;
  end;

begin
  Result:=False;
  if (Input.Size<512) or (Input.Size>MaxInputBytes) then Exit;
  SetLength(Data,Input.Size);
  Input.ReadBuffer(Data[0],Length(Data));
  if (BigWord(0)<>474) or (Data[2]>1) or (BigCardinal(104)<>0) then Exit;
  Bpc:=Data[3];
  Size:=Point(BigWord(6),BigWord(8));
  Planes:=BigWord(10);
  if not (Bpc in [1,2]) or (BigWord(4)<1) or (BigWord(4)>3) or
     not ValidSize(Size) or (Planes<1) or (Planes>4) then Exit;
  Rows:=Size.Y*Planes;
  if Data[2]=0 then
  begin
    if Length(Data)<>512+Size.X*Rows*Bpc then Exit;
  end
  else if Length(Data)<512+8*Rows then Exit;
  SetLength(Pixels,Size.X*Size.Y*4);
  FillChar(Pixels[0],Length(Pixels),255);
  SetLength(Row,Size.X);
  // SGI stores separate planes, each starting at the bottom of the image.
  for I:=0 to Rows-1 do
  begin
    if Data[2]=1 then
    begin
      Start:=BigCardinal(512+4*I);
      Count:=BigCardinal(512+4*(Rows+I));
      if (Start<512+8*Rows) or (Start>Length(Data)) or (Count>Length(Data)-Start) then Exit;
      if not Unpack(Start,Start+Count) then Exit;
    end
    else
    begin
      Offset:=512+I*Size.X*Bpc;
      for X:=0 to Size.X-1 do Row[X]:=Data[Offset+X*Bpc];
    end;
    Channel:=I div Size.Y;
    if (Planes=2) and (Channel=1) then Channel:=3;
    Y:=Size.Y-1-I mod Size.Y;
    Target:=Y*Size.X*4;
    for X:=0 to Size.X-1 do
    begin
      Pixels[Target+Channel]:=Row[X];
      if (Planes<=2) and (Channel=0) then
      begin
        Pixels[Target+1]:=Row[X];
        Pixels[Target+2]:=Row[X];
      end;
      Inc(Target,4);
    end;
  end;
  Result:=True;
end;

function IsSGI(const MediaType:string):Boolean;
begin
  Result:=(MediaType='image/sgi') or (MediaType='image/x-sgi') or (MediaType='image/rgb');
end;

function SGIExtension(const Ext:string):Boolean;
begin
  Result:=(Ext='.sgi') or (Ext='.rgb') or (Ext='.rgba') or (Ext='.bw');
end;

function AttachmentThumbnailUploadType(Input: TStream; const FileName, MimeType, StoredPath: string): string;
var MediaType, Ext: string; Position: Int64; Stride, Depth, Format, MapLength: Cardinal; Size:TPoint; Pixels:TBytes; Icon:TFPMemoryImage; Codec:TWebPCodec;
begin
  Result := MimeType;
  MediaType := ThumbnailMediaType(MimeType);
  if (MediaType <> '') and (MediaType <> 'application/octet-stream') then Exit;
  Ext := LowerCase(ExtractFileExt(FileName));
  if not SGIExtension(Ext) and not IsSunRasterExtension(Ext) and (Ext <> '.ff') and (Ext <> '.farbfeld') and (Ext <> '.xbm') and (Ext <> '.pcx') and
    (Ext <> '.qoi') and (Ext <> '.wbmp') and (Ext <> '.tga') and (Ext <> '.ico') and (Ext <> '.cur') and (Ext <> '.pam') and (Ext <> '.bmp') and (Ext <> '.webp') and
    (Ext <> '.pbm') and (Ext <> '.pgm') and (Ext <> '.ppm') and (Ext <> '.pnm') and
    (Ext <> '.pfm') and (Ext <> '.png') and (Ext <> '.jpg') and (Ext <> '.jpeg') and (Ext <> '.jpe') and (Ext <> '.jfif')
    {$IF DEFINED(LINUX) OR DEFINED(DARWIN)} and (Ext <> '.gif') and (Ext <> '.tif') and (Ext <> '.tiff') {$ENDIF} then Exit;
  Position := Input.Position;
  try
    Input.Position := 0;
    {$IF DEFINED(LINUX) OR DEFINED(DARWIN)}
    if Ext = '.gif' then
    begin
      if (Input.Size = 0) or (Input.Size > MaxInputBytes) then Exit;
      Icon := nil;
      try
        if ReadGif(StoredPath, Size, Icon) then Result := 'image/gif';
      finally
        Icon.Free;
      end;
    end
    else if (Ext = '.tif') or (Ext = '.tiff') then
    begin
      if (Input.Size > 0) and (Input.Size <= MaxInputBytes) and ReadTIFF(StoredPath, Size, Pixels) then
        Result := 'image/tiff';
    end
    else
    {$ENDIF}
    if (Ext = '.png') or (Ext = '.jpg') or (Ext = '.jpeg') or (Ext = '.jpe') or (Ext = '.jfif') then
    begin
      if Ext = '.png' then MediaType := 'image/png' else MediaType := 'image/jpeg';
      if ValidatePhoto(Input, MediaType) then Result := MediaType;
    end
    else if (Ext = '.pbm') or (Ext = '.pgm') or (Ext = '.ppm') or (Ext = '.pnm') then
    begin
      MediaType := DetectNetpbm(Input, Ext);
      if MediaType <> '' then Result := MediaType;
    end
    else if Ext = '.pfm' then
    begin
      Icon := nil;
      try
        if ReadPFM(Input, Size, Icon) then Result := 'image/x-portable-floatmap';
      finally
        Icon.Free;
      end;
    end
    else if Ext = '.webp' then
    begin
      if (Input.Size = 0) or (Input.Size > MaxInputBytes) then Exit;
      Codec := LoadWebP;
      try
        if ReadWebP(Codec, Input, Size, Pixels) then Result := 'image/webp';
      finally
        if Codec.Lib <> NilHandle then UnloadLibrary(Codec.Lib);
      end;
    end
    else if Ext = '.bmp' then
    begin
      try
        if (Input.Size <= MaxInputBytes) and ReadBMP(Input, Size, Pixels) then
          Result := 'image/bmp';
      except
        on EReadError do ; // A truncated bitmap remains an ordinary download.
      end;
    end
    else if Ext = '.pam' then
    begin
      if (Input.Size > 0) and (Input.Size <= MaxInputBytes) and ReadPAM(Input, Size, Pixels) then
        Result := 'image/x-portable-arbitrarymap';
    end
    else if (Ext = '.ico') or (Ext = '.cur') then
    begin
      Icon := nil;
      try
        try
          if (Input.Size < 6) or (Input.Size > MaxInputBytes) then Exit;
          Input.Position := 2;
          if Input.ReadByte <> 1 + Ord(Ext = '.cur') then Exit;
          Input.Position := 0;
          if ReadIcon(Input, Size, Icon, Pixels) then
          begin
            if Ext = '.cur' then Result := 'image/x-win-bitmap'
            else Result := 'image/vnd.microsoft.icon';
          end;
        except
          // The file stays downloadable when its embedded image cannot be decoded.
        end;
      finally Icon.Free; end;
    end
    else if Ext = '.tga' then
    begin
      if (Input.Size > 0) and (Input.Size <= MaxInputBytes) and ReadTarga(Input, Size, Pixels) then
        Result := 'image/x-tga';
    end
    else if Ext = '.wbmp' then
    begin
      if (Input.Size > 0) and (Input.Size <= MaxInputBytes) and ReadWBMP(Input, Size, Pixels) then
        Result := 'image/vnd.wap.wbmp';
    end
    else if Ext = '.qoi' then
    begin
      if (Input.Size > 0) and (Input.Size <= MaxInputBytes) and ReadQOI(Input, Size, Pixels) then
        Result := 'image/qoi';
    end
    else if Ext = '.pcx' then
    begin
      if (Input.Size > 0) and (Input.Size <= MaxInputBytes) and ReadPCX(Input, Size, Pixels) then
        Result := 'image/vnd.zbrush.pcx';
    end
    else if SGIExtension(Ext) then
    begin
      if ReadSGI(Input,Size,Pixels) then Result:='image/sgi';
    end
    else if IsSunRasterExtension(Ext) then
    begin
      if ReadSunRasterSize(Input, Size, Stride, Depth, Format, MapLength) then Result := 'image/x-sun-raster';
    end
    else if Ext = '.xbm' then
    begin
      if (Input.Size > 0) and (Input.Size <= MaxInputBytes) and ReadXBM(Input, Size, Pixels) then
        Result := 'image/x-xbitmap';
    end
    else if (Input.Size <= MaxInputBytes) and ReadFarbfeldSize(Input, Size) then Result := 'image/farbfeld';
  finally Input.Position := Position; end;
end;

function IsFarbfeld(const MimeType: string): Boolean;
begin
  Result := (MimeType = 'image/farbfeld') or (MimeType = 'image/x-farbfeld');
end;

function IsSunRaster(const MimeType: string): Boolean;
begin
  Result := (MimeType = 'image/x-sun-raster') or (MimeType = 'image/x-sun-rasterfile') or
    (MimeType = 'image/x-ora-rasf');
end;

function IsPFM(const MimeType: string): Boolean;
begin
  Result := MimeType = 'image/x-portable-floatmap';
end;

function ReadPFM(Stream: TStream; out Size: TPoint; out Image: TFPMemoryImage): Boolean;
var
  Kind, WidthText, HeightText, ScaleText: string;
  W, H, Channels, X, Y, C, Offset: Integer;
  Scale: Double;
  Bits: Cardinal;
  FloatSample: Single;
  Format: TFormatSettings;
  Row: TBytes;
  Color: TFPColor;
  Samples: array[0..2] of Word;
  LittleEndian: Boolean;

  function HeaderToken: string;
  var B: Byte;
  begin
    Result := '';
    repeat
      if (Stream.Position >= 1024) or (Stream.Read(B, 1) <> 1) then Exit;
    until not (B in [9, 10, 13, 32]);
    repeat
      Result := Result + Char(B);
      if (Length(Result) > 64) or (Stream.Read(B, 1) <> 1) then Exit('');
    until B in [9, 10, 13, 32];
    if B = 13 then
    begin
      if Stream.Read(B, 1) <> 1 then Exit('');
      if B <> 10 then Stream.Seek(-1, soCurrent);
    end;
  end;

begin
  Result := False;
  Image := nil;
  if (Stream.Size < 12) or (Stream.Size > MaxInputBytes) then Exit;
  Kind := HeaderToken;
  if Kind = 'PF' then Channels := 3
  else if Kind = 'Pf' then Channels := 1
  else Exit;
  WidthText := HeaderToken;
  HeightText := HeaderToken;
  ScaleText := HeaderToken;
  Format := DefaultFormatSettings;
  Format.DecimalSeparator := '.';
  if not TryStrToInt(WidthText, W) or not TryStrToInt(HeightText, H) or
    not TryStrToFloat(ScaleText, Scale, Format) then Exit;
  if IsNan(Scale) or IsInfinite(Scale) or (Scale = 0) then Exit;
  Size := Point(W, H);
  if not ValidSize(Size) or (Stream.Size - Stream.Position <> Int64(W) * H * Channels * 4) then Exit;
  LittleEndian := Scale < 0;
  Scale := Abs(Scale);
  Image := TFPMemoryImage.Create(W, H);
  SetLength(Row, W * Channels * 4);
  // Netpbm PFM stores the bottom row first.
  for Y := H - 1 downto 0 do
  begin
    Stream.ReadBuffer(Row[0], Length(Row));
    for X := 0 to W - 1 do
    begin
      for C := 0 to Channels - 1 do
      begin
        Offset := (X * Channels + C) * 4;
        if LittleEndian then
          Bits := Cardinal(Row[Offset+3]) shl 24 or Cardinal(Row[Offset+2]) shl 16 or
            Cardinal(Row[Offset+1]) shl 8 or Row[Offset]
        else
          Bits := Cardinal(Row[Offset]) shl 24 or Cardinal(Row[Offset+1]) shl 16 or
            Cardinal(Row[Offset+2]) shl 8 or Row[Offset+3];
        if (Bits and $7F800000) = $7F800000 then Exit;
        Move(Bits, FloatSample, SizeOf(FloatSample));
        if FloatSample <= 0 then Samples[C] := 0
        else if (Scale >= 1) and (FloatSample >= 1 / Scale) then Samples[C] := 65535
        else Samples[C] := Round(Min(1, FloatSample * Scale) * 65535);
      end;
      if Channels = 1 then
      begin
        Samples[1] := Samples[0];
        Samples[2] := Samples[0];
      end;
      Color.Red := Samples[0];
      Color.Green := Samples[1];
      Color.Blue := Samples[2];
      Color.Alpha := 65535;
      Image.Colors[X, Y] := Color;
    end;
  end;
  Result := True;
end;

function SupportsAttachmentThumbnail(const MimeType: string): Boolean;
var MediaType: string;
begin
  MediaType := ThumbnailMediaType(MimeType);
  Result := (MediaType = 'image/png') or (MediaType = 'image/jpeg') or (MediaType = 'image/pjpeg') or
    (MediaType = 'image/webp') or (MediaType = 'image/bmp') or (MediaType = 'image/x-ms-bmp') or
    IsSGI(MediaType) or IsSunRaster(MediaType) or IsFarbfeld(MediaType) or IsXBM(MediaType) or IsWBMP(MediaType) or IsPAM(MediaType) or IsPFM(MediaType) or IsNetpbm(MediaType) or IsTarga(MediaType) or IsQOI(MediaType) or IsIcon(MediaType) or IsPCX(MediaType)
    {$IF DEFINED(LINUX) OR DEFINED(DARWIN)} or (MediaType = 'image/gif') or IsTIFF(MediaType) {$ENDIF};
end;

function ReadBE32(Stream: TStream): Cardinal;
var B: array[0..3] of Byte;
begin
  Stream.ReadBuffer(B, SizeOf(B));
  Result := (Cardinal(B[0]) shl 24) or (Cardinal(B[1]) shl 16) or (Cardinal(B[2]) shl 8) or B[3];
end;

function ReadSunRasterSize(Stream: TStream; out Size: TPoint; out Stride, Depth, Format, MapLength: Cardinal): Boolean;
var W, H, DataLength, MapType: Cardinal; RowBytes: Int64;
begin
  Result := False;
  if (Stream.Size < 32) or (Stream.Size > MaxInputBytes) then Exit;
  if ReadBE32(Stream) <> $59A66A95 then Exit;
  W := ReadBE32(Stream);
  H := ReadBE32(Stream);
  Depth := ReadBE32(Stream);
  DataLength := ReadBE32(Stream);
  Format := ReadBE32(Stream);
  MapType := ReadBE32(Stream);
  MapLength := ReadBE32(Stream);
  if (W > MaxPixels) or (H > MaxPixels) then Exit;
  Size := Point(W, H);
  if not ValidSize(Size) or not (Depth in [1, 4, 8, 24, 32]) or (Format > 3) then Exit;
  if MapType = 0 then
  begin
    if (MapLength <> 0) or (Depth = 4) then Exit;
  end
  else if (MapType <> 1) or (Depth > 8) or (MapLength = 0) or
    (MapLength mod 3 <> 0) or (MapLength div 3 > Cardinal(1 shl Depth)) then Exit;
  if Int64(MapLength) >= Stream.Size - Stream.Position then Exit;
  // Rasterfile scanlines are padded to a 16-bit boundary.
  RowBytes := ((Int64(W) * Depth + 15) div 16) * 2;
  if Format = 2 then
  begin
    if DataLength <> Stream.Size - Stream.Position - MapLength then Exit;
    // A three-byte run expands to at most 256 bytes.
    if RowBytes * H > (Int64(DataLength) div 3) * 256 + DataLength mod 3 then Exit;
  end
  else if (RowBytes * H <> Stream.Size - Stream.Position - MapLength) or
    ((DataLength <> 0) and (DataLength <> RowBytes * H)) then Exit;
  Stride := RowBytes;
  Result := True;
end;

function ReadSunRaster(Stream: TStream; out Size: TPoint; out Pixels: TBytes): Boolean;
var Row, Palette: TBytes; Stride, Depth, Format, MapLength: Cardinal;
  X, Y, Source, Target, Index, Colors, Run, Sample: Integer;
  function ReadRow: Boolean;
  var I: Integer;
  begin
    if Format <> 2 then
    begin
      Stream.ReadBuffer(Row[0], Length(Row));
      Exit(True);
    end;
    for I := 0 to High(Row) do
    begin
      if Run = 0 then
      begin
        if Stream.Position >= Stream.Size then Exit(False);
        Sample := Stream.ReadByte;
        Run := 1;
        if Sample = $80 then
        begin
          if Stream.Position >= Stream.Size then Exit(False);
          Run := Stream.ReadByte + 1;
          if Run > 1 then
          begin
            if Stream.Position >= Stream.Size then Exit(False);
            Sample := Stream.ReadByte;
          end;
        end;
      end;
      Row[I] := Sample;
      Dec(Run);
    end;
    Result := True;
  end;
begin
  Result := False;
  if not ReadSunRasterSize(Stream, Size, Stride, Depth, Format, MapLength) then Exit;
  SetLength(Palette, MapLength);
  if MapLength > 0 then Stream.ReadBuffer(Palette[0], MapLength);
  Colors := MapLength div 3;
  Run := 0;
  SetLength(Row, Stride);
  SetLength(Pixels, Size.X * Size.Y * 4);
  Target := 0;
  for Y := 0 to Size.Y - 1 do
  begin
    if not ReadRow then Exit;
    for X := 0 to Size.X - 1 do
    begin
      if Depth <= 8 then
      begin
        case Depth of
          1: Index := (Row[X div 8] shr (7 - X mod 8)) and 1;
          4: Index := (Row[X div 2] shr (4 * (1 - X mod 2))) and 15;
        else Index := Row[X];
        end;
        if Colors > 0 then
        begin
          if Index >= Colors then Exit;
          Pixels[Target] := Palette[Index];
          Pixels[Target + 1] := Palette[Colors + Index];
          Pixels[Target + 2] := Palette[2 * Colors + Index];
        end
        else
        begin
          if Depth = 1 then Index := 255 * (1 - Index);
          Pixels[Target] := Index;
          Pixels[Target + 1] := Index;
          Pixels[Target + 2] := Index;
        end;
      end
      else
      begin
        // The leading byte of a 32-bit pixel is padding.
        Source := X * (Depth div 8) + Ord(Depth = 32);
        if Format = 3 then
        begin
          Pixels[Target] := Row[Source];
          Pixels[Target + 2] := Row[Source + 2];
        end
        else
        begin
          Pixels[Target] := Row[Source + 2];
          Pixels[Target + 2] := Row[Source];
        end;
        Pixels[Target + 1] := Row[Source + 1];
      end;
      Pixels[Target + 3] := 255;
      Inc(Target, 4);
    end;
  end;
  Result := (Run = 0) and (Stream.Position = Stream.Size);
end;

function ReadFarbfeldSize(Stream: TStream; out Size: TPoint): Boolean;
var W, H: Cardinal;
begin
  Result := False;
  if (Stream.Size < 16) or not HasFarbfeldHeader(Stream) then Exit;
  W := ReadBE32(Stream);
  H := ReadBE32(Stream);
  if (W > MaxPixels) or (H > MaxPixels) then Exit;
  Size := Point(W, H);
  Result := ValidSize(Size) and (Stream.Size - Stream.Position = Int64(W) * H * 8);
end;

function ReadFarbfeld(Stream: TStream; out Size: TPoint; out Source: TFPMemoryImage): Boolean;
var X, Y, Offset: Integer;
  Row: TBytes; Color: TFPColor;

  function Sample(Index: Integer): Word;
  begin
    Result := Word(Row[Index]) shl 8 or Row[Index + 1];
  end;

begin
  Result := False;
  if not ReadFarbfeldSize(Stream, Size) then Exit;
  Source := TFPMemoryImage.Create(Size.X, Size.Y);
  SetLength(Row, Size.X * 8);
  for Y := 0 to Size.Y - 1 do
  begin
    Stream.ReadBuffer(Row[0], Length(Row));
    for X := 0 to Size.X - 1 do
    begin
      Offset := X * 8;
      Color.Red := Sample(Offset);
      Color.Green := Sample(Offset + 2);
      Color.Blue := Sample(Offset + 4);
      Color.Alpha := Sample(Offset + 6);
      Source.Colors[X, Y] := Color;
    end;
  end;
  Result := True;
end;

// Check full-width dimensions and chunk sizes before the PNG reader allocates.
function PNGSize(Stream: TStream): TPoint;
const Signature: array[0..7] of Byte = (137, 80, 78, 71, 13, 10, 26, 10);
var Header: array[0..7] of Byte; Kind: string[4]; N, W, H: Cardinal; First: Boolean;
begin
  Result := Point(0, 0);
  Stream.ReadBuffer(Header, SizeOf(Header));
  if not CompareMem(@Header[0], @Signature[0], SizeOf(Header)) then Exit;
  First := True;
  repeat
    N := ReadBE32(Stream);
    SetLength(Kind, 4);
    Stream.ReadBuffer(Kind[1], 4);
    if Int64(N) + 4 > Stream.Size - Stream.Position then Exit(Point(0, 0));
    if First then
    begin
      if (Kind <> 'IHDR') or (N <> 13) then Exit;
      W := ReadBE32(Stream);
      H := ReadBE32(Stream);
      if (W = 0) or (H = 0) or (W > MaxPixels) or (H > MaxPixels) or
        (Int64(W) * H > MaxPixels) then Exit;
      Result := Point(W, H);
      Dec(N, 8);
      First := False;
    end
    else if Kind = 'IHDR' then Exit(Point(0, 0));
    Stream.Seek(Int64(N) + 4, soCurrent);
  until Kind = 'IEND';
end;

function ReadIcon(Input: TStream; out Size: TPoint; out Image: TFPMemoryImage;
  out Pixels: TBytes): Boolean;
var Header: array[0..5] of Byte; Entry: array[0..15] of Byte;
  Count, I, W, H, Area, BestArea, BestW, BestH: Integer;
  IsPNG, BestPNG: Boolean;
  FirstWord: Cardinal;
  Offset, Length, BestOffset, BestLength: Cardinal;
  PNG: TMemoryStream; Reader: TFPReaderPNG;
  function Entry32(Index: Integer): Cardinal;
  begin
    Result := Cardinal(Entry[Index]) or (Cardinal(Entry[Index + 1]) shl 8) or
      (Cardinal(Entry[Index + 2]) shl 16) or (Cardinal(Entry[Index + 3]) shl 24);
  end;
begin
  Result := False;
  Input.ReadBuffer(Header, SizeOf(Header));
  if (Header[0] <> 0) or (Header[1] <> 0) or not (Header[2] in [1, 2]) or (Header[3] <> 0) then Exit;
  Count := Header[4] + 256 * Header[5];
  if SizeOf(Header) + Count * SizeOf(Entry) > Input.Size then Exit;
  BestArea := 0;
  BestOffset := 0;
  BestLength := 0;
  BestW := 0;
  BestH := 0;
  BestPNG := False;
  for I := 0 to Count - 1 do
  begin
    Input.Position := SizeOf(Header) + I * SizeOf(Entry);
    Input.ReadBuffer(Entry, SizeOf(Entry));
    W := Entry[0]; if W = 0 then W := 256;
    H := Entry[1]; if H = 0 then H := 256;
    Area := W * H;
    if Area <= BestArea then Continue;
    Length := Entry32(8);
    Offset := Entry32(12);
    if (Length < 33) or (Offset < SizeOf(Header) + Count * SizeOf(Entry)) or
      (Int64(Offset) + Length > Input.Size) then Continue;
    Input.Position := Offset;
    FirstWord := ReadBE32(Input);
    IsPNG := FirstWord = $89504E47;
    if IsPNG then
    begin
      if (ReadBE32(Input) <> $0D0A1A0A) or (ReadBE32(Input) <> 13) or
        (ReadBE32(Input) <> $49484452) then Continue;
      if (ReadBE32(Input) <> Cardinal(W)) or (ReadBE32(Input) <> Cardinal(H)) then Continue;
    end
    else if (FirstWord <> $0C000000) and (FirstWord <> $28000000) and
      (FirstWord <> $6C000000) and (FirstWord <> $7C000000) then Continue;
    BestW := W;
    BestH := H;
    BestPNG := IsPNG;
    BestArea := Area;
    BestOffset := Offset;
    BestLength := Length;
  end;
  if BestArea = 0 then Exit;
  PNG := TMemoryStream.Create;
  Reader := nil;
  try
    Input.Position := BestOffset;
    PNG.CopyFrom(Input, BestLength);
    PNG.Position := 0;
    if not BestPNG then Exit(ReadBMP(PNG, Size, Pixels, BestW, BestH));
    Size := PNGSize(PNG);
    if not ValidSize(Size) then Exit;
    PNG.Position := 0;
    Reader := TFPReaderPNG.Create;
    Image := TFPMemoryImage.Create(0, 0);
    Image.LoadFromStream(PNG, Reader);
    Result := (Image.Width = Size.X) and (Image.Height = Size.Y);
  finally
    Reader.Free;
    PNG.Free;
  end;
end;


// Windows bitmap with a CORE, INFO, V4 or V5 header.
function ReadBMP(Stream: TStream; out Size: TPoint; out Pixels: TBytes;
  IconWidth: Integer; IconHeight: Integer): Boolean;
var Header: array[0..53] of Byte; Width, Height: LongInt;
  Row: TBytes; Palette: array[0..1023] of Byte;
  Bits, PixelBytes, Stride, X, Y, DestY, Source, Dest, Index: Integer;
  PixelOffset, PaletteCount, Compression, PackedColor, UsedBits: Cardinal;
  MaskBytes: array[0..15] of Byte;
  Masks, ChannelMax: array[0..3] of Cardinal;
  Shifts: array[0..3] of Integer;
  Channel, ChannelCount, DibSize, HeaderEnd, MaskLength, PaletteStride: Integer;
  BottomUp, Icon, HasAlpha: Boolean; Color: Word;
  FileHeaderSize, MaskStride: Integer;
  function LE32(const Data: array of Byte; Offset: Integer): Cardinal;
  begin
    Result := Cardinal(Data[Offset]) or (Cardinal(Data[Offset+1]) shl 8) or
      (Cardinal(Data[Offset+2]) shl 16) or (Cardinal(Data[Offset+3]) shl 24);
  end;
  procedure WriteIndexedPixel(Destination, PaletteIndex: Integer);
  var Entry: Integer;
  begin
    Entry := PaletteIndex * PaletteStride;
    Pixels[Destination] := Palette[Entry + 2];
    Pixels[Destination + 1] := Palette[Entry + 1];
    Pixels[Destination + 2] := Palette[Entry];
    Pixels[Destination + 3] := 255;
  end;

  function ReadRLE: Boolean;
  var Pair, Delta: array[0..1] of Byte; Literal: array[0..255] of Byte;
    PX, PY, Count, Bytes, K, PaletteIndex: Integer; Encoded: Boolean;
  begin
    Result := False;
    for K := 0 to Width * Height - 1 do WriteIndexedPixel(K * 4, 0);
    PX := 0;
    PY := 0;
    while Stream.Position < Stream.Size do
    begin
      Stream.ReadBuffer(Pair, SizeOf(Pair));
      Encoded := Pair[0] <> 0;
      if not Encoded then
        case Pair[1] of
          0:
            begin
              if PY >= Height then Exit;
              PX := 0;
              Inc(PY);
              Continue;
            end;
          1: Exit(True);
          2:
            begin
              Stream.ReadBuffer(Delta, SizeOf(Delta));
              Inc(PX, Delta[0]);
              Inc(PY, Delta[1]);
              if (PX > Width) or (PY >= Height) then Exit;
              Continue;
            end;
        end;
      Count := Pair[0];
      if not Encoded then Count := Pair[1];
      if (PY >= Height) or (Count > Width - PX) then Exit;
      if not Encoded then
      begin
        Bytes := (Count * Bits + 7) div 8;
        Stream.ReadBuffer(Literal, (Bytes + 1) and not 1);
      end;
      for K := 0 to Count - 1 do
      begin
        if Encoded then PaletteIndex := Pair[1]
        else PaletteIndex := Literal[K * Bits div 8];
        if Bits = 4 then
          if Odd(K) then PaletteIndex := PaletteIndex and $0F
          else PaletteIndex := PaletteIndex shr 4;
        if Cardinal(PaletteIndex) >= PaletteCount then Exit;
        WriteIndexedPixel(((Height - 1 - PY) * Width + PX) * 4, PaletteIndex);
        Inc(PX);
      end;
    end;
  end;

begin
  Result := False;
  Icon := IconWidth <> 0;
  FileHeaderSize := 14;
  if Icon then
  begin
    FileHeaderSize := 0;
    Stream.ReadBuffer(Header[14], 4);
  end
  else
  begin
    Stream.ReadBuffer(Header, 18);
    if (Header[0] <> Ord('B')) or (Header[1] <> Ord('M')) then Exit;
  end;
  if not (LE32(Header, 14) in [12, 40, 108, 124]) then Exit;
  DibSize := LE32(Header, 14);
  HeaderEnd := FileHeaderSize + DibSize;
  PaletteCount := 0;
  Compression := 0;
  if DibSize = 12 then
  begin
    Stream.ReadBuffer(Header[18], 8);
    if (Header[22] <> 1) or (Header[23] <> 0) or (Header[25] <> 0) or
      not (Header[24] in [1, 4, 8, 24]) then Exit;
    Width := Header[18] + 256 * Header[19];
    Height := Header[20] + 256 * Header[21];
    Bits := Header[24];
    PaletteStride := 3;
  end
  else
  begin
    Stream.ReadBuffer(Header[18], SizeOf(Header) - 18);
    if (Header[26] <> 1) or (Header[27] <> 0) or (Header[29] <> 0) or
      not (Header[28] in [1, 4, 8, 16, 24, 32]) then Exit;
    Bits := Header[28];
    Width := LongInt(LE32(Header, 18));
    Height := LongInt(LE32(Header, 22));
    Compression := LE32(Header, 30);
    case Compression of
      0: ;
      1: if (Bits <> 8) or (Height < 0) then Exit;
      2: if (Bits <> 4) or (Height < 0) then Exit;
      3: if not (Bits in [16, 32]) then Exit;
      else Exit;
    end;
    PaletteStride := 4;
    PaletteCount := LE32(Header, 46);
  end;
  PixelBytes := Bits div 8;
  if Icon then
  begin
    if (Width <> IconWidth) or (Height <> IconHeight * 2) or (Compression in [1, 2]) then Exit;
    Height := IconHeight;
    PixelOffset := HeaderEnd;
    if (Compression = 3) and (DibSize = 40) then Inc(PixelOffset, 12);
    if Bits <= 8 then
    begin
      if PaletteCount = 0 then PaletteCount := 1 shl Bits;
      if PaletteCount > 1 shl Bits then Exit;
      Inc(PixelOffset, PaletteCount * PaletteStride);
    end;
  end
  else PixelOffset := LE32(Header, 10);
  if (PixelOffset < HeaderEnd) or (PixelOffset > Stream.Size) then Exit;
  ChannelCount := 3;
  if Bits <= 8 then
  begin
    if PaletteCount = 0 then PaletteCount := 1 shl Bits;
    if (PaletteCount > 1 shl Bits) or (PaletteCount * PaletteStride > PixelOffset - HeaderEnd) then Exit;
    Stream.Position := HeaderEnd;
    Stream.ReadBuffer(Palette, PaletteCount * PaletteStride);
  end;
  if Compression = 3 then
  begin
    MaskLength := 12;
    if DibSize > 40 then MaskLength := 16;
    if PixelOffset < FileHeaderSize + 40 + MaskLength then Exit;
    Stream.ReadBuffer(MaskBytes, MaskLength);
    if (DibSize > 40) and (LE32(MaskBytes, 12) <> 0) then ChannelCount := 4;
    UsedBits := 0;
    for Channel := 0 to ChannelCount - 1 do
    begin
      Masks[Channel] := LE32(MaskBytes, Channel * 4);
      if (Masks[Channel] = 0) or ((Masks[Channel] and UsedBits) <> 0) or
        ((Bits = 16) and (Masks[Channel] > $FFFF)) then Exit;
      UsedBits := UsedBits or Masks[Channel];
      ChannelMax[Channel] := Masks[Channel];
      Shifts[Channel] := 0;
      while (ChannelMax[Channel] and 1) = 0 do
      begin
        ChannelMax[Channel] := ChannelMax[Channel] shr 1;
        Inc(Shifts[Channel]);
      end;
      if (QWord(ChannelMax[Channel]) and (QWord(ChannelMax[Channel]) + 1)) <> 0 then Exit;
    end;
  end;
  Stream.Position := PixelOffset;
  if (Width <= 0) or (Height = 0) or (Height = Low(LongInt)) then Exit;
  BottomUp := Height > 0;
  Height := Abs(Height);
  if not ValidSize(Point(Width, Height)) then Exit;
  Stride := ((Width * Bits + 31) div 32) * 4;
  if not (Compression in [1, 2]) and (Int64(Stride) * Height > Stream.Size - PixelOffset) then Exit;
  Size := Point(Width, Height);
  SetLength(Pixels, Width * Height * 4);
  if Compression in [1, 2] then Exit(ReadRLE);
  HasAlpha := False;
  SetLength(Row, Stride);
  for Y := 0 to Height - 1 do
  begin
    Stream.ReadBuffer(Row[0], Stride);
    DestY := Y;
    if BottomUp then DestY := Height - 1 - Y;
    for X := 0 to Width - 1 do
    begin
      Source := X * PixelBytes;
      Dest := (DestY * Width + X) * 4;
      if Bits <= 8 then
      begin
        Index := (Row[(X * Bits) div 8] shr (8 - Bits - ((X * Bits) and 7))) and ((1 shl Bits) - 1);
        if Cardinal(Index) >= PaletteCount then Exit;
        WriteIndexedPixel(Dest, Index);
      end
      else if Compression = 3 then
      begin
        if PixelBytes = 2 then PackedColor := Row[Source] or (Cardinal(Row[Source + 1]) shl 8)
        else PackedColor := LE32(Row, Source);
        for Channel := 0 to ChannelCount - 1 do
          Pixels[Dest + Channel] := (QWord((PackedColor and Masks[Channel]) shr Shifts[Channel]) * 255 +
            ChannelMax[Channel] div 2) div ChannelMax[Channel];
      end
      else if PixelBytes = 2 then
      begin
        Color := Row[Source] or (Word(Row[Source + 1]) shl 8);
        Pixels[Dest] := Expand5(Color shr 10);
        Pixels[Dest + 1] := Expand5(Color shr 5);
        Pixels[Dest + 2] := Expand5(Color);
      end
      else
      begin
        Pixels[Dest] := Row[Source + 2];
        Pixels[Dest + 1] := Row[Source + 1];
        Pixels[Dest + 2] := Row[Source];
      end;
      if ChannelCount = 3 then
        if Icon and (Bits = 32) and (Compression = 0) then Pixels[Dest + 3] := Row[Source + 3]
        else Pixels[Dest + 3] := 255;
      if Icon and (((Bits = 32) and (Compression = 0)) or (ChannelCount = 4)) and
        (Pixels[Dest + 3] <> 0) then HasAlpha := True;
    end;
  end;
  // Legacy icons use the trailing, bottom-up 1-bit AND mask when the
  // bitmap supplies no usable alpha channel.
  if Icon and not HasAlpha then
  begin
    MaskStride := ((Width + 31) div 32) * 4;
    if Int64(MaskStride) * Height > Stream.Size - Stream.Position then Exit;
    SetLength(Row, MaskStride);
    for Y := Height - 1 downto 0 do
    begin
      Stream.ReadBuffer(Row[0], MaskStride);
      for X := 0 to Width - 1 do
        if (Row[X div 8] and ($80 shr (X and 7))) <> 0 then Pixels[(Y * Width + X) * 4 + 3] := 0
        else Pixels[(Y * Width + X) * 4 + 3] := 255;
    end;
  end;
  Result := True;
end;

{$if not declared(TExifOrientation)}
// Older FCL JPEG readers return the stored pixel order.
function JPEGOrientation(Stream: TStream): Integer;
var Marker, B: Byte; SegmentSize, Entry, Count: Integer; Data: TBytes;
  Directory: Cardinal; Value: Word; LittleEndian: Boolean;

  function WordAt(Index: Integer): Word;
  begin
    if LittleEndian then Result := Data[Index] or (Word(Data[Index + 1]) shl 8)
    else Result := (Word(Data[Index]) shl 8) or Data[Index + 1];
  end;

  function LongAt(Index: Integer): Cardinal;
  begin
    if LittleEndian then Result := WordAt(Index) or (Cardinal(WordAt(Index + 2)) shl 16)
    else Result := (Cardinal(WordAt(Index)) shl 16) or WordAt(Index + 2);
  end;

begin
  Result := 1;
  Stream.Position := 2; // The JPEG size probe has already validated the signature.
  while Stream.Position < Stream.Size - 1 do
  begin
    if (Stream.Read(B, 1) <> 1) or (B <> $FF) then Exit;
    repeat
      if Stream.Read(Marker, 1) <> 1 then Exit;
    until Marker <> $FF;
    if (Marker = $DA) or (Marker = $D9) then Exit;
    if (Marker = $01) or (Marker in [$D0..$D7]) then Continue;
    if Stream.Read(B, 1) <> 1 then Exit;
    SegmentSize := Integer(B) shl 8;
    if Stream.Read(B, 1) <> 1 then Exit;
    Inc(SegmentSize, B - 2);
    if (SegmentSize < 0) or (SegmentSize > Stream.Size - Stream.Position) then Exit;
    if (Marker <> $E1) or (SegmentSize < 14) then
    begin
      Stream.Seek(SegmentSize, soCurrent);
      Continue;
    end;
    SetLength(Data, SegmentSize);
    Stream.ReadBuffer(Data[0], SegmentSize);
    if (Data[0] <> Ord('E')) or (Data[1] <> Ord('x')) or (Data[2] <> Ord('i')) or
      (Data[3] <> Ord('f')) or (Data[4] <> 0) or (Data[5] <> 0) then Continue;
    LittleEndian := (Data[6] = Ord('I')) and (Data[7] = Ord('I'));
    if not LittleEndian and ((Data[6] <> Ord('M')) or (Data[7] <> Ord('M'))) then Continue;
    if WordAt(8) <> 42 then Continue;
    Directory := LongAt(10);
    if (Directory < 8) or (Directory > Cardinal(SegmentSize - 8)) then Continue;
    Entry := Directory + 6;
    Count := WordAt(Entry);
    Inc(Entry, 2);
    if Count > (SegmentSize - Entry) div 12 then Continue;
    while Count > 0 do
    begin
      if (WordAt(Entry) = $0112) and (WordAt(Entry + 2) = 3) and (LongAt(Entry + 4) = 1) then
      begin
        Value := WordAt(Entry + 8);
        if Value in [1..8] then Exit(Value);
      end;
      Inc(Entry, 12);
      Dec(Count);
    end;
  end;
end;
{$endif}

function RenderAttachmentThumbnail(Output: TStream; const Path, MimeType: string;
  PreferWebP: Boolean; out Size: TPoint; out OutputType: string): Boolean;
var Input: TFileStream; Source, Preview: TFPMemoryImage;
  Reader: TFPCustomImageReader; Writer: TFPWriterPNG; W, H, X, Y, SX, SY, Offset: Integer;
  Orientation, RawX, RawY: Integer;
  Codec: TWebPCodec; Pixels: TBytes; Color: TFPColor; MediaType: string; Bitmap: Boolean;
begin
  Result := False;
  MediaType := ThumbnailMediaType(MimeType);
  Bitmap := (MediaType = 'image/bmp') or (MediaType = 'image/x-ms-bmp');
  if not SupportsAttachmentThumbnail(MediaType) then Exit;
  Orientation := 1;
  Input := nil;
  Source := nil;
  Preview := nil;
  Reader := nil;
  Writer := nil;
  Codec := Default(TWebPCodec);
  if PreferWebP or (MediaType = 'image/webp') then Codec := LoadWebP;
  try
    try
      Input := TFileStream.Create(Path, fmOpenRead or fmShareDenyWrite);
      if (Input.Size = 0) or (Input.Size > MaxInputBytes) then Exit;
      {$IF DEFINED(LINUX) OR DEFINED(DARWIN)}
      if MediaType = 'image/gif' then
      begin
        if not ReadGif(Path, Size, Source) then Exit;
      end
      else if IsTIFF(MediaType) then
      begin
        if not ReadTIFF(Path, Size, Pixels) then Exit;
      end
      else
      {$ENDIF}
      if MediaType = 'image/webp' then
      begin
        if not ReadWebP(Codec, Input, Size, Pixels) then Exit;
      end
      else if Bitmap then
      begin
        if not ReadBMP(Input, Size, Pixels) then Exit;
      end
      else if IsIcon(MediaType) then
      begin
        if not ReadIcon(Input, Size, Source, Pixels) then Exit;
      end
      else if IsSGI(MediaType) then
      begin
        if not ReadSGI(Input,Size,Pixels) then Exit;
      end
      else if IsSunRaster(MediaType) then
      begin
        if not ReadSunRaster(Input, Size, Pixels) then Exit;
      end
      else if IsFarbfeld(MediaType) then
      begin
        if not ReadFarbfeld(Input, Size, Source) then Exit;
      end
      else if IsXBM(MediaType) then
      begin
        if not ReadXBM(Input, Size, Pixels) then Exit;
      end
      else if IsWBMP(MediaType) then
      begin
        if not ReadWBMP(Input, Size, Pixels) then Exit;
      end
      else if IsPAM(MediaType) then
      begin
        if not ReadPAM(Input, Size, Pixels) then Exit;
      end
      else if IsPCX(MediaType) then
      begin
        if not ReadPCX(Input, Size, Pixels) then Exit;
      end
      else if IsQOI(MediaType) then
      begin
        if not ReadQOI(Input, Size, Pixels) then Exit;
      end
      else if IsTarga(MediaType) then
      begin
        if not ReadTarga(Input, Size, Pixels) then Exit;
      end
      else if IsPFM(MediaType) then
      begin
        if not ReadPFM(Input, Size, Source) then Exit;
      end
      else if IsNetpbm(MediaType) then
      begin
        Source := TBoundedPNMImage.Create(0, 0);
        Size := LoadNetpbm(Input, Source);
        if not ValidSize(Size) then Exit;
      end
      else
      begin
        if MediaType = 'image/png' then
        begin
          Size := PNGSize(Input);
          Reader := TFPReaderPNG.Create;
        end
        else
        begin
          Size := TFPReaderJPEG.ImageSize(Input);
          Reader := TFPReaderJPEG.Create;
        end;
        if not ValidSize(Size) then Exit;
        Input.Position := 0;
        Source := TFPMemoryImage.Create(0, 0);
        Source.LoadFromStream(Input, Reader);
        {$if declared(TExifOrientation)}
        // The FCL size probe reports the stored dimensions.
        if (Reader is TFPReaderJPEG) and (Source.Width = Size.Y) and (Source.Height = Size.X) then
          Size := Point(Source.Width, Source.Height);
        {$endif}
        if (Source.Width <> Size.X) or (Source.Height <> Size.Y) then Exit;
        {$if not declared(TExifOrientation)}
        if Reader is TFPReaderJPEG then
        begin
          Orientation := JPEGOrientation(Input);
          if Orientation >= 5 then Size := Point(Source.Height, Source.Width);
        end;
        {$endif}
      end;
      W := Size.X;
      H := Size.Y;
      if Max(W, H) > Edge then
        if W >= H then
        begin H := Max(1, Int64(H) * Edge div W); W := Edge; end
        else
        begin W := Max(1, Int64(W) * Edge div H); H := Edge; end;
      Preview := TFPMemoryImage.Create(W, H);
      for Y := 0 to H - 1 do
        for X := 0 to W - 1 do
        begin
          SX := X * Int64(Size.X) div W;
          SY := Y * Int64(Size.Y) div H;
          if Source <> nil then
          begin
            RawX := SX;
            RawY := SY;
            if Orientation >= 5 then
            begin
              RawX := SY;
              RawY := SX;
            end;
            if Orientation in [2, 3, 7, 8] then RawX := Source.Width - 1 - RawX;
            if Orientation in [3, 4, 6, 7] then RawY := Source.Height - 1 - RawY;
            Color := Source.Colors[RawX, RawY];
          end
          else
          begin
            Offset := (SY * Size.X + SX) * 4;
            Color.Red := Pixels[Offset] * 257;
            Color.Green := Pixels[Offset + 1] * 257;
            Color.Blue := Pixels[Offset + 2] * 257;
            Color.Alpha := Pixels[Offset + 3] * 257;
          end;
          Preview.Colors[X, Y] := Color;
        end;
      if PreferWebP and WriteWebP(Codec, Preview, Output) then OutputType := 'image/webp'
      else
      begin
        OutputType := 'image/png';
        Writer := TFPWriterPNG.Create;
        Writer.UseAlpha := True;
        Preview.SaveToStream(Output, Writer);
      end;
    except
      Exit;
    end;
    Size := Point(W, H);
    Output.Position := 0;
    Result := True;
  finally
    Writer.Free;
    Reader.Free;
    Preview.Free;
    Source.Free;
    Input.Free;
    if Codec.Lib <> NilHandle then UnloadLibrary(Codec.Lib);
  end;
end;

var ActivePdfThumbnails: LongInt;

function RenderPdfThumbnail(Output:TStream; const Path:string; out Size:TPoint; out OutputType:string):Boolean;
var Dir, Source, Preview, Executable:string; Input, CopyStream:TFileStream;
  Child:TProcess; Started:QWord;
begin
  Result:=False;
  if not FileExists(Path) then Exit;
  Executable:=FileSearch('pdftoppm',GetEnvironmentVariable('PATH'),False);
  {$IFDEF DARWIN}
  if Executable='' then Executable:='/usr/bin/sips';
  {$ENDIF}
  if Executable='' then Exit;
  if InterlockedIncrement(ActivePdfThumbnails)>2 then
  begin
    InterlockedDecrement(ActivePdfThumbnails);
    Exit;
  end;
  try
    try
      Dir:=NewTempDir;
      Source:=IncludeTrailingPathDelimiter(Dir)+'source.pdf';
      Preview:=IncludeTrailingPathDelimiter(Dir)+'preview';
      try
        Input:=TFileStream.Create(Path,fmOpenRead or fmShareDenyWrite);
        try
          if (Input.Size=0) or (Input.Size>16*1024*1024) then Exit;
          CopyStream:=TFileStream.Create(Source,fmCreate);
          try CopyStream.CopyFrom(Input,Input.Size); finally CopyStream.Free; end;
        finally Input.Free; end;
        Child:=TProcess.Create(nil);
        try
          Child.Executable:=Executable;
          {$IFDEF DARWIN}
          if Executable='/usr/bin/sips' then
            Child.Parameters.AddStrings(['-s','format','png','-Z','512',Source,'--out',Preview+'.png'])
          else
          {$ENDIF}
            Child.Parameters.AddStrings(['-q','-f','1','-l','1','-singlefile','-scale-to','512','-png',Source,Preview]);
          Started:=GetTickCount64;
          Child.Execute;
          while Child.Running and (GetTickCount64-Started<10000) do Sleep(10);
          if Child.Running then begin Child.Terminate(1); Child.WaitOnExit; Exit; end;
          if (Child.ExitStatus<>0) or not FileExists(Preview+'.png') then Exit;
          Result:=RenderAttachmentThumbnail(Output,Preview+'.png','image/png',True,Size,OutputType);
        finally Child.Free; end;
      finally
        DeleteFile(Preview+'.png');
        DeleteFile(Source);
        RemoveDir(Dir);
      end;
    except
      on E: Exception do Result:=False;
    end;
  finally
    InterlockedDecrement(ActivePdfThumbnails);
  end;
end;

function SendAttachmentThumbnail(Request: TRequest; Response: TResponse; const Path, MimeType: string): Boolean;
var Output: TMemoryStream; Size: TPoint; OutputType, Tag: string; Bytes: RawByteString;
begin
  Output := TMemoryStream.Create;
  try
    if ThumbnailMediaType(MimeType)='application/pdf' then
    begin
      if not RenderPdfThumbnail(Output,Path,Size,OutputType) then Exit(False);
    end
    else if MatchStr(ThumbnailMediaType(MimeType), ['image/vnd.dxf','application/msword','application/vnd.ms-excel','application/vnd.ms-powerpoint']) then
    begin
      try
        if ThumbnailMediaType(MimeType)='application/msword' then
        begin
          if not RenderWordThumbnail(Output,Path) then Exit(False);
        end
        else if ThumbnailMediaType(MimeType)='application/vnd.ms-excel' then
        begin
          if not RenderExcelThumbnail(Output,Path) then Exit(False);
        end
        else if ThumbnailMediaType(MimeType)='application/vnd.ms-powerpoint' then
        begin
          if not RenderPowerPointThumbnail(Output,Path) then Exit(False);
        end
        else if not RenderDxfThumbnail(Output,Path) then Exit(False);
      except
        on E: Exception do Exit(False);
      end;
      OutputType:='image/png';
    end
    else if not RenderAttachmentThumbnail(Output, Path, MimeType, True, Size, OutputType) then Exit(False);
    Output.Position := 0;
    Response.ContentType := OutputType;
    Response.Code := 200;
    SetString(Bytes, PAnsiChar(Output.Memory), Output.Size);
    Tag := '"' + Sha256Hex(Bytes) + '"';
    PrivateFileHeaders(Response,True);
    Response.SetCustomHeader('ETag', Tag);
    Response.SetCustomHeader('X-Content-Type-Options', 'nosniff');
    Response.SetCustomHeader('Content-Security-Policy', 'default-src ''none''; sandbox');
    if AttachmentTagMatches(Request.IfNoneMatch, Tag) then
    begin
      Response.Code := 304;
      Response.SendContent;
      Exit(True);
    end;
    Response.FreeContentStream := True;
    Response.ContentStream := Output;
    Output := nil;
    Response.SendContent;
    Result := True;
  finally
    Output.Free;
  end;
end;

end.
