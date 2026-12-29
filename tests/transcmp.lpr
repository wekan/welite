program transcmp;
{$mode objfpc}{$H+}{$codepage utf8}
uses SysUtils, fpjson, jsonparser, wltransf;
var Line, Text: string; Input, Reply: TJSONObject; Value: TJSONData;
begin
  SetMultiByteConversionCodePage(CP_UTF8);
  while not EOF do
  begin
    ReadLn(Line);
    Input := GetJSON(Line) as TJSONObject;
    Reply := TJSONObject.Create;
    try
      Value := Input.Find('value');
      if Input.Get('entity', False) then
      begin
        Reply.Add('xml', DecodeImportEntities(Value.AsString, False));
        Reply.Add('html', DecodeImportEntities(Value.AsString, True));
      end
      else if Input.Get('date', False) then
      begin
        if TransferDateSql(Value, Text) then
          if Text = 'NULL' then Reply.Add('iso', TJSONNull.Create)
          else Reply.Add('iso', AnsiDequotedStr(Text, ''''));
        Reply.Add('day', ExportDay(Value));
      end
      else
      begin
        if wltransf.ReadText(Value, 5, False, Text) then Reply.Add('required', Text);
        if wltransf.ReadText(Value, 5, True, Text) then Reply.Add('optional', Text);
        Reply.Add('plain', PlainObject(Value, ['title']));
      end;
      WriteLn(Reply.AsJSON);
    finally
      Reply.Free;
      Input.Free;
    end;
  end;
end.
