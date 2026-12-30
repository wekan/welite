with File_Policy;
with Ada.Command_Line;
with Board_Policy;
with Ada.Text_IO;
with Wlsec; use Wlsec;
procedure Secvec is
   type Avatar_Mask is mod 16;
   Avatar : File_Policy.Avatar_Facts;
   type Mask is mod 1024;
   F : Facts;
   type Board_Mask is mod 4096;
   Board : Board_Policy.Board_Facts;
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
   for Op in Board_Policy.Operation loop
      for M in Board_Mask loop
         Board := ((M and 1) /= 0, (M and 2) /= 0, (M and 4) /= 0,
                   (M and 8) /= 0, (M and 16) /= 0, (M and 32) /= 0,
                   (M and 64) /= 0, (M and 128) /= 0, (M and 256) /= 0,
                   (M and 512) /= 0, (M and 1024) /= 0, (M and 2048) /= 0);
         Ada.Text_IO.Put
           (Character'Val (Character'Pos ('0') + Board_Policy.Decision'Pos
              (Board_Policy.Decide (Op, Board))));
      end loop;
   end loop;
   for Op in File_Policy.Avatar_Read loop
      for M in Avatar_Mask loop
         Avatar := ((M and 1) /= 0, (M and 2) /= 0, (M and 4) /= 0, (M and 8) /= 0);
         Ada.Text_IO.Put (Character'(if File_Policy.Can_Read (Op, Avatar) then '1' else '0'));
      end loop;
   end loop;
   for I in 1 .. Ada.Command_Line.Argument_Count loop
      Ada.Text_IO.Put (Character'(if File_Policy.Inline_Raster (Ada.Command_Line.Argument (I))
                                  then '1' else '0'));
   end loop;
end Secvec;
