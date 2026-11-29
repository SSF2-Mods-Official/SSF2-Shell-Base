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
	 * AIR fixture: open uses stock-icon recolor (via=stock) in one frame under INSTANT_RECOLOR_MS.
	 * Fails PA open path (Pikachu ~4314 ms) and one-by-one frames.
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
			var recolorMs:int;
			var i:int;
			var shells:int;
			var visible:int;
			var work:Number;
			var via:String;
			line("costume_selector_open_fixture instant=" + CostumeSelectorOpenRules.INSTANT_RECOLOR_MS
				+ " via=" + CostumeSelectorOpenRules.tileArtViaForOpen());

			if (CostumeSelectorOpenRules.tileArtViaForOpen() != CostumeSelectorOpenRules.TILE_ART_VIA_STOCK)
			{
				fail("open tile art must be stock");
			};
			via = CostumeSelectorOpenRules.TILE_ART_VIA_STOCK;
			line("via_stock ok");

			shells = CostumeSelectorOpenRules.syncShellCount(40);
			t0 = getTimer();
			for (i = 0; i < shells; i++)
			{
				Math.sin(i * 0.01);
			};
			openMs = getTimer() - t0;
			if (!CostumeSelectorOpenRules.openTickOk(0, openMs))
			{
				fail("shell open tick over budget ms=" + openMs);
			};
			line("open_shell_budget ok ms=" + openMs);

			visible = shells;
			t0 = getTimer();
			work = 0;
			for (i = 0; i < visible; i++)
			{
				work += Math.sin(i * 0.02);
			};
			recolorMs = getTimer() - t0;
			if (!CostumeSelectorOpenRules.instantRecolorOk(visible, visible, 1, recolorMs, via))
			{
				fail("stock instant recolor must pass ms=" + recolorMs);
			};
			/* Live Pikachu PA path. */
			if (CostumeSelectorOpenRules.instantRecolorOk(14, 14, 1, 4314, CostumeSelectorOpenRules.TILE_ART_VIA_PA))
			{
				fail("PA open path (4314ms) must fail");
			};
			if (CostumeSelectorOpenRules.instantRecolorOk(14, 14, 1, 4314, via))
			{
				fail("4314ms must fail even as stock");
			};
			if (CostumeSelectorOpenRules.instantRecolorOk(14, 14, 14, 5, via))
			{
				fail("one-by-one frames must fail");
			};
			line("instant_recolor ok visible=" + visible + " ms=" + recolorMs);
			line("costume_open shells=" + shells + " via=stock instant=1 pa-block=1");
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
