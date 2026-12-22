package com.mcleodgaming.ssf2.FrayReader
{
   import flash.utils.ByteArray;
   
   public class FrayEntity
   {
      
      public var images:Object;
      
      public var roaMeta:Object;
      
      private var m_anims:Object;
      
      private var m_layers:Object;
      
      private var m_frames:Object;
      
      private var m_symbols:Object;
      
      public function FrayEntity(param1:Object, param2:Object)
      {
         var anim:Object = null;
         var layer:Object = null;
         var frame:Object = null;
         var symbol:Object = null;
         super();
         this.images = param2;
         this.m_anims = {};
         this.m_layers = {};
         this.m_frames = {};
         this.m_symbols = {};
         for each(anim in param1.animations)
         {
            this.m_anims[anim.name] = anim;
         }
         for each(layer in param1.layers)
         {
            this.m_layers[layer.$id] = layer;
         }
         for each(frame in param1.keyframes)
         {
            this.m_frames[frame.$id] = frame;
         }
         for each(symbol in param1.symbols)
         {
            this.m_symbols[symbol.$id] = symbol;
         }
      }
      
      public static function fromPack(param1:Object) : FrayEntity
      {
         var name:String = null;
         var bytes:ByteArray = null;
         var text:String = null;
         var meta:Object = null;
         var guid:String = null;
         var png:String = null;
         var images:Object = {};
         var entityBytes:ByteArray = param1["entities/character.entity"] as ByteArray;
         if(!entityBytes)
         {
            return null;
         }
         for(name in param1)
         {
            if(name.length > 5 && name.substr(name.length - 5) == ".meta")
            {
               bytes = param1[name] as ByteArray;
               bytes.position = 0;
               text = bytes.readUTFBytes(bytes.length);
               try
               {
                  meta = JSON.parse(text);
               }
               catch(err:*)
               {
                  meta = null;
               }
               if(meta && meta.guid)
               {
                  guid = String(meta.guid);
                  png = name.substr(0,name.length - 5);
                  images[guid] = png;
               }
            }
         }
         entityBytes.position = 0;
         text = entityBytes.readUTFBytes(entityBytes.length);
         var ent:FrayEntity = new FrayEntity(JSON.parse(text),images);
         var metaBytes:ByteArray = param1["entities/roa_meta.json"] as ByteArray;
         if(metaBytes)
         {
            metaBytes.position = 0;
            try
            {
               ent.roaMeta = JSON.parse(metaBytes.readUTFBytes(metaBytes.length));
            }
            catch(metaErr:*)
            {
               ent.roaMeta = null;
            }
         }
         return ent;
      }
      
      public function has(param1:String) : Boolean
      {
         return Boolean(this.m_anims[param1]);
      }
      
      public function anchor() : Object
      {
         var anim:Object = this.m_anims["stand"];
         var id:String = null;
         var layer:Object = null;
         var frame:Object = null;
         var symbol:Object = null;
         if(anim)
         {
            for each(id in anim.layers)
            {
               layer = this.m_layers[id];
               if(!layer || layer.type != "IMAGE" || layer.hidden || !layer.keyframes || !layer.keyframes.length)
               {
                  continue;
               }
               frame = this.m_frames[layer.keyframes[0]];
               symbol = frame ? this.m_symbols[frame.symbol] : null;
               if(symbol)
               {
                  return {
                     "x":Number(symbol.x),
                     "y":Number(symbol.y)
                  };
               }
            }
         }
         return {"x":0,"y":0};
      }
      
      public function lengthOf(param1:String) : int
      {
         var anim:Object = this.m_anims[param1];
         var id:String = null;
         var layer:Object = null;
         var total:int = 0;
         var best:int = 1;
         var frame:Object = null;
         if(!anim)
         {
            return 1;
         }
         for each(id in anim.layers)
         {
            layer = this.m_layers[id];
            if(!layer || layer.type != "IMAGE" || layer.hidden)
            {
               continue;
            }
            total = 0;
            for each(id in layer.keyframes)
            {
               frame = this.m_frames[id];
               total += frame && frame.length ? int(frame.length) : 1;
            }
            if(total > best)
            {
               best = total;
            }
         }
         return best;
      }
      
      public function pictures(param1:String, param2:int) : Array
      {
         return this.collect(param1,param2,false);
      }
      
      public function boxesAt(param1:String, param2:int) : Array
      {
         var raw:Array = this.collect(param1,param2,true);
         var attack:int = 0;
         var hit:int = 0;
         var grab:int = 0;
         var box:Object = null;
         for each(box in raw)
         {
            if(box.name == "attackBox")
            {
               attack++;
               box.name = attack == 1 ? "attackBox" : "attackBox" + attack;
            }
            else if(box.name == "hitBox")
            {
               hit++;
               box.name = hit == 1 ? "hitBox" : "hitBox" + hit;
            }
            else if(box.name == "grabBox")
            {
               grab++;
               box.name = grab == 1 ? "grabBox" : "grabBox" + grab;
            }
         }
         return raw;
      }
      
      public function boxes(param1:String) : Array
      {
         var anim:Object = this.m_anims[param1];
         var out:Array = [];
         var seen:Object = {};
         var id:String = null;
         var layer:Object = null;
         var count:int = 0;
         var i:int = 0;
         var part:Array = null;
         var box:Object = null;
         if(!anim)
         {
            return out;
         }
         count = this.lengthOf(param1);
         i = 0;
         while(i < count)
         {
            part = this.collect(param1,i,true);
            for each(box in part)
            {
               if(!seen[box.name])
               {
                  seen[box.name] = true;
                  out.push(box);
               }
            }
            i++;
         }
         return out;
      }
      
      private function collect(param1:String, param2:int, param3:Boolean) : Array
      {
         var anim:Object = this.m_anims[param1];
         var out:Array = [];
         var id:String = null;
         var layer:Object = null;
         var frame:Object = null;
         var symbol:Object = null;
         var meta:Object = null;
         var kind:String = null;
         var path:String = null;
         if(!anim)
         {
            return out;
         }
         for each(id in anim.layers)
         {
            layer = this.m_layers[id];
            if(!layer || layer.hidden)
            {
               continue;
            }
            if(param3 && layer.type != "COLLISION_BOX")
            {
               continue;
            }
            if(!param3 && layer.type != "IMAGE")
            {
               continue;
            }
            frame = this.frameAt(layer,param2);
            if(!frame || !frame.symbol)
            {
               continue;
            }
            symbol = this.m_symbols[frame.symbol];
            if(!symbol)
            {
               continue;
            }
            if(param3)
            {
               meta = layer.pluginMetadata ? layer.pluginMetadata["com.fraymakers.FraymakersMetadata"] : null;
               kind = meta && meta.collisionBoxType ? String(meta.collisionBoxType) : "";
               if(kind == "HURT_BOX")
               {
                  kind = "hitBox";
               }
               else if(kind == "HIT_BOX")
               {
                  kind = "attackBox";
               }
               else if(kind == "GRAB_BOX")
               {
                  kind = "grabBox";
               }
               else
               {
                  continue;
               }
               out.push({
                  "name":kind,
                  "x":Number(symbol.x),
                  "y":Number(symbol.y),
                  "w":Number(symbol.scaleX),
                  "h":Number(symbol.scaleY)
               });
            }
            else if(symbol.imageAsset)
            {
               path = this.images[String(symbol.imageAsset)];
               if(path)
               {
                  out.push({
                     "path":path,
                     "x":Number(symbol.x),
                     "y":Number(symbol.y),
                     "pivotX":Number(symbol.pivotX),
                     "pivotY":Number(symbol.pivotY),
                     "scaleX":symbol.scaleX != null ? Number(symbol.scaleX) : 1,
                     "scaleY":symbol.scaleY != null ? Number(symbol.scaleY) : 1,
                     "rotation":symbol.rotation != null ? Number(symbol.rotation) : 0
                  });
               }
            }
         }
         return out;
      }
      
      private function frameAt(param1:Object, param2:int) : Object
      {
         var id:String = null;
         var frame:Object = null;
         var at:int = 0;
         var len:int = 0;
         var last:Object = null;
         for each(id in param1.keyframes)
         {
            frame = this.m_frames[id];
            len = frame && frame.length ? int(frame.length) : 1;
            if(param2 < at + len)
            {
               return frame;
            }
            at += len;
            last = frame;
         }
         return last;
      }
   }
}
