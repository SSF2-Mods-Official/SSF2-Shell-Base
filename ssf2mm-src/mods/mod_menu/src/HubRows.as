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
