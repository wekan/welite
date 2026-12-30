package body File_Policy with SPARK_Mode is
   function Can_Read (Op : Avatar_Read; F : Avatar_Facts) return Boolean is
   begin
      case Op is
         when Unknown => return False;
         when Legacy => return F.Signed_In;
         when Current =>
            return F.Signed_In or (F.Known_Owner and F.Named_Public_Board and F.Active_Member);
      end case;
   end Can_Read;

   function Inline_Raster (Mime : String) return Boolean is
     (Mime = PNG or Mime = JPEG or Mime = PJPEG or
      Mime = GIF or Mime = WEBP or Mime = BMP);
end File_Policy;
