program wpthumb;
{$mode objfpc}{$H+}

uses Classes, SysUtils, Types, wlthumb;

const
  Fixture: array[0..35] of Byte = (
    $52, $49, $46, $46, $1c, $00, $00, $00, $57, $45, $42, $50,
    $56, $50, $38, $4c, $10, $00, $00, $00, $2f, $00, $00, $00,
    $00, $07, $50, $c2, $fe, $47, $ff, $03, $11, $d1, $ff, $00);

procedure CheckThumbnail(const Path: string; Output: TMemoryStream);
var
  Input: TFileStream;
  Size: TPoint;
  InputType, OutputType: string;
begin
  Input := TFileStream.Create(Path, fmOpenRead);
  try
    InputType := AttachmentThumbnailUploadType(Input, 'sample.webp',
      'application/octet-stream', Path);
    if InputType <> 'image/webp' then
      raise Exception.Create('Could not recognize WebP input');
  finally
    Input.Free;
  end;

  Output.Clear;
  if not RenderAttachmentThumbnail(Output, Path, InputType, True,
    Size, OutputType) or (OutputType <> 'image/webp') or
    (Size.X <> 1) or (Size.Y <> 1) then
    raise Exception.Create('Could not generate the WebP thumbnail');
end;

var
  Path: string;
  Input: TFileStream;
  Output: TMemoryStream;
begin
  Path := GetTempFileName;
  Output := TMemoryStream.Create;
  try
    Input := TFileStream.Create(Path, fmCreate);
    try
      Input.WriteBuffer(Fixture, SizeOf(Fixture));
    finally
      Input.Free;
    end;
    CheckThumbnail(Path, Output);
    Output.SaveToFile(Path);
    CheckThumbnail(Path, Output);
    WriteLn('PASS: WebP upload recognition and thumbnail round trip');
  finally
    Output.Free;
    DeleteFile(Path);
  end;
end.
