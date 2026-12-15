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

		public static function linkageTip(devMode:Boolean, label:String):String
		{
			if (!devMode || !label) return "";
			return label;
		}
	}
}
