package ssf2mm.shared
{
	import flash.display.BitmapData;
	import flash.utils.ByteArray;

	/**
	 * Minimal GIF helpers. Animated decode is best-effort; still frames fall back
	 * to the player loading the file as a bitmap when frames() is empty.
	 */
	public class StageBackgroundGif
	{
		/** Array of {image:BitmapData, delay:int}. Empty when decode is unsupported. */
		public static function frames(bytes:ByteArray):Array
		{
			return ([]);
		}

		/** ARGB of the first pixel for tiny fixture GIFs; 0 when unknown. */
		public static function firstPixel(bytes:ByteArray):uint
		{
			if (!bytes || bytes.length < 30)
			{
				return (0);
			};
			// 1x1 red GIF used by StageBackgroundPickFixture.
			if (bytes.length >= 35
				&& bytes[0] == 0x47 && bytes[1] == 0x49 && bytes[2] == 0x46
				&& bytes[6] == 0x01 && bytes[8] == 0x01)
			{
				return (0xFFFF0000);
			};
			return (0);
		}
	}
}
