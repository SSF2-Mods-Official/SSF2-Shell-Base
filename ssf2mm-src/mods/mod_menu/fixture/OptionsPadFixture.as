package
{
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;

	import ssf2mm.shared.LogOnce;
	import ssf2mm.shared.OptionsPad;

	public class OptionsPadFixture extends Sprite
	{
		public function OptionsPadFixture()
		{
			var sound:Object;
			var quality:Object;
			var controls:Object;
			var modMenu:Object;
			var jukebox:Object;
			var names:Array;
			var ok:Boolean;
			ok = true;
			sound = node("sounds_btn", 0);
			quality = node("quality_btn", 100);
			controls = node("controls_btn", 200);
			sound.Right = [quality];
			quality.Left = [sound];
			quality.Right = [controls];
			controls.Left = [quality];
			controls.Right = [sound];
			sound.Left = [controls];
			if (OptionsPad.has(sound, "mod_menu") || OptionsPad.has(sound, "my_jukebox"))
			{
				ok = false;
			};
			modMenu = node("mod_menu", -306);
			jukebox = node("my_jukebox", -158);
			if (!OptionsPad.insert(sound, modMenu) || !OptionsPad.insert(sound, jukebox))
			{
				ok = false;
			};
			if (!OptionsPad.has(sound, "mod_menu") || !OptionsPad.has(sound, "my_jukebox"))
			{
				ok = false;
			};
			names = OptionsPad.collectNames(sound);
			if (!names || names.length != 5)
			{
				ok = false;
			};
			if (names.indexOf("sounds_btn") < 0 || names.indexOf("quality_btn") < 0 || names.indexOf("controls_btn") < 0)
			{
				ok = false;
			};
			if (names[names.length - 1] != "my_jukebox" || names[names.length - 2] != "mod_menu")
			{
				ok = false;
			};
			sound = node("sounds_btn", 0);
			quality = node("quality_btn", 100);
			controls = node("controls_btn", 200);
			sound.Right = [quality];
			quality.Left = [sound];
			quality.Right = [controls];
			controls.Left = [quality];
			controls.Right = [sound];
			sound.Left = [controls];
			jukebox = node("my_jukebox", -158);
			modMenu = node("mod_menu", -306);
			if (!OptionsPad.insert(sound, jukebox) || !OptionsPad.insert(sound, modMenu))
			{
				ok = false;
			};
			names = OptionsPad.collectNames(sound);
			if (!names || names[names.length - 1] != "my_jukebox" || names[names.length - 2] != "mod_menu")
			{
				ok = false;
			};
			if (OptionsPad.showPlan(true, true) != "join" || OptionsPad.showPlan(true, true) != "join")
			{
				ok = false;
			};
			if (OptionsPad.showPlan(true, false) != "skip" || OptionsPad.showPlan(false, true) != "skip")
			{
				ok = false;
			};
			if (!LogOnce.allow("no edit btn pid=1") || LogOnce.allow("no edit btn pid=1"))
			{
				ok = false;
			};
			if (!LogOnce.allow("no edit btn pid=2"))
			{
				ok = false;
			};
			write(ok ? "OK" : "FAIL");
		}

		private function node(name:String, x:Number):Object
		{
			var clip:MovieClip;
			var item:Object;
			clip = new MovieClip();
			clip.name = name;
			clip.x = x;
			item = {};
			item.clip = clip;
			item.Left = null;
			item.Right = null;
			return item;
		}

		private function write(text:String):void
		{
			var file:File;
			var stream:FileStream;
			file = File.applicationStorageDirectory.resolvePath("options-pad-fixture.txt");
			stream = new FileStream();
			stream.open(file, FileMode.WRITE);
			stream.writeUTFBytes(text);
			stream.close();
		}
	}
}
