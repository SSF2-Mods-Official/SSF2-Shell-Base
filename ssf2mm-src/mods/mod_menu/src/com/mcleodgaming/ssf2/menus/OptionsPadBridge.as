package com.mcleodgaming.ssf2.menus
{
	import flash.display.MovieClip;

	import com.mcleodgaming.ssf2.audio.SoundQueue;
	import com.mcleodgaming.ssf2.controllers.MenuController;

	import _shared.EngineRefs;
	import _shared.OptionsPad;

	/**
	 * Reads the Options menu mapper (protected on Menu) and adds one clip
	 * with the same hover, out, press, and back slots the stock buttons use.
	 */
	public class OptionsPadBridge extends Menu
	{
		public static function attach(menu:*, clip:MovieClip, over:Function, outFn:Function, press:Function):Boolean
		{
			var map:*;
			var start:*;
			var node:MenuMapperNode;
			var ok:Boolean;
			var names:Array;
			if (!clip)
			{
				return false;
			};
			map = mapper(menu);
			start = map ? map.currentNode : null;
			if (!start && map)
			{
				start = map.startNode;
			};
			if (!start)
			{
				EngineRefs.gameLog("[options_pad] join name=" + clip.name + " ok=0 ring=");
				return false;
			};
			node = new MenuMapperNode(clip);
			node.updateNodes(null, null, null, null, over, outFn, press, back);
			ok = OptionsPad.insert(start, node);
			names = OptionsPad.collectNames(start);
			EngineRefs.gameLog("[options_pad] join name=" + clip.name + " ok=" + (ok ? 1 : 0) + " ring=" + names.join(","));
			return ok;
		}

		public static function mapper(menu:*):*
		{
			var m:Menu;
			m = menu as Menu;
			if (!m)
			{
				return null;
			};
			return m.m_menuMapper;
		}

		private static function back(e:* = null):void
		{
			var options:*;
			options = MenuController.optionsMenu;
			SoundQueue.instance.playSoundEffect("menu_back");
			if (options && options.removeSelf is Function)
			{
				options.removeSelf();
			};
			if (MenuController.mainMenu)
			{
				MenuController.mainMenu.show();
			};
		}
	}
}
