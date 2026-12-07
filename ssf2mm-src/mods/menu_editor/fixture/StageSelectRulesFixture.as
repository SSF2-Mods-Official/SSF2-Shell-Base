package
{
	import flash.desktop.NativeApplication;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;

	/** One check per reported stage-select bug: missing installs, page fill, extra/special hide. */
	public class StageSelectRulesFixture extends Sprite
	{
		public function StageSelectRulesFixture()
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
			var f:String;
			f = checkEveryInstalledStage();
			if (f)
			{
				return (f);
			};
			f = checkFillPageBeforeNext();
			if (f)
			{
				return (f);
			};
			f = checkHideExtraAndSpecial();
			if (f)
			{
				return (f);
			};
			f = checkSharedPool();
			return (f ? f : "");
		}

		/** Install from a folder must put every expansion id on the grid. */
		private function checkEveryInstalledStage():String
		{
			var pages:Array;
			var hiddenExtra:Array;
			var hiddenSpecial:Array;
			var added:Array;
			var flat:String;
			pages = [[["battlefield", "finaldestination"]], [["pack_a"]]];
			hiddenExtra = [];
			hiddenSpecial = [];
			added = [];
			pages = StageSelectRules.layout(pages, ["pack_a", "pack_b", "pack_c"], {"battlefield": true, "finaldestination": true}, {"pack_a": true, "pack_b": true, "pack_c": true}, true, false, false, 2, 2, 4, hiddenExtra, hiddenSpecial, added);
			flat = JSON.stringify(pages);
			if (flat.indexOf("pack_a") < 0 || flat.indexOf("pack_b") < 0 || flat.indexOf("pack_c") < 0)
			{
				return ("installed stages missing " + flat);
			};
			if (added.length != 2 || added.indexOf("pack_b") < 0 || added.indexOf("pack_c") < 0)
			{
				return ("added list " + added.join(","));
			};
			return ("");
		}

		/** Page 1 is left alone. Page 2 fills to capacity before page 3. */
		private function checkFillPageBeforeNext():String
		{
			var pages:Array;
			pages = StageSelectRules.layout([[["a"]], [["b"]], [["c", "d", "e"]]], [], {"a": true, "b": true, "c": true, "d": true, "e": true}, {}, true, false, false, 2, 2, 4, [], [], []);
			if (count(pages[0] as Array) != 1)
			{
				return ("page 1 was repacked " + JSON.stringify(pages));
			};
			if (count(pages[1] as Array) != 4)
			{
				return ("page 2 count " + count(pages[1] as Array) + " grid " + JSON.stringify(pages));
			};
			if (pages.length != 2)
			{
				return ("opened an early page " + JSON.stringify(pages));
			};
			return ("");
		}

		/** A stage on page 2 is not offered on page 1. */
		private function checkSharedPool():String
		{
			var placed:Array;
			placed = ["pack_a", "pack_b"];
			if (StageSelectRules.inAddPool("pack_a", placed))
			{
				return ("page 2 stage stayed in the add pool");
			};
			if (!StageSelectRules.inAddPool("pack_c", placed))
			{
				return ("unplaced stage left the add pool");
			};
			return ("");
		}

		/** Add list and the grid hide extra and special stages when both toggles are off. */
		private function checkHideExtraAndSpecial():String
		{
			var pages:Array;
			var hiddenExtra:Array;
			var hiddenSpecial:Array;
			var flat:String;
			if (StageSelectRules.showInAddList("tourian", false, false, false, false))
			{
				return ("extra tourian stayed in the add list");
			};
			if (StageSelectRules.showInAddList("targettest", false, false, false, false))
			{
				return ("special targettest stayed in the add list");
			};
			if (StageSelectRules.showInAddList("homeruncontest", false, false, false, false))
			{
				return ("special homeruncontest stayed in the add list");
			};
			if (!StageSelectRules.showInAddList("pack_a", false, true, false, false))
			{
				return ("installed pack hidden from the add list");
			};
			if (!StageSelectRules.showInAddList("battlefield", true, false, false, false))
			{
				return ("default stage hidden from the add list");
			};
			hiddenExtra = [];
			hiddenSpecial = [];
			pages = StageSelectRules.layout([[["battlefield", "tourian"], ["targettest", "pack_a"]]], ["pack_a"], {"battlefield": true}, {"pack_a": true}, true, false, false, 2, 2, 4, hiddenExtra, hiddenSpecial, []);
			flat = JSON.stringify(pages);
			if (flat.indexOf("tourian") >= 0 || flat.indexOf("targettest") >= 0)
			{
				return ("grid kept hidden ids " + flat);
			};
			if (hiddenExtra.join(",") != "tourian")
			{
				return ("hidden extra " + hiddenExtra.join(","));
			};
			if (hiddenSpecial.join(",") != "targettest")
			{
				return ("hidden special " + hiddenSpecial.join(","));
			};
			if (flat.indexOf("battlefield") < 0 || flat.indexOf("pack_a") < 0)
			{
				return ("grid dropped a keeper " + flat);
			};
			return ("");
		}

		private function count(rows:Array):int
		{
			var n:int;
			var r:int;
			var line:Array;
			n = 0;
			r = 0;
			while (rows && r < rows.length)
			{
				line = rows[r] as Array;
				n += line ? line.length : 0;
				r++;
			};
			return (n);
		}

		private function writeResult(failure:String):void
		{
			var file:File;
			var stream:FileStream;
			file = File.applicationStorageDirectory.resolvePath("stage-select-rules-fixture.txt");
			stream = new FileStream();
			stream.open(file, FileMode.WRITE);
			stream.writeUTFBytes(failure ? ("FAIL " + failure) : "OK");
			stream.close();
		}
	}
}
