package
{
   import com.mcleodgaming.ssf2.controllers.MenuController;
   import com.mcleodgaming.ssf2.menus.DebugConsole;
   import com.mcleodgaming.ssf2.menus.ShellDebugConsole;
   import flash.display.Sprite;
   import ssf2mm.shared.EngineRefs;

   public class DebugConsoleMod extends Sprite
   {
      private static var s_console:ShellDebugConsole = null;
      private var m_host:* = null;

      public function DebugConsoleMod()
      {
         super();
      }

      public function onBoot(host:*):void
      {
         if(!host)
         {
            return;
         }
         m_host = host;
         host["replaceClass"](DebugConsole, ShellDebugConsole);
         host["addHook"]("MENU_SHOW", onMenuShow);
         EngineRefs.gameLog("[debug] console mod armed");
      }

      private function onMenuShow(ctx:* = null):void
      {
         EngineRefs.gameLog("[debug] onMenuShow mc=" + (MenuController.debugConsole != null) + " s=" + (s_console != null));
         if(m_host)
         {
            try
            {
               m_host["removeHook"]("MENU_SHOW", onMenuShow);
            }
            catch (e:*)
            {
            }
         }
         if(MenuController.debugConsole == null && s_console == null)
         {
            s_console = new ShellDebugConsole();
         }
      }
   }
}
