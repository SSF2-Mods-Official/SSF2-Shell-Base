package
{
	import flash.display.Sprite;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;

	public class MenuBgReleaseFixture extends Sprite
	{
		public function MenuBgReleaseFixture()
		{
			var previous:FakeStageClip;
			var next:FakeStageClip;
			var entries:Array;
			var dropped:Array;
			var ok:Boolean;
			previous = new FakeStageClip("clocktown");
			next = new FakeStageClip("skypillar");
			entries = [{"id": "clocktown", "clip": previous}, {"id": "skypillar", "clip": next}];
			dropped = MenuBgRelease.release(entries, "skypillar");
			ok = true;
			if (previous.playing)
			{
				ok = false;
			};
			if (MenuBgRelease.stillPlaying(entries) != 0)
			{
				ok = false;
			};
			if (dropped.length != 1 || String(dropped[0]) != "clocktown")
			{
				ok = false;
			};
			write(ok ? "OK" : "FAIL");
		}

		private function write(text:String):void
		{
			var file:File;
			var stream:FileStream;
			file = File.applicationStorageDirectory.resolvePath("menu-bg-release-fixture.txt");
			stream = new FileStream();
			stream.open(file, FileMode.WRITE);
			stream.writeUTFBytes(text);
			stream.close();
		}
	}
}

class FakeStageClip
{
	public var playing:Boolean;
	private var m_id:String;

	public function FakeStageClip(id:String)
	{
		m_id = id;
		playing = true;
	}

	public function stop():void
	{
		playing = false;
	}
}
