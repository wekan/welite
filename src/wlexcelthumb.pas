unit wlexcelthumb;
{$mode objfpc}{$H+}

interface

uses Classes;

function RenderExcelThumbnail(Output:TStream; const Path:string):Boolean;

implementation

uses SysUtils, Math, FPImage, FPWritePNG, wlcompound;

{$I fonts/office-misc-fixed.inc}

const PreviewRows=13; PreviewCols=6;
type
  TCell = record Text:UnicodeString; Shared:Integer; end;
  TGrid = array[0..PreviewRows-1,0..PreviewCols-1] of TCell;
  TChunks = array of TBytes;
  TStringsReader = record
    Chunks:TChunks;
    Chunk, Position:Integer;
  end;

procedure Require(Valid:Boolean);
begin
  if not Valid then raise EReadError.Create('Unsupported or damaged legacy Excel workbook');
end;

procedure Advance(var S:TStringsReader);
begin
  Inc(S.Chunk); S.Position:=0;
  Require(S.Chunk<Length(S.Chunks));
  Require(Length(S.Chunks[S.Chunk])>0);
end;

function ReadNumber(var S:TStringsReader; Count:Integer):Cardinal;
var I:Integer;
begin
  Result:=0;
  for I:=0 to Count-1 do
  begin
    if S.Position=Length(S.Chunks[S.Chunk]) then Advance(S);
    Result:=Result or (Cardinal(S.Chunks[S.Chunk][S.Position]) shl (I*8));
    Inc(S.Position);
  end;
end;

function ReadString(var S:TStringsReader; Wanted:Boolean):UnicodeString;
var Remaining, Flags, Runs, Phonetics:Cardinal;
  Width, N, I:Integer; Skip:QWord; Value:Word;
begin
  Result:='';
  Remaining:=ReadNumber(S,2); Flags:=ReadNumber(S,1);
  Width:=1+Integer(Flags and 1); Runs:=0; Phonetics:=0;
  if Flags and 8<>0 then Runs:=ReadNumber(S,2);
  if Flags and 4<>0 then Phonetics:=ReadNumber(S,4);
  while Remaining>0 do
  begin
    if S.Position=Length(S.Chunks[S.Chunk]) then
    begin
      Advance(S);
      Width:=1+Integer(S.Chunks[S.Chunk][0] and 1);
      Inc(S.Position);
    end;
    N:=Min(Integer(Remaining),(Length(S.Chunks[S.Chunk])-S.Position) div Width);
    Require(N>0);
    if Wanted then
      for I:=0 to Min(N,100-Length(Result))-1 do
      begin
        Value:=S.Chunks[S.Chunk][S.Position+I*Width];
        if Width=2 then Value:=CompoundUInt16(S.Chunks[S.Chunk],S.Position+I*Width);
        Result:=Result+WideChar(Value);
      end;
    Inc(S.Position,N*Width); Dec(Remaining,N);
  end;
  Skip:=QWord(Runs)*4+Phonetics;
  while Skip>0 do
  begin
    if S.Position=Length(S.Chunks[S.Chunk]) then Advance(S);
    N:=Integer(Min(Skip,QWord(Length(S.Chunks[S.Chunk])-S.Position)));
    Inc(S.Position,N); Dec(Skip,N);
  end;
end;

function FormatNumber(Bits:QWord):UnicodeString;
var N:Double; Decimal:TFormatSettings;
begin
  Move(Bits,N,SizeOf(N));
  Decimal:=DefaultFormatSettings; Decimal.DecimalSeparator:='.';
  Result:=UnicodeString(FloatToStr(N,Decimal));
end;

function RKText(Bits:Cardinal):UnicodeString;
var N:Double; Encoded:QWord; Decimal:TFormatSettings;
begin
  if Bits and 2<>0 then N:=(LongInt(Bits and $FFFFFFFC) div 4)
  else
  begin
    Encoded:=QWord(Bits and $FFFFFFFC) shl 32;
    Move(Encoded,N,SizeOf(N));
  end;
  if Bits and 1<>0 then N:=N/100;
  Decimal:=DefaultFormatSettings; Decimal.DecimalSeparator:='.';
  Result:=UnicodeString(FloatToStr(N,Decimal));
end;

function ReadGrid(Compound:TThumbnailCompound):TGrid;
var Book, Body:TBytes; Reader, LabelReader:TStringsReader;
  WorkbookOffset, Cursor, RecordCount, Size, Row, Col, J, Last, Shared:Integer;
  Kind:Word; InStrings, Ended:Boolean;
  Wanted:array of Boolean; Resolved:array of UnicodeString;

  function IsBOF(Offset:Integer; Subtype:Word):Boolean;
  begin
    Result:=(Offset>=0) and (Offset<=Length(Book)-8) and
      (CompoundUInt16(Book,Offset)=$0809) and (CompoundUInt16(Book,Offset+2)>=4) and
      (CompoundUInt16(Book,Offset+4)=$600) and (CompoundUInt16(Book,Offset+6)=Subtype);
  end;

  procedure NextRecord;
  begin
    Inc(RecordCount);
    Require((RecordCount<=250000) and (Cursor<=Length(Book)-4));
    Kind:=CompoundUInt16(Book,Cursor);
    Size:=CompoundUInt16(Book,Cursor+2);
    Inc(Cursor,4);
    Require(Size<=Length(Book)-Cursor);
    Body:=Copy(Book,Cursor,Size);
    Inc(Cursor,Size);
    Require(Kind<>$002F);
    Ended:=Kind=$000A;
  end;

begin
  Result:=Default(TGrid);
  try Book:=Compound.ReadStream('Workbook');
  except on E:EReadError do Book:=Compound.ReadStream('Book'); end;
  Require(IsBOF(0,5));
  Cursor:=0; RecordCount:=0; WorkbookOffset:=0; InStrings:=False; Ended:=False;
  while not Ended do
  begin
    NextRecord;
    if Kind=$0085 then
    begin
      Require(Size>=6);
      if (WorkbookOffset=0) and (Body[5]=0) then WorkbookOffset:=Integer(CompoundUInt32(Body,0));
    end;
    if Kind=$00FC then Require(Length(Reader.Chunks)=0);
    InStrings:=(Kind=$00FC) or (InStrings and (Kind=$003C));
    if InStrings then
    begin
      SetLength(Reader.Chunks,Length(Reader.Chunks)+1);
      Reader.Chunks[High(Reader.Chunks)]:=Body;
    end;
  end;
  Require((WorkbookOffset>0) and IsBOF(WorkbookOffset,$10));
  Cursor:=WorkbookOffset; RecordCount:=0; Ended:=False; Last:=0;
  while not Ended do
  begin
    NextRecord;
    case Kind of
      $00FD,$0203,$027E,$00BD,$0205,$0006,$0204:;
      else Continue;
    end;
    Require(Size>=6);
    Row:=CompoundUInt16(Body,0); Col:=CompoundUInt16(Body,2);
    if (Row>=PreviewRows) or (Col>=PreviewCols) then Continue;
    case Kind of
      $00FD:
        begin
          Require((Size>=10) and (CompoundUInt32(Body,6)<100000));
          Shared:=Integer(CompoundUInt32(Body,6))+1;
          Result[Row,Col].Shared:=Shared;
          Last:=Max(Last,Shared);
        end;
      $0203,$0006:
        begin
          Require(Size>=14);
          if (Kind=$0203) or (CompoundUInt16(Body,12)<>$FFFF) then
            Result[Row,Col].Text:=FormatNumber(QWord(CompoundUInt32(Body,6)) or
              (QWord(CompoundUInt32(Body,10)) shl 32));
        end;
      $027E:
        begin Require(Size>=10); Result[Row,Col].Text:=RKText(CompoundUInt32(Body,6)); end;
      $00BD:
        begin
          Require((Size>=12) and ((Size-6) mod 6=0));
          J:=4;
          while (J<Size-2) and (Col<PreviewCols) do
          begin
            Result[Row,Col].Text:=RKText(CompoundUInt32(Body,J+2));
            Inc(J,6); Inc(Col);
          end;
        end;
      $0205:
        begin
          Require(Size>=8);
          if Body[7]=0 then
            if Body[6]=0 then Result[Row,Col].Text:='FALSE' else Result[Row,Col].Text:='TRUE';
        end;
      $0204:
        begin
          SetLength(LabelReader.Chunks,1); LabelReader.Chunks[0]:=Body;
          LabelReader.Chunk:=0; LabelReader.Position:=6;
          Result[Row,Col].Text:=ReadString(LabelReader,True);
        end;
    end;
  end;
  if Last=0 then Exit;
  Require((Length(Reader.Chunks)>0) and (Length(Reader.Chunks[0])>=8) and
    (Cardinal(Last)<=CompoundUInt32(Reader.Chunks[0],4)));
  SetLength(Wanted,Last+1); SetLength(Resolved,Last+1);
  for Row:=0 to PreviewRows-1 do
    for Col:=0 to PreviewCols-1 do
      if Result[Row,Col].Shared>0 then Wanted[Result[Row,Col].Shared]:=True;
  Reader.Chunk:=0; Reader.Position:=8;
  for J:=1 to Last do Resolved[J]:=ReadString(Reader,Wanted[J]);
  for Row:=0 to PreviewRows-1 do
    for Col:=0 to PreviewCols-1 do
      if Result[Row,Col].Shared>0 then Result[Row,Col].Text:=Resolved[Result[Row,Col].Shared];
end;

function RenderExcelThumbnail(Output:TStream; const Path:string):Boolean;
const Width=512; Height=320; Left=16; Top=20; CellWidth=80; CellHeight=21;
var Input:TFileStream; Compound:TThumbnailCompound; Grid:TGrid;
  Image:TFPMemoryImage; Writer:TFPWriterPNG; Ink, Line:TFPColor;
  Row,Col,X,Y,I,DX,DY,Code,Right,Bottom:Integer; Found:Boolean;
begin
  Result:=False;
  Input:=TFileStream.Create(Path,fmOpenRead or fmShareDenyWrite);
  try
    Compound:=TThumbnailCompound.Create(Input);
    try Grid:=ReadGrid(Compound); finally Compound.Free; end;
  finally Input.Free; end;
  Image:=TFPMemoryImage.Create(Width,Height);
  Writer:=TFPWriterPNG.Create;
  try
    Ink:=FPColor($2222,$3131,$3f3f,$ffff);
    Line:=FPColor($dcdc,$e2e2,$e8e8,$ffff);
    for Y:=0 to Height-1 do for X:=0 to Width-1 do Image.Colors[X,Y]:=colWhite;
    Right:=Left+PreviewCols*CellWidth; Bottom:=Top+PreviewRows*CellHeight;
    for Row:=0 to PreviewRows do
      for X:=Left to Right do Image.Colors[X,Top+Row*CellHeight]:=Line;
    for Col:=0 to PreviewCols do
      for Y:=Top to Bottom do Image.Colors[Left+Col*CellWidth,Y]:=Line;
    Found:=False;
    for Row:=0 to PreviewRows-1 do
      for Col:=0 to PreviewCols-1 do
        for I:=1 to Min(10,Length(Grid[Row,Col].Text)) do
        begin
          Found:=True;
          Code:=Ord(Grid[Row,Col].Text[I]);
          if (Code<32) or (Code>126) then Code:=Ord('?');
          X:=Left+Col*CellWidth+4+(I-1)*7;
          Y:=Top+Row*CellHeight+4;
          for DY:=0 to 12 do
            for DX:=0 to 5 do
              if OfficeGlyphs[Code,DY] and (1 shl DX)<>0 then Image.Colors[X+DX,Y+DY]:=Ink;
        end;
    if not Found then Exit;
    Image.SaveToStream(Output,Writer);
    Result:=True;
  finally Writer.Free; Image.Free; end;
end;

end.
