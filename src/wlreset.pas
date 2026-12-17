unit wlreset;
{$mode objfpc}{$H+}
interface
uses SysUtils,httpdefs,wldb,wli18n;
function RecoveryRoot(Db:TWLDb;Request:TRequest):string;
function RecoveryEnabled(Db:TWLDb;Request:TRequest):Boolean;
procedure RecoveryPage(Db:TWLDb;Request:TRequest;Response:TResponse);
implementation
uses DateUtils,wlhtml,wllocale,wlshared,wlauth,wlpasswd,wlrevoke,wlattemp;

function RecoveryRoot(Db:TWLDb;Request:TRequest):string;
var Root:string;
begin
  Result:='';
  if (Db=nil) or (GetEnvironmentVariable('WELITE_RESET_MAIL')<>'1') then Exit;
  Root:=GetEnvironmentVariable('ROOT_URL');
  if (Root<>'') and (Root[Length(Root)]='/') then Delete(Root,Length(Root),1);
  if not SameText(Root,'https://'+Request.Host) and
    not (SameText(Root,'http://'+Request.Host) and
      (SameText(Request.Host,'localhost') or SameText(Request.Host,'127.0.0.1'))) then Exit;
  if not SharedStore(Db) then Result:=Root;
end;

function RecoveryEnabled(Db:TWLDb;Request:TRequest):Boolean;
begin
  Result:=(RecoveryRoot(Db,Request)<>'') and not LoginDisabledFlag(Db,'disableForgotPassword');
end;

const
  Schema='CREATE TABLE IF NOT EXISTS _wl_resets(userId TEXT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,'+
    'address TEXT NOT NULL,digest TEXT UNIQUE NOT NULL,credential TEXT NOT NULL,issued INTEGER NOT NULL); '+
    'CREATE TABLE IF NOT EXISTS _wl_reset_mail(id TEXT PRIMARY KEY,recipient TEXT NOT NULL,subject TEXT NOT NULL,'+
    'body TEXT NOT NULL,attempts INTEGER DEFAULT 0,due INTEGER DEFAULT 0,lease TEXT,expires INTEGER NOT NULL); ';
  Eligible='COALESCE(u.loginDisabled,0)=0 AND u.authenticationMethod=''password'' '+
    'AND json_extract(u.services_json,''$.password'') IS NOT NULL ';
  Credential='json_extract(u.services_json,''$.password'')';

function UniqueAddress(const Address:string):string;
begin
  Result:='(SELECT count(*) FROM user_emails WHERE lower(address)=lower('+Address+'))=1';
end;

procedure Issue(Db:TWLDb;Words:TWLTranslator;const Root,Address,Peer:string);
var Rows:TWLRows;Token,Digest,Subject,Body,Sql,Uid,At,Email:string;Stamp:Int64;
begin
  Stamp:=DateTimeToUnix(Now,False);
  if (Length(Address)>254) or (Pos('@',Address)<2) or (Pos(#0,Address)>0) or
    not ReserveLoginAttempt(Db,'reset:'+LowerCase(Address),Peer,Stamp) then Exit;
  Rows:=Db.Query('SELECT u.id,e.address,'+Credential+' FROM users u JOIN user_emails e ON e.userId=u.id '+
    'WHERE '+Eligible+' AND lower(e.address)=lower('+QuotedStr(Address)+') LIMIT 2');
  if Length(Rows)<>1 then Exit;
  Uid:=QuotedStr(Rows[0][0]);
  Email:=QuotedStr(Rows[0][1]);
  Token:=NewAuthToken;
  Digest:=QuotedStr(TokenHash(Db,Token));
  Subject:=StringReplace(Words.Text('email-resetPassword-subject','Reset your password on __siteName__'),'__siteName__','WeLite',[rfReplaceAll]);
  Body:=StringReplace(Words.Text('email-resetPassword-text','__url__'),'__url__',Root+'/reset-password?token='+Token,[rfReplaceAll]);
  Body:=StringReplace(Body,'__user__',Rows[0][1],[rfReplaceAll]);
  At:=IntToStr(Stamp);
  Sql:='BEGIN IMMEDIATE; '+Schema+
    'DELETE FROM _wl_reset_mail WHERE expires<='+At+'; DELETE FROM _wl_resets WHERE issued<='+At+'-259200; '+
    'INSERT INTO _wl_resets SELECT u.id,e.address,'+Digest+','+QuotedStr(HashText(Rows[0][2]))+','+At+
    ' FROM users u JOIN user_emails e ON e.userId=u.id WHERE u.id='+Uid+' AND e.address='+Email+
    ' AND '+UniqueAddress(Email)+' AND '+Eligible+' AND '+Credential+'='+QuotedStr(Rows[0][2])+
    ' ON CONFLICT(userId) DO UPDATE SET address=excluded.address,digest=excluded.digest,'+
    'credential=excluded.credential,issued=excluded.issued WHERE issued<=excluded.issued-60; '+
    'INSERT OR REPLACE INTO _wl_reset_mail(id,recipient,subject,body,expires) SELECT '+Uid+','+Email+','+
    QuotedStr(Subject)+','+QuotedStr(Body)+','+At+'+259200 WHERE changes()=1; COMMIT;';
  if not Db.Exec(Sql) then Db.Exec('ROLLBACK;');
end;

function Redeem(Db:TWLDb;const Token,Password:string):Boolean;
var Rows:TWLRows;Guard,Uid,Email,Sql:string;
begin
  Result:=False;
  if (Length(Token)<>64) or (Pos(#0,Token+Password)>0) or (Length(Password)>512) then Exit;
  Guard:=' FROM _wl_resets r JOIN users u ON r.userId=u.id JOIN user_emails e ON e.userId=u.id '+
    'AND e.address=r.address WHERE '+Eligible+' AND '+UniqueAddress('r.address')+
    ' AND r.digest='+QuotedStr(TokenHash(Db,Token))+' AND unixepoch()-r.issued BETWEEN 0 AND 259199';
  Rows:=Db.Query('SELECT u.id,e.address,'+Credential+',r.credential'+Guard);
  if (Length(Rows)<>1) or (HashText(Rows[0][2])<>Rows[0][3]) then Exit;
  Uid:=QuotedStr(Rows[0][0]);
  Email:=QuotedStr(Rows[0][1]);
  // Check again under the write lock after the expensive password hash.
  Sql:='BEGIN IMMEDIATE; SELECT CASE WHEN NOT EXISTS(SELECT 1'+Guard+' AND u.id='+Uid+
    ' AND e.address='+Email+' AND '+Credential+'='+QuotedStr(Rows[0][2])+') THEN json(''Changed'') END; '+
    'CREATE TABLE IF NOT EXISTS authmeta(hashedToken TEXT PRIMARY KEY REFERENCES login_tokens(hashedToken) ON DELETE CASCADE,'+
    'tenantKey TEXT NOT NULL,credentialRef TEXT NOT NULL,kind TEXT NOT NULL CHECK(kind IN (''web'',''api''))); '+
    RevokeUserTokensSQL(Db,Rows[0][0])+
    'UPDATE users SET services_json=json_set(services_json,''$.password'',json('+QuotedStr(HashMeteorPassword(Password))+
    ')) WHERE id='+Uid+'; UPDATE user_emails SET verified=1 WHERE userId='+Uid+' AND address='+Email+
    '; DELETE FROM _wl_resets WHERE userId='+Uid+'; DELETE FROM _wl_reset_mail WHERE id='+Uid+'; COMMIT;';
  Result:=Db.Exec(Sql);
  if not Result then Db.Exec('ROLLBACK;');
end;

procedure RecoveryPage(Db:TWLDb;Request:TRequest;Response:TResponse);
var Root,Title,Body,Token,Password,Problem:string;Language:TWLLanguage;Words:TWLTranslator;
    Posted,Enforce:Boolean;Minimum:Integer;
begin
  Response.SetCustomHeader('Cache-Control','no-store');
  Response.SetCustomHeader('Referrer-Policy','no-referrer');
  Response.SetCustomHeader('Content-Security-Policy','default-src ''none''; form-action ''self''; frame-ancestors ''none''');
  Root:=RecoveryRoot(Db,Request);
  Posted:=Request.Method='POST';
  if (Root='') or ((Request.PathInfo='/forgot-password') and LoginDisabledFlag(Db,'disableForgotPassword')) or (not Posted and (Request.Method<>'GET')) then
    begin Response.Code:=404;Response.SendContent;Exit;end;
  if Posted and not SameText(Request.GetCustomHeader('Origin'),Root) then
    begin Response.Code:=403;Response.SendContent;Exit;end;
  Language:=ViewerLanguage(Db,Default(TWLSession),Request);
  Words:=TWLTranslator.Create(Language);
  try
    Response.Code:=200;
    if Request.PathInfo='/forgot-password' then
    begin
      Title:=Words.Text('forgot-password','Forgot password');
      if Posted then
      begin
        Issue(Db,Words,Root,Trim(Request.ContentFields.Values['email']),Request.RemoteAddress);
        Body:='<p class="js-email-sent">'+HtmlEncode(Words.Text('email-sent','Email sent'))+'</p>';
      end
      else Body:='<form method="post" action="/forgot-password"><label>'+HtmlEncode(Words.Text('email','Email'))+
        '<input name="email" type="email" required></label><button>'+HtmlEncode(Title)+'</button></form>';
    end
    else
    begin
      Title:=Words.Text('change-password','Change password');
      PasswordPolicy(Db,Minimum,Enforce);
      if not Enforce then Minimum:=6;
      Problem:='';
      Token:=Request.QueryFields.Values['token'];
      if Posted then
      begin
        Token:=Request.ContentFields.Values['token'];
        Password:=Request.ContentFields.Values['password'];
        if Password<>Request.ContentFields.Values['password2'] then Problem:=Words.Text('password-mismatch','Passwords do not match')
        else if Length(UTF8Decode(Password))<Minimum then
          Problem:=StringReplace(Words.Text('password-too-short','Minimum __min__'),'__min__',IntToStr(Minimum),[rfReplaceAll])
        else if Redeem(Db,Token,Password) then
          begin Response.Code:=303;Response.Location:='/sign-in';Response.SendContent;Exit;end
        else Problem:=Words.Text('invalid-credentials','Invalid credentials');
        Response.Code:=400;
      end;
      Body:='<p>'+HtmlEncode(Problem)+'</p><form method="post" action="/reset-password">'+
        '<input type="hidden" name="token" value="'+HtmlAttr(Token)+'"><label>'+HtmlEncode(Words.Text('password','Password'))+
        '<input type="password" name="password" autocomplete="new-password" required></label><label>'+
        HtmlEncode(Words.Text('password-again','Password (again)'))+
        '<input type="password" name="password2" autocomplete="new-password" required></label><button>'+HtmlEncode(Title)+'</button></form>';
    end;
    Response.ContentType:='text/html; charset=utf-8';
    Response.Content:=LanguagePage(Response,Language,Title,'<h1>'+HtmlEncode(Title)+'</h1>'+Body+
      '<a href="/sign-in">'+HtmlEncode(Words.Text('log-in','Sign in'))+'</a>');
    Response.SendContent;
  finally Words.Free;end;
end;
end.
