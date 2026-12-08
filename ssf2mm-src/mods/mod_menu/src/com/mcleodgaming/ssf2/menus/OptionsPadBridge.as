package com.mcleodgaming.ssf2.menus
{
	import flash.display.MovieClip;
	import flash.utils.Dictionary;
	import flash.utils.setTimeout;

	import ssf2mm.shared.EngineRefs;

	/**
	 * Asks OptionsMenu.joinPad to put a clip on the stock left/right ring.
	 * The mapper field stays on the engine class.
	 */
	public class OptionsPadBridge
	{
		private static var m_drawn:Dictionary;
		private static var m_restore:Boolean;

		public static function attach(menu:*, clip:MovieClip, over:Function, outFn:Function, press:Function):Boolean
		{
			var ok:Boolean;
			var drawn:Number;
			if (!clip || !menu || !(menu.joinPad is Function))
			{
				EngineRefs.gameLog("[options_pad] join name=" + (clip ? clip.name : "") + " ok=0 via=no-join");
				return false;
			};
			ok = false;
			drawn = clip.x;
			if (!m_drawn)
			{
				m_drawn = new Dictionary();
			};
			m_drawn[clip] = drawn;
			clip.x = sortX(clip.name, drawn);
			try
			{
				ok = Boolean(menu.joinPad(clip, over, outFn, press));
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[options_pad] join name=" + clip.name + " ok=0 via=throw");
				ok = false;
			};
			if (!m_restore)
			{
				m_restore = true;
				setTimeout(restoreDrawn, 1);
			};
			return ok;
		}

		/** Join-time x. My Jukebox sorts last. Mod Menu sorts on the node before it. */
		private static function sortX(name:String, drawn:Number):Number
		{
			if (name == "mod_menu")
			{
				return 100000;
			};
			if (name == "my_jukebox")
			{
				return 100001;
			};
			return drawn;
		}

		private static function restoreDrawn():void
		{
			var clip:*;
			m_restore = false;
			if (!m_drawn)
			{
				return;
			};
			for (clip in m_drawn)
			{
				clip.x = Number(m_drawn[clip]);
			};
			m_drawn = new Dictionary();
		}
	}
}
