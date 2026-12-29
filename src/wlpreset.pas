unit wlpreset;
{$mode objfpc}{$H+}
interface
uses SysUtils, fpjson;

{$I tpl/ruleui.inc}
{$I tpl/limits.inc}

function ExportPreferences(Query, Profile: TJSONObject): TJSONObject;
function ValidExtraCount(Parts: TJSONData): Boolean;

function NotificationGroupOf(const ActivityType: string): string;
function RuleActionIds(Rule: TJSONObject): TStringArray;

implementation
uses wldatef;

function ValidExtraCount(Parts: TJSONData): Boolean;
begin
  Result := (Parts is TJSONArray) and (Parts.Count <= MaxExtraRuleParts);
end;

// The request and profile are separate because they have different priority
// for the language and for the date format in models/lib/exportPreferences.js.
function ExportPreferences(Query, Profile: TJSONObject): TJSONObject;
var Language, Zone, Format: string;
  function Field(Obj: TJSONObject; const Key: string): string;
  var Value: TJSONData;
  begin
    Result := '';
    if Obj = nil then Exit;
    Value := Obj.Find(Key);
    if Value is TJSONString then Result := Value.AsString;
  end;
begin
  Language := Field(Profile, 'language');
  if Language = '' then Language := Field(Query, 'lang');
  if Language = '' then Language := 'en';
  Zone := Field(Query, 'tz');
  if Length(UTF8Decode(Zone)) > MaxTimezoneLength then Zone := '';
  Format := Field(Query, 'dateFormat');
  if not ValidDateFormat(Format) then Format := Field(Profile, 'dateFormat');
  if Format = '' then Format := DATE_FORMATS[0];
  Result := TJSONObject.Create(['language', Language, 'timezone', Zone, 'dateFormat', Format]);
end;

function NotificationGroupOf(const ActivityType: string): string;
begin
  case ActivityType of
    {$I tpl/actgroup.inc}
    else Result := '';
  end;
end;

// models/lib/ruleParts.js preserves the first occurrence of each nonempty string.
function RuleActionIds(Rule: TJSONObject): TStringArray;
var Extras: TJSONData; i: Integer;
  procedure Add(Value: TJSONData);
  var j: Integer; Id: string;
  begin
    if not (Value is TJSONString) then Exit;
    Id := Value.AsString;
    if Id = '' then Exit;
    for j := 0 to High(Result) do if Result[j] = Id then Exit;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Id;
  end;
begin
  Result := nil;
  if Rule = nil then Exit;
  Add(Rule.Find('actionId'));
  Extras := Rule.Find('extraActionIds');
  if Extras is TJSONArray then
    for i := 0 to Extras.Count - 1 do Add(Extras.Items[i]);
end;

end.
