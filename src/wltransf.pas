unit wltransf;
{$mode objfpc}{$H+}
interface
uses fpjson;

function DecodeImportEntities(const Text:string;Html:Boolean):string;

function MillisecondDate(Ms:Int64):TJSONData;
function ChecklistDeadlineSql(Value:TJSONData;out Literal:string):Boolean;
function TransferDateSql(Value:TJSONData;out Literal:string):Boolean;
function ExportDay(Value:TJSONData):string;
function PlainObject(Value:TJSONData;const Keys:array of string):Boolean;
function ValidText(Value:TJSONData;Max:Integer):Boolean;
function ReadText(Value:TJSONData;Max:Integer;Optional:Boolean;out Text:string):Boolean;

implementation
uses SysUtils,DateUtils,Math;

// Decode once, as in models/lib/importEntities.js. An encoded ampersand
// must not cause another entity to be decoded in the same pass.
function DecodeImportEntities(const Text:string;Html:Boolean):string;
var I,J,N,Used,Start,Base,Digit,Code:SizeInt; Name,Replacement:string; Pair:UnicodeString;
begin
  N:=Length(Text);
  if Pos('&',Text)=0 then Exit(Text);
  SetLength(Result,N);
  I:=1; Used:=0;
  while I<=N do
  begin
    Replacement:='';
    if Text[I]='&' then
    begin
      J:=I+1;
      if (J<=N) and (Text[J]='#') then
      begin
        Inc(J); Base:=10;
        if (J<=N) and (Text[J] in ['x','X']) then begin Base:=16; Inc(J); end;
        Code:=0;
        while J<=N do
        begin
          case Text[J] of
            '0'..'9':Digit:=Ord(Text[J])-Ord('0');
            'a'..'f':Digit:=Ord(Text[J])-Ord('a')+10;
            'A'..'F':Digit:=Ord(Text[J])-Ord('A')+10;
            else break;
          end;
          if Digit>=Base then break;
          Code:=Code*Base+Digit;
          if Code>$10FFFF then break;
          Inc(J);
        end;
        // Keep lone UTF-16 surrogate references literal in UTF-8 storage.
        if (J<=N) and (Text[J]=';') and (Code>0) and (Code<=$10FFFF) and
           ((Code<$D800) or (Code>$DFFF)) then
        begin
          if Code<$10000 then Pair:=WideChar(Code)
          else
          begin
            Dec(Code,$10000); SetLength(Pair,2);
            Pair[1]:=WideChar($D800+(Code shr 10));
            Pair[2]:=WideChar($DC00+(Code and $3FF));
          end;
          Replacement:=UTF8Encode(Pair);
        end;
      end
      else
      begin
        Start:=J;
        while (J<=N) and (J-Start<4) and (Text[J] in ['A'..'Z','a'..'z']) do Inc(J);
        if (J<=N) and (Text[J]=';') then
        begin
          Name:=LowerCase(Copy(Text,Start,J-Start));
          case Name of
            'amp':Replacement:='&';
            'lt':Replacement:='<';
            'gt':Replacement:='>';
            'quot':Replacement:='"';
            'apos':Replacement:=#39;
            'nbsp':if Html then Replacement:=' ';
          end;
        end;
      end;
    end;
    if Replacement='' then
    begin Inc(Used); Result[Used]:=Text[I]; Inc(I); end
    else
    begin
      Move(Replacement[1],Result[Used+1],Length(Replacement));
      Inc(Used,Length(Replacement)); I:=J+1;
    end;
  end;
  SetLength(Result,Used);
end;


function PlainObject(Value:TJSONData;const Keys:array of string):Boolean;
var I,J:Integer;
begin
  if not (Value is TJSONObject) then Exit(False);
  for I:=0 to Value.Count-1 do
  begin
    J:=0;
    while (J<Length(Keys)) and (TJSONObject(Value).Names[I]<>Keys[J]) do Inc(J);
    if J=Length(Keys) then Exit(False);
  end;
  Result:=True;
end;

function ValidText(Value:TJSONData;Max:Integer):Boolean;
begin
  Result:=(Value is TJSONString) and (Pos(#0,Value.AsString)=0) and
    (Length(UTF8Decode(Value.AsString))<=Max);
end;

function ReadText(Value:TJSONData;Max:Integer;Optional:Boolean;out Text:string):Boolean;
var S:UnicodeString; A,B:Integer;
  function White(C:WideChar):Boolean;
  begin
    // ECMAScript String.trim includes the BOM and excludes control characters such as U+0001.
    case Ord(C) of
      9..13,32,$A0,$1680,$2000..$200A,$2028,$2029,$202F,$205F,$3000,$FEFF:Result:=True;
      else Result:=False;
    end;
  end;
begin
  Text:='';
  if (Value=nil) or (Value.JSONType=jtNull) then Exit(Optional);
  if not ValidText(Value,Max) then Exit(False);
  S:=UTF8Decode(Value.AsString);
  A:=1; B:=Length(S);
  while (A<=B) and White(S[A]) do Inc(A);
  while (B>=A) and White(S[B]) do Dec(B);
  Text:=UTF8Encode(Copy(S,A,B-A+1));
  Result:=True;
end;

function Pad(Value:Int64;Width:Integer):string;
begin
  Result:=IntToStr(Value);while Length(Result)<Width do Result:='0'+Result;
end;
function MillisecondDate(Ms:Int64):TJSONData;
var Days,Rest,Z,Era,YearEra,DayYear,MarchMonth,Year,Month,Day:Int64;YearText,Text:string;
begin
  // JSON.stringify(Date) uses TimeClip and proleptic Gregorian UTC, including
  // year zero and signed six-digit years beyond 0000..9999.
  if (Ms< -8640000000000000) or (Ms>8640000000000000) then Exit(TJSONNull.Create);
  Days:=Ms div 86400000;Rest:=Ms mod 86400000;
  if Rest<0 then begin Dec(Days);Inc(Rest,86400000);end;
  Z:=Days+719468;
  if Z>=0 then Era:=Z div 146097 else Era:=(Z-146096) div 146097;
  Z:=Z-Era*146097;
  YearEra:=(Z-Z div 1460+Z div 36524-Z div 146096) div 365;
  Year:=YearEra+Era*400;DayYear:=Z-(365*YearEra+YearEra div 4-YearEra div 100);
  MarchMonth:=(5*DayYear+2) div 153;Day:=DayYear-(153*MarchMonth+2) div 5+1;
  if MarchMonth<10 then Month:=MarchMonth+3 else Month:=MarchMonth-9;
  if Month<=2 then Inc(Year);
  if Year<0 then YearText:='-'+Pad(-Year,6)
  else if Year>9999 then YearText:='+'+Pad(Year,6) else YearText:=Pad(Year,4);
  Text:=YearText+'-'+Pad(Month,2)+'-'+Pad(Day,2)+'T'+Pad(Rest div 3600000,2)+':'+
    Pad((Rest div 60000) mod 60,2)+':'+Pad((Rest div 1000) mod 60,2)+'.'+Pad(Rest mod 1000,3)+'Z';
  Result:=TJSONString.Create(Text);
end;

function ChecklistDeadlineSql(Value:TJSONData;out Literal:string):Boolean;
const Prefix='0000-00-00T00:00:00';
var Text,Zone:string;Stamp:TDateTime;i,Offset:Integer;
begin
  if Value.JSONType=jtNull then begin Literal:='NULL';Exit(True);end;
  Result:=False;
  if Value.JSONType<>jtString then Exit;
  Text:=Value.AsString;
  if Length(Text)<20 then Exit;
  for i:=1 to Length(Prefix) do
    if Prefix[i]='0' then begin if not (Text[i] in ['0'..'9']) then Exit;end
    else if Text[i]<>Prefix[i] then Exit;
  Offset:=20;
  if Text[Offset]='.' then
  begin
    Inc(Offset);
    while (Offset<=Length(Text)) and (Text[Offset] in ['0'..'9']) do Inc(Offset);
    if (Offset<22) or (Offset>24) then Exit;
  end;
  Zone:=Copy(Text,Offset,MaxInt);
  if Zone<>'Z' then
  begin
    if Length(Zone)<>6 then Exit;
    if not (Zone[1] in ['+','-']) or (Zone[4]<>':') then Exit;
    for i in [2,3,5,6] do if not (Zone[i] in ['0'..'9']) then Exit;
    if (StrToInt(Copy(Zone,2,2))>23) or (StrToInt(Copy(Zone,5,2))>59) then Exit;
  end;
  try
    if not TryISO8601ToDate(Text,Stamp,True) then Exit;
    Literal:=QuotedStr(FormatDateTime('yyyy-mm-dd"T"hh:nn:ss.zzz"Z"',Stamp));
    Result:=True;
  except Result:=False;end;
end;

function TransferDateSql(Value:TJSONData;out Literal:string):Boolean;
const TimeClip=8640000000000000;
var Text:string;Ms:Int64;I:Integer;Number:Double;Formatted,Input:TJSONData;
begin
  if (Value=nil) or (Value.JSONType=jtNull) then begin Literal:='NULL';Exit(True);end;
  Text:='';Result:=False;
  if Value.JSONType=jtString then
  begin
    Text:=Trim(Value.AsString);
    if (Value.AsString='') or (Value.AsString='null') then
    begin Literal:='NULL';Exit(True);end;
    I:=1;
    if (Text<>'') and (Text[1]='-') then Inc(I);
    while (I<=Length(Text)) and (Text[I] in ['0'..'9']) do Inc(I);
    if not ((I>1) and (I>Length(Text)) and TryStrToInt64(Text,Ms)) then
    begin
      if (Length(Text)=10) then Text:=Text+'T00:00:00Z';
      Input:=TJSONString.Create(Text);
      try Exit(ChecklistDeadlineSql(Input,Literal));finally Input.Free;end;
    end;
  end else if Value.JSONType=jtNumber then
  begin
    Number:=Value.AsFloat;
    if IsNan(Number) or IsInfinite(Number) or (Abs(Number)>TimeClip) then Exit;
    Ms:=Trunc(Number);
  end else Exit;
  if (Ms< -TimeClip) or (Ms>TimeClip) then Exit;
  Formatted:=MillisecondDate(Ms);
  try
    Text:=Formatted.AsString;
    if (Length(Text)=24) and (Copy(Text,1,4)<>'0000') then Literal:=QuotedStr(Text)
    else Literal:=QuotedStr(IntToStr(Ms));
  finally Formatted.Free;end;
  Result:=True;
end;

function ExportDay(Value:TJSONData):string;
var Stamp:TDateTime; Date:TJSONData;
begin
  Result:='';
  if Value=nil then Exit;
  if Value.JSONType=jtNumber then
  begin
    if (Value.AsFloat=0) or IsNan(Value.AsFloat) or (Abs(Value.AsFloat)>8640000000000000) then Exit;
    Date:=MillisecondDate(Trunc(Value.AsFloat));
    try Result:=Copy(Date.AsString,1,10); finally Date.Free; end;
  end
  else if (Value is TJSONString) and TryISO8601ToDate(Value.AsString,Stamp,True) then
    Result:=FormatDateTime('yyyy-mm-dd',Stamp);
end;

end.
