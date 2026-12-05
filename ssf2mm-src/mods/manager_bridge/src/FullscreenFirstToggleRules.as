package
{
	/**
	 * Pure maximize→fullscreen gates (AIR fixture + live StreamLaunchPrefs).
	 * First cold maximize must enter; leave-grace maximize must restore default size.
	 */
	public class FullscreenFirstToggleRules
	{
		/** Grace after fullscreen off before a maximize may enter again (ms). */
		public static const LEAVE_GRACE_MS:int = 800;

		/** Extra suppress window so the leave maximize cannot re-arm enter. */
		public static const SUPPRESS_ENTER_MS:int = 1000;

		/** Default SSF2 stage size (windowed content). */
		public static const DEFAULT_STAGE_W:int = 850;

		public static const DEFAULT_STAGE_H:int = 480;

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

		/** Leaving fullscreen must force default windowed content size (not leftover maximize). */
		public static function leaveRestoresDefaultSize():Boolean
		{
			return true;
		}

		/**
		 * Windowed client size after fullscreen exit.
		 * Main.Width/Height are the 640×360 stage. Using them as the window
		 * shrinks the client (live: content=640x360). Default window is 850×480.
		 * A larger Main reading (custom stage) still wins.
		 */
		public static function defaultWindowContentSize(mainW:Number, mainH:Number):Object
		{
			var w:int;
			var h:int;
			w = (mainW > 0 && !isNaN(mainW)) ? int(mainW) : 0;
			h = (mainH > 0 && !isNaN(mainH)) ? int(mainH) : 0;
			if (w < DEFAULT_STAGE_W || h < DEFAULT_STAGE_H)
			{
				return { w:DEFAULT_STAGE_W, h:DEFAULT_STAGE_H };
			};
			return { w:w, h:h };
		}

		/**
		 * Outer NativeWindow size from content size + chrome deltas.
		 * chromeW/H = windowSize - stageSize (title bar / borders).
		 */
		public static function windowSizeForContent(
			contentW:int,
			contentH:int,
			chromeW:int,
			chromeH:int):Object
		{
			var ow:int;
			var oh:int;
			ow = contentW + ((chromeW > 0) ? chromeW : 0);
			oh = contentH + ((chromeH > 0) ? chromeH : 0);
			if (ow < contentW)
			{
				ow = contentW;
			};
			if (oh < contentH)
			{
				oh = contentH;
			};
			return { w:ow, h:oh };
		}
	}
}
