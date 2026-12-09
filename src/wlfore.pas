unit wlfore;

{$mode objfpc}{$H+}

interface

uses wldb;

type
  TForecastCard = record
    Started, Created, Ended, ArchivedAt, Modified, LastActivity: TDateTime;
    Archived, Complete, HasEndDate: Boolean;
  end;
  TForecastCards = array of TForecastCard;
  TCycleTimes = array of Int64;
  TCardForecast = record
    P50, P85: TDateTime;
  end;

const
  ForecastWindowDays = 180;
  ForecastMinimumSamples = 5;

function CardCycleTimes(const Cards: TForecastCards; NowUTC: TDateTime): TCycleTimes;
function ForecastForCard(const Card: TForecastCard; const Samples: TCycleTimes;
  NowUTC: TDateTime; out Forecast: TCardForecast): Boolean;

function LoadForecastSamples(Db: TWLDb; const BoardId, UserId: string;
  AssignedOnly: Boolean; NowUTC: TDateTime): TCycleTimes;

implementation

uses DateUtils, SysUtils;

function IsOpen(const Card: TForecastCard): Boolean;
begin
  Result := not (Card.Archived or Card.Complete or Card.HasEndDate);
end;

function StartedAt(const Card: TForecastCard): TDateTime;
begin
  Result := Card.Started;
  if Result = 0 then Result := Card.Created;
end;

function FinishedAt(const Card: TForecastCard): TDateTime;
begin
  Result := Card.Ended;
  if Result <> 0 then Exit;
  if Card.Archived and (Card.ArchivedAt <> 0) then Exit(Card.ArchivedAt);
  if Card.Complete then
  begin
    Result := Card.Modified;
    if Result = 0 then Result := Card.LastActivity;
  end;
end;

function CardCycleTimes(const Cards: TForecastCards; NowUTC: TDateTime): TCycleTimes;
var Card: TForecastCard; Started, Finished, Since: TDateTime; Count: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Cards));
  Count := 0;
  Since := NowUTC - ForecastWindowDays;
  for Card in Cards do
  begin
    Started := StartedAt(Card);
    Finished := FinishedAt(Card);
    if not IsOpen(Card) and (Started <> 0) and (Finished <> 0) and
      (Finished >= Since) and (Finished >= Started) then
    begin
      Result[Count] := MilliSecondsBetween(Finished, Started);
      Inc(Count);
    end;
  end;
  SetLength(Result, Count);
end;

procedure SortTimes(var Values: TCycleTimes; Left, Right: Integer);
var i, j: Integer; Pivot, Temp: Int64;
begin
  i := Left;
  j := Right;
  Pivot := Values[Left + (Right - Left) div 2];
  repeat
    while Values[i] < Pivot do Inc(i);
    while Values[j] > Pivot do Dec(j);
    if i <= j then
    begin
      Temp := Values[i];
      Values[i] := Values[j];
      Values[j] := Temp;
      Inc(i);
      Dec(j);
    end;
  until i > j;
  if Left < j then SortTimes(Values, Left, j);
  if i < Right then SortTimes(Values, i, Right);
end;

function ForecastForCard(const Card: TForecastCard; const Samples: TCycleTimes;
  NowUTC: TDateTime; out Forecast: TCardForecast): Boolean;
var Started: TDateTime; Elapsed, Sample: Int64; Usable: TCycleTimes; Count: Integer;
begin
  Forecast := Default(TCardForecast);
  Result := False;
  Started := StartedAt(Card);
  if not IsOpen(Card) or (Started = 0) then Exit;
  Elapsed := 0;
  if NowUTC > Started then Elapsed := MilliSecondsBetween(NowUTC, Started);
  SetLength(Usable, Length(Samples));
  Count := 0;
  for Sample in Samples do
    if Sample >= Elapsed then
    begin
      Usable[Count] := Sample;
      Inc(Count);
    end;
  if Count < ForecastMinimumSamples then Exit;
  SortTimes(Usable, 0, Count - 1);
  Forecast.P50 := IncMilliSecond(Started, Usable[(Count * 50 + 99) div 100 - 1]);
  Forecast.P85 := IncMilliSecond(Started, Usable[(Count * 85 + 99) div 100 - 1]);
  Result := True;
end;

function LoadForecastSamples(Db: TWLDb; const BoardId, UserId: string;
  AssignedOnly: Boolean; NowUTC: TDateTime): TCycleTimes;
var Rows: TWLRows; Cards: TForecastCards; Since, Scope: string; i: Integer;
  function ParsedDate(const Value: string): TDateTime;
  begin
    if not TryISO8601ToDate(Value, Result, True) then Result := 0;
  end;
begin
  Result := nil;
  if (BoardId = '') or (UserId = '') then Exit;
  Since := 'julianday(' + QuotedStr(DateToISO8601(NowUTC - ForecastWindowDays, True)) + ')';
  Scope := '';
  if AssignedOnly then Scope := ' AND EXISTS (SELECT 1 FROM card_assignees a WHERE a.cardId=c.id AND a.userId=' +
    QuotedStr(UserId) + ')';
  Rows := Db.Query('SELECT c.startAt,c.createdAt,c.endAt,c.archivedAt,c.modifiedAt,c.dateLastActivity,c.archived,c.dueComplete ' +
    'FROM cards c WHERE c.boardId=' + QuotedStr(BoardId) + ' AND c.deletedAt IS NULL' + Scope +
    ' AND (julianday(c.endAt)>=' + Since + ' OR julianday(c.archivedAt)>=' + Since +
    ' OR (c.dueComplete=1 AND julianday(c.modifiedAt)>=' + Since + ')) ORDER BY c.modifiedAt DESC,c.id LIMIT 5000;');
  SetLength(Cards, Length(Rows));
  for i := 0 to High(Rows) do
  begin
    Cards[i].Started := ParsedDate(Rows[i][0]);
    Cards[i].Created := ParsedDate(Rows[i][1]);
    Cards[i].Ended := ParsedDate(Rows[i][2]);
    Cards[i].HasEndDate := Rows[i][2] <> '';
    Cards[i].ArchivedAt := ParsedDate(Rows[i][3]);
    Cards[i].Modified := ParsedDate(Rows[i][4]);
    Cards[i].LastActivity := ParsedDate(Rows[i][5]);
    Cards[i].Archived := Rows[i][6] = '1';
    Cards[i].Complete := Rows[i][7] = '1';
  end;
  Result := CardCycleTimes(Cards, NowUTC);
end;

end.
