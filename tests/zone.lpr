program zone;
{$mode objfpc}{$H+}
uses SysUtils, DateUtils, wlzone;

function Stamp(Month,Day,Hour,Minute:Word):Int64;
begin
  Result:=DateTimeToUnix(EncodeDateTime(2026,Month,Day,Hour,Minute,0,0))*1000;
end;

procedure Check(Actual,Expected:Int64; const Name:string);
begin
  if Actual<>Expected then raise Exception.Create(Name+': got '+IntToStr(Actual)+', expected '+IntToStr(Expected));
end;

var Eastern,LordHowe,Kolkata,Apia:TWLZone; Future,SkippedDay:Int64;
begin
  if not ReadZone('America/New_York',Eastern) then Halt(1);
  Check(ZoneWallTime(Eastern,Stamp(3,8,6,59)),Stamp(3,8,1,59),'before the spring transition');
  Check(ZoneWallTime(Eastern,Stamp(3,8,7,0)),Stamp(3,8,3,0),'after the spring transition');
  Check(ZoneUTC(Eastern,Stamp(3,8,2,30)),Stamp(3,8,7,30),'skipped local time');
  Check(ZoneUTC(Eastern,Stamp(11,1,1,30)),Stamp(11,1,5,30),'first occurrence of repeated time');
  Check(ZoneWallTime(Eastern,Stamp(11,1,6,30)),Stamp(11,1,1,30),'second occurrence of repeated time');
  Check(ZoneUTC(Eastern,Stamp(11,1,1,30),Stamp(11,1,6,15)),Stamp(11,1,6,30),
    'next delivery during the second occurrence of the hour');
  Check(ZoneNextDaily(Eastern,Stamp(3,8,6,59),150),Stamp(3,8,7,30),'daily delivery during spring gap');
  Check(ZoneNextDaily(Eastern,Stamp(3,8,7,31),150),Stamp(3,9,6,30),'daily delivery after spring gap');
  Check(ZoneNextDaily(Eastern,Stamp(11,1,6,15),90),Stamp(11,1,6,30),'daily delivery during autumn overlap');
  Check(ZoneNextDaily(Eastern,Stamp(11,1,6,31),90),Stamp(11,2,6,30),'daily delivery after autumn overlap');
  Check(ZoneNextInterval(Eastern,Stamp(11,1,5,15),1800000),Stamp(11,1,5,30),'interval in first repeated hour');
  Check(ZoneNextInterval(Eastern,Stamp(11,1,6,15),1800000),Stamp(11,1,6,30),'interval in second repeated hour');
  Check(ZoneNextInterval(Eastern,Stamp(3,8,6,55),1800000),Stamp(3,8,7,0),'interval across spring gap');
  Check(ZoneAfterQuietHours(Eastern,Stamp(3,8,4,0),1320,150),Stamp(3,8,7,30),'overnight quiet hours end during spring gap');
  Check(ZoneAfterQuietHours(Eastern,Stamp(11,1,6,15),60,90),Stamp(11,1,6,30),'quiet hours end in second repeated hour');
  Check(ZoneAfterQuietHours(Eastern,Stamp(11,1,6,30),60,90),Stamp(11,1,6,30),'quiet hours end is exclusive');
  WriteLn('PASS: New York daylight-saving transitions');
  if not ReadZone('Australia/Lord_Howe',LordHowe) then Halt(1);
  Check(ZoneWallTime(LordHowe,Stamp(10,3,15,29)),Stamp(10,4,1,59),'before the half-hour gap');
  Check(ZoneWallTime(LordHowe,Stamp(10,3,15,30)),Stamp(10,4,2,30),'after the half-hour gap');
  Check(ZoneUTC(LordHowe,Stamp(10,4,2,15)),Stamp(10,3,15,45),'skipped half-hour local time');
  Check(ZoneUTC(LordHowe,Stamp(4,5,1,45)),Stamp(4,4,14,45),'first occurrence of repeated half-hour time');
  Check(ZoneWallTime(LordHowe,Stamp(4,4,15,15)),Stamp(4,5,1,45),'second occurrence of repeated half-hour time');
  Check(ZoneNextDaily(LordHowe,Stamp(10,3,15,29),135),Stamp(10,3,15,45),'daily delivery during half-hour gap');
  Check(ZoneNextDaily(LordHowe,Stamp(10,3,15,46),135),Stamp(10,4,15,15),'daily delivery after half-hour gap');
  Check(ZoneNextDaily(LordHowe,Stamp(4,4,15,1),105),Stamp(4,4,15,15),'daily delivery during half-hour overlap');
  Check(ZoneNextDaily(LordHowe,Stamp(4,4,15,16),105),Stamp(4,5,15,15),'daily delivery after half-hour overlap');
  Check(ZoneNextInterval(LordHowe,Stamp(4,4,15,7),900000),Stamp(4,4,15,15),'interval in repeated half-hour');
  Check(ZoneAfterQuietHours(LordHowe,Stamp(10,3,15,20),60,135),Stamp(10,3,15,45),'quiet hours end in half-hour gap');
  Check(ZoneAfterQuietHours(LordHowe,Stamp(4,4,15,7),90,105),Stamp(4,4,15,15),'quiet hours end in repeated half-hour');
  WriteLn('PASS: Lord Howe half-hour daylight-saving transitions');
  if not ReadZone('Asia/Kolkata',Kolkata) or not Kolkata.HasFixedTail then Halt(1);
  Future:=DateTimeToUnix(EncodeDate(2100,1,1))*1000;
  Check(ZoneWallTime(Kolkata,Future),Future+19800000,'fixed footer offset');
  Check(ZoneUTC(Kolkata,Future+19800000),Future,'fixed footer inverse');
  WriteLn('PASS: fixed timezone footer in Asia/Kolkata');
  if not Eastern.HasDaylightTail or not LordHowe.HasDaylightTail then Halt(1);
  // Force the footer path even on hosts that precompute future transitions.
  SetLength(Eastern.Changes,0);
  SetLength(LordHowe.Changes,0);
  Check(ZoneUTC(Eastern,Stamp(3,8,2,30)),Stamp(3,8,7,30),'recurring spring gap');
  Check(ZoneUTC(Eastern,Stamp(11,1,1,30)),Stamp(11,1,5,30),'recurring autumn overlap');
  Check(ZoneUTC(LordHowe,Stamp(10,4,2,15)),Stamp(10,3,15,45),'recurring half-hour gap');
  Check(ZoneUTC(LordHowe,Stamp(4,5,1,45)),Stamp(4,4,14,45),'recurring half-hour overlap');
  Check(ZoneWallTime(LordHowe,Future),Future+39600000,'southern summer in 2100');
  Check(ZoneWallTime(Eastern,Future),Future-18000000,'northern winter in 2100');
  WriteLn('PASS: recurring timezone rules in both hemispheres');
  Eastern.DaylightStart.Kind:=zrJulian;
  Eastern.DaylightStart.DayNumber:=60;
  Future:=DateTimeToUnix(EncodeDateTime(2028,2,29,12,0,0,0))*1000;
  Check(ZoneWallTime(Eastern,Future),Future-18000000,'Julian day 60 skips leap day');
  Eastern.DaylightStart.Kind:=zrDayOfYear;
  Eastern.DaylightStart.DayNumber:=59;
  Check(ZoneWallTime(Eastern,Future),Future-14400000,'zero-based day 59 includes leap day');
  WriteLn('PASS: recurring leap-year day rules');
  if not ReadZone('Pacific/Apia',Apia) then Halt(1);
  SkippedDay:=DateTimeToUnix(EncodeDate(2011,12,30))*1000;
  Check(ZoneWallTime(Apia,SkippedDay+10*3600000),SkippedDay+86400000,'first instant after the date-line change');
  Check(ZoneUTC(Apia,SkippedDay+12*3600000),SkippedDay+22*3600000,'noon on the skipped day');
  WriteLn('PASS: Apia date-line transition');
end.
