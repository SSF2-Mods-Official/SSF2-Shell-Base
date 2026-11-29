package
{
	import flash.desktop.NativeApplication;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;

	import com.sbxmod.paletteMaker.CostumeSelectorOpenRules;

	/**
	 * External Hayven-open fixture (no game).
	 * Fails unless: show first, all recolors present immediately (no drip),
	 * PA visible, deep only for customs — not a one-by-one crawl.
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
			var n:int;
			var shallowVisits:int;
			var deepVisits:int;
			var srcPal:Object;
			var srcCos:Object;
			var tagged:Object;

			n = CostumeSelectorOpenRules.FIXTURE_TILE_COUNT;
			line("costume_selector_open_fixture hayven immediate-all n=" + n);

			srcPal = { colors: [1, 2], replacements: [3, 4] };
			srcCos = { profile: "Red", paletteSwap: srcPal, paletteSwapPA: srcPal };
			tagged = CostumeSelectorOpenRules.tagEngineCostume(srcCos, 2);
			if (!tagged || tagged._gameCostumeIndex != 2 || tagged.paletteSwap != srcPal)
			{
				fail("tagEngineCostume must share paletteSwap ref");
			};
			line("tagEngineCostume share-ref ok");

			if (CostumeSelectorOpenRules.needsDeepTilePaint({ profile: "Default" }))
			{
				fail("normal costume must not need deep");
			};
			if (!CostumeSelectorOpenRules.needsDeepTilePaint({ deepPreview: true }))
			{
				fail("deepPreview must need deep");
			};
			line("deep_gate ok");

			shallowVisits = CostumeSelectorOpenRules.treeVisitCount(3, 5, 2);
			deepVisits = CostumeSelectorOpenRules.treeVisitCount(3, 5, 12);
			line("tree visits shallow(d2)=" + shallowVisits + " deep(d12)=" + deepVisits);
			if (deepVisits <= shallowVisits)
			{
				fail("depth-12 must visit more nodes than depth-2");
			};

			/* Hayven: all n painted immediately, drip=0. */
			if (!CostumeSelectorOpenRules.immediateRecolorsOk(n, n, 0, false, true))
			{
				fail("immediate all-recolors must pass");
			};
			if (!CostumeSelectorOpenRules.openPlanOk(true, n, n, 0, 5, false, true))
			{
				fail("hayven openPlan must pass");
			};

			/* Fail: drip / crawl (batch-3 over frames). */
			if (CostumeSelectorOpenRules.immediateRecolorsOk(n, 3, 7, false, true))
			{
				fail("3-of-20 with dripFrames=7 must fail");
			};
			if (CostumeSelectorOpenRules.immediateRecolorsOk(n, n, 1, false, true))
			{
				fail("dripFrames>0 must fail even if painted count catches up");
			};
			if (CostumeSelectorOpenRules.immediateRecolorsOk(n, n - 1, 0, false, true))
			{
				fail("missing tiles at open must fail");
			};
			if (CostumeSelectorOpenRules.openPlanOk(false, n, n, 0, 5, false, true))
			{
				fail("show-after-work must fail");
			};
			if (CostumeSelectorOpenRules.openPlanOk(true, n, n, 0, 5, true, true))
			{
				fail("deep crawl must fail");
			};
			if (CostumeSelectorOpenRules.openPlanOk(true, n, n, 0, 5, false, false))
			{
				fail("missing PA must fail");
			};
			if (CostumeSelectorOpenRules.openPaintOk(5, true, 1, "drip"))
			{
				fail("openPaintOk must reject drip");
			};
			if (CostumeSelectorOpenRules.openPaintOk(4314, true, 0, "pa-deep-batch"))
			{
				fail("openPaintOk must reject pa-deep-batch");
			};
			if (CostumeSelectorOpenRules.openPaintOk(5, true, 0, "stock"))
			{
				fail("openPaintOk must reject stockOnly");
			};
			if (!CostumeSelectorOpenRules.openPaintOk(5, true, 0, "paint-all"))
			{
				fail("paint-all via must pass");
			};
			line("immediate-all gates ok");
			line("costume_open hayven=1 showFirst=1 paintAll=1 drip=0 pa=1 deepCrawl=0");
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
