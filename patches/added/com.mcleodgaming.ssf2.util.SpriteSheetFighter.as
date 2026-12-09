package com.mcleodgaming.ssf2.util
{
   import com.mcleodgaming.ssf2.*;
   import com.mcleodgaming.ssf2.engine.*;
   import com.mcleodgaming.ssf2.enums.*;
   import flash.display.Bitmap;
   import flash.display.BitmapData;
   import flash.display.Loader;
   import flash.display.MovieClip;
   import flash.events.Event;
   import flash.events.KeyboardEvent;
   import flash.filesystem.File;
   import flash.filesystem.FileMode;
   import flash.filesystem.FileStream;
   import flash.geom.Point;
   import flash.geom.Rectangle;
   import flash.system.LoaderContext;
   import flash.text.TextField;
   import flash.text.TextFormat;
   import flash.ui.Keyboard;
   import flash.utils.ByteArray;
   import flash.utils.getTimer;
   
   /**
    * Runtime player for offline-exported fighter sprite sheets (expansions/cache/sprites/<id>/).
    * Zero baking during match; falls back cleanly to live stance on nested-animated frames.
    */
   public class SpriteSheetFighter
   {
      private static var s_sets:Object = {};
      private static var s_loading:Object = {};
      private static var s_active:Array = [];
      private static var s_stageData:* = null;
      private static var s_attached:Boolean = false;
      private static var s_listening:Boolean = false;
      private static var s_enabled:Boolean = true;
      private static var s_hud:TextField = null;
      private static var s_lastTickMs:int = 0;
      private static var s_emaFrameMs:Number = 0;
      private static var s_fpsFrames:int = 0;
      private static var s_fpsWindowStart:int = 0;
      private static var s_currentFps:int = 0;
      
      public function SpriteSheetFighter()
      {
         super();
      }
      
      public static function onMatchStart(stageData:*) : void
      {
         onMatchEnd();
         if(!stageData)
         {
            return;
         }
         s_stageData = stageData;
         s_attached = false;
         if(!s_listening && Boolean(Main.Root))
         {
            Main.Root.addEventListener(Event.ENTER_FRAME,onMatchFrame,false,-10,true);
            if(Main.Root.stage)
            {
               Main.Root.stage.addEventListener(KeyboardEvent.KEY_DOWN,onKeyDown,false,0,true);
               ensureHud();
            }
            s_lastTickMs = getTimer();
            s_fpsWindowStart = s_lastTickMs;
            s_fpsFrames = 0;
            s_emaFrameMs = 0;
            s_currentFps = 0;
            s_listening = true;
         }
      }
      
      public static function onMatchEnd() : void
      {
         var i:int = 0;
         var item:Object = null;
         var bmp:Bitmap = null;
         var st:MovieClip = null;
         if(s_listening && Boolean(Main.Root))
         {
            try
            {
               Main.Root.removeEventListener(Event.ENTER_FRAME,onMatchFrame);
               if(Main.Root.stage)
               {
                  Main.Root.stage.removeEventListener(KeyboardEvent.KEY_DOWN,onKeyDown);
               }
            }
            catch(rmErr:*)
            {
            }
         }
         if(s_hud && s_hud.parent)
         {
            try
            {
               s_hud.parent.removeChild(s_hud);
            }
            catch(hudErr:*)
            {
            }
         }
         for(i = 0; i < s_active.length; i++)
         {
            item = s_active[i];
            if(!item)
            {
               continue;
            }
            bmp = item.bmp as Bitmap;
            if(Boolean(bmp) && Boolean(bmp.parent))
            {
               try
               {
                  bmp.parent.removeChild(bmp);
               }
               catch(pErr:*)
               {
               }
            }
            if(Boolean(item.weHid) && Boolean(item.c) && Boolean(item.c.MC))
            {
               st = item.c.MC["stance"] as MovieClip;
               if(st)
               {
                  st.visible = true;
               }
            }
         }
         s_active.length = 0;
         s_listening = false;
         s_stageData = null;
         s_attached = false;
      }
      
      private static function tryAttachCharacters() : void
      {
         var chars:* = null;
         var i:int = 0;
         var c:Character = null;
         var id:String = null;
         if(!s_stageData)
         {
            return;
         }
         try
         {
            chars = s_stageData.Characters;
            if(!chars || chars.length == 0)
            {
               return;
            }
            c = chars[0] as Character;
            if(!c || !c.MC)
            {
               return;
            }
            s_attached = true;
            for(i = 0; i < chars.length; i++)
            {
               c = chars[i] as Character;
               if(!c || !c.MC || !c.CharacterStats || Boolean(c.CharacterStats.V9B))
               {
                  continue;
               }
               id = c.CharacterStats.LinkageID;
               if(!id)
               {
                  continue;
               }
               if(s_sets[id])
               {
                  bindCharacter(c,s_sets[id]);
               }
               else
               {
                  loadSpriteSet(id,c);
               }
            }
            if(s_active.length == 0 && !anyLoading() && s_hud && s_hud.parent)
            {
               s_hud.parent.removeChild(s_hud);
            }
         }
         catch(err:*)
         {
            s_attached = true;
         }
      }
      
      private static function anyLoading() : Boolean
      {
         var k:String = null;
         for(k in s_loading)
         {
            if(s_loading[k])
            {
               return true;
            }
         }
         return false;
      }
      
      private static function hasPaletteSwap(c:Character, stageData:*) : Boolean
      {
         try
         {
            var teamColor:String = null;
            if(Boolean(stageData.GameRef) && !ModeFeatures.hasFeature(ModeFeatures.IGNORE_TEAM_COSTUME,stageData.GameRef.GameMode))
            {
               teamColor = Utils.getColorString(c.TeamID);
            }
            var cd:Object = ResourceManager.getCostume(c.CostumeName,teamColor,c.CostumeID);
            if(!cd || !cd.paletteSwap)
            {
               return false;
            }
            var k:String = null;
            for(k in cd.paletteSwap)
            {
               return true;
            }
            return false;
         }
         catch(err:*)
         {
         }
         return false;
      }
      
      private static function bindCharacter(c:Character, setObj:Object) : void
      {
         var bmp:Bitmap = new Bitmap(null,"auto",true);
         bmp.visible = false;
         c.MC.addChild(bmp);
         s_active.push({
            "c":c,
            "bmp":bmp,
            "set":setObj,
            "weHid":false
         });
         ensureHud();
      }
      
      private static function loadSpriteSet(charId:String, c:Character) : void
      {
         var dir:File = File.applicationDirectory.resolvePath("expansions/cache/sprites/" + charId);
         var mf:File = dir.resolvePath("manifest.json");
         if(!mf.exists)
         {
            return;
         }
         if(s_loading[charId])
         {
            s_loading[charId].waiters.push(c);
            return;
         }
         try
         {
            var t0:int = getTimer();
            var mfs:FileStream = new FileStream();
            mfs.open(mf,FileMode.READ);
            var meta:Object = JSON.parse(mfs.readUTFBytes(mfs.bytesAvailable));
            mfs.close();
            if(!meta || !meta.sheets || !meta.frames)
            {
               return;
            }
            var sheetNames:Array = meta.sheets as Array;
            var sheets:Array = new Array(sheetNames.length);
            var state:Object = {
               "remaining":sheetNames.length,
               "waiters":[c],
               "meta":meta,
               "sheets":sheets,
               "t0":t0
            };
            s_loading[charId] = state;
            for(var idx:int = 0; idx < sheetNames.length; idx++)
            {
               loadOneSheet(charId,dir,String(sheetNames[idx]),idx,state);
            }
         }
         catch(err:*)
         {
            delete s_loading[charId];
         }
      }
      
      private static function loadOneSheet(charId:String, dir:File, fileName:String, sheetIdx:int, state:Object) : void
      {
         var pf:File = dir.resolvePath(fileName);
         if(!pf.exists)
         {
            finishSheetLoad(charId,state);
            return;
         }
         var fs:FileStream = new FileStream();
         var bytes:ByteArray = new ByteArray();
         fs.open(pf,FileMode.READ);
         fs.readBytes(bytes,0,fs.bytesAvailable);
         fs.close();
         var ldr:Loader = new Loader();
         ldr.contentLoaderInfo.addEventListener(Event.COMPLETE,function(ev:Event):void
         {
            try
            {
               if(ldr.content is Bitmap)
               {
                  state.sheets[sheetIdx] = (ldr.content as Bitmap).bitmapData;
               }
            }
            catch(bErr:*)
            {
            }
            finishSheetLoad(charId,state);
         });
         var ctx:LoaderContext = new LoaderContext();
         ctx.checkPolicyFile = false;
         ldr.loadBytes(bytes,ctx);
      }
      
      private static function finishSheetLoad(charId:String, state:Object) : void
      {
         state.remaining--;
         if(state.remaining > 0)
         {
            return;
         }
         delete s_loading[charId];
         var meta:Object = state.meta;
         var sheets:Array = state.sheets as Array;
         var scale:Number = Number(meta.scale) > 0 ? Number(meta.scale) : 1.0;
         var framesOut:Object = {};
         var uniqCache:Object = {};
         var frameMap:Object = meta.frames;
         var k:String = null;
         var rec:Object = null;
         var ukey:String = null;
         var bd:BitmapData = null;
         var sheet:BitmapData = null;
         var n:int = 0;
         for(k in frameMap)
         {
            rec = frameMap[k];
            if(!rec || !(rec.w > 0) || !(rec.h > 0))
            {
               continue;
            }
            sheet = sheets[int(rec.s)] as BitmapData;
            if(!sheet)
            {
               continue;
            }
            ukey = rec.s + ":" + rec.x + ":" + rec.y + ":" + rec.w + ":" + rec.h;
            bd = uniqCache[ukey] as BitmapData;
            if(!bd)
            {
               bd = new BitmapData(int(rec.w),int(rec.h),true,0);
               bd.copyPixels(sheet,new Rectangle(int(rec.x),int(rec.y),int(rec.w),int(rec.h)),new Point(0,0));
               uniqCache[ukey] = bd;
               n++;
            }
            framesOut[k] = {
               "bd":bd,
               "ox":Number(rec.ox),
               "oy":Number(rec.oy)
            };
         }
         for(var si:int = 0; si < sheets.length; si++)
         {
            if(sheets[si] is BitmapData)
            {
               try
               {
                  (sheets[si] as BitmapData).dispose();
               }
               catch(dErr:*)
               {
               }
            }
         }
         var setObj:Object = {
            "frames":framesOut,
            "invScale":1.0 / scale
         };
         s_sets[charId] = setObj;
         GameLog.write("[SpriteSheetFighter] loaded id=" + charId + " uniq=" + n + " ms=" + (getTimer() - int(state.t0)));
         var waiters:Array = state.waiters as Array;
         for(var wi:int = 0; wi < (waiters ? waiters.length : 0); wi++)
         {
            var wc:Character = waiters[wi] as Character;
            if(wc && wc.MC && s_listening)
            {
               try
               {
                  bindCharacter(wc,setObj);
               }
               catch(bindErr:*)
               {
                  GameLog.write("[SpriteSheetFighter] bindErr wi=" + wi + " err=" + bindErr);
               }
            }
         }
         GameLog.write("[SpriteSheetFighter] active=" + s_active.length + " hud=" + (s_hud && s_hud.stage ? 1 : 0));
      }
      
      private static function ensureHud() : void
      {
         if(!Main.Root || !Main.Root.stage)
         {
            return;
         }
         if(!s_hud)
         {
            s_hud = new TextField();
            s_hud.defaultTextFormat = new TextFormat("_typewriter",12,0xFFFFFF,true);
            s_hud.background = true;
            s_hud.backgroundColor = 0x111111;
            s_hud.border = true;
            s_hud.borderColor = 0x44FF88;
            s_hud.autoSize = "left";
            s_hud.mouseEnabled = false;
            s_hud.x = 8;
            s_hud.y = 8;
         }
         if(!s_hud.parent && s_active.length > 0)
         {
            Main.Root.stage.addChild(s_hud);
         }
      }
      
      private static function onKeyDown(e:KeyboardEvent) : void
      {
         if(e && e.keyCode == Keyboard.F8 && s_active.length > 0)
         {
            s_enabled = !s_enabled;
            GameLog.write("[SpriteSheetFighter] toggle enabled=" + (s_enabled ? 1 : 0));
         }
      }
      
      private static function onMatchFrame(e:Event) : void
      {
         if(!s_attached)
         {
            tryAttachCharacters();
         }
         var now:int = getTimer();
         if(s_lastTickMs > 0)
         {
            var dt:int = now - s_lastTickMs;
            s_emaFrameMs = s_emaFrameMs <= 0 ? dt : s_emaFrameMs * 0.85 + dt * 0.15;
         }
         s_lastTickMs = now;
         s_fpsFrames++;
         if((now - s_fpsWindowStart) >= 500)
         {
            s_currentFps = Math.round(s_fpsFrames * 1000 / (now - s_fpsWindowStart));
            s_fpsFrames = 0;
            s_fpsWindowStart = now;
         }
         if(s_hud && s_hud.stage)
         {
            s_hud.text = "SpriteSheet[F8]: " + (s_enabled ? "ON " : "OFF") + " | " + s_currentFps + " FPS | " + s_emaFrameMs.toFixed(1) + " ms/f";
            s_hud.borderColor = s_enabled ? 0x44FF88 : 0xFF5544;
         }
         var i:int = 0;
         var item:Object = null;
         var c:Character = null;
         var mc:MovieClip = null;
         var st:MovieClip = null;
         var bmp:Bitmap = null;
         var entry:Object = null;
         var invS:Number = 1.0;
         for(i = 0; i < s_active.length; i++)
         {
            item = s_active[i];
            if(!item)
            {
               continue;
            }
            c = item.c as Character;
            bmp = item.bmp as Bitmap;
            if(!c || !c.MC || !bmp)
            {
               continue;
            }
            mc = c.MC;
            st = mc["stance"] as MovieClip;
            if(!st)
            {
               bmp.visible = false;
               continue;
            }
            if(!st.visible && !item.weHid)
            {
               bmp.visible = false;
               continue;
            }
            if(!s_enabled || st.filters.length > 0)
            {
               bmp.visible = false;
               if(item.weHid)
               {
                  st.visible = true;
                  item.weHid = false;
               }
               continue;
            }
            entry = item.set.frames[mc.currentFrame + ":" + st.currentFrame];
            if(entry)
            {
               st.visible = false;
               item.weHid = true;
               invS = Number(item.set.invScale);
               bmp.bitmapData = entry.bd as BitmapData;
               bmp.scaleX = st.scaleX * invS;
               bmp.scaleY = st.scaleY * invS;
               bmp.rotation = st.rotation;
               bmp.x = st.x + Number(entry.ox) * st.scaleX;
               bmp.y = st.y + Number(entry.oy) * st.scaleY;
               bmp.visible = true;
            }
            else
            {
               bmp.visible = false;
               if(item.weHid)
               {
                  st.visible = true;
                  item.weHid = false;
               }
            }
         }
      }
   }
}
