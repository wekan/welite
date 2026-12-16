unit wlrepo;
{$mode objfpc}{$H+}
interface
uses fpjson;
procedure RepositoryProfiles(Issues:TJSONArray; const Kind,Origin,Header:string);
function RepositoryGet(const Url,Header:string; out Body:string):Boolean;
implementation
uses SysUtils,ctypes,Dynlibs,jsonparser;

function Receive(Data:Pointer; Size,Count:SizeUInt; Target:PAnsiString):SizeUInt;cdecl;
var Old:SizeUInt;
begin
  Result:=0;
  Old:=Length(Target^);
  if (Size=0) or (Count>(4194304-Old) div Size) then Exit;
  Result:=Size*Count;
  SetLength(Target^,Old+Result);
  if Result>0 then Move(Data^,Target^[Old+1],Result);
end;

// libcurl's default peer and hostname verification remain enabled. Do not
// follow redirects or pass the token to an external command.
function RepositoryGet(const Url,Header:string; out Body:string):Boolean;
const
  {$ifdef darwin}LibraryName='/usr/lib/libcurl.dylib';{$else}
  {$ifdef windows}LibraryName='libcurl.dll';{$else}LibraryName='libcurl.so.4';{$endif}{$endif}
  OptUrl=10002; OptHeaders=10023; OptWrite=20011; OptData=10001;
  OptCAInfo=10065; OptTimeout=13; OptAgent=10018; OptNoSignal=99; ResponseCode=$200002;
var Lib:TLibHandle; Client,Headers:Pointer; Status:clong; CAFile:string;
    Init:function:Pointer;cdecl;
    Cleanup:procedure(H:Pointer);cdecl;
    AppendHeader:function(H:Pointer; S:PChar):Pointer;cdecl;
    FreeHeaders:procedure(H:Pointer);cdecl;
    SetOpt:function(H:Pointer; Opt:cint):cint;cdecl;varargs;
    GetInfo:function(H:Pointer; Info:cint):cint;cdecl;varargs;
    Perform:function(H:Pointer):cint;cdecl;
begin
  Body:=''; Result:=False;
  if (Copy(Url,1,8)<>'https://') or (Pos(#0,Header)>0) or (Pos(#10,Header)>0) or (Pos(#13,Header)>0) then Exit;
  Lib:=LoadLibrary(LibraryName);
  if Lib=NilHandle then Exit;
  try
    Pointer(Init):=GetProcedureAddress(Lib,'curl_easy_init');
    Pointer(Cleanup):=GetProcedureAddress(Lib,'curl_easy_cleanup');
    Pointer(AppendHeader):=GetProcedureAddress(Lib,'curl_slist_append');
    Pointer(FreeHeaders):=GetProcedureAddress(Lib,'curl_slist_free_all');
    Pointer(SetOpt):=GetProcedureAddress(Lib,'curl_easy_setopt');
    Pointer(GetInfo):=GetProcedureAddress(Lib,'curl_easy_getinfo');
    Pointer(Perform):=GetProcedureAddress(Lib,'curl_easy_perform');
    if not (Assigned(Init) and Assigned(Cleanup) and Assigned(AppendHeader) and
      Assigned(FreeHeaders) and Assigned(SetOpt) and Assigned(GetInfo) and Assigned(Perform)) then Exit;
    Client:=Init();
    if Client=nil then Exit;
    Headers:=AppendHeader(nil,PChar(Header));
    try
      CAFile:=GetEnvironmentVariable('SSL_CERT_FILE');
      if (CAFile<>'') and (SetOpt(Client,OptCAInfo,PChar(CAFile))<>0) then Exit;
      Status:=0;
      Result:=(Headers<>nil) and (SetOpt(Client,OptUrl,PChar(Url))=0) and
        (SetOpt(Client,OptAgent,PChar('WeKan'))=0) and (SetOpt(Client,OptHeaders,Headers)=0) and
        (SetOpt(Client,OptTimeout,clong(15))=0) and (SetOpt(Client,OptNoSignal,clong(1))=0) and
        (SetOpt(Client,OptWrite,@Receive)=0) and (SetOpt(Client,OptData,@Body)=0) and
        (Perform(Client)=0) and (GetInfo(Client,ResponseCode,@Status)=0) and (Status=200);
    finally Cleanup(Client); FreeHeaders(Headers); end;
  finally UnloadLibrary(Lib); end;
end;

function ProfileAddress(const Url,Header,UserId:string; Gitlab:Boolean):string;
var Body:string; Data:TJSONData; Profile:TJSONObject;
begin
  Result:='';
  if not RepositoryGet(Url,Header,Body) then Exit;
  try Data:=GetJSON(Body); except Exit; end;
  try
    if not (Data is TJSONObject) then Exit;
    Profile:=TJSONObject(Data);
    if (Profile.Find('id')=nil) or (Profile.Find('id').AsJSON<>UserId) or
      Profile.Get('bot',False) or (Profile.Get('type','')='Bot') or
      Profile.Get('prohibit_login',False) or not Profile.Get('active',True) then Exit;
    if Gitlab then Result:=Profile.Get('public_email','') else Result:=Profile.Get('email','');
    if Length(Result)>320 then Result:='';
  finally Data.Free; end;
end;

procedure RepositoryProfiles(Issues:TJSONArray; const Kind,Origin,Header:string);
var Cache,Issue,Person:TJSONObject;
    People,Emails:TJSONArray;
    I,J,K:Integer;
    UserId,Login,Path,Key,Email:string;
    Start:QWord;
begin
  Cache:=TJSONObject.Create;
  Start:=GetTickCount64;
  try
    for I:=0 to Issues.Count-1 do
    begin
      if not (Issues.Items[I] is TJSONObject) then Continue;
      Issue:=Issues.Objects[I];
      Issue.Delete('syncAssigneeEmails');
      if not (Issue.Find('assignees') is TJSONArray) or
        (Issue.Find('pull_request') is TJSONObject) or (Issue.Get('state','')='closed') or
        ((Kind='gitlab') and Issue.Get('confidential',True)) then Continue;
      People:=Issue.Arrays['assignees'];
      if People.Count>100 then Continue;
      Emails:=TJSONArray.Create;
      Issue.Add('syncAssigneeEmails',Emails);
      for J:=0 to People.Count-1 do
      begin
        Emails.Add('');
        if not (People.Items[J] is TJSONObject) then Continue;
        Person:=People.Objects[J];
        if Person.Find('id')=nil then Continue;
        UserId:=Person.Find('id').AsJSON;
        if (Length(UserId)>16) or (StrToInt64Def(UserId,0)<1) or
          (IntToStr(StrToInt64Def(UserId,0))<>UserId) then Continue;
        if Kind='github' then Path:='/user/'+UserId
        else if Kind='gitlab' then Path:='/api/v4/users/'+UserId
        else
        begin
          Login:=Person.Get('login','');
          if (Login='') or (Length(Login)>100) or (Login[1] in ['.','-']) then Continue;
          for K:=1 to Length(Login) do
            if not (Login[K] in ['a'..'z','A'..'Z','0'..'9','-','_','.']) then
            begin Login:=''; Break; end;
          if Login='' then Continue;
          Path:='/api/v1/users/'+Login;
        end;
        Key:=Path+'#'+UserId;
        if Cache.Find(Key)=nil then
        begin
          if (Cache.Count>=100) or (GetTickCount64-Start>=20000) then Continue;
          Email:=ProfileAddress(Origin+Path,Header,UserId,Kind='gitlab');
          Cache.Add(Key,Email);
        end;
        Emails.Strings[J]:=Cache.Strings[Key];
      end;
    end;
  finally Cache.Free; end;
end;
end.
