unit wlexploc;
{$mode objfpc}{$H+}
interface
uses fpjson, wli18n, wlzone;

type
  // One per document. Never change the process timezone or stored timestamps.
  TExportLocale = class
  private
    Words: TWLTranslator;
    ZoneLabel: string;
    Zone: TWLZone;
    DateFormat: string;
    ShowUTC: Boolean;
  public
    constructor Create(Query, Profile: TJSONObject; Excel: Boolean);
    destructor Destroy; override;
    property Translator: TWLTranslator read Words;
    property Timezone: string read ZoneLabel;
    function DayText(const Value: string): string;
    function Caption(const Key, Fallback: string): string;
    function DateText(const Value: string): string;
  end;

implementation
uses SysUtils, DateUtils, wlpreset, wldatef;

constructor TExportLocale.Create(Query, Profile: TJSONObject; Excel: Boolean);
var Prefs: TJSONObject; Name: string;
begin
  inherited Create;
  Prefs := ExportPreferences(Query, Profile);
  try
    Words := TWLTranslator.Create(ResolveLanguage(Prefs.Strings['language'], '', ''));
    DateFormat := Prefs.Strings['dateFormat'];
    if not ValidDateFormat(DateFormat) then DateFormat := DATE_FORMATS[0];
    Name := Prefs.Strings['timezone'];
    ZoneLabel := Name;
    if (Name <> 'UTC') and not ReadZone(Name, Zone) then
    begin
      Zone := Default(TWLZone);
      ZoneLabel := 'UTC';
      ShowUTC := Excel;
    end;
  finally Prefs.Free; end;
end;

destructor TExportLocale.Destroy;
begin
  Words.Free;
  inherited Destroy;
end;

function TExportLocale.Caption(const Key, Fallback: string): string;
begin
  Result := Words.Text(Key, Fallback);
end;

// Calendar buckets are already grouped. Changing their zone would relabel
// counts as belonging to a different day.
function TExportLocale.DayText(const Value: string): string;
begin
  if Length(Value) = 10 then Result := FormatShownDate(Value, DateFormat)
  else Result := Value;
end;

function TExportLocale.DateText(const Value: string): string;
var Instant, LocalTime: TDateTime; Millis: Int64;
begin
  Result := Value;
  if Length(Value) = 10 then Exit(DayText(Value));
  if (Length(Value) < 16) or not TryISO8601ToDate(Trim(Value), Instant, True) then Exit;
  Millis := ZoneWallTime(Zone, DateTimeToUnix(Instant, True) * 1000);
  LocalTime := UnixToDateTime(Millis div 1000, True);
  Result := FormatShownDate(FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn', LocalTime), DateFormat);
  if ShowUTC then Result := Result + ' UTC';
end;
end.
