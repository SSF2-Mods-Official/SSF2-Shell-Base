package
{
	import flash.display.Sprite;
	import flash.events.MouseEvent;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;

	public class HubRowFixture extends Sprite
	{
		public function HubRowFixture()
		{
			var i:int;
			var hit:int;
			var clip:Sprite;
			var screen:String;
			var ok:Boolean;
			ok = true;
			i = 0;
			while (i < 5)
			{
				if (HubRows.screenFor(i) == "")
				{
					ok = false;
				};
				i++;
			};
			if (HubRows.screenFor(4) != "music")
			{
				ok = false;
			};
			if (HubRows.blurb(4) == "")
			{
				ok = false;
			};
			if (HubRows.screenFor(5) != "")
			{
				ok = false;
			};
			clip = new Sprite();
			hit = 0;
			screen = HubRows.bindClick(clip, 0, function (e:MouseEvent):void
			{
				hit++;
			});
			if (screen != "mods")
			{
				ok = false;
			};
			clip.dispatchEvent(new MouseEvent(MouseEvent.CLICK));
			if (hit != 1)
			{
				ok = false;
			};
			if (HubRows.bindClick(clip, 9, function (e:MouseEvent):void
			{
			}) != "")
			{
				ok = false;
			};
			if (HubRows.toggleIds([{id: "camera_background", essential: true}]).length != 1)
			{
				ok = false;
			};
			if (HubRows.toggleIds([{id: "mod_menu"}]).length != 0)
			{
				ok = false;
			};
			if (HubRows.toggleIds(null).length != 0)
			{
				ok = false;
			};
			if (HubRows.listY(3, 0, 7, 40) != 0)
			{
				ok = false;
			};
			if (HubRows.listY(10, 9, 7, 40) == 0)
			{
				ok = false;
			};
			if (HubRows.versusCell(23, 42) != 23)
			{
				ok = false;
			};
			if (HubRows.versusCell(42, 42) != 42)
			{
				ok = false;
			};
			if (HubRows.visibleBottom(HubRows.modsOrigin(), 6, 40, 34) >= 130)
			{
				ok = false;
			};
			if (Number(HubRows.thumbBox(8, 0, 6, 240).y) != 0)
			{
				ok = false;
			};
			if (Number(HubRows.thumbBox(8, 7, 6, 240).y) <= 0)
			{
				ok = false;
			};
			if (HubRows.rosterCell(8, 42, 220) >= 42)
			{
				ok = false;
			};
			write(ok ? "OK" : "FAIL");
		}

		private function write(text:String):void
		{
			var file:File;
			var stream:FileStream;
			file = File.applicationStorageDirectory.resolvePath("hub-row-fixture.txt");
			stream = new FileStream();
			stream.open(file, FileMode.WRITE);
			stream.writeUTFBytes(text);
			stream.close();
		}
	}
}
