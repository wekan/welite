unit wlshopqr;
{$mode objfpc}{$H+}
interface
function ShopURIComponent(const Value:string):string;
function ValidShopWallet(const Kind,Address:string):Boolean;
function WalletURI(const Kind,Address,Currency,Amount,Issuer,Id:string):string;
function DanishLine(const Creditor,Reference:string; Number:Int64):string;
function MNBPayload(const IBAN,BIC,Holder,Amount,Due,Id:string):string;
function IPSAccount(const Raw:string):string;
function IPSPayload(const Account,Holder,Amount,Id,Reference:string):string;
function Platba(const IBAN,BIC,Amount,Id,Reference:string):string;
function ZBP(const Account,Holder,NIP,Amount,Id:string):string;
function VietQR(const Bank,Account,Amount,Id:string):string;
function FPS(const Proxy,Holder,Amount,Id:string):string;
function PromptPay(const Target,Amount:string):string;
function PayNow(const Proxy,Holder,Amount,Id:string):string;
function SwissCheckDigit(const Body:string):Integer;
function SwissReference(const Id:string):string;
function ShopReference(Year,Number:Int64; const Kind:string):string;
function TransferQR(const Payload:string):string;

function PaymentQR(const Payload:string):string;
function PixPayload(const Key,Holder,City,Amount,Id:string):string;
function FinnishCode(const IBAN,Amount,Reference,Kind:string):string;
function FinnishImage(const Digits:string):string;
implementation
uses UnicodeData,Math,SysUtils,Classes,fpqrcodegen,fpimage,fpwritepng,base64;

function ShopURIComponent(const Value:string):string;
var Ch:Char;
begin
  Result:='';
  for Ch in Value do
    if Ch in ['a'..'z','A'..'Z','0'..'9','-','_','.','!','~','*',#39,'(',')'] then Result:=Result+Ch
    else Result:=Result+'%'+IntToHex(Ord(Ch),2);
end;

function ValidShopWallet(const Kind,Address:string):Boolean;
var I,N,Prefix:Integer;
begin
  Result:=False;
  N:=Length(Address);
  if N=0 then Exit;
  if Kind='ethereum' then
  begin
    if (N<>42) or (Copy(Address,1,2)<>'0x') then Exit;
    for I:=3 to N do if not (Address[I] in ['0'..'9','a'..'f','A'..'F']) then Exit;
  end
  else
  begin
    Prefix:=0;
    if Kind='bitcoin' then
    begin
      if Copy(Address,1,3)='bc1' then Prefix:=3
      else if (N<26) or (N>35) or not (Address[1] in ['1','3']) then Exit;
    end
    else if Kind='litecoin' then
    begin
      if Copy(Address,1,4)='ltc1' then Prefix:=4
      else if (N<27) or (N>34) or not (Address[1] in ['L','M','3']) then Exit;
    end
    else Exit;
    if Prefix>0 then
    begin
      if (N-Prefix<11) or (N-Prefix>87) then Exit;
      for I:=Prefix+1 to N do
        if not (Address[I] in ['a','c'..'h','j'..'n','p'..'z','0','2'..'9']) then Exit;
    end
    else
      for I:=2 to N do
        if not (Address[I] in ['a'..'k','m'..'z','A'..'H','J'..'N','P'..'Z','1'..'9']) then Exit;
  end;
  Result:=True;
end;

function WalletURI(const Kind,Address,Currency,Amount,Issuer,Id:string):string;
var Sep,Wei:string;
begin
  Result:='';
  if not ValidShopWallet(Kind,Address) then Exit;
  Result:=Kind+':'+Address;
  if Kind='ethereum' then
  begin
    if Currency='ETH' then
    begin
      // Convert eight decimal places to wei without overflowing Int64.
      Wei:=StringReplace(Amount,'.','',[])+'0000000000';
      while (Length(Wei)>1) and (Wei[1]='0') do Delete(Wei,1,1);
      Result:=Result+'?value='+Wei;
    end;
    Exit;
  end;
  Sep:='?';
  if ((Kind='bitcoin') and (Currency='BTC')) or ((Kind='litecoin') and (Currency='LTC')) then
  begin Result:=Result+Sep+'amount='+Amount; Sep:='&'; end;
  if (Kind='bitcoin') and (Issuer<>'') then
  begin Result:=Result+Sep+'label='+ShopURIComponent(Issuer); Sep:='&'; end;
  if Id<>'' then Result:=Result+Sep+'message='+ShopURIComponent(Id);
end;


function AsciiText(const S:string; Limit:Integer):string;
var Wide:UnicodeString; K:Integer;
begin
  Result:='';
  Wide:=NormalizeNFD(UTF8Decode(S));
  for K:=1 to Length(Wide) do
    if Ord(Wide[K]) in [32..126] then
    begin
      Result:=Result+Char(Ord(Wide[K]));
      if Length(Result)=Limit then Break;
    end;
end;
function Field(const Tag,Value:string):string;
begin
  Result:=Tag+Format('%.2d',[Length(Value)])+Value;
end;

function EMVCRC(const Body:string):string;
var I,J:Integer; CRC:Cardinal;
begin
  CRC:=$FFFF;
  for I:=1 to Length(Body) do
  begin
    CRC:=CRC xor (Ord(Body[I]) shl 8);
    for J:=1 to 8 do
      if (CRC and $8000)<>0 then CRC:=((CRC shl 1) xor $1021) and $FFFF
      else CRC:=(CRC shl 1) and $FFFF;
  end;
  Result:=Body+IntToHex(CRC,4);
end;

// The caller checks the IBAN checksum and BIC before building these payloads.
function Platba(const IBAN,BIC,Amount,Id,Reference:string):string;
var Ch:Char;
begin
  Result:='SPD*1.0*ACC:'+IBAN;
  if BIC<>'' then Result:=Result+'+'+BIC;
  Result:=Result+'*AM:'+Amount+'*CC:CZK';
  if Id<>'' then Result:=Result+'*MSG:'+StringReplace(AsciiText(Id,60),'*','%2A',[rfReplaceAll]);
  for Ch in Reference do if not (Ch in ['0'..'9']) then Exit;
  if Reference<>'' then Result:=Result+'*X-VS:'+Copy(Reference,Max(1,Length(Reference)-9),10);
end;

function ZBP(const Account,Holder,NIP,Amount,Id:string):string;
var NRB,Tax,Cents:string; Ch:Char;
  function Clean(const Value:string):string;
  begin
    Result:=StringReplace(StringReplace(Value,'|',' ',[rfReplaceAll]),#92,' ',[rfReplaceAll]);
  end;
begin
  Result:='';
  NRB:=Account;
  if Copy(NRB,1,2)='PL' then Delete(NRB,1,2);
  if (Length(NRB)<>26) or (Holder='') or (Amount='0.00') or (Length(Amount)>7) then Exit;
  Tax:=StringReplace(StringReplace(NIP,'-','',[rfReplaceAll]),' ','',[rfReplaceAll]);
  if not (Length(Tax) in [0,10]) then Exit;
  for Ch in NRB+Tax do if not (Ch in ['0'..'9']) then Exit;
  Cents:=StringReplace(Amount,'.','',[]);
  if Length(Cents)>6 then Exit;
  Result:=Tax+'|PL|'+NRB+'|'+StringOfChar('0',6-Length(Cents))+Cents+'|'+
    UTF8Encode(Copy(UTF8Decode(Clean(Holder)),1,20))+'|'+Copy(Clean(Id),1,32)+'|||';
end;

function MNBPayload(const IBAN,BIC,Holder,Amount,Due,Id:string):string;
var Cents:Int64;
begin
  Result:='';
  if (Length(Due)<>8) or (Length(IBAN)<>28) or (Copy(IBAN,1,2)<>'HU') or (BIC='') or
     (Holder='') or not TryStrToInt64(StringReplace(Amount,'.','',[]),Cents) or (Cents<50) then Exit;
  Result:='HCT'#10'001'#10'1'#10+BIC+#10+Holder+#10+IBAN+#10'HUF'+
    IntToStr(Cents div 100+Ord(Cents mod 100>=50))+#10+Due+'235959+1'#10#10+Id+StringOfChar(#10,7);
end;

function IPSAccount(const Raw:string):string;
var Parts:TStringArray; Ch:Char;
begin
  Result:=StringReplace(Raw,' ','',[rfReplaceAll]);
  if Pos('-',Result)>0 then
  begin
    Parts:=Result.Split(['-']);
    if (Length(Parts)<>3) or (Length(Parts[0])<>3) or not (Length(Parts[1]) in [1..13]) or (Length(Parts[2])<>2) then Exit('');
    Result:=Parts[0]+StringOfChar('0',13-Length(Parts[1]))+Parts[1]+Parts[2];
  end;
  if Length(Result)<>18 then Exit('');
  for Ch in Result do if not (Ch in ['0'..'9']) then Exit('');
end;

function IPSPayload(const Account,Holder,Amount,Id,Reference:string):string;
var NRB:string;
  function Clean(const Value:string):string;
  begin
    Result:=StringReplace(StringReplace(Value,'|',' ',[rfReplaceAll]),#92,' ',[rfReplaceAll]);
  end;
begin
  NRB:=IPSAccount(Account);
  if (NRB='') or (Holder='') or (Length(UTF8Decode(Holder))>70) then Exit('');
  Result:='K:PR|V:01|C:1|R:'+NRB+'|N:'+Clean(Holder)+'|I:RSD'+StringReplace(Amount,'.',',',[])+'|SF:289';
  if Id<>'' then Result:=Result+'|S:'+Copy(Clean(Id),1,35);
  if Reference<>'' then Result:=Result+'|RO:'+Copy(Reference,1,25);
end;

function VietQR(const Bank,Account,Amount,Id:string):string;
var Value,Body:string; Ch:Char;
begin
  Result:='';
  if Length(Bank)<>6 then Exit;
  for Ch in Bank do if not (Ch in ['0'..'9']) then Exit;
  Value:=StringReplace(Account,' ','',[rfReplaceAll]);
  if not (Length(Value) in [1..19]) then Exit;
  for Ch in Value do if not (Ch in ['0'..'9','A'..'Z','a'..'z']) then Exit;
  Value:='0010A000000727'+Field('01',Field('00',Bank)+Field('01',Value))+'0208QRIBFTTA';
  Body:='000201010212'+Field('38',Value)+'5303704'+Field('54',Amount)+'5802VN';
  if Id<>'' then Body:=Body+Field('62',Field('08',AsciiText(Id,25)));
  Result:=EMVCRC(Body+'6304');
end;

function FPS(const Proxy,Holder,Amount,Id:string):string;
var Value,Name,Body,Sub:string; AtPos,DotPos:Integer;
  function Digits(const S:string):Boolean;
  var Ch:Char;
  begin
    for Ch in S do if not (Ch in ['0'..'9']) then Exit(False);
    Result:=S<>'';
  end;
begin
  Result:='';
  if (Length(Proxy) in [7..9]) and Digits(Proxy) then Sub:=Field('02',Proxy)
  else if Pos('@',Proxy)>0 then
  begin
    AtPos:=Pos('@',Proxy);
    DotPos:=LastDelimiter('.',Proxy);
    if (Length(Proxy)>64) or (AsciiText(Proxy,64)<>Proxy) or (Pos(' ',Proxy)>0) or
      (AtPos<2) or (LastDelimiter('@',Proxy)<>AtPos) or (DotPos<=AtPos+1) or (DotPos=Length(Proxy)) then Exit;
    Sub:=Field('04',Proxy);
  end
  else
  begin
    Value:=StringReplace(Proxy,' ','',[rfReplaceAll]);
    if Copy(Value,1,1)='+' then Delete(Value,1,1);
    if Copy(Value,1,3)<>'852' then Exit;
    Delete(Value,1,3);
    if Copy(Value,1,1)='-' then Delete(Value,1,1);
    if (Length(Value)<>8) or not Digits(Value) then Exit;
    Sub:=Field('03','+852-'+Value);
  end;
  Name:=AsciiText(Holder,25);
  if Name='' then Name:='NA';
  Body:='000201010212'+Field('26','0012hk.com.hkicl'+Sub)+'520400005303344'+Field('54',Amount)+
    '5802HK'+Field('59',Name)+'6002HK';
  if Id<>'' then Body:=Body+Field('62',Field('05',AsciiText(Id,25)));
  Result:=EMVCRC(Body+'6304');
end;

function PromptPay(const Target,Amount:string):string;
var Digits,Tag,Account:string; Ch:Char; I:Integer;
begin
  Result:='';
  Digits:='';
  for I:=1 to Length(Target) do
  begin
    Ch:=Target[I];
    if Ch in ['0'..'9'] then Digits:=Digits+Ch
    else if not ((Ch in [' ','-','(',')']) or ((Ch='+') and (I=1))) then Exit;
  end;
  case Length(Digits) of
    15: Tag:='03';
    13: Tag:='02';
    else begin
      Tag:='01';
      if Copy(Digits,1,2)='66' then Delete(Digits,1,2);
      if Copy(Digits,1,1)='0' then Delete(Digits,1,1);
      if Length(Digits)<>9 then Exit;
      Digits:='0066'+Digits;
    end;
  end;
  Account:='0016A000000677010111'+Field(Tag,Digits);
  Result:=EMVCRC('000201010212'+Field('29',Account)+'5303764'+Field('54',Amount)+'5802TH6304');
end;

function PayNow(const Proxy,Holder,Amount,Id:string):string;
var Value,Name,Kind,Account,Body,Digits:string; Ch:Char; Mobile:Boolean;
begin
  Result:='';
  Value:=StringReplace(Proxy,' ','',[rfReplaceAll]);
  Digits:=Value;
  if Copy(Digits,1,1)='+' then Delete(Digits,1,1);
  Mobile:=((Length(Digits)=10) and (Copy(Digits,1,2)='65')) or
    ((Length(Value)=8) and (Value[1] in ['8','9']));
  for Ch in Digits do if not (Ch in ['0'..'9']) then Mobile:=False;
  if Mobile then
  begin
    Kind:='0';
    Value:='+65'+Copy(Digits,Length(Digits)-7,8);
  end
  else
  begin
    if not (Length(Value) in [9,10]) then Exit;
    for Ch in Value do if not (Ch in ['0'..'9','A'..'Z','a'..'z']) then Exit;
    Kind:='2';
    Value:=UpperCase(Value);
  end;
  Name:=AsciiText(Holder,25);
  if Trim(Name)='' then Exit;
  Account:='0009SG.PAYNOW0101'+Kind+Field('02',Value)+'03010';
  Body:='000201010212'+Field('26',Account)+'520400005303702'+Field('54',Amount)+'5802SG'+
    Field('59',Name)+'6009Singapore';
  if Id<>'' then Body:=Body+Field('62',Field('01',AsciiText(Id,25)));
  Result:=EMVCRC(Body+'6304');
end;

function PixPayload(const Key,Holder,City,Amount,Id:string):string;
var Body,Name,Town,Tx:string; Ch:Char;
begin
  Result:='';
  if (Key='') or (Length(Key)>77) then Exit;
  for Ch in Key do if not (Ord(Ch) in [33..126]) then Exit;
  Name:=AsciiText(Holder,25);
  Town:=AsciiText(City,15);
  if (Trim(Name)='') or (Trim(Town)='') then Exit;
  Tx:='';
  for Ch in AsciiText(Id,25) do if Ch in ['0'..'9','A'..'Z','a'..'z','*'] then Tx:=Tx+Ch;
  if Tx='' then Tx:='***';
  Body:='000201'+Field('26','0014br.gov.bcb.pix'+Field('01',Key))+'520400005303986';
  if Amount<>'' then Body:=Body+Field('54',Amount);
  Body:=Body+'5802BR'+Field('59',Name)+Field('60',Town)+Field('62',Field('05',Tx))+'6304';
  Result:=EMVCRC(Body);
end;

// SIX QR-bill guidelines, Annex B: recursive modulo 10.
function SwissCheckDigit(const Body:string):Integer;
const Table:array[0..9] of Integer=(0,9,4,6,8,2,7,1,3,5);
var Carry:Integer; Digit:Char;
begin
  Carry:=0;
  for Digit in Body do Carry:=Table[(Carry+Ord(Digit)-48) mod 10];
  Result:=(10-Carry) mod 10;
end;

function SwissReference(const Id:string):string;
var A,B:Int64; Body:string;
begin
  Result:='';
  // Two 40-bit chunks of the order digest after the shop- prefix.
  if (Length(Id)<>37) or (Copy(Id,1,5)<>'shop-') or
     not TryStrToInt64('$'+Copy(Id,6,10),A) or not TryStrToInt64('$'+Copy(Id,16,10),B) then Exit;
  Body:=Format('%.13d%.13d',[A,B]);
  Result:=Body+IntToStr(SwissCheckDigit(Body));
end;

function EncodePNG(Image:TFPMemoryImage):string;
var Writer:TFPWriterPNG; Stream:TMemoryStream; Raw:RawByteString;
begin
  Writer:=nil; Stream:=nil;
  try
    Writer:=TFPWriterPNG.Create;
    Writer.GrayScale:=True;
    Writer.WordSized:=False;
    Stream:=TMemoryStream.Create;
    Image.SaveToStream(Stream,Writer);
    SetString(Raw,PAnsiChar(Stream.Memory),Stream.Size);
    Result:='data:image/png;base64,'+EncodeStringBase64(Raw);
  finally Stream.Free; Writer.Free; end;
end;

// Shop orders have no invoice due date. References come from ShopReference.
function FinnishCode(const IBAN,Amount,Reference,Kind:string):string;
var Cents,Common:string; I:Integer;
begin
  Result:='';
  if (Length(IBAN)<>18) or (Copy(IBAN,1,2)<>'FI') or (Amount='0.00') or (Reference='') then Exit;
  for I:=3 to 18 do if not (IBAN[I] in ['0'..'9']) then Exit;
  Cents:=StringReplace(Amount,'.','',[]);
  if Length(Cents)>8 then Cents:='00000000';
  Common:=Copy(IBAN,3,16)+StringOfChar('0',8-Length(Cents))+Cents;
  if (Copy(Reference,1,2)='RF') and (Length(Reference) in [5..25]) then
    Result:='5'+Common+Copy(Reference,3,2)+StringOfChar('0',25-Length(Reference))+Copy(Reference,5,21)+'000000'
  else if (Kind='fi') and (Length(Reference)<=20) then
    Result:='4'+Common+'000'+StringOfChar('0',20-Length(Reference))+Reference+'000000';
end;

function FinnishImage(const Digits:string):string;
// Code 128 C patterns from WeKan paymentCodes.js.
const Pattern:array[0..106] of string=(
  '11011001100','11001101100','11001100110','10010011000','10010001100','10001001100','10011001000',
  '10011000100','10001100100','11001001000','11001000100','11000100100','10110011100','10011011100',
  '10011001110','10111001100','10011101100','10011100110','11001110010','11001011100','11001001110',
  '11011100100','11001110100','11101101110','11101001100','11100101100','11100100110','11101100100',
  '11100110100','11100110010','11011011000','11011000110','11000110110','10100011000','10001011000',
  '10001000110','10110001000','10001101000','10001100010','11010001000','11000101000','11000100010',
  '10110111000','10110001110','10001101110','10111011000','10111000110','10001110110','11101110110',
  '11010001110','11000101110','11011101000','11011100010','11011101110','11101011000','11101000110',
  '11100010110','11101101000','11101100010','11100011010','11101111010','11001000010','11110001010',
  '10100110000','10100001100','10010110000','10010000110','10000101100','10000100110','10110010000',
  '10110000100','10011010000','10011000010','10000110100','10000110010','11000010010','11001010000',
  '11110111010','11000010100','10001111010','10100111100','10010111100','10010011110','10111100100',
  '10011110100','10011110010','11110100100','11110010100','11110010010','11011011110','11011110110',
  '11110110110','10101111000','10100011110','10001011110','10111101000','10111100010','11110101000',
  '11110100010','10111011110','10111101110','11101011110','11110101110','11010000100','11010010000',
  '11010011100','1100011101011');
var Bits:string; I,J,X,Y,Sum:Integer; Image:TFPMemoryImage;
begin
  Result:='';
  if Length(Digits)<>54 then Exit;
  Bits:='0000000000'+Pattern[105];
  Sum:=105;
  for I:=1 to 27 do
  begin
    J:=StrToIntDef(Copy(Digits,2*I-1,2),-1);
    if not (J in [0..99]) then Exit;
    Bits:=Bits+Pattern[J];
    Inc(Sum,I*J);
  end;
  Bits:=Bits+Pattern[Sum mod 103]+Pattern[106]+'0000000000';
  Image:=TFPMemoryImage.Create(Length(Bits)*3,204);
  try
    for Y:=0 to Image.Height-1 do
      for X:=0 to Image.Width-1 do
        if (Y>=30) and (Y<174) and (Bits[X div 3+1]='1') then Image.Colors[X,Y]:=colBlack
        else Image.Colors[X,Y]:=colWhite;
    Result:=EncodePNG(Image);
  finally Image.Free; end;
end;

function LuhnReference(const Base:string):string;
var I,D,Sum:Integer;
begin
  Sum:=0;
  for I:=Length(Base) downto 1 do
  begin
    D:=Ord(Base[I])-48;
    if not Odd(Length(Base)-I) then D:=D*2;
    if D>9 then Dec(D,9);
    Inc(Sum,D);
  end;
  Result:=Base+IntToStr((10-Sum mod 10) mod 10);
end;

function DanishLine(const Creditor,Reference:string; Number:Int64):string;
var Base:string; Ch:Char;
begin
  Result:='';
  if Length(Creditor)<>8 then Exit;
  for Ch in Creditor do if not (Ch in ['0'..'9']) then Exit;
  Base:='';
  for Ch in Reference do if Ch in ['0'..'9'] then Base:=Base+Ch;
  if Base='' then
  begin
    if Number<1 then Exit;
    Base:=IntToStr(Number);
  end;
  Base:=Copy(Base,Max(1,Length(Base)-13),14);
  Result:='+71<'+StringOfChar('0',14-Length(Base))+LuhnReference(Base)+'+'+Creditor+'<';
end;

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
  if (Kind='no') or (Kind='se') then Exit(LuhnReference(Base));
  for I:=Length(Base) downto 1 do
  begin
    D:=(Ord(Base[I])-48)*Weights[(Length(Base)-I) mod 3];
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
var Buf,Code:TBytes; Size,X,Y,N,Side,Mid:Integer; Image:TFPMemoryImage;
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
  try
    for Y:=0 to Size-1 do
      for X:=0 to Size-1 do
        if (X>=Margin*Scale) and (Y>=Margin*Scale) and (X<(N+Margin)*Scale) and (Y<(N+Margin)*Scale)
          and QRGetModule(Code,X div Scale-Margin,Y div Scale-Margin) then Image.Colors[X,Y]:=colBlack
        else Image.Colors[X,Y]:=colWhite;
    if Copy(Payload,1,11)='SPC'#13#10'0200'#13#10 then
    begin
      Side:=N*Scale*7 div 46;
      Mid:=Size div 2;
      for Y:=-Side div 2 to Side div 2-1 do
        for X:=-Side div 2 to Side div 2-1 do
          if (Abs(X)>=Side*44 div 100) or (Abs(Y)>=Side*44 div 100) or
             ((Abs(X)<Side div 10) and (Abs(Y)<Side*3 div 10)) or
             ((Abs(Y)<Side div 10) and (Abs(X)<Side*3 div 10)) then Image.Colors[Mid+X,Mid+Y]:=colWhite
          else Image.Colors[Mid+X,Mid+Y]:=colBlack;
    end;
    Result:=EncodePNG(Image);
  finally Image.Free; end;
end;
end.
