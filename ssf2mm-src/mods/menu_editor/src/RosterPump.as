package
{
	/** How many roster icons one retry may add, and when stalled retries should release the mask. */
	public class RosterPump
	{
		public static const SLICE:int = 16;
		public static const STALL_LIMIT:int = 12;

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

		public static function nextStall(prevHash:int, nextHash:int, stall:int):int
		{
			if (nextHash > prevHash)
			{
				return (0);
			};
			return (stall + 1);
		}

		public static function isStalled(stall:int):Boolean
		{
			return (stall >= STALL_LIMIT);
		}
	}
}
