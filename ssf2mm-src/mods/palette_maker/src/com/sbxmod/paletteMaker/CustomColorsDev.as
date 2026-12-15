package com.sbxmod.paletteMaker
{
	/** Dev mode lists every color group and names the linkage under the pointer. */
	public class CustomColorsDev
	{
		public static function includeGroup(devMode:Boolean, hiddenByUser:Boolean, hiddenOnly:Boolean, showHiddenSprites:Boolean):Boolean
		{
			if (devMode) return true;
			if (hiddenByUser) return false;
			if (hiddenOnly && !showHiddenSprites) return false;
			return true;
		}

		public static function canEditGroup(devMode:Boolean, custom:Boolean):Boolean
		{
			return devMode || custom;
		}

		/** One clipboard line. Dev mode is group, hex, and linkage. Off is the hex only. */
		public static function copyLine(devMode:Boolean, groupName:String, hex:String, linkage:String):String
		{
			if (!devMode) return hex ? hex : "";
			var parts:Array = [];
			if (groupName) parts.push(groupName);
			if (hex) parts.push(hex);
			if (linkage) parts.push(linkage);
			return parts.join(" ");
		}

		/** Next loupe scale. Wheel up zooms in. Steps are 4, 6, 8, 10, 14, 18. */
		public static function magZoom(current:int, wheelDelta:int):int
		{
			var steps:Array = [4, 6, 8, 10, 14, 18];
			var i:int = steps.indexOf(current);
			if (i < 0) i = 3;
			if (wheelDelta > 0) i = Math.min(steps.length - 1, i + 1);
			else if (wheelDelta < 0) i = Math.max(0, i - 1);
			return int(steps[i]);
		}

		public static function linkageTip(devMode:Boolean, label:String):String
		{
			if (!devMode || !label) return "";
			return label;
		}
	}
}
