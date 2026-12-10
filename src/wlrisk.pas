unit wlrisk;

{$mode objfpc}{$H+}

interface

type
  TMinicardRiskReason = record
    Key, Value: string;
  end;
  TMinicardRiskReasons = array of TMinicardRiskReason;
  TMinicardRiskInput = record
    NowUTC, DueUTC, LastActivityUTC: TDateTime;
    HasDue, HasLastActivity, Complete, MiddleList: Boolean;
    ChecklistDone, ChecklistTotal: Integer;
    OpenBlockerCount, BackMoves: Integer;
    OpenBlockerTitles: string;
  end;

function MinicardRisk(const Input: TMinicardRiskInput): TMinicardRiskReasons;

implementation

uses SysUtils;

function MinicardRisk(const Input: TMinicardRiskInput): TMinicardRiskReasons;
var Score, IdleDays: Integer;
  procedure Add(const Key, Value: string; Weight: Integer);
  var Index: Integer;
  begin
    Index := Length(Result);
    SetLength(Result, Index + 1);
    Result[Index].Key := Key;
    Result[Index].Value := Value;
    Inc(Score, Weight);
  end;
begin
  Result := nil;
  if Input.Complete then Exit;
  Score := 0;
  // WeKan's models/lib/cardRisk.js includes move history only on the opened card.
  if Input.HasDue then
    if Input.DueUTC < Input.NowUTC then
      Add('at-risk-reason-overdue', '', 3)
    else if (Input.DueUTC - Input.NowUTC <= 2) and
      (Input.ChecklistDone < Input.ChecklistTotal - Input.ChecklistDone) then
      Add('at-risk-reason-due-soon', '', 2);
  if Input.OpenBlockerCount > 0 then
    Add('at-risk-reason-blocked', Input.OpenBlockerTitles, 2);
  if Input.HasLastActivity and Input.MiddleList then
  begin
    IdleDays := Trunc(Input.NowUTC - Input.LastActivityUTC);
    if IdleDays >= 14 then Add('at-risk-reason-idle', IntToStr(IdleDays), 2);
  end;
  if Input.BackMoves >= 2 then Add('at-risk-reason-sent-back', IntToStr(Input.BackMoves), 1);
  if Score < 3 then Result := nil;
end;

end.
