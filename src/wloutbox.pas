unit wloutbox;
{$mode objfpc}{$H+}
interface
function ShopMailSql(const Id,Recipient,Subject,Body:string):string;
implementation
uses SysUtils;

// Append to the order transaction. The standalone worker only sees committed orders.
function ShopMailSql(const Id,Recipient,Subject,Body:string):string;
begin
  Result:='CREATE TABLE IF NOT EXISTS _wl_shop_mail ('+
    'id TEXT PRIMARY KEY, recipient TEXT NOT NULL, subject TEXT NOT NULL, body TEXT NOT NULL, '+
    'attempts INTEGER NOT NULL DEFAULT 0, due INTEGER DEFAULT 0, lease TEXT); '+
    'INSERT INTO _wl_shop_mail(id,recipient,subject,body) VALUES ('+
    QuotedStr(Id)+','+QuotedStr(Recipient)+','+QuotedStr(Subject)+','+QuotedStr(Body)+'); ';
end;
end.
