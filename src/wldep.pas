unit wldep;
{$mode objfpc}{$H+}
interface
{$I tpl/depstyle.inc}

function EdgeColor(const Value:string):string;
function EdgeIcon(const Value:string):string;
function EdgeColorSql(const Column:string):string;
function EdgeIconSql(const Column:string):string;

implementation
uses SysUtils;

function EdgeColor(const Value:string):string;
var I:Integer;
begin
  Result:=DefaultEdgeColor;
  if (Length(Value)<>7) or (Value[1]<>'#') then Exit;
  for I:=2 to 7 do if not (Value[I] in ['0'..'9','a'..'f','A'..'F']) then Exit;
  Result:=LowerCase(Value);
end;

function EdgeIcon(const Value:string):string;
var Name:string;
begin
  for Name in EdgeIcons do if Value=Name then Exit(Name);
  Result:=DefaultEdgeIcon;
end;

// Board copies and history use SQL projections inside atomic writes.
function EdgeColorSql(const Column:string):string;
var Pattern:string;I:Integer;
begin
  Pattern:='#';
  for I:=1 to 6 do Pattern:=Pattern+'[0-9a-fA-F]';
  Result:='CASE WHEN typeof('+Column+')=''text'' AND instr('+Column+',char(0))=0 AND '+
    Column+' GLOB '+QuotedStr(Pattern)+' THEN lower('+Column+') ELSE '+QuotedStr(DefaultEdgeColor)+' END';
end;

function EdgeIconSql(const Column:string):string;
var Name,Names:string;
begin
  Names:='';
  for Name in EdgeIcons do
  begin
    if Names<>'' then Names:=Names+',';
    Names:=Names+QuotedStr(Name);
  end;
  Result:='CASE WHEN '+Column+' COLLATE BINARY IN ('+Names+') THEN '+Column+' ELSE '+QuotedStr(DefaultEdgeIcon)+' END';
end;
end.
