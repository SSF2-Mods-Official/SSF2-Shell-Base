package
{
	import flash.desktop.NativeApplication;
	import flash.display.BitmapData;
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
			judgeVaultPaPath();
			judgeGameCostumeIndex();
			judgeRandomCostumePool();
			judgeGridSymClass();
			line("costume_open live=1 pa=1 stock=1 label=1 drip=0 budget=500 vaultPa=1 path=1 idx=1 randPool=1 symCls=1");
		}

		/** Vault PA paint via must match costumes shared-deep path. */
		private function judgeVaultPaPath():void
		{
			if (!CostumeSelectorOpenRules.vaultPaPaintPathMatchesCostumes("shared-deep", "shared-deep"))
			{
				fail("vault PA path must match costumes shared-deep");
			};
			if (CostumeSelectorOpenRules.vaultPaPaintPathMatchesCostumes("shared", "shared-deep"))
			{
				fail("shallow vault via must not match deep costumes");
			};
			if (CostumeSelectorOpenRules.vaultPaPaintPathMatchesCostumes("preview-shallow", "shared"))
			{
				fail("mismatched vault/costumes vias must fail");
			};
			if (CostumeSelectorOpenRules.vaultPaPlaced(88, 0, 88))
			{
				fail("vault n=88 pa=0 stock=88 must fail");
			};
			if (!CostumeSelectorOpenRules.vaultPaPlaced(88, 88, 88))
			{
				fail("vault pa+stock placed must pass");
			};
			line("vault PA path == costumes shared-deep ok");
		}

		/** OG cast favorite index must never be -2. */
		private function judgeGameCostumeIndex():void
		{
			if (!CostumeSelectorOpenRules.gameCostumeIndexOk(-1))
			{
				fail("base index -1 must pass");
			};
			if (!CostumeSelectorOpenRules.gameCostumeIndexOk(0))
			{
				fail("alt index 0 must pass");
			};
			if (!CostumeSelectorOpenRules.gameCostumeIndexOk(10))
			{
				fail("custom index 10 must pass");
			};
			if (CostumeSelectorOpenRules.gameCostumeIndexOk(-2))
			{
				fail("index -2 must fail (OG apply miss)");
			};
			if (CostumeSelectorOpenRules.favoriteGameIndexFromRaw(-1, false, true) != -100)
			{
				fail("ref-miss must not become costume=-2");
			};
			if (CostumeSelectorOpenRules.favoriteGameIndexFromRaw(-1, false, true) == -2)
			{
				fail("ref-miss formula regressed to -2");
			};
			if (CostumeSelectorOpenRules.favoriteGameIndexFromRaw(5, false, true) != 4)
			{
				fail("identity raw 5 with base must be game index 4");
			};
			if (CostumeSelectorOpenRules.favoriteGameIndexFromRaw(0, true, false) != 0)
			{
				fail("no-base raw 0 must stay 0");
			};
			if (CostumeSelectorOpenRules.indexOfCostumeIdentity(
				[{ profile: "Red", base: false }, { profile: "Blue", base: false }],
				{ profile: "Blue", base: false }) != 1)
			{
				fail("identity index must find Blue");
			};
			if (CostumeSelectorOpenRules.indexOfCostumeIdentity(
				[{ profile: "Red" }],
				{ profile: "Missing" }) != -1)
			{
				fail("missing identity must be -1");
			};
			line("game costume index gates ok");
		}

		/** Folder PNG wrappers must not Class-cache as flash.display::MovieClip (empty new). */
		private function judgeGridSymClass():void
		{
			if (CostumeSelectorOpenRules.gridSymClassOk("flash.display::MovieClip"))
			{
				fail("flash.display::MovieClip must not Class-cache");
			};
			if (CostumeSelectorOpenRules.gridSymClassOk("flash.display.MovieClip"))
			{
				fail("flash.display.MovieClip must not Class-cache");
			};
			if (CostumeSelectorOpenRules.gridSymClassOk("flash.display::Sprite"))
			{
				fail("flash.display::Sprite must not Class-cache");
			};
			if (!CostumeSelectorOpenRules.gridSymClassOk("pikachu_charselect"))
			{
				fail("linkage Class must Class-cache");
			};
			if (!CostumeSelectorOpenRules.gridSymClassOk("costume_selector_fla.container"))
			{
				fail("shell linkage must Class-cache");
			};
			line("grid sym class gate ok");
		}

		/**
		 * Color Vault: palette pick + PA *pixels* must change (stock-only remap is not enough).
		 */
		private function judgeVaultPaPalette():void
		{
			var vault:Object;
			var chosen:Object;
			var paBmd:BitmapData;
			var stockBmd:BitmapData;
			var beforePa:uint;
			var afterPa:uint;
			var afterStock:uint;
			var paHits:int;
			var stockHits:int;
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
			paBmd = new BitmapData(4, 4, true, 0xFFFF0000);
			stockBmd = new BitmapData(4, 4, true, 0xFFFF0000);
			beforePa = uint(paBmd.getPixel32(1, 1));
			paHits = CostumeSelectorOpenRules.remapBitmapExact(paBmd, chosen.colors, chosen.replacements);
			stockHits = CostumeSelectorOpenRules.remapBitmapExact(stockBmd, chosen.colors, chosen.replacements);
			afterPa = uint(paBmd.getPixel32(1, 1));
			afterStock = uint(stockBmd.getPixel32(1, 1));
			if (!CostumeSelectorOpenRules.vaultPaPixelsChanged(beforePa, afterPa, paHits))
			{
				fail("vault PA pixels must change after remap hits=" + paHits);
			};
			if (paHits < 1)
			{
				fail("vault PA remap must hit pixels");
			};
			if (stockHits < 1 || afterStock == beforePa)
			{
				fail("stock remap control must also hit (shared palette)");
			};
			if ((afterPa & 0xFFFFFF) != 0x00FF00)
			{
				fail("vault PA pixel should be remapped green");
			};
			paBmd.dispose();
			stockBmd.dispose();
			line("vault PA pixel remap ok hits=" + paHits);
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
