program depcmp;
{$mode objfpc}{$H+}
uses SysUtils,fpjson,jsonparser,wldep,wlvector;
var Line,Color,Icon:string;Row,OutputRow:TJSONObject;
begin
  SetMultiByteConversionCodePage(CP_UTF8);
  while not EOF do
  begin
    ReadLn(Line);
    Row:=GetJSON(Line) as TJSONObject;
    OutputRow:=TJSONObject.Create;
    try
      Color:=Row.Get('color','');Icon:=Row.Get('icon','');
      OutputRow.Add('color',EdgeColor(Color));
      OutputRow.Add('icon',EdgeIcon(Icon));
      OutputRow.Add('svg',RenderConnector(vmSvg,0,0,1,1,2,2,Color));
      OutputRow.Add('vml',RenderConnector(vmVml,0,0,1,1,2,2,Color));
      WriteLn(OutputRow.AsJSON);
    finally OutputRow.Free;Row.Free end;
  end;
end.
