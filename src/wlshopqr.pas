unit wlshopqr;
{$mode objfpc}{$H+}
interface
function ShopReference(Year,Number:Int64; const Kind:string):string;
function TransferQR(const Payload:string):string;

function PaymentQR(const Payload:string):string;
implementation
uses SysUtils,Classes,fpqrcodegen,fpimage,fpwritepng,base64;

function ShopReference(Year,Number:Int64; const Kind:string):string;
const Weights:array[0..2] of Integer=(7,3,1);
var Base:string; I,Sum,D:Integer;
  function Mod97(const Text:string):Integer;
  var C:Char;
  begin
    Result:=0;
    for C in Text do Result:=(Result*10+Ord(C)-48) mod 97;
  end;
begin
  Result:='';
  if (Kind='none') or (Number<1) then Exit;
  Base:=Format('%.4d%.5d',[Year,Number]);
  Sum:=0;
  if Kind='be' then
  begin
    if Length(Base)>10 then Exit;
    while Length(Base)<10 do Base:='0'+Base;
    D:=Mod97(Base);
    if D=0 then D:=97;
    Exit('+++'+Copy(Base,1,3)+'/'+Copy(Base,4,4)+'/'+Copy(Base,8,3)+Format('%.2d+++',[D]));
  end;
  if Kind='se' then Base:=Base+IntToStr((Length(Base)+2) mod 10);
  if Length(Base)>19 then Exit;
  for I:=Length(Base) downto 1 do
  begin
    D:=Ord(Base[I])-48;
    if (Kind='no') or (Kind='se') then
    begin
      if not Odd(Length(Base)-I) then D:=D*2;
      if D>9 then Dec(D,9);
    end
    else D:=D*Weights[(Length(Base)-I) mod 3];
    Inc(Sum,D);
  end;
  Result:=Base+IntToStr((10-Sum mod 10) mod 10);
  if Kind='rf' then Result:=Format('RF%.2d',[98-Mod97(Result+'271500')])+Result;
end;

function TransferQR(const Payload:string):string;
begin
  if Length(Payload)>331 then Exit('');
  Result:=PaymentQR(Payload);
end;

function PaymentQR(const Payload:string):string;
const Scale=4; Margin=4;
var Buf,Code:TBytes; Size,X,Y,N:Integer; Image:TFPMemoryImage;
    Writer:TFPWriterPNG; Stream:TMemoryStream; Raw:RawByteString;
begin
  Result:='';
  if (Payload='') or (Length(Payload)>2331) then Exit;
  SetLength(Buf,QRBUFFER_LEN_MAX);
  SetLength(Code,QRBUFFER_LEN_MAX);
  Move(Payload[1],Buf[0],Length(Payload));
  if not QREncodeBinary(Buf,Length(Payload),Code,EccMEDIUM,1,40,mpAuto,False) then Exit;
  N:=QRGetSize(Code);
  Size:=(N+2*Margin)*Scale;
  Image:=TFPMemoryImage.Create(Size,Size);
  Writer:=nil; Stream:=nil;
  try
    Writer:=TFPWriterPNG.Create;
    Writer.GrayScale:=True;
    Writer.WordSized:=False;
    Stream:=TMemoryStream.Create;
    for Y:=0 to Size-1 do
      for X:=0 to Size-1 do
        if (X>=Margin*Scale) and (Y>=Margin*Scale) and (X<(N+Margin)*Scale) and (Y<(N+Margin)*Scale)
          and QRGetModule(Code,X div Scale-Margin,Y div Scale-Margin) then Image.Colors[X,Y]:=colBlack
        else Image.Colors[X,Y]:=colWhite;
    Image.SaveToStream(Stream,Writer);
    SetString(Raw,PAnsiChar(Stream.Memory),Stream.Size);
    Result:='data:image/png;base64,'+EncodeStringBase64(Raw);
  finally Stream.Free; Writer.Free; Image.Free; end;
end;
end.
