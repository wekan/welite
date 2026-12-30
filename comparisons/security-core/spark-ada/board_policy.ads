package Board_Policy with SPARK_Mode, Pure is
   type Operation is (Unknown, Create_Board, Clone_Board, Change_Visibility, Save_Template);
   type Decision is (Denied, Allowed, Force_Private);
   type Board_Facts is record
      Enabled, Site_Admin, Creation_Open, Visibility_Open, Private_Request,
      Live_Board, Board_Admin, Orders_Clear, Template_Container, Profile_Matches,
      Lane_Belongs, Live_Template_Lane : Boolean := False;
   end record;

   function Decide (Op : Operation; F : Board_Facts) return Decision
     with Post =>
       Decide'Result =
         (case Op is
             when Unknown => Denied,
             when Create_Board | Clone_Board =>
               (if not F.Enabled or not (F.Creation_Open or F.Site_Admin) or
                  (Op = Clone_Board and
                   not (F.Live_Board and (F.Site_Admin or F.Board_Admin))) then Denied
                elsif not F.Visibility_Open and not F.Private_Request then Force_Private
                else Allowed),
             when Change_Visibility =>
               (if F.Enabled and F.Live_Board and (F.Board_Admin or F.Site_Admin) and
                  (F.Private_Request or (F.Visibility_Open and F.Orders_Clear))
                then Allowed else Denied),
             when Save_Template =>
               (if F.Enabled and F.Live_Board and F.Board_Admin and F.Template_Container and
                  F.Profile_Matches and F.Lane_Belongs and F.Live_Template_Lane
                then Allowed else Denied));
end Board_Policy;
