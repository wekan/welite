program shopqr;
{$mode objfpc}{$H+}
uses wlshopqr;
const Kind:array[0..5] of string=('rf','fi','be','no','se','none');
      Expected:array[0..5] of string=('RF242026000422','2026000422','+++020/2600/04222+++','2026000428','20260004211','');
var I:Integer;
begin
  for I:=0 to High(Kind) do if ShopReference(2026,42,Kind[I])<>Expected[I] then Halt(I+1);
  if (TransferQR('')<>'') or (TransferQR(StringOfChar('x',332))<>'') then Halt(7);
  if TransferQR(StringOfChar('x',331))='' then Halt(8);
  if PaymentQR(StringOfChar('x',2331))='' then Halt(9);
  if PaymentQR(StringOfChar('x',2332))<>'' then Halt(10);
  if PixPayload('123e4567-e12b-12d1-a456-426655440000','Fulano de Tal','BRASILIA','','')<>
    '00020126580014br.gov.bcb.pix0136123e4567-e12b-12d1-a456-4266554400005204000053039865802BR5913Fulano de Tal6008BRASILIA62070503***63041D3D' then Halt(11);
  if FinnishCode('FI7944052020036082','4883.15','868516259619897','fi')<>
    '479440520200360820048831500000000868516259619897000000' then Halt(12);
  if FinnishCode('FI7944052020036082','1000000.00','RF18539007547034','rf')<>
    '579440520200360820000000018000000000539007547034000000' then Halt(13);
  if FinnishCode('FI7944052020036082','1.00','1232','no')<>'' then Halt(14);
  if SwissCheckDigit('21000000000313947143000901')<>7 then Halt(15);
  if SwissReference('bad')<>'' then Halt(16);
  Writeln(TransferQR('BCD'#10'002'#10'1'#10'SCT'#10'COBADEFF'#10'Test Shop'#10'DE89370400440532013000'#10'EUR12.50'#10#10'RF242026000422'));
end.
