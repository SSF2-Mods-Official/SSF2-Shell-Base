package com.mcleodgaming.ssf2.util
{
	import flash.display.DisplayObject;
	import flash.display.MovieClip;
	import flash.display.Bitmap;
	import ssf2mm.shared.EngineRefs;
	import com.mcleodgaming.ssf2.*;

	/**
	 * After setPlayer/changePic, replace a Mario/rand fallback in the player-box pic
	 * with the pack's folder charselect.png. Engine changePic must not leave Mario for
	 * mapped expansions; this is the mod belt-and-suspenders + probe surface check.
	 */
	public class ExpansionCssPaPaint
	{
		/**
		 * @return true when folder charselect was parked on the port (not Mario).
		 */
		public static function paintPort(menu:*, port:int, rosterId:String, via:String = "select"):Boolean
		{
			var mc:MovieClip;
			var boxes:*;
			var charDisplay:MovieClip;
			var pic:MovieClip;
			var old:DisplayObject;
			var bmp:Bitmap;
			var w:int;
			var h:int;
			if (!menu || port < 1 || !rosterId || ExpansionPickReadyRules.isStockOrJunkId(rosterId))
			{
				return false;
			};
			mc = ExpansionFolderUi.tryFolderAssetMC(rosterId, "charselect");
			if (!mc)
			{
				return false;
			};
			try
			{
				/* Public getter — m_charSelectionBoxes is protected across SWF (#1069). */
				try
				{
					boxes = menu.CharSelectionBoxes;
				}
				catch (boxErr:*)
				{
					boxes = null;
				};
				if (!boxes)
				{
					try
					{
						boxes = menu["CharSelectionBoxes"];
					}
					catch (box2:*)
					{
						boxes = null;
					};
				};
				if (!boxes || port > boxes.length)
				{
					logLine("pa_paint fail id=" + rosterId + " via=no-boxes");
					return false;
				};
				charDisplay = boxes[port - 1] as MovieClip;
				if (!charDisplay)
				{
					return false;
				};
				pic = null;
				try
				{
					pic = MovieClip(charDisplay.pic);
				}
				catch (picProp:*)
				{
					pic = MovieClip(charDisplay.getChildByName("pic"));
				};
				if (!pic)
				{
					logLine("pa_paint fail id=" + rosterId + " via=no-pic");
					return false;
				};
				old = pic.getChildByName("mc_pa");
				if (old && old.parent == pic)
				{
					pic.removeChild(old);
				};
				old = pic.getChildByName("mc");
				if (old && old.parent == pic)
				{
					pic.removeChild(old);
				};
				mc.name = "mc";
				mc.mouseChildren = false;
				mc.mouseEnabled = false;
				pic.addChild(mc);
				w = 0;
				h = 0;
				if (mc.numChildren > 0)
				{
					bmp = mc.getChildAt(0) as Bitmap;
					if (bmp && bmp.bitmapData)
					{
						w = bmp.bitmapData.width;
						h = bmp.bitmapData.height;
					};
				};
				logLine("pa_paint id=" + rosterId + " port=" + port
					+ " w=" + w + " h=" + h + " surface=folder via=" + via);
				return w >= 64 && h >= 64;
			}
			catch (paintErr:*)
			{
				logLine("pa_paint fail id=" + rosterId + " " + paintErr);
				return false;
			};
		}

		private static function logLine(msg:String):void
		{
			try
			{
				EngineRefs.gameLog("[pick_ready] " + msg);
			}
			catch (e:*)
			{
				try
				{
					GameLog.write("[pick_ready] " + msg);
				}
				catch (g:*)
				{
				};
			};
		}
	}
}
