unit wlbdpol;
{$mode objfpc}{$H+}
interface

// Server-derived facts only. Open means the relevant site restriction is off.
// BoardAdmin requires active board membership, even for site administrators.
type
  TBoardOperation = (boUnknown, boCreate, boClone, boVisibility, boTemplateDestination);
  TBoardDecision = (bdDenied, bdAllowed, bdForcePrivate);
  TBoardFacts = record
    Enabled, SiteAdmin, CreationOpen, VisibilityOpen, PrivateRequest,
    LiveBoard, BoardAdmin, OrdersClear, TemplateContainer, ProfileMatches,
    LaneBelongs, LiveTemplateLane: Boolean;
  end;

function DecideBoard(Op:TBoardOperation; const F:TBoardFacts):TBoardDecision;

implementation

function DecideBoard(Op:TBoardOperation; const F:TBoardFacts):TBoardDecision;
begin
  Result:=bdDenied;
  if not F.Enabled then Exit;
  case Op of
    boCreate, boClone:
      begin
        if not (F.CreationOpen or F.SiteAdmin) then Exit;
        if (Op=boClone) and not (F.LiveBoard and (F.BoardAdmin or F.SiteAdmin)) then Exit;
        if F.PrivateRequest or F.VisibilityOpen then Result:=bdAllowed
        else Result:=bdForcePrivate;
      end;
    boVisibility:
      if F.LiveBoard and (F.BoardAdmin or F.SiteAdmin) and
        (F.PrivateRequest or (F.VisibilityOpen and F.OrdersClear)) then Result:=bdAllowed;
    boTemplateDestination:
      if F.LiveBoard and F.BoardAdmin and F.TemplateContainer and F.ProfileMatches and
        F.LaneBelongs and F.LiveTemplateLane then Result:=bdAllowed;
    boUnknown: ;
  end;
end;
end.
