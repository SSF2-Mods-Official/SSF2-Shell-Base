package
{
	import flash.display.DisplayObjectContainer;

	/** A hash entry counts only when it has drawn art. A blank MovieClip does not. */
	public class IconCount
	{
		public static function drawn(clip:*):Boolean
		{
			var box:DisplayObjectContainer;
			if (!clip)
			{
				return (false);
			};
			box = clip as DisplayObjectContainer;
			if (!box)
			{
				return (true);
			};
			return (box.numChildren > 0);
		}

		public static function count(hash:Object):int
		{
			var id:String;
			var n:int;
			if (!hash)
			{
				return (0);
			};
			n = 0;
			for (id in hash)
			{
				if (drawn(hash[id]))
				{
					n++;
				};
			};
			return (n);
		}
	}
}
