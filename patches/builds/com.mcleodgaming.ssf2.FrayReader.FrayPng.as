package com.mcleodgaming.ssf2.FrayReader
{
   import flash.display.BitmapData;
   import flash.geom.Rectangle;
   import flash.utils.ByteArray;
   import flash.utils.CompressionAlgorithm;
   import flash.utils.Endian;
   
   public class FrayPng
   {
      
      public static function decode(param1:ByteArray) : BitmapData
      {
         var len:uint = 0;
         var kind:uint = 0;
         var width:int = 0;
         var height:int = 0;
         var bit:int = 0;
         var color:int = 0;
         var interlace:int = 0;
         var idat:ByteArray = null;
         var stride:int = 0;
         var pixels:ByteArray = null;
         var prev:ByteArray = null;
         var row:ByteArray = null;
         var y:int = 0;
         var x:int = 0;
         var i:int = 0;
         var filter:int = 0;
         var raw:int = 0;
         var left:int = 0;
         var up:int = 0;
         var ul:int = 0;
         var val:int = 0;
         var picture:BitmapData = null;
         if(!param1 || param1.length < 29)
         {
            return null;
         }
         param1.endian = Endian.BIG_ENDIAN;
         param1.position = 0;
         if(param1.readUnsignedInt() != 0x89504E47 || param1.readUnsignedInt() != 0x0D0A1A0A)
         {
            return null;
         }
         idat = new ByteArray();
         while(param1.bytesAvailable >= 12)
         {
            len = param1.readUnsignedInt();
            kind = param1.readUnsignedInt();
            if(kind == 0x49484452)
            {
               width = param1.readInt();
               height = param1.readInt();
               bit = param1.readUnsignedByte();
               color = param1.readUnsignedByte();
               param1.readUnsignedByte();
               param1.readUnsignedByte();
               interlace = param1.readUnsignedByte();
               param1.readUnsignedInt();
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
         if(bit != 8 || color != 6 || interlace != 0 || width < 1 || height < 1 || idat.length < 2)
         {
            return null;
         }
         idat = inflate(idat);
         if(!idat)
         {
            return null;
         }
         idat.position = 0;
         stride = width * 4;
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
               left = x >= 4 ? int(row[x - 4]) : 0;
               up = int(prev[x]);
               ul = x >= 4 ? int(prev[x - 4]) : 0;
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
                  val = raw + paeth(left,up,ul);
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
               i = x * 4;
               pixels.writeByte(row[i + 3]);
               pixels.writeByte(row[i]);
               pixels.writeByte(row[i + 1]);
               pixels.writeByte(row[i + 2]);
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
         if(param1.length > 6 && (param1[0] & 15) == 8)
         {
            raw = new ByteArray();
            raw.writeBytes(param1,2,param1.length - 6);
            if(tryInflate(raw))
            {
               return raw;
            }
         }
         wrapped = new ByteArray();
         wrapped.writeBytes(param1);
         if(tryInflate(wrapped))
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
