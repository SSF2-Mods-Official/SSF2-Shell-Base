package ssf2mm.shared
{
	/** One log line per key. Later calls with the same key stay quiet. */
	public class LogOnce
	{
		private static var s_seen:Object = {};

		public static function allow(key:String):Boolean
		{
			if (s_seen[key])
			{
				return false;
			};
			s_seen[key] = true;
			return true;
		}
	}
}
