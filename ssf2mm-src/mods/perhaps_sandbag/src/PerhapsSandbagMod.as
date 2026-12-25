package
{
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.DisplayObject;
	import flash.display.DisplayObjectContainer;
	import flash.display.Graphics;
	import flash.display.GraphicsBitmapFill;
	import flash.display.IGraphicsData;
	import flash.display.MovieClip;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.utils.getDefinitionByName;

	/**
	 * Perhaps Sandbag built-in mod for SSF2 Shell.
	 *
	 * When enabled:
	 *  - Patches vanilla 1.4.0.1 data/character/sandbag.swf with 37 color-separated
	 *    1.4.0.1 bitmaps into data/ssf2mm/perhaps_sandbag/sandbag_patched.swf and sets
	 *    UrlOverride on the "sandbag" Resource.
	 *  - Swaps CSS/HUD portrait (sandbag_cssp 105x189) and stock icon (sandbag_stock0 20x20)
	 *    graphics fills to the Perhaps Sandbag base art before paletteSwap runs.
	 *  - Hooks COSTUME_LIST_MERGE for "sandbag": auto-converts vanilla, Color Vault,
	 *    Palette Maker, and team metal costumes to the 76/52-color Perhaps base so they
	 *    look identical, then appends the 11 classic Perhaps Sandbag costumes + Haitam's
	 *    Google Chrome alt.
	 */
	public class PerhapsSandbagMod extends Sprite
	{
		private static const STATE_REL:String = "data/ssf2mm/perhaps_sandbag/enabled.json";

		private var m_host:*;
		private var m_active:Boolean;
		private var m_patcher:SwfBitmapPatcher;
		private var m_converter:PerhapsCostumeConverter;
		private var m_inGetLib:Boolean;
		private var m_packLoaded:Boolean;

		public function PerhapsSandbagMod()
		{
			super();
			m_active = false;
			m_inGetLib = false;
			m_packLoaded = false;
		}

		public function onBoot(host:*):void
		{
			m_host = host;
			if (!host)
			{
				return;
			}
			m_patcher = new SwfBitmapPatcher();
			m_converter = new PerhapsCostumeConverter();

			host.addHook("AFTER_BOOT", onAfterBoot);
			host.addHook("QUEUE_MATCH_RESOURCES", onQueueMatchResources);
			host.addHook("COSTUME_LIST_MERGE", onCostumeListMerge);
			host.addHook("BEFORE_HEALTHBOX_PAINT", onHealthboxHook);
			host.patch("perhaps_sandbag.isEnabled", function():Boolean { return m_active; });
			host.patch("perhaps_sandbag.toggle", toggleLive);
			host.patch("perhaps_sandbag.adaptCostume", adaptSandbagCostume);

			setActiveState(readSavedEnabled(), false);
		}

		/**
		 * Adapts a single Sandbag costume (e.g. from Color Vault):
		 * - When Perhaps Sandbag is ON: normalizes legacy colors & converts to 76/52-color Perhaps base.
		 * - When Perhaps Sandbag is OFF: normalizes legacy pre-1.4.0.1 colors to 1.4.0.1 vanilla base.
		 */
		private function adaptSandbagCostume(costume:Object):Object
		{
			if (!costume)
			{
				return costume;
			}
			if (m_active)
			{
				return PerhapsCostumeConverter.convertCostume(costume);
			}
			return PerhapsCostumeConverter.normalizeForVanilla1401(costume);
		}

		private function toggleLive():Boolean
		{
			setActiveState(!m_active, true);
			return m_active;
		}

		private function setActiveState(enable:Boolean, persist:Boolean):void
		{
			if (persist)
			{
				writeSavedEnabled(enable);
			}
			if (enable)
			{
				if (!m_packLoaded)
				{
					if (!m_patcher.loadPack())
					{
						trace("[perhaps_sandbag] pack load failed; staying off");
						m_active = false;
						return;
					}
					m_converter.loadNativeCostumes();
					m_packLoaded = true;
				}
				m_patcher.ensurePatchedSandbagSwf();
				m_active = true;
				applySandbagUrlOverride(true);
				if (m_host)
				{
					m_host.patch("perhaps_sandbag.overrideLibraryMC", onOverrideLibraryMC);
				}
				clearSandbagCostumeCache();
				trace("[perhaps_sandbag] enabled active=true costumes=" + m_converter.nativeCostumes.length);
			}
			else
			{
				m_active = false;
				applySandbagUrlOverride(false);
				if (m_host)
				{
					try
					{
						m_host.patch("perhaps_sandbag.overrideLibraryMC", null);
					}
					catch (pErr:*)
					{
					}
				}
				clearSandbagCostumeCache();
				trace("[perhaps_sandbag] disabled; restored vanilla sandbag");
			}
		}

		private static function readSavedEnabled():Boolean
		{
			try
			{
				var f:File = File.applicationDirectory.resolvePath(STATE_REL);
				if (!f.exists)
				{
					return false;
				}
				var fs:FileStream = new FileStream();
				fs.open(f, FileMode.READ);
				var raw:String = fs.readUTFBytes(fs.bytesAvailable);
				fs.close();
				var obj:Object = JSON.parse(raw);
				return Boolean(obj && obj.enabled === true);
			}
			catch (e:*)
			{
			}
			return false;
		}

		private static function writeSavedEnabled(on:Boolean):void
		{
			try
			{
				var f:File = new File(File.applicationDirectory.resolvePath(STATE_REL).nativePath);
				if (f.parent && !f.parent.exists)
				{
					f.parent.createDirectory();
				}
				var fs:FileStream = new FileStream();
				fs.open(f, FileMode.WRITE);
				fs.writeUTFBytes(JSON.stringify({"enabled": on}));
				fs.close();
			}
			catch (e:*)
			{
				trace("[perhaps_sandbag] save enabled failed " + e);
			}
		}

		private function isEnabled():Boolean
		{
			return m_active;
		}

		public function onUnload():void
		{
			m_active = false;
			applySandbagUrlOverride(false);
			clearSandbagCostumeCache();
			if (m_host)
			{
				try
				{
					m_host.patch("perhaps_sandbag.overrideLibraryMC", null);
				}
				catch (e:*)
				{
				}
			}
			trace("[perhaps_sandbag] unloaded; restored vanilla sandbag");
		}

		private function onAfterBoot(ctx:Object):void
		{
			if (!m_active || !isEnabled())
			{
				return;
			}
			applySandbagUrlOverride(true);
			clearSandbagCostumeCache();
		}

		private function onQueueMatchResources(ctx:Object):void
		{
			if (!m_active || !isEnabled())
			{
				return;
			}
			m_patcher.ensurePatchedSandbagSwf();
			applySandbagUrlOverride(true);
		}

		private function onCostumeListMerge(ctx:Object):void
		{
			if (!ctx)
			{
				return;
			}
			var charName:String = String(ctx.charName || "").toLowerCase();
			if (charName != "sandbag")
			{
				return;
			}
			var list:Array = ctx.list as Array;
			if (!list)
			{
				return;
			}

			var i:int = 0;
			if (!m_active || !isEnabled())
			{
				// Even when Perhaps Sandbag is OFF, fix pre-1.4.0.1 Color Vault costumes so they work on 1.4.0.1!
				while (i < list.length)
				{
					list[i] = PerhapsCostumeConverter.normalizeForVanilla1401(list[i]);
					i++;
				}
				return;
			}

			// 1. Convert every existing costume (Default, vanilla alts, Color Vault, Palette Maker, team metal)
			while (i < list.length)
			{
				list[i] = PerhapsCostumeConverter.convertCostume(list[i]);
				i++;
			}

			// 2. Append the 11 Perhaps Sandbag costumes + Google Chrome (avoiding duplicates)
			var natives:Array = m_converter.nativeCostumes;
			var j:int = 0;
			while (j < natives.length)
			{
				var nc:Object = natives[j];
				if (nc && !hasNamedNative(list, String(nc.name || "")))
				{
					list.push(cloneCostume(nc));
				}
				j++;
			}
		}

		private static function hasNamedNative(list:Array, name:String):Boolean
		{
			if (!name)
			{
				return false;
			}
			var i:int = 0;
			while (i < list.length)
			{
				var item:Object = list[i];
				if (item && item.perhapsNative === true && String(item.name || "") == name)
				{
					return true;
				}
				i++;
			}
			return false;
		}

		private static function cloneCostume(src:Object):Object
		{
			var out:Object = {};
			var k:String;
			for (k in src)
			{
				if (k == "author")
				{
					continue;
				}
				out[k] = src[k];
			}
			if (src.paletteSwap)
			{
				out.paletteSwap = {
					"colors": (src.paletteSwap.colors as Array).concat(),
					"replacements": (src.paletteSwap.replacements as Array).concat()
				};
			}
			if (src.paletteSwapPA)
			{
				out.paletteSwapPA = {
					"colors": (src.paletteSwapPA.colors as Array).concat(),
					"replacements": (src.paletteSwapPA.replacements as Array).concat()
				};
			}
			return out;
		}

		/**
		 * Intercepts ResourceManager.getLibraryMC for Sandbag UI clips from misc2.swf
		 * (sandbag_charselect, sandbag_stock, sandbag_classic, sandbag_allstar, sandbag_event)
		 * and replaces their embedded 105x189 PA / 20x20 stock fills with Perhaps Sandbag base art.
		 */
		private function onOverrideLibraryMC(mcName:String):MovieClip
		{
			if (!m_active || !isEnabled() || m_inGetLib || !mcName)
			{
				return null;
			}
			var low:String = mcName.toLowerCase();
			if (low != "sandbag_charselect" && low != "sandbag_stock" && low != "sandbag_classic" &&
				low != "sandbag_classic_trophy" && low != "sandbag_allstar" && low != "sandbag_event")
			{
				return null;
			}
			var RM:Class = getRM();
			if (!RM)
			{
				return null;
			}
			var mc:MovieClip = null;
			m_inGetLib = true;
			try
			{
				mc = RM["getLibraryMC"](mcName) as MovieClip;
			}
			finally
			{
				m_inGetLib = false;
			}
			if (!mc)
			{
				return null;
			}
			replaceSandbagBitmapsInTree(mc);
			return mc;
		}

		private function onCssHook(ctx:Object):void
		{
			if (!m_active || !ctx)
			{
				return;
			}
			var charId:String = String(ctx.character || ctx.charName || ctx.id || "").toLowerCase();
			if (charId && charId != "sandbag")
			{
				return;
			}
			var target:DisplayObject = (ctx.portrait || ctx.mc || ctx.display || ctx.box) as DisplayObject;
			if (target)
			{
				replaceSandbagBitmapsInTree(target);
			}
		}

		private function onHealthboxHook(ctx:Object):void
		{
			if (!m_active || !isEnabled() || !ctx)
			{
				return;
			}
			var charId:String = String(ctx.statsName || ctx.character || "").toLowerCase();
			if (charId && charId != "sandbag")
			{
				return;
			}
			var target:DisplayObject = (ctx.healthBox || ctx.stock || ctx.mc || ctx.display) as DisplayObject;
			if (target)
			{
				replaceSandbagBitmapsInTree(target);
			}
		}

		/**
		 * Walks a DisplayObject tree and replaces any 105x189 GraphicsBitmapFill (sandbag_cssp)
		 * or 20x20 GraphicsBitmapFill (sandbag_stock0) with our Perhaps Sandbag base BitmapData.
		 */
		private function replaceSandbagBitmapsInTree(node:DisplayObject, depth:int = 6):void
		{
			if (!node || depth < 0)
			{
				return;
			}
			if (node is Bitmap)
			{
				var bmp:Bitmap = node as Bitmap;
				try
				{
					if (bmp.bitmapData)
					{
						var bw:int = bmp.bitmapData.width;
						var bh:int = bmp.bitmapData.height;
						if (m_patcher.paBitmapData && bw == 105 && bh == 189)
						{
							bmp.bitmapData = m_patcher.paBitmapData.clone();
						}
						else if (m_patcher.stockBitmapData && bw == 20 && bh == 20)
						{
							bmp.bitmapData = m_patcher.stockBitmapData.clone();
						}
					}
				}
				catch (bmpErr:*)
				{
				}
				return;
			}
			var g:Graphics = null;
			if (node is Shape)
			{
				g = (node as Shape).graphics;
			}
			else if (node is Sprite)
			{
				g = (node as Sprite).graphics;
			}
			if (g)
			{
				swapGraphicsBitmapFills(g);
			}
			if (node is DisplayObjectContainer)
			{
				var doc:DisplayObjectContainer = node as DisplayObjectContainer;
				var i:int = 0;
				while (i < doc.numChildren)
				{
					replaceSandbagBitmapsInTree(doc.getChildAt(i), depth - 1);
					i++;
				}
			}
		}

		private function swapGraphicsBitmapFills(g:Graphics):void
		{
			var data:Vector.<IGraphicsData> = null;
			try
			{
				data = g.readGraphicsData(false);
			}
			catch (e:*)
			{
				return;
			}
			if (!data || data.length == 0)
			{
				return;
			}
			var changed:Boolean = false;
			var i:int = 0;
			while (i < data.length)
			{
				var bf:GraphicsBitmapFill = data[i] as GraphicsBitmapFill;
				if (bf && bf.bitmapData)
				{
					try
					{
						var fw:int = bf.bitmapData.width;
						var fh:int = bf.bitmapData.height;
						if (m_patcher.paBitmapData && fw == 105 && fh == 189)
						{
							bf.bitmapData = m_patcher.paBitmapData.clone();
							changed = true;
						}
						else if (m_patcher.stockBitmapData && fw == 20 && fh == 20)
						{
							bf.bitmapData = m_patcher.stockBitmapData.clone();
							changed = true;
						}
					}
					catch (bfErr:*)
					{
					}
				}
				i++;
			}
			if (changed)
			{
				g.clear();
				g.drawGraphicsData(data);
			}
		}

		private function applySandbagUrlOverride(enable:Boolean):void
		{
			var RM:Class = getRM();
			if (!RM)
			{
				return;
			}
			try
			{
				var res:* = RM["getResourceByID"]("sandbag", false);
				if (!res)
				{
					return;
				}
				var want:String = enable ? SwfBitmapPatcher.PATCHED_REL : null;
				if (res.UrlOverride == want)
				{
					return;
				}
				if (res.Loaded)
				{
					RM["unloadResource"](res);
				}
				res.UrlOverride = want;
				trace("[perhaps_sandbag] sandbag UrlOverride=" + (want ? want : "stock"));
			}
			catch (err:*)
			{
				trace("[perhaps_sandbag] UrlOverride err=" + err);
			}
		}

		private function clearSandbagCostumeCache():void
		{
			var RM:Class = getRM();
			if (!RM)
			{
				return;
			}
			try
			{
				RM["clearMergedCostumeCache"]("sandbag");
			}
			catch (err:*)
			{
			}
		}

		private static function getRM():Class
		{
			try
			{
				return getDefinitionByName("com.mcleodgaming.ssf2.util.ResourceManager") as Class;
			}
			catch (e:*)
			{
				return null;
			}
			return null;
		}
	}
}
