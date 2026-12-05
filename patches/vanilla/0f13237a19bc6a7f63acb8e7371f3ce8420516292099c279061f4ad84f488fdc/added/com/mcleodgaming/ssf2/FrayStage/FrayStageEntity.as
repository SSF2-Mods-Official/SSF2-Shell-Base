package com.mcleodgaming.ssf2.FrayStage
{
   import flash.utils.ByteArray;
   import flash.utils.CompressionAlgorithm;
   import flash.utils.Endian;
   
   public class FrayStageEntity
   {
      
      public var images:Object;
      
      private var m_anims:Object;
      
      private var m_layers:Object;
      
      private var m_frames:Object;
      
      private var m_symbols:Object;
      
      public function FrayStageEntity(param1:Object, param2:Object)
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
      
      public static function readZip(param1:ByteArray) : Object
      {
         var out:Object = null;
         var sig:uint = 0;
         var method:uint = 0;
         var comp:uint = 0;
         var nameLen:uint = 0;
         var extraLen:uint = 0;
         var name:String = null;
         var data:ByteArray = null;
         out = {};
         if(!param1)
         {
            return out;
         }
         param1.endian = Endian.LITTLE_ENDIAN;
         param1.position = 0;
         while(param1.bytesAvailable >= 30)
         {
            sig = param1.readUnsignedInt();
            if(sig != 0x04034b50)
            {
               break;
            }
            param1.readUnsignedShort();
            param1.readUnsignedShort();
            method = param1.readUnsignedShort();
            param1.readUnsignedShort();
            param1.readUnsignedShort();
            param1.readUnsignedInt();
            comp = param1.readUnsignedInt();
            param1.readUnsignedInt();
            nameLen = param1.readUnsignedShort();
            extraLen = param1.readUnsignedShort();
            name = param1.readUTFBytes(nameLen);
            param1.position += extraLen;
            data = new ByteArray();
            if(comp > 0)
            {
               param1.readBytes(data,0,comp);
            }
            if(method == 8)
            {
               data.uncompress(CompressionAlgorithm.DEFLATE);
            }
            if(name && name.charAt(name.length - 1) != "/")
            {
               out[name] = data;
            }
         }
         return out;
      }
      
      public static function fromPack(param1:Object) : FrayStageEntity
      {
         var name:String = null;
         var bytes:ByteArray = null;
         var text:String = null;
         var meta:Object = null;
         var parsed:Object = null;
         var stageText:String = null;
         var images:Object = {};
         var guid:String = null;
         var png:String = null;
         if(!param1)
         {
            return null;
         }
         for(name in param1)
         {
            if(name.length > 5 && name.substr(name.length - 5) == ".meta")
            {
               bytes = param1[name] as ByteArray;
               if(!bytes)
               {
                  continue;
               }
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
         for(name in param1)
         {
            if(name.length < 8 || name.substr(name.length - 7) != ".entity")
            {
               continue;
            }
            if(name.indexOf("menu.entity") >= 0)
            {
               continue;
            }
            bytes = param1[name] as ByteArray;
            if(!bytes)
            {
               continue;
            }
            bytes.position = 0;
            text = bytes.readUTFBytes(bytes.length);
            try
            {
               parsed = JSON.parse(text);
            }
            catch(err:*)
            {
               parsed = null;
            }
            meta = parsed ? FrayStageEntity.layerMeta(parsed) : null;
            if(meta && meta.objectType == "STAGE")
            {
               stageText = text;
               break;
            }
         }
         if(!stageText)
         {
            return null;
         }
         return new FrayStageEntity(JSON.parse(stageText),images);
      }
      
      public function has(param1:String) : Boolean
      {
         return Boolean(this.m_anims[param1]);
      }
      
      public function parts(param1:String, param2:int) : Array
      {
         var anim:Object = this.m_anims[param1];
         var out:Array = [];
         var id:String = null;
         var layer:Object = null;
         var frame:Object = null;
         var symbol:Object = null;
         var meta:Object = null;
         var symbolMeta:Object = null;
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
            meta = FrayStageEntity.layerMeta(layer);
            if(layer.type == "CONTAINER")
            {
               out.push({
                  "kind":"container",
                  "container":meta.containerType ? String(meta.containerType) : ""
               });
               continue;
            }
            frame = this.frameAt(layer,param2);
            symbol = frame && frame.symbol ? this.m_symbols[frame.symbol] : null;
            if(!symbol && layer.type != "LABEL")
            {
               continue;
            }
            symbolMeta = symbol ? FrayStageEntity.layerMeta(symbol) : {};
            if(layer.type == "IMAGE" && symbol && symbol.imageAsset)
            {
               path = this.images[String(symbol.imageAsset)];
               if(path)
               {
                  out.push({
                     "kind":"image",
                     "path":path,
                     "x":Number(symbol.x),
                     "y":Number(symbol.y),
                     "scaleX":symbol.scaleX != null ? Number(symbol.scaleX) : 1,
                     "scaleY":symbol.scaleY != null ? Number(symbol.scaleY) : 1,
                     "rotation":symbol.rotation != null ? Number(symbol.rotation) : 0
                  });
               }
            }
            else if(layer.type == "COLLISION_BOX")
            {
               out.push({
                  "kind":"box",
                  "box":meta.collisionBoxType ? String(meta.collisionBoxType) : "",
                  "x":Number(symbol.x),
                  "y":Number(symbol.y),
                  "w":Number(symbol.scaleX),
                  "h":Number(symbol.scaleY)
               });
            }
            else if(layer.type == "LINE_SEGMENT" && symbol.points)
            {
               out.push({
                  "kind":"line",
                  "structure":symbolMeta.structureType ? String(symbolMeta.structureType) : "",
                  "dropThrough":symbolMeta.dropThrough == true,
                  "leftLedge":symbolMeta.leftLedge == true,
                  "rightLedge":symbolMeta.rightLedge == true,
                  "points":symbol.points
               });
            }
            else if(layer.type == "POINT")
            {
               out.push({
                  "kind":"point",
                  "point":meta.pointType ? String(meta.pointType) : "",
                  "index":meta.index != null ? int(meta.index) : 0,
                  "x":Number(symbol.x),
                  "y":Number(symbol.y),
                  "rotation":symbol.rotation != null ? Number(symbol.rotation) : 0
               });
            }
         }
         return out;
      }
      
      public static function layerMeta(param1:Object) : Object
      {
         var plugin:Object = param1 && param1.pluginMetadata ? param1.pluginMetadata : null;
         var meta:Object = plugin ? plugin["com.fraymakers.FraymakersMetadata"] : null;
         return meta ? meta : {};
      }
      
      private function frameAt(param1:Object, param2:int) : Object
      {
         var id:String = null;
         var frame:Object = null;
         var at:int = 0;
         var len:int = 0;
         var last:Object = null;
         if(!param1.keyframes)
         {
            return null;
         }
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
