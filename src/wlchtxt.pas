unit wlchtxt;

{$mode objfpc}{$H+}

interface

uses fpjson;

const ChecklistTextHistoryField = 'checklistItemsAsText';

type
  TChecklistTextEntry = record
    Id, Title: string;
    Lifecycle: Boolean;
    Value: TJSONObject; // Borrowed from the snapshot.
  end;
  TChecklistTextEntries = array of TChecklistTextEntry;

function ReadChecklistTextEntries(Content: TJSONData; const BoardId, CardId, ChecklistId: string;
  out Entries: TChecklistTextEntries): Boolean;

implementation

uses Classes, Math;

function ReadChecklistTextEntries(Content: TJSONData; const BoardId, CardId, ChecklistId: string;
  out Entries: TChecklistTextEntries): Boolean;
var Items: TJSONData; Entry, Value: TJSONObject; Raw, Finished, Order, Board: TJSONData;
    Seen: TStringList; i: Integer; Parsed: TChecklistTextEntries;
begin
  Entries := nil;
  Result := False;
  if not (Content is TJSONObject) or
    (TJSONObject(Content).Get('field', '') <> ChecklistTextHistoryField) then Exit;
  Items := TJSONObject(Content).Find('value');
  if not (Items is TJSONArray) or (Items.Count = 0) then Exit;
  SetLength(Parsed, Items.Count);
  Seen := TStringList.Create;
  try
    Seen.CaseSensitive := True;
    Seen.Sorted := True;
    for i := 0 to Items.Count - 1 do
    begin
      if not (Items.Items[i] is TJSONObject) then Exit;
      Entry := TJSONObject(Items.Items[i]);
      Parsed[i].Id := Entry.Get('id', '');
      Parsed[i].Title := Entry.Get('title', '');
      Parsed[i].Lifecycle := Entry.Get('lifecycle', False);
      if (Parsed[i].Id = '') or (Pos(#0, Parsed[i].Id) > 0) or (Seen.IndexOf(Parsed[i].Id) >= 0) then Exit;
      Seen.Add(Parsed[i].Id);
      Raw := Entry.Find('value');
      if Raw = nil then Exit;
      if Parsed[i].Lifecycle and (Raw.JSONType = jtNull) then Continue;
      if not (Raw is TJSONObject) then Exit;
      Value := TJSONObject(Raw);
      Order := Value.Find('sort');
      if (Order = nil) or (Order.JSONType <> jtNumber) or IsNan(Order.AsFloat) or IsInfinite(Order.AsFloat) then Exit;
      Finished := Value.Find('isFinished');
      if Finished <> nil then
      begin
        if Finished.JSONType <> jtBoolean then Exit;
      end
      else if not Parsed[i].Lifecycle then Exit;
      if Parsed[i].Lifecycle then
      begin
        if (Value.Get('_id', '') <> Parsed[i].Id) or (Value.Get('cardId', '') <> CardId) or
          (Value.Get('checklistId', '') <> ChecklistId) or not (Value.Find('title') is TJSONString) then Exit;
        Board := Value.Find('boardId');
        if (Board <> nil) and (Board.JSONType <> jtNull) and
          ((Board.JSONType <> jtString) or (Board.AsString <> BoardId)) then Exit;
      end
      else if Value.Count <> 2 then Exit;
      Parsed[i].Value := Value;
    end;
    Entries := Parsed;
    Result := True;
  finally
    Seen.Free;
  end;
end;

end.
