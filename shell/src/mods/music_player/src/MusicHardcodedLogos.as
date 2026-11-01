package
{
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.DisplayObject;
	import flash.display.Sprite;

	/**
	 * misc2.swf character ids (PlaceObject3 depth 11 on stagePreviewer):
	 * 843 = Animal Crossing / Smashville maple leaf
	 * 904 = Steel Diver cabin
	 * Those sprites have no AS linkage, so the PNGs are exported from those chids.
	 */
	public class MusicHardcodedLogos
	{
		[Embed(source="assets/logo_smashville.png")]
		private static const SmashvillePng:Class;

		[Embed(source="assets/logo_steeldiver.png")]
		private static const SteelDiverPng:Class;

		public static function forStage(stageId:String):DisplayObject
		{
			if (stageId == "smashville")
			{
				return (bitmapOf(SmashvillePng));
			};
			if (stageId == "steeldiver")
			{
				return (bitmapOf(SteelDiverPng));
			};
			return (null);
		}

		private static function bitmapOf(cls:Class):DisplayObject
		{
			var bmp:Bitmap;
			var holder:Sprite;
			try
			{
				bmp = new cls() as Bitmap;
			}
			catch (err:*)
			{
				return (null);
			};
			if (!bmp || !bmp.bitmapData)
			{
				return (null);
			};
			bmp.smoothing = true;
			// Center like library MovieClips (attachIcon fits from 0,0).
			bmp.x = -bmp.width * 0.5;
			bmp.y = -bmp.height * 0.5;
			holder = new Sprite();
			holder.addChild(bmp);
			return (holder);
		}
	}
}
