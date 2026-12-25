package
{
	import flash.events.EventDispatcher;
	import flash.events.MouseEvent;

	/**
	 * The five hub rows and the click that opens each one.
	 * A row with no handler leaves screenFor empty.
	 */
	public class HubRows
	{
		public static function screens():Array
		{
			return ["mods", "background", "css", "music", "stage", "intros", "recordings", "audio"];
		}

		public static function screenFor(index:int):String
		{
			var rows:Array;
			rows = screens();
			if (index < 0 || index >= rows.length)
			{
				return "";
			};
			return String(rows[index]);
		}

		/** Options-style line for desc_txt. One sentence per hub row. */
		public static function blurb(index:int):String
		{
			var lines:Array;
			lines = [
				"Turn installed mods on or off.",
				"Pick the picture behind the menus.",
				"Change the characters on the character select screen.",
				"Change the songs that play on the menus.",
				"Change the stages on the stage select screen.",
				"Pick which boot intros play, preview them, or open the intros folder.",
				"Configure auto match recordings, video quality, retention limit, and Ctrl+Shift+R.",
				"Switch announcer and sound effect packs, or open their folders."
			];
			if (index < 0 || index >= lines.length)
			{
				return "";
			};
			return String(lines[index]);
		}

		public static function modsOrigin():Number
		{
			return -155;
		}

		public static function visibleBottom(origin:Number, view:int, step:Number, rowH:Number):Number
		{
			if (view < 1)
			{
				return origin;
			};
			return origin + (view - 1) * step + rowH;
		}

		public static function thumbBox(count:int, index:int, view:int, track:Number):Object
		{
			var h:Number;
			var top:int;
			var max:int;
			var y:Number;
			h = track;
			y = 0;
			if (count > view && view > 0 && track > 0)
			{
				h = track * view / count;
				if (h < 16)
				{
					h = 16;
				};
				if (h > track)
				{
					h = track;
				};
				top = 0;
				if (index >= view)
				{
					top = index - view + 1;
				};
				max = count - view;
				if (top > max)
				{
					top = max;
				};
				if (max > 0)
				{
					y = top / max * (track - h);
				};
			};
			return {"h": h, "y": y};
		}

		public static function listY(count:int, index:int, view:int, step:Number):Number
		{
			var top:Number;
			var max:Number;
			if (count <= view || view < 1 || step <= 0)
			{
				return 0;
			};
			top = 0;
			if (index >= view)
			{
				top = (index - view + 1) * step;
			};
			max = (count - view) * step;
			if (top > max)
			{
				top = max;
			};
			if (top < 0)
			{
				top = 0;
			};
			return -top;
		}

		public static function rosterCell(rows:int, cell:Number, band:Number):Number
		{
			var fit:Number;
			if (rows > 4 && band > 0)
			{
				fit = band / rows;
				if (fit > 0 && fit < cell)
				{
					return fit;
				};
			};
			return cell;
		}

		public static function versusCell(saved:Number, fitted:Number):Number
		{
			if (saved > 0 && saved < fitted)
			{
				return saved;
			};
			return fitted;
		}

		public static function toggleIds(list:Array):Array
		{
			var out:Array;
			var i:int;
			var info:*;
			var id:String;
			out = [];
			if (!list)
			{
				return out;
			};
			i = 0;
			while (i < list.length)
			{
				info = list[i];
				id = "";
				try
				{
					id = info ? String(info.id || info.name || "") : "";
				}
				catch (err:*)
				{
					id = "";
				};
				if (id && id != "mod_menu")
				{
					out.push(info);
				};
				i++;
			};
			return out;
		}

		public static function bindClick(target:EventDispatcher, index:int, handler:Function):String
		{
			if (!target || handler == null)
			{
				return "";
			};
			target.addEventListener(MouseEvent.CLICK, handler);
			return screenFor(index);
		}
	}
}
