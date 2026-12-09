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
   import flash.geom.Rectangle;
   import flash.media.*;
   import flash.system.*;
   import flash.utils.ByteArray;
   import flash.utils.getTimer;
   import flash.utils.setTimeout;
   import ssf2mm.shared.EngineRefs;

   public class ExpansionCssSidecars
   {
      public static function readExpansionCssCache(relFile:String) : Object
      {
         var folder:File = null;
         var metaFile:File = null;
         var stream:FileStream = null;
         var text:String = null;
         var parsed:Object = null;
         if(!relFile)
         {
            return null;
         }
         try
         {
            if(relFile.indexOf("expansions/character/") == 0)
            {
               folder = File.applicationDirectory.resolvePath(relFile).parent;
            }
            else if(relFile.indexOf("expansions/") == 0)
            {
               folder = File.applicationDirectory.resolvePath("expansions/character/" + relFile.substring("expansions/".length)).parent;
            }
            else
            {
               folder = File.applicationDirectory.resolvePath("data/character/" + relFile).parent;
            }
            if(!folder || !folder.exists)
            {
               return null;
            }
            // Prefer info.json (css_meta fields merged there); fall back to css_meta.json.
            metaFile = folder.resolvePath("info.json");
            if(!metaFile || !metaFile.exists)
            {
               metaFile = folder.resolvePath("css_meta.json");
            }
            if(!metaFile || !metaFile.exists)
            {
               return null;
            }
            stream = new FileStream();
            stream.open(metaFile,FileMode.READ);
            text = stream.readUTFBytes(stream.bytesAvailable);
            stream.close();
            parsed = JSON.parse(text) as Object;
            if(Boolean(parsed))
            {
               ExpansionLibraryResources.noteOldAssets(Boolean(parsed.id) ? String(parsed.id) : folder.name.replace(/[^a-zA-Z0-9_]/g,"_"),parsed);
            }
            if(Boolean(parsed) && (Boolean(parsed.name) || Boolean(parsed.displayName) || Boolean(parsed.seriesIcon) || Boolean(parsed.oldassets)))
            {
               return parsed;
            }
         }
         catch(err:*)
         {
         }
         return null;
      }

      public static function expansionPackFolder(res:Resource) : File
      {
         var file:String = null;
         if(!res)
         {
            return null;
         }
         file = String(res.FileName || "");
         if(file.indexOf("expansions/") != 0)
         {
            return null;
         }
         try
         {
            if(file.indexOf("expansions/character/") == 0)
            {
               return File.applicationDirectory.resolvePath(file).parent;
            }
            return File.applicationDirectory.resolvePath("expansions/character/" + file.substring("expansions/".length)).parent;
         }
         catch(err:*)
         {
         }
         return null;
      }

      public static function applyCssMetaToStats(id:String, folder:File) : Boolean
      {
         var cache:Object = null;
         if(!id || !folder)
         {
            return false;
         }
         cache = readExpansionCssCache("expansions/" + folder.name + "/x.ssf");
         if(!cache)
         {
            return false;
         }
         Stats.writeStats({"cData":{
            "statsName":id,
            "displayName":(Boolean(cache.name) ? cache.name : (Boolean(cache.displayName) ? cache.displayName : id)),
            "seriesIcon":cache.seriesIcon || null
         }});
         return true;
      }

      public static function writableFile(file:File) : File
      {
         if(!file)
         {
            return null;
         }
         try
         {
            return new File(file.nativePath);
         }
         catch(err:*)
         {
         }
         return file;
      }

      public static function loadRosterSeriesIconSvg(statsName:String, file:File) : Boolean
      {
         var stream:FileStream = null;
         var text:String = null;
         var src:File = null;
         var png:File = null;
         if(!statsName || !file)
         {
            return false;
         }
         try
         {
            src = writableFile(file);
            // Prefer real PNG beside a legacy .svg path (or the file itself when .png).
            png = resolveSeriesIconPng(src);
            if(Boolean(png) && loadRosterSeriesIconPng(statsName,png))
            {
               return true;
            }
            if(!src || !src.exists)
            {
               return false;
            }
            stream = new FileStream();
            stream.open(src,FileMode.READ);
            text = stream.readUTFBytes(stream.bytesAvailable);
            stream.close();
            if(Boolean(text) && Boolean(text.indexOf("<svg") >= 0) && Boolean(ExpansionPortraitResources.vectorIcon("hasVisibleContent",text)))
            {
               ResourceManager.m_rosterSeriesIconSvg[statsName] = text;
               try
               {
                  GameLog.write("[ResourceManager] Loaded series_icon.svg for " + statsName);
               }
               catch(logErr:*)
               {
               }
               return true;
            }
         }
         catch(err:*)
         {
            delete s_seriesIconPending[statsName];
            try
            {
               GameLog.write("[ResourceManager] series_icon.svg read failed for " + statsName + ": " + err);
            }
            catch(logErr:*)
            {
            }
         }
         return false;
      }

      private static var s_infoJsonCache:Object = {};

      private static function readInfoJsonCached(packFolder:File) : Object
      {
         var key:String;
         var cached:*;
         var info:File;
         var stream:FileStream;
         var parsed:Object;
         if(!packFolder)
         {
            return null;
         }
         key = packFolder.nativePath;
         cached = s_infoJsonCache[key];
         if(cached !== undefined)
         {
            return cached as Object;
         }
         parsed = null;
         try
         {
            info = writableFile(packFolder.resolvePath("info.json")) || packFolder.resolvePath("info.json");
            if(info && info.exists)
            {
               stream = new FileStream();
               stream.open(info, FileMode.READ);
               parsed = JSON.parse(stream.readUTFBytes(stream.bytesAvailable)) as Object;
               stream.close();
            }
         }
         catch(infoErr:*)
         {
            parsed = null;
         }
         s_infoJsonCache[key] = parsed;
         return parsed;
      }

      /** info.json id when present (may be SWF linkage like diojx). */
      public static function readPackIdCached(packFolder:File) : String
      {
         var parsed:Object = readInfoJsonCached(packFolder);
         var id:String = null;
         if(parsed && parsed.id)
         {
            id = String(parsed.id).replace(/^\s+|\s+$/g,"");
            if(id)
            {
               return id;
            }
         }
         return "";
      }

      private static function infoIdFromFolder(packFolder:File) : String
      {
         var id:String = readPackIdCached(packFolder);
         return id ? id : null;
      }

      /**
       * Id that ModHost / soft-extract actually registered.
       * Prefer sanitized folder name when soft extract asked for that pack (Dio_Brando),
       * else a ResourceManager hit, else info.id.
       */
      private static function packIdFromFolder(packFolder:File) : String
      {
         var folderSan:String = null;
         var infoId:String = null;
         var pooled:Resource = null;
         if(!packFolder)
         {
            return null;
         }
         folderSan = packFolder.name.replace(/[^a-zA-Z0-9_]/g,"_");
         infoId = infoIdFromFolder(packFolder);
         try
         {
            if(ExpansionSoftExtract.active
               && (ExpansionSoftExtract.wantsCharacter(folderSan)
                  || ExpansionSoftExtract.wantsCharacter(packFolder.name)))
            {
               return folderSan;
            }
         }
         catch(softErr:*)
         {
         }
         try
         {
            if(folderSan)
            {
               pooled = ResourceManager.getResourceByID(folderSan,false);
               if(pooled)
               {
                  return folderSan;
               }
            }
            if(infoId)
            {
               pooled = ResourceManager.getResourceByID(infoId,false);
               if(pooled)
               {
                  return infoId;
               }
            }
         }
         catch(resErr:*)
         {
         }
         return folderSan || infoId;
      }

      private static function packHasSeriesIconPng(folder:File) : Boolean
      {
         var png:File = null;
         var stream:FileStream = null;
         var b0:int = 0;
         var b1:int = 0;
         if(!folder)
         {
            return false;
         }
         png = folder.resolvePath("assets/series_icon.png");
         if(!png.exists)
         {
            png = folder.resolvePath("series_icon.png");
         }
         if(!png.exists || png.size < 8)
         {
            return false;
         }
         try
         {
            stream = new FileStream();
            stream.open(png,FileMode.READ);
            b0 = stream.readUnsignedByte();
            b1 = stream.readUnsignedByte();
            stream.close();
            return b0 == 0x89 && b1 == 0x50;
         }
         catch(err:*)
         {
         }
         return false;
      }

      private static function resolveSeriesIconPng(file:File) : File
      {
         var name:String = null;
         var parent:File = null;
         var cand:File = null;
         if(!file)
         {
            return null;
         }
         name = String(file.name || "").toLowerCase();
         if(name == "series_icon.png" && file.exists)
         {
            return writableFile(file) || file;
         }
         parent = file.parent;
         if(!parent)
         {
            return null;
         }
         cand = parent.resolvePath("series_icon.png");
         if(Boolean(cand) && cand.exists)
         {
            return writableFile(cand) || cand;
         }
         if(parent.name == "assets")
         {
            return null;
         }
         cand = parent.resolvePath("assets/series_icon.png");
         if(Boolean(cand) && cand.exists)
         {
            return writableFile(cand) || cand;
         }
         return null;
      }

      private static var s_seriesIconPending:Object = {};

      public static function loadRosterSeriesIconPng(statsName:String, file:File) : Boolean
      {
         var src:File = null;
         var stream:FileStream = null;
         var bytes:ByteArray = null;
         var loader:Loader = null;
         var head:String = null;
         if(!statsName || !file)
         {
            return false;
         }
         if(Boolean(ResourceManager.m_rosterSeriesIconBlit[statsName]) || Boolean(s_seriesIconPending[statsName]))
         {
            return true;
         }
         try
         {
            src = writableFile(file) || file;
            if(!src.exists)
            {
               return false;
            }
            stream = new FileStream();
            stream.open(src,FileMode.READ);
            bytes = new ByteArray();
            stream.readBytes(bytes);
            stream.close();
            if(!bytes || bytes.length < 8)
            {
               return false;
            }
            // Misnamed .png that is still SVG text — fall through to svg loader.
            bytes.position = 0;
            head = bytes.readUTFBytes(Math.min(64,bytes.length));
            bytes.position = 0;
            if(Boolean(head) && head.indexOf("<svg") >= 0)
            {
               return false;
            }
            if((bytes[0] & 0xff) != 0x89 || bytes[1] != 0x50)
            {
               return false;
            }
            s_seriesIconPending[statsName] = true;
            loader = new Loader();
            loader.contentLoaderInfo.addEventListener(Event.COMPLETE,function(e:Event):void
            {
               var content:* = null;
               var bd:BitmapData = null;
               delete s_seriesIconPending[statsName];
               try
               {
                  content = e.target.content;
                  if(content is Bitmap)
                  {
                     bd = (content as Bitmap).bitmapData;
                     if(Boolean(bd))
                     {
                        ResourceManager.m_rosterSeriesIconBlit[statsName] = {
                           "bd":bd.clone(),
                           "x":0,
                           "y":0,
                           "scale":1 / VectorIconSvg.ICON_SCALE
                        };
                     }
                  }
               }
               catch(doneErr:*)
               {
               }
            });
            loader.loadBytes(bytes);
            return true;
         }
         catch(err:*)
         {
            delete s_seriesIconPending[statsName];
            try
            {
               GameLog.write("[ResourceManager] series_icon.png read failed for " + statsName + ": " + err);
            }
            catch(logErr:*)
            {
            }
         }
         return false;
      }

      private static function readSeriesIconFromInfo(folder:File) : String
      {
         var parsed:Object = readInfoJsonCached(folder);
         var name:String = parsed ? String(parsed.seriesIcon || "") : "";
         if(Boolean(name) && name != "null" && name != "undefined")
         {
            return name;
         }
         return null;
      }

      public static function writeExpansionCssSidecars(res:Resource, stats:CharacterData, svg:String) : void
      {
         var folder:File = null;
         var dest:File = null;
         var metaFile:File = null;
         var stream:FileStream = null;
         var payload:Object = null;
         var existing:Object = null;
         var id:String = "?";
         try
         {
         id = res ? String(res.ID) : "?";
         folder = expansionPackFolder(res);
         if(!folder)
         {
            return;
         }
         dest = writableFile(folder);
         if(!dest)
         {
            return;
         }
         // Merge into info.json only when Stats is alive — PNG write still runs on #1009.
         if(Boolean(stats))
         {
         existing = null;
         try
         {
            metaFile = dest.resolvePath("info.json");
            if(Boolean(metaFile.exists))
            {
               stream = new FileStream();
               stream.open(metaFile,FileMode.READ);
               existing = JSON.parse(stream.readUTFBytes(stream.bytesAvailable)) as Object;
               stream.close();
            }
         }
         catch(readMeta:*)
         {
            existing = null;
         }
         if(!existing)
         {
            try
            {
               metaFile = dest.resolvePath("css_meta.json");
               if(Boolean(metaFile.exists))
               {
                  stream = new FileStream();
                  stream.open(metaFile,FileMode.READ);
                  existing = JSON.parse(stream.readUTFBytes(stream.bytesAvailable)) as Object;
                  stream.close();
               }
            }
            catch(legacyMeta:*)
            {
               existing = null;
            }
         }
         payload = existing ? existing : {};
         if(payload.displayName)
         {
            if(!payload.name)
            {
               payload.name = payload.displayName;
            }
            delete payload.displayName;
         }
         if(!payload.name)
         {
            payload.name = Boolean(stats.DisplayName) ? stats.DisplayName : res.ID;
         }
         if(!payload.seriesIcon && Boolean(stats.SeriesIcon))
         {
            payload.seriesIcon = stats.SeriesIcon;
         }
         if(!payload.id)
         {
            payload.id = res.ID;
         }
         if(payload.enabled == null)
         {
            payload.enabled = true;
         }
         if(!payload.type)
         {
            payload.type = "Character";
         }
         try
         {
            metaFile = dest.resolvePath("info.json");
            stream = new FileStream();
            stream.open(metaFile,FileMode.WRITE);
            stream.writeUTFBytes(JSON.stringify(payload));
            stream.close();
            GameLog.write("[ResourceManager] Wrote " + metaFile.nativePath);
         }
         catch(metaErr:*)
         {
            GameLog.write("[ResourceManager] info.json write failed for " + res.ID + ": " + metaErr);
         }
         try
         {
            metaFile = dest.resolvePath("css_meta.json");
            if(Boolean(metaFile.exists))
            {
               metaFile.deleteFile();
               GameLog.write("[ResourceManager] Removed css_meta.json for " + res.ID);
            }
         }
         catch(delMeta:*)
         {
         }
         }
         writeSeriesIconPng(dest,String(res.ID),svg);
         }
         catch(sidecarErr:*)
         {
            try
            {
               GameLog.write("[ResourceManager] css sidecar id=" + id + " err=" + sidecarErr);
            }
            catch(logErr:*)
            {
            }
         }
      }

      private static function writeSeriesIconPng(dest:File, packId:String, svg:String) : void
      {
         var blit:Object = null;
         var assets:File = null;
         var pngFile:File = null;
         var svgFile:File = null;
         var stream:FileStream = null;
         var bytes:ByteArray = null;
         var enc:Class = null;
         if(!dest || !packId)
         {
            return;
         }
         // svg retained for API compatibility with writeExpansionCssSidecars callers.
         if(svg)
         {
         }
         blit = ResourceManager.m_rosterSeriesIconBlit[packId];
         if(!(Boolean(blit) && Boolean(blit.bd)) && Boolean(svg))
         {
            // Path SVG captured without blit — rasterize via toMovieClip.
            try
            {
               var mc:MovieClip = null;
               var capturedSvg:Object = null;
               mc = ExpansionPortraitResources.vectorIcon("toMovieClip",svg) as MovieClip;
               if(Boolean(mc))
               {
                  capturedSvg = ExpansionPortraitResources.vectorIcon("captureIcon",mc);
                  if(Boolean(capturedSvg) && Boolean(capturedSvg.blit) && Boolean(capturedSvg.blit.bd))
                  {
                     blit = capturedSvg.blit;
                     ResourceManager.m_rosterSeriesIconBlit[packId] = blit;
                  }
               }
            }
            catch(svgBlitErr:*)
            {
               blit = null;
            }
         }
         if(!(Boolean(blit) && Boolean(blit.bd)))
         {
            GameLog.write("[ResourceManager] series_icon.png skip id=" + packId + " via=noblit");
            return;
         }
         try
         {
            assets = writableFile(dest.resolvePath("assets")) || dest.resolvePath("assets");
            if(!assets.exists)
            {
               assets.createDirectory();
            }
            pngFile = writableFile(assets.resolvePath("series_icon.png")) || assets.resolvePath("series_icon.png");
            enc = EngineRefs.cls("com.adobe.images.PNGEncoder") as Class;
            if(!enc)
            {
               return;
            }
            bytes = enc["encode"](blit.bd) as ByteArray;
            if(!bytes)
            {
               return;
            }
            stream = new FileStream();
            stream.open(pngFile,FileMode.WRITE);
            stream.writeBytes(bytes);
            stream.close();
            GameLog.write("[ResourceManager] Wrote " + pngFile.nativePath);
         }
         catch(pngErr:*)
         {
            GameLog.write("[ResourceManager] series_icon.png write failed for " + packId + ": " + pngErr);
            return;
         }
         // Drop legacy SVG (root + assets).
         try
         {
            svgFile = dest.resolvePath("series_icon.svg");
            if(Boolean(svgFile) && svgFile.exists)
            {
               svgFile.deleteFile();
            }
         }
         catch(del0:*)
         {
         }
         try
         {
            svgFile = dest.resolvePath("assets/series_icon.svg");
            if(Boolean(svgFile) && svgFile.exists)
            {
               svgFile.deleteFile();
            }
         }
         catch(del1:*)
         {
         }
      }

      public static function captureAndDisposeExpansionCss(res:Resource) : void
      {
         var stats:CharacterData = null;
         var iconName:String = null;
         var iconClass:Class = null;
         var icon:DisplayObject = null;
         var captured:Object = null;
         var domain:* = undefined;
         var id:String = "?";
         var packFolder:File = null;
         var iconVia:String = null;
         if(!res)
         {
            return;
         }
         try
         {
            id = String(res.ID);
         }
         catch(idErr:*)
         {
         }
         try
         {
            if(res.Loaded)
            {
               ResourceManager.validateResource(res);
            }
         }
         catch(valErr:*)
         {
         }
         try
         {
            stats = Stats.getStats(res.ID,-1);
         }
         catch(statsErr:*)
         {
            stats = null;
            GameLog.write("[ResourceManager] expansion stats skip id=" + res.ID + " err=" + statsErr);
         }
         try
         {
         packFolder = expansionPackFolder(res);
         iconVia = "stats";
         iconName = Boolean(stats) && Boolean(stats.SeriesIcon) ? String(stats.SeriesIcon) : null;
         if(!iconName)
         {
            iconName = readSeriesIconFromInfo(packFolder);
            iconVia = "info";
         }
         // Force recapture when disk PNG is missing even if a stale blit sits in memory.
         if(Boolean(iconName && iconName != "smash_symbol") && Boolean(iconName != id)
            && (!ResourceManager.m_rosterSeriesIconBlit[id] || !packHasSeriesIconPng(packFolder)))
         {
            try
            {
               ResourceManager.m_rosterSeriesIconBlit[id] = null;
               if(Boolean(res.MC) && Boolean(res.MC.loaderInfo) && Boolean(res.MC.loaderInfo.applicationDomain))
               {
                  domain = res.MC.loaderInfo.applicationDomain;
                  try
                  {
                     if(Boolean(domain.hasDefinition(iconName)))
                     {
                        iconClass = domain.getDefinition(iconName) as Class;
                     }
                  }
                  catch(defErr:*)
                  {
                  }
               }
               if(!iconClass)
               {
                  iconClass = ResourceManager.getLibraryClass(iconName);
               }
               if(Boolean(iconClass))
               {
                  icon = new iconClass() as DisplayObject;
               }
               if(Boolean(icon))
               {
                  captured = ExpansionPortraitResources.vectorIcon("captureIcon",icon);
                  if(Boolean(captured) && Boolean(captured.blit) && Boolean(captured.blit.bd))
                  {
                     ResourceManager.m_rosterSeriesIconBlit[res.ID] = captured.blit;
                     if(Boolean(captured.svg) && Boolean(ExpansionPortraitResources.vectorIcon("hasVisibleContent",captured.svg)))
                     {
                        ResourceManager.m_rosterSeriesIconSvg[res.ID] = captured.svg;
                     }
                     GameLog.write("[ResourceManager] series_icon capture id=" + id + " via=blit src=" + iconVia);
                  }
                  else if(Boolean(captured) && Boolean(captured.svg) && Boolean(ExpansionPortraitResources.vectorIcon("hasVisibleContent",captured.svg)))
                  {
                     ResourceManager.m_rosterSeriesIconSvg[res.ID] = captured.svg;
                     GameLog.write("[ResourceManager] series_icon capture id=" + id + " via=svg-only src=" + iconVia);
                  }
                  else
                  {
                     GameLog.write("[ResourceManager] series_icon capture id=" + id + " via=empty src=" + iconVia);
                  }
               }
               else
               {
                  GameLog.write("[ResourceManager] series_icon capture id=" + id + " via=nolib icon=" + iconName + " src=" + iconVia);
               }
            }
            catch(snapErr:*)
            {
               GameLog.write("[ResourceManager] series icon capture failed for " + res.ID + ": " + snapErr);
            }
         }
         else if(!iconName)
         {
            GameLog.write("[ResourceManager] series_icon capture id=" + id + " via=noicon");
         }
         writeExpansionCssSidecars(res,stats,String(ResourceManager.m_rosterSeriesIconSvg[id] || ""));
         try
         {
            ExpansionSelectFromHead.ensureDisplayName(res);
         }
         catch(dnBootErr:*)
         {
            GameLog.write("[real_expansions] displayName err id=" + id + " " + dnBootErr);
         }
         try
         {
            ExpansionCostumeResources.ensureLoadedForPack(id);
         }
         catch(cosBootErr:*)
         {
            GameLog.write("[real_expansions] costumes load err id=" + id + " " + cosBootErr);
         }
         try
         {
            ExpansionSelectFromHead.ensureFromResource(res);
         }
         catch(selectHeadErr:*)
         {
            GameLog.write("[real_expansions] select_from_head err id=" + id + " " + selectHeadErr);
         }
         try
         {
            if(ExpansionSoftExtract.active)
            {
               ExpansionSoftExtract.noteCharItem(id);
            }
         }
         catch(softDoneErr:*)
         {
         }
         try
         {
            ExpansionSelectFromHead.ensureHueCostumesBackfill(res);
         }
         catch(hueErr:*)
         {
            GameLog.write("[real_expansions] costumes hue err id=" + id + " " + hueErr);
         }
         try
         {
            ExpansionTrophyStand.bakeIfMissing(id);
         }
         catch(trophyBakeErr:*)
         {
            GameLog.write("[real_expansions] trophy bake err id=" + id + " " + trophyBakeErr);
         }
         try
         {
            GameLog.write("[ResourceManager] dispose before id=" + id + " loaded=" + (res.Loaded ? "1" : "0") + " mc=" + (Boolean(res.MC) ? "1" : "0") + " err=" + (res.HasError ? "1" : "0"));
         }
         catch(dispLogErr:*)
         {
         }
         if(res.Loaded || Boolean(res.MC))
         {
            // Resource.unload must release CHARACTER_EXPANSION (new Loader) so
            // versus loadBytes is not aimed at a dead domain.
            ResourceManager.unloadResource(res);
            try
            {
               if(res.Loaded)
               {
                  res.unload();
               }
            }
            catch(unloadErr:*)
            {
            }
            try
            {
               res.Loaded = false;
            }
            catch(loadedErr:*)
            {
            }
            GameLog.write("[ResourceManager] Disposed expansion fighter after CSS capture: " + id);
         }
         }
         catch(capErr:*)
         {
            try
            {
               GameLog.write("[ResourceManager] css capture id=" + id + " err=" + capErr);
            }
            catch(logErr:*)
            {
            }
         }
      }

      public static function hydrateAndExtractExpansionCss(onDone:Function) : void
      {
         var needSwf:Array = null;
         var pendingDecodes:int = 0;
         var swfPhaseDone:Boolean = false;
         var finished:Boolean = false;
         var userDone:Function = onDone;
         needSwf = null;
         pendingDecodes = 0;
         swfPhaseDone = false;
         finished = false;
         needSwf = null;
         pendingDecodes = 0;
         swfPhaseDone = false;
         finished = false;
         needSwf = null;
         pendingDecodes = 0;
         swfPhaseDone = false;
         finished = false;
         var i:int = 0;
         var res:Resource = null;
         var file:String = null;
         var folder:File = null;
         var svgFile:File = null;
         needSwf = null;
         var afterSwf:Function = null;
         pendingDecodes = 0;
         swfPhaseDone = false;
         finished = false;
         var maybeFinish:Function = null;
         var queueSvgDecode:Function = null;
         needSwf = [];
         pendingDecodes = 0;
         swfPhaseDone = false;
         finished = false;
         onDone = function():void
         {
            if(ExpansionSoftExtract.active)
            {
               try
               {
                  // Stages-only: skip win-stamp scan — go straight to match shots.
                  if(ExpansionSoftExtract.stagesOnly || ExpansionSoftExtract.characterCount < 1)
                  {
                     bootSelectLog("soft extract stages-only");
                     try
                     {
                        EngineRefs.gameLog("[soft_extract] stages-only");
                     }
                     catch(softOnlyLog:*)
                     {
                     }
                     ExpansionSoftExtract.noteCharsDone();
                     ExpansionStagePreviewCapture.startExtract(null, ExpansionSoftExtract.stageIds);
                  }
                  else
                  {
                     // noteCharsDone after win shots — empty stage lists would exit soft extract early.
                     try
                     {
                        ExpansionWinStamp.startExtract(function():void
                        {
                           ExpansionSoftExtract.noteCharsDone();
                           ExpansionStagePreviewCapture.startExtract(null, ExpansionSoftExtract.stageIds);
                        });
                     }
                     catch(winErr:*)
                     {
                        bootSelectLog("win stamp err " + winErr);
                        ExpansionSoftExtract.noteCharsDone();
                        ExpansionStagePreviewCapture.startExtract(null, ExpansionSoftExtract.stageIds);
                     }
                  }
               }
               catch(softAfterErr:*)
               {
                  bootSelectLog("soft extract after hydrate err " + softAfterErr);
                  ExpansionSoftExtract.noteStagesDone();
               }
            }
            else
            {
               // Same order as soft extract: PA on disk first, then classic/allstar + trophy.
               try
               {
                  ExpansionWinStamp.stampFromBootFlag();
               }
               catch(winBootErr:*)
               {
                  bootSelectLog("win stamp boot err " + winBootErr);
               }
               try
               {
                  ExpansionTrophyStand.bakeAllMissingFromBoot();
               }
               catch(trophyBootErr:*)
               {
                  bootSelectLog("trophy bake boot err " + trophyBootErr);
               }
            }
            if(userDone != null)
            {
               userDone();
            }
         };
         maybeFinish = function():void
         {
            if(finished)
            {
               return;
            }
            if(!swfPhaseDone)
            {
               return;
            }
            finished = true;
            if(onDone != null)
            {
               onDone();
            }
         };
         queueSvgDecode = function(id:String):void
         {
            var text:String = null;
            text = String(ResourceManager.m_rosterSeriesIconSvg[id] || "");
            if(!ExpansionPortraitResources.vectorIcon("hasEmbeddedImage",text))
            {
               return;
            }
            ++pendingDecodes;
            ExpansionPortraitResources.vectorIcon("decodeFirstImage",text,function(blit:Object):void
            {
               if(Boolean(blit))
               {
                  ResourceManager.m_rosterSeriesIconBlit[id] = blit;
               }
               --pendingDecodes;
               maybeFinish();
            });
         };
         // Soft extract: job character ids only (may load fighter SWFs to bake stamps).
         // Play: stamp-only — never queue fighter SWFs or mass-scan folders for CSS.
         if(ExpansionSoftExtract.active || ExpansionSoftExtract.hasCharacterFilter())
         {
            queueExtractCharacters(needSwf);
         }
         else
         {
            bootSelectLog("select_from_head play skip-swf via=stamp-only");
         }
         afterSwf = function():void
         {
            bootSelectLog("select_from_head load done n=" + needSwf.length);
            swfPhaseDone = true;
            maybeFinish();
         };
         if(needSwf.length == 0)
         {
            bootSelectLog("select_from_head queue empty");
            swfPhaseDone = true;
            maybeFinish();
            return;
         }
         bootSelectLog("select_from_head ensure n=" + needSwf.length + " ids=" + needSwf.join(","));
         try
         {
            ExpansionSoftExtract.noteCharQueue(needSwf.length);
         }
         catch(qProg:*)
         {
         }
         // One fighter at a time: ensure → stamp → unload. A full-list ensure OOMs
         // soft extract (Error #1000) when Check install folder queues dozens of packs.
         loadExtractCharsOneByOne(needSwf,0,afterSwf);
      }

      /** Job id Black_Len is not the resource. Load info.json id len so the stamp runs during install. */
      private static function resolveExtractResourceId(id:String) : String
      {
         var root:File = null;
         var listing:Array = null;
         var i:int = 0;
         var folder:File = null;
         var san:String = null;
         var infoId:String = null;
         var pooled:Resource = null;
         if(!id)
         {
            return id;
         }
         try
         {
            pooled = ResourceManager.getResourceByID(id,false);
            if(pooled)
            {
               return id;
            }
         }
         catch(hitErr:*)
         {
         }
         try
         {
            root = File.applicationDirectory.resolvePath("expansions/character");
            if(!root || !root.exists)
            {
               return id;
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
               san = folder.name.replace(/[^a-zA-Z0-9_]/g,"_");
               if(san != id && folder.name != id)
               {
                  continue;
               }
               infoId = infoIdFromFolder(folder);
               if(!infoId || infoId == id)
               {
                  return id;
               }
               pooled = ResourceManager.getResourceByID(infoId,false);
               if(pooled)
               {
                  bootSelectLog("select_from_head id " + id + " -> " + infoId);
                  return infoId;
               }
            }
         }
         catch(resolveErr:*)
         {
         }
         return id;
      }

      private static function loadExtractCharsOneByOne(ids:Array, index:int, onAllDone:Function, seen:Object = null) : void
      {
         var id:String = null;
         var loaded:Resource = null;
         var next:Function = null;
         if(!seen)
         {
            seen = {};
         }
         if(!ids || index >= ids.length)
         {
            if(onAllDone != null)
            {
               onAllDone();
            }
            return;
         }
         id = resolveExtractResourceId(String(ids[index] || ""));
         if(!id)
         {
            loadExtractCharsOneByOne(ids,index + 1,onAllDone,seen);
            return;
         }
         // Mega_Man and Megaman_X both resolve to megamanx. The second ensure reloads
         // the SWF after unload while its classes are still in the player and the import sits there.
         if(Boolean(seen[id]))
         {
            bootSelectLog("select_from_head skip reload id=" + id);
            loadExtractCharsOneByOne(ids,index + 1,onAllDone,seen);
            return;
         }
         seen[id] = true;
         next = function():void
         {
            loaded = ResourceManager.getResourceByID(id,false);
            if(Boolean(loaded))
            {
               captureAndDisposeExpansionCss(loaded);
            }
            else
            {
               bootSelectLog("select_from_head miss id=" + id);
            }
            loadExtractCharsOneByOne(ids,index + 1,onAllDone,seen);
         };
         bootSelectLog("select_from_head ensure batch id=" + id + " i=" + index + "/" + ids.length);
         try
         {
            ExpansionSoftExtract.report("characters",index,ids.length,id);
         }
         catch(progErr:*)
         {
         }
         ModHost.ensureResourcesLoaded([id],next,next);
      }

      private static function queueExtractCharacters(needSwf:Array):void
      {
         var root:File;
         var listing:Array;
         var fi:int;
         var packFolder:File;
         var pid:String;
         var pooled:Resource;
         if(!needSwf)
         {
            return;
         }
         try
         {
            ExpansionSoftExtract.report("characters", 0, 0, "scanning…");
         }
         catch(softBootErr:*)
         {
         }
         try
         {
            root = File.applicationDirectory.resolvePath("expansions/character");
            if(!root || !root.exists)
            {
               return;
            }
            listing = root.getDirectoryListing();
            fi = 0;
            while(fi < listing.length)
            {
               packFolder = listing[fi] as File;
               fi++;
               if(!packFolder || !packFolder.isDirectory || packFolder.name.charAt(0) == "_")
               {
                  continue;
               }
               pid = packIdFromFolder(packFolder);
               if(!pid || (!ExpansionSoftExtract.wantsCharacter(pid) && !ExpansionSoftExtract.wantsCharacter(packFolder.name)))
               {
                  continue;
               }
               if(ExpansionSelectFromHead.hasStamp(pid))
               {
                  continue;
               }
               pooled = ResourceManager.getResourceByID(pid,false);
               if(!pooled)
               {
                  pooled = ResourceManager.getResourceByID(packFolder.name,false);
               }
               bootSelectLog("select_from_head queue id=" + pid + " via=extract");
               // Progress ticks in captureAndDisposeExpansionCss after bake — not here (queue race).
               if(Boolean(pooled) && pooled.Loaded)
               {
                  captureAndDisposeExpansionCss(pooled);
               }
               else if(needSwf.indexOf(pid) < 0)
               {
                  needSwf.push(pid);
               }
            }
         }
         catch(extractScanErr:*)
         {
            bootSelectLog("select_from_head extract-scan err " + extractScanErr);
         }
      }

      private static function bootSelectLog(msg:String):void
      {
         var line:String;
         var MH:Class;
         line = "[real_expansions] " + msg;
         try
         {
            MH = EngineRefs.ssf2("modhost.ModHost") as Class;
            if(MH && MH["appendGameLog"])
            {
               MH["appendGameLog"](line);
               return;
            }
         }
         catch(hostErr:*)
         {
         }
         try
         {
            GameLog.write(line);
         }
         catch(logErr:*)
         {
            trace(line);
         }
      }

      private static function isExpansionCharacterRes(res:Resource):Boolean
      {
         var t:*;
         if(!res)
         {
            return false;
         }
         try
         {
            t = res.Type;
            if(t == Resource.CHARACTER)
            {
               return true;
            }
         }
         catch(charErr:*)
         {
         }
         try
         {
            if(Resource["CHARACTER_EXPANSION"] != null && res.Type == Resource["CHARACTER_EXPANSION"])
            {
               return true;
            }
         }
         catch(expErr:*)
         {
         }
         return false;
      }

      /** Queue every expansions/character pack that still needs select_from_head. */
      private static function queueStampMissingFromDisk(needSwf:Array):void
      {
         var root:File;
         var listing:Array;
         var fi:int;
         var packFolder:File;
         var pid:String;
         var pooled:Resource;
         if(!needSwf)
         {
            return;
         }
         try
         {
            root = File.applicationDirectory.resolvePath("expansions/character");
            if(!root || !root.exists)
            {
               bootSelectLog("select_from_head scan skip reason=no-root");
               return;
            }
            listing = root.getDirectoryListing();
            fi = 0;
            while(fi < listing.length)
            {
               packFolder = listing[fi] as File;
               if(packFolder && packFolder.isDirectory && packFolder.name.charAt(0) != "_")
               {
                  pid = packIdFromFolder(packFolder);
                  if(pid && needSwf.indexOf(pid) < 0
                     && !ExpansionSelectFromHead.hasStamp(pid))
                  {
                     pooled = ResourceManager.getResourceByID(pid,false);
                     bootSelectLog("select_from_head queue id=" + pid + " via=scan");
                     if(Boolean(pooled) && pooled.Loaded)
                     {
                        captureAndDisposeExpansionCss(pooled);
                     }
                     else
                     {
                        needSwf.push(pid);
                     }
                  }
               }
               fi++;
            }
         }
         catch(packScanErr:*)
         {
            bootSelectLog("select_from_head scan err " + packScanErr);
         }
      }

      /**
       * Queue packs that already have a select stamp but still need costumes.json
       * (beta or 0.9b — ensureHueCostumesBackfill writes AdjustColor slots for both).
       */
      private static function queueHueCostumeMissingFromDisk(needSwf:Array):void
      {
         var root:File;
         var listing:Array;
         var fi:int;
         var packFolder:File;
         var pid:String;
         var pooled:Resource;
         if(!needSwf)
         {
            return;
         }
         try
         {
            root = File.applicationDirectory.resolvePath("expansions/character");
            if(!root || !root.exists)
            {
               return;
            }
            listing = root.getDirectoryListing();
            fi = 0;
            while(fi < listing.length)
            {
               packFolder = listing[fi] as File;
               if(packFolder && packFolder.isDirectory && packFolder.name.charAt(0) != "_")
               {
                  pid = packIdFromFolder(packFolder);
                  if(pid && ExpansionSelectFromHead.needsHueCostumes(pid) && needSwf.indexOf(pid) < 0)
                  {
                     pooled = ResourceManager.getResourceByID(pid,false);
                     bootSelectLog("select_from_head queue id=" + pid + " via=hue");
                     if(Boolean(pooled) && pooled.Loaded)
                     {
                        try
                        {
                           ExpansionSelectFromHead.ensureHueCostumesBackfill(pooled);
                        }
                        catch(hueNowErr:*)
                        {
                        }
                        if(ExpansionSelectFromHead.needsHueCostumes(pid))
                        {
                           needSwf.push(pid);
                        }
                     }
                     else
                     {
                        needSwf.push(pid);
                     }
                  }
               }
               fi++;
            }
         }
         catch(hueScanErr:*)
         {
            bootSelectLog("select_from_head hue-scan err " + hueScanErr);
         }
      }

      /** Drop CHARACTER_EXPANSION ids from CSS rows so boot menu construct stays responsive. */
      private static function shrinkCssRowsToStockForBoot() : void
      {
         var meta:Object = null;
         var rows:Array = null;
         var flat:Array = null;
         var kept:Array = null;
         var out:Array = null;
         var row:Array = null;
         var i:int = 0;
         var id:String = null;
         var res:Resource = null;
         var cols:int = 14;
         meta = ResourceManager.getResourceByID("mappings").getProp("metadata");
         if(!meta || !meta.character_select_screen || !(meta.character_select_screen.rows is Array))
         {
            return;
         }
         rows = meta.character_select_screen.rows as Array;
         flat = [];
         i = 0;
         while(i < rows.length)
         {
            if(rows[i] is Array)
            {
               flat = flat.concat(rows[i] as Array);
            }
            i++;
         }
         kept = [];
         i = 0;
         while(i < flat.length)
         {
            id = String(flat[i] || "");
            if(id == "random" || id == "cxp" || id == "xp")
            {
               kept.push(id);
            }
            else if(Boolean(id))
            {
               res = ResourceManager.getResourceByID(id,false);
               if(Boolean(res) && res.Type == Resource.CHARACTER)
               {
                  kept.push(id);
               }
            }
            i++;
         }
         out = [];
         row = [];
         i = 0;
         while(i < kept.length)
         {
            row.push(kept[i]);
            if(row.length >= cols)
            {
               out.push(row);
               row = [];
            }
            i++;
         }
         if(row.length > 0)
         {
            out.push(row);
         }
         if(out.length < 1)
         {
            return;
         }
         meta.character_select_screen.rows = out;
         GameLog.write("[sidecar_pump] boot css shrink flat=" + flat.length + " kept=" + kept.length);
      }

      public static function loadRealExpansionUiTemplates(onDone:Function = null) : void
      {
         var finish:Function = null;
         var afterUi:Function = null;
         if(ResourceManager.m_realExpansionUiLoadCallbacks != null)
         {
            if(onDone != null)
            {
               ResourceManager.m_realExpansionUiLoadCallbacks.push(onDone);
            }
            return;
         }
         ResourceManager.m_realExpansionUiLoadCallbacks = [];
         if(onDone != null)
         {
            ResourceManager.m_realExpansionUiLoadCallbacks.push(onDone);
         }
         finish = function():void
         {
            var cbs:Array = null;
            var ci:int = 0;
            var t0:int = 0;
            try
            {
               GameLog.write("[sidecar_pump] finish enter");
            }
            catch(logEnter:*)
            {
            }
            try
            {
               ExpansionCostumeResources.appendExpansionCostumes();
            }
            catch(appendErr:*)
            {
            }
            // Skip classic_mode ensure here — arm later on Classic entry. Sync ensure
            // still ran on the boot call stack before MenuController.init.
            cbs = ResourceManager.m_realExpansionUiLoadCallbacks;
            ResourceManager.m_realExpansionUiLoadCallbacks = null;
            /* MenuController.init → VS updateIcons getLibraryMC's every CSS row.
             * A 160-id expansion roster Not Responds for ~20s. Keep stock-only rows
             * for construct; css.prepareLoadRoster applySaved restores the full page. */
            try
            {
               shrinkCssRowsToStockForBoot();
            }
            catch(shrinkErr:*)
            {
               try
               {
                  GameLog.write("[sidecar_pump] boot css shrink err=" + shrinkErr);
               }
               catch(logShrink:*)
               {
               }
            }
            try
            {
               GameLog.write("[sidecar_pump] finish cbs n=" + (cbs ? cbs.length : 0));
            }
            catch(logCbs:*)
            {
            }
            t0 = getTimer();
            if(Boolean(cbs))
            {
               ci = 0;
               while(ci < cbs.length)
               {
                  try
                  {
                     if(cbs[ci] != null)
                     {
                        cbs[ci]();
                     }
                  }
                  catch(cbErr:*)
                  {
                  }
                  ci++;
               }
            }
            try
            {
               GameLog.write("[sidecar_pump] finish cbs done ms=" + (getTimer() - t0));
            }
            catch(logCbsDone:*)
            {
            }
         };
         afterUi = function():void
         {
            var soft:Boolean = false;
            try
            {
               GameLog.write("[sidecar_pump] afterUi enter");
            }
            catch(logAfter:*)
            {
            }
            try
            {
               soft = ExpansionSoftExtract.active;
            }
            catch(softErr:*)
            {
               soft = false;
            }
            ExpansionCostumeResources.loadRealExpansionCostumesSidecars();
            // Play: stamp-only — skip hydrate/select_from_head entirely (FMC/Sandbox model).
            // Soft extract still hydrates to bake missing stamps, after all mods (e.g. v09b) finish onBoot.
            if(soft)
            {
               var mh:Class = EngineRefs.ssf2("modhost.ModHost") as Class;
               if(mh && mh["areBootModsReady"] is Function && !mh["areBootModsReady"]() && mh["whenBootModsReady"] is Function)
               {
                  try
                  {
                     GameLog.write("[sidecar_pump] soft_extract wait for boot mods ready");
                  }
                  catch(logWait:*)
                  {
                  }
                  mh["whenBootModsReady"](function():void
                  {
                     hydrateAndExtractExpansionCss(finish);
                  });
                  return;
               }
               hydrateAndExtractExpansionCss(finish);
               return;
            }
            try
            {
               GameLog.write("[sidecar_pump] play boot via=stamp-only-fast");
            }
            catch(logFast:*)
            {
            }
            try
            {
               shrinkCssRowsToStockForBoot();
            }
            catch(shrinkFast:*)
            {
            }
            finish();
         };
         RealExpansionsMod.loadRealExpansionUi(afterUi);

      }
   }
}
