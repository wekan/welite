unit wlcsvexp;
{$mode objfpc}{$H+}{$CODEPAGE UTF8}
interface
uses Classes, fpjson, wlexploc;
type
  TBoardCell = record Text: string; LiteralText: Boolean; end;
  TBoardRow = array of TBoardCell;
  TBoardRowWriter = procedure(const Row: TBoardRow; Card: TJSONObject) of object;
procedure ReadBoardRows(Board: TJSONObject; const Fields: string; Write: TBoardRowWriter; SkipArchived: Boolean = False; CardOrder: TFPList = nil; Locale: TExportLocale = nil);
procedure WriteBoardCsv(Stream: TStream; Board: TJSONObject; const Fields, Separator: string);

implementation
uses SysUtils, StrUtils;

procedure ReadBoardRows(Board: TJSONObject; const Fields: string; Write: TBoardRowWriter; SkipArchived: Boolean; CardOrder: TFPList; Locale: TExportLocale);
const
  Captions: array[0..19] of string = ('Title','Description','List','Swimlane','Owner','Requested By','Assigned By',
    'Members','Assignee','Labels','Start','Due','End','Overtime (hours)','Spent time (hours)',
    'Created at','Last modified at','Last activity','Voting','Archived');
  CaptionKeys: array[0..19] of string = ('title','description','list','swimlane','owner','requested-by','assigned-by',
    'members','assignee','labels','card-start','card-due','card-end','overtime-hours','spent-time-hours',
    'createdAt','last-modified-at','last-activity','voting','archived');
  Parts: array[0..19] of string = ('','description','board-info','board-info','people','people','people',
    'people','people','labels','dates','dates','dates','dates','dates','dates','dates','dates','voting','');
var Selected: TStringArray; All: Boolean; Row: TBoardRow; Cells: array[0..19] of string;
  Cards, Definitions, Users, Lists, Lanes, Labels, Values: TJSONData;
  Card, Def, Field, Setting, Vote: TJSONObject; I, J, F, CardCount: Integer;

  function ObjectAt(Values: TJSONData; const Id: string): TJSONObject;
  var K: Integer; Entry: TJSONData;
  begin
    Result := nil;
    if not (Values is TJSONArray) or (Id = '') then Exit;
    for K := 0 to Values.Count - 1 do
    begin
      Entry := Values.Items[K];
      if (Entry is TJSONObject) and (TJSONObject(Entry).Get('_id', '') = Id) then Exit(TJSONObject(Entry));
    end;
  end;

  function Lookup(Values: TJSONData; const Id, Key: string): string;
  var Entry: TJSONObject;
  begin
    Entry := ObjectAt(Values, Id);
    if Entry = nil then Result := '' else Result := Entry.Get(Key, '');
  end;

  function Includes(const Part: string): Boolean;
  var S: string;
  begin
    if All or (Part = '') then Exit(True);
    for S in Selected do if Trim(S) = Part then Exit(True);
    Result := False;
  end;

  procedure Add(const Text: string; EscapeFormula: Boolean = True);
  var N: Integer;
  begin
    N := Length(Row);
    SetLength(Row, N + 1);
    Row[N].Text := Text;
    Row[N].LiteralText := EscapeFormula;
  end;

  procedure Flush(Source: TJSONObject);
  begin
    Write(Row, Source);
    Row := nil;
  end;

  function GetText(Obj: TJSONObject; const Key, Fallback: string): string;
  var V: TJSONData;
  begin
    V := Obj.Find(Key);
    if (V = nil) or (V.JSONType = jtNull) then Result := Fallback else Result := V.AsString;
  end;

  function JoinNames(Ids, Source: TJSONData; const PropertyName, Joiner: string; WithColor: Boolean = False): string;
  var K: Integer; Id, Name: string;
  begin
    Result := '';
    if not (Ids is TJSONArray) then Exit;
    for K := 0 to Ids.Count - 1 do
    begin
      if Ids.Items[K].JSONType <> jtString then Continue;
      Id := Ids.Items[K].AsString;
      Name := Lookup(Source, Id, PropertyName);
      if WithColor and (ObjectAt(Source, Id) <> nil) then Name := Name + '-' + Lookup(Source, Id, 'color');
      if Name = '' then Continue;
      if Result <> '' then Result := Result + Joiner;
      Result := Result + Name;
    end;
  end;

  function Identity(const Key, TextKey: string): string;
  var Text: string;
  begin
    Result := JoinNames(Card.Find(Key), Users, 'username', ', ');
    Text := Card.Get(TextKey, '');
    if Text <> '' then
    begin
      if Result <> '' then Result := Result + ', ';
      Result := Result + Text;
    end;
    if Result = '' then Result := ' ';
  end;

  function OptionsText(Items: TJSONData): string;
  var K: Integer;
  begin
    Result := '';
    if not (Items is TJSONArray) then Exit;
    for K := 0 to Items.Count - 1 do
    begin
      if K > 0 then Result := Result + '/';
      Result := Result + TJSONArray(Items).Objects[K].Get('name', '');
    end;
  end;

  procedure AddCustom(Def: TJSONObject; Field: TJSONObject);
  var V, Items: TJSONData; Kind, Text: string;
  begin
    if Field = nil then begin Add(' '); Exit; end;
    V := Field.Find('value');
    if (V = nil) or (V.JSONType = jtNull) then begin Add(' '); Exit; end;
    Kind := Def.Get('type', '');
    if (Kind = 'dropdown') or (Kind = 'dropdownMultiSelect') then
    begin
      Items := Def.FindPath('settings.dropdownItems');
      if V.JSONType = jtString then Text := Lookup(Items, V.AsString, 'name')
      else Text := JoinNames(V, Items, 'name', ', ');
      Add(Text);
    end
    else if (Locale <> nil) and (Kind = 'date') and (V.JSONType = jtString) then Add(Locale.DateText(V.AsString))
    else if V.JSONType in [jtString, jtNumber, jtBoolean] then Add(V.AsString, V.JSONType = jtString)
    else Add(V.AsJSON);
  end;

  function CountItems(Obj: TJSONObject; const Key: string): Integer;
  var V: TJSONData;
  begin
    V := Obj.Find(Key);
    if V is TJSONArray then Result := V.Count else Result := 0;
  end;

  function VoteSummary: string;
  var Question: string;
  begin
    Result := ' ';
    if not (Card.Find('vote') is TJSONObject) then Exit;
    Vote := Card.Objects['vote'];
    Question := Vote.Get('question', '');
    if Question = '' then Exit;
    Result := Question + '-yes-' + IntToStr(CountItems(Vote, 'positive'));
    if Vote.Get('public', False) then Result := Result + '-' + JoinNames(Vote.Find('positive'), Users, 'username', ' ');
    Result := Result + '-no-' + IntToStr(CountItems(Vote, 'negative'));
    if Vote.Get('public', False) then Result := Result + '-' + JoinNames(Vote.Find('negative'), Users, 'username', ' ');
  end;

var Heading, Kind, Key: string;
begin
  All := False;
  Selected := Fields.Split([',']);
  All := not (Includes('description') or Includes('board-info') or Includes('people') or Includes('labels') or
    Includes('dates') or Includes('voting') or Includes('custom-fields') or Includes('attachments') or
    Includes('checklists') or Includes('comments') or Includes('subtasks') or Includes('card-details') or
    Includes('board-header') or Includes('activities') or Includes('poker') or Includes('stickers') or
    Includes('locations') or Includes('dependencies') or Includes('sort') or Includes('scrum'));
  Row := nil;
  Cards := Board.Find('cards'); Lists := Board.Find('lists'); Lanes := Board.Find('swimlanes');
  Labels := Board.Find('labels'); Users := Board.Find('users'); Definitions := Board.Find('customFields');
  for I := Low(Captions) to High(Captions) do if Includes(Parts[I]) then
    if Locale = nil then Add(Captions[I]) else Add(Locale.Caption(CaptionKeys[I], Captions[I]));
  if (Definitions is TJSONArray) and Includes('custom-fields') then
    for F := 0 to Definitions.Count - 1 do
    begin
      Def := TJSONArray(Definitions).Objects[F];
      Kind := Def.Get('type', '');
      Heading := 'CustomField-' + Def.Get('name', '') + '-' + Kind;
      if (Kind = 'dropdown') or (Kind = 'dropdownMultiSelect') then
        Heading := Heading + '-' + OptionsText(Def.FindPath('settings.dropdownItems'))
      else if Kind = 'currency' then
      begin
        Setting := nil;
        if Def.Find('settings') is TJSONObject then Setting := Def.Objects['settings'];
        Heading := Heading + '-';
        if Setting <> nil then Heading := Heading + Setting.Get('currencyCode', '');
      end;
      Add(Heading);
    end;
  Flush(nil);
  if not (Cards is TJSONArray) then Exit;
  if CardOrder = nil then CardCount := Cards.Count else CardCount := CardOrder.Count;
  for I := 0 to CardCount - 1 do
  begin
    if CardOrder = nil then Card := TJSONArray(Cards).Objects[I] else Card := TJSONObject(CardOrder[I]);
    if (Card.Get('linkedId', '') <> '') or (GetText(Card, 'deletedAt', '') <> '') or
      (SkipArchived and Card.Get('archived', False)) then Continue;
    Cells[0] := Card.Get('title', '');
    Cells[1] := Card.Get('description', '');
    Cells[2] := Lookup(Lists, Card.Get('listId', ''), 'title');
    Cells[3] := Lookup(Lanes, Card.Get('swimlaneId', ''), 'title');
    Cells[4] := Lookup(Users, Card.Get('userId', ''), 'username');
    Cells[5] := Identity('requesters', 'requestedBy');
    Cells[6] := Identity('assigners', 'assignedBy');
    Cells[7] := JoinNames(Card.Find('members'), Users, 'username', ' ');
    Cells[8] := JoinNames(Card.Find('assignees'), Users, 'username', ' ');
    Cells[9] := JoinNames(Card.Find('labelIds'), Labels, 'name', ' ', True);
    J := 10;
    for Key in ['startAt','dueAt','endAt','isOvertime','spentTime','createdAt','modifiedAt','dateLastActivity'] do
    begin
      Cells[J] := GetText(Card, Key, ' ');
      if (Locale <> nil) and (J in [10..12,15..17]) then Cells[J] := Locale.DateText(Cells[J]);
      Inc(J);
    end;
    Cells[18] := VoteSummary;
    Cells[19] := LowerCase(BoolToStr(Card.Get('archived', False), True));
    for J := Low(Cells) to High(Cells) do
      if Includes(Parts[J]) then Add(Cells[J], (J <> 14) or not (Card.Find('spentTime') is TJSONNumber));
    if (Definitions is TJSONArray) and Includes('custom-fields') then
    begin
      Values := Card.Find('customFields');
      for F := 0 to Definitions.Count - 1 do
      begin
        Def := TJSONArray(Definitions).Objects[F];
        Field := ObjectAt(Values, Def.Get('_id', ''));
        AddCustom(Def, Field);
      end;
    end;
    Flush(Card);
  end;
end;

type TCsvWriter = class
  Stream: TStream;
  Separator: string;
  procedure Write(const Row: TBoardRow; Card: TJSONObject);
end;

procedure TCsvWriter.Write(const Row: TBoardRow; Card: TJSONObject);
var I: Integer; Cell, Line: string;
begin
  Line := '';
  for I := 0 to High(Row) do
  begin
    Cell := Row[I].Text;
    if Row[I].LiteralText and (Cell <> '') and (Cell[1] in ['=', '+', '-', '@', #9, #13]) then Cell := '''' + Cell;
    if I > 0 then Line := Line + Separator;
    Line := Line + '"' + StringReplace(Cell, '"', '""', [rfReplaceAll]) + '"';
  end;
  Line := Line + #13#10;
  Stream.WriteBuffer(Line[1], Length(Line));
end;

procedure WriteBoardCsv(Stream: TStream; Board: TJSONObject; const Fields, Separator: string);
var Writer: TCsvWriter;
begin
  if Separator <> #9 then Stream.WriteBuffer(#$EF#$BB#$BF, 3);
  Writer := TCsvWriter.Create;
  try
    Writer.Stream := Stream;
    Writer.Separator := Separator;
    ReadBoardRows(Board, Fields, @Writer.Write);
  finally Writer.Free; end;
end;
end.
