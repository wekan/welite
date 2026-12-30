package body Board_Policy with SPARK_Mode is
   function Decide (Op : Operation; F : Board_Facts) return Decision is
      Manages : constant Boolean := F.Live_Board and (F.Board_Admin or F.Site_Admin);
   begin
      if not F.Enabled then
         return Denied;
      end if;
      case Op is
         when Unknown => return Denied;
         when Create_Board | Clone_Board =>
            if (Op = Clone_Board and not Manages) or
               (not F.Site_Admin and not F.Creation_Open) then
               return Denied;
            end if;
            return (if F.Visibility_Open or F.Private_Request then Allowed else Force_Private);
         when Change_Visibility =>
            if not Manages or
              (not F.Private_Request and (not F.Orders_Clear or not F.Visibility_Open)) then
               return Denied;
            end if;
         when Save_Template =>
            if not (F.Profile_Matches and F.Board_Admin and F.Live_Board and
                    F.Template_Container and F.Live_Template_Lane and F.Lane_Belongs) then
               return Denied;
            end if;
      end case;
      return Allowed;
   end Decide;
end Board_Policy;
