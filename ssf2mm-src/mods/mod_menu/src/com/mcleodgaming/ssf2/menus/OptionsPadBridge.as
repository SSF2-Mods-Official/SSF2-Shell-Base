package com.mcleodgaming.ssf2.menus
{
	import flash.display.MovieClip;

	import _shared.EngineRefs;

	/**
	 * Asks OptionsMenu.joinPad to put a clip on the stock left/right ring.
	 * The mapper field stays on the engine class.
	 */
	public class OptionsPadBridge
	{
		public static function attach(menu:*, clip:MovieClip, over:Function, outFn:Function, press:Function):Boolean
		{
			var ok:Boolean;
			if (!clip || !menu || !(menu.joinPad is Function))
			{
				EngineRefs.gameLog("[options_pad] join name=" + (clip ? clip.name : "") + " ok=0 via=no-join");
				return false;
			};
			ok = false;
			try
			{
				ok = Boolean(menu.joinPad(clip, over, outFn, press));
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[options_pad] join name=" + clip.name + " ok=0 via=throw");
				ok = false;
			};
			return ok;
		}
	}
}
