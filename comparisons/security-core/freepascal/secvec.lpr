program secvec;
{$mode objfpc}{$H+}
uses wlsec, wlbdpol, wlfilpol;
var A:TAction; R:TRole; M:Integer; F:TFacts; Op:TBoardOperation; Board:TBoardFacts;
    ReadOp:TAvatarRead; Avatar:TAvatarFacts;
begin
  for A in TAction do
    for R in TRole do
      for M:=0 to 1023 do
      begin
        F.Role:=R;
        F.LiveBoard:=M and 1<>0;
        F.ActiveGrant:=M and 2<>0;
        F.VisibleBoard:=M and 4<>0;
        F.Assigned:=M and 8<>0;
        F.CardPermission:=M and 16<>0;
        F.SourceListPermission:=M and 32<>0;
        F.DestinationListPermission:=M and 64<>0;
        F.AllCardsAllowed:=M and 128<>0;
        F.VerifiedEmail:=M and 256<>0;
        F.DomainMatches:=M and 512<>0;
        Write(Ord(Allows(A,F)));
      end;
  for Op in TBoardOperation do
    for M:=0 to 4095 do
    begin
      Board.Enabled:=M and 1<>0;
      Board.SiteAdmin:=M and 2<>0;
      Board.CreationOpen:=M and 4<>0;
      Board.VisibilityOpen:=M and 8<>0;
      Board.PrivateRequest:=M and 16<>0;
      Board.LiveBoard:=M and 32<>0;
      Board.BoardAdmin:=M and 64<>0;
      Board.OrdersClear:=M and 128<>0;
      Board.TemplateContainer:=M and 256<>0;
      Board.ProfileMatches:=M and 512<>0;
      Board.LaneBelongs:=M and 1024<>0;
      Board.LiveTemplateLane:=M and 2048<>0;
      Write(Ord(DecideBoard(Op,Board)));
    end;
  for ReadOp in TAvatarRead do
    for M:=0 to 15 do
    begin
      Avatar.SignedIn:=M and 1<>0;
      Avatar.KnownOwner:=M and 2<>0;
      Avatar.NamedPublicBoard:=M and 4<>0;
      Avatar.ActiveMember:=M and 8<>0;
      Write(Ord(CanReadAvatar(ReadOp,Avatar)));
    end;
  for M:=1 to ParamCount do Write(Ord(InlineRaster(ParamStr(M))));
end.
