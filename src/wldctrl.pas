unit wldctrl;
{$mode objfpc}{$H+}
interface
uses Classes, SysUtils, Process;

type
  TServerState = (ssStopped, ssStarting, ssReady, ssStopping, ssFailed);
  TLocalServer = class
  private
    Child: TProcess;
    Instance: string;
    Deadline, NextProbe: QWord;
    RestartPending, Forced: Boolean;
    FState: TServerState;
    FLog, FURL, FPort, FDirectory: string;
    procedure Append(const S: string);
    procedure Drain;
    function Healthy: Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    function SetPort(const Value:string):Boolean;
    function Connected:Boolean;
    property PortNumber:string read FPort;
    procedure Start;
    procedure Stop;
    procedure Restart;
    procedure Poll;
    property State: TServerState read FState;
    property Log: string read FLog;
    property URL: string read FURL;
    property Directory: string read FDirectory;
  end;

implementation
uses fphttpclient, wltmp;

constructor TLocalServer.Create;

begin
  inherited Create;
  FDirectory := GetEnvironmentVariable('WELITE_DATA');
  if FDirectory='' then
  begin
    {$IFDEF DARWIN}
    FDirectory := GetUserDir+'Library/Application Support/WeLite';
    {$ELSE}
    {$IFDEF WINDOWS}
    FDirectory := GetEnvironmentVariable('LOCALAPPDATA');
    {$ELSE}
    FDirectory := GetEnvironmentVariable('XDG_DATA_HOME');
    if FDirectory='' then FDirectory := GetUserDir+'.local/share';
    {$ENDIF}
    if FDirectory='' then FDirectory := GetUserDir;
    FDirectory := IncludeTrailingPathDelimiter(FDirectory)+'WeLite';
    {$ENDIF}
  end;
  FDirectory := ExpandFileName(FDirectory);
  if not SetPort(GetEnvironmentVariable('WELITE_PORT')) then SetPort('5500');
end;

function TLocalServer.Connected:Boolean;
begin
  Result:=(FState=ssReady) and Assigned(Child) and Child.Running and Healthy;
end;

function TLocalServer.SetPort(const Value:string):Boolean;
var I,Number:Integer;
begin
  Result:=False;
  if Assigned(Child) or (Length(Value)<1) or (Length(Value)>5) then Exit;
  for I:=1 to Length(Value) do if not (Value[I] in ['0'..'9']) then Exit;
  Number:=StrToIntDef(Value,0);
  if (Number<1) or (Number>65535) then Exit;
  Result:=True;
  FPort:=IntToStr(Number);
  FURL := 'http://127.0.0.1:'+FPort;
end;

procedure TLocalServer.Append(const S: string);
begin
  FLog := FLog+S;
  if Length(FLog)>32768 then Delete(FLog,1,Length(FLog)-32768);
end;

procedure TLocalServer.Drain;
var Buf: array[0..4095] of Char; N,I: Integer; S: string;
begin
  for I:=1 to 16 do
  begin
    if Child.Output.NumBytesAvailable=0 then Break;
    N := Child.Output.Read(Buf,SizeOf(Buf));
    if N<=0 then Break;
    SetString(S,PChar(@Buf),N);
    Append(S);
  end;
end;

procedure TLocalServer.Start;
var Id: TGUID; I: Integer; Entry,Key: string;
begin
  if Assigned(Child) then Exit;
  Forced := False;
  RestartPending := False;
  try
    if not WLForceDirectories(FDirectory) then raise Exception.Create(FDirectory);
    if CreateGUID(Id)<>0 then RaiseLastOSError;
    Instance := GUIDToString(Id);
    Child := TProcess.Create(nil);
    Child.Executable := ExtractFilePath(ExpandFileName(ParamStr(0)))+'wcurrent.exe';
    Child.CurrentDirectory := FDirectory;
    Child.Parameters.Add('--desktop-child');
    Child.Options := [poUsePipes,poStderrToOutPut,poNoConsole];
    for I:=1 to GetEnvironmentVariableCount do
    begin
      Entry := GetEnvironmentString(I);
      Key := UpperCase(Copy(Entry,1,Pos('=',Entry)-1));
      if (Key<>'WELITE_DATA') and (Key<>'WELITE_ADDRESS') and
         (Key<>'WELITE_PORT') and (Key<>'WELITE_DESKTOP_ID') then
        Child.Environment.Add(Entry);
    end;
    Child.Environment.Add('WELITE_ADDRESS=127.0.0.1');
    Child.Environment.Add('WELITE_DATA='+FDirectory);
    Child.Environment.Add('WELITE_PORT='+FPort);
    Child.Environment.Add('WELITE_DESKTOP_ID='+Instance);
    Child.Execute;
    FState := ssStarting;
    Deadline := GetTickCount64+30000;
    NextProbe := 0;
  except
    on E: Exception do
    begin
      Append(E.Message+LineEnding);
      FreeAndNil(Child);
      FState := ssFailed;
    end;
  end;
end;

function TLocalServer.Healthy: Boolean;
var Client: TFPHTTPClient;
begin
  Result := False;
  Client := TFPHTTPClient.Create(nil);
  try
    try
      // FPC 3.2.2 on Darwin times out on loopback with a custom connect timeout.
      {$IFNDEF DARWIN}Client.ConnectTimeout := 150;{$ENDIF}
      Client.IOTimeout := 200;
      Client.AllowRedirect := False;
      Client.HTTPMethod('HEAD',FURL+'/healthz',nil,[200]);
      Result := (Client.ResponseStatusCode=200) and
        (Client.GetHeader(Client.ResponseHeaders,'X-WeLite-Instance')=Instance);
    except
      on Exception do Result := False;
    end;
  finally Client.Free end;
end;

procedure TLocalServer.Stop;
begin
  RestartPending := False;
  if not Assigned(Child) or (FState=ssStopping) then Exit;
  FState := ssStopping;
  Deadline := GetTickCount64+5000;
  Child.CloseInput;
end;

procedure TLocalServer.Restart;
begin
  if not Assigned(Child) then Start
  else begin Stop; RestartPending := True end;
end;

procedure TLocalServer.Poll;
begin
  if not Assigned(Child) then Exit;
  Drain;
  if not Child.Running then
  begin
    Drain;
    if (FState=ssStopping) and not Forced and (Child.ExitStatus=0) then
      FState := ssStopped
    else begin FState := ssFailed; Append('Exit '+IntToStr(Child.ExitStatus)+LineEnding) end;
    FreeAndNil(Child);
    if RestartPending and (FState=ssStopped) then Start;
    Exit;
  end;
  if FState=ssStopping then
  begin
    if GetTickCount64>=Deadline then
    begin
      Forced := True;
      Child.Terminate(1);
      Deadline := GetTickCount64+5000;
    end;
    Exit;
  end;
  if GetTickCount64<NextProbe then Exit;
  if Healthy then
  begin
    FState := ssReady;
    NextProbe := GetTickCount64+2000;
    Deadline := NextProbe+30000;
  end
  else if GetTickCount64>=Deadline then
  begin
    Append(FURL+'/healthz timeout'+LineEnding);
    Forced := True;
    Stop;
  end
  else begin FState := ssStarting; NextProbe := GetTickCount64+350 end;
end;

destructor TLocalServer.Destroy;
begin
  Stop;
  if Assigned(Child) then
  begin
    if not Child.WaitOnExit(5000) then Child.Terminate(1);
    Child.Free;
  end;
  inherited Destroy;
end;
end.
