unit wlattemp;
{$mode objfpc}{$H+}
interface
uses SysUtils,wldb,wlcrypt;
const AttemptDDL='CREATE TABLE _wl_attempt(bucket TEXT PRIMARY KEY,started INTEGER NOT NULL CHECK(started>=0),attempts INTEGER NOT NULL CHECK(attempts BETWEEN 1 AND 300)) STRICT';
// Reserve before credential verification. Caller supplies trusted server Unix time
// and the socket peer, never forwarded headers or a client-supplied timestamp.
// Successes also consume attempts; no account-existence or success reset oracle.
function ReserveLoginAttempt(Db:TWLDb;const Username,Peer:string;NowSeconds:Int64):Boolean;
// Both authenticated search routes use one allowance per tenant user.
function ReserveUserSearch(Db:TWLDb;const UserId:string;NowSeconds:Int64):Boolean;
implementation

// A backwards clock cannot mint another allowance. The NOT NULL constraint
// rejects the entire reservation when any bucket is exhausted.
function Bucket(const Key,At:string;Limit,Seconds:Integer):string;
var Expired:string;
begin
  Expired:=At+'-_wl_attempt.started>='+IntToStr(Seconds);
  Result:='INSERT INTO _wl_attempt(bucket,started,attempts) VALUES('+QuotedStr(Key)+','+At+',1) '+
    'ON CONFLICT(bucket) DO UPDATE SET attempts=CASE WHEN '+At+'<_wl_attempt.started THEN NULL '+
    'WHEN '+Expired+' THEN 1 WHEN _wl_attempt.attempts<'+IntToStr(Limit)+
    ' THEN _wl_attempt.attempts+1 ELSE NULL END,started=CASE WHEN '+Expired+' THEN '+At+' ELSE _wl_attempt.started END; ';
end;

function Reserve(Db:TWLDb;const Sql,At:string):Boolean;
var Rows:TWLRows;
begin
  Result:=False;
  try
    if not Db.Exec(StringReplace(AttemptDDL,'CREATE TABLE ','CREATE TABLE IF NOT EXISTS ',[])) then Exit;
    Rows:=Db.Query('SELECT type,sql FROM sqlite_master WHERE name=''_wl_attempt'';');
    if (Length(Rows)<>1) or (Rows[0][0]<>'table') or (Rows[0][1]<>AttemptDDL) then Exit;
    Result:=Db.Exec('BEGIN IMMEDIATE; '+Sql+'DELETE FROM _wl_attempt WHERE '+At+
      '-started>=CASE WHEN bucket GLOB ''search:*'' THEN 10 ELSE 300 END; COMMIT;');
    if not Result then Db.Exec('ROLLBACK;');
  except Db.Exec('ROLLBACK;');Result:=False;end;
end;

function ReserveLoginAttempt(Db:TWLDb;const Username,Peer:string;NowSeconds:Int64):Boolean;
var At:string;
begin
  if (NowSeconds<0) or (Username='') or (Length(Username)>4096) or (Peer='') or (Length(Peer)>256) then Exit(False);
  At:=IntToStr(NowSeconds);
  Result:=Reserve(Db,Bucket('tenant',At,300,300)+Bucket('peer:'+Sha256Hex(Peer),At,30,300)+
    Bucket('account:'+Sha256Hex(Username),At,5,300),At);
end;

function ReserveUserSearch(Db:TWLDb;const UserId:string;NowSeconds:Int64):Boolean;
var At:string;
begin
  if (NowSeconds<0) or (UserId='') then Exit(False);
  At:=IntToStr(NowSeconds);
  Result:=Reserve(Db,Bucket('search:'+Sha256Hex(UserId),At,20,10),At);
end;
end.
