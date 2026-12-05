package
{
	import flash.display.DisplayObject;
	import flash.display.DisplayObjectContainer;

	/**
	 * Which character-select menu owns a new portrait clip, and how that clip is parked.
	 * PortraitPaintFixture calls these. The preview paint does too.
	 */
	public class PortraitBox
	{
		/** "select" when the static menu's boxes do not contain the clip and the select-hook menu does. */
		public static function pick(portOnCurrent:int, portOnSelect:int):String
		{
			if (portOnCurrent > 0)
			{
				return "current";
			};
			if (portOnSelect > 0)
			{
				return "select";
			};
			return "current";
		}

		/** Name the new charselect mc_pa and put it behind the fighter. Other portraits in the box go away. */
		public static function park(pa:DisplayObject, pic:DisplayObjectContainer, paMark:String, statsName:String = null):void
		{
			var i:int;
			var child:DisplayObject;
			var removeList:Array;
			if (!pa || !pic || !paMark)
			{
				return;
			};
			removeList = [];
			for (i = 0; i < pic.numChildren; i++)
			{
				child = pic.getChildAt(i);
				if (child == pa)
				{
					continue;
				};
				if (child && (child.name == "mc_pa" || child[paMark]))
				{
					removeList.push(child);
				};
			};
			for (i = 0; i < removeList.length; i++)
			{
				child = (removeList[i] as DisplayObject);
				if (child && child.parent)
				{
					child.parent.removeChild(child);
				};
			};
			pa.name = "mc_pa";
			pa[paMark] = true;
			if (statsName)
			{
				pa[paMark + "Char"] = statsName;
			};
			pa.alpha = 1;
			if (pa.parent != pic)
			{
				pic.addChildAt(pa, 0);
			}
			else
			{
				pic.setChildIndex(pa, 0);
			};
		}
	}
}
