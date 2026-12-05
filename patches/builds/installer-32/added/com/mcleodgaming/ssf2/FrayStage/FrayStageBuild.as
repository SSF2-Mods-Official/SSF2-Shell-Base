package com.mcleodgaming.ssf2.FrayStage
{
   import com.mcleodgaming.ssf2.FrayReader.FrayPng;
   import com.mcleodgaming.ssf2.controllers.GameController;
   import flash.display.Bitmap;
   import flash.display.BitmapData;
   import flash.display.MovieClip;
   import flash.display.Sprite;
   import flash.geom.Rectangle;
   import flash.utils.ByteArray;
   import flash.utils.CompressionAlgorithm;
   import flash.utils.Endian;
   
   public class FrayStageBuild
   {
      
      public static function apply(param1:MovieClip, param2:FrayStageEntity, param3:Object) : Array
      {
         var terrain:MovieClip = null;
         var background:MovieClip = null;
         var foreground:MovieClip = null;
         var parts:Array = null;
         var part:Object = null;
         var pastCharacters:Boolean = false;
         var solid:MovieClip = null;
         var ground:MovieClip = null;
         var clouds:Array = [];
         var bits:Object = {};
         if(!param1 || !param2 || param1.frayStageBuilt)
         {
            return clouds;
         }
         param1.frayStageBuilt = true;
         terrain = FrayStageBuild.clip(param1,"terrain");
         background = FrayStageBuild.clip(param1,"background");
         foreground = FrayStageBuild.clip(param1,"foreground");
         parts = param2.parts("stage",0);
         solid = new MovieClip();
         solid.type = "terrain";
         ground = new MovieClip();
         ground.graphics.beginFill(16777215,1);
         for each(part in parts)
         {
            if(part.kind == "container" && String(part.container).indexOf("CHARACTERS_CONTAINER") >= 0)
            {
               pastCharacters = true;
            }
            else if(part.kind == "image")
            {
               FrayStageBuild.paint(pastCharacters ? foreground : background,part,param3,bits,null,0);
            }
            else if(part.kind == "box" && (part.box == "DEATH_BOX" || part.box == "CAMERA_BOX"))
            {
               FrayStageBuild.bounds(terrain,part);
            }
            else if(part.kind == "line")
            {
               FrayStageBuild.line(terrain,ground,part);
            }
            else if(part.kind == "point")
            {
               FrayStageBuild.point(terrain,part);
            }
         }
         ground.graphics.endFill();
         ground.frayFill = true;
         solid.ground = ground;
         solid.addChild(ground);
         terrain.addChild(solid);
         FrayStageBuild.maskClip(param1,param2,param3,bits,"shadowMask");
         FrayStageBuild.maskClip(param1,param2,param3,bits,"shadowMaskFront");
         FrayStageBuild.movingPlatform(terrain,param2,param3,bits);
         if(background.parent == param1)
         {
            param1.setChildIndex(background,0);
         }
         if(terrain.parent == param1)
         {
            param1.setChildIndex(terrain,background.parent == param1 ? 1 : 0);
         }
         return clouds;
      }
      
      public static function dressCamera(param1:MovieClip, param2:FrayStageEntity, param3:Object) : Boolean
      {
         var cam:* = null;
         var bgs:* = null;
         var names:Array = null;
         var i:int = 0;
         var sprite:MovieClip = null;
         var bits:Object = {};
         if(!param1 || !param2 || !GameController.stageData || !GameController.stageData.CamRef)
         {
            return false;
         }
         cam = GameController.stageData.CamRef;
         bgs = cam.BGs;
         if(!bgs || bgs.length < 1)
         {
            return false;
         }
         names = ["parallax0","cloud_back","cloud_back_2"];
         while(i < names.length && i < bgs.length)
         {
            sprite = bgs[i].sprite as MovieClip;
            if(sprite && sprite.numChildren == 0)
            {
               FrayStageBuild.paintAnim(sprite,param2,param3,bits,names[i],null,0);
            }
            i++;
         }
         return true;
      }
      
      public static function hideFills(param1:MovieClip) : void
      {
         var i:int = 0;
         var child:MovieClip = null;
         if(!param1)
         {
            return;
         }
         if(param1.frayFill)
         {
            param1.visible = false;
         }
         while(i < param1.numChildren)
         {
            child = param1.getChildAt(i) as MovieClip;
            i++;
            if(child)
            {
               FrayStageBuild.hideFills(child);
            }
         }
      }
      
      private static function clip(param1:MovieClip, param2:String) : MovieClip
      {
         var child:MovieClip = param1[param2] as MovieClip;
         if(!child)
         {
            child = new MovieClip();
            child.name = param2;
            param1.addChild(child);
            param1[param2] = child;
         }
         return child;
      }
      
      private static function bounds(param1:MovieClip, param2:Object) : void
      {
         var box:MovieClip = new MovieClip();
         var name:String = param2.box == "DEATH_BOX" ? "deathBoundary" : "camBoundary";
         box.name = name;
         box.x = param2.x;
         box.y = param2.y;
         box.graphics.beginFill(0,0);
         box.graphics.drawRect(0,0,param2.w,param2.h);
         box.graphics.endFill();
         param1.addChild(box);
         param1[name] = box;
         if(name == "camBoundary")
         {
            box = new MovieClip();
            box.name = "smashBallBoundary";
            box.x = param2.x;
            box.y = param2.y;
            box.graphics.beginFill(0,0);
            box.graphics.drawRect(0,0,param2.w,param2.h);
            box.graphics.endFill();
            param1.addChild(box);
            param1.smashBallBoundary = box;
         }
      }
      
      private static function line(param1:MovieClip, param2:MovieClip, param3:Object) : void
      {
         var pts:Array = param3.points as Array;
         var x0:Number = 0;
         var y0:Number = 0;
         var x1:Number = 0;
         var y1:Number = 0;
         var structure:String = String(param3.structure);
         var soft:MovieClip = null;
         var ground:MovieClip = null;
         if(!pts || pts.length < 4)
         {
            return;
         }
         x0 = Number(pts[0]);
         y0 = Number(pts[1]);
         x1 = Number(pts[2]);
         y1 = Number(pts[3]);
         if(structure == "FLOOR" && param3.dropThrough)
         {
            soft = new MovieClip();
            soft.type = "platform";
            ground = new MovieClip();
            ground.graphics.beginFill(16777215,1);
            FrayStageBuild.strip(ground,x0,y0,x1,y1,structure);
            ground.graphics.endFill();
            ground.frayFill = true;
            soft.ground = ground;
            soft.addChild(ground);
            param1.addChild(soft);
            return;
         }
         if(structure == "FLOOR" || structure == "LEFT_WALL" || structure == "RIGHT_WALL" || structure == "CEILING")
         {
            FrayStageBuild.strip(param2,x0,y0,x1,y1,structure);
         }
         if(structure == "FLOOR" && param3.leftLedge)
         {
            FrayStageBuild.ledge(param1,"l_ledge",x0 + 4,y0);
         }
         if(structure == "FLOOR" && param3.rightLedge)
         {
            FrayStageBuild.ledge(param1,"r_ledge",x1 - 4,y1);
         }
      }
      
      private static function strip(param1:MovieClip, param2:Number, param3:Number, param4:Number, param5:Number, param6:String) : void
      {
         var left:Number = param2 < param4 ? param2 : param4;
         var top:Number = param3 < param5 ? param3 : param5;
         var wide:Number = param2 < param4 ? param4 - param2 : param2 - param4;
         var tall:Number = param3 < param5 ? param5 - param3 : param3 - param5;
         if(param6 == "FLOOR")
         {
            param1.graphics.drawRect(left,top,wide < 1 ? 16 : wide,16);
         }
         else if(param6 == "CEILING")
         {
            param1.graphics.drawRect(left,top - 12,wide < 1 ? 16 : wide,12);
         }
         else
         {
            param1.graphics.drawRect(left - 6,top,12,tall < 1 ? 16 : tall);
         }
      }
      
      private static function ledge(param1:MovieClip, param2:String, param3:Number, param4:Number) : void
      {
         var box:MovieClip = new MovieClip();
         box.type = param2;
         box.x = param3;
         box.y = param4 + 4;
         box.graphics.beginFill(16777215,1);
         box.graphics.drawRect(-6,-4,12,12);
         box.graphics.endFill();
         param1.addChild(box);
      }
      
      private static function point(param1:MovieClip, param2:Object) : void
      {
         var box:MovieClip = null;
         var rot:Number = Number(param2.rotation);
         var name:String = null;
         if(param2.point == "ENTRANCE_POINT")
         {
            name = "p" + (int(param2.index) + 1) + "_start";
         }
         else if(param2.point == "RESPAWN_POINT")
         {
            name = "p" + (int(param2.index) + 1) + "_spawn";
         }
         else
         {
            return;
         }
         while(rot < 0)
         {
            rot += 360;
         }
         rot %= 360;
         box = new MovieClip();
         box.type = name;
         box.name = name;
         box.x = param2.x;
         box.y = param2.y;
         box.scaleX = rot > 180 ? -1 : 1;
         param1.addChild(box);
      }
      
      private static function maskClip(param1:MovieClip, param2:FrayStageEntity, param3:Object, param4:Object, param5:String) : void
      {
         var mask:MovieClip = new MovieClip();
         mask.name = param5;
         mask.mouseEnabled = false;
         mask.mouseChildren = false;
         FrayStageBuild.paintAnim(mask,param2,param3,param4,param5,null,0);
         param1.addChild(mask);
         param1[param5] = mask;
      }
      
      private static function movingPlatform(param1:MovieClip, param2:FrayStageEntity, param3:Object, param4:Object) : void
      {
         var platform:MovieClip = null;
         var ground:MovieClip = null;
         var parts:Array = null;
         var part:Object = null;
         if(!param2.has("platformSprite"))
         {
            return;
         }
         platform = new MovieClip();
         platform.type = "platform";
         platform.name = "frayMovingPlatform";
         platform.noDropThrough = true;
         platform.x = -550;
         platform.y = 500;
         platform.movement1 = {
            "xSpeed":1,
            "moveTime":863,
            "waitTime":0,
            "noDropThrough":true
         };
         platform.movement2 = {
            "xSpeed":-1,
            "moveTime":863,
            "waitTime":0,
            "noDropThrough":true
         };
         if(param1.parent && param1.parent.loaderInfo && param1.parent.loaderInfo.applicationDomain.hasDefinition("SSF2Platform"))
         {
            platform.classAPI = param1.parent.loaderInfo.applicationDomain.getDefinition("SSF2Platform");
         }
         ground = new MovieClip();
         ground.graphics.beginFill(16777215,1);
         parts = param2.parts("platformSprite",0);
         for each(part in parts)
         {
            if(part.kind == "line")
            {
               FrayStageBuild.strip(ground,Number(part.points[0]),Number(part.points[1]),Number(part.points[2]),Number(part.points[3]),"FLOOR");
            }
            else if(part.kind == "image")
            {
               FrayStageBuild.paint(platform,part,param3,param4,null,0);
            }
         }
         ground.graphics.endFill();
         ground.frayFill = true;
         ground.noDropThrough = true;
         platform.ground = ground;
         platform.addChildAt(ground,0);
         param1.addChild(platform);
      }
      
      private static function paintAnim(param1:MovieClip, param2:FrayStageEntity, param3:Object, param4:Object, param5:String, param6:Array, param7:Number) : void
      {
         var parts:Array = param2.parts(param5,0);
         var part:Object = null;
         for each(part in parts)
         {
            if(part.kind == "image")
            {
               FrayStageBuild.paint(param1,part,param3,param4,param6,param7);
            }
         }
      }
      
      private static function paint(param1:MovieClip, param2:Object, param3:Object, param4:Object, param5:Array, param6:Number) : void
      {
         var bytes:ByteArray = null;
         var data:BitmapData = null;
         var holder:Sprite = null;
         var bitmap:Bitmap = null;
         if(param4[param2.path])
         {
            data = param4[param2.path] as BitmapData;
         }
         else
         {
            bytes = param3[param2.path] as ByteArray;
            if(!bytes)
            {
               return;
            }
            bytes.position = 0;
            try
            {
               data = FrayStageBuild.picture(bytes);
            }
            catch(err:*)
            {
               data = null;
            }
            if(!data)
            {
               return;
            }
            param4[param2.path] = data;
         }
         holder = new Sprite();
         holder.x = param2.x;
         holder.y = param2.y;
         holder.scaleX = param2.scaleX;
         holder.scaleY = param2.scaleY;
         holder.rotation = param2.rotation;
         holder.mouseEnabled = false;
         holder.mouseChildren = false;
         bitmap = new Bitmap(data);
         bitmap.x = 0;
         bitmap.y = 0;
         holder.addChild(bitmap);
         param1.addChild(holder);
         if(param5 && param6 > 0)
         {
            param5.push({
               "clip":holder,
               "base":holder.x,
               "at":0,
               "speed":param6,
               "wide":data.width > 1 ? data.width : 1542
            });
         }
      }
      
      private static function picture(param1:ByteArray) : BitmapData
      {
         if(!param1 || param1.length < 26 || param1[0] != 137)
         {
            return null;
         }
         if(param1[25] == 2)
         {
            return FrayStageBuild.rgbPicture(param1);
         }
         param1.position = 0;
         return FrayPng.decode(param1);
      }
      
      private static function rgbPicture(param1:ByteArray) : BitmapData
      {
         var width:int = 0;
         var height:int = 0;
         var len:uint = 0;
         var kind:uint = 0;
         var idat:ByteArray = null;
         var stride:int = 0;
         var pixels:ByteArray = null;
         var prev:ByteArray = null;
         var row:ByteArray = null;
         var y:int = 0;
         var x:int = 0;
         var filter:int = 0;
         var raw:int = 0;
         var left:int = 0;
         var up:int = 0;
         var ul:int = 0;
         var val:int = 0;
         var picture:BitmapData = null;
         param1.endian = Endian.BIG_ENDIAN;
         param1.position = 8;
         idat = new ByteArray();
         while(param1.bytesAvailable >= 12)
         {
            len = param1.readUnsignedInt();
            kind = param1.readUnsignedInt();
            if(kind == 0x49484452)
            {
               width = param1.readInt();
               height = param1.readInt();
               param1.position += len - 8 + 4;
            }
            else if(kind == 0x49444154)
            {
               param1.readBytes(idat,idat.length,len);
               param1.readUnsignedInt();
            }
            else if(kind == 0x49454E44)
            {
               break;
            }
            else
            {
               param1.position += len + 4;
            }
         }
         idat = FrayStageBuild.inflate(idat);
         if(!idat || width < 1 || height < 1)
         {
            return null;
         }
         idat.position = 0;
         stride = width * 3;
         pixels = new ByteArray();
         pixels.endian = Endian.BIG_ENDIAN;
         prev = new ByteArray();
         prev.length = stride;
         y = 0;
         while(y < height)
         {
            filter = idat.readUnsignedByte();
            row = new ByteArray();
            row.length = stride;
            x = 0;
            while(x < stride)
            {
               raw = idat.readUnsignedByte();
               left = x >= 3 ? int(row[x - 3]) : 0;
               up = int(prev[x]);
               ul = x >= 3 ? int(prev[x - 3]) : 0;
               if(filter == 1)
               {
                  val = raw + left;
               }
               else if(filter == 2)
               {
                  val = raw + up;
               }
               else if(filter == 3)
               {
                  val = raw + ((left + up) >> 1);
               }
               else if(filter == 4)
               {
                  val = raw + FrayStageBuild.paeth(left,up,ul);
               }
               else
               {
                  val = raw;
               }
               row[x] = val & 255;
               x++;
            }
            prev = row;
            x = 0;
            while(x < width)
            {
               pixels.writeByte(255);
               pixels.writeByte(row[x * 3]);
               pixels.writeByte(row[x * 3 + 1]);
               pixels.writeByte(row[x * 3 + 2]);
               x++;
            }
            y++;
         }
         pixels.position = 0;
         picture = new BitmapData(width,height,true,0);
         picture.setPixels(new Rectangle(0,0,width,height),pixels);
         return picture;
      }
      
      private static function inflate(param1:ByteArray) : ByteArray
      {
         var raw:ByteArray = null;
         var wrapped:ByteArray = null;
         if(!param1 || param1.length < 2)
         {
            return null;
         }
         if((param1[0] & 15) == 8)
         {
            raw = new ByteArray();
            raw.writeBytes(param1,2,param1.length - 6);
            if(FrayStageBuild.tryInflate(raw))
            {
               return raw;
            }
         }
         wrapped = new ByteArray();
         wrapped.writeBytes(param1);
         if(FrayStageBuild.tryInflate(wrapped))
         {
            return wrapped;
         }
         return null;
      }
      
      private static function tryInflate(param1:ByteArray) : Boolean
      {
         try
         {
            param1.position = 0;
            param1.uncompress(CompressionAlgorithm.DEFLATE);
            param1.position = 0;
            return param1.length > 0;
         }
         catch(err:*)
         {
         }
         return false;
      }
      
      private static function paeth(param1:int, param2:int, param3:int) : int
      {
         var guess:int = param1 + param2 - param3;
         var da:int = guess - param1;
         var db:int = guess - param2;
         var dc:int = guess - param3;
         if(da < 0)
         {
            da = -da;
         }
         if(db < 0)
         {
            db = -db;
         }
         if(dc < 0)
         {
            dc = -dc;
         }
         if(da <= db && da <= dc)
         {
            return param1;
         }
         if(db <= dc)
         {
            return param2;
         }
         return param3;
      }
   }
}
