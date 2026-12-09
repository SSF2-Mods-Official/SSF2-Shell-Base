package com.mcleodgaming.ssf2.util
{
   import flash.filesystem.File;
   import flash.filesystem.FileMode;
   import flash.filesystem.FileStream;
   import flash.utils.getDefinitionByName;
   import flash.utils.setTimeout;
   
   /**
    * Engine2-resident batched log writer & toggle controller (not shadowed by engine1.swc's GameLog).
    */
   public class GameLogCtl
   {
      private static var m_buf:Array = [];
      private static var m_timerArmed:Boolean = false;
      private static var m_exitArmed:Boolean = false;
      private static var m_enabledLoaded:Boolean = false;
      private static var m_enabled:Boolean = true;
      private static const DEFAULT_REL:String = "expansions/state/game.log";
      private static const CONFIG_REL:String = "expansions/user/gamelog.json";
      private static const FLUSH_MS:int = 250;
      private static const FLUSH_BATCH_LIMIT:int = 64;
      
      public function GameLogCtl()
      {
         super();
      }
      
      public static function isEnabled() : Boolean
      {
         if(!m_enabledLoaded)
         {
            m_enabledLoaded = true;
            loadConfig();
         }
         return m_enabled;
      }
      
      public static function setEnabled(v:Boolean) : void
      {
         m_enabledLoaded = true;
         if(m_enabled && !v)
         {
            flush();
         }
         m_enabled = v;
         saveConfig();
      }
      
      private static function loadConfig() : void
      {
         try
         {
            var f:File = File.applicationDirectory.resolvePath(CONFIG_REL);
            if(!f.exists)
            {
               return;
            }
            var fs:FileStream = new FileStream();
            fs.open(f,FileMode.READ);
            var obj:Object = JSON.parse(fs.readUTFBytes(fs.bytesAvailable));
            fs.close();
            if(obj && obj.hasOwnProperty("enabled"))
            {
               m_enabled = Boolean(obj.enabled);
            }
         }
         catch(err:*)
         {
         }
      }
      
      private static function saveConfig() : void
      {
         try
         {
            var f:File = new File(File.applicationDirectory.resolvePath(CONFIG_REL).nativePath);
            if(f.parent && !f.parent.exists)
            {
               f.parent.createDirectory();
            }
            var fs:FileStream = new FileStream();
            fs.open(f,FileMode.WRITE);
            fs.writeUTFBytes(JSON.stringify({"enabled":m_enabled}));
            fs.close();
         }
         catch(err:*)
         {
         }
      }
      
      public static function write(line:String) : void
      {
         if(!isEnabled())
         {
            return;
         }
         var s:String = line == null ? "" : String(line);
         m_buf.push(s);
         if(!m_exitArmed)
         {
            m_exitArmed = true;
            try
            {
               var naCls:* = getDefinitionByName("flash.desktop.NativeApplication");
               if(naCls && naCls.nativeApplication)
               {
                  naCls.nativeApplication.addEventListener("exiting",onExiting,false,0,true);
               }
            }
            catch(naErr:*)
            {
            }
         }
         if(m_buf.length >= FLUSH_BATCH_LIMIT || s.indexOf("UNCAUGHT") >= 0 || s.indexOf("*****ERROR*****") >= 0 || s.indexOf("FATAL") >= 0)
         {
            flush();
            return;
         }
         if(!m_timerArmed)
         {
            m_timerArmed = true;
            setTimeout(onTimer,FLUSH_MS);
         }
      }
      
      private static function onTimer() : void
      {
         m_timerArmed = false;
         flush();
      }
      
      private static function onExiting(e:*) : void
      {
         flush();
      }
      
      public static function flush() : void
      {
         if(m_buf.length == 0)
         {
            return;
         }
         var chunk:String = m_buf.join("\n") + "\n";
         m_buf.length = 0;
         try
         {
            var f:File = new File(File.applicationDirectory.resolvePath(DEFAULT_REL).nativePath);
            if(f.parent && !f.parent.exists)
            {
               f.parent.createDirectory();
            }
            var fs:FileStream = new FileStream();
            fs.open(f,FileMode.APPEND);
            fs.writeUTFBytes(chunk);
            fs.close();
         }
         catch(err:*)
         {
         }
      }
   }
}
