unit wlzone;
{$mode objfpc}{$H+}
interface
uses SysUtils;
type
  TWLZoneRuleKind = (zrMonthWeek,zrJulian,zrDayOfYear);
  TWLZoneRule = record
    Kind:TWLZoneRuleKind;
    DayNumber:Integer;
    Month,Week,Weekday,Seconds:Integer;
  end;
  TWLZone = record
    Changes: array of Int64;
    Types: TBytes;
    Offsets: array of LongInt;
    HasFixedTail:Boolean;
    FixedTailOffset,DaylightOffset:LongInt;
    HasDaylightTail:Boolean;
    DaylightStart,DaylightEnd:TWLZoneRule;
  end;
function ReadZone(const Name:string; out Zone:TWLZone):Boolean;
function ZoneWallTime(const Zone:TWLZone; Stamp:Int64):Int64;
function ZoneUTC(const Zone:TWLZone; Wall:Int64; Earliest:Int64=Low(Int64)):Int64;
function ZoneNextDaily(const Zone:TWLZone; Stamp:Int64; Minute:Integer):Int64;
function ZoneNextInterval(const Zone:TWLZone; Stamp,Interval:Int64):Int64;
function ZoneAfterQuietHours(const Zone:TWLZone; Stamp:Int64; StartMinute,EndMinute:Integer):Int64;
implementation
uses Classes,DateUtils;

// A POSIX TZ footer can specify a permanent standard offset, without DST.
function FooterOffset(const Footer:string; var I:Integer; out Offset:LongInt):Boolean;
var First,Sign,Hour,Minute,Second:Integer;
  function Digits(out Value:Integer):Boolean;
  var Start:Integer;
  begin
    Start:=I;
    while (I<=Length(Footer)) and (Footer[I] in ['0'..'9']) do Inc(I);
    Result:=(I>Start) and TryStrToInt(Copy(Footer,Start,I-Start),Value);
  end;
begin
  Result:=False;
  if (I<=Length(Footer)) and (Footer[I]='<') then
  begin
    First:=I;
    while (I<=Length(Footer)) and (Footer[I]<>'>') do Inc(I);
    if (I>Length(Footer)) or (I-First<4) then Exit;
    Inc(I);
  end
  else
  begin
    First:=I;
    while (I<=Length(Footer)) and (Footer[I] in ['A'..'Z','a'..'z']) do Inc(I);
    if I-First<3 then Exit;
  end;
  Sign:=-1;
  if (I<=Length(Footer)) and (Footer[I] in ['-','+']) then
  begin
    if Footer[I]='-' then Sign:=1;
    Inc(I);
  end;
  Minute:=0;
  Second:=0;
  if not Digits(Hour) or (Hour>24) then Exit;
  for First:=1 to 2 do
    if (I<=Length(Footer)) and (Footer[I]=':') then
    begin
      Inc(I);
      if First=1 then
      begin
        if not Digits(Minute) or (Minute>59) then Exit;
      end
      else if not Digits(Second) or (Second>59) then Exit;
    end;
  Offset:=Sign*(Hour*3600+Minute*60+Second);
  Result:=True;
end;

function ParseRule(const Text:string; out Rule:TWLZoneRule):Boolean;
var I,Sign,Hours,Minutes,Seconds:Integer;
  function Number(out Value:Integer):Boolean;
  var First:Integer;
  begin
    First:=I;
    while (I<=Length(Text)) and (Text[I] in ['0'..'9']) do Inc(I);
    Result:=(I>First) and TryStrToInt(Copy(Text,First,I-First),Value);
  end;
  function Take(C:Char):Boolean;
  begin
    Result:=(I<=Length(Text)) and (Text[I]=C);
    if Result then Inc(I);
  end;
begin
  Result:=False;
  I:=1;
  Rule:=Default(TWLZoneRule);
  if Take('M') then
  begin
    if not Number(Rule.Month) or not Take('.') or not Number(Rule.Week) or
      not Take('.') or not Number(Rule.Weekday) then Exit;
    if (Rule.Month<1) or (Rule.Month>12) or (Rule.Week<1) or
      (Rule.Week>5) or (Rule.Weekday>6) then Exit;
  end
  else if Take('J') then
  begin
    Rule.Kind:=zrJulian;
    if not Number(Rule.DayNumber) or (Rule.DayNumber<1) or (Rule.DayNumber>365) then Exit;
  end
  else
  begin
    Rule.Kind:=zrDayOfYear;
    if not Number(Rule.DayNumber) or (Rule.DayNumber>365) then Exit;
  end;
  Rule.Seconds:=7200;
  if Take('/') then
  begin
    Sign:=1;
    if Take('-') then Sign:=-1 else Take('+');
    Minutes:=0;
    Seconds:=0;
    if not Number(Hours) or (Hours>167) then Exit;
    if Take(':') and (not Number(Minutes) or (Minutes>59)) then Exit;
    if Take(':') and (not Number(Seconds) or (Seconds>59)) then Exit;
    Rule.Seconds:=Sign*(Hours*3600+Minutes*60+Seconds);
  end;
  Result:=I>Length(Text);
end;

procedure ReadFooter(const Footer:string; var Zone:TWLZone);
var I,Start,Comma:Integer; DaylightName:string;
begin
  I:=1;
  if not FooterOffset(Footer,I,Zone.FixedTailOffset) then Exit;
  if I>Length(Footer) then
  begin Zone.HasFixedTail:=True;Exit;end;
  Start:=I;
  if Footer[I]='<' then
  begin
    Inc(I);
    while (I<=Length(Footer)) and (Footer[I]<>'>') do Inc(I);
    if I>Length(Footer) then Exit;
    Inc(I);
  end
  else while (I<=Length(Footer)) and (Footer[I] in ['A'..'Z','a'..'z']) do Inc(I);
  if I-Start<3 then Exit;
  DaylightName:=Copy(Footer,Start,I-Start);
  if (I<=Length(Footer)) and (Footer[I]=',') then Zone.DaylightOffset:=Zone.FixedTailOffset+3600
  else
  begin
    Dec(I,Length(DaylightName));
    if not FooterOffset(Footer,I,Zone.DaylightOffset) then Exit;
  end;
  if (I>Length(Footer)) or (Footer[I]<>',') then Exit;
  Start:=I+1;
  I:=Start;
  while (I<=Length(Footer)) and (Footer[I]<>',') do Inc(I);
  Comma:=I;
  if Comma>Length(Footer) then Exit;
  Zone.HasDaylightTail:=ParseRule(Copy(Footer,Start,Comma-Start),Zone.DaylightStart) and
    ParseRule(Copy(Footer,Comma+1,MaxInt),Zone.DaylightEnd);
end;

function RuleWallTime(Year:Word; const Rule:TWLZoneRule):Int64;
var First:TDateTime; Day:Integer;
begin
  if Rule.Kind=zrMonthWeek then
  begin
    First:=EncodeDate(Year,Rule.Month,1);
    Day:=(Rule.Weekday-(DayOfWeek(First)-1)+7) mod 7+(Rule.Week-1)*7;
    if Day>=DaysInAMonth(Year,Rule.Month) then Dec(Day,7);
  end
  else
  begin
    First:=EncodeDate(Year,1,1);
    Day:=Rule.DayNumber;
    if Rule.Kind=zrJulian then
    begin
      Dec(Day);
      if (Rule.DayNumber>=60) and IsLeapYear(Year) then Inc(Day);
    end;
  end;
  Result:=(DateTimeToUnix(First)+Int64(Day)*86400+Rule.Seconds)*1000;
end;

function InFooter(const Zone:TWLZone; Stamp:Int64):Boolean;
begin
  Result:=(Length(Zone.Changes)=0) or (Stamp div 1000>Zone.Changes[High(Zone.Changes)]);
end;

function ReadZone(const Name:string; out Zone:TWLZone):Boolean;
var C:Char; Stream:TFileStream; Bytes:TBytes; Header,Width,I,Count,TypeCount,At:Integer; Footer:string;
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
  if Width=8 then
  begin
    Next:=Int64(Header)+44+BlockSize(Header,Width);
    if (Next>=At+TypeCount*6) and (Next<Length(Bytes)-1) and (Bytes[Next]=10) and
      (Bytes[High(Bytes)]=10) then
    begin
      SetString(Footer,PAnsiChar(@Bytes[Next+1]),Length(Bytes)-Next-2);
      ReadFooter(Footer,Zone);
    end;
  end;
  Result:=True;
end;

function ZoneWallTime(const Zone:TWLZone; Stamp:Int64):Int64;
var I,Kind:Integer; Year:Word; Start,Finish:Int64;
begin
  if (Zone.HasFixedTail or Zone.HasDaylightTail) and InFooter(Zone,Stamp) then
  begin
    if Zone.HasDaylightTail then
    begin
      Year:=YearOf(UnixToDateTime(Stamp div 1000+Zone.FixedTailOffset));
      Start:=RuleWallTime(Year,Zone.DaylightStart)-Int64(Zone.FixedTailOffset)*1000;
      Finish:=RuleWallTime(Year,Zone.DaylightEnd)-Int64(Zone.DaylightOffset)*1000;
      if ((Start<Finish) and (Stamp>=Start) and (Stamp<Finish)) or
        ((Start>Finish) and ((Stamp>=Start) or (Stamp<Finish))) then
        Exit(Stamp+Int64(Zone.DaylightOffset)*1000);
    end;
    Exit(Stamp+Int64(Zone.FixedTailOffset)*1000);
  end;
  if Length(Zone.Offsets)=0 then Exit(Stamp);
  Kind:=0;
  for I:=High(Zone.Changes) downto 0 do
    if Zone.Changes[I]<=Stamp div 1000 then
    begin Kind:=Zone.Types[I];Break;end;
  Result:=Stamp+Int64(Zone.Offsets[Kind])*1000;
end;

function ZoneUTC(const Zone:TWLZone; Wall,Earliest:Int64):Int64;
var Offset,BeforeOffset,AfterOffset:LongInt; I:Integer;
  Candidate,Transition,WallTransition:Int64; Found:Boolean; Year:Word;
begin
  Result:=Wall;
  Found:=False;
  for Offset in Zone.Offsets do
  begin
    Candidate:=Wall-Int64(Offset)*1000;
    if (Candidate>=Earliest) and (ZoneWallTime(Zone,Candidate)=Wall) and (not Found or (Candidate<Result)) then
    begin
      Found:=True;
      Result:=Candidate;
    end;
  end;
  if Zone.HasDaylightTail then
  begin
    Candidate:=Wall-Int64(Zone.DaylightOffset)*1000;
    if (Candidate>=Earliest) and (ZoneWallTime(Zone,Candidate)=Wall) and (not Found or (Candidate<Result)) then
    begin Found:=True;Result:=Candidate;end;
  end;
  if Zone.HasFixedTail or Zone.HasDaylightTail then
  begin
    Candidate:=Wall-Int64(Zone.FixedTailOffset)*1000;
    if (Candidate>=Earliest) and (ZoneWallTime(Zone,Candidate)=Wall) and (not Found or (Candidate<Result)) then Exit(Candidate);
  end;
  if Found or (Length(Zone.Offsets)=0) then Exit;

  if Zone.HasDaylightTail then
  begin
    Year:=YearOf(UnixToDateTime(Wall div 1000));
    WallTransition:=RuleWallTime(Year,Zone.DaylightStart);
    Candidate:=Wall-Int64(Zone.FixedTailOffset)*1000;
    if InFooter(Zone,Candidate) and (Wall>=WallTransition) and
      (Wall<WallTransition+Int64(Zone.DaylightOffset-Zone.FixedTailOffset)*1000) then Exit(Candidate);
    WallTransition:=RuleWallTime(Year,Zone.DaylightEnd);
    Candidate:=Wall-Int64(Zone.DaylightOffset)*1000;
    if InFooter(Zone,Candidate) and (Wall>=WallTransition) and
      (Wall<WallTransition+Int64(Zone.FixedTailOffset-Zone.DaylightOffset)*1000) then Exit(Candidate);
  end;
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
  if Earliest<>Low(Int64) then Result:=ZoneUTC(Zone,Wall);
end;
// A repeated local time uses the first occurrence at or after Stamp.
function ZoneNextDaily(const Zone:TWLZone; Stamp:Int64; Minute:Integer):Int64;
var Wall:Int64;
begin
  Wall:=(ZoneWallTime(Zone,Stamp) div 86400000)*86400000+Int64(Minute)*60000;
  Result:=ZoneUTC(Zone,Wall,Stamp);
  if Result<Stamp then Result:=ZoneUTC(Zone,Wall+86400000);
end;

function ZoneNextInterval(const Zone:TWLZone; Stamp,Interval:Int64):Int64;
begin
  Result:=ZoneUTC(Zone,(ZoneWallTime(Zone,Stamp) div Interval+1)*Interval,Stamp);
end;

function ZoneAfterQuietHours(const Zone:TWLZone; Stamp:Int64; StartMinute,EndMinute:Integer):Int64;
var Wall,EndWall:Int64; Minute:Integer;
begin
  Result:=Stamp;
  if (StartMinute<0) or (EndMinute<0) or (StartMinute=EndMinute) then Exit;
  Wall:=ZoneWallTime(Zone,Stamp);
  Minute:=(Wall mod 86400000) div 60000;
  if ((StartMinute<EndMinute) and (Minute>=StartMinute) and (Minute<EndMinute)) or
    ((StartMinute>EndMinute) and ((Minute>=StartMinute) or (Minute<EndMinute))) then
  begin
    EndWall:=(Wall div 86400000)*86400000+Int64(EndMinute)*60000;
    if EndWall<Wall then Inc(EndWall,86400000);
    Result:=ZoneUTC(Zone,EndWall,Stamp);
  end;
end;

end.
