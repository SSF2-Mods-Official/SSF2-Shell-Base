package com.mcleodgaming.ssf2.FrayReader
{
   import flash.events.SampleDataEvent;
   import flash.media.Sound;
   import flash.utils.ByteArray;
   import flash.utils.Endian;
   
   public class FrayWav
   {
      
      private static var m_live:Array;
      
      private var m_src:ByteArray;
      
      private var m_end:int;
      
      private var m_channels:int;
      
      private var m_sound:Sound;
      
      public function FrayWav()
      {
         super();
      }
      
      public static function start(param1:ByteArray) : void
      {
         var player:FrayWav = null;
         if(!param1)
         {
            return;
         }
         player = new FrayWav();
         if(!player.load(param1))
         {
            return;
         }
         if(!m_live)
         {
            m_live = [];
         }
         m_live.push(player);
         if(m_live.length > 4)
         {
            m_live.shift();
         }
         player.m_sound.play();
      }
      
      private function load(param1:ByteArray) : Boolean
      {
         var id:String = null;
         var size:int = 0;
         var format:int = 0;
         var bits:int = 0;
         var rate:int = 0;
         var start:int = 0;
         this.m_src = new ByteArray();
         param1.position = 0;
         param1.readBytes(this.m_src);
         this.m_src.endian = Endian.LITTLE_ENDIAN;
         if(this.m_src.length < 44)
         {
            return false;
         }
         this.m_src.position = 0;
         if(this.m_src.readUTFBytes(4) != "RIFF")
         {
            return false;
         }
         this.m_src.position = 12;
         while(this.m_src.position + 8 <= this.m_src.length)
         {
            id = this.m_src.readUTFBytes(4);
            size = this.m_src.readUnsignedInt();
            if(id == "fmt ")
            {
               start = this.m_src.position;
               format = this.m_src.readUnsignedShort();
               this.m_channels = this.m_src.readUnsignedShort();
               rate = this.m_src.readUnsignedInt();
               if(size >= 16)
               {
                  this.m_src.position = start + 14;
                  bits = this.m_src.readUnsignedShort();
               }
               this.m_src.position = start + size;
            }
            else if(id == "data")
            {
               this.m_end = this.m_src.position + size;
               break;
            }
            else
            {
               this.m_src.position += size;
            }
         }
         if(format != 1 || bits != 16 || rate != 44100 || this.m_end <= this.m_src.position)
         {
            return false;
         }
         this.m_sound = new Sound();
         this.m_sound.addEventListener(SampleDataEvent.SAMPLE_DATA,this.onSamples);
         return true;
      }
      
      private function onSamples(param1:SampleDataEvent) : void
      {
         var i:int = 0;
         var left:Number = 0;
         var right:Number = 0;
         i = 0;
         while(i < 2048)
         {
            left = 0;
            right = 0;
            if(this.m_src.position + 2 <= this.m_end)
            {
               left = this.m_src.readShort() / 32768;
               if(this.m_channels > 1 && this.m_src.position + 2 <= this.m_end)
               {
                  right = this.m_src.readShort() / 32768;
               }
               else
               {
                  right = left;
               }
            }
            param1.data.writeFloat(left * 0.8);
            param1.data.writeFloat(right * 0.8);
            i++;
         }
      }
   }
}
