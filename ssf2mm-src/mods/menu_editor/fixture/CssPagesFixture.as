package
{
	import flash.desktop.NativeApplication;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;

	public class CssPagesFixture extends Sprite
	{
		public function CssPagesFixture()
		{
			addEventListener(Event.ADDED_TO_STAGE, onStage);
		}

		private function onStage(e:Event):void
		{
			var failure:String;
			var full:Array;
			var pages:Array;
			var i:int;
			var nav:Array;
			removeEventListener(Event.ADDED_TO_STAGE, onStage);
			failure = "";
			nav = ["css_next_page"];
			full = [];
			i = 0;
			while (i < 122)
			{
				full.push("id" + i);
				i++;
			};
			full.push("css_next_page");
			pages = [GridRows.cloneRows([full]), GridRows.cloneRows([full])];
			GridRows.keepOwnPages(pages, nav);
			if (GridRows.flatten(pages[0] as Array).length != 123)
			{
				failure = "page 0 lost its ids";
			}
			else if (GridRows.flatten(pages[1] as Array).length != 1)
			{
				failure = "page 1 still has the full roster n=" + GridRows.flatten(pages[1] as Array).length;
			};
			pages = [GridRows.cloneRows([["a", "css_next_page"]]), GridRows.cloneRows([["b", "css_next_page"]])];
			GridRows.keepOwnPages(pages, nav);
			if (!failure && (GridRows.flatten(pages[0] as Array).join(",") != "a,css_next_page"
				|| GridRows.flatten(pages[1] as Array).join(",") != "b,css_next_page"))
			{
				failure = "split pages were merged";
			};
			pages = [[["a"]], [["b"]]];
			GridRows.withoutOtherPages(pages[1] as Array, [[["a", "b"]], [["b"]]], 1, nav);
			if (!failure && GridRows.flatten(pages[1] as Array).join(",") != "")
			{
				failure = "live rows kept the other page";
			};
			if (!failure && (GridRows.wrapPage(2, 2) != 0 || GridRows.wrapPage(-1, 2) != 1))
			{
				failure = "next did not return to page 1";
			};
			if (!failure && !CssShow.accepts("menus.HomeRunContestMenu"))
			{
				failure = "home run contest was not a css menu";
			};
			if (!failure && !CssShow.accepts("menus.VSMenu"))
			{
				failure = "versus was not a css menu";
			};
			if (!failure && CssShow.accepts("menus.TitleMenu"))
			{
				failure = "title was treated as css";
			};
			if (!failure && ClassicStageTerm.csv({"mario":"mario"}, {"mario":"battlefield", "misc":"hyrulecastle64"}, "kidnaruto") != "hyrulecastle64")
			{
				failure = "9b id used an undefined stage term";
			};
			if (!failure && ClassicStageTerm.csv({"kidnaruto":"fzero"}, {"fzero":"sandocean", "misc":"hyrulecastle64"}, "kidnaruto") != "sandocean")
			{
				failure = "known series was skipped";
			};
			writeResult(failure ? failure : "OK");
			NativeApplication.nativeApplication.exit(failure ? 1 : 0);
		}

		private function writeResult(text:String):void
		{
			var stream:FileStream;
			stream = new FileStream();
			stream.open(File.applicationStorageDirectory.resolvePath("css-pages-fixture.txt"), FileMode.WRITE);
			stream.writeUTFBytes(text);
			stream.close();
		}
	}
}
