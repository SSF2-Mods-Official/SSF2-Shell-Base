package com.sbxmod.paletteMaker
{
	/**
	 * Custom-colors Isolate. A sprite stays on when it contains a selected
	 * color that no other sprite contains. Group mode and palette mode use
	 * the same rule. Off returns every sprite.
	 */
	public class IsolateFilter
	{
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
			var owners:Object = {};
			for (i = 0; i < sprites.length; i++)
			{
				sprite = sprites[i];
				if (!sprite || !(sprite.colors is Array)) continue;
				var colors:Array = sprite.colors as Array;
				var seenHere:Object = {};
				for (s = 0; s < colors.length; s++)
				{
					var rgb:uint = uint(colors[s]) & 0x00FFFFFF;
					if (selectedSet[rgb] != true || seenHere[rgb] == true) continue;
					seenHere[rgb] = true;
					owners[rgb] = int(owners[rgb]) + 1;
				};
			};
			for (i = 0; i < sprites.length; i++)
			{
				sprite = sprites[i];
				if (!sprite || !(sprite.colors is Array)) continue;
				var mine:Array = sprite.colors as Array;
				var unique:Boolean = false;
				var seenMine:Object = {};
				for (s = 0; s < mine.length; s++)
				{
					var c:uint = uint(mine[s]) & 0x00FFFFFF;
					if (selectedSet[c] != true || seenMine[c] == true) continue;
					seenMine[c] = true;
					if (int(owners[c]) == 1)
					{
						unique = true;
						break;
					};
				};
				if (unique) out.push(String(sprite.id));
			};
			return out;
		}
	}
}
