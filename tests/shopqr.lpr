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
  Writeln(TransferQR('BCD'#10'002'#10'1'#10'SCT'#10'COBADEFF'#10'Test Shop'#10'DE89370400440532013000'#10'EUR12.50'#10#10'RF242026000422'));
end.
