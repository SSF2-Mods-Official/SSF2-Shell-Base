package com.mcleodgaming.ssf2.FrayReader
{
   import com.mcleodgaming.ssf2.engine.HitBoxAnimation;
   import com.mcleodgaming.ssf2.engine.HitBoxManager;
   import com.mcleodgaming.ssf2.engine.HitBoxSprite;
   import com.mcleodgaming.ssf2.engine.InteractiveSprite;
   import com.mcleodgaming.ssf2.util.GameLog;
   import com.mcleodgaming.ssf2.util.Utils;
   import flash.display.Bitmap;
   import flash.display.BitmapData;
   import flash.display.MovieClip;
   import flash.display.PixelSnapping;
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.geom.Rectangle;
   import flash.utils.ByteArray;
   
   public class FrayBody
   {
      
      private var m_who:InteractiveSprite;
      
      private var m_entity:FrayEntity;
      
      private var m_art:Sprite;
      
      private var m_bits:Object;
      
      private var m_wait:Object;
      
      private var m_left:int;
      
      private var m_files:Object;
      
      private var m_slots:Object;
      
      private var m_label:String;
      
      private var m_tick:int;
      
      private var m_done:Boolean;
      
      private var m_cue:String;
      
      private var m_said:Boolean;
      
      public function FrayBody(param1:InteractiveSprite, param2:FrayEntity, param3:Object)
      {
         var mc:MovieClip = null;
         var stance:MovieClip = null;
         var path:String = null;
         var guid:String = null;
         var bytes:ByteArray = null;
         var picture:BitmapData = null;
         var decoded:int = 0;
         var rejected:int = 0;
         super();
         this.m_who = param1;
         this.m_entity = param2;
         this.m_bits = {};
         this.m_wait = {};
         this.m_files = param3;
         this.m_slots = {};
         this.m_left = 0;
         this.m_label = "";
         this.m_cue = "";
         this.m_tick = 0;
         mc = param1.MC;
         stance = mc.stance as MovieClip;
         if(!stance)
         {
            stance = new MovieClip();
            mc.stance = stance;
            mc.addChild(stance);
         }
         this.m_art = new Sprite();
         this.m_art.name = "frayArt";
         this.m_art.mouseEnabled = false;
         this.m_art.mouseChildren = false;
         this.m_art.scaleY = -1;
         stance.addChild(this.m_art);
         this.publishBoxes(param1.LinkageName);
         for(guid in param2.images)
         {
            path = String(param2.images[guid]);
            bytes = param3[path] as ByteArray;
            if(!bytes || this.m_bits[path])
            {
               continue;
            }
            bytes.position = 0;
            try
            {
               picture = FrayPng.decode(bytes);
            }
            catch(err:*)
            {
               picture = null;
               GameLog.write("[FrayReader] png fail " + path + " " + err);
            }
            if(picture)
            {
               this.m_bits[path] = picture;
               decoded++;
            }
            else
            {
               rejected++;
            }
         }
         GameLog.write("[FrayReader] png decoded=" + decoded + " rejected=" + rejected);
         mc.addEventListener(Event.ENTER_FRAME,this.onFrame);
      }
      
      private function publishBoxes(param1:String) : void
      {
         var manager:HitBoxManager = null;
         var engineName:String = null;
         var clipName:String = null;
         var clip:MovieClip = null;
         if(!param1)
         {
            return;
         }
         this.publishShot();
         manager = HitBoxManager.getOrCreate(param1);
         for each(engineName in this.engineNames())
         {
            clipName = param1 + "_" + engineName;
            if(manager.getHitBoxAnimation(clipName))
            {
               continue;
            }
            clip = this.slotClip();
            manager.addHitBoxAnimation(HitBoxAnimation.createHitBoxAnimation(clipName,clip,clip));
         }
         this.bindSlots(manager,param1);
      }
      
      private function publishShot() : void
      {
         var manager:HitBoxManager = null;
         var clip:MovieClip = null;
         var child:MovieClip = null;
         manager = HitBoxManager.getOrCreate("NeutralSpecialProjectile");
         if(manager.getHitBoxAnimation("NeutralSpecialProjectile_attack_idle"))
         {
            return;
         }
         clip = new MovieClip();
         child = new MovieClip();
         child.name = "attackBox";
         child.graphics.beginFill(16777215,0);
         child.graphics.drawRect(0,0,16,15);
         child.graphics.endFill();
         child.x = -8;
         child.y = -8;
         clip.addChild(child);
         manager.addHitBoxAnimation(HitBoxAnimation.createHitBoxAnimation("NeutralSpecialProjectile_attack_idle",clip,clip));
      }
      
      private function slotClip() : MovieClip
      {
         var clip:MovieClip = new MovieClip();
         var names:Array = ["hitBox","hitBox2","attackBox","attackBox2","attackBox3","grabBox"];
         var i:int = 0;
         var child:MovieClip = null;
         while(i < names.length)
         {
            child = new MovieClip();
            child.name = names[i];
            child.graphics.beginFill(16777215,0);
            child.graphics.drawRect(0,0,i == 0 ? 40 : 1,i == 0 ? 64 : 1);
            child.graphics.endFill();
            child.x = i == 0 ? -20 : 0;
            child.y = 0;
            clip.addChild(child);
            i++;
         }
         return clip;
      }
      
      private function engineNames() : Array
      {
         var names:Array = ["revival","hurt","fall","falling","stand","walk","run","jump","jump_midair","land","heavyland","entrance","helpless","skid","crash","roll","tech_roll","tech_ground","flying","stunned","dizzy","rollup","climbup","hang","dodgeroll","sidestep","airdodge","toss","toss_air","item_pickup","item","grab","crouch","defend","taunt","sleep","pitfall","star","special","win","lose","edgelean","getup_attack","ledge_attack","crouch_attack","a","a_forward","a_forward_tilt","a_forwardsmash","a_up","a_up_tilt","a_down","a_downsmash","a_air","a_air_forward","a_air_backward","a_air_up","a_air_down","b","b_air","b_forward","b_forward_air","b_up","b_up_air","b_down","b_down_air","throw_forward","throw_back","throw_up","throw_down"];
         var labels:Object = FrayAnims.labels();
         var engineName:String = null;
         var seen:Object = {};
         var out:Array = [];
         for each(engineName in names)
         {
            if(!seen[engineName])
            {
               seen[engineName] = true;
               out.push(engineName);
            }
         }
         for(engineName in labels)
         {
            if(!seen[engineName])
            {
               seen[engineName] = true;
               out.push(engineName);
            }
         }
         return out;
      }
      
      private function bindSlots(param1:HitBoxManager, param2:String) : void
      {
         var engineName:String = null;
         var anim:HitBoxAnimation = null;
         for each(engineName in this.engineNames())
         {
            anim = param1.getHitBoxAnimation(param2 + "_" + engineName);
            if(!anim)
            {
               continue;
            }
            this.m_slots[engineName] = {
               "attack":anim.getHitBoxes(1,HitBoxSprite.ATTACK),
               "hit":anim.getHitBoxes(1,HitBoxSprite.HIT),
               "grab":anim.getHitBoxes(1,HitBoxSprite.GRAB),
               "master":anim.getHitBoxes(1,HitBoxSprite.MASTER)
            };
         }
      }
      
      private function onFrame(param1:Event) : void
      {
         var k:String = null;
         var bd:BitmapData = null;
         if(!this.m_who.MC.parent && !this.m_who.MC.stage)
         {
            this.m_who.MC.removeEventListener(Event.ENTER_FRAME,this.onFrame);
            if(this.m_bits)
            {
               for(k in this.m_bits)
               {
                  bd = this.m_bits[k] as BitmapData;
                  if(bd)
                  {
                     try
                     {
                        bd.dispose();
                     }
                     catch(dispErr:*)
                     {
                     }
                  }
               }
            }
            this.m_bits = null;
            this.m_files = null;
            return;
         }
         if(this.m_left <= 0)
         {
            this.paint();
         }
      }
      
      private function paint() : void
      {
         var label:String = null;
         var frayName:String = null;
         var length:int = 0;
         var pictures:Array = null;
         var part:Object = null;
         var data:BitmapData = null;
         var bitmap:Bitmap = null;
         var once:Boolean = false;
         var index:int = 0;
         var sx:Number = 0;
         var sy:Number = 0;
         var holder:Sprite = null;
         var jab:Object = null;
         var jabSlot:int = -1;
         label = this.m_who.CurrentFrame;
         if(!label)
         {
            label = "stand";
         }
         if(label != this.m_label)
         {
            this.m_label = label;
            this.m_tick = 0;
            this.m_done = false;
            this.m_cue = "";
            if(label == "b" || label == "b_air")
            {
               if(!this.m_entity.roaMeta || !this.m_entity.roaMeta.projectiles)
               {
                  this.fireShot();
               }
            }
         }
         frayName = FrayAnims.resolve(label);
         if(!this.m_entity.has(frayName))
         {
            frayName = "stand";
         }
         if(label == "a")
         {
            jab = this.jabFrame(this.m_tick);
            frayName = String(jab.name);
            index = int(jab.index);
            jabSlot = int(jab.slot);
            length = int(jab.total);
            if(this.m_tick >= length && !this.m_done)
            {
               this.m_done = true;
               this.finishMove(label);
            }
         }
         else
         {
            length = this.m_entity.lengthOf(frayName);
            if(length < 1)
            {
               length = 1;
            }
            once = this.shouldFinish(label) || label == "jump" || label == "jump_midair" || label == "land" || label == "heavyland";
            index = this.m_tick;
            if(once)
            {
               if(index >= length)
               {
                  index = length - 1;
               }
            }
            else
            {
               index = index % length;
            }
            if(this.shouldFinish(label) && this.m_tick >= length && !this.m_done)
            {
               this.m_done = true;
               this.finishMove(label);
            }
         }
         this.m_tick++;
         this.cueSound(label,frayName);
         this.syncBoxes(label,frayName,index,jabSlot);
         pictures = this.m_entity.pictures(frayName,index);
         while(this.m_art.numChildren)
         {
            this.m_art.removeChildAt(0);
         }
         var crisp:Boolean = Utils.isCrispQuality();
         for each(part in pictures)
         {
            data = this.m_bits[part.path] as BitmapData;
            if(!data)
            {
               continue;
            }
            sx = part.scaleX;
            sy = part.scaleY;
            holder = new Sprite();
            holder.x = part.x;
            holder.y = part.y;
            holder.scaleX = sx;
            holder.scaleY = sy;
            holder.rotation = part.rotation;
            holder.mouseEnabled = false;
            holder.mouseChildren = false;
            bitmap = new Bitmap(data,crisp ? PixelSnapping.ALWAYS : PixelSnapping.AUTO,!crisp);
            bitmap.x = 0;
            bitmap.y = 0;
            holder.addChild(bitmap);
            this.m_art.addChild(holder);
         }
         this.applyRoaActions(label,this.m_tick - 1);
         if(!this.m_said)
         {
            this.m_said = true;
            GameLog.write("[FrayReader] paint " + frayName + " parts=" + pictures.length + " drawn=" + this.m_art.numChildren);
         }
      }
      
      private function jabFrame(param1:int) : Object
      {
         var names:Array = ["jab1","jab2","jab3"];
         var lens:Array = [];
         var total:int = 0;
         var i:int = 0;
         var n:int = 0;
         var remain:int = 0;
         i = 0;
         while(i < 3)
         {
            n = this.m_entity.lengthOf(names[i]);
            if(n < 1)
            {
               n = 1;
            }
            lens.push(n);
            total += n;
            i++;
         }
         remain = param1;
         i = 0;
         while(i < 3)
         {
            n = int(lens[i]);
            if(remain < n || i == 2)
            {
               if(remain >= n)
               {
                  remain = n - 1;
               }
               return {
                  "name":names[i],
                  "index":remain,
                  "slot":i,
                  "total":total
               };
            }
            remain -= n;
            i++;
         }
         return {
            "name":"jab3",
            "index":0,
            "slot":2,
            "total":total
         };
      }
      
      private function syncBoxes(param1:String, param2:String, param3:int, param4:int) : void
      {
         var slots:Object = this.m_slots[param1];
         var boxes:Array = null;
         var attacks:Array = [];
         var hits:Array = [];
         var grabs:Array = [];
         var box:Object = null;
         var i:int = 0;
         var live:String = null;
         var sprite:HitBoxSprite = null;
         if(!slots)
         {
            return;
         }
         boxes = this.m_entity.has(param2) ? this.m_entity.boxesAt(param2,param3) : [];
         for each(box in boxes)
         {
            if(String(box.name).indexOf("attackBox") == 0)
            {
               attacks.push(box);
            }
            else if(String(box.name).indexOf("hitBox") == 0)
            {
               hits.push(box);
            }
            else if(String(box.name).indexOf("grabBox") == 0)
            {
               grabs.push(box);
            }
         }
         if(slots.attack)
         {
            if(param4 >= 0)
            {
               live = param4 == 0 ? "attackBox" : "attackBox" + (param4 + 1);
            }
            i = 0;
            while(i < slots.attack.length && i < 3)
            {
               sprite = slots.attack[i];
               if(sprite)
               {
                  if(param4 >= 0)
                  {
                     this.placeBox(sprite,i < attacks.length ? attacks[i] : null,live);
                  }
                  else
                  {
                     this.placeBox(sprite,i < attacks.length ? attacks[i] : null,i == 0 ? "attackBox" : "attackBox" + (i + 1));
                  }
               }
               i++;
            }
         }
         if(slots.hit)
         {
            i = 0;
            while(i < slots.hit.length && i < 2)
            {
               sprite = slots.hit[i];
               if(sprite)
               {
                  if(i < hits.length)
                  {
                     this.placeBox(sprite,hits[i],i == 0 ? "hitBox" : "hitBox2");
                  }
                  else if(i == 0)
                  {
                     this.placeBox(sprite,{
                        "x":-20,
                        "y":-64,
                        "w":40,
                        "h":64
                     },"hitBox");
                  }
                  else
                  {
                     this.placeBox(sprite,null,"hitBox");
                  }
               }
               i++;
            }
         }
         if(slots.grab && slots.grab.length)
         {
            this.placeBox(slots.grab[0],grabs.length ? grabs[0] : null,"grabBox");
         }
         this.coverMaster(slots);
      }
      
      private function placeBox(param1:HitBoxSprite, param2:Object, param3:String) : void
      {
         var rect:Rectangle = param1.BoundingBox;
         var flip:Rectangle = param1.FlippedBoundingBox;
         var x:Number = 0;
         var y:Number = 0;
         var w:Number = 0;
         var h:Number = 0;
         if(param2 && param2.w >= 1 && param2.h >= 1)
         {
            x = param2.x;
            y = -(param2.y + param2.h);
            w = param2.w;
            h = param2.h;
            param1.Name = param3;
         }
         rect.x = x;
         rect.y = y;
         rect.width = w;
         rect.height = h;
         flip.x = -x - w;
         flip.y = y;
         flip.width = w;
         flip.height = h;
      }
      
      private function coverMaster(param1:Object) : void
      {
         var list:Array = null;
         var sprite:HitBoxSprite = null;
         var rect:Rectangle = null;
         var minX:Number = 0;
         var minY:Number = 0;
         var maxX:Number = 0;
         var maxY:Number = 0;
         var any:Boolean = false;
         var master:HitBoxSprite = null;
         if(!param1.master || !param1.master.length)
         {
            return;
         }
         list = [param1.attack ? param1.attack[0] : null,param1.attack ? param1.attack[1] : null,param1.attack ? param1.attack[2] : null,param1.hit ? param1.hit[0] : null,param1.hit ? param1.hit[1] : null,param1.grab ? param1.grab[0] : null];
         for each(sprite in list)
         {
            if(!sprite)
            {
               continue;
            }
            rect = sprite.BoundingBox;
            if(rect.width < 1 || rect.height < 1)
            {
               continue;
            }
            if(!any)
            {
               minX = rect.x;
               minY = rect.y;
               maxX = rect.x + rect.width;
               maxY = rect.y + rect.height;
               any = true;
            }
            else
            {
               if(rect.x < minX)
               {
                  minX = rect.x;
               }
               if(rect.y < minY)
               {
                  minY = rect.y;
               }
               if(rect.x + rect.width > maxX)
               {
                  maxX = rect.x + rect.width;
               }
               if(rect.y + rect.height > maxY)
               {
                  maxY = rect.y + rect.height;
               }
            }
         }
         master = param1.master[0];
         if(!master || !any)
         {
            return;
         }
         rect = master.BoundingBox;
         rect.x = minX;
         rect.y = minY;
         rect.width = maxX - minX;
         rect.height = maxY - minY;
         rect = master.FlippedBoundingBox;
         rect.x = -maxX;
         rect.y = minY;
         rect.width = maxX - minX;
         rect.height = maxY - minY;
      }
      
      private function cueSound(param1:String, param2:String) : void
      {
         var id:String = null;
         var key:String = param1 + ":" + param2;
         var bytes:ByteArray = null;
         if(key == this.m_cue)
         {
            return;
         }
         this.m_cue = key;
         id = this.soundId(param1,param2);
         if(!id)
         {
            return;
         }
         bytes = this.wav(id);
         if(!bytes)
         {
            return;
         }
         try
         {
            FrayWav.start(bytes);
         }
         catch(err:*)
         {
            GameLog.write("[FrayReader] wav " + id + " " + err);
         }
      }
      
      private function soundId(param1:String, param2:String) : String
      {
         var sndMap:Object = this.m_entity && this.m_entity.roaMeta ? this.m_entity.roaMeta.sounds : null;
         if(sndMap)
         {
            if(sndMap[param2])
            {
               return String(sndMap[param2]);
            }
            if(sndMap[param1])
            {
               return String(sndMap[param1]);
            }
         }
         if(param2 == "jab1")
         {
            return "lightattack1";
         }
         if(param2 == "jab2")
         {
            return "lightattack2";
         }
         if(param2 == "jab3")
         {
            return "lightattack3";
         }
         if(param2.indexOf("strong_") == 0)
         {
            return "heavyattack1";
         }
         if(param2 == "special_down" || param2 == "special_down_air")
         {
            return "downspecial";
         }
         if(param1 == "jump" || param1 == "jump_midair")
         {
            return "jump1";
         }
         if(param1 == "hurt" || param1.indexOf("hurt") == 0)
         {
            return "hurt1";
         }
         if(param1 == "a" || param1.indexOf("a_") == 0)
         {
            return "attack1";
         }
         if(param1 == "grab")
         {
            return "attack2";
         }
         if(param1 == "b" || param1.indexOf("b_") == 0)
         {
            return "attack5";
         }
         return "";
      }
      
      private function wav(param1:String) : ByteArray
      {
         var key:String = null;
         var bytes:ByteArray = null;
         if(!param1 || !this.m_files)
         {
            return null;
         }
         bytes = this.m_files["audio/" + param1 + ".wav"] as ByteArray;
         if(bytes)
         {
            return bytes;
         }
         for(key in this.m_files)
         {
            if(String(key).indexOf("audio/") == 0 && String(key).indexOf(param1) >= 0 && String(key).indexOf(".meta") < 0)
            {
               return this.m_files[key] as ByteArray;
            }
         }
         return null;
      }
      
      private function applyRoaActions(param1:String, param2:int) : void
      {
         var meta:Object = this.m_entity ? this.m_entity.roaMeta : null;
         var owner:Object = null;
         var api:Object = null;
         var imp:Object = null;
         var dir:Number = 1;
         var projList:Array = null;
         var proj:Object = null;
         if(!meta)
         {
            return;
         }
         owner = this.m_who;
         api = owner && owner.APIInstance ? owner.APIInstance.instance : null;
         if(!api)
         {
            return;
         }
         if(meta.impulses && meta.impulses[param1])
         {
            imp = meta.impulses[param1];
            if(int(imp.tick) == param2)
            {
               try
               {
                  dir = api.isFacingLeft() ? -1 : 1;
               }
               catch(dirErr:*)
               {
                  dir = 1;
               }
               try
               {
                  if(imp.vx != null)
                  {
                     api.setXSpeed(Number(imp.vx) * dir);
                  }
                  if(imp.vy != null)
                  {
                     api.setYSpeed(Number(imp.vy));
                  }
               }
               catch(spdErr:*)
               {
               }
            }
         }
         if(meta.projectiles)
         {
            projList = meta.projectiles as Array;
            for each(proj in projList)
            {
               if(proj && String(proj.label) == param1 && int(proj.fireTick) == param2)
               {
                  try
                  {
                     if("fireRoaProjectile" in api)
                     {
                        api.fireRoaProjectile(String(proj.slot));
                     }
                     else if(String(proj.slot) == "nspec")
                     {
                        api.fireNeutralSpecial();
                     }
                  }
                  catch(projErr:*)
                  {
                  }
               }
            }
         }
      }
      
      private function fireShot() : void
      {
         var owner:Object = this.m_who;
         try
         {
            if(owner.APIInstance && owner.APIInstance.instance)
            {
               owner.APIInstance.instance.fireNeutralSpecial();
            }
         }
         catch(err:*)
         {
         }
      }
      
      private function shouldFinish(param1:String) : Boolean
      {
         switch(param1)
         {
            case "a":
            case "a_forward":
            case "a_forward_tilt":
            case "a_forwardsmash":
            case "a_up":
            case "a_up_tilt":
            case "a_down":
            case "a_downsmash":
            case "a_air":
            case "a_air_forward":
            case "a_air_backward":
            case "a_air_up":
            case "a_air_down":
            case "b":
            case "b_air":
            case "b_forward":
            case "b_forward_air":
            case "b_up":
            case "b_up_air":
            case "b_down":
            case "b_down_air":
            case "throw_forward":
            case "throw_back":
            case "throw_up":
            case "throw_down":
            case "land":
            case "heavyland":
            case "skid":
            case "entrance":
            case "sidestep":
            case "dodgeroll":
            case "roll":
            case "tech_ground":
            case "tech_roll":
            case "grab":
            case "taunt":
            case "airdodge":
            case "crouch_attack":
            case "getup_attack":
            case "ledge_attack":
            case "crash":
               return true;
            default:
               return false;
         }
      }
      
      private function finishMove(param1:String) : void
      {
         var owner:Object = this.m_who;
         try
         {
            owner.endAttack();
         }
         catch(err:*)
         {
            GameLog.write("[FrayReader] end " + param1 + " " + err);
         }
      }
   }
}
