package body Wlsec with SPARK_Mode is
   function Allows (Op : Action; F : Facts) return Boolean is
      Can_Read : constant Boolean := F.Kind in Reader | Editor | Manager;
      Can_Write : constant Boolean := F.Kind in Editor | Manager;
      Own : constant Boolean := F.Assigned and F.Kind in Assigned_Reader | Assigned_Editor;
      Editable : constant Boolean :=
        F.Card_Permission and F.Source_List_Permission and
        (Can_Write or (Own and F.Kind = Assigned_Editor));
   begin
      if not F.Live_Board then
         return False;
      elsif Op = Read_Board and F.Kind = No_Role then
         return F.Visible_Board;
      elsif not F.Active_Grant then
         return False;
      end if;
      case Op is
         when Unknown_Action => return False;
         when Read_Board => return Can_Read;
         when Write_Board => return Can_Write;
         when Read_Card => return F.Card_Permission and (Can_Read or Own);
         when Edit_Card | Delete_Card => return Editable;
         when Move_Card => return Editable and F.Destination_List_Permission;
         when Delete_List => return Can_Write and F.Source_List_Permission and F.All_Cards_Allowed;
         when Export_Board => return Can_Read and F.All_Cards_Allowed;
         when Manage_Members => return F.Kind = Manager;
         when Grant_Domain => return F.Verified_Email and F.Domain_Matches;
      end case;
   end Allows;
end Wlsec;
