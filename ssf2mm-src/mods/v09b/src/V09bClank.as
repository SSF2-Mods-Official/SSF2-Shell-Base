package
{
	/**
	 * 0.9b clank power is 8 + 5 × priority for priorities 0 through 7.
	 * Priority -1 and anything above 7 keep the charged damage.
	 */
	public class V09bClank
	{
		public static function damage(isNine:Boolean, priority:int, charged:Number):Number
		{
			if (isNine && priority > -1 && priority <= 7)
			{
				return 8 + 5 * priority;
			};
			return charged;
		}
	}
}
