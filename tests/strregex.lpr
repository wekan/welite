program strregex;
{$mode objfpc}{$H+}{$CODEPAGE UTF8}
uses SysUtils, wlregex;

procedure ExpectReplacement(const Input, Pattern, Flags, Replacement, Expected: string);
var Output: string;
begin
  if not TemplateRegexReplace(Input, Pattern, Flags, Replacement, Output) then
    raise Exception.Create('Pattern was rejected: '+Pattern);
  if Output<>Expected then raise Exception.Create('Unexpected replacement for '+Pattern+': '+Output);
end;

procedure ExpectFallback(const Input, Pattern, Flags, Replacement: string);
var Output: string;
begin
  if TemplateRegexReplace(Input, Pattern, Flags, Replacement, Output) then
    raise Exception.Create('Expected literal fallback for '+Pattern);
end;

begin
  ExpectReplacement('cat CAT','cat','gi','[$&/$$/$1]','[cat/$/$1] [CAT/$/$1]');
  ExpectReplacement('foo.bar fooXbar','foo\.bar','g','X','X fooXbar');
  ExpectReplacement('a.b[1] aXb[1]','\Qa.b[1]\E','g','X','X aXb[1]');
  ExpectReplacement('a.b$','^\Qa.b$\E$','','X','X');
  ExpectReplacement('a.b$','\Qa.b$','','X','X');
  ExpectReplacement('cat','ca\Q\Et','','X','X');
  ExpectReplacement('a'+#9+'b'+#9+'c','\t','g',' ','a b c');
  ExpectReplacement('a'+#13+#10+'b'+#10+'c','\r\n','',' / ','a / b'+#10+'c');
  ExpectReplacement('a'+#11+#12+'b','\v\f','','X','aXb');
  ExpectReplacement('a.b aXb','a\x2eb','g','X','X aXb');
  ExpectReplacement('café','\xE9','','X','cafX');
  ExpectReplacement('猫😀猫','\x{732b}','g','X','X😀X');
  ExpectReplacement('猫😀猫','\x{1F600}','','X','猫X猫');
  ExpectFallback('cat','\x{D800}','','X');
  ExpectFallback('cat','\x{110000}','','X');
  ExpectReplacement('a'+#0+'b','\x00','','X','aXb');
  if ParamStr(1)='portable' then ExpectFallback('a','\xG0','','X');
  ExpectReplacement('scat'+#10+'cat'+#10+'CAT','^cat$','gim','[$&]','scat'+#10+'[cat]'+#10+'[CAT]');
  ExpectReplacement('a'+#10+#10+'b','^$','gm','X','a'+#10+'X'+#10+'b');
  ExpectReplacement('a'+#10,'^','gm','X','Xa'+#10+'X');
  ExpectReplacement('a'+#10,'$','gm','X','aX'+#10+'X');
  ExpectReplacement('cat'+#10,'cat$','','X','cat'+#10);
  ExpectReplacement('cat'+#10+'cat','\Acat','gm','X','X'+#10+'cat');
  ExpectReplacement('cat'+#10+'cat','cat\z','gm','X','cat'+#10+'X');
  ExpectReplacement('cat'+#10,'cat\z','m','X','cat'+#10);
  ExpectReplacement('cat','\Acat\z','m','X','X');
  ExpectReplacement('','\A\z','gm','X','X');
  ExpectReplacement('','^$','g','X','X');
  ExpectReplacement('å猫','','g','X','XåX猫X');
  ExpectReplacement('å猫😀','.','g','[$&]','[å][猫][😀]');
  ExpectReplacement('猫1a2','\d','g','$'+#96+'|$&|$'+#39,'猫猫|1|a2a猫1a|2|');
  if ParamStr(1)<>'portable' then
    ExpectReplacement('abc','(b)','','$'+#96+'|$1|$'+#39,'aa|b|cc');
  ExpectReplacement('猫1a2','\d','g','X','猫XaX');
  ExpectReplacement('猫123a45','\d+','g','X','猫XaX');
  ExpectReplacement('1 12345 67','\d{2,4}','g','X','1 X5 X');
  ExpectReplacement('12345','\d+?','g','X','XXXXX');
  ExpectReplacement('12345','\d{2,4}?','g','X','XX5');
  ExpectReplacement('12','\d*?','g','X','X1X2X');
  ExpectReplacement('12','\d??','g','X','X1X2X');
  ExpectReplacement('猫😀','.+?','g','X','XX');
  ExpectReplacement('1 12345 67','\d{2}','g','X','1 XX5 X');
  ExpectReplacement('1 12345 67','\d{2,}','g','X','1 X X');
  ExpectReplacement('猫😀é','.{2}','g','X','Xé');
  ExpectReplacement('ab','[a-z]{0}','g','X','XaXbX');
  ExpectReplacement('猫ab CD٣ef','[a-z]+','gi','X','猫X X٣X');
  ExpectReplacement('猫😀'+#10+'cat','.+','g','X','X'+#10+'X');
  ExpectReplacement('12a34','\d*','g','X','XaX');
  ExpectReplacement('12a','\d?','g','X','XXaX');
  ExpectReplacement('猫','\d*','g','X','X猫X');
  ExpectReplacement('猫1aZ-2','[a-z]','gi','X','猫1XX-2');
  ExpectReplacement('猫1aZ-2','[^0-9]','g','X','X1XXX2');
  ExpectReplacement('a-b','[-a]','g','X','XXb');
  ExpectReplacement('a-b','[a-]','g','X','XXb');
  ExpectReplacement('猫12-aBC','[\d-]+','g','X','猫XaBC');
  ExpectReplacement('猫12-aBC','[^\dA-Z]+','gi','X','X12XaBC');
  ExpectReplacement('猫1a2','[\D]','g','X','X1X2');
  ExpectReplacement('a]^-b','[\]\^\-]+','g','X','aXb');
  ExpectReplacement('a'+#8+#9+#10+'b','[\b\s]+','g','X','aXb');
  ExpectFallback('abc','[a-\d]','','X');
  ExpectReplacement('猫ABCabc!','[\x41-\x{43}]','gi','X','猫XXXXXX!');
  ExpectReplacement('a]-z','[\x5d\x2d]+','g','X','aXz');
  if ParamStr(1)='portable' then ExpectFallback('a','[\xG0]','','X');
  ExpectFallback('abc','[z-a]','','X');
  ExpectReplacement('猫12'+#10+'123'+#10+'45','^\d{2}$','gm','X','猫12'+#10+'123'+#10+'X');
  ExpectReplacement('12'+#10+'3','^\d+?$','gm','X','X'+#10+'X');
  ExpectReplacement('a'+#10+'é!','^.{1,2}$','ms','X','X'+#10+'é!');
  ExpectReplacement(#10+'a','^.*?$','gms','X','X'+#10+'X');
  ExpectReplacement('猫'+StringOfChar('1',9999),'^\d+','g','X','猫'+StringOfChar('1',9999));
  ExpectReplacement('猫12'+#10+'é34'+#10+'56','^\d+','gm','X','猫12'+#10+'é34'+#10+'X');
  ExpectReplacement('12'+#10+'34','\A\d+','gm','X','X'+#10+'34');
  ExpectReplacement('12'+#10+'34','\d+?\z','gm','X','12'+#10+'X');
  ExpectReplacement('12'+#10+'34','\A\d+\z','gm','X','12'+#10+'34');
  ExpectReplacement('１２34','\A.{4}\z','gm','X','X');
  ExpectReplacement('猫1a2','\D','g','X','X1X2');
  ExpectReplacement('猫1_a','\w','g','X','猫XXX');
  ExpectReplacement('猫1_a','\W','g','X','X1_a');
  ExpectReplacement('a'+#9+#11+' b','\s','g','X','aX'+#11+'Xb');
  ExpectReplacement('猫 a','\S','g','X','X X');
  ExpectReplacement(#10+'猫'+#10+'.','.','g','X',#10+'X'+#10+'X');
  ExpectReplacement('猫'+#10,'.','gs','X','XX');
  ExpectReplacement('','.','g','X','');
  ExpectReplacement('å猫','','','X','Xå猫');
  ExpectReplacement('','','g','X','X');
  ExpectReplacement('cat cats _cat cat!','\bcat\b','g','X','X cats _cat X!');
  ExpectReplacement('échat 猫chat','\bchat\b','g','X','éX 猫X');
  ExpectReplacement('ab','\b','g','X','XabX');
  ExpectReplacement('ab','\B','g','X','aXb');
  ExpectReplacement('cat scat catfish','\Bcat','g','X','cat sX catfish');
  ExpectReplacement('cat scat catfish','cat\B','g','X','cat scat Xfish');
  ExpectReplacement('','\B','g','X','X');
  ExpectReplacement('cat'+#10+'cat','^\bcat\b$','gm','X','X'+#10+'X');
  ExpectFallback('cat','cat','z','X');
  ExpectFallback('cat','[','','X');
  ExpectFallback(StringOfChar('a',10000),'a','g',StringOfChar('x',200));
  if ParamStr(1)='portable' then ExpectFallback('ab','a.','','X');
  Writeln('PASS: bounded String Template replacement and anchor behavior');
end.
