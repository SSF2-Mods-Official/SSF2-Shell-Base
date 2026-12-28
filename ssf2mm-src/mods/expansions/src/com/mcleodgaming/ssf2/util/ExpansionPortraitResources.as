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
   import flash.geom.Matrix;
   import flash.geom.Point;
   import flash.geom.Rectangle;
   import flash.media.*;
   import flash.system.*;
   import flash.utils.ByteArray;
   import flash.utils.setTimeout;
   import ssf2mm.shared.EngineRefs;

   public class ExpansionPortraitResources
   {
      private static const TRACE_UI_LINKS:Boolean = false;
      /** HUD stock box (2.5× old 24). Local — expansions SWF inlines ResourceManager consts from an old decompile. */
      private static const STOCK_BOX_SIZE:Number = 60;

      public static function getExpansionStockBitmapData(statsName:String) : BitmapData
      {
         if(!statsName || ExpansionPickReadyRules.isVanillaRosterId(statsName))
         {
            return null;
         }
         if(Boolean(statsName) && Boolean(ResourceManager.m_expansionStockBitmapData[statsName]))
         {
            return ResourceManager.m_expansionStockBitmapData[statsName] as BitmapData;
         }
         return null;
      }

      public static function getExpansionPABitmapData(statsName:String) : BitmapData
      {
         if(Boolean(statsName) && Boolean(ResourceManager.m_expansionPABitmapData[statsName]))
         {
            return ResourceManager.m_expansionPABitmapData[statsName] as BitmapData;
         }
         return null;
      }

      public static function getExpansionStockMC(statsName:String) : MovieClip
      {
         if(!statsName || ExpansionPickReadyRules.isVanillaRosterId(statsName))
         {
            return null;
         }
         var donorClip:MovieClip = ExpansionLibraryResources.donorLibraryMC(statsName,"_stock");
         var folderMc:MovieClip = null;
         if(Boolean(donorClip))
         {
            return donorClip;
         }
         var bd:BitmapData = getExpansionStockBitmapData(statsName);
         if(!bd)
         {
            folderMc = ExpansionFolderUi.tryFolderAssetMC(statsName,"stock");
            if(Boolean(folderMc))
            {
               return folderMc;
            }
            return null;
         }
         return wrapStockBitmapData(bd);
      }

      public static function wrapStockBitmapData(bd:BitmapData) : MovieClip
      {
         var tw:Number = NaN;
         var th:Number = NaN;
         var clean:BitmapData = null;
         if(!bd)
         {
            return null;
         }
         /* Always STOCK_BOX_SIZE (60). random_stock bounds are empty (~80) or tiny (~24). */
         tw = STOCK_BOX_SIZE;
         th = tw;
         clean = copyStockAlpha(bd);
         /* select_src stock temp is a large padded bust — trim + cover-fit to stock size. */
         if(clean.width > tw * 2 || clean.height > th * 2)
         {
            return bitmapDataToStockTempMC(clean,tw,th);
         }
         var stockMc:MovieClip = bitmapDataToFittedMC(clean,tw,th,ResourceManager.ALIGN_CENTER);
         if(Boolean(stockMc) && stockMc.numChildren > 0)
         {
            var stockBmp:DisplayObject = stockMc.getChildAt(0);
            if(Boolean(stockBmp))
            {
               stockBmp.x += tw * 0.5;
               stockBmp.y += th * 0.5;
            }
         }
         return stockMc;
      }

      /** PNG loader bitmapData can paint alpha as black — force a transparent buffer. */
      private static function copyStockAlpha(bd:BitmapData) : BitmapData
      {
         var out:BitmapData = null;
         if(!bd)
         {
            return null;
         }
         out = new BitmapData(bd.width,bd.height,true,0);
         out.copyPixels(bd,bd.rect,new Point(0,0),null,null,true);
         return out;
      }

      /**
       * Stock temp from select_src: opaque crop, prefer head square, cover-fit into stock box
       * so the face fills like a real ~20px stock (not a tiny figure in transparent padding).
       */
      public static function bitmapDataToStockTempMC(bd:BitmapData, targetW:Number, targetH:Number) : MovieClip
      {
         var bounds:Rectangle = null;
         var cropped:BitmapData = null;
         var head:BitmapData = null;
         var side:int = 0;
         var out:BitmapData = null;
         var scale:Number = NaN;
         var sw:Number = NaN;
         var sh:Number = NaN;
         var mat:Matrix = null;
         var wrap:MovieClip = null;
         var bmp:Bitmap = null;
         if(!bd)
         {
            return null;
         }
         if(targetW <= 0 || Boolean(isNaN(targetW)))
         {
            targetW = STOCK_BOX_SIZE;
         }
         if(targetH <= 0 || Boolean(isNaN(targetH)))
         {
            targetH = targetW;
         }
         bounds = bd.getColorBoundsRect(0xFF000000,0x00000000,false);
         if(!bounds || bounds.width < 2 || bounds.height < 2)
         {
            bounds = new Rectangle(0,0,bd.width,bd.height);
         }
         cropped = new BitmapData(int(bounds.width),int(bounds.height),true,0);
         cropped.copyPixels(bd,bounds,new Point(0,0));
         if(cropped.height > cropped.width * 1.1)
         {
            side = int(cropped.width);
            head = new BitmapData(side,side,true,0);
            head.copyPixels(cropped,new Rectangle(0,0,side,side),new Point(0,0));
            cropped.dispose();
            cropped = head;
         }
         scale = Math.max(targetW / Math.max(1,cropped.width),targetH / Math.max(1,cropped.height));
         sw = cropped.width * scale;
         sh = cropped.height * scale;
         mat = new Matrix();
         mat.scale(scale,scale);
         mat.translate((targetW - sw) * 0.5,(targetH - sh) * 0.5);
         out = new BitmapData(int(Math.ceil(targetW)),int(Math.ceil(targetH)),true,0);
         out.draw(cropped,mat,null,null,null,false);
         cropped.dispose();
         wrap = new MovieClip();
         bmp = new Bitmap(out);
         bmp.smoothing = true;
         bmp.x = 0;
         bmp.y = 0;
         wrap.addChild(bmp);
         wrap["__isSelectTemp"] = true;
         GameLog.write("[real_expansions] stock temp via=select_src size=" + int(targetW) + "x" + int(targetH));
         return wrap;
      }

      public static function tryRealExpansionFolderStockMC(statsName:String) : MovieClip
      {
         if(Boolean(ExpansionLibraryResources.oldAssetId(statsName)))
         {
            return null;
         }
         if(!statsName || ExpansionPickReadyRules.isVanillaRosterId(statsName))
         {
            return null;
         }
         if(Boolean(getExpansionStockBitmapData(statsName)))
         {
            return getExpansionStockMC(statsName);
         }
         // Use packFolder (space folders) + select_src stock temp — never underscore-only path.
         return ExpansionFolderUi.tryFolderAssetMC(statsName,"stock");
      }

      /** After select_src decode, force HUD stock icons to re-fetch `_stock`. */
      public static function refreshMatchStockIcons(statsName:String) : void
      {
         var sd:* = undefined;
         var players:* = undefined;
         var i:int = 0;
         var ch:* = undefined;
         var name:String = null;
         var icon:* = undefined;
         var n:int = 0;
         if(!statsName)
         {
            return;
         }
         try
         {
            sd = GameController.stageData;
            if(!sd || !sd.Players)
            {
               return;
            }
            players = sd.Players;
            i = 0;
            while(i < players.length)
            {
               ch = players[i];
               if(Boolean(ch) && ch.getCharacterStat is Function)
               {
                  name = ch.CharacterStats && ("StatsName" in ch.CharacterStats) ? String(ch.CharacterStats.StatsName || "") : String(ch.getCharacterStat("statsName") || "");
                  if(name == statsName && ch.updateCharacterStats is Function)
                  {
                     icon = ch.getCharacterStat("seriesIcon");
                     ch.updateCharacterStats({"seriesIcon":icon != null ? icon : " "});
                     n++;
                  }
               }
               i++;
            }
            if(n > 0)
            {
               GameLog.write("[real_expansions] stock refresh id=" + statsName + " n=" + n);
            }
         }
         catch(err:*)
         {
         }
      }

      public static function tryInstantiateRealExpansionAssets(statsName:String, suffix:String) : MovieClip
      {
         var uiId:String = null;
         if(Boolean(ExpansionLibraryResources.oldAssetId(statsName)))
         {
            return null;
         }
         var res:Resource = null;
         var mc:MovieClip = null;
         if(!statsName || !suffix)
         {
            return null;
         }
         uiId = "ui_tpl_" + statsName;
         res = ResourceManager.getResourceByID(uiId,true);
         if(!res)
         {
            return null;
         }
         mc = ModHost.instantiateFromResource(uiId,suffix);
         if(Boolean(mc))
         {
            return mc;
         }
         return ModHost.instantiateFromResource(uiId,statsName + "_" + suffix);
      }

      public static function wrapClassicPortraitMC(art:MovieClip, statsName:String = null) : MovieClip
      {
         var root:MovieClip = null;
         var pa:MovieClip = null;
         var child:DisplayObject = null;
         var yNudge:Number = getClassicPaYNudge(statsName);
         if(!art)
         {
            return null;
         }
         if(Boolean(art.getChildByName("PA")))
         {
            return art;
         }
         root = new MovieClip();
         pa = new MovieClip();
         pa.name = "PA";
         while(art.numChildren > 0)
         {
            child = art.removeChildAt(0);
            child.x += art.x;
            child.y = child.y + art.y + yNudge;
            pa.addChild(child);
         }
         root.addChild(pa);
         return root;
      }

      /** classicMap / results on inner PA so updateCharPA can set root to placeholder. */
      public static function applyClassicLayout(root:DisplayObject, packId:String, view:String) : void
      {
         var target:DisplayObject;
         if(!root || !packId || !view)
         {
            return;
         }
         target = null;
         try
         {
            if(root is DisplayObjectContainer)
            {
               target = (root as DisplayObjectContainer).getChildByName("PA");
            }
         }
         catch(err:*)
         {
         }
         ExpansionPortraitLayout.apply(target || root, packId, view);
      }

      public static function getExpansionPortraitMC(statsName:String, vAlign:String = null) : MovieClip
      {
         var folderMc:MovieClip = ExpansionFolderUi.tryFolderAssetMC(statsName, "classic");
         if(Boolean(folderMc))
         {
            folderMc = wrapClassicPortraitMC(folderMc, statsName);
            applyClassicLayout(folderMc, statsName, ExpansionPortraitLayout.VIEW_MAP);
            return folderMc;
         }
         var donorClip:MovieClip = ExpansionLibraryResources.donorLibraryMC(statsName,"_classic");
         if(!donorClip)
         {
            donorClip = ExpansionLibraryResources.donorLibraryMC(statsName,"_classic_trophy");
         }
         if(Boolean(donorClip))
         {
            donorClip = wrapClassicPortraitMC(donorClip, statsName);
            applyClassicLayout(donorClip, statsName, ExpansionPortraitLayout.VIEW_MAP);
            return donorClip;
         }
         var ref:MovieClip = null;
         var tw:Number = NaN;
         var th:Number = NaN;
         var bd:BitmapData = getExpansionPABitmapData(statsName);
         if(!bd)
         {
            return null;
         }
         ref = ResourceManager.getLibraryMC("mario_classic_trophy");
         if(!ref)
         {
            ref = ResourceManager.getLibraryMC("mario_charselect");
         }
         if(!ref)
         {
            ref = ResourceManager.getLibraryMC("rand_mc");
         }
         tw = Boolean(ref) && ref.width > 0 ? ref.width : Number(ResourceManager.FALLBACK_PA_SIZE);
         th = Boolean(ref) && ref.height > 0 ? ref.height : Number(ResourceManager.FALLBACK_PA_SIZE);
         return bitmapDataToFittedMC(bd,tw,th,vAlign || ResourceManager.ALIGN_CENTER);
      }

      public static function getExpansionCharSelectMC(statsName:String) : MovieClip
      {
         var donorClip:MovieClip = null;
         var ref:MovieClip = null;
         var tw:Number = NaN;
         var th:Number = NaN;
         var mc:MovieClip = null;
         var bd:BitmapData = null;
         // Folder charselect.png / select_src before donor or assets.swf.
         mc = ExpansionFolderUi.tryFolderAssetMC(statsName,"charselect");
         if(Boolean(mc))
         {
            return mc;
         }
         donorClip = ExpansionLibraryResources.donorLibraryMC(statsName,"_charselect");
         if(Boolean(donorClip))
         {
            placeCssPa(donorClip,statsName);
            return donorClip;
         }
         bd = getExpansionPABitmapData(statsName);
         if(!bd)
         {
            return null;
         }
         ref = ResourceManager.getLibraryMC("mario_charselect");
         if(!ref)
         {
            ref = ResourceManager.getLibraryMC("rand_mc");
         }
         if(!ref)
         {
            ref = ResourceManager.getLibraryMC("mario_classic_trophy");
         }
         tw = Boolean(ref) && ref.width > 0 ? ref.width : Number(ResourceManager.FALLBACK_PA_SIZE);
         th = Boolean(ref) && ref.height > 0 ? ref.height : Number(ResourceManager.FALLBACK_PA_SIZE);
         mc = bitmapDataToFittedMC(bd,tw,th,ResourceManager.ALIGN_CENTER);
         if(Boolean(mc))
         {
            placeCssPa(mc,statsName);
         }
         return mc;
      }

      /**
       * Folder charselect: center opaque art on X, nudge/clamp Y, arm slide.
       * Full PNG center left faces off-center when transparent padding is uneven.
       */
      public static function placeCssPa(mc:MovieClip, statsName:String) : void
      {
         if(!mc)
         {
            return;
         }
         centerCssPaOpaqueX(mc);
         mc.y = getCssPaYNudge(statsName);
         clampCssPaTop(mc);
         GameLog.write("[real_expansions] css pa y=" + mc.y + " top=" + cssPaTop(mc) + " x=" + mc.x + " id=" + statsName);
         armCssPaSlide(mc);
      }

      /** Shift bitmap (or wrap) so opaque mid-X sits at local 0. */
      private static function centerCssPaOpaqueX(mc:MovieClip) : void
      {
         var i:int = 0;
         var bmp:Bitmap = null;
         var bd:BitmapData = null;
         var r:Rectangle = null;
         var b:Rectangle = null;
         if(!mc)
         {
            return;
         }
         while(i < mc.numChildren)
         {
            bmp = mc.getChildAt(i) as Bitmap;
            if(Boolean(bmp) && Boolean(bmp.bitmapData))
            {
               bd = bmp.bitmapData;
               r = bd.getColorBoundsRect(0xFF000000,0x00000000,false);
               if(Boolean(r) && r.width > 1)
               {
                  bmp.x = -(r.x + r.width * 0.5) * bmp.scaleX;
                  return;
               }
            }
            i++;
         }
         try
         {
            b = mc.getBounds(mc);
         }
         catch(boundsErr:*)
         {
            return;
         }
         if(Boolean(b) && b.width > 1)
         {
            mc.x = -(b.x + b.width * 0.5);
         }
      }

      /**
       * Stock _charselect clips slide in via FLA timeline. Folder PNG wrappers are static —
       * ease in from the left once parented under the player-box pic.
       * Palette menu tiles also call getLibraryMC(_charselect); skip slide there (vanilla has none).
       */
      public static function armCssPaSlide(mc:MovieClip) : void
      {
         if(!mc || mc["__cssPaSlideArmed"])
         {
            return;
         }
         mc["__cssPaSlideArmed"] = true;
         mc.addEventListener(Event.ADDED_TO_STAGE, onCssPaAdded, false, 0, true);
      }

      /** True when the PA sits under CSS player-box <c>pic</c>, not a costume-selector <c>ph</c> tile. */
      private static function cssPaUnderPlayerBox(mc:DisplayObject) : Boolean
      {
         var walk:DisplayObject = mc;
         var depth:int = 0;
         while(Boolean(walk) && depth < 16)
         {
            if(walk.name == "ph")
            {
               return false;
            }
            if(walk.name == "pic")
            {
               return true;
            }
            walk = walk.parent;
            depth++;
         }
         return false;
      }

      private static function onCssPaAdded(e:Event) : void
      {
         var mc:MovieClip = e.currentTarget as MovieClip;
         var destX:Number = NaN;
         var destY:Number = NaN;
         var frames:int = 0;
         var total:int = 12;
         var offset:Number = 72;
         var tick:Function = null;
         var cleared:int = 0;
         if(!mc)
         {
            return;
         }
         mc.removeEventListener(Event.ADDED_TO_STAGE, onCssPaAdded);
         if(!cssPaUnderPlayerBox(mc))
         {
            GameLog.write("[real_expansions] css pa slide skip via=not-pic");
            return;
         }
         // Stock pic holder masks the PA; expansion select_src should show full art.
         cleared = clearCssPaMasks(mc);
         clampCssPaTop(mc);
         destX = mc.x;
         destY = mc.y;
         mc.x = destX - offset;
         mc.alpha = 0.35;
         GameLog.write("[real_expansions] css pa slide start masks=" + cleared + " y=" + destY + " top=" + cssPaTop(mc));
         tick = function(ev:Event):void
         {
            var t:Number = NaN;
            var u:Number = NaN;
            frames++;
            t = frames / total;
            if(t >= 1)
            {
               mc.x = destX;
               mc.y = destY;
               mc.alpha = 1;
               mc.removeEventListener(Event.ENTER_FRAME, tick);
               GameLog.write("[real_expansions] css pa slide done");
               return;
            }
            u = 1 - (1 - t) * (1 - t);
            mc.x = destX - offset * (1 - u);
            mc.alpha = 0.35 + 0.65 * u;
         };
         mc.addEventListener(Event.ENTER_FRAME, tick);
      }

      /** Drop mask / scrollRect on the PA and its pic ancestors so the head is not clipped. */
      private static function clearCssPaMasks(mc:DisplayObject) : int
      {
         var n:int = 0;
         var walk:DisplayObject = mc;
         var i:int = 0;
         var depth:int = 0;
         var parentMc:MovieClip = null;
         var ch:DisplayObject = null;
         while(walk && depth < 6)
         {
            try
            {
               if(walk.mask)
               {
                  walk.mask = null;
                  n++;
               }
            }
            catch(maskErr:*)
            {
            }
            try
            {
               if(walk.scrollRect)
               {
                  walk.scrollRect = null;
                  n++;
               }
            }
            catch(srErr:*)
            {
            }
            parentMc = walk as MovieClip;
            if(parentMc)
            {
               try
               {
                  for(i = 0; i < parentMc.numChildren; i++)
                  {
                     ch = parentMc.getChildAt(i);
                     if(!ch)
                     {
                        continue;
                     }
                     try
                     {
                        if(ch.mask)
                        {
                           ch.mask = null;
                           n++;
                        }
                     }
                     catch(chMaskErr:*)
                     {
                     }
                  }
               }
               catch(kidsErr:*)
               {
               }
            }
            // Stop above the player box pic — do not strip masks on the whole CSS.
            if(walk.name == "pic")
            {
               break;
            }
            walk = walk.parent;
            depth++;
         }
         return n;
      }

      /** Extra Y for folder charselect (negative = up). */
      private static const FOLDER_CSS_PA_Y_EXTRA:Number = -16;

      /**
       * Most-negative Y allowed for the top of a folder PA in the player box.
       * Flash Y grows down; a more negative top is higher on screen.
       * −88 clears the player-box top bar by a touch (hair was flush/clipped at −100).
       */
      private static const CSS_PA_TOP_MAX:Number = -88;

      public static function getCssPaYNudge(statsName:String) : Number
      {
         if(Boolean(statsName) && Boolean(ResourceManager.m_expansionCssPaYNudge[statsName] != null) && !isNaN(Number(ResourceManager.m_expansionCssPaYNudge[statsName])))
         {
            return Number(ResourceManager.m_expansionCssPaYNudge[statsName]);
         }
         // Engine CSS_PA_Y_NUDGE is -12; folder PAs need a bit more lift.
         return Number(ResourceManager.CSS_PA_Y_NUDGE) + FOLDER_CSS_PA_Y_EXTRA;
      }

      /**
       * Top edge of the PA: mc.y plus local bounds.y (correct while unparented
       * in placeCssPa, before ADDED_TO_STAGE).
       */
      public static function cssPaTop(mc:MovieClip) : Number
      {
         var b:Rectangle = null;
         if(!mc)
         {
            return 0;
         }
         try
         {
            b = mc.getBounds(mc);
         }
         catch(boundsErr:*)
         {
            return mc.y;
         }
         if(!b)
         {
            return mc.y;
         }
         return mc.y + b.y;
      }

      /**
       * Snap the PA top edge to CSS_PA_TOP_MAX (lift or drop).
       */
      public static function clampCssPaTop(mc:MovieClip) : void
      {
         var top:Number = NaN;
         if(!mc)
         {
            return;
         }
         top = cssPaTop(mc);
         if(isNaN(top))
         {
            return;
         }
         mc.y += CSS_PA_TOP_MAX - top;
      }

      public static function getClassicPaYNudge(statsName:String) : Number
      {
         if(Boolean(statsName) && Boolean(ResourceManager.m_expansionClassicPaYNudge[statsName] != null) && !isNaN(Number(ResourceManager.m_expansionClassicPaYNudge[statsName])))
         {
            return Number(ResourceManager.m_expansionClassicPaYNudge[statsName]);
         }
         return ResourceManager.CLASSIC_PA_Y_NUDGE;
      }

      public static function bitmapDataToFittedMC(bd:BitmapData, targetW:Number, targetH:Number, vAlign:String = null) : MovieClip
      {
         var wrap:MovieClip = null;
         var bmp:Bitmap = null;
         var scale:Number = NaN;
         var scaledW:Number = NaN;
         var scaledH:Number = NaN;
         if(!bd)
         {
            return null;
         }
         if(targetW <= 0 || Boolean(isNaN(targetW)))
         {
            targetW = STOCK_BOX_SIZE;
         }
         if(targetH <= 0 || Boolean(isNaN(targetH)))
         {
            targetH = targetW;
         }
         if(!vAlign)
         {
            vAlign = ResourceManager.ALIGN_CENTER;
         }
         wrap = new MovieClip();
         bmp = new Bitmap(bd.clone());
         bmp.smoothing = true;
         scale = Math.min(targetW / Math.max(1,bd.width),targetH / Math.max(1,bd.height));
         // Tall/narrow folder PA (Sakura): scale up 25%.
         if(ExpansionSelectFromHead.isThinPa(bd))
         {
            scale *= ExpansionSelectFromHead.thinPaZoom();
         }
         bmp.scaleX = scale;
         bmp.scaleY = scale;
         scaledW = bd.width * scale;
         scaledH = bd.height * scale;
         bmp.x = -scaledW * 0.5;
         if(vAlign == ResourceManager.ALIGN_BOTTOM)
         {
            bmp.y = -scaledH;
         }
         else if(vAlign == ResourceManager.ALIGN_TOP)
         {
            bmp.y = 0;
         }
         else
         {
            bmp.y = -scaledH * 0.5;
         }
         wrap.addChild(bmp);
         return wrap;
      }

      public static function getLiveSeriesIconMC(seriesIcon:String) : MovieClip
      {
         var icon:MovieClip = null;
         if(!seriesIcon || seriesIcon == "smash_symbol")
         {
            return null;
         }
         if(ExpansionCharacterPacks.isExpansionStatsName(seriesIcon))
         {
            return null;
         }
         icon = instantiateLibraryClass(seriesIcon);
         if(Boolean(icon))
         {
            return icon;
         }
         return ExpansionLibraryResources.tryGetLibraryMCPatch(seriesIcon);
      }

      private static const SERIES_ICON_DISPLAY_MAX:Number = 40;

      private static function fitSeriesIconWrap(wrap:MovieClip, bd:BitmapData, blit:Object) : void
      {
         var edge:Number = NaN;
         var s:Number = NaN;
         if(!wrap || !bd)
         {
            return;
         }
         if(Boolean(blit) && blit.scale != null && !isNaN(Number(blit.scale)) && Number(blit.scale) > 0 && Number(blit.scale) <= 1)
         {
            wrap.scaleX = Number(blit.scale);
            wrap.scaleY = Number(blit.scale);
            return;
         }
         edge = Math.max(bd.width,bd.height);
         if(edge <= SERIES_ICON_DISPLAY_MAX || edge <= 0)
         {
            return;
         }
         s = SERIES_ICON_DISPLAY_MAX / edge;
         wrap.scaleX = s;
         wrap.scaleY = s;
      }

      public static function getRosterSeriesIconMC(statsName:String) : MovieClip
      {
         var blit:Object = null;
         var wrap:MovieClip = null;
         var bmp:Bitmap = null;
         var svg:String = null;
         var icon:MovieClip = null;
         if(!statsName || ExpansionPickReadyRules.isVanillaRosterId(statsName))
         {
            return null;
         }
         blit = ResourceManager.m_rosterSeriesIconBlit[statsName];
         if(Boolean(blit) && Boolean(blit.bd))
         {
            if(shouldTraceUiLink(statsName))
            {
               GameLog.write("[ResourceManager] seriesIcon " + statsName + " -> blit");
            }
            wrap = new MovieClip();
            bmp = new Bitmap(blit.bd as BitmapData);
            bmp.smoothing = true;
            // CSS icon slot is center-registered (stock smash_symbol). Disk PNG blit
            // used x=0,y=0 so the badge's top-left sat on the slot center.
            bmp.x = -(blit.bd as BitmapData).width * 0.5;
            bmp.y = -(blit.bd as BitmapData).height * 0.5;
            wrap.addChild(bmp);
            // HQ PNG / 8× capture: fit so max edge ≈ 40 (stock series badge size).
            fitSeriesIconWrap(wrap, blit.bd as BitmapData, blit);
            if(shouldTraceUiLink(statsName))
            {
               try
               {
                  var sb:Rectangle = wrap.getBounds(wrap);
                  GameLog.write(
                     "[real_expansions] series thumb id=" + statsName
                     + " blit=" + bmp.x + "," + bmp.y
                     + " sc=" + wrap.scaleX
                     + " box=" + (sb ? (int(sb.x) + "," + int(sb.y) + "," + int(sb.width) + "," + int(sb.height)) : "na"));
               }
               catch(seriesLogErr:*)
               {
               }
            }
            return wrap;
         }
         svg = String(ResourceManager.m_rosterSeriesIconSvg[statsName] || "");
         if(Boolean(svg) && Boolean(vectorIcon("hasVisibleContent",svg)))
         {
            if(!vectorIcon("hasEmbeddedImage",svg))
            {
               icon = vectorIcon("toMovieClip",svg) as MovieClip;
               if(Boolean(icon))
               {
                  if(shouldTraceUiLink(statsName))
                  {
                     GameLog.write("[ResourceManager] seriesIcon " + statsName + " -> svg");
                  }
                  return icon;
               }
            }
         }
         icon = ExpansionLibraryResources.tryGetLibraryMCPatch(statsName + "_icon");
         if(Boolean(icon))
         {
            if(shouldTraceUiLink(statsName))
            {
               GameLog.write("[ResourceManager] seriesIcon " + statsName + " -> patch icon");
            }
            return icon;
         }
         if(shouldTraceUiLink(statsName))
         {
            GameLog.write("[ResourceManager] seriesIcon " + statsName + " -> MISS");
         }
         return null;
      }

      public static function vectorIcon(op:String, a:* = null, b:* = null) : *
      {
         return VectorIconSvg.dispatch(op,a,b);
      }

      public static function shouldTraceUiLink(name:String) : Boolean
      {
         return TRACE_UI_LINKS && ResourceManager.UI_LINK_DEBUG && Boolean(name);
      }

      /**
       * Never call MenuController.trainingMenu / classicMenu getters here — they construct
       * and updateIcons (Title→CSS Not Responding at roster scale). Use the MENU_SHOW note.
       */
      private static var s_liveCssMenu:* = null;
      private static var s_refreshSkipLogged:Object = {};

      /** Debounce updateIcons after select.png COMPLETE — never addChild at 0,0. */
      private static var s_cssIconsDirty:Boolean = false;

      /** True while css.loadFinish awaits roster select — skip updateIcons storms. */
      private static var s_deferCssSelectFill:Boolean = false;

      public static function setDeferCssSelectFill(defer:Boolean) : void
      {
         s_deferCssSelectFill = defer;
         if(!defer && s_cssIconsDirty)
         {
            flushCssIconsDirty();
         }
      }

      /**
       * After select.png lands: replace existing chips in every CSS hash, then debounce
       * updateIcons so missing ids are spaced (raw addChild piled chips at the origin).
       */
      public static function refreshCssSelectIcon(statsName:String) : void
      {
         var menu:* = undefined;
         var needFill:Boolean = false;
         if(!statsName)
         {
            return;
         }
         try
         {
            menu = MenuController.CurrentCharacterSelectMenu;
            if(cssMenuHasHash(menu))
            {
               if(!replaceCssSelectIconOnMenu(menu, statsName))
               {
                  needFill = true;
               }
            }
            if(s_liveCssMenu && s_liveCssMenu != menu && cssMenuHasHash(s_liveCssMenu))
            {
               if(!replaceCssSelectIconOnMenu(s_liveCssMenu, statsName))
               {
                  needFill = true;
               }
            }
            if(needFill)
            {
               markCssIconsDirty();
            }
         }
         catch(err:*)
         {
         }
      }

      private static function markCssIconsDirty() : void
      {
         if(s_cssIconsDirty)
         {
            return;
         }
         s_cssIconsDirty = true;
         if(s_deferCssSelectFill)
         {
            return;
         }
         flash.utils.setTimeout(flushCssIconsDirty, 50);
      }

      private static function flushCssIconsDirty() : void
      {
         var menu:* = undefined;
         var n:int = 0;
         s_cssIconsDirty = false;
         try
         {
            menu = MenuController.CurrentCharacterSelectMenu;
            if(cssMenuHasHash(menu))
            {
               try
               {
                  menu["updateIcons"]();
                  n++;
               }
               catch(up0:*)
               {
               }
            }
            if(s_liveCssMenu && s_liveCssMenu != menu && cssMenuHasHash(s_liveCssMenu))
            {
               try
               {
                  s_liveCssMenu["updateIcons"]();
                  n++;
               }
               catch(upLive:*)
               {
               }
            }
            if(n > 0)
            {
               GameLog.write("[real_expansions] css select fill menus=" + n);
            }
         }
         catch(flushErr:*)
         {
         }
      }

      private static function cssMenuHasHash(menu:*) : Boolean
      {
         try
         {
            return Boolean(menu) && Boolean(menu.CharMCHash);
         }
         catch(hashErr:*)
         {
            return false;
         }
      }

      /** In-place replace only — never addChild without spaceObjects. */
      private static function replaceCssSelectIconOnMenu(menu:*, statsName:String) : Boolean
      {
         var hash:Object = null;
         var old:MovieClip = null;
         var neu:MovieClip = null;
         var parent:DisplayObjectContainer = null;
         var ix:int = 0;
         try
         {
            hash = menu.CharMCHash as Object;
            if(!hash)
            {
               return false;
            }
            old = hash[statsName] as MovieClip;
            neu = ResourceManager.getLibraryMC(statsName + "_select") as MovieClip;
            if(!neu || neu.numChildren < 1)
            {
               neu = ExpansionFolderUi.tryFolderAssetMC(statsName, "select");
            }
            if(!neu || neu.numChildren < 1 || neu == old)
            {
               return false;
            }
            neu.characterID = statsName;
            if(old && old.parent)
            {
               parent = old.parent;
               ix = parent.getChildIndex(old);
               neu.x = old.x;
               neu.y = old.y;
               neu.scaleX = old.scaleX;
               neu.scaleY = old.scaleY;
               parent.addChildAt(neu,ix);
               parent.removeChild(old);
            }
            hash[statsName] = neu;
            return true;
         }
         catch(menuErr:*)
         {
         }
         return false;
      }

      /** Versus / Training CSS MENU_SHOW — refresh after charselect decode without heavy getters. */
      public static function noteLiveCssMenu(menu:*) : void
      {
         if(cssMenuHasPorts(menu))
         {
            s_liveCssMenu = menu;
         }
      }

      public static function refreshCssPortraitIfSelected(statsName:String) : void
      {
         var menu:* = undefined;
         var i:int = 0;
         var settings:* = undefined;
         var expansion:Number = NaN;
         var n:int = 0;
         if(!statsName)
         {
            return;
         }
         try
         {
            menu = cssMenuForPortraitRefresh();
            if(!menu || !menu.GameObj || !menu.GameObj.PlayerSettings)
            {
               /* One line — avoid spam when classic map resolves before CSS MENU_SHOW. */
               if(!s_refreshSkipLogged[statsName])
               {
                  s_refreshSkipLogged[statsName] = true;
                  GameLog.write("[real_expansions] css pa refresh skip id=" + statsName + " via=no-menu");
               }
               return;
            }
            i = 0;
            var lowerName:String = statsName.toLowerCase();
            while(i < menu.GameObj.PlayerSettings.length)
            {
               settings = menu.GameObj.PlayerSettings[i];
               var setChar:String = settings && settings.character != null ? String(settings.character) : "";
               if(Boolean(settings) && (setChar == statsName || setChar.toLowerCase() == lowerName))
               {
                  expansion = settings.expansion != null ? Number(settings.expansion) : -1;
                  menu.changePic(i + 1,setChar,expansion);
                  n++;
               }
               i++;
            }
            if(n > 0)
            {
               GameLog.write("[real_expansions] css pa refresh id=" + statsName + " ports=" + n);
            }
            else if(!s_refreshSkipLogged["port:" + statsName])
            {
               s_refreshSkipLogged["port:" + statsName] = true;
            }
         }
         catch(err:*)
         {
            GameLog.write("[real_expansions] css pa refresh err id=" + statsName + " " + err);
         }
      }

      /**
       * After charselect lands, replace sad placeholder_classic on the live map theme.
       * ClassicModeMenu.updateCharPA only runs once — COMPLETE must refill.
       */
      public static function refreshClassicMapPa(statsName:String) : void
      {
         var root:DisplayObjectContainer = null;
         var menuMc:MovieClip = null;
         var self:* = undefined;
         var n:int = 0;
         if(!statsName)
         {
            return;
         }
         try
         {
            // Bail BEFORE getLibraryMC(statsName + "_classic") — otherwise every Page 2 CSS icon
            // decode triggers ExpansionPickReady.ensureOnPick("lib-classic") on Training/VS CSS!
            root = classicMapStageRoot();
            if(!root)
            {
               return;
            }
            menuMc = findMenuClassicModeClip(root, 0);
            if(!menuMc)
            {
               return;
            }
            if(!ResourceManager.getLibraryMC(statsName + "_classic"))
            {
               return;
            }
            try
            {
               self = menuMc["self"];
            }
            catch(selfErr:*)
            {
               self = null;
            }
            if(!self || self["updateCharPA"] == null)
            {
               return;
            }
            n += refreshClassicMapPaArray(self, self["friendArray"], self["player_mc"], statsName);
            n += refreshClassicMapPaArray(self, self["foeArray"], self["foe_mc"], statsName);
            if(n < 1 && self["curPlayer"] && String(self["curPlayer"].character) == statsName && self["player_mc"])
            {
               n += refillClassicMapSlot(self, self["curPlayer"], self["player_mc"]["pixelArt0"]);
            }
            if(n > 0)
            {
               GameLog.write("[real_expansions] map pa refresh id=" + statsName + " n=" + n);
            }
         }
         catch(err:*)
         {
         }
      }

      private static function classicMapStageRoot() : DisplayObjectContainer
      {
         var st:Stage = null;
         var main:* = undefined;
         try
         {
            st = GameController.stage as Stage;
         }
         catch(gcErr:*)
         {
            st = null;
         }
         if(!st)
         {
            try
            {
               main = EngineRefs.Main;
               if(main is DisplayObject)
               {
                  st = (main as DisplayObject).stage;
               }
            }
            catch(mainErr:*)
            {
            }
         }
         return st;
      }

      private static function findMenuClassicModeClip(node:DisplayObjectContainer, depth:int) : MovieClip
      {
         var i:int = 0;
         var child:DisplayObject = null;
         var name:String = null;
         var found:MovieClip = null;
         if(!node || depth > 14)
         {
            return null;
         }
         try
         {
            name = node.name || "";
            if(name.indexOf("menu_classic_mode") >= 0 || name.indexOf("ClassicMode") >= 0)
            {
               if((node as Object)["self"] != null || (node as Object)["renderMovement"] != null)
               {
                  return node as MovieClip;
               }
            }
         }
         catch(nameErr:*)
         {
         }
         i = 0;
         while(i < node.numChildren)
         {
            child = node.getChildAt(i);
            if(child is DisplayObjectContainer)
            {
               found = findMenuClassicModeClip(child as DisplayObjectContainer, depth + 1);
               if(found)
               {
                  return found;
               }
            }
            i++;
         }
         return null;
      }

      private static function refreshClassicMapPaArray(self:*, arr:*, container:*, statsName:String) : int
      {
         var i:int = 0;
         var n:int = 0;
         var settings:* = undefined;
         var slot:* = undefined;
         if(!self || !arr || !container)
         {
            return 0;
         }
         try
         {
            i = 0;
            while(i < arr.length)
            {
               settings = arr[i];
               if(Boolean(settings) && String(settings.character) == statsName)
               {
                  slot = container["pixelArt" + i];
                  n += refillClassicMapSlot(self, settings, slot);
               }
               i++;
            }
         }
         catch(arrErr:*)
         {
         }
         return n;
      }

      private static function refillClassicMapSlot(self:*, settings:*, slot:*) : int
      {
         if(!self || !settings || !slot)
         {
            return 0;
         }
         try
         {
            while((slot as DisplayObjectContainer).numChildren > 0)
            {
               (slot as DisplayObjectContainer).removeChildAt(0);
            }
         }
         catch(clearErr:*)
         {
         }
         try
         {
            self["updateCharPA"](settings, slot);
            return 1;
         }
         catch(upErr:*)
         {
         }
         return 0;
      }

      /**
       * Live CSS for PA refresh. Prefer MENU_SHOW note (safe). CurrentCharacterSelectMenu
       * when on-screen. Never touch trainingMenu/classicMenu getters (construct + NR).
       */
      private static function cssMenuForPortraitRefresh() : *
      {
         var menu:* = undefined;
         var cur:* = undefined;
         if(cssMenuUsable(s_liveCssMenu))
         {
            return s_liveCssMenu;
         }
         try
         {
            cur = MenuController.CurrentCharacterSelectMenu;
         }
         catch(curErr:*)
         {
            cur = null;
         }
         if(cssMenuUsable(cur))
         {
            return cur;
         }
         if(cssMenuHasPorts(s_liveCssMenu))
         {
            return s_liveCssMenu;
         }
         if(cssMenuHasPorts(cur))
         {
            return cur;
         }
         return null;
      }

      private static function cssMenuHasPorts(menu:*) : Boolean
      {
         try
         {
            return Boolean(menu) && Boolean(menu.GameObj) && Boolean(menu.GameObj.PlayerSettings) && menu.changePic != null;
         }
         catch(portsErr:*)
         {
            return false;
         }
      }

      private static function cssMenuUsable(menu:*) : Boolean
      {
         try
         {
            return cssMenuHasPorts(menu) && Boolean(menu.isOnscreen());
         }
         catch(useErr:*)
         {
            return false;
         }
      }

      public static function instantiateLibraryClass(className:String) : MovieClip
      {
         var myClass:Class = null;
         var obj:* = undefined;
         var wrap:MovieClip = null;
         if(!className)
         {
            return null;
         }
         myClass = ResourceManager.getLibraryClass(className);
         if(!myClass)
         {
            return null;
         }
         obj = new myClass();
         if(obj is MovieClip)
         {
            return obj as MovieClip;
         }
         if(obj is DisplayObject)
         {
            wrap = new MovieClip();
            wrap.addChild(obj as DisplayObject);
            return wrap;
         }
         return null;
      }

      public static function getSafeUiIconMC(mcName:String) : MovieClip
      {
         var stock:MovieClip = null;
         if(!mcName)
         {
            return null;
         }
         if(ExpansionCharacterPacks.isExpansionStatsName(mcName))
         {
            stock = getExpansionStockMC(mcName);
            if(Boolean(stock))
            {
               return stock;
            }
            stock = ExpansionLibraryResources.tryGetLibraryMCPatch(mcName);
            if(Boolean(stock))
            {
               return stock;
            }
            return instantiateLibraryClass("smash_symbol");
         }
         if(mcName.indexOf("_icon") == mcName.length - 5)
         {
            stock = instantiateLibraryClass(mcName);
            if(Boolean(stock))
            {
               return stock;
            }
            stock = ExpansionLibraryResources.tryGetLibraryMCPatch(mcName);
            if(Boolean(stock))
            {
               return stock;
            }
            return instantiateLibraryClass("smash_symbol");
         }
         stock = instantiateLibraryClass(mcName);
         if(Boolean(stock))
         {
            return stock;
         }
         stock = ExpansionLibraryResources.tryGetLibraryMCPatch(mcName);
         if(Boolean(stock))
         {
            return stock;
         }
         return instantiateLibraryClass("smash_symbol");
      }
   }
}
