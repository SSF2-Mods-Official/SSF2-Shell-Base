package com.masterwex.ane.upscaler
{
   import flash.external.ExtensionContext;

   public class Upscaler
   {
      private static var _ctx:ExtensionContext;
      private static var _initErr:String = "";

      public function Upscaler()
      {
         super();
      }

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
               _initErr = "";
               return true;
            }
            _initErr = "createExtensionContext returned null";
         }
         catch(e:Error)
         {
            _initErr = String(e);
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

      public static function startRecording(outPath:String, fps:int = 30, bitrateKbps:int = 520, showBorder:Boolean = false) : Boolean
      {
         if(!_ctx)
         {
            return false;
         }
         return Boolean(_ctx.call("startRecording",outPath,fps,bitrateKbps,showBorder ? 1 : 0));
      }

      public static function stopRecording() : Boolean
      {
         if(!_ctx)
         {
            return true;
         }
         return Boolean(_ctx.call("stopRecording"));
      }

      public static function isRecording() : Boolean
      {
         if(!_ctx)
         {
            return false;
         }
         return Boolean(_ctx.call("isRecording"));
      }

      public static function getRecordInfo() : String
      {
         if(!_ctx)
         {
            return _initErr || "no context";
         }
         return String(_ctx.call("getRecordInfo"));
      }

      public static function embedCoverArt(mp4Path:String, imgPath:String) : Boolean
      {
         if(!_ctx)
         {
            return false;
         }
         return Boolean(_ctx.call("embedCoverArt",mp4Path,imgPath));
      }

      public static function shutdown() : void
      {
         if(!_ctx)
         {
            return;
         }
         try { _ctx.call("stop"); } catch(e:Error) {}
         try { _ctx.dispose(); } catch(e2:Error) {}
         _ctx = null;
      }
   }
}
