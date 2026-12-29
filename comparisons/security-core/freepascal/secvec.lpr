program secvec;
{$mode objfpc}{$H+}
uses wlsec;
var A:TAction; R:TRole; M:Integer; F:TFacts;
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
end.
