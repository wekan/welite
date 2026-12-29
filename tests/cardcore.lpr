program cardcore;
{$mode objfpc}{$H+}
uses SysUtils, fpjson, jsonparser, wlcardst;

procedure Compare;
var Line, Side: string; Input, Clean, Board, Scrum: TJSONObject;
    Order, Display: TJSONArray; Keys: TStringArray; i: Integer;
begin
  while not EOF do
  begin
    ReadLn(Line);
    Input := GetJSON(Line) as TJSONObject;
    Clean := nil;
    try
      Side := Input.Strings['side'];
      if not CardSettingsBoardWrite(Input.Objects['settings'], Clean) then
        raise Exception.Create('Invalid settings ' + Line);
      Order := Clean.Arrays[Side + 'FieldOrder'];
      SetLength(Keys, Order.Count);
      for i := 0 to Order.Count - 1 do Keys[i] := Order.Strings[i];
      Display := TJSONArray.Create;
      Clean.Add('display', Display);
      for Line in LayoutApply(Side, Keys) do Display.Add(Line);
      Board := TJSONObject.Create;
      Clean.Add('board', Board);
      Scrum := TJSONObject.Create;
      Clean.Add('scrum', Scrum);
      CardVisibilityColumn(Side, Input.Booleans['enabled'], Board, Scrum);
      WriteLn(Clean.AsJSON);
    finally
      Clean.Free;
      Input.Free;
    end;
  end;
end;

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
  if ParamStr(1) = '--compare' then begin Compare; Exit; end;
  CheckOrder('card', [], ['dueComplete', 'cardNumber', 'cover', 'labels', 'stickers', 'location',
    'receivedDate', 'startDate', 'dueDate', 'atRisk', 'endDate', 'forecast']);
  CheckOrder('minicard', ['dependencies', 'dependencies', 'unknown'],
    ['dueComplete', 'cardNumber', 'cover', 'dependencies', 'blocked', 'classOfService', 'moscow', 'wsjf',
     'cardSortingByNumber', 'cardButtons', 'showLists', 'swimlaneName']);
  CheckOrder('card', ['dates', 'labels'], ['dueComplete', 'cardNumber', 'cover', 'receivedDate', 'startDate', 'dueDate', 'atRisk', 'endDate', 'forecast']);
  CheckOrder('card', ['endDate','dueDate'], ['dueComplete','cardNumber','cover','endDate','forecast','dueDate','atRisk']);
  CheckOrder('minicard', ['endDate','dueDate'], ['dueComplete','cardNumber','cover','endDate','dueDate','atRisk','forecast']);
  CheckOrder('minicard', ['wsjf','dependencies','blocked','showLists'],
    ['dueComplete','cardNumber','cover','wsjf','dependencies','blocked','classOfService','moscow','showLists']);
  CheckOrder('card', ['descriptionText'], ['dueComplete', 'cardNumber', 'cover', 'descriptionTitle', 'descriptionText']);
  WriteLn('Card and minicard layouts passed');
end.
