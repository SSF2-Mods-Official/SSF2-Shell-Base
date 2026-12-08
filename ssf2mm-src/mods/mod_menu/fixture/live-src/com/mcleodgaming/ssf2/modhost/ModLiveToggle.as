package com.mcleodgaming.ssf2.modhost
{
   public class ModLiveToggle
   {
      public static function reloadIds(id:String, enabled:Boolean) : Array
      {
         if(!id || !enabled)
         {
            return [];
         }
         return [id];
      }
   }
}
