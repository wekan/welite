package File_Policy with SPARK_Mode, Pure is
   type Avatar_Read is (Unknown, Current, Legacy);
   type Avatar_Facts is record
      Signed_In, Known_Owner, Named_Public_Board, Active_Member : Boolean := False;
   end record;

   function Can_Read (Op : Avatar_Read; F : Avatar_Facts) return Boolean
     with Post => Can_Read'Result =
       ((Op /= Unknown and F.Signed_In) or
        (Op = Current and F.Known_Owner and F.Named_Public_Board and F.Active_Member));

   PNG : constant String := "image/png";
   JPEG : constant String := "image/jpeg";
   PJPEG : constant String := "image/pjpeg";
   GIF : constant String := "image/gif";
   WEBP : constant String := "image/webp";
   BMP : constant String := "image/bmp";

   function Inline_Raster (Mime : String) return Boolean
     with Post => Inline_Raster'Result =
       (Mime = PNG or Mime = JPEG or Mime = PJPEG or
        Mime = GIF or Mime = WEBP or Mime = BMP);
end File_Policy;
