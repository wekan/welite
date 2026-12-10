unit wlanon;
{$mode objfpc}{$H+}
interface
uses fpjson;

procedure AnonymizeScrumProse(Transfer:TJSONObject; Aliases:TJSONObject);

implementation

function RewriteMentions(const Text:string; Aliases:TJSONObject):string;
const WordChars=['a'..'z','A'..'Z','0'..'9','_'];
  NameChars=WordChars+['.','-'];
var I,J,Start:SizeInt; Alias:TJSONData;
begin
  Result:='';I:=1;Start:=1;
  while I<=Length(Text) do
  begin
    if (Text[I]='@') and ((I=1) or not (Text[I-1] in (WordChars+['@']))) then
    begin
      J:=I+1;
      while (J<=Length(Text)) and (Text[J] in NameChars) do Inc(J);
      if J>I+1 then
      begin
        Alias:=Aliases.Find(Copy(Text,I+1,J-I-1));
        if Alias is TJSONString then
        begin
          Result:=Result+Copy(Text,Start,I-Start+1)+Alias.AsString;
          Start:=J;
        end;
        I:=J;
        Continue;
      end;
    end;
    Inc(I);
  end;
  Result:=Result+Copy(Text,Start,MaxInt);
end;

procedure AnonymizeScrumProse(Transfer:TJSONObject; Aliases:TJSONObject);
  procedure Rewrite(Obj:TJSONData;const Keys:array of string);
  var Key:string; Value:TJSONData;
  begin
    if not (Obj is TJSONObject) then Exit;
    for Key in Keys do
    begin
      Value:=TJSONObject(Obj).Find(Key);
      if Value is TJSONString then Value.AsString:=RewriteMentions(Value.AsString,Aliases);
    end;
  end;

  procedure RewriteRows(const Key,Child:string;const Fields:array of string);
  var Rows,Row:TJSONData; I:Integer;
  begin
    Rows:=Transfer.Find(Key);
    if not (Rows is TJSONArray) then Exit;
    for I:=0 to Rows.Count-1 do
    begin
      Row:=Rows.Items[I];
      if (Child<>'') and (Row is TJSONObject) then Row:=TJSONObject(Row).Find(Child);
      Rewrite(Row,Fields);
    end;
  end;

var Key:string;
begin
  Rewrite(Transfer.Find('settings'),['productGoal','definitionOfDone','definitionOfReady']);
  RewriteRows('cards','scrum',['issueType','acceptanceCriteria']);
  RewriteRows('swimlanes','scrum',['purpose']);
  for Key in ['sprints','releases','events'] do
    RewriteRows(Key,'',['name','goal','notes','cancellationReason']);
end;
end.
