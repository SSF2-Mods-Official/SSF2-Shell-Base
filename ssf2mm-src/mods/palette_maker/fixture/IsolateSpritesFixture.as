package
{
	import com.sbxmod.paletteMaker.CustomColorsDev;
	import com.sbxmod.paletteMaker.IsolateFilter;
	import flash.desktop.NativeApplication;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.utils.ByteArray;

	/**
	 * Isolate stays next to SAME. An on-state keeps a sprite that uses a
	 * selected color and hides a sprite that does not. Off returns every sprite.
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
			var calls:int = 0;
			var from:int = 0;
			var found:int = source.indexOf("addIsolateButton();", from);
			while (found >= 0)
			{
				calls++;
				from = found + 1;
				found = source.indexOf("addIsolateButton();", from);
			};
			if (calls < 3) return "Isolate is missing";
			if (!IsolateFilter.showsButton(1)) return "Isolate is missing for one color";
			if (IsolateFilter.showsButton(0)) return "Isolate showed with no color";
			if (IsolateFilter.LABEL != "ISOLATE") return "Isolate is missing";
			if (IsolateFilter.BUTTON_X + IsolateFilter.BUTTON_W > IsolateFilter.SAME_X) return "Isolate is missing";

			var sprites:Array = [
				{ id: "hat", colors: [0x10] },
				{ id: "also", colors: [0x10, 0x20] },
				{ id: "shared", colors: [0x20] },
				{ id: "apart", colors: [0x30] }
			];
			var selected:Array = [0x10, 0x30];
			var groupOff:Array = IsolateFilter.keep(sprites, selected, false, "group");
			var paletteOff:Array = IsolateFilter.keep(sprites, selected, false, "palette");
			if (groupOff.join(",") != "hat,also,shared,apart") return "off dropped a sprite";
			if (paletteOff.join(",") != groupOff.join(",")) return "palette off diverged";
			var groupOn:Array = IsolateFilter.keep(sprites, selected, true, "group");
			var paletteOn:Array = IsolateFilter.keep(sprites, selected, true, "palette");
			if (groupOn.join(",") != paletteOn.join(",")) return "palette on diverged";
			if (groupOn.indexOf("shared") >= 0) return "on showed shared";
			if (groupOn.indexOf("hat") < 0 || groupOn.indexOf("also") < 0) return "on hid a sprite that uses the selection";
			if (groupOn.join(",") != "hat,also,apart") return "on kept the wrong sprites";
			var two:Object = IsolateFilter.grid(2, 184, 156, 4, 3);
			if (!(two.cellW > 46 && two.cellH > 52)) return "two sprites stayed small";
			var full:Object = IsolateFilter.grid(12, 184, 156, 4, 3);
			if (full.cellW > 46.01 || full.cellH > 52.01) return "full grid grew";
			if (source.indexOf("Dev mode") < 0) return "Dev mode is missing";
			if (!CustomColorsDev.includeGroup(true, true, true, false)) return "dev mode hid a group";
			if (CustomColorsDev.includeGroup(false, true, false, true)) return "hidden group stayed without dev mode";
			if (CustomColorsDev.linkageTip(true, "lid_a") != "lid_a") return "dev hover missed the linkage";
			if (CustomColorsDev.linkageTip(false, "lid_a") != "") return "hover showed a linkage with dev mode off";
			if (CustomColorsDev.magZoom(11, -3) != 15) return "wheel down did not show more pixels";
			if (CustomColorsDev.magZoom(11, 3) != 5) return "wheel up did not zoom in";
			if (CustomColorsDev.magZoom(109, -3) != 109) return "zoom passed the widest view";
			if (CustomColorsDev.magPixel(11) * 11 > 110) return "default loupe leaves the window";
			if (CustomColorsDev.magPixel(55) != 2) return "wider view did not shrink pixels";
			if (CustomColorsDev.testCameraMode() != "zoom") return "test camera was not zoom";
			if (CustomColorsDev.testCpuCount() != 0) return "test CPUs were not 0";
			if (source.indexOf("applyTestTrainingDefaults") < 0) return "test defaults are not applied";
			if (source.indexOf("cpuNum_txt") < 0) return "test does not read the CPU count";
			if (source.indexOf("forceTarget") < 0) return "test zoom is not snapped onto the player";
			if (source.indexOf("sd.HUD") >= 0) return "test still reads private stageData.HUD";
			if (source.indexOf("deleteAllTargets") < 0) return "test zoom still uses the sandbag slot";
			if (source.indexOf("x_start") < 0) return "test zoom does not wait for the spawn";
			if (CustomColorsDev.magGroupLabel("Gauntlets & Gloves", 0) != "Gauntlets & Gloves") return "group name was cut";
			if (CustomColorsDev.magGroupLabel("Gauntlets & Gloves", 1) != "Gauntlets & Gloves +1") return "extra groups dropped";
			if (CustomColorsDev.copyLine(false, "Hat", "#112233", "sprite_a") != "#112233") return "copy kept more than the hex";
			if (CustomColorsDev.copyLine(true, "Hat", "#112233", "sprite_a") != "Hat #112233 sprite_a") return "dev copy line";
			if (!CustomColorsDev.canEditGroup(true, false)) return "dev mode cannot edit a group";
			if (CustomColorsDev.canEditGroup(false, false)) return "a stock group was editable";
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
