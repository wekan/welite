unit wlpreset;
{$mode objfpc}{$H+}
interface
uses SysUtils, fpjson;

{$I tpl/ruleui.inc}

function NotificationGroupOf(const ActivityType: string): string;
function RuleActionIds(Rule: TJSONObject): TStringArray;

implementation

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
