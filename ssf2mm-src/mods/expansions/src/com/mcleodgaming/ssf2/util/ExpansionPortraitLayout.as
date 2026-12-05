package com.mcleodgaming.ssf2.util
{
   import flash.display.DisplayObject;
   import flash.filesystem.File;
   import flash.filesystem.FileMode;
   import flash.filesystem.FileStream;

   /**
    * Pack info.json portraits.{classicMap|allstar|results|select|bounds}.
    * Live modes and Classic Clear Preview share this.
    */
   public class ExpansionPortraitLayout
   {
      public static const VIEW_MAP:String = "classicMap";
      public static const VIEW_ALLSTAR:String = "allstar";
      public static const VIEW_RESULTS:String = "results";
      public static const VIEW_SELECT:String = "select";
      /** Default Classic map PA when portraits.classicMap is missing. */
      public static const DEFAULT_MAP_X:Number = 0;
      public static const DEFAULT_MAP_Y:Number = -138;
      public static const DEFAULT_MAP_SCALE:Number = 1;
      /** Default Classic/All-Star results trophy PA when portraits.results is missing. */
      public static const DEFAULT_RESULTS_X:Number = 0;
      public static const DEFAULT_RESULTS_Y:Number = -83;
      public static const DEFAULT_RESULTS_SCALE:Number = 1.75;

      public static function viewForSlot(slot:String) : String
      {
         if(!slot)
         {
            return null;
         }
         if(slot == "classic" || slot == "cssp")
         {
            return VIEW_MAP;
         }
         if(slot == "allstar")
         {
            return VIEW_ALLSTAR;
         }
         if(slot == "congrats" || slot == "classic_trophy" || slot == "allstar_congrats")
         {
            return VIEW_RESULTS;
         }
         if(slot == "select" || slot == "event")
         {
            return VIEW_SELECT;
         }
         return null;
      }

      public static function viewForSuffix(suffix:String) : String
      {
         if(!suffix)
         {
            return null;
         }
         if(suffix == "_classic" || suffix == "_cssp")
         {
            return VIEW_MAP;
         }
         if(suffix == "_allstar")
         {
            return VIEW_ALLSTAR;
         }
         if(suffix == "_classic_trophy" || suffix == "_congrats" || suffix == "_allstar_congrats")
         {
            return VIEW_RESULTS;
         }
         return null;
      }

      /** Read portraits object from pack info.json (may be empty). */
      public static function readPortraits(packId:String) : Object
      {
         var info:Object = readInfo(packId);
         if(info && info.portraits is Object)
         {
            return info.portraits as Object;
         }
         return {};
      }

      public static function readView(packId:String, view:String) : Object
      {
         var portraits:Object = readPortraits(packId);
         var row:Object;
         var mapDefault:Boolean = view == VIEW_MAP;
         var resultsDefault:Boolean = view == VIEW_RESULTS;
         if(!view || !portraits)
         {
            if(mapDefault)
            {
               return {x:DEFAULT_MAP_X, y:DEFAULT_MAP_Y, scale:DEFAULT_MAP_SCALE};
            }
            if(resultsDefault)
            {
               return {x:DEFAULT_RESULTS_X, y:DEFAULT_RESULTS_Y, scale:DEFAULT_RESULTS_SCALE};
            }
            return {x:0, y:0, scale:1};
         }
         row = portraits[view] as Object;
         if(!row)
         {
            if(mapDefault)
            {
               return {x:DEFAULT_MAP_X, y:DEFAULT_MAP_Y, scale:DEFAULT_MAP_SCALE};
            }
            if(resultsDefault)
            {
               return {x:DEFAULT_RESULTS_X, y:DEFAULT_RESULTS_Y, scale:DEFAULT_RESULTS_SCALE};
            }
            return {x:0, y:0, scale:1};
         }
         return {
            x: Number(row.x != null ? row.x : (mapDefault ? DEFAULT_MAP_X : (resultsDefault ? DEFAULT_RESULTS_X : 0))),
            y: Number(row.y != null ? row.y : (mapDefault ? DEFAULT_MAP_Y : (resultsDefault ? DEFAULT_RESULTS_Y : 0))),
            scale: Number(row.scale != null && row.scale > 0 ? row.scale : (resultsDefault ? DEFAULT_RESULTS_SCALE : DEFAULT_MAP_SCALE))
         };
      }

      public static function readBounds(packId:String) : Object
      {
         var portraits:Object = readPortraits(packId);
         var b:Object;
         if(!portraits)
         {
            return null;
         }
         b = portraits.bounds as Object;
         if(!b)
         {
            return null;
         }
         return {
            x: Number(b.x != null ? b.x : 0),
            y: Number(b.y != null ? b.y : 0),
            w: Number(b.w != null ? b.w : 0),
            h: Number(b.h != null ? b.h : 0)
         };
      }

      public static function apply(mc:DisplayObject, packId:String, view:String) : void
      {
         var t:Object;
         if(!mc || !packId || !view)
         {
            return;
         }
         t = readView(packId, view);
         mc.x = Number(t.x);
         mc.y = Number(t.y);
         mc.scaleX = Number(t.scale);
         mc.scaleY = Number(t.scale);
      }

      public static function applySlot(mc:DisplayObject, packId:String, slot:String) : void
      {
         apply(mc, packId, viewForSlot(slot));
      }

      public static function applySuffix(mc:DisplayObject, packId:String, suffix:String) : void
      {
         apply(mc, packId, viewForSuffix(suffix));
      }

      /**
       * Merge one view (or bounds) into info.json portraits and write.
       * viewData keys: x,y,scale for transforms; or x,y,w,h when view=="bounds".
       */
      public static function saveView(packId:String, view:String, viewData:Object) : Boolean
      {
         var info:Object;
         var portraits:Object;
         var folder:File;
         var meta:File;
         var stream:FileStream;
         if(!packId || !view || !viewData)
         {
            return false;
         }
         info = readInfo(packId);
         if(!info)
         {
            info = {};
         }
         portraits = (info.portraits is Object) ? (info.portraits as Object) : {};
         if(view == "bounds")
         {
            portraits.bounds = {
               x: Number(viewData.x != null ? viewData.x : 0),
               y: Number(viewData.y != null ? viewData.y : 0),
               w: Number(viewData.w != null ? viewData.w : 0),
               h: Number(viewData.h != null ? viewData.h : 0)
            };
         }
         else
         {
            portraits[view] = {
               x: Number(viewData.x != null ? viewData.x : 0),
               y: Number(viewData.y != null ? viewData.y : 0),
               scale: Number(viewData.scale != null && viewData.scale > 0 ? viewData.scale : 1)
            };
         }
         info.portraits = portraits;
         folder = ExpansionCssSidecars.writableFile(packFolder(packId));
         if(!folder)
         {
            return false;
         }
         try
         {
            meta = folder.resolvePath("info.json");
            stream = new FileStream();
            stream.open(meta, FileMode.WRITE);
            stream.writeUTFBytes(JSON.stringify(info));
            stream.close();
            GameLog.write("[portrait_layout] save id=" + packId + " view=" + view);
            return true;
         }
         catch(err:*)
         {
            GameLog.write("[portrait_layout] save fail id=" + packId + " err=" + err);
         }
         return false;
      }

      private static function readInfo(packId:String) : Object
      {
         var folder:File;
         var meta:File;
         var stream:FileStream;
         var data:Object;
         folder = packFolder(packId);
         if(!folder)
         {
            return null;
         }
         try
         {
            meta = ExpansionCssSidecars.writableFile(folder.resolvePath("info.json"));
            if(!meta || !meta.exists)
            {
               meta = folder.resolvePath("info.json");
            }
            if(!meta.exists)
            {
               return {};
            }
            stream = new FileStream();
            stream.open(meta, FileMode.READ);
            data = JSON.parse(stream.readUTFBytes(stream.bytesAvailable)) as Object;
            stream.close();
            return data ? data : {};
         }
         catch(err:*)
         {
         }
         return {};
      }

      private static function packFolder(packId:String) : File
      {
         var mapped:String;
         var direct:File;
         if(!packId)
         {
            return null;
         }
         try
         {
            mapped = RealExpansionsMod.packFolderPath(packId);
            if(mapped)
            {
               direct = new File(mapped);
               if(direct.exists)
               {
                  return direct;
               }
            }
         }
         catch(err:*)
         {
         }
         try
         {
            direct = File.applicationDirectory.resolvePath("expansions/character/" + packId);
            direct = new File(direct.nativePath);
            if(direct.exists)
            {
               return direct;
            }
         }
         catch(err2:*)
         {
         }
         return null;
      }
   }
}
