unit wlwordthumb;
{$mode objfpc}{$H+}

interface

uses Classes;

function RenderWordThumbnail(Output:TStream; const Path:string):Boolean;

function RenderOfficeTextThumbnail(Output:TStream; const Text:UnicodeString):Boolean;

implementation

uses SysUtils, StrUtils, Math, FPImage, FPWritePNG, wlcompound;

{$I fonts/office-misc-fixed.inc}

function WordText(Compound:TThumbnailCompound):UnicodeString;
var Doc, Table, Pieces:TBytes; Flags:Word; TableName:UnicodeString;
  Longs, Pairs, Posn, Count, Index, Limit, FromChar, ToChar, Previous, Width, J:Integer;
  Start, Size, Offset, Last:QWord; Fc:Cardinal;
  Compressed:RawByteString; Chunk:UnicodeString;

  procedure Require(Valid:Boolean);
  begin
    if not Valid then raise EReadError.Create('Unsupported or damaged legacy Word document');
  end;

begin
  Result:='';
  Doc:=Compound.ReadStream('WordDocument');
  Require((Length(Doc)>=34) and (CompoundUInt16(Doc,0)=$A5EC) and (CompoundUInt16(Doc,2)>=$C1));
  Flags:=CompoundUInt16(Doc,10);
  Require((Flags and $8100)=0);
  if Flags and $0200<>0 then TableName:='1Table' else TableName:='0Table';
  Table:=Compound.ReadStream(TableName);
  Longs:=34+CompoundUInt16(Doc,32)*2;
  Require((Longs+18<=Length(Doc)) and (CompoundUInt16(Doc,Longs)>=4));
  Pairs:=Longs+2+CompoundUInt16(Doc,Longs)*4;
  Require((Pairs+274<=Length(Doc)) and (CompoundUInt16(Doc,Pairs)>=34));
  Start:=CompoundUInt32(Doc,Pairs+266); Size:=CompoundUInt32(Doc,Pairs+270);
  Require((Size>0) and (Start+Size<=QWord(Length(Table))));
  Pieces:=Copy(Table,Integer(Start),Integer(Size));
  Posn:=0;
  while (Posn+3<=Length(Pieces)) and (Pieces[Posn]=1) do
    Inc(Posn,3+CompoundUInt16(Pieces,Posn+1));
  Require((Posn+5<=Length(Pieces)) and (Pieces[Posn]=2));
  Size:=CompoundUInt32(Pieces,Posn+1);
  Inc(Posn,5);
  Require((Size>=16) and ((Size-4) mod 12=0) and (Size<=QWord(Length(Pieces)-Posn)));
  Pieces:=Copy(Pieces,Posn,Integer(Size));
  Count:=(Integer(Size)-4) div 12;
  Limit:=Integer(Min(Cardinal(2400),CompoundUInt32(Doc,Longs+14)));
  Previous:=0;
  for Index:=0 to Count-1 do
  begin
    FromChar:=Integer(CompoundUInt32(Pieces,Index*4));
    ToChar:=Integer(CompoundUInt32(Pieces,(Index+1)*4));
    Require((FromChar=Previous) and (ToChar>FromChar));
    if FromChar>=Limit then Break;
    Previous:=ToChar; ToChar:=Min(ToChar,Limit);
    Fc:=CompoundUInt32(Pieces,(Count+1)*4+Index*8+2);
    Offset:=Fc and $3FFFFFFF;
    Width:=2;
    if Fc and $40000000<>0 then
    begin
      Require(not Odd(Offset));
      Offset:=Offset div 2; Width:=1;
    end;
    Last:=Offset+QWord(ToChar-FromChar)*QWord(Width);
    Require(Last<=QWord(Length(Doc)));
    if Width=1 then
    begin
      SetString(Compressed,PAnsiChar(@Doc[Integer(Offset)]),ToChar-FromChar);
      SetCodePage(Compressed,1252,False);
      Chunk:=UnicodeString(Compressed);
    end
    else
    begin
      SetLength(Chunk,ToChar-FromChar);
      for J:=1 to Length(Chunk) do Chunk[J]:=WideChar(CompoundUInt16(Doc,Integer(Offset)+(J-1)*2));
    end;
    Result:=Result+Chunk;
  end;
end;

function RenderOfficeTextThumbnail(Output:TStream; const Text:UnicodeString):Boolean;
const Edge=512;
var Image:TFPMemoryImage;
  Writer:TFPWriterPNG; Line:UnicodeString;
  Character:WideChar; FieldCode:Boolean;
  Ink:TFPColor; Row,Column,X,Y,Code:Integer;

  procedure DrawLine;
  var I, DX, DY: Integer;
  begin
    Line:=Trim(Line);
    if Line='' then Exit;
    for I:=1 to Length(Line) do
    begin
      Code:=Ord(Line[I]);
      if (Code<32) or (Code>126) then Code:=Ord('?');
      Column:=24+(I-1)*7;
      for DY:=0 to 12 do
        for DX:=0 to 5 do
          if (OfficeGlyphs[Code,DY] and (1 shl DX))<>0 then
            Image.Colors[Column+DX,31+Row*21+DY]:=Ink;
    end;
    Inc(Row);
    Line:='';
  end;

begin
  Result:=False;
  if Text='' then Exit;
  Image:=TFPMemoryImage.Create(Edge,Edge);
  Writer:=TFPWriterPNG.Create;
  try
    Ink:=FPColor($2222,$3131,$3f3f,$ffff);
    for Y:=0 to Edge-1 do for X:=0 to Edge-1 do Image.Colors[X,Y]:=colWhite;
    Row:=0; Line:=''; FieldCode:=False;
    for Character in Text do
    begin
      case Character of
        #19: FieldCode:=True;
        #20,#21: FieldCode:=False;
        #10,#11,#12,#13: if not FieldCode then DrawLine;
        #9: if not FieldCode then Line:=Line+' ';
        else if not FieldCode and (Character>=#32) then Line:=Line+Character;
      end;
      if Length(Line)=64 then DrawLine;
      if Row=20 then Break;
    end;
    if Row<20 then DrawLine;
    if Row=0 then Exit;
    Image.SaveToStream(Output,Writer);
    Result:=True;
  finally Writer.Free; Image.Free; end;
end;

function RenderWordThumbnail(Output:TStream; const Path:string):Boolean;
var Input:TFileStream; Compound:TThumbnailCompound; Text:UnicodeString;
begin
  Input:=TFileStream.Create(Path,fmOpenRead or fmShareDenyWrite);
  try
    Compound:=TThumbnailCompound.Create(Input);
    try Text:=WordText(Compound); finally Compound.Free; end;
  finally Input.Free; end;
  Result:=RenderOfficeTextThumbnail(Output,Text);
end;


end.
