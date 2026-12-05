package com.mcleodgaming.ssf2.FrayStage
{
   import com.mcleodgaming.ssf2.controllers.GameController;
   import com.mcleodgaming.ssf2.modhost.ModHooks;
   import com.mcleodgaming.ssf2.modhost.ModHost;
   import com.mcleodgaming.ssf2.util.GameLog;
   import flash.display.MovieClip;
   import flash.events.Event;
   import flash.system.ApplicationDomain;
   import flash.utils.ByteArray;
   
   public class FrayStage
   {
      
      private static var m_installed:Boolean = false;
      
      private static var m_clouds:Array;
      
      private static var m_entity:FrayStageEntity;
      
      private static var m_files:Object;
      
      private static var m_dressed:Boolean = false;
      
      private static var m_hidden:Boolean = false;
      
      private static var m_platformTicks:int = 0;
      
      private static var m_platformDriven:Boolean = false;
      
      public static function install() : void
      {
         if(m_installed)
         {
            return;
         }
         m_installed = true;
         ModHost.addHook(ModHooks.MODE_START,onStart);
         GameLog.write("[FrayStage] installed");
      }
      
      private static function onStart(param1:Object) : void
      {
         var stageMC:MovieClip = null;
         var bytes:ByteArray = null;
         var domain:ApplicationDomain = null;
         var mainClass:Class = null;
         var embedded:Class = null;
         var files:Object = null;
         var entity:FrayStageEntity = null;
         try
         {
            stageMC = GameController.stage;
            if(!stageMC)
            {
               return;
            }
            bytes = stageMC["frayPack"] as ByteArray;
            if(!bytes && stageMC.loaderInfo)
            {
               domain = stageMC.loaderInfo.applicationDomain;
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
            files = FrayStageEntity.readZip(bytes);
            entity = FrayStageEntity.fromPack(files);
            if(!entity)
            {
               GameLog.write("[FrayStage] no stage entity");
               return;
            }
            m_entity = entity;
            m_files = files;
            m_dressed = false;
            m_hidden = false;
            m_platformTicks = 0;
            m_platformDriven = false;
            m_clouds = FrayStageBuild.apply(stageMC,entity,files);
            stageMC.addEventListener(Event.ENTER_FRAME,onFrame);
            GameLog.write("[FrayStage] built clouds=" + (m_clouds ? m_clouds.length : 0));
         }
         catch(err:*)
         {
            GameLog.write("[FrayStage] " + err);
         }
      }
      
      private static function onFrame(param1:Event) : void
      {
         var stageMC:MovieClip = param1.currentTarget as MovieClip;
         var item:Object = null;
         if(!stageMC || !stageMC.parent && !stageMC.stage)
         {
            if(stageMC)
            {
               stageMC.removeEventListener(Event.ENTER_FRAME,onFrame);
            }
            return;
         }
         if(!m_dressed && m_entity)
         {
            m_dressed = FrayStageBuild.dressCamera(stageMC,m_entity,m_files);
         }
         if(!m_hidden && GameController.stageData)
         {
            FrayStageBuild.hideFills(stageMC.terrain as MovieClip);
            m_hidden = true;
         }
         FrayStage.kickPlatform(stageMC);
         if(!m_clouds)
         {
            return;
         }
         for each(item in m_clouds)
         {
            item.at += item.speed;
            if(item.at >= item.wide)
            {
               item.at -= item.wide;
            }
            item.clip.x = item.base + item.at;
         }
      }
      
      private static function kickPlatform(param1:MovieClip) : void
      {
         var data:* = GameController.stageData;
         var clip:MovieClip = null;
         var plats:* = null;
         var moving:* = null;
         var body:* = null;
         var owned:Boolean = false;
         var i:int = 0;
         var speed:Number = 0;
         if(!data || !param1)
         {
            return;
         }
         try
         {
         clip = FrayStage.findNamed(param1.terrain as MovieClip,"frayMovingPlatform");
         plats = data.Platforms;
         moving = data.MovingPlatforms;
         if(m_platformTicks == 0)
         {
            GameLog.write("[FrayStage] platform clip=" + (clip ? clip.x + "," + clip.y + " move1=" + (clip.movement1 ? clip.movement1.xSpeed : "none") + " api=" + (clip.classAPI ? "yes" : "no") : "missing") + " platforms=" + (plats ? plats.length : 0) + " moving=" + (moving ? moving.length : 0));
         }
         if(moving)
         {
            i = 0;
            while(i < moving.length)
            {
               if(moving[i] && clip && (moving[i].Container == clip || moving[i].Container && moving[i].Container.name == "frayMovingPlatform"))
               {
                  owned = true;
                  body = moving[i];
               }
               i++;
            }
         }
         if(!body && plats)
         {
            i = 0;
            while(i < plats.length)
            {
               if(plats[i] && clip && (plats[i].Container == clip || plats[i].Container && plats[i].Container.name == "frayMovingPlatform"))
               {
                  body = plats[i];
               }
               i++;
            }
         }
         if(body && "getXSpeed" in body)
         {
            speed = Number(body.getXSpeed());
         }
         if(m_platformTicks < 6 || m_platformTicks % 60 == 0)
         {
            GameLog.write("[FrayStage] platform t=" + m_platformTicks + " x=" + (clip ? clip.x : "none") + " speed=" + speed + " owned=" + owned + " driven=" + m_platformDriven);
         }
         m_platformTicks++;
         if(body && speed == 0 && !m_platformDriven)
         {
            body.clearMovement();
            body.addMovement({
               "xSpeed":1,
               "moveTime":863,
               "waitTime":1,
               "noDropThrough":true
            });
            body.addMovement({
               "xSpeed":-1,
               "moveTime":863,
               "waitTime":1,
               "noDropThrough":true
            });
            body.setXSpeed(1);
            m_platformDriven = true;
            GameLog.write("[FrayStage] platform injected speed=1 owned=" + owned);
            speed = 1;
         }
         if(body && !owned)
         {
            body.PERFORMALL();
         }
         else if(!body && clip)
         {
            FrayStage.slideClip(clip);
         }
         }
         catch(err:*)
         {
            GameLog.write("[FrayStage] platform " + err);
         }
      }
      
      private static function slideClip(param1:MovieClip) : void
      {
         var dir:int = param1.frayDir ? int(param1.frayDir) : 1;
         var start:Number = param1.frayStart == null ? param1.x : Number(param1.frayStart);
         param1.frayStart = start;
         param1.x += dir;
         if(dir > 0 && param1.x >= start + 863)
         {
            dir = -1;
         }
         else if(dir < 0 && param1.x <= start)
         {
            dir = 1;
         }
         param1.frayDir = dir;
         if(m_platformTicks < 6 || m_platformTicks % 60 == 0)
         {
            GameLog.write("[FrayStage] platform sliding clip x=" + param1.x);
         }
      }
      
      private static function findNamed(param1:MovieClip, param2:String) : MovieClip
      {
         var i:int = 0;
         var child:MovieClip = null;
         if(!param1)
         {
            return null;
         }
         if(param1.name == param2)
         {
            return param1;
         }
         while(i < param1.numChildren)
         {
            child = param1.getChildAt(i) as MovieClip;
            i++;
            child = FrayStage.findNamed(child,param2);
            if(child)
            {
               return child;
            }
         }
         return null;
      }
   }
}
