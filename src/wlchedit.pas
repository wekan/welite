unit wlchedit;

{$mode objfpc}{$H+}

interface

const ChecklistTextMaxLength = 256000;

type
  TChecklistEditLine = record
    Title: string;
    Finished: Boolean;
  end;
  TChecklistEditLines = array of TChecklistEditLine;
  TChecklistEditItem = record
    Id: string;
    Line: TChecklistEditLine;
  end;
  TChecklistEditItems = array of TChecklistEditItem;
  TChecklistEditPlan = record
    Items, Removed: TChecklistEditItems;
  end;

function ParseChecklistEditText(const Text: string): TChecklistEditLines;
function FormatChecklistEditText(const Items: TChecklistEditItems): string;
function PlanChecklistEditText(const Existing: TChecklistEditItems;
  const Lines: TChecklistEditLines): TChecklistEditPlan;

implementation

uses Classes, SysUtils;

function ChecklistTextTrim(const Text: string): string;
var Value: UnicodeString;
    First, Last: Integer;
  function White(C: WideChar): Boolean;
  begin
    case Ord(C) of
      9..13, 32, $A0, $1680, $2000..$200A, $2028, $2029, $202F, $205F, $3000, $FEFF: Exit(True);
    end;
    Result := False;
  end;
begin
  Value := UTF8Decode(Text);
  First := 1;
  Last := Length(Value);
  while (First <= Last) and White(Value[First]) do Inc(First);
  while (Last >= First) and White(Value[Last]) do Dec(Last);
  Result := UTF8Encode(Copy(Value, First, Last - First + 1));
end;

function ParseChecklistEditText(const Text: string): TChecklistEditLines;
var First, AfterLine, Count: Integer; Line: string; Finished: Boolean;
begin
  Result := nil;
  First := 1;
  Count := 0;
  while First <= Length(Text) do
  begin
    AfterLine := Pos(#10, Text, First);
    if AfterLine = 0 then AfterLine := Length(Text) + 1;
    Line := ChecklistTextTrim(Copy(Text, First, AfterLine - First));
    Finished := False;
    if (Length(Line) >= 3) and (Line[1] = '[') and (Line[2] in [' ', 'x', 'X']) and (Line[3] = ']') then
    begin
      Finished := Line[2] <> ' ';
      Line := ChecklistTextTrim(Copy(Line, 4, MaxInt));
    end;
    if Line <> '' then
    begin
      if Count = Length(Result) then SetLength(Result, Count * 2 + 16);
      Result[Count].Title := Line;
      Result[Count].Finished := Finished;
      Inc(Count);
    end;
    First := AfterLine + 1;
  end;
  SetLength(Result, Count);
end;

function FormatChecklistEditText(const Items: TChecklistEditItems): string;
var Text: TStringBuilder; i: Integer;
begin
  Text := TStringBuilder.Create;
  try
    for i := 0 to High(Items) do
    begin
      if i <> 0 then Text.Append(#10);
      if Items[i].Line.Finished then Text.Append('[x] ')
      else Text.Append('[ ] ');
      Text.Append(Items[i].Line.Title);
    end;
    Result := Text.ToString;
  finally
    Text.Free;
  end;
end;

function CompareChecklistTitles(List: TStringList; A, B: Integer): Integer;
begin
  Result := CompareStr(List[A], List[B]);
  if Result = 0 then Result := PtrInt(Pointer(List.Objects[A])) - PtrInt(Pointer(List.Objects[B]));
end;

function PlanChecklistEditText(const Existing: TChecklistEditItems;
  const Lines: TChecklistEditLines): TChecklistEditPlan;
var Titles: TStringList; Next: array of Integer; Used: array of Boolean;
    i, LowIndex, HighIndex, Middle, Match, Original, RemovedCount: Integer;
begin
  Result := Default(TChecklistEditPlan);
  SetLength(Result.Items, Length(Lines));
  SetLength(Result.Removed, Length(Existing));
  SetLength(Next, Length(Existing));
  SetLength(Used, Length(Existing));
  RemovedCount := 0;
  Titles := TStringList.Create;
  try
    for i := 0 to High(Existing) do
      Titles.AddObject(Existing[i].Line.Title, TObject(Pointer(PtrInt(i))));
    Titles.CustomSort(@CompareChecklistTitles);
    for i := 0 to High(Next) do Next[i] := i;
    for i := 0 to High(Lines) do
    begin
      Result.Items[i].Line := Lines[i];
      LowIndex := 0;
      HighIndex := Titles.Count;
      while LowIndex < HighIndex do
      begin
        Middle := LowIndex + (HighIndex - LowIndex) div 2;
        if CompareStr(Titles[Middle], Lines[i].Title) < 0 then LowIndex := Middle + 1
        else HighIndex := Middle;
      end;
      if LowIndex = Titles.Count then Continue;
      Match := Next[LowIndex];
      if (Match = Titles.Count) or (Titles[Match] <> Lines[i].Title) then Continue;
      Original := PtrInt(Pointer(Titles.Objects[Match]));
      Inc(Next[LowIndex]);
      Used[Original] := True;
      Result.Items[i].Id := Existing[Original].Id;
    end;
    for i := 0 to High(Existing) do
      if not Used[i] then
      begin
        Result.Removed[RemovedCount] := Existing[i];
        Inc(RemovedCount);
      end;
    SetLength(Result.Removed, RemovedCount);
  finally
    Titles.Free;
  end;
end;

end.
