package
{
	import flash.events.EventDispatcher;
	import flash.events.MouseEvent;

	/**
	 * The four hub rows and the click that opens each one.
	 * A row with no handler leaves screenFor empty.
	 */
	public class HubRows
	{
		public static function screens():Array
		{
			return ["mods", "stage", "css", "background"];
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
