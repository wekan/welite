unit wlsec;
{$mode objfpc}{$H+}
interface

// Only trusted server code may derive these facts. Default(TFacts) grants nothing.
type
  TRole = (NoRole, Reader, AssignedReader, AssignedEditor, Editor, Manager);
  TAction = (UnknownAction, ReadBoard, WriteBoard, ReadCard, EditCard,
    MoveCard, DeleteCard, DeleteList, ExportBoard, ManageMembers, GrantDomain);
  TFacts = record
    Role: TRole;
    LiveBoard, ActiveGrant, VisibleBoard, Assigned, CardPermission,
      SourceListPermission, DestinationListPermission, AllCardsAllowed,
      VerifiedEmail, DomainMatches: Boolean;
  end;

function Allows(Action: TAction; const F: TFacts): Boolean;

implementation

function Allows(Action: TAction; const F: TFacts): Boolean;
var FullRead, FullWrite, OwnCard, Editable: Boolean;
begin
  Result := False;
  if not F.LiveBoard then Exit;
  if (Action = ReadBoard) and (F.Role = NoRole) then Exit(F.VisibleBoard);
  if Action = GrantDomain then Exit(F.ActiveGrant and F.VerifiedEmail and F.DomainMatches);
  if not F.ActiveGrant then Exit;
  FullRead := F.Role in [Reader, Editor, Manager];
  FullWrite := F.Role in [Editor, Manager];
  OwnCard := F.Assigned and (F.Role in [AssignedReader, AssignedEditor]);
  Editable := F.CardPermission and F.SourceListPermission and
    (FullWrite or (OwnCard and (F.Role = AssignedEditor)));
  case Action of
    ReadBoard: Result := FullRead;
    WriteBoard: Result := FullWrite;
    ReadCard: Result := F.CardPermission and (FullRead or OwnCard);
    EditCard, DeleteCard: Result := Editable;
    MoveCard: Result := Editable and F.DestinationListPermission;
    DeleteList: Result := FullWrite and F.SourceListPermission and F.AllCardsAllowed;
    ExportBoard: Result := FullRead and F.AllCardsAllowed;
    ManageMembers: Result := F.Role = Manager;
  end;
end;
end.
