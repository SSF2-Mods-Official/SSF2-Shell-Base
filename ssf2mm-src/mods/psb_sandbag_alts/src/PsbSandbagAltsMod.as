package
{
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.DisplayObject;
	import flash.display.DisplayObjectContainer;
	import flash.display.Graphics;
	import flash.display.GraphicsBitmapFill;
	import flash.display.IGraphicsData;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.utils.Dictionary;
	import flash.utils.getDefinitionByName;

	/**
	 * Project Sandbag Special Alts for 1.4.0.1 Sandbag:
	 *  - Command Bag (Commander Video reference, from PSB 1.0.3.2 PSCC2.swf)
	 *  - Milk Bag (from PSB 1.0.3.2 PSCC3.swf)
	 *
	 * Registers both as special sprite-swap costumes directly on Sandbag's costume list.
	 * Works per-player (so Vanilla Sandbag, Command Bag, Milk Bag, and Perhaps Sandbag
	 * can all coexist in the same match!) and cleanly restores pristine bitmaps when
	 * cycling back to regular Sandbag costumes on the CSS.
	 */
	public class PsbSandbagAltsMod extends Sprite
	{
		private static const CMD_PACK_REL:String = "data/ssf2mm/psb_sandbag_alts/command_bag.psba";
		private static const MILK_PACK_REL:String = "data/ssf2mm/psb_sandbag_alts/milk_bag.psba";
		private static const PATCH_TRY_SWAP:String = "psb_sandbag_alts.trySwap";

		private var m_host:*;
		private var m_packs:Object;
		private var m_pristineGraphics:Dictionary;
		private var m_pristineBitmaps:Dictionary;
		private var m_swappedChars:Dictionary;

		public function PsbSandbagAltsMod()
		{
			super();
			m_packs = {};
			m_pristineGraphics = new Dictionary(true);
			m_pristineBitmaps = new Dictionary(true);
			m_swappedChars = new Dictionary(true);
		}

		public function onBoot(host:*):void
		{
			m_host = host;
			if (!host)
			{
				return;
			}

			var cmdPack:SpriteAltPack = new SpriteAltPack("command_bag", "Command Bag");
			if (cmdPack.load(CMD_PACK_REL))
			{
				m_packs["command_bag"] = cmdPack;
			}
			var milkPack:SpriteAltPack = new SpriteAltPack("milk_bag", "Milk Bag");
			if (milkPack.load(MILK_PACK_REL))
			{
				m_packs["milk_bag"] = milkPack;
			}

			host.addHook("AFTER_BOOT", onAfterBoot);
			host.addHook("COSTUME_LIST_MERGE", onCostumeListMerge);
			host.addHook("BEFORE_STANCE_PAINT", onBeforeStancePaint);
			host.addHook("BEFORE_HEALTHBOX_PAINT", onBeforeHealthBoxPaint);
			host.patch(PATCH_TRY_SWAP, trySwapDisplayObject);

			clearSandbagCostumeCache();
			trace("[psb_sandbag_alts] booted command_bag=" + Boolean(m_packs["command_bag"]) +
				" milk_bag=" + Boolean(m_packs["milk_bag"]));
		}

		public function onUnload():void
		{
			if (m_host)
			{
				try
				{
					m_host.patch(PATCH_TRY_SWAP, null);
				}
				catch (e:*)
				{
				}
			}
			clearSandbagCostumeCache();
			trace("[psb_sandbag_alts] unloaded");
		}

		private function onAfterBoot(ctx:Object):void
		{
			clearSandbagCostumeCache();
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

			appendAltIfMissing(list, "command_bag", "Command Bag");
			appendAltIfMissing(list, "milk_bag", "Milk Bag");
		}

		private function appendAltIfMissing(list:Array, swapId:String, displayName:String):void
		{
			if (!m_packs[swapId])
			{
				return;
			}
			var i:int = 0;
			while (i < list.length)
			{
				var item:Object = list[i];
				if (item && String(item.psbSpriteSwap || "") == swapId)
				{
					return;
				}
				i++;
			}
			var swapData:Object = {
				"colors": [],
				"replacements": [],
				"_psbSpriteSwap": swapId
			};
			var swapDataPA:Object = {
				"colors": [],
				"replacements": [],
				"_psbSpriteSwap": swapId
			};
			list.push({
				"name": displayName,
				"profile": displayName,
				"author": "Project Sandbag",
				"psbSpriteSwap": swapId,
				"paletteSwap": swapData,
				"paletteSwapPA": swapDataPA
			});
		}

		private function getPackForPalette(paletteData:Object, costumeName:String = null):SpriteAltPack
		{
			var swapId:String = null;
			if (paletteData && paletteData._psbSpriteSwap)
			{
				swapId = String(paletteData._psbSpriteSwap);
			}
			else if (costumeName)
			{
				var low:String = costumeName.toLowerCase();
				if (low == "command bag")
				{
					swapId = "command_bag";
				}
				else if (low == "milk bag")
				{
					swapId = "milk_bag";
				}
			}
			if (!swapId)
			{
				return null;
			}
			return m_packs[swapId] as SpriteAltPack;
		}

		/**
		 * Intercepts in-game Sandbag stance painting per character instance.
		 */
		private function onBeforeStancePaint(ctx:Object):void
		{
			if (!ctx)
			{
				return;
			}
			var statsName:String = String(ctx.statsName || "").toLowerCase();
			if (statsName != "sandbag")
			{
				return;
			}
			var ch:* = ctx.character;
			if (!ch)
			{
				return;
			}

			var pack:SpriteAltPack = getPackForPalette(ctx.paletteSwapData);
			if (!pack)
			{
				// If this character instance was previously swapped, restore pristine bitmaps
				if (m_swappedChars[ch])
				{
					var stanceRestore:DisplayObject = getStanceObject(ch);
					if (stanceRestore)
					{
						restoreTree(stanceRestore, 14);
					}
					delete m_swappedChars[ch];
				}
				return;
			}

			m_swappedChars[ch] = pack.id;
			var stance:DisplayObject = getStanceObject(ch);
			if (stance)
			{
				swapTree(stance, pack, 14, false);
			}
			// Also handle Star KO / Screen KO / reflection overlays if active
			try
			{
				if (ch.m_starKOMC && ch.m_starKOMC.parent)
				{
					swapTree(ch.m_starKOMC as DisplayObject, pack, 10, false);
				}
				if (ch.m_screenKOHolder && ch.m_screenKOHolder.numChildren > 0)
				{
					swapTree(ch.m_screenKOHolder as DisplayObject, pack, 10, false);
				}
				if (ch.m_reflectionEffect && ch.m_reflectionEffect.visible)
				{
					swapTree(ch.m_reflectionEffect as DisplayObject, pack, 10, false);
				}
			}
			catch (fxErr:*)
			{
			}
			// Refresh stock icons on HUD if needed, then cancel vanilla palette swap
			try
			{
				if (ch.updateLivesDisplay is Function)
				{
					ch.updateLivesDisplay();
				}
			}
			catch (livesErr:*)
			{
			}
			ctx.cancel = true;
		}

		private static function getStanceObject(ch:*):DisplayObject
		{
			try
			{
				if (ch.MC && ch.MC.stance)
				{
					return ch.MC.stance as DisplayObject;
				}
				if (ch.m_sprite && ch.m_sprite.stance)
				{
					return ch.m_sprite.stance as DisplayObject;
				}
			}
			catch (e:*)
			{
			}
			return null;
		}

		/**
		 * Intercepts HUD healthbox portrait & stock icon painting.
		 */
		private function onBeforeHealthBoxPaint(ctx:Object):void
		{
			if (!ctx)
			{
				return;
			}
			var pack:SpriteAltPack = getPackForPalette(ctx.palette, String(ctx.costumeName || ""));
			if (!pack)
			{
				return;
			}
			var charHead:DisplayObject = ctx.charHead as DisplayObject;
			if (charHead)
			{
				swapTree(charHead, pack, 10, false);
			}
			var healthBox:DisplayObject = ctx.healthBox as DisplayObject;
			if (healthBox)
			{
				swapTree(healthBox, pack, 10, false);
			}
			ctx.cancel = true;
		}

		/**
		 * Called by PaletteDeep.replacePaletteDeepStock and CostumeSelectorTiles (stock icons).
		 * Returns true if this paletteData is a sprite-swap alt (and was handled here),
		 * or restores pristine bitmaps and returns false so normal palette swapping runs untouched.
		 */
		private function trySwapDisplayObject(
			root:DisplayObject,
			paletteData:Object,
			recursion:int = 12,
			smoothing:Boolean = false
		):Boolean
		{
			var pack:SpriteAltPack = getPackForPalette(paletteData);
			if (pack)
			{
				if (root)
				{
					swapTree(root, pack, recursion, smoothing);
				}
				return true;
			}

			// Not a sprite-swap alt: if this tree was previously sprite-swapped, restore pristine first
			if (root)
			{
				restoreTree(root, recursion);
			}
			return false;
		}

		private function swapTree(node:DisplayObject, pack:SpriteAltPack, depth:int, smoothing:Boolean):void
		{
			if (!node || depth < 0)
			{
				return;
			}
			if (node is Bitmap)
			{
				var bmp:Bitmap = node as Bitmap;
				var cur:BitmapData = bmp.bitmapData;
				if (cur)
				{
					var srcBd:BitmapData = (m_pristineBitmaps[bmp] as BitmapData) || cur;
					var rep:BitmapData = pack.resolveSwap(srcBd);
					if (rep)
					{
						if (!m_pristineBitmaps[bmp])
						{
							m_pristineBitmaps[bmp] = cur;
						}
						if (bmp.bitmapData !== rep)
						{
							bmp.bitmapData = rep;
						}
						bmp.smoothing = smoothing;
					}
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
				swapGraphics(node, g, pack, smoothing);
			}

			if (node is DisplayObjectContainer)
			{
				var doc:DisplayObjectContainer = node as DisplayObjectContainer;
				var i:int = 0;
				while (i < doc.numChildren)
				{
					swapTree(doc.getChildAt(i), pack, depth - 1, smoothing);
					i++;
				}
			}
		}

		private function swapGraphics(owner:DisplayObject, g:Graphics, pack:SpriteAltPack, smoothing:Boolean):void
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

			var savedOriginals:Array = m_pristineGraphics[owner] as Array;
			var changed:Boolean = false;
			var needSave:Boolean = (savedOriginals == null);
			var newOriginals:Array = needSave ? [] : savedOriginals;

			var i:int = 0;
			while (i < data.length)
			{
				var bf:GraphicsBitmapFill = data[i] as GraphicsBitmapFill;
				if (bf && bf.bitmapData)
				{
					var baseBd:BitmapData = (!needSave && i < savedOriginals.length && savedOriginals[i])
						? (savedOriginals[i] as BitmapData)
						: bf.bitmapData;
					var rep:BitmapData = pack.resolveSwap(baseBd);
					if (rep)
					{
						if (needSave)
						{
							newOriginals[i] = baseBd;
						}
						if (bf.bitmapData !== rep || bf.smooth != smoothing)
						{
							bf.bitmapData = rep;
							bf.smooth = smoothing;
							changed = true;
						}
					}
				}
				i++;
			}

			if (changed)
			{
				if (needSave && newOriginals.length > 0)
				{
					m_pristineGraphics[owner] = newOriginals;
				}
				g.clear();
				g.drawGraphicsData(data);
			}
		}

		private function restoreTree(node:DisplayObject, depth:int):void
		{
			if (!node || depth < 0)
			{
				return;
			}
			if (node is Bitmap)
			{
				var bmp:Bitmap = node as Bitmap;
				var origBmp:BitmapData = m_pristineBitmaps[bmp] as BitmapData;
				if (origBmp)
				{
					bmp.bitmapData = origBmp;
					delete m_pristineBitmaps[bmp];
				}
				return;
			}

			var savedOriginals:Array = m_pristineGraphics[node] as Array;
			if (savedOriginals)
			{
				var g:Graphics = (node is Shape) ? (node as Shape).graphics : ((node is Sprite) ? (node as Sprite).graphics : null);
				if (g)
				{
					try
					{
						var data:Vector.<IGraphicsData> = g.readGraphicsData(false);
						if (data && data.length > 0)
						{
							var restored:Boolean = false;
							var j:int = 0;
							while (j < data.length && j < savedOriginals.length)
							{
								var bf:GraphicsBitmapFill = data[j] as GraphicsBitmapFill;
								var obd:BitmapData = savedOriginals[j] as BitmapData;
								if (bf && obd)
								{
									bf.bitmapData = obd;
									restored = true;
								}
								j++;
							}
							if (restored)
							{
								g.clear();
								g.drawGraphicsData(data);
							}
						}
					}
					catch (e:*)
					{
					}
				}
				delete m_pristineGraphics[node];
			}

			if (node is DisplayObjectContainer)
			{
				var doc:DisplayObjectContainer = node as DisplayObjectContainer;
				var i:int = 0;
				while (i < doc.numChildren)
				{
					restoreTree(doc.getChildAt(i), depth - 1);
					i++;
				}
			}
		}

		private static function clearSandbagCostumeCache():void
		{
			try
			{
				var RM:Class = getDefinitionByName("com.mcleodgaming.ssf2.util.ResourceManager") as Class;
				if (RM && RM["clearMergedCostumeCache"] is Function)
				{
					RM["clearMergedCostumeCache"]("sandbag");
				}
			}
			catch (err:*)
			{
			}
		}
	}
}
