package com.mcleodgaming.ssf2.util
{
   import com.mcleodgaming.ssf2.*;
   import com.mcleodgaming.ssf2.api.*;
   import com.mcleodgaming.ssf2.controllers.*;
   import com.mcleodgaming.ssf2.engine.*;
   import com.mcleodgaming.ssf2.modhost.*;
   import flash.display.*;
   import flash.events.*;
   import flash.filesystem.*;
   import flash.filters.GlowFilter;
   import flash.media.*;
   import flash.system.*;
   import flash.text.TextField;
   import flash.text.TextFieldAutoSize;
   import flash.text.TextFormat;
   import flash.utils.ByteArray;
   import flash.utils.getQualifiedClassName;
   import ssf2mm.shared.EngineRefs;
   import ssf2mm.shared.JsonFile;

   public class ExpansionStageResources
   {
      private static var m_stageById:Object = {};
      private static var s_origTitleSize:Number = 0;
      private static var s_origTitleY:Number = NaN;
      private static var s_origTitleX:Number = NaN;
      private static var s_origTitleW:Number = 0;
      private static var s_origTitleScaleX:Number = 1;
      private static var s_origTitleScaleY:Number = 1;
      private static var s_origTitleLocalW:Number = 0;
      private static var s_origTitleH:Number = 0;
      private static var s_titleModified:Boolean = false;

      public static function getStageExpansions() : Array
      {
         return ResourceManager.m_stageExpansions;
      }

      public static function isExpansionStageId(id:String) : Boolean
      {
         return Boolean(id && m_stageById && m_stageById[id]);
      }

      /** Capture / SSS helpers — entry from discover (`id`, `file`, `preview`). */
      public static function stageEntry(id:String) : Object
      {
         return id && m_stageById ? m_stageById[id] as Object : null;
      }

      public static function setStagePreviewFile(id:String, file:File) : void
      {
         var entry:Object;
         if (!id || !file)
         {
            return;
         }
         entry = m_stageById[id] as Object;
         if (!entry)
         {
            return;
         }
         entry.preview = file;
      }

      public static function discoverStageExpansions() : void
      {
         try
         {
            ExpansionMappingsOverlay.apply(null);
         }
         catch(ovErr:*)
         {
         }
         var root:File = null;
         var listing:Array = null;
         var folder:File = null;
         var swf:File = null;
         var preview:File = null;
         var info:Object = null;
         var id:String = null;
         var name:String = null;
         var rel:String = null;
         var tmp:Resource = null;
         var existing:Resource = null;
         var entry:Object = null;
         var i:int = 0;
         var stageType:int = 6;
         var ResCls:* = undefined;
         var stockNames:Object = {};
         ResourceManager.m_stageExpansions = [];
         m_stageById = {};
         try
         {
            root = File.applicationDirectory.resolvePath("expansions/stages");
            if(!root.exists || !root.isDirectory)
            {
               return;
            }
            listing = root.getDirectoryListing();
            i = 0;
            while(i < listing.length)
            {
               folder = listing[i] as File;
               i++;
               if(!folder || !folder.isDirectory)
               {
                  continue;
               }
               if(folder.name.charAt(0) == "_" || folder.name.charAt(0) == ".")
               {
                  continue;
               }
               try
               {
                  info = readStageExpansionInfo(folder.resolvePath("info.json"),folder.name);
                  id = info.id && isValidStageFolderId(String(info.id)) ? String(info.id) : folder.name;
                  if(!isValidStageFolderId(id))
                  {
                     ExpansionResourceLog.rmLog("[ResourceManager] Skipped stage folder (id must be [A-Za-z][A-Za-z0-9_]*): " + folder.name);
                     continue;
                  }
                  if(id == "xpstage" || id == "random" || id == "sxp")
                  {
                     ExpansionResourceLog.rmLog("[ResourceManager] Skipped reserved stage folder: " + id);
                     continue;
                  }
                  if(!info.enabled)
                  {
                     ExpansionResourceLog.rmLog("[ResourceManager] Stage expansion disabled: " + id);
                     continue;
                  }
                  swf = pickStageExpansionSwf(folder,id);
                  if(!swf)
                  {
                     ExpansionResourceLog.rmLog("[ResourceManager] Stage folder has no SWF: " + id);
                     continue;
                  }
                  rel = "expansions/stages/" + folder.name + "/" + swf.name;
                  // Prefer a folder named like the id over a leftover display-name pack
                  // before bump (Hueco Mundo vs innerworld; Downtown Highrise vs centralhighway2).
                  if(m_stageById[id] && shouldReplaceStageEntry(m_stageById[id], folder.name, id))
                  {
                     removeStageExpansionEntry(id);
                     ExpansionResourceLog.rmLog("[ResourceManager] Replaced stage folder for id=" + id + " with " + folder.name);
                  }
                  var preferredId:String = id;
                  id = uniqueExpansionId(id,folder.name);
                  if(!id)
                  {
                     ExpansionResourceLog.rmLog("[ResourceManager] Stage folder id collides with stock resource: " + folder.name);
                     continue;
                  }
                  if(preferredId != id && stockStageSwfExists(preferredId))
                  {
                     releaseStockStage(preferredId);
                     stockNames[preferredId] = String(info.name || "");
                  }
                  if(String(info.id || "") != id)
                  {
                     writeStageInfoId(folder,id);
                  }
                  // One id → one folder after bump (Luigi's Mansion vs emeraldcave2).
                  if(m_stageById[id])
                  {
                     if(!shouldReplaceStageEntry(m_stageById[id], folder.name, id))
                     {
                        ExpansionResourceLog.rmLog("[ResourceManager] Stage folder kept prior claim id=" + id + " skip=" + folder.name);
                        continue;
                     }
                     removeStageExpansionEntry(id);
                     ExpansionResourceLog.rmLog("[ResourceManager] Replaced stage folder for id=" + id + " with " + folder.name);
                  }
                  existing = ResourceManager.getResourceByID(id) as Resource;
                  if(!existing)
                  {
                     stageType = 6;
                     try
                     {
                        ResCls = EngineRefs.ssf2("util.Resource");
                        if(ResCls && "STAGE_EXPANSION" in ResCls)
                        {
                           stageType = int(ResCls.STAGE_EXPANSION);
                        }
                     }
                     catch(typeErr:*)
                     {
                     }
                     tmp = new Resource(id,rel,rel,"",stageType);
                     tmp.SoftFail = true;
                     ResourceManager.addResource(tmp);
                  }
                  else if(stockStageSwfExists(id))
                  {
                     releaseStockStage(id);
                     stockNames[id] = String(info.name || "");
                  }
                  else
                  {
                     // Another expansion already owns this id — UrlOverride so stage_<id> loads this SWF.
                     try
                     {
                        var prevPath:String = String(existing.FileName || "").replace(/\\/g,"/");
                        existing.UrlOverride = File.applicationDirectory.resolvePath(rel).url;
                        existing.SoftFail = true;
                        if(prevPath.indexOf("expansions/stages/") != 0)
                        {
                           ExpansionResourceLog.rmLog("[ResourceManager] override stock id=" + id + " via=expansion folder=" + folder.name);
                        }
                        else if(prevPath.indexOf("expansions/stages/" + folder.name + "/") < 0)
                        {
                           ExpansionResourceLog.rmLog("[ResourceManager] reclaim id=" + id + " via=expansion folder=" + folder.name);
                        }
                     }
                     catch(ovrErr:*)
                     {
                        ExpansionResourceLog.rmLog("[ResourceManager] override fail id=" + id + " " + ovrErr);
                     }
                  }
                  preview = folder.resolvePath("stagepreview.png");
                  name = info.name;
                  entry = {
                     "id":id,
                     "name":name,
                     "author":String(info.author || ""),
                     "file":rel,
                     "preview":preview.exists ? preview : null,
                     "enabled":true
                  };
                  m_stageById[id] = entry;
                  ResourceManager.m_stageExpansions.push(entry);
                  rememberStockDisplayName(stockNames,id,String(info.name || ""));
                  injectStageMapping(id,name,rel);
               }
               catch(folderErr:Error)
               {
                  ExpansionResourceLog.rmLog("[ResourceManager] Stage folder failed " + (folder ? folder.name : "?") + ": " + folderErr.message);
               }
            }
         }
         catch(err:Error)
         {
            ExpansionResourceLog.rmLog("[ResourceManager] Stage expansion discovery failed: " + err.message);
         }
         /* Soft extract: sync mappings now. Play defers to CSS MENU_SHOW (stamp-only boot). */
         try
         {
            if(ExpansionSoftExtract.active)
            {
               ExpansionMappingsOverlay.syncFromDiskScan();
            }
         }
         catch(syncErr:*)
         {
         }
         applyParkedStageNames(stockNames);
      }

      public static function readStageExpansionName(file:File, fallback:String) : String
      {
         var info:Object = readStageExpansionInfo(file,fallback);
         return info.name;
      }

      private static function isValidStageFolderId(id:String) : Boolean
      {
         var i:int = 0;
         var ch:String = null;
         if(!id || id.length < 1)
         {
            return false;
         }
         ch = id.charAt(0);
         if(ch < "A" || ch > "z" || ch > "Z" && ch < "a")
         {
            return false;
         }
         i = 1;
         while(i < id.length)
         {
            ch = id.charAt(i);
            i++;
            if(!(ch >= "A" && ch <= "Z" || ch >= "a" && ch <= "z" || ch >= "0" && ch <= "9" || ch == "_"))
            {
               return false;
            }
         }
         return true;
      }

      private static function pickStageExpansionSwf(folder:File, id:String) : File
      {
         var preferred:File = null;
         var files:Array = null;
         var i:int = 0;
         var file:File = null;
         var lower:String = null;
         preferred = folder.resolvePath(id + ".swf");
         if(preferred.exists)
         {
            return preferred;
         }
         files = folder.getDirectoryListing();
         i = 0;
         while(i < files.length)
         {
            file = files[i] as File;
            i++;
            if(!file || file.isDirectory)
            {
               continue;
            }
            lower = file.name.toLowerCase();
            if(lower.length >= 4 && lower.substr(lower.length - 4) == ".swf")
            {
               return file;
            }
         }
         return null;
      }

      private static function readStageExpansionInfo(file:File, fallback:String) : Object
      {
         var stream:FileStream = null;
         var text:String = null;
         var parsed:Object = null;
         var raw:* = undefined;
         var name:String = fallback;
         var author:String = "";
         var enabled:Boolean = true;
         var id:String = fallback;
         if(file && file.exists)
         {
            try
            {
               stream = new FileStream();
               stream.open(file,FileMode.READ);
               text = stream.readUTFBytes(stream.bytesAvailable);
               stream.close();
               parsed = JSON.parse(text);
               if(parsed && parsed.name)
               {
                  name = String(parsed.name);
               }
               if(parsed && parsed.author)
               {
                  author = String(parsed.author);
               }
               else if(parsed && parsed.creator)
               {
                  author = String(parsed.creator);
               }
               if(parsed && parsed.id)
               {
                  id = String(parsed.id);
               }
               if(parsed && parsed.enabled != null)
               {
                  raw = parsed.enabled;
                  enabled = !(raw === false || String(raw).toLowerCase() == "false" || String(raw) == "0" || String(raw).toLowerCase() == "off");
               }
            }
            catch(err:Error)
            {
            }
         }
         return {
            "name":name,
            "author":author,
            "enabled":enabled,
            "id":id
         };
      }

      private static function stageEntryFolderName(entry:Object) : String
      {
         var filePath:String;
         var parts:Array;
         if(!entry)
         {
            return "";
         }
         filePath = entry.file ? String(entry.file) : "";
         parts = filePath.split("/");
         if(parts.length >= 3)
         {
            return String(parts[2] || "");
         }
         return "";
      }

      /** True when this folder name matches the id better than the already-claimed entry. */
      private static function shouldReplaceStageEntry(claimed:Object, folderName:String, id:String) : Boolean
      {
         var claimedFolder:String;
         var thisMatch:Boolean;
         var claimedMatch:Boolean;
         claimedFolder = stageEntryFolderName(claimed);
         thisMatch = folderName == id;
         claimedMatch = claimedFolder == id;
         return thisMatch && !claimedMatch;
      }

      private static function removeStageExpansionEntry(id:String) : void
      {
         var list:Array;
         var i:int;
         var entry:Object;
         if(!id || !m_stageById)
         {
            return;
         }
         delete m_stageById[id];
         list = ResourceManager.m_stageExpansions as Array;
         if(!list)
         {
            return;
         }
         i = list.length - 1;
         while(i >= 0)
         {
            entry = list[i];
            if(entry && String(entry.id) == id)
            {
               list.splice(i,1);
            }
            i--;
         }
      }

      /** True when vanilla still has data/stage/<id>.swf. Mappings file is not the check. */
      private static function stockStageSwfExists(id:String) : Boolean
      {
         var stock:File = null;
         if(!id)
         {
            return false;
         }
         try
         {
            stock = File.applicationDirectory.resolvePath("data/stage/" + id + ".swf");
            return Boolean(stock && stock.exists);
         }
         catch(stockErr:*)
         {
         }
         return false;
      }

      /** After the disk merge, write info.json names onto stock rows that still say the linkage. */
      private static function applyParkedStageNames(stockNames:Object) : void
      {
         var id:String = null;
         if(!stockNames)
         {
            return;
         }
         for(id in stockNames)
         {
            applyStageDisplayName(id,String(stockNames[id] || ""));
         }
      }

      private static function alnumLower(name:String) : String
      {
         var i:int = 0;
         var ch:String = null;
         var alnum:String = "";
         if(!name)
         {
            return "";
         }
         while(i < name.length)
         {
            ch = name.charAt(i);
            i++;
            if(ch >= "A" && ch <= "Z" || ch >= "a" && ch <= "z" || ch >= "0" && ch <= "9")
            {
               alnum += ch.toLowerCase();
            }
         }
         return alnum;
      }

      /** Already-parked packs (finaldestination2) still name the stock row from the display name. */
      private static function rememberStockDisplayName(stockNames:Object, parkedId:String, displayName:String) : void
      {
         var stockId:String = alnumLower(displayName);
         if(!stockNames || !stockId || !parkedId || stockId == parkedId.toLowerCase())
         {
            return;
         }
         if(!stockStageSwfExists(stockId))
         {
            return;
         }
         stockNames[stockId] = displayName;
      }

      private static function displayNameMatchesId(name:String, id:String) : Boolean
      {
         var alnum:String = alnumLower(name);
         return Boolean(alnum && id && alnum == id.toLowerCase());
      }

      /** Preview label is mappings.stage[id].name. Replace a linkage-only name with the display name. */
      private static function applyStageDisplayName(id:String, name:String) : void
      {
         var mappings:Object = null;
         var current:String = null;
         var MenuCls:* = undefined;
         if(!id || !name || name == id || !displayNameMatchesId(name,id))
         {
            return;
         }
         try
         {
            mappings = ResourceManager.getResourceByID("mappings").getProp("metadata");
         }
         catch(mapErr:Error)
         {
            mappings = null;
         }
         if(!mappings || !mappings.stage || !mappings.stage[id])
         {
            return;
         }
         current = String(mappings.stage[id].name || "");
         if(current == name)
         {
            return;
         }
         if(current && current.toLowerCase() != id.toLowerCase())
         {
            return;
         }
         mappings.stage[id].name = name;
         try
         {
            MenuCls = EngineRefs.ssf2("menus.StageSelectMenu");
            if(MenuCls && MenuCls.rememberStageName is Function)
            {
               MenuCls.rememberStageName(id,name);
            }
         }
         catch(nameErr:Error)
         {
         }
         ExpansionResourceLog.rmLog("[ResourceManager] stage name id=" + id + " name=" + name);
      }

      /** Point a stock id back at data/stage/<id>.swf when the pack had claimed it. */
      private static function releaseStockStage(id:String) : void
      {
         var existing:Resource = null;
         var stock:File = null;
         if(!stockStageSwfExists(id))
         {
            return;
         }
         stock = File.applicationDirectory.resolvePath("data/stage/" + id + ".swf");
         existing = ResourceManager.getResourceByID(id) as Resource;
         if(!existing)
         {
            return;
         }
         try
         {
            existing.UrlOverride = stock.url;
            ExpansionResourceLog.rmLog("[ResourceManager] stock restore id=" + id + " via=data/stage");
         }
         catch(relErr:*)
         {
            ExpansionResourceLog.rmLog("[ResourceManager] stock restore fail id=" + id + " " + relErr);
         }
      }

      private static function writeStageInfoId(folder:File, id:String) : void
      {
         var infoFile:File = null;
         var parsed:Object = null;
         if(!folder || !id)
         {
            return;
         }
         infoFile = folder.resolvePath("info.json");
         parsed = JsonFile.read(infoFile);
         if(!parsed)
         {
            parsed = {};
         }
         if(String(parsed.id || "") == id)
         {
            return;
         }
         parsed.id = id;
         JsonFile.write(infoFile,parsed,true);
         ExpansionResourceLog.rmLog("[ResourceManager] stage info id=" + id + " folder=" + folder.name);
      }

      /**
       * Next free stage id. Another expansion folder or a stock stage bumps
       * (battlefield → battlefield2). Same folder may reclaim its own id.
       */
      private static function uniqueExpansionId(preferred:String, folderName:String) : String
      {
         var stem:String = null;
         var id:String = null;
         var n:int = 0;
         if(!preferred)
         {
            return null;
         }
         stem = preferred.replace(/\d+$/,"");
         if(!stem)
         {
            stem = preferred;
         }
         id = preferred;
         n = 2;
         while(n < 100)
         {
            if(isUsableExpansionId(id,folderName))
            {
               if(id != preferred)
               {
                  var why:* = ResourceManager.getResourceByID(preferred);
                  var whyFile:String = why ? String(why.FileName || "") : "null";
                  var whyClaim:Object = m_stageById[preferred];
                  ExpansionResourceLog.rmLog(
                     "[ResourceManager] Stage folder id bump from=" + preferred + " to=" + id
                     + " folder=" + folderName
                     + " whyFile=" + whyFile
                     + " whyClaim=" + (whyClaim ? stageEntryFolderName(whyClaim) : "none"));
               }
               return id;
            }
            id = stem + String(n);
            n++;
         }
         return null;
      }

      private static function isUsableExpansionId(id:String, folderName:String) : Boolean
      {
         var existing:Resource = null;
         var claimed:Object = null;
         var path:String = null;
         if(!isValidStageFolderId(id))
         {
            return false;
         }
         // data/stage/<id>.swf is vanilla even when mappings.file already points at this pack.
         if(stockStageSwfExists(id))
         {
            return false;
         }
         claimed = m_stageById[id];
         if(claimed)
         {
            return stageEntryFolderName(claimed) == folderName;
         }
         existing = ResourceManager.getResourceByID(id) as Resource;
         if(!existing)
         {
            return true;
         }
         path = String(existing.FileName || "").replace(/\\/g,"/");
         // Already this expansion folder (or UrlOverride left FileName on the expansion rel).
         if(path.indexOf("expansions/stages/" + folderName + "/") >= 0)
         {
            return true;
         }
         // Another expansion folder owns this id in the resource pool.
         // Folder named like the id may reclaim (innerworld vs Hueco Mundo).
         if(path.indexOf("expansions/stages/") >= 0)
         {
            return folderName == id;
         }
         // Stock data/stage / DAT keeps its id. This folder takes the next free id
         // so a pack named Battlefield does not replace the vanilla stage.
         return false;
      }

      private static function injectStageMapping(id:String, name:String, rel:String) : void
      {
         var mappings:Object = null;
         var MenuCls:* = undefined;
         try
         {
            mappings = ResourceManager.getResourceByID("mappings").getProp("metadata");
         }
         catch(mapErr:Error)
         {
            mappings = null;
         }
         if(mappings)
         {
            if(!mappings.stage)
            {
               mappings.stage = {};
            }
            if(!mappings.stage[id])
            {
               mappings.stage[id] = {
                  "name":name,
                  "file":rel,
                  "file_pub":rel
               };
            }
            else if(!mappings.stage[id].name || String(mappings.stage[id].name).toLowerCase() == String(id).toLowerCase())
            {
               if(name && String(name).toLowerCase() != String(id).toLowerCase())
               {
                  mappings.stage[id].name = name;
               }
            }
         }
         try
         {
            MenuCls = EngineRefs.ssf2("menus.StageSelectMenu");
            if(MenuCls && MenuCls.rememberStageName is Function)
            {
               MenuCls.rememberStageName(id,name);
            }
         }
         catch(nameErr:Error)
         {
         }
      }

      public static function makeStageSelectClip(id:String) : MovieClip
      {
         var icon:MovieClip = null;
         var entry:Object = null;
         var w:Number = 48;
         var h:Number = 36;
         var size:Object = null;
         var mappings:Object = null;
         icon = new MovieClip();
         icon.stageID = id;
         icon.mouseChildren = false;
         try
         {
            mappings = ResourceManager.getResourceByID("mappings").getProp("metadata");
            size = mappings && mappings.stage_select_screen && mappings.stage_select_screen.normal ? mappings.stage_select_screen.normal.icon_size : null;
            if(size)
            {
               if(Number(size.width) > 0)
               {
                  w = Number(size.width);
               }
               if(Number(size.height) > 0)
               {
                  h = Number(size.height);
               }
            }
         }
         catch(sizeErr:Error)
         {
         }
         icon.graphics.beginFill(2763306);
         icon.graphics.drawRoundRect(-w * 0.5,-h * 0.5,w,h,4,4);
         icon.graphics.endFill();
         entry = m_stageById[id];
         if(entry && entry.preview is File && File(entry.preview).exists)
         {
            paintStagePreview(icon,File(entry.preview),w,h);
         }
         else
         {
            paintFallbackStageTile(icon,entry && entry.name ? String(entry.name) : id,w,h);
            ensurePreviewBorder(icon,w,h);
         }
         return icon;
      }

      /** Clean titled fallback tile when stagepreview.png is missing or could not be captured. */
      private static function paintFallbackStageTile(icon:MovieClip, label:String, w:Number, h:Number) : void
      {
         var tf:TextField = null;
         var fmt:TextFormat = null;
         if(!icon)
         {
            return;
         }
         icon.graphics.clear();
         icon.graphics.beginFill(0x232B3A);
         icon.graphics.drawRoundRect(-w * 0.5,-h * 0.5,w,h,4,4);
         icon.graphics.endFill();
         icon.graphics.beginFill(0x36445E,0.55);
         icon.graphics.drawRoundRect(-w * 0.5 + 2,-h * 0.5 + 2,Math.max(4,w - 4),Math.max(4,h * 0.35),3,3);
         icon.graphics.endFill();
         tf = new TextField();
         tf.name = "fallbackLabel";
         tf.mouseEnabled = false;
         tf.selectable = false;
         tf.wordWrap = true;
         tf.multiline = true;
         tf.width = Math.max(24,w - 6);
         tf.height = Math.max(16,h - 6);
         fmt = new TextFormat("_sans",Math.max(8,Math.min(11,Math.floor(h * 0.25))),0xFFFFFF,true);
         fmt.align = "center";
         tf.defaultTextFormat = fmt;
         tf.text = label ? label : "Stage";
         tf.x = -tf.width * 0.5;
         tf.y = Math.max(-h * 0.5 + 2,-tf.textHeight * 0.5 - 2);
         icon.addChild(tf);
      }

      /** Black frame on top of the PNG (children sit above parent graphics). */
      private static function ensurePreviewBorder(host:DisplayObjectContainer, w:Number, h:Number) : void
      {
         var old:DisplayObject = null;
         var edge:Shape = null;
         if(!host)
         {
            return;
         }
         old = host.getChildByName("previewBorder");
         if(old && old.parent)
         {
            old.parent.removeChild(old);
         }
         edge = new Shape();
         edge.name = "previewBorder";
         edge.graphics.lineStyle(2,0,1);
         edge.graphics.drawRoundRect(-w * 0.5,-h * 0.5,w,h,4,4);
         host.addChild(edge);
      }

      private static function paintStagePreview(icon:MovieClip, file:File, w:Number, h:Number) : void
      {
         var stream:FileStream = null;
         var bytes:ByteArray = null;
         var loader:Loader = null;
         try
         {
            stream = new FileStream();
            stream.open(file,FileMode.READ);
            bytes = new ByteArray();
            stream.readBytes(bytes);
            stream.close();
            loader = new Loader();
            loader.contentLoaderInfo.addEventListener(Event.COMPLETE,function(e:Event):void
            {
               var bmp:Bitmap = loader.content as Bitmap;
               if(!bmp)
               {
                  ensurePreviewBorder(icon,w,h);
                  return;
               }
               bmp.smoothing = true;
               bmp.width = w;
               bmp.height = h;
               bmp.x = -w * 0.5;
               bmp.y = -h * 0.5;
               icon.addChild(bmp);
               ensurePreviewBorder(icon,w,h);
            });
            loader.loadBytes(bytes);
         }
         catch(err:Error)
         {
            ensurePreviewBorder(icon,w,h);
         }
      }

      public static function applyBigStagePreview(previewer:MovieClip, stageId:String) : void
      {
         var stock:DisplayObject = null;
         var overlay:MovieClip = null;
         var entry:Object = null;
         var w:Number = 220;
         var h:Number = 140;
         var ox:Number = 0;
         var oy:Number = 0;
         if(!previewer)
         {
            return;
         }
         clearBigStagePreview(previewer);
         if(!isExpansionStageId(stageId))
         {
            return;
         }
         stock = previewer.getChildByName("mc");
         if(stock)
         {
            if(stock.width > 8)
            {
               w = stock.width;
            }
            if(stock.height > 8)
            {
               h = stock.height;
            }
            ox = stock.x;
            oy = stock.y;
            stock.visible = false;
         }
         overlay = new MovieClip();
         overlay.name = "expPreview";
         overlay.mouseEnabled = false;
         overlay.mouseChildren = false;
         overlay.x = ox;
         overlay.y = oy;
         overlay.graphics.beginFill(2763306);
         overlay.graphics.drawRoundRect(-w * 0.5,-h * 0.5,w,h,4,4);
         overlay.graphics.endFill();
         entry = m_stageById[stageId];
         if(entry && entry.preview is File && File(entry.preview).exists)
         {
            paintStagePreview(overlay,File(entry.preview),w,h);
         }
         else
         {
            ensurePreviewBorder(overlay,w,h);
         }
         previewer.addChild(overlay);
         var authorText:String = entry && entry.author ? String(entry.author) : "";
         if(authorText)
         {
            var badge:Sprite = new Sprite();
            badge.name = "exp_stage_author";
            badge.mouseEnabled = false;
            badge.mouseChildren = false;
            var authorTf:TextField = new TextField();
            authorTf.mouseEnabled = false;
            authorTf.selectable = false;
            authorTf.autoSize = TextFieldAutoSize.LEFT;
            authorTf.defaultTextFormat = new TextFormat("_sans",10,16777215,true);
            authorTf.text = "Creator: " + authorText;
            authorTf.filters = [new GlowFilter(0,1,2.5,2.5,4,2)];
            authorTf.x = 4;
            authorTf.y = 1;
            var bw:Number = Math.min(w - 12, authorTf.textWidth + 12);
            var bh:Number = authorTf.textHeight + 6;
            badge.graphics.beginFill(0,0.62);
            badge.graphics.drawRoundRect(0,0,bw,bh,6,6);
            badge.graphics.endFill();
            badge.addChild(authorTf);
            badge.x = ox - w * 0.5 + 6;
            badge.y = oy - h * 0.5 + 5;
            previewer.addChild(badge);
         }
      }

      public static function fitStageSampleTitle(stageSample:MovieClip, stageId:String = null) : void
      {
         if(!stageSample || !("stage_txt" in stageSample))
         {
            return;
         }
         var tf:* = stageSample["stage_txt"];
         if(!tf)
         {
            return;
         }
         try
         {
            if(s_titleModified)
            {
               restoreStageSampleTitle(stageSample);
            }
            if(s_origTitleW <= 0)
            {
               var origFmt:TextFormat = null;
               if("defaultTextFormat" in tf)
               {
                  origFmt = tf.defaultTextFormat;
               }
               if((!origFmt || Number(origFmt.size) <= 0) && "getTextFormat" in tf)
               {
                  origFmt = tf.getTextFormat();
               }
               s_origTitleSize = origFmt && Number(origFmt.size) > 0 ? Number(origFmt.size) : 0;
               s_origTitleX = Number(tf.x);
               s_origTitleY = Number(tf.y);
               s_origTitleScaleX = Number(tf.scaleX) > 0 ? Number(tf.scaleX) : 1;
               s_origTitleScaleY = Number(tf.scaleY) > 0 ? Number(tf.scaleY) : 1;
               s_origTitleW = Number(tf.width);
               s_origTitleH = Number(tf.height);
               s_origTitleLocalW = s_origTitleW / s_origTitleScaleX;
            }
            var maxLocalW:Number = Math.max(40,(s_origTitleW / s_origTitleScaleX) - 10);
            var tw0:Number = "textWidth" in tf ? Number(tf.textWidth) : 0;
            var wrapped:Boolean = "wordWrap" in tf && Boolean(tf.wordWrap) && "numLines" in tf && int(tf.numLines) > 1;
            if(!wrapped && tw0 <= maxLocalW)
            {
               return;
            }
            s_titleModified = true;
            if("wordWrap" in tf)
            {
               tf.wordWrap = false;
            }
            if("multiline" in tf)
            {
               tf.multiline = false;
            }
            var tw:Number = "textWidth" in tf ? Number(tf.textWidth) : 0;
            if(tw <= maxLocalW)
            {
               return;
            }
            var sz:Number = s_origTitleSize;
            if(s_origTitleSize > 0 && "setTextFormat" in tf)
            {
               var fmt:TextFormat = ("getTextFormat" in tf ? tf.getTextFormat() : null) || tf.defaultTextFormat;
               if(fmt)
               {
                  sz = s_origTitleSize - 1;
                  while(sz >= 9)
                  {
                     fmt.size = sz;
                     tf.setTextFormat(fmt);
                     tw = Number(tf.textWidth);
                     if(tw <= maxLocalW)
                     {
                        break;
                     }
                     sz -= 1;
                  }
                  tf.x = s_origTitleX - 8;
                  tf.y = s_origTitleY + (s_origTitleSize - Math.max(9,sz)) * 0.45;
               }
            }
            if(tw > maxLocalW && tw > 0)
            {
               var origCenterX:Number = s_origTitleX + s_origTitleW * 0.5;
               var origCenterY:Number = s_origTitleY + s_origTitleH * 0.5;
               tf.scaleX = 1;
               tf.scaleY = 1;
               tf.width = Math.ceil(tw + 16);
               var ratio:Number = maxLocalW / (tw + 16);
               tf.scaleX = s_origTitleScaleX * ratio;
               tf.scaleY = s_origTitleScaleY * ratio;
               tf.x = origCenterX - Number(tf.width) * 0.5 - 8;
               tf.y = origCenterY - Number(tf.height) * 0.5;
            }
         }
         catch(titleErr:*)
         {
            ExpansionResourceLog.rmLog("[stage_title] err=" + titleErr);
         }
      }

      private static function restoreStageSampleTitle(stageSample:MovieClip) : void
      {
         if(!s_titleModified || !stageSample || !("stage_txt" in stageSample))
         {
            return;
         }
         var tf:* = stageSample["stage_txt"];
         if(!tf)
         {
            return;
         }
         try
         {
            tf.scaleX = 1;
            tf.scaleY = 1;
            if(s_origTitleLocalW > 0)
            {
               tf.width = s_origTitleLocalW;
            }
            if(!isNaN(s_origTitleScaleX) && s_origTitleScaleX > 0)
            {
               tf.scaleX = s_origTitleScaleX;
            }
            if(!isNaN(s_origTitleScaleY) && s_origTitleScaleY > 0)
            {
               tf.scaleY = s_origTitleScaleY;
            }
            if(!isNaN(s_origTitleX))
            {
               tf.x = s_origTitleX;
            }
            if(!isNaN(s_origTitleY))
            {
               tf.y = s_origTitleY;
            }
            if(s_origTitleSize > 0 && "setTextFormat" in tf)
            {
               var fmt:TextFormat = ("getTextFormat" in tf ? tf.getTextFormat() : null) || tf.defaultTextFormat;
               if(fmt)
               {
                  fmt.size = s_origTitleSize;
                  tf.setTextFormat(fmt);
               }
            }
         }
         catch(restoreErr:*)
         {
         }
         s_titleModified = false;
      }

      public static function clearBigStagePreview(previewer:MovieClip) : void
      {
         var overlay:DisplayObject = null;
         var authorBadge:DisplayObject = null;
         var stock:DisplayObject = null;
         if(!previewer)
         {
            return;
         }
         restoreStageSampleTitle(previewer.parent as MovieClip);
         authorBadge = previewer.getChildByName("exp_stage_author");
         if(authorBadge && authorBadge.parent)
         {
            authorBadge.parent.removeChild(authorBadge);
         }
         overlay = previewer.getChildByName("expPreview");
         if(overlay && overlay.parent)
         {
            overlay.parent.removeChild(overlay);
         }
         stock = previewer.getChildByName("mc");
         if(stock)
         {
            stock.visible = true;
         }
      }

      public static function ensureStageClip(id:String) : MovieClip
      {
         var linkage:String = null;
         var clip:MovieClip = null;
         var res:Resource = null;
         var cls:Class = null;
         var domain:* = undefined;
         if(!id)
         {
            ExpansionResourceLog.rmLog("[GameController] startMatch: missing stage id");
            return new MovieClip();
         }
         res = ResourceManager.getResourceByID(id) as Resource;
         if(Boolean(res) && Boolean(res.MC))
         {
            ModHost.door("v09b.prepareStage",[res],null);
         }
         linkage = stageLinkage(id);
         try
         {
            clip = ResourceManager.getLibraryMC(linkage);
            if(clip)
            {
               return dressClip(res, clip);
            }
         }
         catch(firstErr:*)
         {
         }
         ExpansionResourceLog.rmLog("[GameController] startMatch: missing linkage " + linkage);
         try
         {
            if(ResourceManager.resourceCache && ResourceManager.resourceCache[linkage])
            {
               ResourceManager.resourceCache[linkage] = null;
            }
         }
         catch(cacheErr:*)
         {
         }
         res = ResourceManager.getResourceByID(id) as Resource;
         if(res && res.Loaded)
         {
            try
            {
               if(!ResourceManager.resourcesHash[id])
               {
                  ResourceManager.resourcesHash[id] = res;
                  ResourceManager.resources.push(res);
               }
            }
            catch(hashErr:*)
            {
            }
         }
         if(res && res.Loaded && res.MC && res.MC.loaderInfo)
         {
            try
            {
               domain = res.MC.loaderInfo.applicationDomain;
               if(domain && domain.hasDefinition(linkage))
               {
                  cls = domain.getDefinition(linkage) as Class;
                  if(cls)
                  {
                     clip = new cls() as MovieClip;
                     if(clip)
                     {
                        return dressClip(res, clip);
                     }
                  }
               }
            }
            catch(domainErr:*)
            {
            }
         }
         if(isExpansionStageId(id))
         {
            ExpansionResourceLog.rmLog("[GameController] startMatch: expansion " + id + (res && res.Loaded ? " marked loaded but clip missing; retrying" : " not loaded; retrying"));
            try
            {
               clip = ResourceManager.getLibraryMC(linkage);
               if(clip)
               {
                  return dressClip(res, clip);
               }
            }
            catch(retryErr:*)
            {
            }
         }
         if(ModHost.hasPatch("v09b.prepareStage"))
         {
            clip = nineBStageClip(res);
            if(clip)
            {
               return dressClip(res, clip);
            }
         }
         ExpansionResourceLog.rmLog("[GameController] startMatch: using empty stage clip for " + id);
         return new MovieClip();
      }

      private static function dressClip(res:Resource, clip:MovieClip) : MovieClip
      {
         if(clip && res)
         {
            try
            {
               ModHost.door("v09b.dressStage",[res,clip],null);
            }
            catch(dressErr:*)
            {
            }
         }
         return clip;
      }

      /** A 0.9b stage keeps its stage_ clip name from getID, which can differ from the folder id. */
      private static function nineBStageClip(res:Resource) : MovieClip
      {
         var linkage:String = null;
         var domain:* = undefined;
         var cls:Class = null;
         var clip:MovieClip = null;
         if(!res || !res.MC || !("getID" in res.MC) || !res.MC.loaderInfo)
         {
            return null;
         }
         try
         {
            linkage = "stage_" + String((res.MC["getID"] as Function)());
            domain = res.MC.loaderInfo.applicationDomain;
            if(!domain || !domain.hasDefinition(linkage))
            {
               return null;
            }
            cls = domain.getDefinition(linkage) as Class;
            clip = cls ? new cls() as MovieClip : null;
            if(clip)
            {
               ExpansionResourceLog.rmLog("[v09b] stage clip id=" + res.ID + " linkage=" + linkage);
            }
            return clip;
         }
         catch(nineErr:*)
         {
            return null;
         }
      }

      /** A stage asset swap keeps the source stage's class name inside the patched file. */
      private static function stageLinkage(id:String) : String
      {
         var source:String = null;
         try
         {
            source = ModHost.getSessionFlag("stage_asset.source." + id,null) as String;
         }
         catch(flagErr:*)
         {
         }
         if(source)
         {
            ExpansionResourceLog.rmLog("[stage_asset] clip id=" + id + " linkage=stage_" + source);
            return "stage_" + source;
         }
         return "stage_" + id;
      }
   }
}
