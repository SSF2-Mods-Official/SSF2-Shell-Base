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

		/** Next sample width. The loupe box stays put. Wheel down shows more pixels. */
		public static function magZoom(current:int, wheelDelta:int):int
		{
			var steps:Array = [5, 11, 15, 21, 27, 35, 55, 109];
			var i:int = steps.indexOf(current);
			if (i < 0) i = 1;
			if (wheelDelta > 0) i = Math.max(0, i - 1);
			else if (wheelDelta < 0) i = Math.min(steps.length - 1, i + 1);
			return int(steps[i]);
		}

		/** Training TEST camera. The match uses the zoom camera. */
		public static function testCameraMode():String
		{
			return "zoom";
		}

		/** Training TEST CPU count. The sandbag stays on standby. */
		public static function testCpuCount():int
		{
			return 0;
		}

		/** Full group name for the loupe. Extra owners are a +N suffix. The name is not cut. */
		public static function magGroupLabel(name:String, extra:int):String
		{
			if (extra > 0) return name + " +" + extra;
			return name;
		}

		/** On-screen size of one source pixel inside the fixed 110px loupe. */
		public static function magPixel(sample:int):int
		{
			if (sample < 1) return 10;
			var px:int = int(110 / sample);
			return px < 1 ? 1 : px;
		}

		public static function linkageTip(devMode:Boolean, label:String):String
		{
			if (!devMode || !label) return "";
			return label;
		}
	}
}
