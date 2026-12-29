with Ada.Text_IO;
with Wlsec; use Wlsec;
procedure Secvec is
   type Mask is mod 1024;
   F : Facts;
begin
   for Op in Action loop
      for Kind in Role loop
         for M in Mask loop
            F := (Kind, (M and 1) /= 0, (M and 2) /= 0, (M and 4) /= 0,
                  (M and 8) /= 0, (M and 16) /= 0, (M and 32) /= 0,
                  (M and 64) /= 0, (M and 128) /= 0, (M and 256) /= 0,
                  (M and 512) /= 0);
            Ada.Text_IO.Put (Character'(if Allows (Op, F) then '1' else '0'));
         end loop;
      end loop;
   end loop;
end Secvec;
