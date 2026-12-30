program reactcmp;
{$mode objfpc}{$H+}
uses SysUtils, fpjson, jsonparser, wlreact;
var Line, Code: string; Data, Reply: TJSONObject; Unknown, Unmapped: Int64; Values: TJSONArray;
begin
  SetMultiByteConversionCodePage(CP_UTF8);
  while not EOF do
  begin
    ReadLn(Line);
    Data := GetJSON(Line) as TJSONObject;
    Reply := TJSONObject.Create;
    try
      Code := ReactionCodepoint(Data);
      Reply.Add('code', Code);
      Reply.Add('emoji', ReactionEmoji(Data.Get('stored', Code)));
      Values := MappedReactions(Data.Find('reactions'), Data.Get('members', TJSONObject(nil)), Unknown, Unmapped);
      Reply.Add('result', TJSONObject.Create(['reactions', Values, 'unknown', Unknown, 'unmapped', Unmapped]));
      WriteLn(Reply.AsJSON);
    finally
      Reply.Free;
      Data.Free;
    end;
  end;
end.
