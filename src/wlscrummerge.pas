unit wlscrummerge;
{$mode objfpc}{$H+}
interface

uses fpjson;

type
  TScrumMergeAction = (smaCreate, smaMatch, smaSkip);
  TScrumMergeDecision = record
    Action: TScrumMergeAction;
    TargetId, Name, State: string;
  end;
  TScrumMergeDecisions = array of TScrumMergeDecision;

// The result follows the source array's order. Exact IDs have priority over
// provenance, and both reserve their targets before name matching.
function ResolveScrumRecords(Source, Destination: TJSONArray;
  const SourceBoard: string; MatchNames: Boolean): TScrumMergeDecisions;
function ScrumRecordProvenance(RecordData: TJSONObject; const SourceBoard: string): TJSONObject;

// Match only ordinary destination cards. The result follows SourceIds;
// an empty target with a reason represents a card left unchanged.
type
  TScrumCardMatch = record
    TargetId, Reason: string;
  end;
  TScrumCardMatches = array of TScrumCardMatch;

function ResolveScrumCards(SourceIds, SourceCards, DestinationCards: TJSONArray): TScrumCardMatches;

implementation

uses Classes, SysUtils;

function ScrumRecordProvenance(RecordData: TJSONObject; const SourceBoard: string): TJSONObject;
var Data: TJSONData;
begin
  Data := RecordData.Find('provenance');
  if Data is TJSONObject then Exit(TJSONObject(Data.Clone));
  Result := TJSONObject.Create(['system', 'wekan', 'recordId', RecordData.Get('_id', '')]);
  if SourceBoard <> '' then Result.Add('projectId', SourceBoard);
end;

function SameProvenance(Source, Target: TJSONObject): Boolean;
var SourceProject, TargetProject: string;
begin
  SourceProject := Source.Get('projectId', '');
  TargetProject := Target.Get('projectId', '');
  Result := (Source.Get('system', '') <> '') and (Source.Get('recordId', '') <> '') and
    (Source.Get('system', '') = Target.Get('system', '')) and
    (Source.Get('recordId', '') = Target.Get('recordId', '')) and
    ((SourceProject = '') or (TargetProject = '') or (SourceProject = TargetProject));
end;

function ResolveScrumRecords(Source, Destination: TJSONArray;
  const SourceBoard: string; MatchNames: Boolean): TScrumMergeDecisions;
var
  I, J, Target, Count, NameCount: Integer;
  Item, Candidate, Provenance: TJSONObject;
  Data: TJSONData;
  Id, Name: string;
  Claimed: array of Boolean;
  SourceNames: TStringList;

  procedure Match(FromIndex, ToIndex: Integer);
  var Matched: TJSONObject;
  begin
    Claimed[ToIndex] := True;
    Matched := Destination.Objects[ToIndex];
    Result[FromIndex].Action := smaMatch;
    Result[FromIndex].TargetId := Matched.Get('_id', '');
    Result[FromIndex].Name := Matched.Get('name', '');
    Result[FromIndex].State := Matched.Get('state', '');
  end;

begin
  Result := nil;
  SetLength(Result, Source.Count);
  SetLength(Claimed, Destination.Count);
  SourceNames := TStringList.Create;
  try
    SourceNames.CaseSensitive := True;
    SourceNames.Sorted := True;
    for I := 0 to Source.Count - 1 do
    begin
      Item := Source.Objects[I];
      Result[I].Name := Item.Get('name', '');
      Result[I].State := Item.Get('state', '');
      if MatchNames then
      begin
        Name := Trim(Result[I].Name);
        if not SourceNames.Find(Name, J) then SourceNames.AddObject(Name, TObject(PtrInt(1)))
        else SourceNames.Objects[J] := TObject(PtrInt(SourceNames.Objects[J]) + 1);
      end;

      Id := Item.Get('_id', '');
      Target := -1;
      for J := 0 to Destination.Count - 1 do
        if Destination.Objects[J].Get('_id', '') = Id then
        begin
          Target := J;
          Break;
        end;
      Count := Ord(Target >= 0);
      if Target < 0 then
      begin
        Provenance := ScrumRecordProvenance(Item, SourceBoard);
        try
          for J := 0 to Destination.Count - 1 do
          begin
            Candidate := Destination.Objects[J];
            Data := Candidate.Find('provenance');
            if (Data is TJSONObject) and SameProvenance(Provenance, TJSONObject(Data)) then
            begin
              Target := J;
              Inc(Count);
            end;
          end;
        finally Provenance.Free; end;
      end;
      if (Count > 1) or ((Target >= 0) and Claimed[Target]) then
        Result[I].Action := smaSkip
      else if Target >= 0 then Match(I, Target);
    end;

    if not MatchNames then Exit;
    for I := 0 to Source.Count - 1 do
    begin
      Name := Trim(Result[I].Name);
      if (Result[I].Action <> smaCreate) or (Name = '') then Continue;
      Target := -1;
      Count := 0;
      for J := 0 to Destination.Count - 1 do
        if Trim(Destination.Objects[J].Get('name', '')) = Name then
        begin
          Target := J;
          Inc(Count);
        end;
      if Target < 0 then Continue;
      NameCount := PtrInt(SourceNames.Objects[SourceNames.IndexOf(Name)]);
      if (Count > 1) or (NameCount > 1) or Claimed[Target] then
        Result[I].Action := smaSkip
      else Match(I, Target);
    end;
  finally SourceNames.Free; end;
end;

function ResolveScrumCards(SourceIds, SourceCards, DestinationCards: TJSONArray): TScrumCardMatches;
var ById, SourceById, ByNumberAndTitle, Claims: TStringList;
  I, Index: Integer; Card: TJSONObject; Id, Key, CardType: string;
  Candidate: array of string;

  function IndexList: TStringList;
  begin
    Result := TStringList.Create;
    Result.CaseSensitive := True;
    Result.Sorted := True;
  end;

  function CardKey(CardData: TJSONObject): string;
  var Data: TJSONData; Number: Int64; Title: string;
  begin
    Result := '';
    Data := CardData.Find('cardNumber');
    Title := Trim(CardData.Get('title', ''));
    if (Data is TJSONNumber) and TryStrToInt64(Data.AsJSON, Number) and
      (Number > 0) and (Number <= 9007199254740991) and (Title <> '') then
      Result := IntToStr(Number) + #0 + Title;
  end;

begin
  Result := nil;
  SetLength(Result, SourceIds.Count);
  SetLength(Candidate, SourceIds.Count);
  ById := IndexList;
  SourceById := IndexList;
  ByNumberAndTitle := IndexList;
  Claims := IndexList;
  try
    for I := 0 to DestinationCards.Count - 1 do
    begin
      Card := DestinationCards.Objects[I];
      CardType := Card.Get('type', '');
      if (CardType = 'cardType-linkedCard') or (CardType = 'cardType-linkedBoard') then Continue;
      ById.Add(Card.Get('_id', ''));
      Key := CardKey(Card);
      if Key = '' then Continue;
      if ByNumberAndTitle.Find(Key, Index) then ByNumberAndTitle.Objects[Index] := nil
      else ByNumberAndTitle.AddObject(Key, Card);
    end;
    for I := 0 to SourceCards.Count - 1 do
    begin
      Card := SourceCards.Objects[I];
      Id := Card.Get('_id', '');
      if SourceById.Find(Id, Index) then SourceById.Objects[Index] := Card
      else SourceById.AddObject(Id, Card);
    end;
    for I := 0 to SourceIds.Count - 1 do
    begin
      Id := SourceIds.Strings[I];
      if ById.IndexOf(Id) >= 0 then Result[I].TargetId := Id
      else
      begin
        Result[I].Reason := 'card-not-matched';
        if SourceById.Find(Id, Index) then
        begin
          Key := CardKey(TJSONObject(SourceById.Objects[Index]));
          if (Key <> '') and ByNumberAndTitle.Find(Key, Index) then
          begin
            Card := TJSONObject(ByNumberAndTitle.Objects[Index]);
            if Card = nil then Result[I].Reason := 'card-ambiguous'
            else Candidate[I] := Card.Get('_id', '');
          end;
        end;
      end;
      Key := Result[I].TargetId;
      if Key = '' then Key := Candidate[I];
      if Key = '' then Continue;
      if Claims.Find(Key, Index) then Claims.Objects[Index] := nil
      else Claims.AddObject(Key, TObject(PtrInt(1)));
    end;
    for I := 0 to High(Candidate) do
    begin
      Id := Candidate[I];
      if Id = '' then Continue;
      if Claims.Objects[Claims.IndexOf(Id)] = nil then Result[I].Reason := 'card-ambiguous'
      else
      begin
        Result[I].TargetId := Id;
        Result[I].Reason := '';
      end;
    end;
  finally
    Claims.Free;
    ByNumberAndTitle.Free;
    SourceById.Free;
    ById.Free;
  end;
end;

end.
