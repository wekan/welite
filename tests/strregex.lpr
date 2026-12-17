program strregex;
{$mode objfpc}{$H+}{$CODEPAGE UTF8}
uses SysUtils, wlregex;

function RepeatUTF8(const Atom:string; Count:Integer):string;
var Index:Integer;
begin
  Result:='';
  for Index:=1 to Count do Result:=Result+Atom;
end;

procedure ExpectReplacement(const Input, Pattern, Flags, Replacement, Expected: string);
var Output: string;
begin
  if not TemplateRegexReplace(Input, Pattern, Flags, Replacement, Output) then
    raise Exception.Create('Pattern was rejected for input length '+IntToStr(Length(Input))+': '+Pattern);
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
  ExpectReplacement('a猫犬b','[猫犬]+','g','X','aXb');
  ExpectReplacement('a😀😁🙂b','[\x{1F600}-\x{1F601}]+','g','X','aX🙂b');
  ExpectReplacement('aéêë😀','[^é-ë]+','g','X','XéêëX');
  ExpectReplacement('é猫1a','[é\D]','g','X','XX1X');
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
  ExpectReplacement('cats dog CAT','cat|dog','gi','X','Xs X X');
  ExpectReplacement('cats cat','cat|cats','g','<$&>','<cat>s <cat>');
  ExpectReplacement('cats cat','cats|cat','g','<$&>','<cats> <cat>');
  ExpectReplacement('猫犬猫','犬|猫','','X','X犬猫');
  ExpectReplacement('a|b c','a\|b|c','g','X','X X');
  ExpectReplacement('a|b c','\Qa|b\E|c','g','X','X X');
  ExpectReplacement('cat cater dog','^cat|dog$','g','X','X cater X');
  ExpectReplacement('a cat'+#10+'cat dog'+#10+'dog a','^cat|dog$','gm','X','a cat'+#10+'X X'+#10+'dog a');
  ExpectReplacement('cat'+#10+'cat'+#10+'dog'+#10+'dog','\Acat|dog\z','gm','X','X'+#10+'cat'+#10+'dog'+#10+'X');
  ExpectReplacement('cat dog','cat$|dog','gi','X','cat X');
  ExpectReplacement('cats DOG','(cat|dog)','gi','<$1>','<cat>s <DOG>');
  ExpectReplacement('cat','(cat|dog)','','$01/$10/$$1/$2','cat/cat0/$1/$2');
  ExpectReplacement('犬 猫','(?:猫|犬)','g','[$&] $1','[犬] $1 [猫] $1');
  ExpectReplacement('a cat'+#10+'cat dog'+#10+'dog a','(^cat|dog$)','gm','[$1]','a cat'+#10+'[cat] [dog]'+#10+'dog a');
  ExpectReplacement('preCAT! predog! cat','pre(cat|dog)!','gi','<$1:$&>','<CAT:preCAT!> <dog:predog!> cat');
  ExpectReplacement('猫犬尾 猫猫尾','猫(猫|犬)尾','g','$01','犬 猫');
  ExpectReplacement('xcat xdog','x(?:cat|dog)','g','$1:$&','$1:xcat $1:xdog');
  ExpectReplacement('cats cat','(cat|cats)s','g','<$1>','<cat> cat');
  ExpectReplacement('cat'+#10+'cats'+#10+'dog','^(cat|dog)$','gm','<$1>','<cat>'+#10+'cats'+#10+'<dog>');
  ExpectReplacement('dog'+#10+'cat','\A(?:cat|dog)\z','gm','X','dog'+#10+'cat');
  ExpectReplacement('preDOG!'+#10+'precat!x','^pre(cat|dog)!$','gim','$1/$&','DOG/preDOG!'+#10+'precat!x');
  ExpectReplacement('犬','\A(猫|犬)\z','','<$1>','<犬>');
  ExpectReplacement('猫123a45','(\d{2,3})','g','<$1>','猫<123>a<45>');
  ExpectReplacement('ab 12','^(\d+)$','gm','X','ab 12');
  ExpectReplacement('12'+#10+'3a'+#10+'45','^(\d+)$','gm','[$1]','[12]'+#10+'3a'+#10+'[45]');
  ExpectReplacement('犬猫!','([犬猫]+)','g','<$1>','<犬猫>!');
  ExpectReplacement('ab','(.{2})','g','$1/$&','ab/ab');
  ExpectReplacement('猫12','(?:\d+)','g','$1/$&','猫$1/12');
  ExpectReplacement('cat DOG','((cat|dog))','gi','<$1:$2:$3>','<cat:cat:$3> <DOG:DOG:$3>');
  ExpectReplacement('pre猫!','pre(?:(猫|犬))!','g','$01/$2/$&','猫/$2/pre猫!');
  ExpectReplacement('123','((\d+))','','<$2:$1>','<123:123>');
  ExpectReplacement('preCAT! predog!','(pre(cat|dog)!)','gi','<$1:$2>','<preCAT!:CAT> <predog!:dog>');
  ExpectReplacement('外前犬尾終','外(前(犬|猫)尾)終','g','$1/$2/$&','前犬尾/犬/外前犬尾終');
  ExpectReplacement('abc','((a)b)c','','<$1:$2:$&>','<ab:a:abc>');
  ExpectReplacement('cat','((cat))','','<$02:$10>','<cat:cat0>');
  ExpectReplacement('cats','((cat)|dog)','','[$1/$2]','[cat/cat]s');
  ExpectReplacement('a猫','a|','g','X','XX猫X');
  ExpectReplacement('猫a','|a','g','X','X猫XaX');
  ExpectReplacement('ab','(^|$)','g','<$1>','<>ab<>');
  ExpectReplacement('pre! precat!','pre(cat|)!','g','<$1>','<> <cat>');
  ExpectReplacement('ab','a|','','X','Xb');
  ExpectReplacement('cat cats dog dogs','\bcat\b|\bdog\b','g','X','X cats X dogs');
  ExpectReplacement('cat scat dog dogma','\Bcat|dog\B','g','X','cat sX dog Xma');
  ExpectReplacement('猫cat dog_ DOG!','(cat\b|dog\b)','gi','<$1>','猫<cat> dog_ <DOG>!');
  ExpectReplacement('😀CATécat','cat','gi','<$&>','😀<CAT>é<cat>');
  ExpectReplacement('épreDOG!猫','pre(cat|dog)!','gi','<$1>','é<DOG>猫');
  ExpectReplacement(StringOfChar('a',9998)+'z','z|a','g','X',StringOfChar('X',9999));
  ExpectReplacement('ababa','aba|ba','g','X','XX');
  ExpectReplacement('aaab','b|a|','g','X','XXXXX');
  ExpectReplacement('CAT-dog猫','(cat)-(dog)','gi','$2/$1/$&','dog/CAT/CAT-dog猫');
  ExpectReplacement('犬猫鳥','(犬)(?:猫)(鳥)','g','$2$1','鳥犬');
  ExpectReplacement('ab','((a)(b))','','<$1:$2:$3>','<ab:a:b>');
  ExpectReplacement('ab','(a)()(b)','','<$1:$2:$3>','<a::b>');
  ExpectReplacement('cat-dog'+#10+'cat-dogs','^(cat)-(dog)$','gm','$2/$1','dog/cat'+#10+'cat-dogs');
  ExpectReplacement('a.b$','(a\.)(b\$)','','<$2:$1>','<b$:a.>');
  ExpectReplacement('(a)|b','(\(a\))(\|b)','','<$1:$2>','<(a):|b>');
  ExpectReplacement('a'+#9+'b','(a\t)(b)','','<$2:$1>','<b:a'+#9+'>');
  ExpectReplacement('ab$ ab','(a)(b)\$','g','<$1:$2>','<a:b> ab');
  ExpectReplacement('ab\','\A(a)(b)\\\z','','<$1:$2>','<a:b>');
  ExpectReplacement('a😀猫!','(\x61\x{1F600})(\x{732b})','g','$2/$1','猫/a😀!');
  ExpectReplacement('éa','(\xE9)(a)','','<$2:$1>','<a:é>');
  ExpectReplacement('A.b','(\x41\x2E)(b)','gi','$2/$1','b/A.');
  ExpectFallback('ab','(\x{D800})(b)','','X');
  ExpectReplacement('猫😀','()','g','<$1>','<>猫<>😀<>');
  ExpectReplacement('a','()()','g','<$2:$1:$3>','<::$3>a<::$3>');
  ExpectReplacement('a😀b','a()😀()b','','<$1:$2:$&>','<::a😀b>');
  ExpectReplacement('a'+#10+#10+'b','^()$','gm','X','a'+#10+'X'+#10+'b');
  ExpectReplacement('preaaa! preaa!','prea{3}!','g','X','X preaa!');
  ExpectReplacement('Aaa BBBBb','(a{3}|b{4})','gi','<$1>','<Aaa> <BBBB>b');
  ExpectReplacement('a.b .','a\.{1}b','g','X','X .');
  ExpectReplacement('cat','ca{0}t','','X','cat');
  ExpectReplacement('ct','ca{0}t','','X','X');
  ExpectReplacement('aaa','a{3}?','','X','X');
  ExpectReplacement('猫aaa b Aa','a+','gi','X','猫X b X');
  ExpectReplacement('aaaaa','a{2,4}?','g','X','XXa');
  ExpectReplacement('a aa aaaa','a{2,}','g','X','a X X');
  ExpectReplacement('猫aaa!','(a{2,3})','g','<$1>','猫<aaa>!');
  ExpectReplacement('b','a*','g','X','XbX');
  ExpectReplacement('bbb','a{1}','g','X','bbb');
  ExpectReplacement('xaaa'+#10+'aaa','^a+$','gm','X','xaaa'+#10+'X');
  ExpectReplacement('猫preaaaa! preaa! prea!','prea{2,4}!','g','X','猫X X prea!');
  ExpectReplacement('aaaaa','a{2,4}a','','<$&>','<aaaaa>');
  ExpectReplacement('aaaaa','a{2,4}?a','','<$&>','<aaa>aa');
  ExpectReplacement('猫b aab ab','a{0,2}b','gi','X','猫X X X');
  ExpectReplacement('color colour colors','colou?r','g','X','X X Xs');
  ExpectReplacement('aa','aa?','','<$&>','<aa>');
  ExpectReplacement('aa','aa??','','<$&>','<a>a');
  ExpectReplacement('猫AAB AB B','a?ab','gi','X','猫X X B');
  ExpectReplacement('preaaa! prea! pre!','prea+!','g','X','X X pre!');
  ExpectReplacement('猫preAAA! prea!','prea{2,}!','gi','<$&>','猫<preAAA!> prea!');
  ExpectReplacement('aaaaa','a+?a','g','X','XXa');
  ExpectReplacement('b ab aab','a*b','g','X','X X X');
  ExpectReplacement('猫'+StringOfChar('a',9999),'a+b','g','X','猫'+StringOfChar('a',9999));
  ExpectReplacement('pre'+StringOfChar('a',1000)+'!','prea{2,1000}!','g','X','X');
  ExpectReplacement('preaa!'+#10+'xpreaaa!'+#10+'prea!','^prea+!$','gm','X','X'+#10+'xpreaaa!'+#10+'X');
  ExpectReplacement('aaa'+#10+'aaaa','^a+?a$','gm','X','X'+#10+'X');
  ExpectReplacement('preaa!'+#10+'preaaa!','\Aprea{2,}!\z','gm','X','preaa!'+#10+'preaaa!');
  ExpectReplacement('猫preaa!'+#10+'preAAA!','^prea+!','gim','X','猫preaa!'+#10+'X');
  ExpectReplacement('猫(aaa)! (a)! ()!','\(a+\)!','g','X','猫X X ()!');
  ExpectReplacement('a?aaa! a?b!','a\?a+!','g','X','X a?b!');
  ExpectReplacement('aaa$ aa!','a+\$','g','X','X aa!');
  ExpectReplacement('x'+#9+'AAA!','x\ta+!','gi','<$&>','<x'+#9+'AAA!>');
  ExpectReplacement('猫AAA-bb a-b a-','a+-b+','gi','<$&>','猫<AAA-bb> <a-b> a-');
  ExpectReplacement('aaaa','a{1,3}a{1,2}','','<$&>','<aaaa>');
  ExpectReplacement('aaaa','a{1,3}?a{1,2}?','','<$&>','<aa>aa');
  ExpectReplacement('aaaa','^a{1,3}a{2,3}$','','<$&>','<aaaa>');
  ExpectReplacement('aaa*** aaa','a+\*{2,3}','g','X','X aaa');
  ExpectReplacement('猫a','a*b?','g','X','X猫XX');
  ExpectReplacement('aaa'+#10+'abb'+#10+'abz','^a+b*$','gm','X','X'+#10+'X'+#10+'abz');
  ExpectReplacement(StringOfChar('a',9999),'a*a*a*a*a*a*a*b','g','X',StringOfChar('a',9999));
  ExpectFallback('cat','cat','z','X');
  ExpectFallback('cat','[','','X');
  ExpectFallback(StringOfChar('a',10000),'a','g',StringOfChar('x',200));
  ExpectReplacement('ab','a.','','X','X');
  ExpectReplacement('猫aaa12 a3 a-','a+\d+','g','X','猫X X a-');
  ExpectReplacement('é😀😀-12 😀-2','[😀-😁]+-\d{2}','g','<$&>','é<😀😀-12> 😀-2');
  ExpectReplacement('😀a😀b','.+?b','','<$&>','<😀a😀b>');
  ExpectReplacement('猫猫12 猫3','猫+\d+','g','X','X X');
  ExpectReplacement('xa'+#10+'xb','x[^a]+','','X','xa'+#10+'X');
  ExpectReplacement('x'+#10+'z','x.z','s','X','X');
  ExpectReplacement('猫aaa12 a3','(a+)(\d+)','g','<$2:$1:$&>','猫<12:aaa:aaa12> <3:a:a3>');
  ExpectReplacement('aaa12','((a+)(?:\d+))()','','<$03:$2:$1:$4>','<:aaa:aaa12:$4>');
  ExpectReplacement('aaaa','(a+?)(a+)','','<$1:$2>','<a:aaa>');
  ExpectReplacement('😀a','(a*)(b?)','g','<$1:$2>','<:>😀<a:><:>');
  ExpectReplacement('aaa12','(a+)+(\d+)','','<$1:$2>','<aaa:12>');
  ExpectReplacement(StringOfChar('a',160)+'1','(a+\d)+','','X','X');
  ExpectReplacement(StringOfChar('a',160)+'1aa2','^(a+?\d)+$','','<$1>','<aa2>');
  ExpectReplacement(StringOfChar('a',160)+'1aa2','^(a+\d)+?(a+\d)$','','<$1:$2>',
    '<'+StringOfChar('a',160)+'1:aa2>');
  ExpectReplacement(StringOfChar('a',160)+'1aa','^(a+\d)+$','','X',StringOfChar('a',160)+'1aa');
  ExpectReplacement('猫AAA-12 a-5 a-b','(\x61+)-([0-9]{2})','gi','[$2:$1]','猫[12:AAA] a-5 a-b');
  ExpectReplacement('😀😀12 😀3','(\x{1F600}{2})(\d+)','g','<$2:$1>','<12:😀😀> 😀3');
  ExpectReplacement('é12 a1','\xE9\d+','g','X','X a1');
  ExpectFallback('a1','\x{D800}\d+','','X');
  ExpectReplacement('猫ABC! a! xy','([a-z]){2,3}!','gi','<$1:$&>','猫<C:ABC!> a! xy');
  ExpectReplacement('ABCx','((?:[A-Z]))+?([A-Z]+)','','<$1:$2>','<A:BC>x');
  ExpectReplacement('😀😀12','(😀){2}(\d+)','','<$2:$1>','<12:😀>');
  ExpectReplacement('b ab','(a)*b','g','<$1>','<> <a>');
  ExpectReplacement('ABC','(([A-Z])+)','','<$1:$2>','<ABC:C>');
  ExpectReplacement('ABC','(?:[A-Z])+','','X','X');
  ExpectReplacement('猫A1B2! c3!','(([a-z])([0-9])){2,3}!','gi','<$1:$2:$3>','猫<B2:B:2> c3!');
  ExpectReplacement('ababab','((?:ab)+?)(ab)','','<$1:$2>','<ab:ab>ab');
  ExpectReplacement('ababab','((?:ab)+)(ab)','','<$1:$2>','<abab:ab>');
  ExpectReplacement('ababab','^(ab)+b$','','X','ababab');
  ExpectReplacement('猫😀猫😀! !','(猫(😀))*!','g','<$1:$2>','<猫😀:😀> <:>');
  ExpectReplacement('aaaa','(aa)+a','','<$1:$&>','<aa:aaa>a');
  ExpectReplacement(StringOfChar('a',10000),'(?:aa)+b','','X',StringOfChar('a',10000));
  ExpectReplacement('猫AAA-12 xaa-34 a-5 a-b','\b(a+)-([0-9]{2})\b','gi','[$2:$1]','猫[12:AAA] xaa-34 a-5 a-b');
  ExpectReplacement('cat cats scat scats','\B(a+)t\B','g','<$1>','cat c<a>s scat sc<a>s');
  ExpectReplacement('ab','a\Bb','','X','X');
  ExpectReplacement('a-b','a\b-b','','X','X');
  ExpectReplacement('猫A!','(\b)([A-Z]+)(\b)','','<$1:$2:$3>','猫<:A:>!');
  ExpectReplacement('猫a 😀','(\B)','g','X','X猫a X😀X');
  ExpectReplacement('猫aaa1b2 a1','([a-z]+[0-9]){2}','g','<$1:$&>','猫<b2:aaa1b2> a1');
  ExpectReplacement('aaaa','((a+?){2})','','<$1:$2>','<aa:a>aa');
  ExpectReplacement('11233','((\d)+x?){2}','','<$1:$2>','<3:3>');
  ExpectReplacement('猫😀😀!😀!','(😀+!){2}','','<$1>','猫<😀!>');
  ExpectReplacement('猫12 aaa12','((a+)(b?)){0}(\d+)','g','[$1:$02:$3:$4:$5]','猫[:::12:$5] aaa[:::12:$5]');
  ExpectReplacement('😀','((a+){0})','g','<$1:$2>','<:>😀<:>');
  ExpectReplacement('12','((a+){0}\d){2}','','[$1:$2]','[2:]');
  ExpectReplacement('a','(){0}a','','<$1:$&>','<:a>');
  ExpectReplacement('a','((a+){0}){0}a','','<$1:$2>','<:>');
  ExpectReplacement('猫aaa12 34','((a+))?(\d+)','g','[$1:$2:$3]','猫[aaa:aaa:12] [::34]');
  ExpectReplacement('aaaa','(a+)?(a+)','','[$1:$2]','[aaa:a]');
  ExpectReplacement('aaaa','(a+)??(a+)','','[$1:$2]','[:aaaa]');
  ExpectReplacement('aaa12 12','^(((a+)?\d+)?)(!)?$','','[$1:$2:$3:$4]','aaa12 12');
  ExpectReplacement('aaa12','^((a+)?\d+)?$','','[$1:$2]','[aaa12:aaa]');
  ExpectReplacement('😀','((a+)?)','g','[$1:$2]','[:]😀[:]');
  ExpectReplacement('😀a','()*','g','<$1>','<>😀<>a<>');
  ExpectReplacement('aaa','((())){2,4}?(a+)','','<$1:$2:$3:$4>','<:::aaa>');
  ExpectReplacement('12','((a+){0})+(\d+)','','<$1:$2:$3>','<::12>');
  ExpectReplacement('a','^(){2,}$','','X','a');
  ExpectReplacement('','^(){2,}$','','<$1>','<>');
  ExpectFallback('a','(){4,2}a','','X');
  ExpectReplacement('aa12'+#10+'xaa34'+#10+'a56','(^a+)(\d+$)','gm','[$2:$1]','[12:aa]'+#10+'xaa34'+#10+'[56:a]');
  ExpectReplacement('a12'+#10+'a34','(\Aa+)(\d+$)','gm','[$2:$1]','[12:a]'+#10+'a34');
  ExpectReplacement('a12'+#10+'aa34','(^a+)(\d+\z)','gm','[$2:$1]','a12'+#10+'[34:aa]');
  ExpectReplacement('a12'+#10,'(^a+)(\d+$)','g','X','a12'+#10);
  ExpectReplacement('a12','a(^\d+)','','X','a12');
  ExpectReplacement('猫aaa12 34','((a)*\d+){1}','g','[$1:$2]','猫[aaa12:a] [34:]');
  ExpectReplacement('aaa12 34','((a+)?\d+){1,1}?','g','[$1:$2]','[aaa12:aaa] [34:]');
  ExpectReplacement('abac ad','(a{1}([b-d]{1,1}?))+','g','<$1:$2:$&>','<ac:c:abac> <ad:d:ad>');
  ExpectReplacement('abac!','(a{1}([b-d]{1})){1,}?!','','<$1:$2>','<ac:c>');
  ExpectReplacement('abac ad','(a(x{0})(yz){0}([b-d]))+','g','<$1:$2:$3:$4:$&>','<ac:::c:abac> <ad:::d:ad>');
  ExpectReplacement('abac!','(a[0-9]{0}([b-d])){1,}?!','','<$1:$2>','<ac:c>');
  ExpectReplacement('aabb aacc','((a{2})([b-c]{2}))+','g','<$1:$2:$3:$&>','<aabb:aa:bb:aabb> <aacc:aa:cc:aacc>');
  ExpectReplacement('aabbaacc!','((a{2})([b-c]{2})){1,}?!','','<$1:$2:$3>','<aacc:aa:cc>');
  ExpectReplacement(StringOfChar('a',201),'(a{201})','','<$1>','<'+StringOfChar('a',201)+'>');
  ExpectReplacement(StringOfChar('a',199)+'bc','(a{199})bc','','X','X');
  ExpectReplacement('ababccdcde','((([ac])[bd]){2}[ce])+','g','<$1:$2:$3:$&>','<cdcde:cd:c:ababccdcde>');
  ExpectReplacement('abcabc abc','((ab){1}c)+','g','<$1:$2:$&>','<abc:ab:abcabc> <abc:ab:abc>');
  ExpectReplacement('abcabc!','((ab){1,1}?c){1,}?!','','<$1:$2:$&>','<abc:ab:abcabc!>');
  ExpectReplacement('aa12','(((a)*){1}\d+){1}','','[$1:$2:$3]','[aa12:aa:a]');
  ExpectReplacement('猫aaa1234b5','((?:a+)?\d{2}){2}','g','<$1:$&>','猫<34:aaa1234>b5');
  ExpectReplacement('aaaa','((?:a+)??a){2}','','<$1:$&>','<a:aa>aa');
  ExpectReplacement('aaaa','((?:a+)?a){2}','','<$1:$&>','<a:aaaa>');
  ExpectReplacement('aaa1234 5678 a12b34','((([a-z]+))?\d{2}){2}','g','<$1:$2:$3>','<34:aaa:aaa> <78::> <b34:b:b>');
  ExpectReplacement('a1234','((a+)*\d{2}){2}','','<$1:$2>','<34:a>');
  ExpectReplacement('a1234','((a+){0,1000}\d{2}){2}','','<$1:$2>','<34:a>');
  ExpectReplacement('a1234','((a)*\d{2}){2}','','<$1:$2>','<34:a>');
  ExpectReplacement('a1234! !','(((a+)?\d{2}){2})?!','g','<$1:$2:$3>','<a1234:34:a> <::>');
  ExpectReplacement('a1234 5678 a12b34','(((a+)?\d){2}){2}','gi','<$1:$2:$3>','<34:4:a> <78:8:> a12b34');
  ExpectReplacement('a1AAA234','(((a+)?\d){2}){2}','i','<$1:$2:$3>','<34:4:AAA>');
  ExpectReplacement('a'+StringReplace(StringOfChar('x',80),'x','猫',[rfReplaceAll])+'1',
    '(猫+[0-9])+','','X','aX');
  ExpectReplacement(StringOfChar('a',300),'^(a+)+a$','','<$1>','<'+StringOfChar('a',299)+'>');
  ExpectReplacement(StringOfChar('a',300),'^(?:a+){200,}(a)$','','<$1>','<a>');
  ExpectReplacement(StringOfChar('a',200),'^(?:a+){200,}(a)$','','X',StringOfChar('a',200));
  ExpectReplacement('b','^(a+)*b$','','<$1>','<>');
  ExpectReplacement('a1b','^((a+\d){1000})?(a1)b$','','<$1:$2:$3>','<::a1>');
  ExpectReplacement('b','^((a+\d){1000,})?b$','','<$1:$2>','<:>');
  ExpectReplacement('a1b','^(a+\d){1000}b$','','X','a1b');
  ExpectReplacement('a1aa2aaa3 a4','(a+\d){1,1000}','g','<$1:$&>','<aaa3:a1aa2aaa3> <a4:a4>');
  ExpectReplacement('a1aa2aaa3','(a+\d){1,1000}?','','<$1:$&>','<a1:a1>aa2aaa3');
  ExpectReplacement('b','((a+\d){0,1000})b','','<$1:$2>','<:>');
  ExpectReplacement('a1aa2aaa3 a4','(a+\d)+','g','<$1:$&>','<aaa3:a1aa2aaa3> <a4:a4>');
  ExpectReplacement('a1aa2aaa3','(a+\d){1,}?','','<$1:$&>','<a1:a1>aa2aaa3');
  ExpectReplacement('!','((a+\d){2,})?!','','<$1:$2:$&>','<::!>');
  ExpectReplacement('a1aa2aaa3 a4','(a+\d){1,3}','g','<$1:$&>','<aaa3:a1aa2aaa3> <a4:a4>');
  ExpectReplacement(StringOfChar('a',501),'^(?:a{2,3}){200}a$','','X','X');
  ExpectReplacement(StringOfChar('a',399),'^(?:a{2,3}){200}$','','X',StringOfChar('a',399));
  ExpectReplacement(StringOfChar('a',601),'^(?:a{2,3}){200}$','','X',StringOfChar('a',601));
  ExpectReplacement('aaa','^(?:a{2}){1,2}$','','X','aaa');
  ExpectReplacement(StringOfChar('a',300),'^(?:a+?){200}(a+)$','','<$1>','<'+StringOfChar('a',100)+'>');
  ExpectReplacement(StringOfChar('a',300),'^(?:a??){200}(a+)$','','<$1>','<'+StringOfChar('a',300)+'>');
  ExpectReplacement(StringOfChar('a',300),'^(?:a{0,2}?){200}a$','','X','X');
  ExpectReplacement(StringOfChar('a',300),'^(?:a?){200,}(a)$','','<$1>','<a>');
  ExpectReplacement('b','^(?:a*){200,}b$','','X','X');
  ExpectReplacement('aab','(?:a?)*','g','X','XXbX');
  ExpectReplacement(StringOfChar('a',300),'^(?:a+?){200,}?(a+)$','','<$1>','<'+StringOfChar('a',100)+'>');
  ExpectReplacement(StringOfChar('a',251),'^(?:a{1,2}?){200,250}?a$','','X','X');
  ExpectReplacement(StringOfChar('a',501),'^(?:a{1,2}?){200,250}?$','','X',StringOfChar('a',501));
  ExpectReplacement(StringOfChar('a',300),'^(?:a??){200,300}?(a+)$','','<$1>','<'+StringOfChar('a',300)+'>');
  ExpectReplacement(StringOfChar('a',300),'^(?:a??){200,}?a$','','X','X');
  ExpectReplacement('aab','(?:a??)*?','g','X','XaXaXbX');
  ExpectReplacement(StringOfChar('a',300),'^(a+){1,1000}?a$','','<$1>','<'+StringOfChar('a',299)+'>');
  ExpectReplacement(StringOfChar('a',300),'^(a+)+?a$','','<$1>','<'+StringOfChar('a',299)+'>');
  ExpectReplacement(StringOfChar('a',300),'^(?:a+)+?a$','','X','X');
  ExpectReplacement(StringOfChar('a',300),'^(a+)*?(a+)$','','<$1:$2>','<:'+StringOfChar('a',300)+'>');
  ExpectReplacement(StringOfChar('a',300),'^(a+){0,1000}?a$','','<$1>','<'+StringOfChar('a',299)+'>');
  ExpectReplacement('b','^(?<run>a+)*?b$','','<$<run>>','<>');
  ExpectReplacement(StringOfChar('a',300),'^(a+){1,1000}a$','','<$1>','<'+StringOfChar('a',299)+'>');
  ExpectReplacement(StringOfChar('a',300),'^(?<run>a+){0,1000}a$','','<$<run>>','<'+StringOfChar('a',299)+'>');
  ExpectReplacement('b','^(a+){0,1000}b$','','<$1>','<>');
  ExpectReplacement(StringOfChar('a',801),'^(?:a{2,3}){200,300}(a+)$','','<$1>','<a>');
  ExpectReplacement(StringOfChar('a',250)+'1'+StringOfChar('a',250)+'2',
    '^(a{250}([0-9]))+$','','<$2>','<2>');
  ExpectReplacement(StringOfChar('a',250)+'1'+StringOfChar('a',249)+'2',
    '^(a{250}([0-9]))+$','','X',StringOfChar('a',250)+'1'+StringOfChar('a',249)+'2');
  ExpectReplacement(StringOfChar('a',250)+'1'+StringOfChar('a',250)+'2',
    '^((a{2}){125}([0-9]))+$','','<$2:$3>','<aa:2>');
  ExpectReplacement(StringOfChar('a',250)+'1'+StringOfChar('a',249)+'2',
    '^((a{2}){125}([0-9]))+$','','X',StringOfChar('a',250)+'1'+StringOfChar('a',249)+'2');
  ExpectReplacement(StringOfChar('a',801),'^(?:a{2,3}?){200,300}?(a+)$','','<$1>',
    '<'+StringOfChar('a',401)+'>');
  ExpectReplacement(StringOfChar('a',250)+'!','^(a{2,3}?){120,140}?!$','','<$1>','<aa>');
  ExpectReplacement(StringOfChar('a',901),'^(?:a{2,3}){200,300}$','','X',StringOfChar('a',901));
  ExpectReplacement('aaaaaaa','^(?:a{3,4}){1,2}$','','X','X');
  ExpectReplacement('aaaaa','^(?:a{3,4}){1,2}$','','X','aaaaa');

  ExpectReplacement(StringOfChar('a',300),'^(?:a?){200,300}a$','','X','X');
  ExpectReplacement(StringOfChar('a',301),'^(?:a?){200,300}$','','X',StringOfChar('a',301));
  ExpectReplacement('b','^(?:a?){200,300}b$','','X','X');
  ExpectReplacement(StringOfChar('a',350),'^(?:a*){200,300}a$','','X','X');
  ExpectReplacement('ab aab aaab b','(a?){1,3}b','g','<$1:$&>','<:ab> <:aab> <a:aaab> <:b>');
  ExpectReplacement('aaab','^(a*){0,3}b$','','<$1:$&>','<:aaab>');
  ExpectReplacement('aaab','^(a*){1,3}ab$','','<$1:$&>','<:aaab>');
  ExpectReplacement('abX ababX X','((ab)?){1,3}X','g','<$1:$2:$&>','<:ab:abX> <:ab:ababX> <::X>');
  ExpectReplacement('abX ababX X','((ab)?){1,3}?X','g','<$1:$2:$&>','<ab:ab:abX> <ab:ab:ababX> <::X>');
  ExpectReplacement('ab aaab b','((?<letter>a?)){1,3}b','g','<$1:$<letter>:$&>','<::ab> <a:a:aaab> <::b>');
  ExpectReplacement('ab aaab b','((?<letter>a?)){1,3}?b','g','<$1:$<letter>:$&>','<a:a:ab> <a:a:aaab> <::b>');
  ExpectReplacement('aaab','^(a?){1,3}?b$','','<$1:$&>','<a:aaab>');
  ExpectReplacement('b ab','(a?){0,3}?b','g','<$1:$&>','<:b> <a:ab>');
  ExpectReplacement('a1aa2aaa3','(a+\d){1,3}?','','<$1:$&>','<a1:a1>aa2aaa3');
  ExpectReplacement('a1a2! !','(a+\d){0,3}!','g','<$1>','<a2> <>');
  ExpectReplacement('a1a2','(a+\d){0,3}?(a+\d)','','<$1:$2>','<:a1>a2');
  ExpectReplacement('a123!','((a+)?\d){2,3}!','','<$1:$2>','<3:a>');
  ExpectReplacement('a12!34!','((((a+)?\d){1,2})!){1,2}','gi','<$1:$2:$3:$4>','<34!:34:4:a>');
  ExpectReplacement('a1234','^((((a+)?\d){0,2})-?){2}$','','<$1:$2:$3:$4>','<34:34:4:a>');
  ExpectReplacement('a12!34!','((((a+)?\d){1,2}?)!){1,2}?','','<$1:$2:$3:$4>','<a12!:a12:2:a>34!');
  ExpectReplacement(StringOfChar('a',199)+'b','(?:a+){199}b','','X','X');
  ExpectReplacement(StringOfChar('a',200)+'b','(?:a+){200}b','','X','X');
  ExpectReplacement('a12 xa34','((\b)?){2,4}(a\d+)','g','<$1:$2:$3>','<::a12> x<::a34>');
  ExpectReplacement('a12 xa34','((\b)?){0,4}?(a\d+)','g','<$1:$2:$3>','<::a12> x<::a34>');
  ExpectReplacement('a12 xa34','((\b)){2,4}(a\d+)','g','<$1:$2:$3>','<::a12> xa34');
  ExpectReplacement('a12 xa34','((\b))*(a\d+)','g','<$1:$2:$3>','<::a12> x<::a34>');
  ExpectReplacement('a12'+#10+'a34','(^){2,}(a\d+)','gm','<$1:$2>','<:a12>'+#10+'<:a34>');
  ExpectReplacement('a12','(^\B)+(a\d+)','','X','a12');
  ExpectReplacement('猫(a|b)12 (a|b)3','(\Q(a|b)\E)(\d{2})','g','<$2:$1>','猫<12:(a|b)> (a|b)3');
  ExpectReplacement('a...12','\Qa.\E+\d+','','X','X');
  ExpectReplacement('12😀+($','\d+\Q😀+($','','X','X');
  ExpectReplacement('aA12','\QaA\E\d+','i','X','X');
  ExpectReplacement('a12','a\Q\E\d+','','X','X');
  ExpectReplacement('aaa12','(a\Q\E\Q\E+)(\d+)','','<$1:$2>','<aaa:12>');
  ExpectReplacement('aaa12','(a)\Q\E+(\d+)','','<$1:$2>','<a:12>');
  ExpectReplacement('aaaa','(a+\Q\E?)(a+)','','<$1:$2>','<a:aaa>');
  ExpectReplacement('abcabc12','(abc)\Q\E{2}(\d+)','','<$1:$2>','<abc:12>');
  ExpectReplacement('a12'+#10+'a34'+#10,'(a\d+)\Z','gm','<$1>','a12'+#10+'<a34>'+#10);
  ExpectReplacement('猫12','(\d+\Z)','','<$1>','猫<12>');
  ExpectReplacement('猫12'+#10,'(\d+\z)','','X','猫12'+#10);
  ExpectReplacement('12'+#13+#10,'\d+\Z','','X','12'+#13+#10);
  ExpectReplacement('猫'+#10,'\Z','g','X','猫X'+#10+'X');
  ExpectReplacement('a'+#7+#27+'b','\a\e','','X','aXb');
  ExpectReplacement(#7+#27+'12','(\a)(\e)(12)','','<$3:$2:$1>','<12:'+#27+':'+#7+'>');
  ExpectReplacement('猫'+#7+#27+#7+'12','([\a\e]+)(\d+)','','<$2:$1>','猫<12:'+#7+#27+#7+'>');
  ExpectReplacement(#27+#27+'12','(\e+)(\d+)','','<$2:$1>','<12:'+#27+#27+'>');
  ExpectReplacement(#1+'q'+#127,'\cA\c1\c?','','X','X');
  ExpectReplacement(#1+#29,'(\ca)(\c])','','<$2:$1>','<'+#29+':'+#1+'>');
  ExpectReplacement(#29+#1+'12','([\c]\cA]+)(\d+)','','<$2:$1>','<12:'+#29+#1+'>');
  ExpectReplacement(#1+#1+'12','(\cA+)(\d+)','','<$2:$1>','<12:'+#1+#1+'>');
  ExpectFallback('a','\c','','X');
  ExpectFallback('猫','\c猫','','X');
  ExpectReplacement('a.b','a\o{56}b','','X','X');
  ExpectReplacement('😀😀12','(\o{373000}+)(\d+)','','<$2:$1>','<12:😀😀>');
  ExpectReplacement('ABc12','([\o{101}-\o{103}]+)(12)','i','<$2:$1>','<12:ABc>');
  ExpectReplacement('AB','(\o{101})(\o{102})','','<$2:$1>','<B:A>');
  ExpectFallback('a','\o{8}','','X');
  ExpectFallback('a','\o{154000}','','X');
  ExpectFallback('a','\o{4200000}','','X');
  ExpectReplacement('!"#-12 D-34','([\041-\043]+)-(\d+)','g','<$2:$1>','<12:!"#> D-34');
  ExpectReplacement(#0+'8','(\0)(8)','','<$2>','<8>');
  ExpectReplacement(#1+#1+'12','(\001+)(\d+)','','<$2:$1>','<12:'+#1+#1+'>');
  ExpectReplacement('ABc12','([\101-\103]+)(\d+)','i','<$2:$1>','<12:ABc>');
  ExpectReplacement('ÿé','[\377]','','X','Xé');
  ExpectReplacement(#1+'8','[\18]+','','X','X');
  if ParamStr(1)='portable' then ExpectFallback('aa','(a)\1','','X')
  else ExpectReplacement('aa','(a)\1','','X','X');
  ExpectReplacement('猫12','((a{0})){2,4}(\d+)','','<$1:$2:$3>','猫<::12>');
  ExpectReplacement('a12 xa34','(\ba{0}){2,}(a\d+)','g','<$1:$2>','<:a12> xa34');
  ExpectReplacement('a12 xa34','(\ba{0})*(a\d+)','g','<$1:$2>','<:a12> x<:a34>');
  ExpectReplacement('12','((ab){0})+(\d+)','','<$1:$2:$3>','<::12>');
  ExpectReplacement('😀a'+#10+'狗b','(\N+)','gs','<$1>','<😀a>'+#10+'<狗b>');
  ExpectReplacement('a'+#10+'b','^\N.b$','s','X','X');
  ExpectReplacement('a'+#10+'b','^.\Nb$','s','X','a'+#10+'b');
  ExpectReplacement('😀a','\N{2}','','X','X');
  ExpectReplacement('a'+#9+'　b'+#10+'c','\h+','g','X','aXb'+#10+'c');
  ExpectReplacement('a'+#10+' b'+#9+'c','\v+','g','X','aXb'+#9+'c');
  ExpectReplacement('猫　a','(\H+)','g','<$1>','<猫>　<a>');
  ExpectReplacement('a'+#13+#10+'b','\V+','g','X','X'+#13+#10+'X');
  ExpectReplacement('a　'+#10+'b','[\h\v]+','g','X','aXb');
  ExpectReplacement('猫　a12','([\H]+)(\d{2})','','<$2:$1>','猫　<12:a>');
  ExpectReplacement('a'+#10+'　b','[^\V]+','g','X','aX　b');
  ExpectFallback('a','[\h-z]','','X');
  ExpectReplacement('猫ABC-12 3-def','([[:upper:]]+)-([[:digit:]]+)','g','<$2:$1>','猫<12:ABC> 3-def');
  ExpectReplacement('AZaz猫9','[[:^lower:]]+','gi','X','AZazX');
  ExpectReplacement('a'+#11+' b','[[:space:]]+','g','X','aXb');
  ExpectReplacement('0-fZ','[[:xdigit:]-]+','','X','XZ');
  ExpectFallback('a','[[:bogus:]]','','X');
  ExpectReplacement('a'+#13+#10+'b'+#10+'c','\R','g','X','aXbXc');
  ExpectReplacement('a'+#13+#10+'b','^\R\nb$','','X','a'+#13+#10+'b');
  ExpectReplacement(#13+#10+'b','^\R\nb$','','X',#13+#10+'b');
  ExpectReplacement(#13+#10+' b','^(\R{2})(b)$','','<$2:$1>','<b:'+#13+#10+' >');
  ExpectReplacement('a'+#13+#10+'b','^(\R){0}a','','X','X'+#13+#10+'b');
  ExpectReplacement(#13+#10+#10+'b','^(\R+)\R(b)$','','<$2:$1>','<b:'+#13+#10+'>');
  ExpectReplacement(#13+#10+#10+'b','^(\R+?)(\R*)b$','','<$1:$2>','<'+#13+#10+':'+#10+'>');
  ExpectReplacement(#13+#10+#10+'b','(\R{1,2})','','<$1>','<'+#13+#10+#10+'>b');
  ExpectReplacement(#13+#10+#10+'b','(\R{1,2}?)','','<$1>','<'+#13+#10+'>'+#10+'b');
  ExpectReplacement(#13+#10+'b','^\R*\nb$','','X',#13+#10+'b');
  ExpectReplacement(#10+#10+'12','(\xA+)(\d+)','','<$2:$1>','<12:'+#10+#10+'>');
  ExpectReplacement(#9+#10+'x','[\x9-\xA]+','','X','Xx');
  ExpectReplacement(#10+'Z','(\xA)(Z)','','<$2>','<Z>');
  if ParamStr(1)='portable' then ExpectFallback('Z','\xZ','','X');
  ExpectReplacement(']a]x','[]a]+','g','X','Xx');
  ExpectReplacement('猫]12','([]]+)(\d+)','','<$2:$1>','猫<12:]>');
  ExpectReplacement('ab]cd','[^]]+','g','X','X]X');
  ExpectFallback(']', '[]', '', 'X');
  ExpectReplacement('a[b','[[]','','X','aXb');
  ExpectReplacement('猫[]12','([][]+)(\d+)','','<$2:$1>','猫<12:[]>');
  ExpectReplacement('a[2b','[[[:digit:]]+','g','X','aXb');
  ExpectReplacement('a[b','[^[]+','g','X','X[X');
  ExpectReplacement('a! b@','a\!\ b\@','','X','X');
  ExpectReplacement('!?12','([\!\?]+)(\d+)','','<$2:$1>','<12:!?>');
  ExpectReplacement('!@','(\!)(\@)','','<$2:$1>','<@:!>');
  ExpectReplacement('!!!12','(\!+)(\d+)','','<$2:$1>','<12:!!!>');
  if ParamStr(1)='portable' then ExpectFallback('j','\j','','X');
  ExpectReplacement('a'+#9+'b','a\'+#9+'b','','X','X');
  ExpectReplacement(#10+'12','(\'+#10+')(\d+)','','<$2:$1>','<12:'+#10+'>');
  ExpectReplacement(#9+#13+'x','[\'+#9+'\'+#13+']+','','X','Xx');
  ExpectReplacement('a😀b','\😀','','X','aXb');
  ExpectReplacement('猫😀😀12','(\😀+)(\d+)','','<$2:$1>','猫<12:😀😀>');
  ExpectReplacement('😀😁x','[\😀-\😁]+','','X','Xx');
  ExpectReplacement('kKK sſS','k+','gi','<$&>','<kKK> sſS');
  ExpectReplacement('kKK sſS','(ſ+)','gi','<$1>','kKK <sſS>');
  ExpectReplacement('KK','K','gi','X','XX');
  ExpectReplacement('Ka12','(k)(a\d+)','i','<$2:$1>','<a12:K>');
  ExpectReplacement('Ka12','(k)(a\d+)','','X','Ka12');
  ExpectReplacement('kKK sſS','([k]+)','gi','<$1>','<kKK> sſS');
  ExpectReplacement('kKK sſS','([ſ]+)','gi','<$1>','kKK <sſS>');
  ExpectReplacement('Kaſ','[^k-s]+','gi','X','KXſ');
  ExpectReplacement('KſA','[\w]+','gi','X','KſX');
  ExpectReplacement('KſA','[\W]+','gi','X','XA');
  ExpectReplacement('KſA','[[:alpha:]]+','gi','X','KſX');
  ExpectReplacement('Ka12','([k])([a-z]\d+)','i','<$2:$1>','<a12:K>');
  ExpectReplacement('A😀😀12','\x{000000000041}(\x{00000001F600}+)(\d+)','','<$2:$1>','<12:😀😀>');
  ExpectReplacement('abcD','[\x{000000000061}-\x{000000000063}]+','','X','XD');
  ExpectFallback('a','\x{00000000110000}','','X');
  ExpectFallback('a','\x{0000000000D800}','','X');
  ExpectReplacement('a😀b','\N{U+1F600}','','X','aXb');
  ExpectReplacement('😀😀12','(\N{U+0001F600}+)(\d+)','','<$2:$1>','<12:😀😀>');
  ExpectReplacement('ab','\N{2}','','X','X');
  ExpectFallback('a','\N{U+D800}','','X');
  ExpectFallback('a','\N{U+110000}','','X');
  ExpectReplacement('😀😁x','([\N{U+1F600}-\N{U+1F601}]+)(x)','','<$2:$1>','<x:😀😁>');
  ExpectReplacement('aBCd','[\N{U+41}-\N{U+43}]+','i','X','Xd');
  ExpectReplacement('😀xx😀','[^\N{U+1F600}]+','g','X','😀X😀');
  ExpectFallback('a','[\N]','','X');
  ExpectFallback('a','[\N{U+D800}]','','X');
  ExpectReplacement('猫é𐐀١2!','(\p{L}+)(\p{Nd}+)','','<$2:$1>','<١2:猫é𐐀>!');
  ExpectReplacement('猫a2!','\PL+','g','X','猫aX');
  ExpectReplacement('aA猫','\p{Lu}+','','X','aX猫');
  ExpectReplacement('aA猫','\p{L&}+','','X','X猫');
  ExpectFallback('a','\p{UnknownCategory}','','X');
  ExpectReplacement('猫𐐀_١!','([\p{L}_]+)([\p{Nd}]+)','','<$2:$1>','<١:猫𐐀_>!');
  ExpectReplacement('猫1!','[^\P{L}]+','g','X','X1!');
  ExpectReplacement('A猫9!','[\p{L}\pN]+','g','X','X!');
  ExpectFallback('a','[\p{L}-z]','','X');
  ExpectReplacement('猫١!','\p{^L}+','g','X','猫X');
  ExpectReplacement('猫١!','\P{^Nd}+','g','X','猫X!');
  ExpectReplacement('猫_١!','[^\p{^L}]+','g','X','X_١!');
  ExpectFallback('a','\p{^Bogus}','','X');
  ExpectReplacement('aA猫','\p{l_U}+','','X','aX猫');
  ExpectReplacement('aA猫','[\p{L &}]+','','X','X猫');
  ExpectReplacement('😀'+#10,'\p{a-N_y}+','','X','X');
  ExpectReplacement('😀'+#10,'\P{Any}+','','X','😀'+#10);
  ExpectFallback('A','\p{Lowercase_Letter}','','X');
  ExpectReplacement('猫١Ⅷ²_😀','(\p{Xan}+)','','<$1>','<猫١Ⅷ²>_😀');
  ExpectReplacement('猫١_😀','[\P{Xan}]+','g','X','猫١X');
  ExpectReplacement('á2','[\p{Xan}\p{Mn}]+','','X','X');
  ExpectReplacement('猫١_‿́!','(\p{Xwd}+)','','<$1>','<猫١_‿́>!');
  ExpectReplacement('猫_!😀','[\P{Xwd}]+','g','X','猫_X');
  ExpectReplacement('猫‿_','\w+','g','X','猫‿X');
  ExpectReplacement('a᠎　'+#10+'b','\p{Xps}+','g','X','aXb');
  ExpectReplacement('a᠎　'+#10+'b','[\p{Xsp}]+','g','X','aXb');
  ExpectReplacement('a　b','[\P{Xps}]+','g','X','X　X');
  ExpectReplacement('a　b','\P{^Xsp}+','g','X','aXb');
  ExpectReplacement('a$@~😀','\p{Xuc}+','g','X','aX~X');
  ExpectReplacement('a$@~😀','[\P{Xuc}]+','g','X','X$@X😀');
  ExpectReplacement(#96+#127+' ','[\p{Xuc}]+','g','X','X'+#127+'X');
  ExpectReplacement(#0+#9+'A'+#127+'é😀','\p{ASCII}+','g','X','Xé😀');
  ExpectReplacement('aé😀z','[\P{ASCII}]+','g','X','aXz');
  ExpectReplacement('A猫!','[\p{ASCII}\p{L}]+','','X','X');
  ExpectReplacement('aKſ','\p{ASCII}+','gi','X','XKſ');
  ExpectReplacement('A͸𐐀','\p{Cn}+','g','X','AX𐐀');
  ExpectReplacement('A͸𐐀','[\P{Cn}]+','g','X','X͸X');
  ExpectReplacement('A͸𐐀','[^\P{Cn}]+','g','X','AX𐐀');
  ExpectReplacement('猫١ 12','(*UCP)(\d+)','g','<$1>','猫<١> <12>');
  ExpectReplacement('猫‿a!','(*UCP)\b(\w+)\b','','<$1>','<猫‿a>!');
  ExpectReplacement('猫　a','(*UCP)^\w+\s\w+$','','X','X');
  ExpectReplacement('猫١','(*UCP)(\D)(\S)','','<$2:$1>','<١:猫>');
  ExpectReplacement('猫١-2','(*UCP)([\d-]+)','g','<$1>','猫<١-2>');
  ExpectReplacement('猫١　!','(*UCP)[\w\s]+','g','X','X!');
  ExpectReplacement('猫١','(*UCP)[^\D]+','g','X','猫X');
  ExpectReplacement('猫　!','(*UCP)[\W]+','g','X','猫X');
  ExpectReplacement('猫١‿　éÉＦ','(*UCP)([[:alpha:]]+)([[:digit:]]+)','','<$2:$1>','<١:猫>‿　éÉＦ');
  ExpectReplacement('猫١‿　é','(*UCP)[[:word:][:blank:]]+','','X','X');
  ExpectReplacement('猫éÉǅ١','(*UCP)[[:lower:]]+','i','X','猫X١');
  ExpectReplacement('a١猫','(*UCP)[[:^ascii:]]+','g','X','aX');
  ExpectReplacement('猫١','(*UCP)[[:^digit:]]+','g','X','X١');
  ExpectReplacement('A ᠎😀','(*UCP)[[:graph:]]+','g','X','X ᠎X');
  ExpectReplacement('A ᠎😀'+#10+'Z','(*UCP)[[:print:]]+','g','X','X'+#10+'X');
  ExpectReplacement('$+_—€©','(*UCP)[[:punct:]]+','','X','X€©');
  ExpectReplacement('ＡＦｆ９١G','(*UCP)[[:xdigit:]]+','','X','X١G');
  ExpectReplacement('ＡＦｆ９١G','(*UCP)[[:^xdigit:]]+','','X','ＡＦｆ９X');
  ExpectReplacement('😀','(*UTF)^.$','','X','X');
  ExpectReplacement('猫١','(*UTF)(*UCP)^\w\d$','','X','X');
  ExpectReplacement('猫١','(*UCP)(*UTF)\b(\w+)\b','','<$1>','<猫١>');
  ExpectReplacement('猫','(*UTF)\A猫\z','','X','X');
  ExpectFallback('a','a(*UTF)','','X');
  ExpectReplacement(#13+#10+' '+#11,'(*BSR_ANYCRLF)\R+','g','X','X '+#11);
  ExpectReplacement(#13+#10+' '+#11,'(*BSR_ANYCRLF)(*BSR_UNICODE)\R+','g','X','X');
  ExpectReplacement(#13+#10+' ','(*UTF)(*BSR_ANYCRLF)^\R\n','','X',#13+#10+' ');
  ExpectReplacement(' ','(*BSR_ANYCRLF)\v','','X','X');
  ExpectReplacement('a'+#13+#10+'b','(*LF)^.+$','gm','X','X'+#10+'X');
  ExpectReplacement('a'+#13+#10+'b','(*LF)(*BSR_ANYCRLF)\R','','X','aXb');
  ExpectReplacement('猫١','(*UCP)(*LF)(*UTF)\A\w+\z','','X','X');
  ExpectFallback('a','a(*LF)','','X');
  ExpectReplacement('a'+#13+'b'+#10+'c','(*CR)^.+$','gm','X','X'+#13+'X');
  ExpectReplacement('a'+#10+'b'+#13+'c','(*CR)(^.+$)','gm','<$1>','<a'+#10+'b>'+#13+'<c>');
  ExpectReplacement('a'+#13,'(*CR)a\Z','','X','X'+#13);
  ExpectReplacement('a'+#13,'(*CR)a$','','X','a'+#13);
  ExpectReplacement('a'+#13+'b','(*CR)\N+','gs','X','X'+#13+'X');
  ExpectReplacement(#10+' ','(*CR)\R+','','X','X');
  ExpectReplacement('a'+#13+'b','(*CR)(*LF)^.+$','gm','X','X');
  ExpectReplacement('a'+#13+#10+'b'+#10+'c','(*CRLF)^.+$','gm','X','X'+#13+#10+'X');
  ExpectReplacement('a'+#13+#10+'b','(*CRLF)\N+','gs','X','X'+#13+#10+'X');
  ExpectReplacement('a'+#13+#10,'(*CRLF)a\Z','','X','X'+#13+#10);
  ExpectReplacement(#13+#10+'b','(*CRLF)^\n','gm','X',#13+#10+'b');
  ExpectReplacement(#13+#10+'b','(*CRLF)\r$','gm','X',#13+#10+'b');
  ExpectReplacement('a'+#13+#10+'b'+#13+'c'+#10+'d','(*ANYCRLF)^.+$','gm','X','X'+#13+#10+'X'+#13+'X'+#10+'X');
  ExpectReplacement('a'+#13+#10+'b','(*ANYCRLF)^\n','gm','X','a'+#13+#10+'b');
  ExpectReplacement('a b'+#11+'c','(*ANY)\N+','g','X','X X'+#11+'X');
  ExpectReplacement('a b','(*ANY)(*BSR_ANYCRLF)\R','','X','a b');
  ExpectReplacement('a'+#0+'b'+#10+'c','(*NUL)^.+$','gm','X','X'+#0+'X');
  ExpectReplacement('a'+#0,'(*NUL)a\Z','','X','X'+#0);
  ExpectReplacement(#13+#10,'(*CRLF)()','g','X','X'+#13+#10+'X');
  ExpectReplacement(#13+#10,'(*ANYCRLF)()','g','X','X'+#13+#10+'X');
  ExpectReplacement(#13+#10,'(*ANY)()','g','X','X'+#13+#10+'X');
  ExpectReplacement(#13+#10,'(*LF)()','g','X','X'+#13+'X'+#10+'X');
  if ParamStr(1)<>'portable' then
    ExpectReplacement(#13+#10,'(*CRLF)(?=)','g','X','X'+#13+#10+'X');
  ExpectReplacement('12-34','\G(\d)','g','<$1>','<1><2>-34');
  ExpectReplacement('a12','\G\d+','g','X','a12');
  ExpectReplacement('😀a','\G()','g','X','X😀XaX');
  ExpectReplacement('١٢-٣','(*UTF)(*UCP)\G\d','g','X','XX-٣');
  ExpectReplacement('12-34','(\G\d)','g','<$1>','<1><2>-34');
  ExpectReplacement('12-34','((\G)\d)','g','<$1:$2>','<1:><2:>-34');
  ExpectReplacement('a12','(?:\G)(\d+)','g','X','a12');
  ExpectReplacement('a12-34','(\G)?(\d+)','g','<$1:$2>','a<:12>-<:34>');
  ExpectReplacement('a12-34','((\G)a{0})??(\d+)','g','<$1:$2:$3>','a<::12>-<::34>');
  ExpectReplacement('x12-34','((\G)a{0}){0,4}(\d+)','g','<$1:$2:$3>','x<::12>-<::34>');
  ExpectReplacement('x12-34','((\G)a{0})*(\d+)','g','<$1:$2:$3>','x<::12>-<::34>');
  ExpectReplacement('12-34','(\G){2,4}(\d)','g','<$1:$2>','<:1><:2>-34');
  ExpectReplacement('12-34','((\G)a{0})+(\d)','g','<$1:$2:$3>','<::1><::2>-34');
  ExpectReplacement('x12','(\G){2,}\d+','g','X','x12');
  ExpectReplacement('x12-34','((\G)(a+)?){0,0}(\d+)','g','<$1:$2:$3:$4>','x<:::12>-<:::34>');
  ExpectReplacement('12-34','((\G)(\d)){1,1}?','g','<$1:$2:$3>','<1::1><2::2>-34');
  ExpectReplacement('x12','(\G\d+){1}','g','X','x12');
  ExpectReplacement('12-34','((\G)(\d+))+','g','<$1:$2:$3>','<12::12>-34');
  ExpectReplacement('12-34','(\G(\d)){1,4}?','g','<$1:$2>','<1:1><2:2>-34');
  ExpectReplacement('x12','(\G\d+){1,}','g','X','x12');
  ExpectReplacement('12','(\G\d){2}','','X','12');
  ExpectReplacement('12-34','(?:(\G\d+){2,})?(\d+)','g','<$1:$2>','<:12>-<:34>');
  ExpectReplacement('猫١','(*NO_JIT)(*UCP)(*NO_START_OPT)(\d+)','g','<$1>','猫<١>');
  ExpectReplacement('aaa','(*NO_AUTO_POSSESS)(a+)(a)','','<$1:$2>','<aa:a>');
  ExpectReplacement('😀','(*NO_START_OPT)(*NO_AUTO_POSSESS)(*NO_JIT)^.$','','X','X');
  ExpectFallback('a','a(*NO_JIT)','','X');
  ExpectReplacement('a12','(?<word>a)(?P<number>\d+)','','<$2:$1>','<12:a>');
  ExpectReplacement('猫','(?<word>猫)','','<$1>','<猫>');
  ExpectReplacement('a12','(?''word''a)(\d+)','','<$2:$1>','<12:a>');
  ExpectFallback('ab','(?<same>a)(?<same>b)','','X');
  ExpectFallback('a','(?<1bad>a)','','X');
  ExpectReplacement('a12','(a)(?<number>\d+)','','<$<number>:$1:$<unknown>>','<12:a:>');
  ExpectReplacement('a12 34','(?<word>a+)?(?<number>\d+)','g','[$<word>:$<number>]','[a:12] [:34]');
  ExpectReplacement('a1234','((?<letter>a+)?\d{2}){2}','','<$<letter>:$1>','<a:34>');
  ExpectReplacement('a','(a)','','$<word>','$<word>');
  ExpectReplacement('a','(?<word>a)','','$<word','$<word');
  if ParamStr(1)<>'portable' then
  begin
    ExpectReplacement('a12 34','(?<word>a)?(?<number>\d+)(?= |$)','g','[$<word>:$<number>:$<missing>]','[a:12:] [:34:]');
    ExpectReplacement('ab','(?J)(?:(?<v>a)|(?<v>b))','g','<$<v>>','<a><b>');
    ExpectReplacement('a','(?=a)a','','$<name>','$<name>');
  end;
  ExpectReplacement(StringOfChar('a',2000)+'!','(?:a{1000}){2}','','matched','matched!');
  ExpectReplacement(StringOfChar('a',9999)+'A','^(?<last>a{1}){10000}$','i','[$<last>]','[A]');
  ExpectReplacement(StringOfChar('a',9999)+'A','^(?<last>a{10000}){1}$','i','[$<last>]',
    '['+StringOfChar('a',9999)+'A]');
  ExpectReplacement(StringOfChar('a',9999)+'A','^(?<last>a{10000})$','i','[$<last>]',
    '['+StringOfChar('a',9999)+'A]');
  ExpectReplacement(StringOfChar('1',1198)+'89!','^(?<last>[0-9]{2}){600}!$','','[$<last>]','[89]');
  ExpectReplacement(StringOfChar('1',1198)+'89!','^(?<last>[[:digit:]]{2}){600}!$','','[$<last>]','[89]');
  ExpectReplacement(StringOfChar('1',1198)+'89!','^(?<last>\d{2}){600}!$','','[$<last>]','[89]');
  ExpectReplacement(StringOfChar(#9,1198)+#10+#9+'!','^(?<last>[\n\t]{2}){600}!$','','[$<last>]','['+#10+#9+']');
  ExpectReplacement(StringOfChar('a',1198)+'b'+#10+'!','^(?<last>.{2}){600}!$','','[$<last>]',
    StringOfChar('a',1198)+'b'+#10+'!');
  ExpectReplacement(StringOfChar('a',1198)+'b'+#10+'!','^(?<last>.{2}){600}!$','s','[$<last>]','[b'+#10+']');
  ExpectReplacement(StringOfChar('a',1200),'^\141{1200}$','','matched','matched');
  ExpectReplacement(StringOfChar('a',1200),'^[\141b]{1200}$','','matched','matched');
  ExpectReplacement(RepeatUTF8(#$E7+#$8C+#$AB,1200),'^\x{732B}{1200}$','','matched','matched');
  ExpectReplacement(RepeatUTF8(#$E7+#$8C+#$AB,1200),'^\x{00000000732B}{1200}$','','matched','matched');
  ExpectReplacement(RepeatUTF8(#$E7+#$8C+#$AB,1200),'^[\x{732B}a]{1200}$','','matched','matched');
  // Keep the entire fixture UTF-8 when concatenating it with StringOfChar.
  ExpectReplacement(StringOfChar('a',1198)+#$C3+#$A9+#$F0+#$90+#$90+#$80+'!',
    '^(?<last>\p{L}{2}){600}!$','','[$<last>]','['+#$C3+#$A9+#$F0+#$90+#$90+#$80+']');
  ExpectReplacement(StringOfChar('a',1198)+#$C3+#$A9+#$F0+#$90+#$90+#$80+'!','^(?<last>[\p{L}0-9]{2}){600}!$','','[$<last>]','['+#$C3+#$A9+#$F0+#$90+#$90+#$80+']');
  ExpectReplacement(StringOfChar('1',1198)+'A]!','^(?<last>[\dA-Z\]]{2}){600}!$','','[$<last>]','[A]]');
  ExpectReplacement(StringOfChar('1',1198)+'89!','^(?<run>[0-9]{1001,1200})!$','','[$<run>]',
    '['+StringOfChar('1',1198)+'89]');
  ExpectReplacement(#$E5+#$A7+#$8B+StringOfChar('.',1200)+#$E7+#$B5+#$82,
    '^'+#$E5+#$A7+#$8B+'(?<run>\.{2}){600}'+#$E7+#$B5+#$82+'$','','[$<run>]','[..]');
  ExpectReplacement(StringOfChar('a',1200)+'left','^a{1200}(?<left>left)$|^b{1300}(?<right>right)$',
    '','$<left>:$<right>:$<missing>','left::');
  ExpectReplacement(StringOfChar('b',1300)+'right','^a{1200}(?<left>left)$|^b{1300}(?<right>right)$',
    '','$<left>:$<right>:$<missing>',':right:');
  ExpectReplacement(StringOfChar('a',1200)+'left','^a{1200}(left)$|^b{1300}(right)$','','$1:$2','left:');
  ExpectReplacement('pre '+StringOfChar('a',1300)+' tail',
    '(a{1200})|(a{1300})','','[$1:$2]',
    'pre ['+StringOfChar('a',1200)+':]'+StringOfChar('a',100)+' tail');
  ExpectReplacement('pre '+StringOfChar('a',1300)+' tail',
    '(a{1300})|(a{1200})','','[$1:$2]','pre ['+StringOfChar('a',1300)+':] tail');
  ExpectReplacement('bcd','(a)|()','g','[$1:$2]','[:]b[:]c[:]d[:]');
  ExpectReplacement('é𐐀猫','(猫)|','gu','[$1]','[]é[]𐐀[猫][]');
  ExpectReplacement('é𐐀猫','|(猫)','gu','[$1]','[]é[]𐐀[]猫[]');
  ExpectReplacement(StringOfChar('a',1200)+'z','(a{1200})|','g','X','XXzX');
  ExpectReplacement('ab','|(a)','g','[$1]','[]a[]b[]');
  ExpectReplacement('skip'+#10+'head'+#10+'left'+#10+'right'+#10+'tail',
    '^head\n(left)$|^(right)\ntail$','gm','[$1:$2]','skip'+#10+'[left:]'+#10+'[:right]');
  ExpectReplacement('猫猫-L', '^(?<animal>猫{2})(?<suffix>\-L)$', 'u',
    '[$<suffix>:$1:$<animal>:$<missing>]', '[-L:猫猫:猫猫:]');
  ExpectReplacement(StringOfChar('.',1200)+'left','^\.{1200}(?<word>left)$','',
    '[$<word>:$1:$<missing>]','[left:left:]');
  ExpectReplacement('a猫猫left !right','\Qa猫\E{2}(left)|\Q!|\E{0}(right)','gu',
    '[$1:$2]','[left:] [:right]');
  ExpectReplacement('a猫猫left !!right','\Qa猫\E\Q\E{2}(left)|!\Q\E\Q\E{2}(right)','gu',
    '[$1:$2]','[left:] [:right]');
  ExpectReplacement('猫猫left ---right','猫{2}?(left)|-{3}?(right)','gu','[$1:$2]','[left:] [:right]');
  ExpectReplacement('left right','(a{0}?left)|(\n{0}?right)','g','[$1:$2]','[left:] [:right]');
  ExpectReplacement('猫猫left ---right','猫{2,2}?(left)|-{3,3}(right)','gu','[$1:$2]','[left:] [:right]');
  ExpectReplacement('left right','(a{0,0}left)|(\n{0,0}?right)','g','[$1:$2]','[left:] [:right]');
  ExpectReplacement('xleft left rightx right','\b(left)\b|(right)\b\z','g',
    '[$1:$2]','xleft [left:] rightx [:right]');
  ExpectReplacement('xleft rightx yright','\B(left)\b|\B(right)\b','g',
    '[$1:$2]','x[left:] rightx y[:right]');
  ExpectReplacement('猫left left猫 猫 left','(*UCP)\b(left)\b|\b(猫)\b','gu',
    '[$1:$2]','猫left left猫 [:猫] [left:]');
  ExpectReplacement('<left right','(\c|left)|(right)','g','[$1:$2]','[<left:] [:right]');
  ExpectReplacement('猫猫left 𐐀right','\N{U+732B}{2}(left)|(\N{U+10400})right','gu',
    '[$1:$2]','[left:] [:𐐀]');
  ExpectReplacement('Ka ſb ka Sb','k(a)|ſ(b)','giu','[$&:$1:$2]','[Ka:a:] [ſb::b] [ka:a:] [Sb::b]');
  ExpectReplacement('Kſ! KS!','(?<word>ks)!|(else)','giu','[$<word>]','[Kſ] [KS]');
  ExpectReplacement('x12 cat','(\d+)|(cat)','','[$1:$2]','x[12:] cat');
  ExpectReplacement('12'+#10+'cat'+#10+'x12'+#10+'004',
    '^(\d+)$|^(cat)$','gm','[$1:$2]','[12:]'+#10+'[:cat]'+#10+'x12'+#10+'[004:]');
  ExpectReplacement('head'+#10+'12 cat','^head\n(\d+)|(cat)','m','[$1:$2]','[12:] cat');
  ExpectReplacement('123'+#10+'one!'+#10+'skip?'+#10+'45',
    '^([0-9]+)$|^(.+!)$','gm','[$1/$2]','[123/]'+#10+'[/one!]'+#10+'skip?'+#10+'[45/]');
  ExpectReplacement('a.b'+#10+'12','^(a\.b)$|^([0-9]+)$','gm','[$1/$2]','[a.b/]'+#10+'[/12]');
  ExpectReplacement('one!'+#10+'123'+#10+']]]',
    '^([^\n!]+!)$|^([]0-9]+)$','gm','[$1/$2]','[one!/]'+#10+'[/123]'+#10+'[/]]]]');
  ExpectReplacement('ABC'+#10+'123'+#10+'A|Z',
    '^([[:alpha:]|]+)$|^([[:digit:]]+)$','gm','[$1/$2]','[ABC/]'+#10+'[/123]'+#10+'[A|Z/]');
  ExpectReplacement('12 tail'+#10+'catapult'+#10+'no',
    '^(\d+)|^(cat)','gm','[$1/$2]','[12/] tail'+#10+'[/cat]apult'+#10+'no');
  ExpectReplacement('12 tail'+#10+'none','^(\d+)|^(cat)','gm',
    '$'+#39,' tail'+#10+'none tail'+#10+'none');
  ExpectReplacement('x123'+#10+'bobcat'+#10+'no','(\d+)$|(cat)$','gm',
    '[$1/$2]','x[123/]'+#10+'bob[/cat]'+#10+'no');
  ExpectReplacement('x123'+#10+'bobcat','(\d+)$|(cat)$','gm',
    '$'+#96,'xx'+#10+'bobx123'+#10+'bob');
  ExpectReplacement('x123'+#10+'bobcat'+#10+'no','(\d{2})$|(cat)$','gm',
    '[$1/$2]','x1[23/]'+#10+'bob[/cat]'+#10+'no');
  ExpectReplacement('x123'+#10+'bobcat'+#10+'no','(\d{2,3}?)$|(ca+t)$','gm',
    '[$1/$2]','x[123/]'+#10+'bob[/cat]'+#10+'no');
  ExpectReplacement('x123'+#10+'bobcat','(\d+?)$|(cat)$','gm',
    '[$1/$2]','x[123/]'+#10+'bob[/cat]');
  ExpectReplacement('猫猫'+#10+'123','^(\x{732b}+)$|^(\d+)$','gmu',
    '[$1/$2]','[猫猫/]'+#10+'[/123]');
  ExpectReplacement('x123'+#10+'猫猫','(\d{2})$|(\N{U+732B}+)$','gmu',
    '[$1/$2]','x1[23/]'+#10+'[/猫猫]');
  ExpectReplacement('<<<'+#10+'123','^(\c|+)$|^(\d+)$','gm',
    '[$1/$2]','[<<</]'+#10+'[/123]');
  ExpectReplacement('12'+#10+'cat','^(\d+)\cJ(cat)$|^(other)$','m',
    '[$1/$2/$3]','[12/cat/]');
  ExpectReplacement('(|)12'+#10+'cat',
    '^(\Q(|)\E\d+)$|^(cat)$','gm','[$1/$2]','[(|)12/]'+#10+'[/cat]');
  ExpectReplacement('a '+#9+'b'+#10+'123','^(a\h+b)$|^(\d+)$','gm',
    '[$1/$2]','[a '+#9+'b/]'+#10+'[/123]');
  ExpectReplacement('first'+#13+#10+'second','^(first)\R(second)|(else)','m',
    '[$1/$2/$3]','[first/second/]');
  ExpectReplacement('a '+#9+'b'+#10+'123','^(a[\h]+b)$|^(\d+)$','gm',
    '[$1/$2]','[a '+#9+'b/]'+#10+'[/123]');
  ExpectReplacement('a bb'+#10+'123','^(a[^\v]+)$|^(\d+)$','gm',
    '[$1/$2]','[a bb/]'+#10+'[/123]');
  ExpectReplacement('猫é'+#10+'123','^(\p{L}+)$|^(\d+)$','gmu',
    '[$1/$2]','[猫é/]'+#10+'[/123]');
  ExpectReplacement('abc'+#10+'123','^(\d+)$|^(\P{Cc}+)$','gmu',
    '[$1/$2]','[/abc]'+#10+'[123/]');
  ExpectReplacement('12'+#10+'cat'+#13+'dog'+#10+'34',
    '(*LF)^(\d+)$|^(.+g)$','gm','[$1/$2]','[12/]'+#10+'[/cat'+#13+'dog]'+#10+'[34/]');
  ExpectReplacement('猫'+#10+'١٢'+#10+'é',
    '(*UCP)^(\d+)$|^([\p{L}]+)$','gmu','[$1/$2]','[/猫]'+#10+'[١٢/]'+#10+'[/é]');
  ExpectReplacement('猫猫!'+#10+'123a'+#10+'123!',
    '(*UCP)^\b(\p{L}+)\b|^\b(\d+)\b','gmu','[$1/$2]',
    '[猫猫/]!'+#10+'123a'+#10+'[/123]!');
  ExpectReplacement('123x'+#10+'cat',
    '^(\d+)\B|^(cat)\b','gm','[$1/$2]','[123/]x'+#10+'[/cat]');
  ExpectReplacement('x123'+#10,'(\d+)\Z|(cat)','', '[$1/$2]', 'x[123/]'+#10);
  ExpectReplacement('x123'+#10+'cat','(\d+)\Z|(cat)','', '[$1/$2]', 'x123'+#10+'[/cat]');
  ExpectReplacement('12 cat','\G(\d+)|(cat)','','[$1/$2]','[12/] cat');
  ExpectReplacement('x12 cat','\G(\d+)|(cat)','','[$1/$2]','x12 [/cat]');
  ExpectReplacement('cat'+#10+'!'+#10,'(\b)$|(\B)$','gm',
    '[$1/$2]','cat[/]'+#10+'![/]'+#10+'[/]');
  ExpectReplacement('١٢'+#10+'猫'+#13+'é',
    '(*LF)(*UCP)^(\d+)$|^(.+é)$','gmu','[$1/$2]','[١٢/]'+#10+'[/猫'+#13+'é]');
  ExpectReplacement('١٢'+#10+'猫'+#13+'é',
    '(*UCP)(*LF)^(\d+)$|^(.+é)$','gmu','[$1/$2]','[١٢/]'+#10+'[/猫'+#13+'é]');
  ExpectReplacement('123'+#10+'456'+#10+'cat',
    '\A(\d+)|^(cat)','gm','[$1/$2]','[123/]'+#10+'456'+#10+'[/cat]');
  ExpectReplacement('123'+#10+'cat'+#10+'456',
    '(\d+)\z|(cat)$','gm','[$1/$2]','123'+#10+'[/cat]'+#10+'[456/]');
  ExpectReplacement('123'+#10+'cat'+#10+'456'+#10,
    '(\d+)\Z|(cat)$','gm','[$1/$2]','123'+#10+'[/cat]'+#10+'[456/]'+#10);
  ExpectReplacement('x123'+#10+'cat'+#10+'456',
    '(\d+)$|(\b)$','gm','[$1/$2]','x[123/][/]'+#10+'cat[/]'+#10+'[456/][/]');
  ExpectReplacement('x123'+#10+'cat',
    '(?<digits>\d*)$|(cat)$','gm','[$<digits>/$2]','x[123/][/]'+#10+'[/cat][/]');
  ExpectReplacement('123'+#10+'cat'+#10+'456',
    '(\d*)$|(cat)$','g','[$1/$2]','123'+#10+'cat'+#10+'[456/][/]');
  ExpectReplacement('prefix'+#10+'start'+#10+'456',
    '(start\n\d+)$|(cat)$','g','[$1/$2]','prefix'+#10+'[start'+#10+'456/]');
  ExpectReplacement('prefix:'+ #10 +'456',
    '(:.*)$|(cat)$','gs','[$1/$2]','prefix[:'+#10+'456/]');
  ExpectReplacement('12'+#13+'a'+#10+'b'+#13+'34',
    '(*CR)^(\d+)$|^(.+b)$','gm','[$1/$2]','[12/]'+#13+'[/a'+#10+'b]'+#13+'[34/]');
  ExpectReplacement('12'+#13+#10+'cat'+#13+#10+'34',
    '(*CRLF)^(\d+)$|^(cat)$','gm','[$1/$2]','[12/]'+#13+#10+'[/cat]'+#13+#10+'[34/]');
  ExpectReplacement('12'+#13+'cat'+#13+#10+'34'+#10+'cat',
    '(*ANYCRLF)^(\d+)$|^(cat)$','gm','[$1/$2]',
    '[12/]'+#13+'[/cat]'+#13+#10+'[34/]'+#10+'[/cat]');
  ExpectReplacement('12'+#$E2#$80#$A8+'cat'+#13+#10+'34'+#$C2#$85+'cat',
    '(*ANY)^(\d+)$|^(cat)$','gm','[$1/$2]',
    '[12/]'+#$E2#$80#$A8+'[/cat]'+#13+#10+'[34/]'+#$C2#$85+'[/cat]');
  ExpectReplacement('12'+#$E2#$80#$A8+'猫é'+#$C2#$85+'34',
    '(*ANY)^([0-9]+)$|^(\p{L}+)$','gmu','[$1/$2]',
    '[12/]'+#$E2#$80#$A8+'[/猫é]'+#$C2#$85+'[34/]');
  ExpectReplacement('12'+#13+#10+'cat'+#13+#10+'34',
    '^(\d+)\r?$|^(cat)\r?$','gm','[$1/$2]','[12/]'+#10+'[/cat]'+#10+'[34/]');
  ExpectReplacement('12'+#0+'cat'+#0+'34',
    '(*NUL)^(\d+)$|^([a-z]+)$','gm','[$1/$2]','[12/]'+#0+'[/cat]'+#0+'[34/]');
  ExpectReplacement('a'+#$C2#$85+'12 cat',
    '(*BSR_ANYCRLF)(a\R\d+)|(cat)','','[$1/$2]','a'+#$C2#$85+'12 [/cat]');
  ExpectReplacement('a'+#$C2#$85+'12 cat',
    '(*BSR_UNICODE)(a\R\d+)|(cat)','','[$1/$2]','[a'+#$C2#$85+'12/] cat');
  ExpectReplacement('pre'+StringOfChar('b',1300)+'end','^pre(a{1200}|b{1300})end$','','[$1]',
    '['+StringOfChar('b',1300)+']');
  ExpectReplacement('pre'+StringOfChar('b',1300)+'end','^pre(?<outer>(?<run>a{1200}|b{1300}))end$','',
    '[$<run>:$<missing>:$1]','['+StringOfChar('b',1300)+'::'+StringOfChar('b',1300)+']');
  ExpectReplacement('pre'+StringOfChar('b',1300)+'end','^pre(?<run>a{1200,1200}|b{1300,1300}?)end$','',
    '[$<run>]','['+StringOfChar('b',1300)+']');
  ExpectReplacement('猫12 cat 003','(\d+)|(cat)','gu','[$1/$2]','猫[12/] [/cat] [003/]');
  ExpectReplacement('猫12 cat','(\d+)|(cat)','gu','$&/$'+#39,'猫12/ cat cat/');
  ExpectReplacement('猫$12 cat','(\d+)|(cat)','gu','[$'+#96+'/$1/$2]',
    '猫$[猫$/12/] [猫$12 //cat]');
  ExpectReplacement('猫12cat cat 003','(\d+)|\b(cat)','gu','[$1/$2]','猫[12/]cat [/cat] [003/]');
  ExpectReplacement('12cat 34cat','(\d+)|\B(cat)','g','[$1/$2]','[12/][/cat] [34/][/cat]');
  ExpectReplacement('12-cat34 gap56','\G(\d+)|(-cat)','g','[$1/$2]',
    '[12/][/-cat][34/] gap56');
  ExpectReplacement('a'+#13+#10+'b12','(*CRLF)(\d+)|(\b)','g','[$1/$2]',
    '[/]a[/]'+#13+#10+'[/]b[12/][/]');
  ExpectReplacement('start'+#10+'12'+#10+'cat'+#10+'start'+#10+'345',
    '^start\n(\d+)$|^(cat)$','gm','[$1/$2]','[12/]'+#10+'[/cat]'+#10+'[345/]');
  ExpectReplacement('x:start'+#13+#10+'12'+#13+#10+'cat'+#13+#10+'start'+#13+#10+'345',
    '(*CRLF)start\R(\d{2,3})$|^(cat)$','gm','[$1/$2]',
    'x:[12/]'+#13+#10+'[/cat]'+#13+#10+'[345/]');
  ExpectReplacement('12 cat 003','(?<outer>(?<run>\d+|cat))','g','[$<run>:$1:$2:$<missing>]',
    '[12:12:12:] [cat:cat:cat:] [003:003:003:]');
  ExpectReplacement('12 cat 003','(?:(?<number>\d+)|(cat))','g','[$<number>:$1:$2]',
    '[12:12:] [::cat] [003:003:]');
  ExpectReplacement('12'+#10+'cat'+#10+'x12',
    '^(?:(?<number>\d+)|(cat))$','gm','[$<number>:$1:$2]',
    '[12:12:]'+#10+'[::cat]'+#10+'x12');
  ExpectReplacement('12 cat 003','(?<whole>(?<number>\d+)|(cat))','g',
    '[$<whole>/$<number>/$1/$2/$3]','[12/12/12/12/] [cat//cat//cat] [003/003/003/003/]');
  ExpectReplacement('12'+#10+'cat'+#10+'x12',
    '^(?<whole>(?<number>\d+)|(cat))$','gm','[$<whole>/$<number>/$3]',
    '[12/12/]'+#10+'[cat//cat]'+#10+'x12');
  ExpectReplacement('pre12end precatend prexend',
    'pre(?:(?<number>\d+)|(cat))end','g','[$&/$<number>/$2]',
    '[pre12end/12/] [precatend//cat] prexend');
  ExpectReplacement('pre12end precatend prexend',
    'pre(?<whole>(?<number>\d+)|(cat))end','g','[$&/$<whole>/$<number>/$3]',
    '[pre12end/12/12/] [precatend/cat//cat] prexend');
  ExpectReplacement('pre12end precatend',
    '(?<outer>pre(?<inner>(?<number>\d+)|(cat))end)','g',
    '[$<outer>/$<inner>/$<number>/$4]','[pre12end/12/12/] [precatend/cat//cat]');
  ExpectReplacement('---left !!!right','-{3}(left)|!{3}(right)','g','[$1:$2]','[left:] [:right]');
  ExpectReplacement('head'+#10+#10+'left'+#10+'---right',
    '^head'+#10+'{2}(left)$|^-{3}(right)$','gm','[$1:$2]','[left:]'+#10+'[:right]');
  ExpectReplacement('猫猫left 𐐀𐐀right','猫{2}(left)|(𐐀{2})right','gu','[$1:$2]','[left:] [:𐐀𐐀]');
  ExpectReplacement('left right','(猫{0}left)|(𐐀{0}right)','gu','[$1:$2]','[left:] [:right]');
  ExpectReplacement('猫猫left ..right','\x{732b}{2}(left)|\.{2}(right)','g','[$1:$2]','[left:] [:right]');
  ExpectReplacement('left right','(\n{0}left)|(\cA{0}right)','g','[$1:$2]','[left:] [:right]');
  ExpectReplacement('left right','(a{0}left)|(b{0}right)','g','[$1:$2]','[left:] [:right]');
  ExpectReplacement('left right','(a{0})left|(b{0})right','g','[$1:$2]','[:] [:]');
  ExpectReplacement(StringOfChar('a',1200)+'z','(a{1200})|()','g','X','XXzX');
  ExpectReplacement('pre '+StringOfChar('b',1300)+'right / '+StringOfChar('a',1200)+'left end',
    'a{1200}(?<left>left)|b{1300}(?<right>right)','g','[$<left>:$<right>]','pre [:right] / [left:] end');
  ExpectReplacement(StringOfChar('a',1200)+'left / '+StringOfChar('b',1300)+'right',
    'a{1200}(left)|b{1300}(right)','g','[$1:$2]','[left:] / [:right]');
  ExpectReplacement(StringOfChar('b',1300)+'|right / '+StringOfChar('a',1200)+'left|',
    'a{1200}(left\|)|b{1300}(\|right)','g','[$1:$2]','[:|right] / [left|:]');
  ExpectReplacement(StringOfChar('b',1300)+'(|)right / '+StringOfChar('a',1200)+'left(|)',
    'a{1200}(left\Q(|)\E)|b{1300}(\Q(|)\Eright)','g','[$1:$2]','[:(|)right] / [left(|):]');
  ExpectReplacement(StringOfChar('a',1200)+'left / '+StringOfChar('b',1300)+'right',
    'a{1200}(left)|b{1300}(right)','g','[$12:$21:$02]','[left2:1:] / [2:right1:right]');
  ExpectReplacement('pre '+StringOfChar('b',1300)+' / '+StringOfChar('a',1200)+' end',
    'a{1200}|b{1300}','g','X','pre X / X end');
  ExpectFallback(StringOfChar('a',1200)+'left','^a{1200}(left)$|^b{1300}**(right)$','','$1:$2');
  ExpectReplacement(StringOfChar('a',1200),'^(a{1200})$|^(a{1200})$','','first'+RepeatUTF8('$2',1000),'first');
  ExpectReplacement(StringOfChar('b',1200)+':'+StringOfChar('a',1200),'(a{1200})|(b{1200})','','first'+RepeatUTF8('$1',1000),
    'first:'+StringOfChar('a',1200));
  ExpectReplacement(StringOfChar('b',1300)+'right','^a{1200}(left)$|^b{1300}(right)$','','$1:$2',':right');
  ExpectReplacement(StringOfChar('a',1200)+'left','^(?:a{1200})(left)$|^(?:b{1300})(right)$','','$1:$2','left:');
  ExpectReplacement(StringOfChar('b',1300)+'right','^(?:a{1200})(left)$|^(?:b{1300})(right)$','','$1:$2',':right');
  ExpectReplacement(StringOfChar('|',1200)+'left','^\|{1200}(left)$|^[b|]{1300}(right)$','','$1:$2','left:');
  ExpectReplacement(StringOfChar('b',1299)+'|right','^\|{1200}(left)$|^[b|]{1300}(right)$','','$1:$2',':right');
  ExpectReplacement(StringOfChar('a',1200)+'left','\Aa{1200}(left)\z|\Ab{1300}(right)\z','','$1:$2','left:');
  ExpectReplacement(StringOfChar('b',1300)+'right','\Aa{1200}(left)\z|\Ab{1300}(right)\z','','$1:$2',':right');
  ExpectReplacement(StringOfChar('a',1200)+'$','^(a{1200})\$$|^(b{1300})$','','matched','matched');
  ExpectReplacement(StringOfChar('a',1200)+'$tail','^(a{1200})\$|^(b{1300})$','','matched','matchedtail');
  ExpectReplacement('header'+#10+StringOfChar('b',1300)+'right'+#10+StringOfChar('a',1200)+'left',
    '^a{1200}(left)$|^b{1300}(right)$','m','$1:$2','header'+#10+':right'+#10+StringOfChar('a',1200)+'left');
  ExpectReplacement('header'+#10+StringOfChar('b',1300)+'right'+#10+StringOfChar('a',1200)+'left'+#10,
    '^a{1200}(left)$|^b{1300}(right)$','gm','$1:$2','header'+#10+':right'+#10+'left:'+#10);
  ExpectReplacement(StringOfChar('x',5000)+#10+StringOfChar('y',4500),
    '^a{1200}(left)$|^b{1300}(right)$','gm','$'+#96+'$'+#96+'$'+#39+'$'+#39,
    StringOfChar('x',5000)+#10+StringOfChar('y',4500));
  ExpectReplacement('$1 header'+#10+StringOfChar('a',1200)+'left'+#10+'$2 footer',
    '^a{1200}(left)$|^b{1300}(right)$','gm','$'+#96+'[$1]$'+#39,
    '$1 header'+#10+'$1 header'+#10+'[left]'+#10+'$2 footer'+#10+'$2 footer');
  ExpectReplacement(StringOfChar('b',1300)+'right'+#13+#10+StringOfChar('a',1200)+'left',
    '^a{1200}(left)$|^b{1300}(right)$','gm','$1:$2',StringOfChar('b',1300)+'right'+#13+#10+'left:');
  ExpectReplacement('pre '+StringOfChar('b',1300)+'right '+StringOfChar('a',1200)+'left',
    'a{1200}(left)|b{1300}(right)','','$1:$2','pre :right '+StringOfChar('a',1200)+'left');
  ExpectReplacement(StringOfChar('b',1300)+'right tail','^a{1200}(left)|^b{1300}(right)','','$1:$2',':right tail');
  ExpectReplacement(StringOfChar('a',1200)+'.','^(?<run>a{1200})(?<delimiter>\.)$','','[$<delimiter>]','[.]');
  ExpectReplacement('start'+StringOfChar('a',1200)+'end','^(start)(a{1200})(end)$','','$3:$1','end:start');
  ExpectReplacement(StringOfChar('a',1200)+':'+StringOfChar('b',1300),
    '^(?<left>a{1200}):(?<right>b{1300})$','','[$<right>:$<left>]',
    '['+StringOfChar('b',1300)+':'+StringOfChar('a',1200)+']');
  ExpectReplacement(StringOfChar('a',1200)+':'+StringOfChar('b',1300),
    '^(?<left>a{2}){600}:(?<right>b{1300})$','','[$<left>:$<right>]','[aa:'+StringOfChar('b',1300)+']');
  ExpectReplacement('START'+StringOfChar('.',1200)+'END','^START(?<run>\.{2}){600}END$','','[$<run>]','[..]');
  ExpectReplacement('START'+StringOfChar('.',1200)+'END','^START(?<run>\.{1001,1200}?)END$','','[$<run>]',
    '['+StringOfChar('.',1200)+']');
  ExpectReplacement(StringOfChar('.',1200)+'END','^(?<run>\.{1001,1200}?)END$','','[$<run>]',
    '['+StringOfChar('.',1200)+']');
  ExpectReplacement(StringOfChar('.',1200)+'!','^(?<last>\.{2}){600}!$','','[$<last>]','[..]');
  ExpectReplacement(StringOfChar('.',1200)+'!','^(?<run>\.{1001,1200})!$','','[$<run>]',
    '['+StringOfChar('.',1200)+']');
  ExpectReplacement(StringOfChar('a',1199)+'A!','^(?<run>a{1001,1200}?)','i','[$<run>]',
    '['+StringOfChar('a',1001)+']'+StringOfChar('a',198)+'A!');
  ExpectReplacement(StringOfChar('a',1199)+'A!','^(?<run>a{1001,}?)!','i','[$<run>]',
    '['+StringOfChar('a',1199)+'A]');
  ExpectReplacement(StringOfChar('a',2398)+'AA!','^(?:a{2}){1200}!$','i','matched','matched');
  ExpectReplacement(StringOfChar('a',2398)+'AA!','^(?<last>a{2}){1200}!$','i','[$<last>]','[AA]');
  ExpectReplacement(StringOfChar('a',2398)+'AA!','^(?<last>a{2}){1,1200}?!$','i','[$<last>]','[AA]');
  ExpectReplacement(StringOfChar('a',2398)+'AA!','^(?<last>a{2}){1199,}?','i','[$<last>]','[aa]AA!');
  ExpectReplacement(StringOfChar('a',2398)+'AA!','^(?<last>a{2}){1,1200}?','i','[$<last>]',
    '[aa]'+StringOfChar('a',2396)+'AA!');
  ExpectReplacement(StringOfChar('a',1200)+StringOfChar('A',1200)+'!',
    '^(?<last>a{1200}){2}!$','i','[$<last>]','['+StringOfChar('A',1200)+']');
  ExpectReplacement(StringOfChar('a',1999),'(?:a{1000}){2}','','matched',StringOfChar('a',1999));
  ExpectReplacement(StringOfChar('a',1000)+StringOfChar('A',1000)+'!',
    '(a{1000}){2}','i','$1',StringOfChar('A',1000)+'!');
  ExpectReplacement(StringOfChar('a',1000)+StringOfChar('A',1000)+'!',
    '(?<last>a{1000}){2}','i','$<last>',StringOfChar('A',1000)+'!');
  ExpectReplacement(StringOfChar('a',1000)+StringOfChar('A',1000),
    '(a{1000}){1,2}','i','[$1]','['+StringOfChar('A',1000)+']');
  ExpectReplacement(StringOfChar('a',1000)+StringOfChar('A',1000),
    '(?<last>a{1000}){1,2}?','i','[$<last>]','['+StringOfChar('a',1000)+']'+StringOfChar('A',1000));
  ExpectReplacement(StringOfChar('a',1000),
    '(a{1000}){0,2}?','','[$1]','[]'+StringOfChar('a',1000));
  ExpectReplacement(StringOfChar('a',2000),'\A(?:a{1000}){2}\z','','X','X');
  ExpectReplacement(StringOfChar('a',2000)+'!','\A(?:a{1000}){2}\z','','X',StringOfChar('a',2000)+'!');
  ExpectReplacement('before'+#10+StringOfChar('a',2000)+#10+'after',
    '^(?:a{1000}){2}$','m','X','before'+#10+'X'+#10+'after');
  ExpectReplacement(StringOfChar('a',600)+StringOfChar('A',600)+StringOfChar('a',600),
    '(a{600}){2,}','i','[$1]','['+StringOfChar('a',600)+']');
  ExpectReplacement(StringOfChar('a',600)+StringOfChar('A',600)+StringOfChar('a',600),
    '(a{600}){2,}?','i','[$1]','['+StringOfChar('A',600)+']'+StringOfChar('a',600));
  ExpectReplacement(StringOfChar('a',600)+'b'+StringOfChar('a',601)+'b',
    '((?<inner>a{600,601}b)?){2,}','','[$1:$<inner>]','['+StringOfChar('a',601)+'b:'+StringOfChar('a',601)+'b]');
  ExpectReplacement(StringOfChar('a',600)+'b'+StringOfChar('a',601)+'b',
    '\A(a{600,601}b){2}\z','','$1',StringOfChar('a',601)+'b');
  ExpectReplacement(StringOfChar('a',600)+'b'+StringOfChar('a',600)+'b',
    '(?:a{600,601}b){1,2}','','X','X');
  ExpectReplacement(StringOfChar('a',600)+'b'+StringOfChar('a',600)+'b',
    '(?:a{600,601}b){1,2}?','','X','X'+StringOfChar('a',600)+'b');
  ExpectReplacement(StringOfChar('a',600)+'b'+StringOfChar('a',601)+'b',
    '(a{600,601}b){1,2}','','[$1:$2]','['+StringOfChar('a',601)+'b:$2]');
  ExpectReplacement(StringOfChar('a',600)+'b'+StringOfChar('a',601)+'b',
    '(?<last>a{600,601}b){1,2}?','','[$<last>]','['+StringOfChar('a',600)+'b]'+StringOfChar('a',601)+'b');
  ExpectReplacement(StringOfChar('a',600)+'b',
    '(a{600,601}b){0,2}?','','[$1:$2]','[:$2]'+StringOfChar('a',600)+'b');
  ExpectReplacement('x','(a{600,601}b){0,2}','','[$1:$2]','[:$2]x');
  ExpectReplacement(StringOfChar('a',600)+'b'+StringOfChar('a',601)+'b'+StringOfChar('a',600)+'b',
    '(a{600,601}b){2,}?','','[$1]','['+StringOfChar('a',601)+'b]'+StringOfChar('a',600)+'b');
  ExpectReplacement(StringReplace(StringOfChar('x',64),'x',StringOfChar('a',16)+'b',[rfReplaceAll])+StringOfChar('a',17)+'b',
    '(a{16,17}b){64,65}','','[$1]','['+StringOfChar('a',17)+'b]');
  ExpectReplacement('x'+StringOfChar('a',1200),'((?<prefix>x)?a{600}){2}','','$<prefix>:$1:$3',
    'x:'+StringOfChar('a',600)+':$3');
  ExpectReplacement('x'+StringOfChar('a',1200),'((?<prefix>x)?a{600}){1,2}','','$<prefix>:$1:$3',
    'x:'+StringOfChar('a',600)+':$3');
  ExpectReplacement('x'+StringOfChar('a',1200),'((?<prefix>x)?a{600}){1,2}?','','$<prefix>:$1:$3',
    'x:x'+StringOfChar('a',600)+':$3'+StringOfChar('a',600));
  ExpectReplacement('x'+StringOfChar('a',600)+'y'+StringOfChar('a',1200),
    '((?<prefix>[xy])?a{600}){2,}','','$<prefix>:$1:$3','y:'+StringOfChar('a',600)+':$3');
  ExpectReplacement(StringOfChar('a',1200),'(?:(?:a{600})?){1,2}','','X','X');
  ExpectReplacement(StringOfChar('a',1200),'(?:(?:a{600})?){1,2}?','','X','X'+StringOfChar('a',600));
  ExpectReplacement(StringOfChar('a',1800),'(?:(?:a{600})?){2,}','','X','X');
  ExpectReplacement(StringOfChar('a',1800),'(?:(?:a{600})?){2,}?','','X','X'+StringOfChar('a',600));
  ExpectReplacement(StringOfChar('a',600),'((?:a{600})?){1,2}','','[$1]','[]');
  ExpectReplacement(StringOfChar('a',600),'((?:a{600})?){1,2}?','','[$1]','['+StringOfChar('a',600)+']');
  ExpectReplacement(StringOfChar('a',1800),'((?:a{600})?){2,}','','[$1]','['+StringOfChar('a',600)+']');
  ExpectReplacement(StringOfChar('a',1800),'((?:a{600})?){2,}?','','[$1]',
    '['+StringOfChar('a',600)+']'+StringOfChar('a',600));
  ExpectReplacement('!','((?:a{600})?){2,}','','[$1]','[]!');
  ExpectReplacement(StringOfChar('a',1800),'((?<inner>a{600})?){2,}','','[$1:$<inner>]',
    '['+StringOfChar('a',600)+':'+StringOfChar('a',600)+']');
  ExpectReplacement(StringOfChar('a',1800),'((?<inner>a{600})?){2,}?','','[$1:$<inner>]',
    '['+StringOfChar('a',600)+':'+StringOfChar('a',600)+']'+StringOfChar('a',600));
  ExpectReplacement(StringOfChar('a',1800),'(?:(a{600})?){2,}','','[$1]',
    '['+StringOfChar('a',600)+']');
  ExpectReplacement('!','((?<inner>a{600})?){2,}','','[$1:$<inner>]','[:]!');
  ExpectReplacement(StringOfChar('a',601)+'b!', '^((?<inner>a{600,601}b)?){1,}!$','','[$1:$<inner>]',
    '['+StringOfChar('a',601)+'b:'+StringOfChar('a',601)+'b]');
  ExpectReplacement('!', '^((?<inner>a{600,601}b)?){1,}!$','','[$1:$<inner>]','[:]');
  ExpectReplacement(StringOfChar('a',601)+'b!', '((?<inner>a{600,601}b)?){2,}','','[$1:$<inner>]','[:]!');
  ExpectReplacement('prefix '+StringOfChar('a',601)+'b! suffix', '((?<inner>a{600,601}b)?){1,}!','','[$1:$<inner>]',
    'prefix ['+StringOfChar('a',601)+'b:'+StringOfChar('a',601)+'b] suffix');
  ExpectReplacement(StringOfChar('a',1201),'((?<inner>a{600,601})?){2,}','','[$1:$<inner>]',
    '['+StringOfChar('a',600)+':'+StringOfChar('a',600)+']');
  ExpectReplacement(StringOfChar('a',1201),'((?<inner>a{600,601})?){2,}?','','[$1:$<inner>]',
    '['+StringOfChar('a',600)+':'+StringOfChar('a',600)+']');
  ExpectReplacement(StringOfChar('a',600)+'b'+StringOfChar('a',601)+'b',
    '((?<inner>a{600,601}b)?){1,}','','[$1:$<inner>]','['+StringOfChar('a',601)+'b:'+StringOfChar('a',601)+'b]');
  ExpectReplacement(StringOfChar('a',600)+'b'+StringOfChar('a',601)+'b',
    '((?<inner>a{600,601}b)?){1,}?','','[$1:$<inner>]',
    '['+StringOfChar('a',600)+'b:'+StringOfChar('a',600)+'b]'+StringOfChar('a',601)+'b');
  ExpectReplacement(StringOfChar('a',600)+'b'+StringOfChar('c',601)+'d',
    '((?<inner>a{600}b|c{601}d)?){1,}','','[$1:$<inner>]',
    '['+StringOfChar('c',601)+'d:'+StringOfChar('c',601)+'d]');
  ExpectReplacement(StringOfChar('a',600)+'b'+StringOfChar('c',601)+'d'+StringOfChar('a',600)+'b',
    '((?<inner>a{600}b|c{601}d)?){2,}?','','[$1:$<inner>]',
    '['+StringOfChar('c',601)+'d:'+StringOfChar('c',601)+'d]'+StringOfChar('a',600)+'b');
  ExpectReplacement(StringOfChar('a',1800),'((?<inner>a{600})?){2,1000}','','[$1:$<inner>]',
    '[:'+StringOfChar('a',600)+']');
  ExpectReplacement(StringOfChar('a',1800),'((?<inner>a{600})?){2,1000}?','','[$1:$<inner>]',
    '['+StringOfChar('a',600)+':'+StringOfChar('a',600)+']'+StringOfChar('a',600));
  if ParamStr(1)='portable' then
    ExpectFallback('a','('+StringOfChar('(',20)+'a?'+StringOfChar(')',20)+'){500}','','X');
  ExpectReplacement(StringOfChar('a',1200),'^((?<inner>a{600})??){1,2}$','','[$1:$<inner>]',
    '['+StringOfChar('a',600)+':'+StringOfChar('a',600)+']');
  ExpectReplacement(StringOfChar('a',600),'^((?<inner>a{600})??){1,2}$','','[$1:$<inner>]',
    '['+StringOfChar('a',600)+':'+StringOfChar('a',600)+']');
  // The maximum parseable counts must not corrupt the width bound or
  // displace a suffix when the consuming iteration cannot fit.
  ExpectReplacement('!','^((?:a{1000}b{1000})?){1,1000}!$','','[$1]','[]');
  ExpectReplacement(StringOfChar('a',600)+'!','^(?:(?<inner>a{600})?){1,10000}!$','','[$<inner>]',
    '['+StringOfChar('a',600)+']');
  ExpectReplacement(StringOfChar('a',600)+'!','^(?:(?<inner>a{600})??){1,10000}?!$','','[$<inner>]',
    '['+StringOfChar('a',600)+']');
  ExpectReplacement(StringOfChar('a',1000)+'!', '^((?:a{1000}b{1000})?){1,1000}!$','','X',
    StringOfChar('a',1000)+'!');
  ExpectReplacement(StringOfChar('a',599)+'Ab'+StringOfChar('a',599)+'Ab!',
    '^(?:(?<last>a{600})?b?){2,20}?!$','i','[$<last>]','['+StringOfChar('a',599)+'A]');
  ExpectReplacement(StringOfChar('a',27)+'Ab'+StringOfChar('a',27)+'Ab!',
    '^(?:(?<last>a{28})?b?){2,1000}?!$','i','[$<last>]','['+StringOfChar('a',27)+'A]');
  ExpectReplacement(StringOfChar('a',27)+'Ab'+StringOfChar('a',27)+'Ab!',
    '^(?:(?<last>a{28})?b?){2,}?!$','i','[$<last>]','['+StringOfChar('a',27)+'A]');
  ExpectReplacement(StringOfChar('a',27)+'Ab!',
    '^(?:(?<last>a{28})?b?){2,}?!$','i','[$<last>]','[]');
  ExpectReplacement(StringOfChar('a',18)+'b'+StringOfChar('a',18)+'b'+StringOfChar('a',17)+'Ab!',
    '^(?:(?<last>a{18})?b?){2,}?!$','i','[$<last>]','['+StringOfChar('a',17)+'A]');
  ExpectReplacement('aaaBaaab!',
    '^(?:(?<last>(?<stem>a{3})b)?c?){2,}?!$','i','[$<last>/$<stem>]','[aaab/aaa]');
  ExpectReplacement(StringOfChar('a',30)+StringOfChar('b',31)+'!',
    '^(?:(?<left>a{30}(?<inner>b{31})?)?(?<right>c{32})?){2,}?!$','i','[$<left>/$<inner>/$<right>]',
    '[//]');
  ExpectReplacement(StringOfChar('a',30)+StringOfChar('b',31)+StringOfChar('a',30)+'!',
    '^(?:(?<left>a{30}(?<inner>b{31})?)?(?<right>c{32})?){2,}?!$','i','[$<left>/$<inner>/$<right>]',
    '['+StringOfChar('a',30)+'//]');
  ExpectReplacement('aaaB!ccc!', '(?:(?<left>a{3}(?<inner>b)?)?(?<right>c{3})?){2,}?!',
    'gi','[$<left>/$<inner>/$<right>]','[//][//]');
  ExpectReplacement(StringOfChar('a',600)+StringOfChar('b',699)+'B!',
    '^(?:(?<inner>a{600}|b{700})?){1,10000}!$','i','[$<inner>/$1]',
    '['+StringOfChar('b',699)+'B/'+StringOfChar('b',699)+'B]');
  ExpectReplacement(StringOfChar('a',600)+StringOfChar('b',699)+'B!',
    '^(?:(?<inner>a{600}|b{700})?){1,}!$','i','[$<inner>/$1]',
    '['+StringOfChar('b',699)+'B/'+StringOfChar('b',699)+'B]');
  ExpectReplacement(StringOfChar('a',600)+'x'+StringOfChar('b',700)+'!',
    '^(?:(?<inner>(?:a{600}|b{700})(?<mark>x)?)?){1,10000}!$','','[$<mark>]','[]');
  ExpectReplacement(StringOfChar('a',600)+'x'+StringOfChar('b',700)+'!',
    '^(?:(?<inner>(?:a{600}|b{700})(?<mark>x)?)?){1,}!$','','[$<mark>]','[]');
  ExpectReplacement(StringOfChar('a',601)+StringOfChar('b',701)+'!',
    '^(?:(?<inner>a{600,602}|b{700,702}?)?){1,10000}!$','','[$<inner>]',
    '['+StringOfChar('b',701)+']');
  ExpectReplacement('aaaa!', '^(?:(?<inner>a{2,4}?|b{3})?){1,10000}!$','','[$<inner>]','[aa]');
  ExpectReplacement('aaaa!', '^(?:(?<inner>a{2,4}|b{3})?){1,10000}!$','','[$<inner>]','[aaaa]');
  ExpectReplacement(StringOfChar('a',601)+'x'+StringOfChar('b',701)+'yy!',
    '^(?:(?<inner>a{600,602}x|b{700,702}?y{1,2})?){1,10000}!$','','[$<inner>]',
    '['+StringOfChar('b',701)+'yy]');
  ExpectReplacement('aaaaab!', '^(?:(?<inner>a{2,4}ab|a{2,4}b)?){1,10000}!$','','[$<inner>]','[aaaaab]');
  ExpectReplacement(StringOfChar('a',601)+'x'+StringOfChar('c',701)+'yy!',
    '^(?:(?<inner>a{600,602}x|(?:b{700,702}|c{700,702}?)y{1,2})?){1,10000}!$','','[$<inner>]',
    '['+StringOfChar('c',701)+'yy]');
  ExpectReplacement(StringOfChar('a',601)+'x'+StringOfChar('b',700)+StringOfChar('c',701)+'yy!',
    '^(?:(?<inner>a{600,602}x|(?:b{700,702}|c{700,702}?){2,3}y{1,2})?){1,10000}!$','','[$<inner>]',
    '['+StringOfChar('b',700)+StringOfChar('c',701)+'yy]');
  ExpectReplacement('ababab!', '^(?:(?<inner>(?:ab|c){1,2}?|d)?){1,10000}!$','','[$<inner>]','[ab]');
  ExpectReplacement(StringOfChar('a',601)+'x'+StringOfChar('c',701)+StringOfChar('y',601)+'!',
    '^(?:(?<inner>a{600,602}x|(?:b{700,702}|c{700,702}?)*y{600,602})?){1,10000}!$','','[$<inner>]',
    '['+StringOfChar('c',701)+StringOfChar('y',601)+']');
  ExpectReplacement(StringOfChar('a',601)+'x'+StringOfChar('c',701)+'yy!',
    '^(?:(?<inner>a{600,602}x|(?:b{700,702}|c{700,702}?)*y{1,2})?){1,10000}!$','','[$<inner>]',
    '['+StringOfChar('c',701)+'yy]');
  ExpectReplacement('ayy!', '^(?:(?<inner>a|(?:ab|c)*y{1,2})?){1,10000}!$','','[$<inner>]','[yy]');
  ExpectReplacement('abccy!', '^(?:(?<inner>(?:ab|c){1,}?y|d)?){1,10000}!$','','[$<inner>]','[abccy]');
  ExpectReplacement('abccz!', '^(?:(?<inner>(?:ab|c){1,}?y|d)?){1,10000}!$','','[$<inner>]','abccz!');
  ExpectReplacement(StringOfChar('a',601)+'x'+StringOfChar('y',601)+'!',
    '^(?:(?<inner>a{600,602}x|(?:b{700,702}|c{0,702}?){2}y{600,602})?){1,10000}!$','','[$<inner>]',
    '['+StringOfChar('y',601)+']');
  ExpectReplacement('abyy!', '^(?:(?<inner>ab|(?:c?|d){2}yy)?){1,10000}!$','','[$<inner>]','[yy]');
  ExpectReplacement('abdddyy!', '^(?:(?<inner>ab|(?:c??|d){1,}yy)?){1,10000}!$','','[$<inner>]','[dddyy]');
  ExpectReplacement('abyy!', '^(?:(?<inner>ab|(?:c?|d)*yy)?){1,10000}!$','','[$<inner>]','[yy]');
  ExpectReplacement('abdddyy!', '^(?:(?<inner>ab|(?:c??|d)*?yy)?){1,10000}!$','','[$<inner>]','[dddyy]');
  ExpectReplacement('abddyy!', '^(?:(?<inner>ab|(?:c??|d){1,2}yy)?){1,10000}!$','','[$<inner>]','[ddyy]');
  ExpectReplacement('abyy!', '^(?:(?<inner>ab|(?:c?|d){1,2}?yy)?){1,10000}!$','','[$<inner>]','[yy]');
  ExpectReplacement('axy!', '^(?:(?<inner>a|(?:c??|x){0,1}y)?){1,10000}!$','','[$<inner>]','[xy]');
  ExpectReplacement('xy!', '^(?:(?<inner>(?:c??|x){0,1}y|z)?){1,10000}!$','','[$<inner>]','[xy]');
  ExpectReplacement(StringOfChar('a',600)+'x!',
    '^(?:(?<inner>(?:a{600}|b{700})(?<mark>x)?)?){2,10000}!$','','[$<mark>]','[]');
  ExpectReplacement(StringOfChar('a',600)+'x!',
    '^(?:(?<inner>(?:a{600}|b{700})(?<mark>x)?)?){1200,10000}?!$','','[$<inner>/$<mark>]','[/]');
  ExpectReplacement('aaab!', '^(?:(?<inner>(?:aa|aaa)b|c)?){1,10000}!$','','[$<inner>]','[aaab]');
  ExpectReplacement('aaab!', '^(?:(?<inner>a{2}|a{3}|b)?){1,2}!$','','[$<inner>]','[b]');
  ExpectReplacement('aaab?', '^(?:(?<inner>a{2}|a{3}|b)?){1,2}!$','','[$<inner>]','aaab?');
  ExpectReplacement('aaabbbb!', '^(?:(?<left>a{3})??(?<right>b{4})?){1200,10000}?!$','','[$<left>/$<right>]','[aaa/bbbb]');
  ExpectReplacement('aaabbbb!', '^(?:(?<left>a{3})?(?<right>b{4})??){1200,}?!$','','[$<left>/$<right>]','[/bbbb]');
  ExpectReplacement('bbbbaaa!', '^(?:(?<left>a{3})??(?<right>b{4})??){1200,10000}?!$','','[$<left>/$<right>]','[aaa/]');
  ExpectReplacement('bbbbaaa?', '^(?:(?<left>a{3})??(?<right>b{4})??){1200,}?!$','','[$<left>/$<right>]','bbbbaaa?');
  ExpectReplacement('bbbb!', '^(?:(?<left>a{3})??(?<right>b{4})?){1200,}?!$','','[$<left>/$<right>]','[/]');
  ExpectReplacement('aaabbbb!', '^(?:^(?<left>a{3})?(?<right>b{4})?){1200,10000}?!$','','[$<left>/$<right>]','[aaa/bbbb]');
  ExpectReplacement('bbbbaaa!', '^(?:^(?<left>a{3})?(?<right>b{4})?){1200,}?!$','','[$<left>/$<right>]','bbbbaaa!');
  ExpectReplacement('aaabbbb!', '^(?:\b(?<left>a{3})??(?<right>b{4})?){1200,10000}?!$','','[$<left>/$<right>]','[aaa/bbbb]');
  ExpectReplacement('aaa!', '^(?:(?<left>a{3})?\b(?<right>b{4})?){1200,}?!$','','[$<left>/$<right>]','[/]');
  ExpectReplacement('aaabbbb!', '^(?:(?<left>a{3})?(?<right>\Bb{4})??){1200,10000}?!$','','[$<left>/$<right>]','[/bbbb]');
  ExpectReplacement('aaabbbb?', '^(?:(?<left>^a{3})?(?<right>b{4})?){1200,}?!$','','[$<left>/$<right>]','aaabbbb?');
  ExpectReplacement('aaabbbb!', '^(?:(?:(?<left>a{3})?(?<right>b{4})?)?){1200,10000}?!$','','[$<left>/$<right>]','[/]');
  ExpectReplacement('bbbbaaa!', '^(?:(?:(?<left>a{3})?(?<right>b{4})?)?){1200,}?!$','','[$<left>/$<right>]','[/]');
  ExpectReplacement('aaabbbb!', '^(?:(?:(?<left>a{3})?(?<right>b{4})?)??){1200,10000}?!$','','[$<left>/$<right>]','[aaa/bbbb]');
  ExpectReplacement(StringOfChar('z',750)+'abc1234!', '(?:(?:(?<left>[a-c]{3})?(?<right>[0-9]{4})?)??){1200,10000}?!$','','[$<left>/$<right>]',StringOfChar('z',750)+'[abc/1234]');
  ExpectReplacement(StringOfChar('z',750)+'abc1234!', '(?:(?:(?<left>[^z0-9!]{3})?(?<right>[0-9]{4})?)??){1200,10000}?!$','','[$<left>/$<right>]',StringOfChar('z',750)+'[abc/1234]');
  ExpectReplacement(StringOfChar('z',750)+'AaABcDd!', '(?:(?:(?<left>a{3})?(?<right>[b-d]{4})?)??){1200,10000}?!$','i','[$<left>/$<right>]',StringOfChar('z',750)+'[AaA/BcDd]');
  ExpectReplacement(StringOfChar('z',750)+'123    !', '(?:(?:(?<left>\d{3})?(?<right>\s{4})?)??){1200,10000}?!$','','[$<left>/$<right>]',StringOfChar('z',750)+'[123/    ]');
  ExpectReplacement(StringReplace(StringOfChar('x',60),'x','aaabbbb!bbbb!aaa!',[rfReplaceAll]),
    '(?:(?:(?<left>a{3})?(?<right>b{4})?)??){1200,10000}?!','g','[$<left>/$<right>]',
    StringReplace(StringOfChar('x',60),'x','[aaa/bbbb][/bbbb][aaa/]',[rfReplaceAll]));
  ExpectReplacement(StringReplace(StringOfChar('x',1199),'x','a1',[rfReplaceAll])+'Z9!',
    '^(?:(?<pair>(?<first>[a-z])[0-9])??){1200,10000}?!$','i','[$<pair>/$<first>]','[Z9/Z]');
  ExpectReplacement(StringOfChar('a',2400)+'Aaa!',
    '^(?:(?<last>a{3})??){1200,}?!$','i','[$<last>]','[Aaa]');
  ExpectReplacement(StringOfChar('z',750)+'aaabbbb!', '(?:(?:(?<left>a{3})?(?<right>b{4})?)??){1200,10000}?!$','','[$<left>/$<right>]',StringOfChar('z',750)+'[aaa/bbbb]');
  ExpectReplacement('aaabbbb!', '^(?:(?:(?<left>a{3})?)?(?<right>b{4})??){1200,}?!$','','[$<left>/$<right>]','[/bbbb]');
  ExpectReplacement('aaabbbb!', '^(?:(?<left>a{3})??(?:(?<right>b{4})?)?){1200,10000}?!$','','[$<left>/$<right>]','[aaa/bbbb]');
  ExpectReplacement('aaa!', '^(?:(?<left>(?<right>a{3})?)??){1200,}?!$','','[$<left>/$<right>]','[aaa/aaa]');
  ExpectReplacement('aaa?', '^(?:(?:(?<left>a{3})?(?<right>b{4})?)?){1200,10000}?!$','','[$<left>/$<right>]','aaa?');
  ExpectReplacement('abc12xDFx!', '^(?:(?<left>[a-c]{3}|(?:[0-9]{2}|[D-F]{2})x)??){1200,10000}?!$','','[$<left>]','[DFx]');
  ExpectReplacement('123DFx  x!', '^(?:(?<left>\d{3}|(?:\s{2}|[D-F]{2})x)??){1200,10000}?!$','','[$<left>]','[  x]');
  ExpectReplacement('123abx!', '^(?:(?<left>[^a-z!]{3}|(?:[a-c]{2}|[d-f]{2})x)??){1200,10000}?!$','','[$<left>]','[abx]');
  ExpectReplacement('abc12xDFx?', '^(?:(?<left>[a-c]{3}|(?:[0-9]{2}|[D-F]{2})x)??){1200,10000}?!$','','[$<left>]','abc12xDFx?');
  ExpectReplacement(StringOfChar('z',750)+'abc12xDFx!', '(?:(?<left>[a-c]{3}|(?:[0-9]{2}|[D-F]{2})x)??){1200,10000}?!$','','[$<left>]',StringOfChar('z',750)+'[DFx]');
  ExpectReplacement(StringReplace(StringOfChar('z',400),'z','abc12xDFx',[rfReplaceAll])+'!',
    '^(?:(?<left>[a-c]{3}|(?:[0-9]{2}|[D-F]{2})x)??){1200,10000}?!$','','[$<left>]','[DFx]');
  ExpectReplacement(StringReplace(StringOfChar('z',400),'z','abc12xDFx',[rfReplaceAll])+'abc!',
    '^(?:(?<left>[a-c]{3}|(?:[0-9]{2}|[D-F]{2})x)??){1200,}?!$','','[$<left>]','[abc]');
  ExpectReplacement(StringReplace(StringOfChar('z',400),'z','abc12xDFx',[rfReplaceAll])+'abc!',
    '(?:(?<left>[a-c]{3}|(?:[0-9]{2}|[D-F]{2})x)??){1100,1200}?!$','','[$<left>]','abc[abc]');
  ExpectReplacement(StringReplace(StringOfChar('z',400),'z','abc12xDFx',[rfReplaceAll])+'abc!',
    '^(?:(?<left>[a-c]{3}|(?:[0-9]{2}|[D-F]{2})x)??){1100,1200}?!$','','[$<left>]',StringReplace(StringOfChar('z',400),'z','abc12xDFx',[rfReplaceAll])+'abc!');
  ExpectReplacement(StringReplace(StringOfChar('z',399),'z','aabbbcccc',[rfReplaceAll])+'ccccaa!',
    '^(?:(?<left>a{2}|b{3}|c{4})??){1100,1200}?!$','','[$<left>]','[aa]');
  ExpectReplacement(StringReplace(StringOfChar('z',400),'z','aabbbcccc',[rfReplaceAll])+'!',
    '^(?:(?<left>a{2}|b{3}|c{4})??){1100,1200}?!$','','[$<left>]','[cccc]');
  ExpectReplacement(StringReplace(StringOfChar('z',399),'z','abaccaddd',[rfReplaceAll])+'adddab!',
    '^(?:(?<left>[a-z]b|[a-m]c{2}|[a-f]d{3})??){1100,1200}?!$','','[$<left>]','[ab]');
  ExpectReplacement(StringReplace(StringOfChar('z',400),'z','abaccaddd',[rfReplaceAll])+'!',
    '^(?:(?<left>[a-z]b|[a-m]c{2}|[a-f]d{3})??){1100,1200}?!$','','[$<left>]','[addd]');
  ExpectReplacement(StringReplace(StringOfChar('z',600),'z','aabbb',[rfReplaceAll])+'!aa!!',
    '(?:(?:(?<left>a{2})|(?<right>b{3}))??){1100,1200}?!','g','[$<left>/$<right>]','[/bbb][aa/][/]');
  ExpectReplacement(StringReplace(StringOfChar('z',600),'z','aabbb',[rfReplaceAll])+'aa!',
    '(?:(?:(?<left>a{2})|(?<right>b{3}))??){1100,1200}?!','','[$1/$2]','aa[aa/]');
  ExpectReplacement(StringReplace(StringOfChar('z',600),'z','xaayzbbbq',[rfReplaceAll])+'!xaay!!',
    '(?:(?:x(?<left>a{2})y|z(?<right>b{3})q)??){1100,1200}?!','g','[$<left>/$<right>]','[/bbb][aa/][/]');
  ExpectReplacement(StringReplace(StringOfChar('z',600),'z','xaayzbbbq',[rfReplaceAll])+'xaay!',
    '(?:(?:x(?<left>a{2})y|z(?<right>b{3})q)??){1100,1200}?!','','[$1/$2]','xaay[aa/]');
  ExpectReplacement('abxyzzq!', '^(?:(?:ab|x(?<outer>y(?<inner>z{2}))q)??){1100,}?!$','','[$<outer>/$<inner>]','[yzz/zz]');
  ExpectReplacement(StringReplace(StringOfChar('z',600),'z','xaayzbbbq',[rfReplaceAll])+'!xaaaay!!',
    '(?:(?:x(?<left>a+)y|z(?<right>b+)q)??){1100,1200}?!','g','[$<left>/$<right>]','[/bbb][aaaa/][/]');
  ExpectReplacement(StringReplace(StringOfChar('z',600),'z','xaayzbbbq',[rfReplaceAll])+'xaay!',
    '(?:(?:x(?<left>a+)y|z(?<right>b+)q)??){1100,1200}?!','','[$1/$2]','xaay[aa/]');
  ExpectReplacement(StringReplace(StringOfChar('z',600),'z','x12yza3bq',[rfReplaceAll])+'!x3456y!!',
    '(?:(?:x(?<left>[0-9]+)y|z(?<right>[^q]+)q)??){1100,1200}?!','g','[$<left>/$<right>]','[/a3b][3456/][/]');
  ExpectReplacement(StringReplace(StringOfChar('z',600),'z','x12yza3bq',[rfReplaceAll])+'x12y!',
    '(?:(?:x(?<left>[0-9]+)y|z(?<right>[^q]+)q)??){1100,1200}?!','','[$1/$2]','x12y[12/]');
  ExpectReplacement('', '^(?:(?:x(?<left>[0-9]+)y|z(?<right>[^q]+)q)??){1100,1200}?$','','[$<left>/$<right>]','[/]');
  ExpectReplacement(StringReplace(StringOfChar('z',600),'z','x1200yza3bbq',[rfReplaceAll])+'!x345600y!!',
    '(?:(?:x(?<left>[0-9]+)00y|z(?<right>[^q]+)bq)??){1100,1200}?!','g','[$<left>/$<right>]','[/a3b][3456/][/]');
  ExpectReplacement(StringReplace(StringOfChar('z',600),'z','x1200yza3bbq',[rfReplaceAll])+'x1200y!',
    '(?:(?:x(?<left>[0-9]+)00y|z(?<right>[^q]+)bq)??){1100,1200}?!','','[$1/$2]','x1200y[12/]');
  ExpectReplacement(StringReplace(StringOfChar('z',600),'z','x1200za3bbb',[rfReplaceAll])+'!x345600!!',
    '(?:(?:x(?<left>[0-9]+)00|z(?<right>[a-c0-9]+)bb)??){1100,1200}?!','g','[$<left>/$<right>]','[/a3b][3456/][/]');
  ExpectReplacement(StringReplace(StringOfChar('z',600),'z','x1200za3bbb',[rfReplaceAll])+'x1200!',
    '(?:(?:x(?<left>[0-9]+)00|z(?<right>[a-c0-9]+)bb)??){1100,1200}?!','','[$1/$2]','x1200[12/]');
  ExpectReplacement('x1002300!', '^(?:(?:x(?<left>[0-9]+?)00|z(?<right>[a-c0-9]+)bb)??){1100,}?!$','','[$<left>/$<right>]','[10023/]');
  ExpectReplacement(StringOfChar('a',2402)+'!', '^(?:(?<last>a{2}|a{3})??){1100,1200}?!$','','[$<last>]','[aaa]');
  ExpectReplacement(StringOfChar('a',3599)+'!', '^(?:(?<last>a{3}|a{2})??){1100,1200}?!$','','[$<last>]','[aa]');
  ExpectReplacement(StringOfChar('a',3601)+'!', '^(?:(?<last>a{2}|a{3})??){1100,1200}?!$','','[$<last>]',StringOfChar('a',3601)+'!');
  ExpectReplacement(StringOfChar('a',2400)+'!', '^(?:(?<last>a{2}|a{3})??){1200}?!$','','[$<last>]','[aaa]');
  ExpectReplacement(StringOfChar('a',2400)+'!', '^(?:(?<last>a{2}|a{3})??){0,1200}?!$','','[$<last>]','[aa]');
  ExpectReplacement(StringOfChar('a',3602)+'!', '(?:(?:(?<left>a{2})|(?<right>a{3}))??){1100,1200}?!$','g','[$<left>/$<right>]','aa[/aaa]');
  ExpectReplacement(StringOfChar('a',2402)+'!', '^(?:(?:(?<left>a{2})|(?<right>a{3}))??){1100,1200}?!$','g','[$<left>/$<right>]','[/aaa]');
  ExpectReplacement(StringOfChar('a',3601)+'!aa!!', '(?:(?:(?<left>a{2})|(?<right>a{3}))??){1100,1200}?!','g','[$<left>/$<right>]','a[/aaa][aa/][/]');
  ExpectReplacement(StringOfChar('a',2402)+'?', '(?:(?:(?<left>a{2})|(?<right>a{3}))??){1100,1200}?!','g','[$<left>/$<right>]',StringOfChar('a',2402)+'?');
  ExpectReplacement(StringOfChar('a',2402)+'!'#10'xaa!'#10'aa!', '^(?:(?:(?<left>a{2})|(?<right>a{3}))??){1100,1200}?!$','gm','[$1/$2]','[/aaa]'#10'xaa!'#10'[aa/]');
  ExpectReplacement(StringOfChar('a',2399)+'!aa!!', '(?:(?:(?<left>a{2})(?<end>)|(?<start>)(?<right>a{3}))??){1200,}?!','g','[$<left>/$<end>/$<start>/$<right>]','[///aaa][aa///][///]');
  ExpectReplacement(StringOfChar('a',2402)+'!aa!!', '(?:(?:(?<left>a{2})(?<end>)|(?<start>)(?<right>a{3}))??){1100,1200}?!','g','[$<left>/$<end>/$<start>/$<right>]','[///aaa][aa///][///]');
  ExpectReplacement(StringOfChar('a',3599)+'!aa!!', '(?:(?:(?<left>a{2})(?<end>x{0})|(?<start>x{0})(?<right>a{3}))??){1100,1200}?!','g','[$1/$2/$3/$4]','[///aaa][aa///][///]');
  ExpectReplacement(StringOfChar('a',2400)+'!aa!!', '(?:(?:(?<left>a{2})(?<end>x{0})|(?<start>x{0})(?<right>a{3}))??){1200,}?!','g','[$1/$2/$3/$4]','[aa///][aa///][///]');
  ExpectReplacement(StringOfChar('a',2400)+'!aa!!', '(?:(?:(?<left>a{2,4})|(?<right>a{3,5}))??){1200,}?!','g','[$<left>/$<right>]','[aaaa/][aa/][/]');
  ExpectReplacement(StringOfChar('a',2400)+'!aa!!', '(?:(?:(?<left>a{2,4}?)|(?<right>a{3,5}))??){1200,}?!','g','[$<left>/$<right>]','[aa/][aa/][/]');
  ExpectReplacement(StringOfChar('a',3000)+'!aa!!', '(?:(?:(?<left>a{2,4})|(?<right>a{3,5}))??){1100,2000}?!','g','[$<left>/$<right>]','[aaaa/][aa/][/]');
  ExpectReplacement(StringOfChar('a',3000)+'!aa!!', '(?:(?:(?<left>a{2,4}?)|(?<right>a{3,5}))??){1100,2000}?!','g','[$<left>/$<right>]','[/aaaaa][aa/][/]');
  ExpectReplacement(StringOfChar('a',5999)+'!aa!!', '(?:(?:(?<left>a{2,4})|(?<right>a{3,5}))??){1100,1200}?!','g','[$<left>/$<right>]','[/aaaaa][aa/][/]');
  ExpectReplacement(StringOfChar('a',3016)+'!aaa!!', '(?:(?:a(?<left>a{1,3})a|(?<right>a{2,3})a{1,3})??){1200,}?!','g','[$<left>/$<right>]','[a/][a/][/]');
  ExpectReplacement(StringOfChar('a',3016)+'!aaa!!', '(?:(?:a(?<left>a{1,3}?)a|(?<right>a{2,3})a{1,3})??){1200,}?!','g','[$<left>/$<right>]','[aa/][a/][/]');
  ExpectReplacement(StringOfChar('a',19)+'!aaa!!', '(?:(?:a(?<left>a{1,3})a|(?<right>a{2,3})a{1,3})??){1199,1200}?!','g','[$<left>/$<right>]','[aa/][a/][/]');
  ExpectReplacement(StringOfChar('a',19)+'!aaa!!', '(?:(?:a(?<left>a{1,3}?)a|(?<right>a{2,3})a{1,3})??){1199,1200}?!','g','[$<left>/$<right>]','[/aaa][a/][/]');
  ExpectReplacement(StringOfChar('a',7199)+'!aaa!!', '(?:(?:a(?<left>a{1,3})a|(?<right>a{2,3})a{1,3})??){1100,1200}?!','g','[$<left>/$<right>]','[/aaa][a/][/]');
  ExpectReplacement(StringOfChar('a',3011)+'!aa!!', '(?:(?:a(?<left>a?)a|(?<right>a{0,2})aa)??){1200,}?!','g','[$<left>/$<right>]','[/][/][/]');
  ExpectReplacement(StringOfChar('a',3011)+'!aa!!', '(?:(?:a(?<left>a??)a|(?<right>a{0,2})aa)??){1200,}?!','g','[$<left>/$<right>]','[a/][/][/]');
  ExpectReplacement(StringOfChar('a',9)+'!aa!!', '(?:(?:a(?<left>a?)a|(?<right>a{0,2})aa)??){1199,1200}?!','g','[$<left>/$<right>]','[a/][/][/]');
  ExpectReplacement(StringOfChar('a',9)+'!aa!!', '(?:(?:a(?<left>a??)a|(?<right>a{0,2})aa)??){1199,1200}?!','g','[$<left>/$<right>]','[/aa][/][/]');
  ExpectReplacement(StringOfChar('a',4799)+'!aa!!', '(?:(?:a(?<left>a?)a|(?<right>a{0,2})aa)??){1100,1200}?!','g','[$<left>/$<right>]','[/aa][/][/]');
  ExpectReplacement(StringOfChar('a',2400)+'!aa!!', '(?:(?:(?<left>a{0,2})|(?<right>a{3}))??){1200,}?!','g','[$<left>/$<right>]','[aa/][aa/][/]');
  ExpectReplacement(StringOfChar('a',2400)+'!aa!!', '(?:(?:(?<left>a{0,2}?)|(?<right>a{3}))??){1200,}?!','g','[$<left>/$<right>]','[a/][a/][/]');
  ExpectReplacement(StringOfChar('a',9)+'!aa!!', '(?:(?:(?<left>a{0,2})|(?<right>a{3}))??){1199,1200}?!','g','[$<left>/$<right>]','[/aaa][aa/][/]');
  ExpectReplacement(StringOfChar('a',9)+'!aa!!', '(?:(?:(?<left>a{0,2}?)|(?<right>a{3}))??){1199,1200}?!','g','[$<left>/$<right>]','[/aaa][aa/][/]');
  ExpectReplacement(StringOfChar('a',3599)+'!aa!!', '(?:(?:(?<left>a{0,2})|(?<right>a{3}))??){1100,1200}?!','g','[$<left>/$<right>]','[/aaa][aa/][/]');
  ExpectReplacement(StringOfChar('a',2400)+'!aa!!', '(?:(?<last>a{0,2}?|a{0,3})??){1200,}?!','g','[$<last>]','[a][a][]');
  ExpectReplacement(StringOfChar('a',9)+'!aa!!', '(?:(?<last>a{0,2}?|a{0,3})??){1199,1200}?!','g','[$<last>]','[aaa][aa][]');
  ExpectReplacement(StringOfChar('a',4800)+'!aabbb!!', '(?:(?:(?<left>a+?)|(?<right>[ab]+))??){1200,}?!','g','[$<left>/$<right>]','[a/][/bbb][/]');
  ExpectReplacement(StringOfChar('a',6)+'!aabbb!!', '(?:(?:(?<left>a+)|(?<right>[ab]+))??){1199,1200}?!','g','[$<left>/$<right>]','[aaaaaa/][/aabbb][/]');
  ExpectReplacement(StringOfChar('a',6)+'!aabbb!!', '(?:(?:(?<left>a+?)|(?<right>[ab]+))??){1197,1200}?!','g','[$<left>/$<right>]','[aaaa/][/bbb][/]');
  ExpectReplacement(StringOfChar('a',103)+'!aabbb!!', '(?:(?:(?<left>a+?)|(?<right>[ab]+))??){1100,1200}?!','g','[$<left>/$<right>]','[aaaa/][/bbb][/]');
  ExpectReplacement(StringOfChar('a',4800)+'!aabbb!!', '(?:(?:(?<left>[a!]*)|(?<right>[ab]+))??){1200,}?!','g','[$<left>/$<right>]','[/bbb][/]');
  ExpectReplacement(StringOfChar('a',4800)+'!aabbb!!', '(?:(?:(?<left>[a!]*?)|(?<right>[ab]+))??){1200,}?!','g','[$<left>/$<right>]','[a/][/bbb][/]');
  ExpectReplacement(StringOfChar('a',6)+'!aabbb!!', '(?:(?:(?<left>[a!]*)|(?<right>[ab]+))??){1199,1200}?!','g','[$<left>/$<right>]','[aaaaaa/][/aabbb][/]');
  ExpectReplacement(StringOfChar('a',4801)+'!aabbb!!', '(?:(?:(?<left>a{1,3})|(?<right>[ab]+))??){1200,}?!','g','[$<left>/$<right>]','[a/][/bbb][/]');
  ExpectReplacement(StringOfChar('a',10)+'!aabbb!!', '(?:(?:(?<left>a{1,3})|(?<right>[ab]+))??){1197,1200}?!','g','[$<left>/$<right>]','[/aaaa][/bbb][/]');
  ExpectReplacement(StringOfChar('a',10)+'!aabbb!!', '(?:(?:(?<left>a{1,3}?)|(?<right>[ab]+))??){1197,1200}?!','g','[$<left>/$<right>]','[/aaaaaaaa][/bbb][/]');
  ExpectReplacement(StringOfChar('a',10)+'!aabbb!!', '(?:(?:(?<left>a{1,3})|(?<right>[ab]+))??){1199,1200}?!','g','[$<left>/$<right>]','[/aaaaaaaaaa][/aabbb][/]');
  ExpectReplacement(StringOfChar('a',2704)+'!aabbb!!', '(?:(?:(?<left>a{1,900})|(?<right>[ab]+))??){1196,1200}?!','g','[$<left>/$<right>]','[aaaa/][/bbb][/]');
  ExpectReplacement(StringOfChar('a',3601)+'!', '^(?:(?:(?<left>[ab]{1,3})|(?<right>b+))??){1100,1200}?!$','','[$1/$2]',StringOfChar('a',3601)+'!');
  ExpectReplacement(StringOfChar('a',4800)+'!aabbb!!', '(?:(?:(?<left>a+?)a+?|(?<right>[ab]+?)b+)??){1200,}?!','g','[$<left>/$<right>]','[a/][/b][/]');
  ExpectReplacement(StringOfChar('a',10)+'!aabbb!!', '(?:(?:(?<left>a+)a+?|(?<right>[ab]+?)b+)??){1197,1200}?!','g','[$<left>/$<right>]','[aaaaaaaaa/][/b][/]');
  ExpectReplacement(StringOfChar('a',10)+'!aabbb!!', '(?:(?:(?<left>a+?)a+?|(?<right>[ab]+?)b+)??){1197,1200}?!','g','[$<left>/$<right>]','[a/][/b][/]');
  ExpectReplacement(StringOfChar('a',10)+'!aabbb!!', '(?:(?:(?<left>a+)a+?|(?<right>[ab]+?)b+)??){1199,1200}?!','g','[$<left>/$<right>]','[aaaaaaaaa/][/aa][/]');
  ExpectReplacement(StringOfChar('a',4800)+'!aabbb!!', '(?:(?:(?<left>a+?)a+?|(?<right>[ab]+?)b+)??){1100,1200}?!','g','[$<left>/$<right>]','[a/][/b][/]');
  ExpectReplacement(StringOfChar('a',4800)+'!aabbb!!', '(?:(?:(?<left>a+?)a*?|(?<right>[ab]+?)b*)??){1200,}?!','g','[$<left>/$<right>]','[a/][/b][/]');
  ExpectReplacement(StringOfChar('a',10)+'!aabbb!!', '(?:(?:(?<left>a+)a*?|(?<right>[ab]+?)b*)??){1197,1200}?!','g','[$<left>/$<right>]','[aaaaaaaaaa/][/b][/]');
  ExpectReplacement(StringOfChar('a',10)+'!aabbb!!', '(?:(?:(?<left>a+?)a*?|(?<right>[ab]+?)b*)??){1197,1200}?!','g','[$<left>/$<right>]','[a/][/b][/]');
  ExpectReplacement(StringOfChar('a',10)+'!aabbb!!', '(?:(?:(?<left>a+)a*?|(?<right>[ab]+?)b*)??){1199,1200}?!','g','[$<left>/$<right>]','[aaaaaaaaaa/][/aa][/]');
  ExpectReplacement(StringOfChar('a',4800)+'!aabbb!!', '(?:(?:(?<left>a+?)a*?|(?<right>[ab]+?)b*)??){1100,1200}?!','g','[$<left>/$<right>]','[a/][/b][/]');
  ExpectReplacement(StringOfChar('a',4800)+'!aabbb!!', '(?:(?:(?<left>a*?)a*?|(?<right>[ab]*?)b*)??){1200,}?!','g','[$<left>/$<right>]','[/][/][/]');
  ExpectReplacement(StringOfChar('a',10)+'!aabbb!!', '(?:(?:(?<left>a*)a*?|(?<right>[ab]*?)b*)??){1197,1200}?!','g','[$<left>/$<right>]','[aaaaaaaaaa/][/][/]');
  ExpectReplacement(StringOfChar('a',10)+'!aabbb!!', '(?:(?:(?<left>a*?)a*?|(?<right>[ab]*?)b*)??){1197,1200}?!','g','[$<left>/$<right>]','[/][/][/]');
  ExpectReplacement(StringOfChar('a',10)+'!aabbb!!', '(?:(?:(?<left>a*)a*?|(?<right>[ab]*?)b*)??){1199,1200}?!','g','[$<left>/$<right>]','[aaaaaaaaaa/][/aa][/]');
  ExpectReplacement(StringOfChar('a',4800)+'!aabbb!!', '(?:(?:(?<left>a*?)a*?|(?<right>[ab]*?)b*)??){1100,1200}?!','g','[$<left>/$<right>]','[/][/][/]');
  ExpectFallback('aa!', '(?:(?:(?<left>a{1,3})|(?<right>[ab]+))??){99999,10001}?!','','[$1/$2]');
  ExpectReplacement(StringOfChar('a',10)+'!aabbb!!', '(?:(?:(?<left>a{1,3})|(?<right>[ab]+))??){10001,10002}?!','g','[$<left>/$<right>]','[/aaaaaaaaaa][/aabbb][/]');
  ExpectReplacement(StringOfChar('a',10)+'!aabbb!!', '(?:(?:(?<left>a{1,3})|(?<right>[ab]+))??){99996,99999}?!','g','[$<left>/$<right>]','[/aaaa][/bbb][/]');
  ExpectReplacement(StringOfChar('a',4801)+'!aabbb!!', '(?:(?:(?<left>a{1,3})|(?<right>[ab]+))??){10000,99999}?!','g','[$<left>/$<right>]','[a/][/bbb][/]');
  ExpectReplacement(StringOfChar('a',10)+'!aabbb!!', '(?:(?:(?<left>a{1,3})|(?<right>[ab]+))??){10001}?!','g','[$<left>/$<right>]','[/aaaaaaaaaa][/aabbb][/]');
  ExpectReplacement(RepeatUTF8('a1',1500)+'z7!', '^(?<pair>(?<letter>[a-z])[0-9]){1001,99999}!$','','[$<pair>/$<letter>]','[z7/z]');
  ExpectReplacement(RepeatUTF8('a1',1500)+'z7!', '^(?<pair>(?<letter>[a-z])[0-9]){1,99999}?!$','','[$<pair>/$<letter>]','[z7/z]');
  ExpectReplacement(RepeatUTF8('a1',0)+'!', '^(?<pair>(?<letter>[a-z])[0-9]){0,99999}!$','','[$<pair>/$<letter>]','[/]');
  ExpectReplacement(RepeatUTF8('a1',2)+'!', '^(?<pair>(?<letter>[a-z])[0-9]){10001,99999}!$','','[$<pair>/$<letter>]',RepeatUTF8('a1',2)+'!');
  ExpectReplacement(RepeatUTF8('a1',2)+'?', '^(?<pair>(?<letter>[a-z])[0-9]){1,99999}!$','','[$<pair>/$<letter>]',RepeatUTF8('a1',2)+'?');
  ExpectReplacement(RepeatUTF8('a',3001)+'!', '^(?<last>a{1,3}){1001,1002}!$','','[$<last>]','[a]');
  ExpectReplacement(RepeatUTF8('a',3001)+'!', '^(?<last>a{1,3}?){1001,1002}?!$','','[$<last>]','[aaa]');
  ExpectReplacement(RepeatUTF8('a',0)+'!', '^(?<last>a{2,4}){0,99999}!$','','[$<last>]','[]');
  ExpectReplacement(RepeatUTF8('a',5)+'!', '^(?<last>a{2,4}){1001,99999}!$','','[$<last>]',RepeatUTF8('a',5)+'!');
  ExpectReplacement(RepeatUTF8('a',4)+'b!', '^(?<last>a{2,4}){1,99999}!$','','[$<last>]',RepeatUTF8('a',4)+'b!');
  ExpectReplacement('xabaaaa!zaaaaa!', '(?<last>a{1,3}){1,99999}!','g','[$<last>]','xab[a]z[aa]');
  ExpectReplacement('xaaaaaaa!', '(?<last>a{4,5}){1,99999}!','g','[$<last>]','xaa[aaaaa]');
  ExpectReplacement('zaaaaa!qaaaa!', '(?<last>a{2,4}?){1,99999}?!','g','[$<last>]','z[aaa]q[aa]');
  ExpectReplacement('zaaaaa', '(?<last>a{1,3}){1,99999}$','g','[$<last>]','z[aa]');
  ExpectReplacement('zaaaaa', '(?<last>a{1,3}){1,99999}!','g','[$<last>]','zaaaaa');
  ExpectReplacement('xaaaaazaaaaaa', '(?<last>a{2,4}){1,99999}','g','[$<last>]','x[aaaa]az[aa]');
  ExpectReplacement('xaaaaazaaa', '(?<last>a{2,4}){2,99999}','g','[$<last>]','x[aa]zaaa');
  ExpectReplacement('zaaaaaaa', '(?<last>a{2,4}){1,99999}?','g','[$<last>]','z[aaaa][aaa]');
  ExpectReplacement('zaaaaaaa', '(?<last>a{2,4}?){1,99999}','g','[$<last>]','z[aa]a');
  ExpectReplacement('zaaaaaaa', '(?<last>a{2,4}?){1,99999}?','g','[$<last>]','z[aa][aa][aa]a');
  ExpectReplacement('zaa', '(?<last>a{2,4}){0,99999}','g','[$<last>]','[]z[aa][]');
  ExpectReplacement('zaaaaa', '(?<last>a{2,4}){10001,99999}','g','[$<last>]','zaaaaa');
  ExpectReplacement('xaa!a!!aaaa!a!z', '(?<last>[a!]{2,4}){1,99999}!','g','[$<last>]','x[aa!a]z');
  ExpectReplacement('xaa!a!!aaaa!a!z', '(?<last>[a!]{2,4}){1,99999}?!','g','[$<last>]','x[aa!a][a!a]z');
  ExpectReplacement('xaa!a!!aaaa!a!z', '(?<last>[a!]{2,4}?){1,99999}!','g','[$<last>]','x[!a]z');
  ExpectReplacement('xaa!a!!aaaa!a!z', '(?<last>[a!]{2,4}?){1,99999}?!','g','[$<last>]','x[aa][a!][aa]a!z');
  ExpectReplacement('aaaa!aa!', '(?<last>[a!]{4,5}){1,99999}!','g','[$<last>]','[aaaa]aa!');
  ExpectReplacement('zaaaaa', '(?<last>[a!]{1,3}){1,99999}!','g','[$<last>]','zaaaaa');
  ExpectReplacement('1abcdeend2xxend', '(?<last>[a-z]{2,3}){1,99999}end','g','[$<last>]','1[de]2[xx]');
  ExpectReplacement('x1234542', '(?<last>[0-9]{1,3}){1,99999}42','g','[$<last>]','x[45]');
  ExpectReplacement('abcd猫', '(?<last>.{1,2}){1,99999}猫$','g','[$<last>]','[cd]');
  ExpectReplacement('aaa123!aa44', '(?<last>a{1,2}){1,99999}[0-9]+','g','[$<last>]','[a]![aa]');
  ExpectReplacement('aaabaaa', '(?<last>a{1,2}){1,99999}b?','g','[$<last>]','[a][a]');
  ExpectReplacement('zaaaaa', '(?<last>a{1,3}){1,99999}end','g','[$<last>]','zaaaaa');
  ExpectReplacement('zaaa123!aa45', '(?<last>a{1,2}){1,99999}(?<tail>[0-9]+)','g','[$<last>/$2/$<tail>]','z[a/123/123]![aa/45/45]');
  ExpectReplacement('zaaabc!aa', '(?<last>a{1,2}){1,99999}(?<tail>bc)?','g','[$<last>/$2/$<tail>]','z[a/bc/bc]![aa//]');
  ExpectReplacement('zaaabbc', '(?<last>a{1,2}){1,99999}((?<tail>b+)c)','g','[$<last>/$2/$<tail>]','z[a/bbc/bb]');
  ExpectReplacement('1abcdeend', '(?<last>[a-z]{2,3}){1,99999}(?<tail>end)','g','[$<last>/$2/$<tail>]','1[de/end/end]');
  ExpectReplacement('aaabcbc', '(?<last>a{1,2}){1,99999}(?<tail>bc){2}','g','[$<last>/$2/$<tail>]','[a/bc/bc]');
  ExpectReplacement('zaaaa', '(?<last>a{1,2}){1,99999}(?<tail>bc)','g','[$<last>/$2/$<tail>]','zaaaa');
  ExpectReplacement('zaaabc', '(?<last>a{1,2}){1,99999}(?<tail>b|bc)','g','[$<last>/$2/$<tail>]','z[a/b/b]c');
  ExpectReplacement('zaaabc!', '(?<last>a{1,2}){1,99999}(?<tail>b|bc)!','g','[$<last>/$2/$<tail>]','z[a/bc/bc]');
  ExpectReplacement('zaaab!aacd', '(?<last>a{1,2}){1,99999}(?:(b)|(?<tail>cd))','g','[$<last>/$2/$<tail>]','z[a/b/]![aa//cd]');
  ExpectReplacement('1abcdeend2xxstop', '(?<last>[a-z]{2,3}){1,99999}(?<tail>end|stop)','g','[$<last>/$2/$<tail>]','1[de/end/end]2[xx/stop/stop]');
  ExpectReplacement('zaaaa', '(?<last>a{1,2}){1,99999}(?<tail>b|cd)','g','[$<last>/$2/$<tail>]','zaaaa');
  ExpectReplacement('zaaabbb!aacccc', '(?<last>a{1,2}){1,99999}(?:(b+)|(?<tail>c+))','g','[$<last>/$2/$<tail>]','z[a/bbb/]![aa//cccc]');
  ExpectReplacement('zaaabbbb!aacd', '(?<last>a{1,2}){1,99999}(?:(b+)(?<tail>b+)|cd)','g','[$<last>/$2/$<tail>]','z[a/bbb/b]![aa//]');
  ExpectReplacement('zaaabbbb', '(?<last>a{1,2}){1,99999}(?:(b+?)(?<tail>b+)|cd)','g','[$<last>/$2/$<tail>]','z[a/b/bbb]');
  ExpectReplacement('zaaabbccc', '(?<last>a{1,2}){1,99999}(?:(b+(?<tail>c+))|x)','g','[$<last>/$2/$<tail>]','z[a/bbccc/ccc]');
  ExpectReplacement('zaaaccc', '(?<last>a{1,2}){1,99999}(?:(b*)(?<tail>c+)|x)','g','[$<last>/$2/$<tail>]','z[a//ccc]');
  ExpectReplacement('aaabbbbb!', '(?<last>a{1,2}){1,99999}(?:(b+)(?<tail>b+)|cd)b!','g','[$<last>/$2/$<tail>]','[a/bbb/b]');
  ExpectReplacement('zaaabb', '(?<last>a{1,2}){1,99999}(?:(b+)(?<tail>c+)|x)','g','[$<last>/$2/$<tail>]','zaaabb');
  ExpectReplacement(RepeatUTF8('a1',1500)+'xyz7!', '^(?<pair>(?<letter>[a-z]+)[0-9]){1001,99999}!$','','[$<pair>/$<letter>]','[xyz7/xyz]');
  ExpectReplacement(RepeatUTF8('a1',1500)+'xyz7!', '^(?<pair>(?<letter>[a-z]+)[0-9]){1,99999}?!$','','[$<pair>/$<letter>]','[xyz7/xyz]');
  ExpectReplacement(RepeatUTF8('a1',0)+'!', '^(?<pair>(?<letter>[a-z]+)[0-9]){0,99999}!$','','[$<pair>/$<letter>]','[/]');
  ExpectReplacement(RepeatUTF8('a1',2)+'!', '^(?<pair>(?<letter>[a-z]+)[0-9]){10001,99999}!$','','[$<pair>/$<letter>]',RepeatUTF8('a1',2)+'!');
  ExpectReplacement(RepeatUTF8('a1',2)+'?', '^(?<pair>(?<letter>[a-z]+)[0-9]){1,99999}!$','','[$<pair>/$<letter>]',RepeatUTF8('a1',2)+'?');
  ExpectReplacement('1abc1de2!33xy4!', '(?<pair>(?<letter>[a-z]+)[0-9]){1,99999}!','g','[$<pair>/$<letter>]','1[de2/de]33[xy4/xy]');
  ExpectReplacement('abc1de2', '(?<pair>(?<letter>[a-z]+)[0-9]){1,99999}?','g','[$<pair>/$<letter>]','[abc1/abc][de2/de]');
  ExpectReplacement('ab123-xyz45-', '(?<pair>(?<letter>[a-z]+)[0-9]+-){1,99999}','g','[$<pair>/$<letter>]','[xyz45-/xyz]');
  ExpectReplacement('aa1aaaa2!', '(?<pair>(?<letter>a+)a+[0-9]){1,99999}!','g','[$<pair>/$<letter>]','[aaaa2/aaa]');
  ExpectReplacement('aa1aaaa2!', '(?<pair>(?<letter>a+?)a+[0-9]){1,99999}!','g','[$<pair>/$<letter>]','[aaaa2/a]');
  ExpectReplacement('aa1aaa2', '(?<pair>(?<letter>a*?)a+[0-9]){1,99999}','g','[$<pair>/$<letter>]','[aaa2/]');
  ExpectReplacement('abcd-efghi-!xyz-', '(?<pair>(?<letter>[a-z]+)[a-z]{2}-){1,99999}','g','[$<pair>/$<letter>]','[efghi-/efg]![xyz-/x]');
  ExpectReplacement('aaa', '(?<pair>(?<letter>a+)a+[0-9]){1,99999}','g','[$<pair>/$<letter>]','aaa');
  ExpectReplacement('aaa-aaaaa-', '(?<pair>(?<letter>a+)aa-){1,99999}','g','[$<pair>/$<letter>]','[aaaaa-/aaa]');
  ExpectReplacement('aaaaaaa!aaaaaa!', '(?<pair>(?<letter>a+)a){2,99999}!','g','[$<pair>/$<letter>]','[aa/a][aa/a]');
  ExpectReplacement('aaaaaaa!aaaaaa!', '(?<pair>(?<letter>a+?)a){2,99999}!','g','[$<pair>/$<letter>]','[aaa/aa][aa/a]');
  ExpectReplacement('aaaaaaa!aaaaaa!', '(?<pair>(?<letter>a)a{1,3}){2,99999}?!','g','[$<pair>/$<letter>]','[aaa/a][aa/a]');
  ExpectReplacement('aaaaaaa!', '(?<pair>(?<letter>a)a{1,3}?){1,99999}?','g','[$<pair>/$<letter>]','[aa/a][aa/a][aa/a]a!');
  ExpectReplacement('aaaa!', '(?<pair>(?<letter>a+)a){10001,99999}!','g','[$<pair>/$<letter>]','aaaa!');
  ExpectReplacement('!', '(?<pair>(?<letter>a+)a){0,99999}!','g','[$<pair>/$<letter>]','[/]');
  ExpectReplacement('aabb!ab!aa!!', '(?<pair>(?<letter>a*)b*){2,99999}!','g','[$<pair>/$<letter>]','[/][/][/][/]');
  ExpectReplacement('aabb!ab!aa!!', '(?<pair>(?<letter>a*?)b*?){0,99999}!','g','[$<pair>/$<letter>]','[b/][b/][a/a][/]');
  ExpectReplacement('aabb!ab!aa!!', '(?<pair>(?<letter>a*)b*){0,99999}!','g','[$<pair>/$<letter>]','[aabb/aa][ab/a][aa/aa][/]');
  ExpectReplacement('aabb!ab!aa!!', '(?<pair>(?<letter>a??)b??){1,99999}?!','g','[$<pair>/$<letter>]','[b/][b/][a/a][/]');
  ExpectReplacement('aabb!', '(?<pair>(?<letter>a*)b*){0,99999}','g','[$<pair>/$<letter>]','[aabb/aa][/]![/]');
  ExpectReplacement('aa!', '(?<pair>(?<letter>a*)b*){10001,99999}!','g','[$<pair>/$<letter>]','[/]');
  ExpectReplacement(RepeatUTF8('a',3000)+'!', '^(?<pair>(?<letter>a+)a){2,99999}!$','','[$<pair>/$<letter>]','[aa/a]');
  ExpectReplacement(RepeatUTF8('a',3000)+'!', '^(?<pair>(?<letter>a+)a){3,99999}?!$','','[$<pair>/$<letter>]','[aa/a]');
  ExpectReplacement(RepeatUTF8('a',3000)+'!', '^(?<pair>(?<letter>a*)b*){10001,99999}!$','','[$<pair>/$<letter>]','[/]');
  ExpectReplacement(RepeatUTF8('a',3000)+'?', '^(?<pair>(?<letter>a+)a){1,99999}!$','','[$<pair>/$<letter>]',RepeatUTF8('a',3000)+'?');
  ExpectReplacement(RepeatUTF8('a',3000)+'!', '^(?<pair>(?<letter>a{1,3})a){2,99999}!$','','[$<pair>/$<letter>]','[aaaa/aaa]');
  ExpectReplacement(RepeatUTF8('a',3001)+'!', '^(?<pair>(?<letter>a{1,3})a){2,99999}!$','','[$<pair>/$<letter>]','[aa/a]');
  ExpectReplacement(RepeatUTF8('a',3001)+'!', '^(?<pair>(?<letter>a{1,3}?)a){2,99999}!$','','[$<pair>/$<letter>]','[aaa/aa]');
  ExpectReplacement(RepeatUTF8('a',3000)+'?', '^(?<pair>(?<letter>a{1,3})a){1,99999}!$','','[$<pair>/$<letter>]',RepeatUTF8('a',3000)+'?');
  ExpectReplacement(RepeatUTF8('a',3002)+'!', '^(?<pair>(?<letter>a{1,3})b?){2,99999}!$','','[$<pair>/$<letter>]','[aa/aa]');
  ExpectReplacement(RepeatUTF8('a',3002)+'bc!', '^(?<pair>(?<letter>a{1,3})b?c?){2,99999}!$','','[$<pair>/$<letter>]','[aabc/aa]');
  ExpectReplacement(RepeatUTF8('a',3000)+'!', '^(?<pair>(?<letter>a{1,3})a?){2,99999}!$','','[$<pair>/$<letter>]','[aaaa/aaa]');
  ExpectReplacement(RepeatUTF8('a',3000)+'!', '^(?<pair>(?<letter>a{1,3})a??){2,99999}!$','','[$<pair>/$<letter>]','[aaa/aaa]');
  ExpectReplacement(RepeatUTF8('a',3002)+'!', '^(?<pair>(?<letter>a??)a??){2,99999}!$','','[$<pair>/$<letter>]','[a/]');
  ExpectReplacement(RepeatUTF8('a',3002)+'?', '^(?<pair>(?<letter>a?)a?){2,99999}!$','','[$<pair>/$<letter>]',RepeatUTF8('a',3002)+'?');
  ExpectReplacement(RepeatUTF8('a',3002)+'!', '^(?<pair>(?<letter>a)b?a??){2,99999}!$','','[$<pair>/$<letter>]','[a/a]');
  ExpectReplacement(RepeatUTF8('a',3000)+'!', '^(?<pair>(?<letter>a{1,3})a){1400,99999}!$','','[$<pair>/$<letter>]','[aa/a]');
  ExpectReplacement(RepeatUTF8('a',3000)+'!', '^(?<pair>(?<letter>a{1,3}?)a){2,1100}!$','','[$<pair>/$<letter>]','[aaaa/aaa]');
  ExpectReplacement(RepeatUTF8('a',3001)+'!', '^(?<pair>(?<letter>a{1,3}?)a){1500}!$','','[$<pair>/$<letter>]','[aaa/aa]');
  ExpectReplacement(RepeatUTF8('a',3000)+'!', '^(?<pair>(?<letter>[ab]{1,3})a{1,2}){1400,1500}!$','','[$<pair>/$<letter>]','[aa/a]');
  ExpectReplacement(RepeatUTF8('a',4401)+'!', '^(?<pair>(?<letter>a{1,3})a){2,1100}!$','','[$<pair>/$<letter>]',RepeatUTF8('a',4401)+'!');
  ExpectReplacement(RepeatUTF8('a',3000)+'!', '^(?<pair>(?<letter>a{1,3})a){1501,99999}!$','','[$<pair>/$<letter>]',RepeatUTF8('a',3000)+'!');
  ExpectReplacement(RepeatUTF8('a',3001)+'!', '^(?<pair>(?<letter>a{1,3})a{1,2}?){2,1100}!$','','[$<pair>/$<letter>]','[aaaaa/aaa]');
  ExpectReplacement(RepeatUTF8('a',3001)+'!', '^(?<pair>(?<letter>a{1,3}?)a{1,2}){2,1100}!$','','[$<pair>/$<letter>]','[aa/a]');
  ExpectReplacement(RepeatUTF8('a',5500)+'!', '^(?<pair>(?<letter>a{1,3}?)a{1,2}){2,1100}!$','','[$<pair>/$<letter>]','[aaaaa/aaa]');
  ExpectReplacement(RepeatUTF8('a',3000)+'!', '^(?<pair>(?<letter>a{1,3})a{1,2}?){1500,99999}!$','','[$<pair>/$<letter>]','[aa/a]');
  ExpectReplacement(RepeatUTF8('a',5501)+'!', '^(?<pair>(?<letter>a{1,3})a{1,2}?){2,1100}!$','','[$<pair>/$<letter>]',RepeatUTF8('a',5501)+'!');
  ExpectReplacement(RepeatUTF8('a',3000)+'ba!', '^(?<pair>(?<letter>[ab]{1,3})a){1400,99999}!$','','[$<pair>/$<letter>]','[ba/b]');
  ExpectReplacement(RepeatUTF8('a',3000)+'!', '^(?<pair>(?<letter>a{1,3})a){1400,1500}a+!$','','[$<pair>/$<letter>]','[aa/a]');
  ExpectReplacement(RepeatUTF8('a',4500)+'!', '^(?<pair>(?<letter>a{1,3})a){2,1100}a+!$','','[$<pair>/$<letter>]','[aaaa/aaa]');
  ExpectReplacement(RepeatUTF8('a',3000)+'b!', '^(?<pair>(?<letter>[ab]{1,3})a){1400,99999}!$','','[$<pair>/$<letter>]',RepeatUTF8('a',3000)+'b!');
  ExpectReplacement(RepeatUTF8('a',1399)+'bab!', '^(?<pair>(?<letter>[ab])c?){1400}b.*$','','[$<pair>/$<letter>]',RepeatUTF8('a',1399)+'bab!');
  ExpectReplacement(RepeatUTF8('a',1399)+'bcb!', '^(?<pair>(?<letter>[abc])d?){1399,1401}b.*$','','[$<pair>/$<letter>]','[c/c]');
  ExpectReplacement(RepeatUTF8('a',1399)+'bcb!', '^(?<pair>(?<letter>[abc])d?){1399,1401}?b.*$','','[$<pair>/$<letter>]','[a/a]');
  ExpectReplacement(RepeatUTF8('a',1399)+'bcb!', '^(?<pair>(?<letter>[ab])c?){1400}b.*$','','[$<pair>/$<letter>]','[bc/b]');
  ExpectReplacement(RepeatUTF8('a',1399)+'bcdb!', '^(?<pair>(?<letter>[ab])c?d?){1400}b.*$','','[$<pair>/$<letter>]','[bcd/b]');
  ExpectReplacement(StringOfChar('a',2400)+'!', '^(?:(?<last>a{2}|a{3})??){1200,}?!$','','[$<last>]','[aa]');
  ExpectReplacement(StringOfChar('a',2399)+'!', '^(?:(?:(?<left>a{2})|(?<right>a{3}))??){1200,}?!$','','[$<left>/$<right>]','[/aaa]');
  ExpectReplacement(StringOfChar('a',2401)+'!', '^(?:(?:(?<right>a{3})|(?<left>a{2}))??){1200,}?!$','','[$<left>/$<right>]','[aa/]');
  ExpectReplacement(StringOfChar('a',2400)+'!', '^(?:(?:(?<left>a{2})|(?<right>a{3}))??){1200,}?!$','','[$<left>/$<right>]','[aa/]');
  ExpectReplacement(StringOfChar('a',0)+'!', '^(?:(?:(?<left>a{2})|(?<right>a{3}))??){1200,}?!$','','[$<left>/$<right>]','[/]');
  ExpectReplacement(StringOfChar('a',2400)+'!', '^(?:(?<last>a{3}|a{2})??){1200,}?!$','','[$<last>]','[aaa]');
  ExpectReplacement(StringOfChar('a',2399)+'!', '^(?:(?<last>a{2}|a{3})??){1200,}?!$','','[$<last>]','[aaa]');
  ExpectReplacement('aaa!', '^(?:(?<left>a{3}|(?:b{2}|c{2})x)??){1200,10000}?!$','','[$<left>]','[aaa]');
  ExpectReplacement('bbx!', '^(?:(?<left>a{3}|(?:b{2}|c{2})x)??){1200,}?!$','','[$<left>]','[bbx]');
  ExpectReplacement('aaaccxbbx!', '^(?:(?<left>a{3}|(?:b{2}|c{2})x)??){1200,10000}?!$','','[$<left>]','[bbx]');
  ExpectReplacement('!', '^(?:(?<left>a{3}|(?:b{2}|c{2})x)??){1200,}?!$','','[$<left>]','[]');
  ExpectReplacement('ccc?', '^(?:(?<left>a{3}|(?:b{2}|c{2})x)??){1200,10000}?!$','','[$<left>]','ccc?');
  ExpectReplacement('bbbbaaa!', '^(?:(?<left>a{3})?(?<right>b{4})?){1200,10000}?!$','','[$<left>/$<right>]','[/]');
  ExpectReplacement('aaabbbb!', '^(?:(?<left>a{3})?(?<right>b{4})?){1200,}?!$','','[$<left>/$<right>]','[/]');
  ExpectReplacement('bbbbaaa?', '^(?:(?<left>a{3})?(?<right>b{4})?){1200,}?!$','','[$<left>/$<right>]','bbbbaaa?');
  ExpectReplacement('bbbbaaa!', '^(?:(?<left>a{3})?(?<right>b{4})?){2,10000}?!$','','[$<left>/$<right>]','[aaa/]');
  ExpectReplacement(StringOfChar('a',1200)+'!', '^(?:(?<last>a{600})?){2,1200}?!$',
    '','[$<last>]','['+StringOfChar('a',600)+']');
  ExpectReplacement(StringOfChar('a',1799)+'A!', '^(?:(?<last>a{600})?){2,1200}?!$',
    'i','[$<last>]','['+StringOfChar('a',599)+'A]');
  ExpectReplacement(StringOfChar('a',1799)+'A?', '^(?:(?<last>a{600})?){2,1200}?!$',
    'i','[$<last>]',StringOfChar('a',1799)+'A?');
  ExpectReplacement('aaaBaaab?',
    '^(?:(?<last>(?<stem>a{3})b)?c?){2,}?!$','i','[$<last>/$<stem>]','aaaBaaab?');
  ExpectReplacement(StringOfChar('a',1200)+'!',
    '^(?:(?<last>a{600})?(?:b{600})?){2,1000}?!$','','[$<last>]','['+StringOfChar('a',600)+']');
  ExpectReplacement(StringOfChar('a',1199)+'A!',
    '^(?:(?<last>a{600})?(?:b{600})?){2,}?!$','i','[$<last>]','['+StringOfChar('a',599)+'A]');
  ExpectReplacement(StringOfChar('b',601)+StringOfChar('a',599)+'A!',
    '^(?:(?<last>a{600})?(?:b{601})?){2,}?!$','i','[$<last>]','['+StringOfChar('a',599)+'A]');
  ExpectReplacement(StringOfChar('a',1200)+'!',
    '^(?:(?:(?<last>a{600})?(?:b{601})?)?){2,}?!$','','[$<last>]','['+StringOfChar('a',600)+']');
  ExpectReplacement(StringOfChar('b',601)+StringOfChar('a',599)+'A!',
    '^(?:(?:(?<last>a{600})?(?:b{601})?)?){2,}?!$','i','[$<last>]','['+StringOfChar('a',599)+'A]');
  ExpectReplacement(StringOfChar('b',601)+StringOfChar('a',600)+'?',
    '^(?:(?:(?<last>a{600})?(?:b{601})?)?){2,}?!$','','[$<last>]',StringOfChar('b',601)+StringOfChar('a',600)+'?');
  ExpectReplacement(StringOfChar('a',600)+#13#10+StringOfChar('b',601)+#10+'!',
    '^(?:(?:(?<left>a{600})\R)?(?:(?<right>b{601})\R)?){2,}?!$','','[$<left>/$<right>]',
    '[/]');
  ExpectReplacement(StringOfChar('a',600)+'d'+StringOfChar('a',600)+'e!',
    '^(?:(?<part>a{600}(?:d|e))?){2,}?!$','','[$<part>]','['+StringOfChar('a',600)+'e]');
  ExpectReplacement('header'+#10+'aaa'+#10+'end'+#10+'bbbbb'+#10+'end'+#10+'footer',
    '^(?:(?<left>a{2,4})|(?<right>b{3,5}))\nend$','gm','[$<left>/$<right>]',
    'header'+#10+'[aaa/]'+#10+'[/bbbbb]'+#10+'footer');
  ExpectReplacement('header'+#10+'start'+#10+'aaa'+#10+'start'+#10+'bbbbb'+#10+'footer',
    '^start\n(?:(?<left>a{2,4})|(?<right>b{3,5}))$','gm','[$<left>/$<right>]',
    'header'+#10+'[aaa/]'+#10+'[/bbbbb]'+#10+'footer');
  ExpectReplacement('start'+#13#10+'aaa'+#13#10+'end'+#10+'start'+#13#10+'bbbbb'+#13#10+'end',
    '^start\r\n(?:(?<left>a{2,4})|(?<right>b{3,5}))\r\nend$','gm','[$<left>/$<right>]',
    '[aaa/]'+#10+'[/bbbbb]');
  ExpectReplacement('start'+#13#10+'aaa'+#13#10+'end'+#10+'start'+#13#10+'bbbbb'+#13#10+'end',
    '^start\r\n(?<outer>(?<left>a{2,4})|(?<right>b{3,5}))\r\nend$','gm','[$<outer>/$<left>/$<right>]',
    '[aaa/aaa/]'+#10+'[bbbbb//bbbbb]');
  ExpectReplacement('start'+#13#10+'aaa'+#10+'end'+#10+'start'+#10+'bbbbb'+#13#10+'end',
    '^start\R(?<outer>(?<left>a{2,4})|(?<right>b{3,5}))\Rend$','gm','[$<outer>/$<left>/$<right>]',
    '[aaa/aaa/]'+#10+'[bbbbb//bbbbb]');
  ExpectReplacement('start'+#13#10+'aaa'+#10+'missing',
    '^start\R(?<outer>(?<left>a{2,4})|(?<right>b{3,5}))\Rend$','gm','[$<outer>/$<left>/$<right>]',
    'start'+#13#10+'aaa'+#10+'missing');
  ExpectReplacement('A'+#10,'^[[:alpha:]x]\R$','','matched','matched');
  ExpectReplacement(']'+#13+#10,'^[]x]\R$','','matched','matched');
  ExpectReplacement('A'+#10,'^[^]x]\R$','','matched','matched');
  ExpectFallback('R','[[:alpha:]\R]','','matched');
  ExpectFallback('R','[]\R]','','matched');
  ExpectFallback('R','[^]\R]','','matched');
  ExpectReplacement('aaa'+#13+#10+'left'+#10+'bbbbb'+#10+'right',
    '^(?:(?<left>a{2,4}\Rleft)|(?<right>b{3,5}\nright))$','gm','[$<left>/$<right>]',
    '[aaa'+#13+#10+'left/]'+#10+'[/bbbbb'+#10+'right]');
  ExpectReplacement('aaa'+#13#10+'left'+#10+'ccc'+#10+'center'+#10+
    'bbbbb'+#10+'right'+#10+'dddd'+#13#10+'down',
    '^(?<outer>(?<left>(?:a{2,4}\Rleft|c{2,4}\Rcenter))|(?<right>(?:b{3,5}\Rright|d{3,5}\Rdown)))$',
    'gm','[$<outer>/$<left>/$<right>]',
    '[aaa'+#13#10+'left/aaa'+#13#10+'left/]'+#10+'[ccc'+#10+'center/ccc'+#10+'center/]'+#10+
    '[bbbbb'+#10+'right//bbbbb'+#10+'right]'+#10+'[dddd'+#13#10+'down//dddd'+#13#10+'down]');
  ExpectReplacement('ccc'+#13#10+'center'+#10+'aaa'+#10+'left'+#10+'ddd'+#13#10+'down'+#10+'bbbbb'+#10+'right',
    '^(?<outer>(?<left>a{2,4}\Rleft|(?<inner>c{2,4}\Rcenter|d{2,4}\Rdown))|(?<right>b{3,5}\Rright))$',
    'gm','[$<left>/$<inner>/$<right>]',
    '[ccc'+#13#10+'center/ccc'+#13#10+'center/]'+#10+'[aaa'+#10+'left//]'+#10+
    '[ddd'+#13#10+'down/ddd'+#13#10+'down/]'+#10+'[//bbbbb'+#10+'right]');
  ExpectReplacement(StringOfChar('a',600)+'!',
    '^(?:(?<last>a{600})?){1200,10000}?!$','','[$<last>]','[]');
  ExpectReplacement(StringReplace(StringOfChar('x',1400),'x','a'+#13#10+'b'+#10,[rfReplaceAll]),
    '^(?:(?<left>a\Rb)|(?<right>c\Rd))$','gm','[$<left>/$<right>]',
    StringReplace(StringOfChar('x',1400),'x','[a'+#13#10+'b/]'+#10,[rfReplaceAll]));
  ExpectReplacement('a'+#13#10+'b',
    '^(?:(?<left>a\Rb)|(?<right>c\Rd))$','gm',StringOfChar('x',8192),StringOfChar('x',8192));
  ExpectReplacement(#1#2#3#4#5#6#7#8#9#10#11#12#13#14#15#16#17#18#19#20#21#22#23#24#25#26#27#28#29#30#31+
    #10+'a'+#13#10+'b',
    '^(?:(?<left>a\Rb)|(?<right>c\Rd))$','gm','[$<left>/$<right>]$',
    #1#2#3#4#5#6#7#8#9#10#11#12#13#14#15#16#17#18#19#20#21#22#23#24#25#26#27#28#29#30#31+
    #10+'[a'+#13#10+'b/]$');
  ExpectReplacement(RepeatUTF8('ab',1199)+'xefzzq!',
    '^(?:(?:ab|x(?<outer>(?:c{2}|(?:d{2}|[e-f]{2}))(?<inner>z{2}))q)??){1100,1200}?!$','','[$<outer>/$<inner>]','[efzz/zz]');
  ExpectReplacement('xddzzq!xcczzqab!!',
    '(?:(?:ab|x(?<outer>(?:c{2}|(?:d{2}|[e-f]{2}))(?<inner>z{2}))q)??){1100,}?!','g','[$1/$2]','[ddzz/zz][/][/]');
  ExpectReplacement('xccdfzzq!',
    '^(?:(?:ab|x(?<outer>(?:c{2}|(?:d{2}|[e-f]{2})){2}(?<inner>z{2}))q)??){1100,1200}?!$','','[$1/$2]','xccdfzzq!');
  ExpectReplacement('xccddzzq!',
    '^(?:(?:ab|x(?<outer>(?:c{2}|(?:d{2}|[e-f]{2})){2}(?<inner>z{2}))q)??){1100,1200}?!$','','[$1/$2]','[ccddzz/zz]');
  ExpectReplacement('aaabbefgg!aax',
    '(?<last>a{1,2}){1,99999}(?:(b+(?:cd|ef)(?<tail>g+))|x)','g','[$1/$2/$3]','[a/bbefgg/gg]![aa//]');
  ExpectReplacement('aaabbcdegg!aabcg!aax',
    '(?<last>a{1,2}){1,99999}(?:(b+(?:c|cde|ef)(?<tail>g+))|x)','g','[$1/$2/$3]','[a/bbcdegg/gg]![aa/bcg/g]![aa//]');
  ExpectReplacement('abxcdezzq!','^(?:(?:ab|x(?<outer>(?:(?<short>c)|(?<long>cde|ef))(?<inner>z{2}))q)??){1100,1200}?!$','','[$<outer>/$<short>/$<long>/$<inner>]','[cdezz//cde/zz]');
  ExpectReplacement('xefzzqxczzq!','^(?:(?:ab|x(?<outer>(?:(?<short>c)|(?<long>cde|ef))(?<inner>z{2}))q)??){1100,1200}?!$','','[$<outer>/$<short>/$<long>/$<inner>]','[czz/c//zz]');
  ExpectReplacement('xcdezzqab!','^(?:(?:ab|x(?<outer>(?:(?<short>c)|(?<long>cde|ef))(?<inner>z{2}))q)??){1100,1200}?!$','','[$<outer>/$<short>/$<long>/$<inner>]','[///]');
  ExpectReplacement('xcdezzq?','^(?:(?:ab|x(?<outer>(?:(?<short>c)|(?<long>cde|ef))(?<inner>z{2}))q)??){1100,1200}?!$','','[$<outer>/$<short>/$<long>/$<inner>]','xcdezzq?');
  ExpectReplacement('xcdezzq!xczzq!!','(?:(?:ab|x(?<outer>(?:(?<short>c)|(?<long>cde|ef))(?<inner>z{2}))q)??){1100,1200}?!','g','[$<outer>/$<short>/$<long>/$<inner>]','[cdezz//cde/zz][czz/c//zz][///]');
  ExpectReplacement(RepeatUTF8('ab',1199)+'xcdezzq!','^(?:(?:ab|x(?<outer>(?:(?<short>c)|(?<long>cde|ef))(?<inner>z{2}))q)??){1100,1200}?!$','','[$1/$2/$3/$4]','[cdezz//cde/zz]');
  ExpectReplacement(StringOfChar('a',2400)+'!','^(?:(?:b|(?<outer>(?:(?<one>a)|(?<two>aa))))??){1100,1200}?!$','','[$1/$2/$3]','[aa//aa]');
  ExpectReplacement('aa!','^(?:(?:b|(?<outer>(?:(?<one>a)|(?<two>aa))))??){1100,1200}?!$','','[$1/$2/$3]','[a/a/]');
  ExpectReplacement('xaaaaaq!',
    '^(?:(?:z|x(?<outer>(?:(?<left>a+)|(?<right>b{1,3}))(?<tail>[ab]+))q)??){1100,1200}?!$','','[$<outer>/$<left>/$<right>/$<tail>]','[aaaaa/aaaa//a]');
  ExpectReplacement('xaaaaaq!',
    '^(?:(?:z|x(?<outer>(?:(?<left>a+?)|(?<right>b{1,3}))(?<tail>[ab]+))q)??){1100,1200}?!$','','[$<outer>/$<left>/$<right>/$<tail>]','[aaaaa/a//aaaa]');
  ExpectReplacement('xbbbbq!',
    '^(?:(?:z|x(?<outer>(?:(?<left>a+)|(?<right>b{1,3}))(?<tail>[ab]+))q)??){1100,1200}?!$','','[$<outer>/$<left>/$<right>/$<tail>]','[bbbb//bbb/b]');
  ExpectReplacement('xbbbbq!',
    '^(?:(?:z|x(?<outer>(?:(?<left>a+)|(?<right>b{1,3}?))(?<tail>[ab]+))q)??){1100,1200}?!$','','[$<outer>/$<left>/$<right>/$<tail>]','[bbbb//b/bbb]');
  ExpectReplacement('xaaaaaq!',
    '^(?:(?:z|x(?<outer>(?<left>a+)(?:(?<right>aa)|(?<tail>a)))q)??){1100,1200}?!$','','[$<outer>/$<left>/$<right>/$<tail>]','[aaaaa/aaaa//a]');
  ExpectReplacement('xaaaaaq!',
    '^(?:(?:z|x(?<outer>(?<left>a+?)(?:(?<right>aa)|(?<tail>a)))q)??){1100,1200}?!$','','[$<outer>/$<left>/$<right>/$<tail>]','[aaaaa/aaa/aa/]');
  ExpectReplacement('xaaaaaq?',
    '^(?:(?:z|x(?<outer>(?:(?<left>a+)|(?<right>b{1,3}))(?<tail>[ab]+))q)??){1100,1200}?!$','','[$<outer>/$<left>/$<right>/$<tail>]','xaaaaaq?');
  ExpectReplacement('xaaaq!xbbq!z!!',
    '(?:(?:z|x(?<outer>(?:(?<left>a+)|(?<right>b{1,3}))(?<tail>[ab]+))q)??){1100,1200}?!','g','[$<outer>/$<left>/$<right>/$<tail>]','[aaa/aa//a][bb//b/b][///][///]');
  ExpectReplacement(StringOfChar('z',1199)+'xaaaaaq!',
    '^(?:(?:z|x(?<outer>(?:(?<left>a+)|(?<right>b{1,3}))(?<tail>[ab]+))q)??){1100,1200}?!$','','[$<outer>/$<left>/$<right>/$<tail>]','[aaaaa/aaaa//a]');
  ExpectReplacement(StringOfChar('z',1199)+'xaaaaaq!',
    '^(?:(?:z|x(?<outer>(?<left>a+)(?:(?<right>aa)|(?<tail>a)))q)??){1100,1200}?!$','','[$1/$2/$3/$4]','[aaaaa/aaaa//a]');
  Writeln('PASS: bounded String Template replacement and anchor behavior');
end.
