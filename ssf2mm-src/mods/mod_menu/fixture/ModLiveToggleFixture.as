package
{
	import flash.display.Sprite;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;

	import com.mcleodgaming.ssf2.modhost.ModLiveToggle;

	public class ModLiveToggleFixture extends Sprite
	{
		public function ModLiveToggleFixture()
		{
			var offIds:Array;
			var onIds:Array;
			var ok:Boolean;
			offIds = ModLiveToggle.reloadIds("camera_background", false);
			onIds = ModLiveToggle.reloadIds("camera_background", true);
			ok = true;
			if (offIds.length != 0)
			{
				ok = false;
			};
			if (onIds.length != 1 || String(onIds[0]) != "camera_background")
			{
				ok = false;
			};
			if (onIds.indexOf("expansions") >= 0 || onIds.indexOf("palette_maker") >= 0)
			{
				ok = false;
			};
			write(ok ? "OK" : "FAIL");
		}

		private function write(text:String):void
		{
			var file:File;
			var stream:FileStream;
			file = File.applicationStorageDirectory.resolvePath("mod-live-toggle-fixture.txt");
			stream = new FileStream();
			stream.open(file, FileMode.WRITE);
			stream.writeUTFBytes(text);
			stream.close();
		}
	}
}
