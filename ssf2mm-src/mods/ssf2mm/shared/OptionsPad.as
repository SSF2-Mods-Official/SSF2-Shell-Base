package ssf2mm.shared
{
	/**
	 * The Options left/right ring. Stock nodes stay the mapper's nodes.
	 * insert places a button by clip x and relinks Left and Right.
	 * my_jukebox is always last. mod_menu is the node before it.
	 */
	public class OptionsPad
	{
		/** Every Options show joins again. Skip only when the menu box or the clip is missing. */
		public static function showPlan(hasMenu:Boolean, hasClip:Boolean):String
		{
			if (!hasMenu || !hasClip)
			{
				return "skip";
			};
			return "join";
		}

		public static function insert(start:*, node:*):Boolean
		{
			var ring:Array;
			var i:int;
			var at:int;
			var x:Number;
			if (!start || !node || !node.clip)
			{
				return false;
			};
			ring = collect(start);
			if (ring.length == 0)
			{
				return false;
			};
			i = 0;
			while (i < ring.length)
			{
				if (ring[i].clip == node.clip)
				{
					return true;
				};
				i++;
			};
			x = Number(node.clip.x);
			at = ring.length;
			i = 0;
			while (i < ring.length)
			{
				if (Number(ring[i].clip.x) > x)
				{
					at = i;
					break;
				};
				i++;
			};
			if (String(node.clip.name) == "my_jukebox")
			{
				at = ring.length;
			};
			if (String(node.clip.name) == "mod_menu")
			{
				at = ring.length;
				i = 0;
				while (i < ring.length)
				{
					if (ring[i].clip && String(ring[i].clip.name) == "my_jukebox")
					{
						at = i;
						break;
					};
					i++;
				};
			};
			ring.splice(at, 0, node);
			link(ring);
			return has(start, String(node.clip.name));
		}

		public static function has(start:*, name:String):Boolean
		{
			return collectNames(start).indexOf(name) >= 0;
		}

		public static function collectNames(start:*):Array
		{
			var ring:Array;
			var names:Array;
			var i:int;
			ring = collect(start);
			names = [];
			i = 0;
			while (i < ring.length)
			{
				names.push(ring[i].clip ? String(ring[i].clip.name) : "");
				i++;
			};
			return names;
		}

		private static function collect(start:*):Array
		{
			var ring:Array;
			var node:*;
			var guard:int;
			ring = [];
			node = start;
			guard = 0;
			while (node && guard < 12)
			{
				if (ring.indexOf(node) >= 0)
				{
					break;
				};
				ring.push(node);
				node = rightOf(node);
				guard++;
			};
			return ring;
		}

		private static function rightOf(node:*):*
		{
			var list:Array;
			try
			{
				list = node.Right as Array;
			}
			catch (err:*)
			{
				return null;
			};
			if (!list || list.length == 0)
			{
				return null;
			};
			return list[0];
		}

		private static function link(ring:Array):void
		{
			var i:int;
			var n:int;
			n = ring.length;
			i = 0;
			while (i < n)
			{
				ring[i].Left = [ring[(i + n - 1) % n]];
				ring[i].Right = [ring[(i + 1) % n]];
				i++;
			};
		}
	}
}
