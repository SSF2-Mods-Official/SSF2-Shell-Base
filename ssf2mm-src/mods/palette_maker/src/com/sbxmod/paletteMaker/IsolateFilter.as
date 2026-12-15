package com.sbxmod.paletteMaker
{
	/**
	 * Custom-colors Isolate. A sprite stays on when it contains a selected
	 * color, including a color another sprite also uses. A sprite with none
	 * of the selected colors stays off. Group mode and palette mode use the
	 * same rule. Off returns every sprite.
	 */
	public class IsolateFilter
	{
		public static function showsButton(memberCount:int):Boolean
		{
			return memberCount >= 1;
		}

		public static const LABEL:String = "ISOLATE";
		public static const BUTTON_X:Number = 166;
		public static const BUTTON_W:Number = 52;
		public static const SAME_X:Number = 222;

		public static function keep(sprites:Array, selected:Array, on:Boolean, mode:String):Array
		{
			var out:Array = [];
			var i:int;
			var sprite:Object;
			if (!sprites) return out;
			if (mode != "group" && mode != "palette")
			{
				throw new Error("isolate mode");
			};
			if (!on)
			{
				for (i = 0; i < sprites.length; i++)
				{
					sprite = sprites[i];
					if (sprite) out.push(String(sprite.id));
				};
				return out;
			};
			var selectedSet:Object = {};
			var s:int;
			if (selected)
			{
				for (s = 0; s < selected.length; s++)
				{
					selectedSet[uint(selected[s]) & 0x00FFFFFF] = true;
				};
			};
			for (i = 0; i < sprites.length; i++)
			{
				sprite = sprites[i];
				if (!sprite || !(sprite.colors is Array)) continue;
				var mine:Array = sprite.colors as Array;
				var hit:Boolean = false;
				for (s = 0; s < mine.length; s++)
				{
					if (selectedSet[uint(mine[s]) & 0x00FFFFFF] == true)
					{
						hit = true;
						break;
					};
				};
				if (hit) out.push(String(sprite.id));
			};
			return out;
		}
	}
}
