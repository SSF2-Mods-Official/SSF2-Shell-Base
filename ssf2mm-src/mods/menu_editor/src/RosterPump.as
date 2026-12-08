package
{
	/** How many roster icons one retry may add. The old warm cap left the hash at 120. */
	public class RosterPump
	{
		public static const SLICE:int = 16;

		public static function afterSlice(hashCount:int, need:int):int
		{
			var next:int;
			if (need < 1 || hashCount >= need)
			{
				return (hashCount);
			};
			next = hashCount + SLICE;
			if (next > need)
			{
				next = need;
			};
			return (next);
		}
	}
}
