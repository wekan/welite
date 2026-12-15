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

var Eastern:TWLZone;
begin
  if not ReadZone('America/New_York',Eastern) then Halt(1);
  Check(ZoneWallTime(Eastern,Stamp(3,8,6,59)),Stamp(3,8,1,59),'before the spring transition');
  Check(ZoneWallTime(Eastern,Stamp(3,8,7,0)),Stamp(3,8,3,0),'after the spring transition');
  Check(ZoneUTC(Eastern,Stamp(3,8,2,30)),Stamp(3,8,7,30),'skipped local time');
  Check(ZoneUTC(Eastern,Stamp(11,1,1,30)),Stamp(11,1,5,30),'first occurrence of repeated time');
  Check(ZoneWallTime(Eastern,Stamp(11,1,6,30)),Stamp(11,1,1,30),'second occurrence of repeated time');
  WriteLn('PASS: New York daylight-saving transitions');
end.
