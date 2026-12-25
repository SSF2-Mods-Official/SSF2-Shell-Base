package com.masterwex.ane.upscaler
{
   import com.mcleodgaming.ssf2.util.GameLog;
   import flash.external.ExtensionContext;

   public class Upscaler
   {
      private static var _ctx:ExtensionContext;
      private static var _initErr:String = "";

      public function Upscaler()
      {
         super();
      }

      /**
       * Must be called from main application SWF (e.g. ModHost.boot) so AIR's
       * SecurityDomain check succeeds.
       */
      public static function initialize() : Boolean
      {
         if(_ctx)
         {
            return true;
         }
         try
         {
            _ctx = ExtensionContext.createExtensionContext("com.masterwex.ane.upscaler",null);
            if(_ctx)
            {
               var sup:Boolean = Boolean(_ctx.call("isSupported"));
               _initErr = "";
               GameLog.write("[Upscaler] ANE context created OK, isSupported=" + sup);
               return true;
            }
            _initErr = "createExtensionContext returned null";
            GameLog.write("[Upscaler] " + _initErr);
         }
         catch(e:Error)
         {
            _initErr = String(e);
            GameLog.write("[Upscaler] init error: " + _initErr);
         }
         return false;
      }

      public static function warmup() : void
      {
         if(!_ctx)
         {
            initialize();
         }
      }

      public static function isSupported() : Boolean
      {
         if(!_ctx)
         {
            return false;
         }
         return Boolean(_ctx.call("isSupported"));
      }

      public static function start(mode:int = 0) : Boolean
      {
         if(!_ctx)
         {
            return false;
         }
         return Boolean(_ctx.call("start",mode));
      }

      public static function stop() : Boolean
      {
         if(!_ctx)
         {
            return true;
         }
         return Boolean(_ctx.call("stop"));
      }

      public static function setMode(mode:int) : Boolean
      {
         if(!_ctx)
         {
            return false;
         }
         return Boolean(_ctx.call("setMode",mode));
      }

      public static function isActive() : Boolean
      {
         if(!_ctx)
         {
            return false;
         }
         return Boolean(_ctx.call("isActive"));
      }

      public static function getLastError() : String
      {
         if(!_ctx)
         {
            return _initErr || "no context";
         }
         return String(_ctx.call("getLastError"));
      }

      public static function shutdown() : void
      {
         if(!_ctx)
         {
            return;
         }
         try
         {
            _ctx.call("stop");
         }
         catch(e:Error)
         {
         }
         try
         {
            _ctx.dispose();
         }
         catch(e2:Error)
         {
         }
         _ctx = null;
      }
   }
}
