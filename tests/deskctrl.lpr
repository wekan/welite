program deskctrl;
{$mode objfpc}{$H+}
uses {$IFDEF UNIX}cthreads,{$ENDIF} SysUtils, wldctrl;
var Server: TLocalServer;
procedure AwaitState(Target: TServerState);
var Deadline: QWord;
begin
  Deadline:=GetTickCount64+10000;
  repeat
    Sleep(50);
    Server.Poll;
    if Server.State=Target then Exit;
  until (Server.State=ssFailed) or (GetTickCount64>=Deadline);
  raise Exception.Create('Unexpected state '+IntToStr(Ord(Server.State))+LineEnding+Server.Log);
end;
begin
  if GetEnvironmentVariable('WELITE_DATA')='' then Halt(2);
  Server:=TLocalServer.Create;
  try
    if Server.SetPort('0') or Server.SetPort('65536') or Server.SetPort('$FF') or
       Server.SetPort('12x') or Server.SetPort('') then Halt(3);
    if not Server.SetPort('65535') or (Server.URL<>'http://127.0.0.1:65535') then Halt(4);
    if not Server.SetPort(GetEnvironmentVariable('WELITE_PORT')) then Halt(5);
    Server.Start;
    if Server.SetPort('5501') then Halt(6);
    if ParamStr(1)='--occupied' then AwaitState(ssFailed)
    else
    begin
      AwaitState(ssReady);
      Server.Restart;
      AwaitState(ssReady);
      Server.Stop;
      AwaitState(ssStopped);
      Write(Server.Log);
    end;
  finally Server.Free end;
end.
