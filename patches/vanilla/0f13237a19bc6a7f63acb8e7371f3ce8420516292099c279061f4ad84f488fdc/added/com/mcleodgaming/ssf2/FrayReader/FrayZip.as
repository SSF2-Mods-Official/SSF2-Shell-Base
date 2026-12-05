package com.mcleodgaming.ssf2.FrayReader
{
   import flash.utils.ByteArray;
   import flash.utils.CompressionAlgorithm;
   import flash.utils.Endian;
   
   public class FrayZip
   {
      
      public static function read(param1:ByteArray) : Object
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
   }
}
