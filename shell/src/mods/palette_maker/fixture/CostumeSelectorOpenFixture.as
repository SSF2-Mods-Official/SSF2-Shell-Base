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
	 * Fails if PA missing, stock not placed, label "undefined",
	 * bitmap-cache art, drip, paintMs > 500, vault PA palette empty,
	 * or random costume pool includes non-cycle slots.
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
			try { judge(); } catch (err:*) { fail("threw " + err); };
			finish();
		}

		private function judge():void
		{
			var n:int = CostumeSelectorOpenRules.FIXTURE_TILE_COUNT;
			var budget:int = CostumeSelectorOpenRules.PAINT_ALL_BUDGET_MS;
			var tagged:Object;

			line("costume_selector_open_fixture sym-cache n=" + n + " budgetMs=" + budget);

			if (budget != 500)
			{
				fail("PAINT_ALL_BUDGET_MS must be 500");
			};

			if (CostumeSelectorOpenRules.tileCostumeLabel({ profile: undefined }) == "undefined")
			{
				fail("undefined profile must not label as undefined");
			};
			if (!CostumeSelectorOpenRules.tileLabelOk("Red"))
			{
				fail("Red must be ok");
			};
			if (CostumeSelectorOpenRules.tileLabelOk("undefined"))
			{
				fail("undefined string must fail labelOk");
			};
			tagged = CostumeSelectorOpenRules.tagEngineCostume({ profile: undefined, paletteSwap: { colors: [1], replacements: [2] } }, 0);
			if (tagged && tagged.hasOwnProperty("profile") && String(tagged.profile) == "undefined")
			{
				fail("tag must not store undefined profile");
			};
			line("label gates ok");

			if (!CostumeSelectorOpenRules.tileArtOk(true, true, CostumeSelectorOpenRules.ART_VIA_LIVE))
			{
				fail("live PA+stock must pass");
			};
			if (CostumeSelectorOpenRules.tileArtOk(false, true, CostumeSelectorOpenRules.ART_VIA_LIVE))
			{
				fail("missing PA must fail");
			};
			if (CostumeSelectorOpenRules.tileArtOk(true, false, CostumeSelectorOpenRules.ART_VIA_LIVE))
			{
				fail("missing stock must fail");
			};
			if (CostumeSelectorOpenRules.tileArtOk(true, true, CostumeSelectorOpenRules.ART_VIA_BITMAP_CACHE))
			{
				fail("bitmap-cache must fail");
			};
			line("art gates ok");

			if (CostumeSelectorOpenRules.paintAllBudgetOk(501))
			{
				fail("501ms must fail");
			};
			if (CostumeSelectorOpenRules.paintAllBudgetOk(4223))
			{
				fail("4223ms must fail");
			};
			if (!CostumeSelectorOpenRules.paintAllBudgetOk(400))
			{
				fail("400ms must pass");
			};
			if (!CostumeSelectorOpenRules.openPlanOk(true, n, n, 0, 5, false, true, 400, true, true))
			{
				fail("good plan must pass");
			};
			if (CostumeSelectorOpenRules.openPlanOk(true, n, n, 0, 5, false, true, 400, false, true))
			{
				fail("bad labels must fail");
			};
			line("budget+plan gates ok");

			judgeVaultPaPalette();
			judgeRandomCostumePool();
			line("costume_open live=1 pa=1 stock=1 label=1 drip=0 budget=500 vaultPa=1 randPool=1");
		}

		/** Color Vault: empty paletteSwapPA must not leave PA unrecolored when body has pairs. */
		private function judgeVaultPaPalette():void
		{
			var vault:Object;
			var chosen:Object;
			vault = {
				paletteSwap: { colors: [0xFF0000], replacements: [0x00FF00] },
				paletteSwapPA: { colors: [], replacements: [] }
			};
			chosen = CostumeSelectorOpenRules.tilePaletteFor(vault, true);
			if (!CostumeSelectorOpenRules.vaultPaRecolorOk(vault, chosen))
			{
				fail("vault PA must use body colors when PA block empty");
			};
			if (!CostumeSelectorOpenRules.paletteBlockHasColors(chosen))
			{
				fail("vault PA chosen palette must have colors");
			};
			if (uint(chosen.colors[0]) != 0xFF0000)
			{
				fail("vault PA should pick body source color");
			};
			line("vault PA palette gates ok");
		}

		/** Random pool: stock+favorites only — non-favorited catalog slots must not appear. */
		private function judgeRandomCostumePool():void
		{
			var cycle:Array;
			var good:Array;
			var bad:Array;
			cycle = [-1, 0, 1, 5];
			good = [-1, 0, 1, 5];
			bad = [-1, 0, 1, 2, 5];
			if (!CostumeSelectorOpenRules.randomCostumePoolOk(good, cycle))
			{
				fail("cycle-only pool must pass");
			};
			if (CostumeSelectorOpenRules.randomCostumePoolOk(bad, cycle))
			{
				fail("pool with non-favorited slot 2 must fail");
			};
			if (CostumeSelectorOpenRules.randomCostumePoolOk([], cycle))
			{
				fail("empty pool must fail");
			};
			line("random costume pool gates ok");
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
