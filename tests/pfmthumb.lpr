program pfmthumb;
{$mode objfpc}{$H+}
uses Classes, SysUtils, Types, FPImage, FPReadPNG, wlthumb;

procedure Check(const Header, Raster: string; Expected: Boolean; Red, Green, Blue: Word);
var
  Output, Input: TMemoryStream;
  Reader: TFPReaderPNG;
  Image: TFPMemoryImage;
  Path, Detected, OutputType: string;
  Size: TPoint;
  Color: TFPColor;
begin
  Path := GetTempFileName(GetTempDir, 'pfm');
  Input := TMemoryStream.Create;
  Output := TMemoryStream.Create;
  Image := TFPMemoryImage.Create(0, 0);
  Reader := TFPReaderPNG.Create;
  try
    Input.WriteBuffer(Header[1], Length(Header));
    Input.WriteBuffer(Raster[1], Length(Raster));
    Input.SaveToFile(Path);
    Detected := AttachmentThumbnailUploadType(Input, 'sample.pfm', 'application/octet-stream', Path);
    if (Detected = 'image/x-portable-floatmap') <> Expected then
      raise Exception.Create('Unexpected PFM detection');
    if RenderAttachmentThumbnail(Output, Path, 'image/x-portable-floatmap', False, Size, OutputType) <> Expected then
      raise Exception.Create('Unexpected PFM rendering result');
    if Expected then
    begin
      if (OutputType <> 'image/png') or (Size.X <> 1) or (Size.Y <> 2) then
        raise Exception.Create('Unexpected PFM dimensions or thumbnail format');
      Output.Position := 0;
      Image.LoadFromStream(Output, Reader);
      Color := Image.Colors[0, 0];
      if (Color.Red <> Red) or (Color.Green <> Green) or (Color.Blue <> Blue) then
        raise Exception.Create('Unexpected top-row PFM color');
    end;
  finally
    Reader.Free;
    Image.Free;
    Output.Free;
    Input.Free;
    DeleteFile(Path);
  end;
end;

begin
  Check('PF'#10'1 2'#10'1.0'#10,
    #0#0#0#0 + #$3F#$80#0#0 + #0#0#0#0 + #$3F#$80#0#0 + #0#0#0#0 + #0#0#0#0,
    True, 65535, 0, 0);
  Check('Pf'#10'1 2'#10'-2.0'#10, #0#0#0#0 + #0#0#0#$3F, True, 65535, 65535, 65535);
  Check('Pf'#10'1 2'#10'-1.0'#10, #0#0#0#0, False, 0, 0, 0);
  Check('Pf'#10'1 2'#10'1.0'#10, #$7F#$80#0#0 + #0#0#0#0, False, 0, 0, 0);
  WriteLn('PASS: PFM recognition, endianness, scaling, row order and invalid samples');
end.
