program cardcore;
{$mode objfpc}{$H+}
uses SysUtils, wlcardst;

procedure CheckOrder(const Side: string; const Stored, Expected: array of string);
var Fields: TStringArray; i, j: Integer;
begin
  Fields := LayoutApply(Side, Stored);
  for i := 0 to High(Fields) do
    for j := 0 to i - 1 do
      if Fields[i] = Fields[j] then raise Exception.Create('Duplicate ' + Fields[i]);
  for i := 0 to High(Expected) do
    if (i > High(Fields)) or (Fields[i] <> Expected[i]) then
      raise Exception.Create(Side + ' expected ' + Expected[i]);
end;

begin
  CheckOrder('card', [], ['dueComplete', 'cardNumber', 'cover', 'labels', 'stickers', 'location',
    'receivedDate', 'startDate', 'dueDate', 'atRisk', 'forecast', 'endDate']);
  CheckOrder('minicard', ['dependencies', 'dependencies', 'unknown'],
    ['dueComplete', 'cardNumber', 'cover', 'dependencies', 'blocked', 'classOfService', 'moscow', 'wsjf',
     'cardSortingByNumber', 'cardButtons', 'showLists', 'swimlaneName']);
  CheckOrder('card', ['dates', 'labels'], ['dueComplete', 'cardNumber', 'cover', 'receivedDate', 'startDate', 'dueDate', 'endDate']);
  CheckOrder('card', ['descriptionText'], ['dueComplete', 'cardNumber', 'cover', 'descriptionTitle', 'descriptionText']);
  WriteLn('Card and minicard layouts passed');
end.
