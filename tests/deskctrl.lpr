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
    Server.Start;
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
