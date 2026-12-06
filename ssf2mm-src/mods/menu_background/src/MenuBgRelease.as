package
{
	/** Stops the stage clips from the last menu background before a new one is painted. */
	public class MenuBgRelease
	{
		public static function release(entries:Array, nextId:String):Array
		{
			var dropped:Array;
			var seen:Object;
			var i:int;
			var entry:Object;
			var clip:*;
			var id:String;
			dropped = [];
			seen = {};
			i = 0;
			while (entries && i < entries.length)
			{
				entry = entries[i] as Object;
				i++;
				if (!entry)
				{
					continue;
				};
				id = entry.id ? String(entry.id) : "";
				clip = entry.clip;
				if (clip && id != nextId)
				{
					try
					{
						if (clip.stop is Function)
						{
							clip.stop();
						};
					}
					catch (stopErr:*)
					{
					};
					try
					{
						clip.playing = false;
					}
					catch (playErr:*)
					{
					};
				};
				if (id && id != nextId && !seen[id])
				{
					seen[id] = true;
					dropped.push(id);
				};
			};
			return (dropped);
		}

		public static function stillPlaying(entries:Array):int
		{
			var n:int;
			var i:int;
			var entry:Object;
			var clip:*;
			n = 0;
			i = 0;
			while (entries && i < entries.length)
			{
				entry = entries[i] as Object;
				i++;
				clip = entry ? entry.clip : null;
				if (clip && clip.playing)
				{
					n++;
				};
			};
			return (n);
		}
	}
}
