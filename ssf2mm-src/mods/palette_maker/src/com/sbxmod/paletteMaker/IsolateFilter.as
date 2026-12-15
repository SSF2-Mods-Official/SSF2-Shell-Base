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

		/** Column and row size so `count` sprites fill areaW by areaH. */
		public static function grid(count:int, areaW:Number, areaH:Number, maxCols:int, maxRows:int):Object
		{
			var bestCols:int = maxCols;
			var bestRows:int = maxRows;
			var bestScore:Number = -1;
			var cols:int;
			if (count < 1) count = maxCols * maxRows;
			for (cols = 1; cols <= maxCols && cols <= count; cols++)
			{
				var rows:int = int(Math.ceil(count / cols));
				if (rows > maxRows) continue;
				var cellW:Number = areaW / cols;
				var cellH:Number = areaH / rows;
				var score:Number = Math.min(cellW, cellH);
				if (score > bestScore)
				{
					bestScore = score;
					bestCols = cols;
					bestRows = rows;
				};
			};
			return {
				cols: bestCols,
				rows: bestRows,
				cellW: areaW / bestCols,
				cellH: areaH / bestRows
			};
		}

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
