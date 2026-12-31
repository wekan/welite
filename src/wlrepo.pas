unit wlrepo;
{$mode objfpc}{$H+}
interface
uses fpjson;
procedure RepositoryProfiles(Issues:TJSONArray; const Kind,Origin,Header:string);
function RepositoryGet(const Url,Header:string; out Body:string):Boolean;
function DownloadRepositoryAsset(const Kind,Url:string;out Body:string):Boolean;
function RepositoryAssetHost(const Kind,Url:string;Redirect:Boolean):string;
implementation
uses SysUtils,ctypes,wldynlib,jsonparser,wlwhurl,StrUtils;

function RepositoryAssetHost(const Kind,Url:string;Redirect:Boolean):string;
var Host,Path:string; I:Integer; C:Char;
begin
  Result:='';
  if not StartsStr('https://',Url) or (Length(Url)>8192) or (Pos('#',Url)>0) or
     (not Redirect and (Pos('?',Url)>0)) then Exit;
  for C in Url do if (Ord(C)<=32) or (Ord(C)>=127) or (C=#92) then Exit;
  I:=PosEx('/',Url,9);
  if I=0 then Exit;
  Host:=Copy(Url,9,I-9);
  Path:=Copy(Url,I,MaxInt);
  I:=Pos('?',Path);
  if I>0 then SetLength(Path,I-1);
  if (Pos('..',Path)>0) or (Pos('%2e',LowerCase(Path))>0) then Exit;
  case Kind of
    'github':
      if ((Host='github.com') and (StartsStr('/user-attachments/assets/',Path) or StartsStr('/user-attachments/files/',Path))) or
        MatchStr(Host,['user-images.githubusercontent.com','private-user-images.githubusercontent.com']) or
        (Redirect and MatchStr(Host,['objects.githubusercontent.com','github-production-user-asset-6210df.s3.amazonaws.com',
          'github-production-user-asset-6210df.s3.us-east-1.amazonaws.com','github-production-repository-file-5c1aeb.s3.amazonaws.com'])) then Result:=Host;
    'gitlab': if (Host='gitlab.com') and (Pos('/uploads/',Path)>0) then Result:=Host;
    'forgejo','gitea': if (Host=IfThen(Kind='forgejo','codeberg.org','gitea.com')) and StartsStr('/attachments/',Path) then Result:=Host;
  end;
end;

type PResponse=^TResponse;
  TResponse=record
    Data:string;
    Limit:SizeUInt;
  end;

function Receive(Data:Pointer; Size,Count:SizeUInt; Target:PResponse):SizeUInt;cdecl;
var Old:SizeUInt;
begin
  Result:=0;
  Old:=Length(Target^.Data);
  if (Size=0) or (Count>(Target^.Limit-Old) div Size) then Exit;
  Result:=Size*Count;
  SetLength(Target^.Data,Old+Result);
  if Result>0 then Move(Data^,Target^.Data[Old+1],Result);
end;

// libcurl's default peer and hostname verification remain enabled. Do not
// follow redirects or pass the token to an external command.
function RepositoryRequest(const Url,Header,Pin:string; out Body,Next:string):Boolean;
const
  {$ifdef darwin}LibraryName='/usr/lib/libcurl.dylib';{$else}
  {$ifdef windows}LibraryName='libcurl.dll';{$else}LibraryName='libcurl.so.4';{$endif}{$endif}
  OptUrl=10002; OptHeaders=10023; OptWrite=20011; OptData=10001;
  OptCAInfo=10065; OptTimeout=13; OptAgent=10018; OptNoSignal=99; ResponseCode=$200002;
var Lib:TLibHandle; Client,Headers,Hosts:Pointer; Buffer:TResponse; Location,Media:PChar; Status:clong; CAFile:string;
    Init:function:Pointer;cdecl;
    Cleanup:procedure(H:Pointer);cdecl;
    AppendHeader:function(H:Pointer; S:PChar):Pointer;cdecl;
    FreeHeaders:procedure(H:Pointer);cdecl;
    SetOpt:function(H:Pointer; Opt:cint):cint;cdecl;varargs;
    GetInfo:function(H:Pointer; Info:cint):cint;cdecl;varargs;
    Perform:function(H:Pointer):cint;cdecl;
begin
  Body:=''; Next:=''; Result:=False;
  Buffer.Limit:=4194304;
  if Pin<>'' then Buffer.Limit:=10*1024*1024;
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
    Hosts:=nil;
    try
      if Pin<>'' then
      begin
        Hosts:=AppendHeader(nil,PChar(Pin));
        // CURLOPT_RESOLVE pins the checked address. Disable proxy DNS.
        if (Hosts=nil) or (SetOpt(Client,10203,Hosts)<>0) or
          (SetOpt(Client,10004,PChar(''))<>0) then Exit;
      end;
      CAFile:=GetEnvironmentVariable('SSL_CERT_FILE');
      if (CAFile<>'') and (SetOpt(Client,OptCAInfo,PChar(CAFile))<>0) then Exit;
      Status:=0;
      Result:=(Headers<>nil) and (SetOpt(Client,OptUrl,PChar(Url))=0) and
        (SetOpt(Client,OptAgent,PChar('WeKan'))=0) and (SetOpt(Client,OptHeaders,Headers)=0) and
        (SetOpt(Client,OptTimeout,clong(15))=0) and (SetOpt(Client,OptNoSignal,clong(1))=0) and
        (SetOpt(Client,OptWrite,@Receive)=0) and (SetOpt(Client,OptData,@Buffer)=0) and
        (Perform(Client)=0) and (GetInfo(Client,ResponseCode,@Status)=0);
      if not Result then Exit;
      Result:=Status=200;
      if Pin<>'' then
      begin
        Location:=nil;
        Media:=nil;
        if (Status>=300) and (Status<400) and (GetInfo(Client,$10001F,@Location)=0) and (Location<>nil) then Next:=Location;
        if (GetInfo(Client,$100012,@Media)=0) and (Media<>nil) and StartsText('text/html',Media) then Result:=False;
      end;
      if Result then Body:=Buffer.Data;
    finally Cleanup(Client); FreeHeaders(Headers); FreeHeaders(Hosts); end;
  finally UnloadLibrary(Lib); end;
end;

function RepositoryGet(const Url,Header:string;out Body:string):Boolean;
var Next:string;
begin
  Result:=RepositoryRequest(Url,Header,'',Body,Next);
end;

function DownloadRepositoryAsset(const Kind,Url:string;out Body:string):Boolean;
var Target,Next,Host,Address:string; Hop:Integer;
begin
  Result:=False;
  Target:=Url;
  for Hop:=0 to 4 do
  begin
    Host:=RepositoryAssetHost(Kind,Target,Hop>0);
    if Host='' then Exit;
    Address:=PublicDownloadAddress(Host);
    if Address='' then Exit;
    if RepositoryRequest(Target,'Accept: */*',Host+':443:'+Address,Body,Next) then Exit(True);
    if Next='' then Exit;
    Target:=Next;
  end;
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
