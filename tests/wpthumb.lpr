program wpthumb;
{$mode objfpc}{$H+}

uses Classes, SysUtils, Types, wlthumb;

var
  Input: TFileStream;
  Output: TMemoryStream;
  Size: TPoint;
  InputType, OutputType: string;

begin
  if ParamCount <> 2 then Halt(2);
  Input := TFileStream.Create(ParamStr(1), fmOpenRead);
  try
    InputType := AttachmentThumbnailUploadType(Input, 'sample.webp',
      'application/octet-stream', ParamStr(1));
    if InputType <> 'image/webp' then
      raise Exception.Create('Could not recognize the WebP fixture');
  finally
    Input.Free;
  end;

  Output := TMemoryStream.Create;
  try
    if not RenderAttachmentThumbnail(Output, ParamStr(1), InputType, True,
      Size, OutputType) or (OutputType <> 'image/webp') or
      (Size.X <> 1) or (Size.Y <> 1) then
      raise Exception.Create('Could not generate the WebP thumbnail');
    Output.SaveToFile(ParamStr(2));
  finally
    Output.Free;
  end;
end.
