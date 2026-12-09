package com.mcleodgaming.ssf2.util
{
   import com.mcleodgaming.ssf2.*;
   import flash.display.Bitmap;
   import flash.display.BitmapData;
   import flash.display.Loader;
   import flash.display.MovieClip;
   import flash.display.PNGEncoderOptions;
   import flash.events.Event;
   import flash.events.IOErrorEvent;
   import flash.filesystem.File;
   import flash.filesystem.FileMode;
   import flash.filesystem.FileStream;
   import flash.geom.Point;
   import flash.geom.Rectangle;
   import flash.system.LoaderContext;
   import flash.utils.ByteArray;
   import flash.utils.getTimer;
   import flash.utils.setTimeout;
   import ssf2mm.shared.EngineRefs;

   /**
    * Folder PNG fallbacks for pack UI. Select/event prefer assets.swf (DefineText).
    */
   public class ExpansionFolderUi
   {
      private static var s_bd:Object = {};
      private static var s_loading:Object = {};
      /** Queued onDone while a slot is already openAsync/loadBytes. */
      private static var s_waiters:Object = {};

      private static const SLOT_FILES:Object = {
         "select": "select.png",
         "event": "select.png",
         "charselect": "charselect.png",
         // Portrait UIs share charselect.png; placement is info.json portraits.*.
         "cssp": "charselect.png",
         "classic": "charselect.png",
         "congrats": "charselect.png",
         "allstar": "charselect.png",
         "classic_trophy": "charselect.png",
         "allstar_congrats": "charselect.png",
         // Legacy fallbacks only (normalize deletes these when charselect exists).
         "select_src": "select_src.png",
         "icon": "icon.png",
         "stock": "stock.png",
         /** Padded face bust for 0.9b FS cutin — written after first match. */
         "fs_bust": "fs_bust.png",
         /** In-match Trophy Stand figure (or mid-taunt bake). */
         "trophy": "trophy.png"
      };

      // CSS applyCssIconScale uses icon_size/42 — select fallbacks must be 42×42 base.
      private static const SLOT_SIZE:Object = {
         "select": [42, 42],
         "cssp": [146, 140],
         "charselect": [134, 129],
         "icon": [48, 48],
         "stock": [32, 32],
         "event": [42, 42],
         "classic": [146, 140],
         "congrats": [146, 140],
         "allstar": [146, 140],
         "classic_trophy": [146, 140],
         "allstar_congrats": [146, 140]
      };

      public static function hasAssetsFolder(packId:String) : Boolean
      {
         var folder:File = packFolder(packId);
         return Boolean(folder) && folder.resolvePath("assets").exists;
      }

      /** Cache a slot bitmap (e.g. after select_from_head write). */
      public static function putBd(packId:String, slot:String, bd:BitmapData) : void
      {
         if(!packId || !slot || !bd)
         {
            return;
         }
         s_bd[cacheKey(packId, slot)] = bd;
      }

      /** Drop a cached slot so the next read reloads from disk (kept charselect). */
      public static function clearBd(packId:String, slot:String) : void
      {
         var key:String;
         var old:BitmapData;
         if(!packId || !slot)
         {
            return;
         }
         key = cacheKey(packId, slot);
         old = s_bd[key] as BitmapData;
         delete s_bd[key];
         if(old)
         {
            try
            {
               old.dispose();
            }
            catch(err:*)
            {
            }
         }
      }

      /** Read cached slot bitmap (select_from_head nameplate wrap). */
      public static function getBdPublic(packId:String, slot:String) : BitmapData
      {
         return getBd(packId, slot);
      }

      /** Cached slot, or sync-load from disk once. */
      public static function ensureBd(packId:String, slot:String) : BitmapData
      {
         var bd:BitmapData = getBd(packId, slot);
         if(Boolean(bd))
         {
            return bd;
         }
         return loadSlotSync(packId, slot);
      }

      /** Kick decode (or use cache) then run onDone — used so first CSS pick re-changePic when PA lands. */
      public static function whenSlotReady(packId:String, slot:String, onDone:Function) : void
      {
         ensureLoadingDone(packId, slot, onDone);
      }

      /** Full saved roster. A cap of 120 left CharMCHash short and the loading mask up. */

      /**
       * Kick select + charselect decode for CSS mapping-row pack ids (not every folder).
       * Does not block; chips/PA hit cache once COMPLETE fires.
       */
      public static function warmCssRoster(onDone:Function = null) : void
      {
         var ids:Array = null;
         var i:int = 0;
         var id:String = null;
         var n:int = 0;
         var cold:int = 0;
         ids = cssRosterPackIds();
         n = ids.length;
         i = 0;
         while(i < n)
         {
            id = String(ids[i]);
            if(warmCssSlots(id))
            {
               cold++;
            }
            i++;
         }
         if(cold > 0)
         {
            GameLog.write("[real_expansions] css warm n=" + cold);
         }
         if(onDone != null)
         {
            onDone();
         }
      }

      /** Kick select chip + player-box PA decode for one pack (async). True if any slot was cold. */
      public static function warmCssSlots(packId:String) : Boolean
      {
         var kicked:Boolean = false;
         if(!packId)
         {
            return false;
         }
         if(ensureLoading(packId, "select"))
         {
            kicked = true;
         }
         if(ensureLoading(packId, "charselect"))
         {
            kicked = true;
         }
         return kicked;
      }

      /**
       * Kick select PNG decode for mapping-row packs (cap 120).
       * loadSlotSync is not a true sync decode — returns cache only if already warm.
       */
      public static function warmCssRosterSync() : int
      {
         var ids:Array = null;
         var i:int = 0;
         var id:String = null;
         var n:int = 0;
         var got:int = 0;
         ids = cssRosterPackIds();
         n = ids.length;
         i = 0;
         while(i < n)
         {
            id = String(ids[i]);
            if(loadSlotSync(id, "select"))
            {
               got++;
            }
            i++;
         }
         GameLog.write("[real_expansions] css warm sync n=" + n + " got=" + got);
         return got;
      }

      private static var s_warmQueue:Array = null;
      private static var s_warmI:int = 0;
      private static var s_warmListening:Boolean = false;
      private static const WARM_BUDGET_MS:int = 8;

      /**
       * Page-first CSS stamp warm under an 8ms ENTER_FRAME budget.
       * Saved CSS row ids first (cssRosterPackIds), then remaining index ids.
       * Never opens fighter SWFs.
       */
      public static function warmCssRosterBudgeted() : void
      {
         var pageIds:Array = null;
         var rest:Array = null;
         var seen:Object = null;
         var i:int = 0;
         var id:String = null;
         var root:* = undefined;
         tryLoadSelectAtlas();
         pageIds = cssRosterPackIds();
         seen = {};
         s_warmQueue = [];
         i = 0;
         while(i < pageIds.length)
         {
            id = String(pageIds[i]);
            if(id && !seen[id] && !s_warmedIds[id])
            {
               seen[id] = true;
               s_warmQueue.push(id);
            }
            i++;
         }
         try
         {
            if(ExpansionRosterIndex.enabled())
            {
               rest = ExpansionRosterIndex.orderedIds();
               i = 0;
               while(i < rest.length)
               {
                  id = String(rest[i]);
                  if(id && !seen[id] && !s_warmedIds[id])
                  {
                     seen[id] = true;
                     s_warmQueue.push(id);
                  }
                  i++;
               }
            }
         }
         catch(idxErr:*)
         {
         }
         s_warmI = 0;
         if(s_warmQueue.length < 1)
         {
            return;
         }
         EngineRefs.gameLog("[real_expansions] css warm budget n=" + s_warmQueue.length
            + " page=" + pageIds.length + " budget=" + WARM_BUDGET_MS);
         if(s_warmListening)
         {
            return;
         }
         root = EngineRefs.Main ? EngineRefs.Main["Root"] : null;
         if(!root)
         {
            /* Kick first slice sync; rest when Root exists. */
            warmBudgetSlice();
            return;
         }
         root.addEventListener(Event.ENTER_FRAME, onWarmBudgetFrame, false, 0, true);
         s_warmListening = true;
      }

      private static function onWarmBudgetFrame(e:Event) : void
      {
         warmBudgetSlice();
         if(s_warmI >= s_warmQueue.length)
         {
            var root:* = EngineRefs.Main ? EngineRefs.Main["Root"] : null;
            if(root)
            {
               try
               {
                  root.removeEventListener(Event.ENTER_FRAME, onWarmBudgetFrame);
               }
               catch(rmErr:*)
               {
               }
            }
            s_warmListening = false;
            GameLog.write("[real_expansions] css warm budget done n=" + s_warmQueue.length);
            maybeSaveAtlasAfterDecode();
         }
      }

      private static var s_warmedIds:Object = {};

      private static const WARM_KICKS_PER_SLICE:int = 6;

      private static function warmBudgetSlice() : void
      {
         if(s_atlasLoading)
         {
            return;
         }
         var t0:int = getTimer();
         var id:String = null;
         var kicked:int = 0;
         /* Select chips only — charselect PA decode on CSS open flooded COMPLETE and Not Responded. */
         while(s_warmQueue && s_warmI < s_warmQueue.length && kicked < WARM_KICKS_PER_SLICE)
         {
            id = String(s_warmQueue[s_warmI]);
            s_warmI++;
            if(s_bd[cacheKey(id, "select")])
            {
               s_warmedIds[id] = true;
               continue;
            }
            s_warmedIds[id] = true;
            s_atlasDirty = true;
            if(ensureLoading(id, "select"))
            {
               kicked++;
            }
            if((getTimer() - t0) >= WARM_BUDGET_MS)
            {
               break;
            }
         }
      }

      /**
       * Hold the load bar: await cold select + charselect COMPLETE (cap 120).
       * Both must finish before Disclaimer — charselect-only kick leaked decode into the menu.
       */
      public static function warmCssRosterAwait(onDone:Function, onProgress:Function = null, timeoutMs:int = 12000) : void
      {
         var ids:Array = null;
         var i:int = 0;
         var id:String = null;
         var n:int = 0;
         var pending:int = 0;
         var kicked:int = 0;
         var finished:Boolean = false;
         var t0:int = getTimer();

         function finish() : void
         {
            if(finished)
            {
               return;
            }
            finished = true;
            GameLog.write("[real_expansions] css warm await n=" + n + " kicked=" + kicked + " ms=" + (getTimer() - t0));
            if(onDone != null)
            {
               onDone();
            }
         }

         function oneDone() : void
         {
            if(finished)
            {
               return;
            }
            pending--;
            if(onProgress != null && kicked > 0)
            {
               onProgress(100 * (1 - Number(pending) / Number(kicked)));
            }
            if(pending <= 0)
            {
               finish();
            }
         }

         function kickSlot(packId:String, slot:String) : void
         {
            if(getBd(packId, slot))
            {
               return;
            }
            if(!slotFileExists(packId, slot))
            {
               return;
            }
            pending++;
            kicked++;
            ensureLoadingDone(packId, slot, oneDone);
         }

         ids = cssRosterPackIds();
         n = ids.length;
         if(onProgress != null)
         {
            onProgress(0);
         }
         i = 0;
         while(i < n)
         {
            id = String(ids[i]);
            kickSlot(id, "select");
            kickSlot(id, "charselect");
            i++;
         }
         if(pending <= 0)
         {
            finish();
            return;
         }
         setTimeout(finish, timeoutMs);
      }

      /** True when assets/select.png (or slot file) exists for the pack. */
      private static function slotFileExists(packId:String, suffix:String) : Boolean
      {
         var folder:File = null;
         var file:File = null;
         var fileName:String = null;
         folder = packFolder(packId);
         if(!folder)
         {
            return false;
         }
         fileName = String(SLOT_FILES[suffix] || (suffix + ".png"));
         file = folder.resolvePath("assets/" + fileName);
         if((!file || !file.exists) && suffix == "charselect")
         {
            file = folder.resolvePath("assets/select_src.png");
         }
         return Boolean(file) && file.exists;
      }

      /** Call onDone when slot is cached, missing, or decode finishes. */
      private static function ensureLoadingDone(packId:String, suffix:String, onDone:Function) : void
      {
         var key:String = cacheKey(packId, suffix);
         var folder:File = null;
         var fileName:String = null;
         var file:File = null;
         if(s_bd[key])
         {
            if(onDone != null)
            {
               onDone();
            }
            return;
         }
         folder = packFolder(packId);
         if(!folder)
         {
            if(onDone != null)
            {
               onDone();
            }
            return;
         }
         fileName = String(SLOT_FILES[suffix] || (suffix + ".png"));
         file = folder.resolvePath("assets/" + fileName);
         if(!file.exists && suffix == "stock")
         {
            file = folder.resolvePath("stock.png");
         }
         if((!file || !file.exists) && suffix == "charselect")
         {
            file = folder.resolvePath("assets/select_src.png");
         }
         if(!file || !file.exists)
         {
            if(onDone != null)
            {
               onDone();
            }
            return;
         }
         loadSlot(packId, suffix, file, onDone);
      }

      private static function cssRosterPackIds() : Array
      {
         var out:Array = null;
         var rows:* = undefined;
         var flat:Array = null;
         var i:int = 0;
         var id:String = null;
         var seen:Object = null;
         var meta:* = undefined;
         out = [];
         seen = {};
         try
         {
            meta = ResourceManager.getResourceByID("mappings").getProp("metadata");
            if(!meta || !meta.character_select_screen || !meta.character_select_screen.rows)
            {
               return out;
            }
            rows = meta.character_select_screen.rows;
            flat = Utils.flatten(rows as Array);
            i = 0;
            while(i < flat.length)
            {
               id = String(flat[i]);
               if(id && id != "cxp" && id != "xp" && id != "random" && !seen[id] && Boolean(packFolder(id)))
               {
                  seen[id] = true;
                  out.push(id);
               }
               i++;
            }
         }
         catch(rosterErr:*)
         {
         }
         return out;
      }

      public static function preloadPack(packId:String, onDone:Function = null) : void
      {
         var folder:File = null;
         var assets:File = null;
         var keys:Array = null;
         var pending:int = 0;
         var i:int = 0;
         var slot:String = null;
         var fileName:String = null;
         var file:File = null;
         if(!packId)
         {
            if(onDone != null)
            {
               onDone();
            }
            return;
         }
         folder = packFolder(packId);
         if(!folder || !folder.exists)
         {
            if(onDone != null)
            {
               onDone();
            }
            return;
         }
         assets = folder.resolvePath("assets");
         if(!assets.exists)
         {
            if(onDone != null)
            {
               onDone();
            }
            return;
         }
         keys = [];
         for(slot in SLOT_FILES)
         {
            fileName = String(SLOT_FILES[slot]);
            file = assets.resolvePath(fileName);
            if(!file.exists && slot == "stock")
            {
               file = folder.resolvePath("stock.png");
            }
            /* Never preload select_src as stock — that poisons the stock cache. Stock temp loads in tryFolderAssetMC. */
            if(file.exists)
            {
               keys.push({slot:slot, file:file});
            }
         }
         if(keys.length == 0)
         {
            if(onDone != null)
            {
               onDone();
            }
            return;
         }
         pending = keys.length;
         for(i = 0; i < keys.length; i++)
         {
            loadSlot(packId, String(keys[i].slot), File(keys[i].file), function():void
            {
               pending--;
               if(pending <= 0 && onDone != null)
               {
                  onDone();
               }
            });
         }
      }

      public static function tryFolderAssetMC(packId:String, suffix:String) : MovieClip
      {
         var bd:BitmapData = null;
         var size:Array = null;
         var tw:Number = NaN;
         var th:Number = NaN;
         var mc:MovieClip = null;
         var via:String = null;
         if(!packId || !suffix)
         {
            return null;
         }
         bd = getBd(packId, suffix);
         via = String(SLOT_FILES[suffix] || (suffix + ".png"));
         if(!bd)
         {
            // Kick async load for next request; sync miss this frame.
            ensureLoading(packId, suffix);
            bd = getBd(packId, suffix);
         }
         /* PA slots may hold select_src interim — prefer real charselect once warm. */
         if(isPortraitPaSlot(suffix))
         {
            var paBd:BitmapData = getBd(packId, "charselect");
            if(paBd)
            {
               bd = paBd;
               via = "charselect.png";
            }
         }
         // Player-box PA: charselect.png first; select_src only when that file is absent.
         if(!bd && suffix == "charselect")
         {
            bd = loadSlotSync(packId, "charselect");
            if(bd)
            {
               via = "charselect.png";
            }
            else if(!folderHasCharselectPng(packId))
            {
               bd = loadSlotSync(packId, "select_src");
               if(bd)
               {
                  via = "select_src.png";
                  putBd(packId, "charselect", bd);
               }
            }
         }
         else if(!bd && suffix == "stock")
         {
            /* stock.png wins; else select_src as stock temp — never plated select.png. */
            if(folderHasStockPng(packId))
            {
               bd = loadSlotSync(packId, "stock");
               if(bd)
               {
                  via = "stock.png";
               }
            }
            else
            {
               bd = loadSlotSync(packId, "select_src");
               if(bd)
               {
                  via = "select_src.png (stock temp)";
                  /* Keep under stock_temp — do not poison stock.png cache. */
                  putBd(packId, "stock_temp", bd);
               }
            }
         }
         else if(bd && suffix == "stock" && !folderHasStockPng(packId))
         {
            /* Preload warmed select_src into stock slot — treat as temp. */
            via = "select_src.png (stock temp)";
         }
         else if(!bd && isPortraitPaSlot(suffix))
         {
            /* Classic map / All-Star / results share charselect — never plated select.png. */
            bd = getBd(packId, "charselect");
            if(!bd)
            {
               bd = loadSlotSync(packId, "charselect");
            }
            if(bd)
            {
               via = "charselect.png";
               putBd(packId, suffix, bd);
            }
            else if(!folderHasCharselectPng(packId))
            {
               bd = loadSlotSync(packId, "select_src");
               if(bd)
               {
                  via = "select_src.png";
                  putBd(packId, "charselect", bd);
                  putBd(packId, suffix, bd);
               }
            }
            else
            {
               /* charselect.png exists but still decoding — use warm select_src so map is not sad face. */
               bd = getBd(packId, "select_src");
               if(!bd)
               {
                  ensureLoading(packId, "select_src");
                  bd = getBd(packId, "select_src");
               }
               if(bd)
               {
                  via = "select_src.png (classic warm)";
                  putBd(packId, suffix, bd);
               }
            }
         }
         else if(!bd && suffix != "select" && suffix != "select_src" && suffix != "charselect" && suffix != "stock")
         {
            /* event may reuse the select chip; PA slots handled above. */
            if(suffix == "event")
            {
               bd = getBd(packId, "select");
               if(bd)
               {
                  via = "select.png";
               }
            }
         }
         if(!bd)
         {
            return null;
         }
         size = SLOT_SIZE[suffix] as Array;
         tw = size && size.length >= 2 ? Number(size[0]) : bd.width;
         th = size && size.length >= 2 ? Number(size[1]) : bd.height;
         if(suffix == "stock")
         {
            /* Match random_stock size; select_src stock temp cover-fits after opaque trim. */
            mc = ExpansionPortraitResources.wrapStockBitmapData(bd);
         }
         else
         {
            // Prefer assets.swf for select (DefineText). Folder fallback scales to CSS 42 base.
            mc = ExpansionPortraitResources.bitmapDataToFittedMC(bd, tw, th, ResourceManager.ALIGN_CENTER);
         }
         if(Boolean(mc))
         {
            if(suffix == "charselect")
            {
               ExpansionPortraitResources.placeCssPa(mc,packId);
            }
            /* classic / trophy: apply on wrap PA child after wrapClassicPortraitMC (updateCharPA parks root). */
            if(suffix != "classic" && suffix != "classic_trophy")
            {
               ExpansionPortraitLayout.applySlot(mc, packId, suffix);
            }
            if(ExpansionPortraitResources.shouldTraceUiLink(packId))
            {
               GameLog.write("[real_expansions] folder UI HIT " + packId + "_" + suffix + " via=assets/" + via);
               if(suffix == "select" || suffix == "charselect" || suffix == "event")
               {
                  logCssThumbBox(packId, suffix, mc);
               }
            }
         }
         return mc;
      }

      /** Second-pass CSS thumb debug — which surface is off-center (grid chip vs player PA). */
      private static function logCssThumbBox(packId:String, suffix:String, mc:MovieClip) : void
      {
         var b:Rectangle = null;
         var bmp:Bitmap = null;
         var bx:String = "-";
         if(!mc)
         {
            return;
         }
         try
         {
            b = mc.getBounds(mc);
         }
         catch(boundsErr:*)
         {
            b = null;
         }
         if(mc.numChildren > 0)
         {
            bmp = mc.getChildAt(0) as Bitmap;
         }
         if(Boolean(bmp))
         {
            bx = "bmp=" + (Math.round(bmp.x * 10) / 10) + "," + (Math.round(bmp.y * 10) / 10);
         }
         GameLog.write(
            "[real_expansions] css thumb id=" + packId
            + " slot=" + suffix
            + " box=" + (b ? (int(b.x) + "," + int(b.y) + "," + int(b.width) + "," + int(b.height)) : "na")
            + " xy=" + (Math.round(mc.x * 10) / 10) + "," + (Math.round(mc.y * 10) / 10)
            + " " + bx);
      }

      private static function wrapPixelPerfect(bd:BitmapData) : MovieClip
      {
         var wrap:MovieClip = null;
         var bmp:Bitmap = null;
         if(!bd)
         {
            return null;
         }
         wrap = new MovieClip();
         bmp = new Bitmap(bd.clone());
         bmp.smoothing = false;
         bmp.pixelSnapping = "always";
         bmp.x = -bd.width * 0.5;
         bmp.y = -bd.height * 0.5;
         wrap.addChild(bmp);
         return wrap;
      }

      private static var s_packFolderCache:Object = {};
      private static var s_packFolderIndexBuilt:Boolean = false;

      private static function packFolder(packId:String) : File
      {
         var mapped:String = null;
         var cached:* = undefined;
         var direct:File = null;
         var root:File = null;
         var kids:Array = null;
         var i:int = 0;
         var kid:File = null;
         var sanitized:String = null;
         if(!packId || ExpansionPickReadyRules.isVanillaRosterId(packId))
         {
            return null;
         }
         try
         {
            mapped = RealExpansionsMod.packFolderPath(packId);
            if(mapped)
            {
               return new File(mapped);
            }
         }
         catch(mapErr:*)
         {
         }
         cached = s_packFolderCache[packId];
         if(cached === false)
         {
            return null;
         }
         if(cached is File)
         {
            return cached as File;
         }
         try
         {
            direct = File.applicationDirectory.resolvePath("expansions/character/" + packId);
            if(direct && direct.exists)
            {
               s_packFolderCache[packId] = direct;
               return direct;
            }
            if(!s_packFolderIndexBuilt)
            {
               s_packFolderIndexBuilt = true;
               root = File.applicationDirectory.resolvePath("expansions/character");
               if(root && root.exists)
               {
                  kids = root.getDirectoryListing();
                  for(i = 0; i < kids.length; i++)
                  {
                     kid = kids[i] as File;
                     if(!kid || !kid.isDirectory || kid.name.charAt(0) == "_")
                     {
                        continue;
                     }
                     sanitized = kid.name.replace(/[^a-zA-Z0-9_]/g,"_");
                     if(sanitized && !(s_packFolderCache[sanitized] is File))
                     {
                        s_packFolderCache[sanitized] = kid;
                     }
                  }
               }
               cached = s_packFolderCache[packId];
               if(cached is File)
               {
                  return cached as File;
               }
            }
            s_packFolderCache[packId] = false;
            return null;
         }
         catch(err:*)
         {
         }
         s_packFolderCache[packId] = false;
         return null;
      }

      /** Classic map / All-Star / results / cssp — same PA file as charselect. */
      private static function isPortraitPaSlot(suffix:String) : Boolean
      {
         return suffix == "classic" || suffix == "classic_trophy" || suffix == "congrats"
            || suffix == "allstar" || suffix == "allstar_congrats" || suffix == "cssp";
      }

      /** True when assets/charselect.png exists (do not substitute select_src / assets.swf). */
      public static function folderHasCharselectPng(packId:String) : Boolean
      {
         var folder:File = null;
         var file:File = null;
         folder = packFolder(packId);
         if(!folder)
         {
            return false;
         }
         file = folder.resolvePath("assets/charselect.png");
         return Boolean(file) && file.exists;
      }

      /** True when assets/stock.png or root stock.png exists (select_src is stock temp only). */
      public static function folderHasStockPng(packId:String) : Boolean
      {
         var folder:File = null;
         var file:File = null;
         folder = packFolder(packId);
         if(!folder)
         {
            return false;
         }
         file = folder.resolvePath("assets/stock.png");
         if(Boolean(file) && file.exists)
         {
            return true;
         }
         file = folder.resolvePath("stock.png");
         return Boolean(file) && file.exists;
      }

      /** True when assets/select_src.png exists (HUD stock temp when stock.png is absent). */
      public static function folderHasSelectSrcPng(packId:String) : Boolean
      {
         var folder:File = null;
         var file:File = null;
         folder = packFolder(packId);
         if(!folder)
         {
            return false;
         }
         file = folder.resolvePath("assets/select_src.png");
         return Boolean(file) && file.exists;
      }

      private static function cacheKey(packId:String, slot:String) : String
      {
         return packId + "::" + slot;
      }

      private static function getBd(packId:String, slot:String) : BitmapData
      {
         var key:String = cacheKey(packId, slot);
         var bd:BitmapData = s_bd[key] as BitmapData;
         if(!bd)
         {
            return null;
         }
         // Disposed cache (e.g. win stamp wrongly freed it) → drop and reload from disk.
         try
         {
            if(bd.width < 1 || bd.height < 1)
            {
               delete s_bd[key];
               return null;
            }
         }
         catch(dispErr:*)
         {
            delete s_bd[key];
            return null;
         }
         return bd;
      }

      /** True when a decode was started (slot was cold). Skips disk when already cached/loading. */
      private static function ensureLoading(packId:String, suffix:String) : Boolean
      {
         var key:String = cacheKey(packId, suffix);
         var folder:File = null;
         var fileName:String = null;
         var file:File = null;
         if(getBd(packId, suffix) || s_loading[key])
         {
            return false;
         }
         folder = packFolder(packId);
         if(!folder)
         {
            return false;
         }
         fileName = String(SLOT_FILES[suffix] || (suffix + ".png"));
         file = folder.resolvePath("assets/" + fileName);
         if(!file.exists && suffix == "stock")
         {
            file = folder.resolvePath("stock.png");
         }
         /* Do not fall back to select_src here — that poisons the stock cache. tryFolderAssetMC loads temp explicitly. */
         // Stamped packs: player-box uses uncropped select_src when charselect.png is absent.
         if((!file || !file.exists) && suffix == "charselect")
         {
            file = folder.resolvePath("assets/select_src.png");
         }
         if(file.exists)
         {
            loadSlot(packId, suffix, file, null);
            return Boolean(s_loading[key] || s_bd[key]);
         }
         return false;
      }

      /**
       * Kick (or reuse) async decode and return cache if already warm.
       * loadBytes is never truly sync — boot preloadPack warms select_src.
       */
      private static function loadSlotSync(packId:String, slot:String) : BitmapData
      {
         var bd:BitmapData = getBd(packId, slot);
         if(bd)
         {
            return bd;
         }
         ensureLoading(packId, slot);
         return getBd(packId, slot);
      }

      private static function addWaiter(key:String, onDone:Function) : void
      {
         var list:Array = null;
         if(onDone == null)
         {
            return;
         }
         list = s_waiters[key] as Array;
         if(!list)
         {
            list = [];
            s_waiters[key] = list;
         }
         list.push(onDone);
      }

      private static function finishWaiters(key:String) : void
      {
         var list:Array = null;
         var i:int = 0;
         var fn:Function = null;
         list = s_waiters[key] as Array;
         delete s_waiters[key];
         if(!list)
         {
            return;
         }
         i = 0;
         while(i < list.length)
         {
            fn = list[i] as Function;
            if(fn != null)
            {
               try
               {
                  fn();
               }
               catch(waiterErr:*)
               {
               }
            }
            i++;
         }
      }

      private static function loadSlot(packId:String, slot:String, file:File, onDone:Function) : void
      {
         var key:String = cacheKey(packId, slot);
         var stream:FileStream = null;
         var bytes:ByteArray = null;
         var loader:Loader = null;
         var ctx:LoaderContext = null;
         if(s_bd[key])
         {
            if(onDone != null)
            {
               onDone();
            }
            return;
         }
         if(s_loading[key])
         {
            addWaiter(key, onDone);
            return;
         }
         if(!file || !file.exists)
         {
            if(onDone != null)
            {
               onDone();
            }
            return;
         }
         s_loading[key] = true;
         addWaiter(key, onDone);
         try
         {
            /* Sync FileStream.open+readBytes of every select.png blocked first CSS ~10s. */
            stream = new FileStream();
            stream.addEventListener(Event.COMPLETE, function(readEv:Event):void
            {
               var readStream:FileStream = null;
               try
               {
                  readStream = readEv.target as FileStream;
                  bytes = new ByteArray();
                  readStream.readBytes(bytes);
                  readStream.close();
               }
               catch(readErr:*)
               {
                  try
                  {
                     if(readStream)
                     {
                        readStream.close();
                     }
                  }
                  catch(closeErr:*)
                  {
                  }
                  delete s_loading[key];
                  finishWaiters(key);
                  return;
               }
               loader = new Loader();
               loader.contentLoaderInfo.addEventListener(Event.COMPLETE, function(e:Event):void
               {
                  var content:* = undefined;
                  var bd:BitmapData = null;
                  try
                  {
                     content = e.target.content;
                     if(content is Bitmap)
                     {
                        bd = (content as Bitmap).bitmapData;
                     }
                     if(Boolean(bd))
                     {
                        /* Keep PNG alpha — raw loader pixels can show transparent as black in HUD. */
                        if(slot == "stock" || slot == "select_src")
                        {
                           var alphaBd:BitmapData = new BitmapData(bd.width, bd.height, true, 0);
                           alphaBd.copyPixels(bd, bd.rect, new Point(0, 0), null, null, true);
                           bd = alphaBd;
                        }
                        s_bd[key] = bd;
                        // select_src fills charselect only when charselect.png is missing.
                        if(slot == "select_src")
                        {
                           var charFile:File = packFolder(packId);
                           if(charFile)
                           {
                              charFile = charFile.resolvePath("assets/charselect.png");
                           }
                           if(!charFile || !charFile.exists)
                           {
                              s_bd[cacheKey(packId, "charselect")] = bd;
                           }
                        }
                        /* Drop PA-slot interim so next classic resolve prefers warm charselect. */
                        if(slot == "charselect")
                        {
                           delete s_bd[cacheKey(packId, "classic")];
                           delete s_bd[cacheKey(packId, "classic_trophy")];
                           delete s_bd[cacheKey(packId, "congrats")];
                           delete s_bd[cacheKey(packId, "allstar")];
                           delete s_bd[cacheKey(packId, "allstar_congrats")];
                           delete s_bd[cacheKey(packId, "cssp")];
                        }
                        // Warm stock temp while CSS chips/PA decode — match HUD must not race loadBytes.
                        if((slot == "select" || slot == "charselect") && !folderHasStockPng(packId))
                        {
                           ensureLoading(packId, "select_src");
                        }
                        // First CSS pick / stock HUD often race decode (no boot preloadPack).
                        if(slot == "charselect" || slot == "select_src")
                        {
                           ExpansionPortraitResources.refreshCssPortraitIfSelected(packId);
                           ExpansionPortraitResources.refreshClassicMapPa(packId);
                        }
                        // Classic/allstar prefer charselect — stamp once it is cached.
                        if(slot == "charselect")
                        {
                           try
                           {
                              ExpansionWinStamp.stampPackIfNeeded(packId);
                           }
                           catch(stampErr:*)
                           {
                           }
                        }
                        if(slot == "select" || slot == "event")
                        {
                           ExpansionPortraitResources.refreshCssSelectIcon(packId);
                        }
                        if(slot == "select_src" || slot == "stock")
                        {
                           ExpansionPortraitResources.refreshMatchStockIcons(packId);
                        }
                     }
                  }
                  catch(decodeErr:*)
                  {
                  }
                  delete s_loading[key];
                  finishWaiters(key);
                  if(slot == "select")
                  {
                     maybeSaveAtlasAfterDecode();
                  }
               });
               loader.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR, function(e:IOErrorEvent):void
               {
                  delete s_loading[key];
                  finishWaiters(key);
                  if(slot == "select")
                  {
                     maybeSaveAtlasAfterDecode();
                  }
               });
               ctx = new LoaderContext();
               ctx.checkPolicyFile = false;
               loader.loadBytes(bytes, ctx);
            });
            stream.addEventListener(IOErrorEvent.IO_ERROR, function(ioEv:IOErrorEvent):void
            {
               try
               {
                  stream.close();
               }
               catch(ioCloseErr:*)
               {
               }
               delete s_loading[key];
               finishWaiters(key);
            });
            stream.openAsync(file, FileMode.READ);
         }
         catch(err:*)
         {
            delete s_loading[key];
            finishWaiters(key);
         }
      }

      /** Populate Classic/All-Star ModeMenuCongratulations.snapshotFrame from assets/classic.png or assets/allstar.png. */
      public static function loadClassicCongratsPng(charId:String, target:MovieClip, preferAllstar:Boolean = false) : void
      {
         var folder:File = null;
         var file:File = null;
         var stream:FileStream = null;
         if(!charId || !target)
         {
            return;
         }
         try
         {
            folder = packFolder(charId);
            if(!folder)
            {
               return;
            }
            if(preferAllstar)
            {
               file = folder.resolvePath("assets/allstar.png");
               if(!file || !file.exists) file = folder.resolvePath("allstar.png");
               if(!file || !file.exists) file = folder.resolvePath("assets/allstar_congrats.png");
            }
            if(!file || !file.exists)
            {
               file = folder.resolvePath("assets/classic.png");
            }
            if(!file || !file.exists)
            {
               file = folder.resolvePath("classic.png");
            }
            if(!file || !file.exists)
            {
               return;
            }
            stream = new FileStream();
            stream.addEventListener(Event.COMPLETE, function(ev:Event):void
            {
               var bytes:ByteArray = new ByteArray();
               var loader:Loader = null;
               var ctx:LoaderContext = null;
               try
               {
                  stream.readBytes(bytes, 0, stream.bytesAvailable);
                  stream.close();
               }
               catch(readErr:*)
               {
                  return;
               }
               loader = new Loader();
               loader.contentLoaderInfo.addEventListener(Event.COMPLETE, function(le:Event):void
               {
                  var bmp:Bitmap = null;
                  try
                  {
                     bmp = loader.content as Bitmap;
                     if(!bmp && loader.content is BitmapData)
                     {
                        bmp = new Bitmap(loader.content as BitmapData, "auto", true);
                     }
                     if(!bmp || !target || !target.stage)
                     {
                        return;
                     }
                     bmp.smoothing = true;
                     if(bmp.width != 640 || bmp.height != 360)
                     {
                        bmp.width = 640;
                        bmp.height = 360;
                     }
                     bmp.x = -174;
                     bmp.y = 0;
                     try
                     {
                        if(target["placeholder"] && target["placeholder"].parent == target)
                        {
                           target.removeChild(target["placeholder"]);
                        }
                     }
                     catch(phErr:*)
                     {
                     }
                     target.addChild(bmp);
                     GameLog.write("[real_expansions] classic_congrats id=" + charId + " ok=1");
                  }
                  catch(addErr:*)
                  {
                  }
               });
               ctx = new LoaderContext();
               ctx.checkPolicyFile = false;
               loader.loadBytes(bytes, ctx);
            });
            stream.addEventListener(IOErrorEvent.IO_ERROR, function(ioEv:IOErrorEvent):void
            {
               try
               {
                  stream.close();
               }
               catch(closeErr:*)
               {
               }
            });
            stream.openAsync(file, FileMode.READ);
         }
         catch(err:*)
         {
         }
      }

      private static var s_atlasLoaded:Boolean = false;
      private static var s_atlasLoading:Boolean = false;
      private static var s_atlasDirty:Boolean = false;
      private static const ATLAS_PNG_REL:String = "expansions/cache/css_select_atlas.png";
      private static const ATLAS_JSON_REL:String = "expansions/cache/css_select_atlas.json";

      public static function tryLoadSelectAtlas() : void
      {
         var jf:File = null;
         var pf:File = null;
         var js:FileStream = null;
         var ps:FileStream = null;
         var meta:Object = null;
         var bytes:ByteArray = null;
         var loader:Loader = null;
         var ctx:LoaderContext = null;
         if(s_atlasLoaded || s_atlasLoading)
         {
            return;
         }
         s_atlasLoaded = true;
         try
         {
            jf = File.applicationDirectory.resolvePath(ATLAS_JSON_REL);
            pf = File.applicationDirectory.resolvePath(ATLAS_PNG_REL);
            if(!jf.exists || !pf.exists)
            {
               s_atlasDirty = true;
               return;
            }
            js = new FileStream();
            js.open(jf, FileMode.READ);
            meta = JSON.parse(js.readUTFBytes(js.bytesAvailable));
            js.close();
            if(!meta || !meta.items)
            {
               s_atlasDirty = true;
               return;
            }
            s_atlasLoading = true;
            ps = new FileStream();
            ps.addEventListener(Event.COMPLETE, function(ev:Event):void
            {
               try
               {
                  bytes = new ByteArray();
                  ps.readBytes(bytes, 0, ps.bytesAvailable);
                  ps.close();
                  loader = new Loader();
                  loader.contentLoaderInfo.addEventListener(Event.COMPLETE, function(le:Event):void
                  {
                     var sheet:BitmapData = null;
                     var items:Object = meta.items;
                     var id:String = null;
                     var entry:Object = null;
                     var cell:BitmapData = null;
                     var n:int = 0;
                     var t0:int = getTimer();
                     try
                     {
                        if(loader.content is Bitmap)
                        {
                           sheet = (loader.content as Bitmap).bitmapData;
                        }
                        if(sheet)
                        {
                           for(id in items)
                           {
                              entry = items[id];
                              if(!entry || !(entry.w > 0) || !(entry.h > 0))
                              {
                                 continue;
                              }
                              if(s_bd[cacheKey(id, "select")])
                              {
                                 s_warmedIds[id] = true;
                                 continue;
                              }
                              cell = new BitmapData(int(entry.w), int(entry.h), true, 0);
                              cell.copyPixels(sheet, new Rectangle(int(entry.x), int(entry.y), int(entry.w), int(entry.h)), new Point(0, 0));
                              s_bd[cacheKey(id, "select")] = cell;
                              s_warmedIds[id] = true;
                              n++;
                           }
                           sheet.dispose();
                        }
                        GameLog.write("[real_expansions] css_atlas load n=" + n + " ms=" + (getTimer() - t0));
                     }
                     catch(sliceErr:*)
                     {
                     }
                     s_atlasLoading = false;
                  });
                  loader.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR, function(ioe:IOErrorEvent):void
                  {
                     s_atlasLoading = false;
                     s_atlasDirty = true;
                  });
                  ctx = new LoaderContext();
                  ctx.checkPolicyFile = false;
                  loader.loadBytes(bytes, ctx);
               }
               catch(readErr:*)
               {
                  s_atlasLoading = false;
                  s_atlasDirty = true;
               }
            });
            ps.addEventListener(IOErrorEvent.IO_ERROR, function(ioEv:IOErrorEvent):void
            {
               try
               {
                  ps.close();
               }
               catch(cErr:*)
               {
               }
               s_atlasLoading = false;
               s_atlasDirty = true;
            });
            ps.openAsync(pf, FileMode.READ);
         }
         catch(err:*)
         {
            s_atlasLoading = false;
            s_atlasDirty = true;
         }
      }

      private static function maybeSaveAtlasAfterDecode() : void
      {
         var k:String = null;
         if(!s_atlasDirty || s_warmListening)
         {
            return;
         }
         for(k in s_loading)
         {
            if(k.indexOf(":select") == k.length - 7 && k.indexOf(":select_src") < 0)
            {
               return;
            }
         }
         saveSelectAtlas();
      }

      private static function saveSelectAtlas() : void
      {
         var keys:Array = [];
         var key:String = null;
         var id:String = null;
         var bd:BitmapData = null;
         var maxW:int = 2048;
         var curX:int = 0;
         var curY:int = 0;
         var rowH:int = 0;
         var totalH:int = 0;
         var items:Object = {};
         var idx:int = 0;
         var sheet:BitmapData = null;
         var pngBytes:ByteArray = null;
         var pf:File = null;
         var jf:File = null;
         var fs:FileStream = null;
         var t0:int = getTimer();
         s_atlasDirty = false;
         try
         {
            for(key in s_bd)
            {
               if(key.indexOf(":select") == key.length - 7 && key.indexOf(":select_src") < 0)
               {
                  bd = s_bd[key] as BitmapData;
                  if(bd && bd.width > 0 && bd.height > 0 && bd.width <= 512 && bd.height <= 512)
                  {
                     id = key.substr(0, key.length - 7);
                     keys.push({"id":id, "bd":bd});
                  }
               }
            }
            if(keys.length < 1)
            {
               return;
            }
            for(idx = 0; idx < keys.length; idx++)
            {
               bd = keys[idx].bd as BitmapData;
               if(curX + bd.width > maxW)
               {
                  curX = 0;
                  curY += rowH;
                  rowH = 0;
               }
               items[keys[idx].id] = {"x":curX, "y":curY, "w":bd.width, "h":bd.height};
               curX += bd.width;
               if(bd.height > rowH)
               {
                  rowH = bd.height;
               }
            }
            totalH = curY + rowH;
            if(totalH <= 0 || totalH > 4096)
            {
               return;
            }
            sheet = new BitmapData(maxW, totalH, true, 0);
            for(idx = 0; idx < keys.length; idx++)
            {
               var rec:Object = items[keys[idx].id];
               bd = keys[idx].bd as BitmapData;
               sheet.copyPixels(bd, bd.rect, new Point(int(rec.x), int(rec.y)));
            }
            pngBytes = sheet.encode(sheet.rect, new PNGEncoderOptions(true));
            sheet.dispose();
            if(!pngBytes || pngBytes.length < 1)
            {
               return;
            }
            pf = new File(File.applicationDirectory.resolvePath(ATLAS_PNG_REL).nativePath);
            jf = new File(File.applicationDirectory.resolvePath(ATLAS_JSON_REL).nativePath);
            if(pf.parent && !pf.parent.exists)
            {
               pf.parent.createDirectory();
            }
            fs = new FileStream();
            fs.open(pf, FileMode.WRITE);
            fs.writeBytes(pngBytes);
            fs.close();
            fs = new FileStream();
            fs.open(jf, FileMode.WRITE);
            fs.writeUTFBytes(JSON.stringify({"items":items}));
            fs.close();
            GameLog.write("[real_expansions] css_atlas save n=" + keys.length + " h=" + totalH + " ms=" + (getTimer() - t0));
         }
         catch(err:*)
         {
         }
      }
   }
}
