package
{
	/** Which menu track stays up. An empty result means the caller picks once. */
	public class MenuReplay
	{
		public static function keepId(currentId:String, pinnedId:String, songs:Array):String
		{
			if (listed(pinnedId, songs))
			{
				return (pinnedId);
			};
			if (listed(currentId, songs))
			{
				return (currentId);
			};
			if (!songs || songs.length < 1)
			{
				if (isStockMenu(pinnedId))
				{
					return (pinnedId);
				};
				if (isStockMenu(currentId))
				{
					return (currentId);
				};
			};
			return ("");
		}

		/** Next Menu Music id after the track that just ended. One song repeats. The last wraps. */
		public static function nextId(currentId:String, songs:Array):String
		{
			var i:int;
			var n:int;
			if (!songs || songs.length < 1)
			{
				return ("");
			};
			n = songs.length;
			if (n == 1)
			{
				return (String(songs[0]));
			};
			i = 0;
			while (i < n)
			{
				if (String(songs[i]) == currentId)
				{
					return (String(songs[(i + 1) % n]));
				};
				i++;
			};
			return (String(songs[0]));
		}

		public static function isStockMenu(id:String):Boolean
		{
			return (id == "menumusic" || id == "menumusic1" || id == "menumusic2" || id == "meleemenu2");
		}

		private static function listed(id:String, songs:Array):Boolean
		{
			var i:int;
			if (!id || id.length < 1 || !songs)
			{
				return (false);
			};
			i = 0;
			while (i < songs.length)
			{
				if (String(songs[i]) == id)
				{
					return (true);
				};
				i++;
			};
			return (false);
		}
	}
}
