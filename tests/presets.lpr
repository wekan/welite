program presets;
{$mode objfpc}{$H+}
uses SysUtils, fpjson, jsonparser, wlpreset;

var Line, Id: string; Data, Reply, Fields: TJSONObject; Actions: TJSONArray; i: Integer;
function Palette(const Keys, Docs: array of string): TJSONArray;
var n: Integer; Entry, Doc: TJSONObject;
begin
  Result := TJSONArray.Create;
  for n := 0 to High(Keys) do
  begin
    Doc := GetJSON(Docs[n]) as TJSONObject;
    Entry := TJSONObject.Create(['labelKey', Keys[n], 'doc', Doc]);
    if Doc.Find('atTime') <> nil then Entry.Add('labelParams', TJSONObject.Create(['time', Doc.Strings['atTime']]));
    Result.Add(Entry);
  end;
end;
begin
  Reply := TJSONObject.Create;
  try
    Fields := TJSONObject.Create;
    Reply.Add('fields', Fields);
    for i := 0 to High(FieldKeys) do Fields.Add(FieldNames[i], FieldKeys[i]);
    Reply.Add('triggers', Palette(TriggerKeys, TriggerDocs));
    Reply.Add('actions', Palette(ActionKeys, ActionDocs));
    WriteLn(Reply.AsJSON);
  finally
    Reply.Free;
  end;
  while not EOF do
  begin
    ReadLn(Line);
    Data := GetJSON(Line) as TJSONObject;
    Reply := TJSONObject.Create;
    try
      Actions := TJSONArray.Create;
      Reply.Add('ids', Actions);
      for Id in RuleActionIds(Data) do Actions.Add(Id);
      Reply.Add('group', NotificationGroupOf(Data.Get('activityType', '')));
      WriteLn(Reply.AsJSON);
    finally
      Reply.Free;
      Data.Free;
    end;
  end;
end.
