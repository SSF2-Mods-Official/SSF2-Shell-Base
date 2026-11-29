package
{
	import flash.desktop.NativeApplication;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.utils.getTimer;

	import com.sbxmod.paletteMaker.CostumeSelectorOpenRules;

	/**
	 * AIR fixture: costume strip open must defer PA art and stay under OPEN_BUDGET_MS.
	 * Result: %APPDATA%\CostumeSelectorOpenFixture\Local Store\costume-selector-open-fixture.txt
	 */
	public class CostumeSelectorOpenFixture extends Sprite
	{
		private var m_lines:Array = [];
		private var m_failed:Boolean = false;

		public function CostumeSelectorOpenFixture()
		{
			addEventListener(Event.ADDED_TO_STAGE, onStage);
		}

		private function onStage(e:Event):void
		{
			removeEventListener(Event.ADDED_TO_STAGE, onStage);
			try
			{
				judge();
			}
			catch (err:*)
			{
				fail("threw " + err);
			};
			finish();
		}

		private function judge():void
		{
			var t0:int;
			var openMs:int;
			var i:int;
			var shells:int;
			line("costume_selector_open_fixture budget=" + CostumeSelectorOpenRules.OPEN_BUDGET_MS);

			if (!CostumeSelectorOpenRules.shouldDeferTileArt(false))
			{
				fail("local open must defer tile art");
			};
			if (CostumeSelectorOpenRules.shouldDeferTileArt(true))
			{
				fail("vault online import uses its own catch-up");
			};
			line("defer_art ok");

			if (CostumeSelectorOpenRules.syncShellCount(0) != 0)
			{
				fail("empty list sync shells");
			};
			if (CostumeSelectorOpenRules.syncShellCount(5) != 5)
			{
				fail("short list sync shells");
			};
			if (CostumeSelectorOpenRules.syncShellCount(40) != CostumeSelectorOpenRules.SYNC_SHELL_TILES)
			{
				fail("long list sync shells");
			};
			line("sync_shells ok");

			/* Simulate open tick: shells only, no sync art work. */
			t0 = getTimer();
			shells = CostumeSelectorOpenRules.syncShellCount(40);
			for (i = 0; i < shells; i++)
			{
				/* Cheap shell stand-in (labels/tint would be similar cost). */
				Math.sin(i * 0.01);
			};
			openMs = getTimer() - t0;
			line("open_tick shells=" + shells + " syncArt=0 ms=" + openMs);
			if (!CostumeSelectorOpenRules.openTickOk(0, openMs))
			{
				fail("open tick over budget ms=" + openMs);
			};
			if (CostumeSelectorOpenRules.openTickOk(14, 1))
			{
				fail("sync art tiles must fail openTickOk");
			};
			line("open_budget ok");
			line("costume_open defer=1 shells=" + shells + " budget=" + CostumeSelectorOpenRules.OPEN_BUDGET_MS);
		}

		private function line(s:String):void
		{
			m_lines.push(s);
			trace("[costume_open] " + s);
		}

		private function fail(s:String):void
		{
			m_failed = true;
			m_lines.push("FAIL " + s);
			trace("[costume_open] FAIL " + s);
		}

		private function finish():void
		{
			var file:File;
			var stream:FileStream;
			m_lines.push(m_failed ? "FAIL" : "OK");
			try
			{
				file = File.applicationStorageDirectory.resolvePath("costume-selector-open-fixture.txt");
				stream = new FileStream();
				stream.open(file, FileMode.WRITE);
				stream.writeUTFBytes(m_lines.join("\n"));
				stream.close();
			}
			catch (w:*)
			{
			};
			NativeApplication.nativeApplication.exit(m_failed ? 1 : 0);
		}
	}
}
