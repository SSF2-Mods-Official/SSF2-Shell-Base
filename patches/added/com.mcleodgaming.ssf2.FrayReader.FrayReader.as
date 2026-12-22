package com.mcleodgaming.ssf2.FrayReader
{
   import com.mcleodgaming.ssf2.engine.InteractiveSprite;
   import com.mcleodgaming.ssf2.modhost.ModHooks;
   import com.mcleodgaming.ssf2.modhost.ModHost;
   import com.mcleodgaming.ssf2.util.GameLog;
   import com.mcleodgaming.ssf2.util.Utils;
   import flash.display.Bitmap;
   import flash.display.BitmapData;
   import flash.display.MovieClip;
   import flash.display.PixelSnapping;
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.system.ApplicationDomain;
   import flash.utils.ByteArray;
   
   public class FrayReader
   {
      
      private static var m_installed:Boolean = false;
      
      private static var s_packCache:Object = {};
      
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
         var lid:String = null;
         var slot:String = null;
         try
         {
            shot = param1.projectile as InteractiveSprite;
            if(!shot)
            {
               return;
            }
            lid = String(shot["LinkageID"] || "");
            if(lid == "NeutralSpecialProjectile") slot = "proj_nspec";
            else if(lid == "SideSpecialProjectile") slot = "proj_fspec";
            else if(lid == "UpSpecialProjectile") slot = "proj_uspec";
            else if(lid == "DownSpecialProjectile") slot = "proj_dspec";
            else return;
            shot.playFrame("attack_idle");
            attachShotArt(shot,slot);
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
      
      private static function attachShotArt(shot:InteractiveSprite, animName:String) : void
      {
         var ownerId:String = null;
         var cache:Object = null;
         var entity:FrayEntity = null;
         var files:Object = null;
         var mc:MovieClip = null;
         var art:Sprite = null;
         var bits:Object = null;
         var tick:int = 0;
         try
         {
            ownerId = shot.APIInstance && shot.APIInstance.instance && shot.APIInstance.instance.getOwner() ? String(shot.APIInstance.instance.getOwner().getCharacterStat("statsName") || "") : "";
         }
         catch(e:*)
         {
            ownerId = "";
         }
         cache = ownerId ? s_packCache[ownerId] : null;
         if(!cache)
         {
            return;
         }
         entity = cache.entity as FrayEntity;
         files = cache.files;
         if(!entity || !entity.has(animName))
         {
            return;
         }
         mc = shot.MC;
         if(!mc)
         {
            return;
         }
         art = new Sprite();
         art.scaleY = -1;
         art.mouseEnabled = false;
         art.mouseChildren = false;
         mc.addChild(art);
         bits = {};
         mc.addEventListener(Event.ENTER_FRAME,function(ev:Event):void
         {
            var len:int = 0;
            var pics:Array = null;
            var part:Object = null;
            var bd:BitmapData = null;
            var bytes:ByteArray = null;
            var bmp:Bitmap = null;
            var holder:Sprite = null;
            var crisp:Boolean = false;
            var k:String = null;
            if(!mc.parent && !mc.stage)
            {
               mc.removeEventListener(Event.ENTER_FRAME,arguments.callee);
               for(k in bits)
               {
                  try { (bits[k] as BitmapData).dispose(); } catch(de:*) {}
               }
               bits = null;
               return;
            }
            len = entity.lengthOf(animName);
            if(len < 1) len = 1;
            pics = entity.pictures(animName,tick % len);
            tick++;
            while(art.numChildren) art.removeChildAt(0);
            crisp = Utils.isCrispQuality();
            for each(part in pics)
            {
               bd = bits[part.path] as BitmapData;
               if(!bd && files && files[part.path])
               {
                  bytes = files[part.path] as ByteArray;
                  bytes.position = 0;
                  try { bd = FrayPng.decode(bytes); } catch(pe:*) { bd = null; }
                  if(bd) bits[part.path] = bd;
               }
               if(!bd) continue;
               holder = new Sprite();
               holder.x = part.x;
               holder.y = part.y;
               holder.scaleX = part.scaleX;
               holder.scaleY = part.scaleY;
               holder.rotation = part.rotation;
               bmp = new Bitmap(bd,crisp ? PixelSnapping.ALWAYS : PixelSnapping.AUTO,!crisp);
               holder.addChild(bmp);
               art.addChild(holder);
            }
         });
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
               return;
            }
            files = FrayZip.read(bytes);
            entity = FrayEntity.fromPack(files);
            if(!entity)
            {
               GameLog.write("[FrayReader] no entity " + who.LinkageName);
               return;
            }
            if(who.LinkageName)
            {
               s_packCache[who.LinkageName] = {"entity":entity,"files":files};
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
