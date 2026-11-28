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

end.
