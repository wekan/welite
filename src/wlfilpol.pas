unit wlfilpol;
{$mode objfpc}{$H+}
interface
type
  TAvatarRead = (arUnknown, arCurrent, arLegacy);
  TAvatarFacts = record
    SignedIn, KnownOwner, NamedPublicBoard, ActiveMember: Boolean;
  end;

function CanReadAvatar(Op: TAvatarRead; const F: TAvatarFacts): Boolean;
// Only for already authorized, unmodified bytes. Sanitized SVG has its own path.
function InlineRaster(const Mime: string): Boolean;

implementation
function CanReadAvatar(Op: TAvatarRead; const F: TAvatarFacts): Boolean;
begin
  case Op of
    arCurrent: Result := F.SignedIn or (F.KnownOwner and F.NamedPublicBoard and F.ActiveMember);
    arLegacy: Result := F.SignedIn;
    else Result := False;
  end;
end;

function InlineRaster(const Mime: string): Boolean;
begin
  Result := (Mime = 'image/png') or (Mime = 'image/jpeg') or (Mime = 'image/pjpeg') or
    (Mime = 'image/gif') or (Mime = 'image/webp') or (Mime = 'image/bmp');
end;
end.
