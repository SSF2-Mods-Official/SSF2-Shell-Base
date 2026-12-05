package com.mcleodgaming.ssf2.FrayReader
{
   import com.mcleodgaming.ssf2.engine.InteractiveSprite;
   import com.mcleodgaming.ssf2.modhost.ModHooks;
   import com.mcleodgaming.ssf2.modhost.ModHost;
   import com.mcleodgaming.ssf2.util.GameLog;
   import flash.display.MovieClip;
   import flash.events.Event;
   import flash.system.ApplicationDomain;
   import flash.utils.ByteArray;
   
   public class FrayReader
   {
      
      private static var m_installed:Boolean = false;
      
      public static function install() : void
      {
         if(m_installed)
         {
            return;
         }
         m_installed = true;
         ModHost.addHook(ModHooks.AFTER_CHARACTER_SPAWN,onSpawn);
         ModHost.addHook(ModHooks.AFTER_PROJECTILE_SPAWN,onShot);
         GameLog.write("[FrayReader] installed");
      }
      
      private static function onShot(param1:Object) : void
      {
         var shot:InteractiveSprite = null;
         try
         {
            shot = param1.projectile as InteractiveSprite;
            if(!shot || String(shot["LinkageID"]) != "NeutralSpecialProjectile")
            {
               return;
            }
            shot.playFrame("attack_idle");
            shot.addEventListener("attackHit",function(param2:Event):void
            {
               try
               {
                  shot["destroy"]();
               }
               catch(err:*)
               {
               }
            },{"persistent":true});
            shot.addEventListener("attackHitShield",function(param2:Event):void
            {
               try
               {
                  shot["destroy"]();
               }
               catch(err:*)
               {
               }
            },{"persistent":true});
         }
         catch(err:*)
         {
            GameLog.write("[FrayReader] shot " + err);
         }
      }
      
      private static function onSpawn(param1:Object) : void
      {
         var who:InteractiveSprite = null;
         var mc:MovieClip = null;
         var domain:ApplicationDomain = null;
         var mainClass:Class = null;
         var embedded:Class = null;
         var bytes:ByteArray = null;
         var files:Object = null;
         var entity:FrayEntity = null;
         try
         {
            who = param1.character as InteractiveSprite;
            if(!who || !who.MC)
            {
               return;
            }
            mc = who.MC;
            bytes = mc["frayPack"] as ByteArray;
            if(!bytes && mc.loaderInfo)
            {
               domain = mc.loaderInfo.applicationDomain;
               if(domain.hasDefinition("Main"))
               {
                  mainClass = domain.getDefinition("Main") as Class;
                  embedded = mainClass["pack"] as Class;
                  if(embedded)
                  {
                     bytes = new embedded() as ByteArray;
                  }
               }
            }
            if(!bytes)
            {
               GameLog.write("[FrayReader] no pack " + who.LinkageName);
               return;
            }
            files = FrayZip.read(bytes);
            entity = FrayEntity.fromPack(files);
            if(!entity)
            {
               GameLog.write("[FrayReader] no entity " + who.LinkageName);
               return;
            }
            new FrayBody(who,entity,files);
            GameLog.write("[FrayReader] body " + who.LinkageName);
         }
         catch(err:*)
         {
            GameLog.write("[FrayReader] spawn skipped: " + err);
         }
      }
   }
}
