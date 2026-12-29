package Wlsec with SPARK_Mode, Pure is
   type Role is (No_Role, Reader, Assigned_Reader, Assigned_Editor, Editor, Manager);
   type Action is (Unknown_Action, Read_Board, Write_Board, Read_Card,
                   Edit_Card, Move_Card, Delete_Card, Delete_List,
                   Export_Board, Manage_Members, Grant_Domain);
   type Facts is record
      Kind : Role := No_Role;
      Live_Board, Active_Grant, Visible_Board, Assigned, Card_Permission,
      Source_List_Permission, Destination_List_Permission, All_Cards_Allowed,
      Verified_Email, Domain_Matches : Boolean := False;
   end record;

   function Allows (Op : Action; F : Facts) return Boolean
     with Global => null,
     Post =>
       (if Allows'Result then
          F.Live_Board
          and (F.Active_Grant or (Op = Read_Board and F.Kind = No_Role and F.Visible_Board))
          and (case Op is
                 when Unknown_Action => False,
                 when Read_Board =>
                   F.Kind in Reader | Editor | Manager or
                   (F.Kind = No_Role and F.Visible_Board),
                 when Write_Board => F.Kind in Editor | Manager,
                 when Read_Card =>
                   F.Card_Permission and
                   (F.Kind in Reader | Editor | Manager or
                    (F.Kind in Assigned_Reader | Assigned_Editor and F.Assigned)),
                 when Edit_Card | Move_Card | Delete_Card =>
                   F.Card_Permission and F.Source_List_Permission and
                   (F.Kind in Editor | Manager or
                    (F.Kind = Assigned_Editor and F.Assigned)) and
                   (Op /= Move_Card or F.Destination_List_Permission),
                 when Delete_List =>
                   F.Kind in Editor | Manager and F.Source_List_Permission and F.All_Cards_Allowed,
                 when Export_Board =>
                   F.Kind in Reader | Editor | Manager and F.All_Cards_Allowed,
                 when Manage_Members => F.Kind = Manager,
                 when Grant_Domain => F.Verified_Email and F.Domain_Matches));
end Wlsec;
