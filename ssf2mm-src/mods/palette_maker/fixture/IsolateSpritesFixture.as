package
{
	import com.sbxmod.paletteMaker.IsolateFilter;
	import flash.desktop.NativeApplication;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.utils.ByteArray;

	/**
	 * Isolate stays next to SAME, and an on-state hides a sprite whose
	 * selected colors also sit on other sprites. Group and palette share that rule.
	 */
	public class IsolateSpritesFixture extends Sprite
	{
		public function IsolateSpritesFixture()
		{
			addEventListener(Event.ADDED_TO_STAGE, onStage);
		}

		private function onStage(e:Event):void
		{
			var failure:String;
			removeEventListener(Event.ADDED_TO_STAGE, onStage);
			try
			{
				failure = check();
			}
			catch (err:*)
			{
				failure = "threw " + err;
			};
			trace(failure ? ("FIXTURE FAIL " + failure) : "FIXTURE OK");
			try
			{
				writeResult(failure);
			}
			catch (writeErr:*)
			{
				trace("FIXTURE write " + writeErr);
			};
			NativeApplication.nativeApplication.exit(failure ? 1 : 0);
		}

		private function check():String
		{
			var viewFile:File = new File(File.applicationDirectory.nativePath + "/../src/com/sbxmod/paletteMaker/SimplePaletteView.as");
			if (!viewFile.exists || viewFile.isDirectory) return "Isolate is missing " + viewFile.nativePath;
			var stream:FileStream = new FileStream();
			stream.open(viewFile, FileMode.READ);
			var bytes:ByteArray = new ByteArray();
			stream.readBytes(bytes, 0, stream.bytesAvailable);
			stream.close();
			bytes.position = 0;
			var source:String = bytes.readUTFBytes(bytes.length);
			if (source.length < 20) return "short source " + source.length;
			if (source.indexOf("makeButton(IsolateFilter.LABEL") < 0) return "Isolate is missing";
			if (IsolateFilter.LABEL != "ISOLATE") return "Isolate is missing";
			if (IsolateFilter.BUTTON_X + IsolateFilter.BUTTON_W > IsolateFilter.SAME_X) return "Isolate is missing";

			var sprites:Array = [
				{ id: "solo", colors: [0x10] },
				{ id: "shared", colors: [0x10, 0x20] },
				{ id: "other", colors: [0x20] },
				{ id: "apart", colors: [0x30] },
				{ id: "blank", colors: [0x99] }
			];
			var selected:Array = [0x10, 0x20, 0x30];
			var groupOff:Array = IsolateFilter.keep(sprites, selected, false, "group");
			var paletteOff:Array = IsolateFilter.keep(sprites, selected, false, "palette");
			if (groupOff.join(",") != "solo,shared,other,apart,blank") return "off dropped a sprite";
			if (paletteOff.join(",") != groupOff.join(",")) return "palette off diverged";
			var groupOn:Array = IsolateFilter.keep(sprites, selected, true, "group");
			var paletteOn:Array = IsolateFilter.keep(sprites, selected, true, "palette");
			if (groupOn.join(",") != paletteOn.join(",")) return "palette on diverged";
			if (groupOn.indexOf("shared") >= 0) return "on showed shared";
			if (groupOn.indexOf("solo") >= 0 || groupOn.indexOf("other") >= 0) return "on showed shared";
			if (groupOn.join(",") != "apart") return "on hid the unique sprite";
			return "";
		}

		private function writeResult(failure:String):void
		{
			var file:File = File.applicationStorageDirectory.resolvePath("isolate-sprites-fixture.txt");
			var stream:FileStream = new FileStream();
			stream.open(file, FileMode.WRITE);
			stream.writeUTFBytes(failure ? ("FAIL " + failure) : "OK");
			stream.close();
		}
	}
}
