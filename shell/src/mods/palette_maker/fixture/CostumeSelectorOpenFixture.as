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
	 * Fails unless show-first, all recolors immediate, drip=0, and paintMs under budget.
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
			var budget:int;
			var srcPal:Object;
			var srcCos:Object;
			var tagged:Object;

			n = CostumeSelectorOpenRules.FIXTURE_TILE_COUNT;
			budget = CostumeSelectorOpenRules.PAINT_ALL_BUDGET_MS;
			line("costume_selector_open_fixture hayven fast-all n=" + n + " budgetMs=" + budget);

			if (budget > 600 || budget < 50)
			{
				fail("PAINT_ALL_BUDGET_MS must be a tight hundreds-of-ms cap");
			};
			srcPal = { colors: [1, 2], replacements: [3, 4] };
			srcCos = { profile: "Red", paletteSwap: srcPal, paletteSwapPA: srcPal };
			tagged = CostumeSelectorOpenRules.tagEngineCostume(srcCos, 2);
			if (!tagged || tagged.paletteSwap != srcPal)
			{
				fail("tagEngineCostume must share paletteSwap ref");
			};
			line("tagEngineCostume share-ref ok");

			if (!CostumeSelectorOpenRules.paintAllBudgetOk(50))
			{
				fail("50ms paint must pass budget");
			};
			if (!CostumeSelectorOpenRules.paintAllBudgetOk(budget))
			{
				fail("budget edge must pass");
			};
			if (CostumeSelectorOpenRules.paintAllBudgetOk(budget + 1))
			{
				fail("over-budget paint must fail");
			};
			if (CostumeSelectorOpenRules.paintAllBudgetOk(4863))
			{
				fail("4863ms one-shot must fail");
			};
			line("paint budget gates ok");

			if (!CostumeSelectorOpenRules.immediateRecolorsOk(n, n, 0, false, true, 80))
			{
				fail("immediate all under budget must pass");
			};
			if (CostumeSelectorOpenRules.immediateRecolorsOk(n, n, 0, false, true, 4863))
			{
				fail("immediate all with 4863ms must fail");
			};
			if (CostumeSelectorOpenRules.immediateRecolorsOk(n, 3, 7, false, true, 80))
			{
				fail("drip must fail");
			};
			if (!CostumeSelectorOpenRules.openPlanOk(true, n, n, 0, 5, false, true, 100))
			{
				fail("hayven openPlan under budget must pass");
			};
			if (CostumeSelectorOpenRules.openPlanOk(true, n, n, 0, 5, false, true, 5000))
			{
				fail("openPlan with 5s paint must fail");
			};
			if (CostumeSelectorOpenRules.openPaintOk(5, true, 0, "paint-all", 5000))
			{
				fail("openPaintOk must reject slow paint-all");
			};
			if (!CostumeSelectorOpenRules.openPaintOk(5, true, 0, "paint-all", 100))
			{
				fail("openPaintOk must accept fast paint-all");
			};
			line("fast immediate-all gates ok");
			line("costume_open hayven=1 paintAll=1 drip=0 budgetMs=" + budget + " slowReject=1");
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
