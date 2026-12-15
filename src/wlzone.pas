unit wlzone;
{$mode objfpc}{$H+}
interface
uses SysUtils;
type
  TWLZone = record
    Changes: array of Int64;
    Types: TBytes;
    Offsets: array of LongInt;
  end;
function ReadZone(const Name:string; out Zone:TWLZone):Boolean;
function ZoneWallTime(const Zone:TWLZone; Stamp:Int64):Int64;
function ZoneUTC(const Zone:TWLZone; Wall:Int64):Int64;
implementation
uses Classes;

function ReadZone(const Name:string; out Zone:TWLZone):Boolean;
var C:Char; Stream:TFileStream; Bytes:TBytes; Header,Width,I,Count,TypeCount,At:Integer;
  function Number(Pos,Size:Integer):Int64;
  var J:Integer; Value:QWord;
  begin
    Value:=0;
    for J:=Pos to Pos+Size-1 do Value:=(Value shl 8) or Bytes[J];
    if Size=4 then Result:=LongInt(LongWord(Value))
    else Result:=Int64(Value);
  end;
  function BlockSize(Pos,Size:Integer):Int64;
  begin
    Result:=Number(Pos+20,4)+Number(Pos+24,4)+Number(Pos+28,4)*(Size+4)+
      Number(Pos+32,4)*(Size+1)+Number(Pos+36,4)*6+Number(Pos+40,4);
  end;
var Next:Int64;
begin
  Zone:=Default(TWLZone);
  Result:=False;
  if (Name='') or (Length(Name)>64) or (Name[1]='/') or (Pos('..',Name)>0) then Exit;
  for C in Name do if not (C in ['A'..'Z','a'..'z','0'..'9','-','_','+','/']) then Exit;
  try
    Stream:=TFileStream.Create('/usr/share/zoneinfo/'+Name,fmOpenRead or fmShareDenyNone);
    try
      if (Stream.Size<44) or (Stream.Size>1048576) then Exit;
      SetLength(Bytes,Stream.Size);
      Stream.ReadBuffer(Bytes[0],Length(Bytes));
    finally Stream.Free;end;
  except Exit;end;
  if (Bytes[0]<>Ord('T')) or (Bytes[1]<>Ord('Z')) or
    (Bytes[2]<>Ord('i')) or (Bytes[3]<>Ord('f')) then Exit;
  Header:=0;
  Width:=4;
  if Bytes[4] in [Ord('2'),Ord('3'),Ord('4')] then
  begin
    Next:=44+BlockSize(0,4);
    if (Next<44) or (Next>Length(Bytes)-44) then Exit;
    Header:=Next;
    Width:=8;
  end;
  Count:=Number(Header+32,4);
  TypeCount:=Number(Header+36,4);
  At:=Header+44;
  if (Count<0) or (TypeCount<1) or (TypeCount>256) or
    (Int64(At)+Int64(Count)*(Width+1)+TypeCount*6>Length(Bytes)) then Exit;
  SetLength(Zone.Changes,Count);
  SetLength(Zone.Types,Count);
  SetLength(Zone.Offsets,TypeCount);
  for I:=0 to Count-1 do
  begin
    Zone.Changes[I]:=Number(At+I*Width,Width);
    Zone.Types[I]:=Bytes[At+Count*Width+I];
    if Zone.Types[I]>=TypeCount then begin Zone:=Default(TWLZone);Exit;end;
  end;
  Inc(At,Count*(Width+1));
  for I:=0 to TypeCount-1 do Zone.Offsets[I]:=Number(At+I*6,4);
  Result:=True;
end;

function ZoneWallTime(const Zone:TWLZone; Stamp:Int64):Int64;
var I,Kind:Integer;
begin
  if Length(Zone.Offsets)=0 then Exit(Stamp);
  Kind:=0;
  for I:=High(Zone.Changes) downto 0 do
    if Zone.Changes[I]<=Stamp div 1000 then
    begin Kind:=Zone.Types[I];Break;end;
  Result:=Stamp+Int64(Zone.Offsets[Kind])*1000;
end;

function ZoneUTC(const Zone:TWLZone; Wall:Int64):Int64;
var Offset,BeforeOffset,AfterOffset:LongInt; I:Integer;
  Candidate,Transition:Int64; Found:Boolean;
begin
  Result:=Wall;
  Found:=False;
  for Offset in Zone.Offsets do
  begin
    Candidate:=Wall-Int64(Offset)*1000;
    if (ZoneWallTime(Zone,Candidate)=Wall) and (not Found or (Candidate<Result)) then
    begin
      Found:=True;
      Result:=Candidate;
    end;
  end;
  if Found or (Length(Zone.Offsets)=0) then Exit;

  // For a skipped time, shift forward by the size of the clock change.
  BeforeOffset:=Zone.Offsets[0];
  for I:=0 to High(Zone.Changes) do
  begin
    AfterOffset:=Zone.Offsets[Zone.Types[I]];
    if (Zone.Changes[I]<Low(Int64) div 2000) or (Zone.Changes[I]>High(Int64) div 2000) then
    begin BeforeOffset:=AfterOffset;Continue;end;
    Transition:=Zone.Changes[I]*1000;
    if (AfterOffset>BeforeOffset) and (Wall>=Transition+Int64(BeforeOffset)*1000) and
      (Wall<Transition+Int64(AfterOffset)*1000) then Exit(Wall-Int64(BeforeOffset)*1000);
    BeforeOffset:=AfterOffset;
  end;
end;
end.
