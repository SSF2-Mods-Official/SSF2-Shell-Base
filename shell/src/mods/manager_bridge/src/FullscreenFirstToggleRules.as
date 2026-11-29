package
{
	/**
	 * Pure maximize→fullscreen gates (AIR fixture + live StreamLaunchPrefs).
	 * First cold maximize must enter; leave-grace maximize must only restore.
	 */
	public class FullscreenFirstToggleRules
	{
		/** Grace after fullscreen off before a maximize may enter again (ms). */
		public static const LEAVE_GRACE_MS:int = 800;

		/** Extra suppress window so the leave maximize cannot re-arm enter. */
		public static const SUPPRESS_ENTER_MS:int = 1000;

		/**
		 * @return "ignore" | "leave-keep" | "enter"
		 */
		public static function maximizeAction(
			alreadyFullscreen:Boolean,
			arming:Boolean,
			wasFullscreen:Boolean,
			leftAgoMs:int,
			suppressRemainingMs:int):String
		{
			if (arming || alreadyFullscreen)
			{
				return "ignore";
			};
			if (suppressRemainingMs > 0)
			{
				return "leave-keep";
			};
			if (wasFullscreen || leftAgoMs < LEAVE_GRACE_MS)
			{
				return "leave-keep";
			};
			return "enter";
		}

		/** Enter fullscreen on the same user-gesture stack as maximize (no timer). */
		public static function enterUsesSyncGesture():Boolean
		{
			return true;
		}

		/** First cold maximize from windowed must enter. */
		public static function firstColdMaximizeEnters():Boolean
		{
			return maximizeAction(false, false, false, 99999, 0) == "enter";
		}
	}
}
