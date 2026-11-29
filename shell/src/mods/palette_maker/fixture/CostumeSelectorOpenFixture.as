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
	 * External Hayven-open fixture (no game).
	 * Fails if: menu not shown first, preReveal too heavy, batch≠3, PA missing,
	 * one-by-one / sync deep crawl, or shallow frame paint over budget.
	 * Times synthetic depth-2 vs depth-12 walks + costume-list clone cost.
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
			var shallowVisits:int;
			var deepVisits:int;
			var cloneMs:int;
			var shallowMs:Number;
			var deepMs:Number;
			var n:int;
			var batch:int;

			n = CostumeSelectorOpenRules.FIXTURE_TILE_COUNT;
			batch = CostumeSelectorOpenRules.hayvenBatchSize();
			line("costume_selector_open_fixture hayven external n=" + n + " batch=" + batch);

			if (batch != 3)
			{
				fail("hayven batch must be 3");
			};
			/* tagEngineCostume must share palette refs (no deep clone on open). */
			{
				var srcPal:Object = { colors: [1, 2], replacements: [3, 4] };
				var srcCos:Object = { profile: "Red", paletteSwap: srcPal, paletteSwapPA: srcPal };
				var tagged:Object = CostumeSelectorOpenRules.tagEngineCostume(srcCos, 2);
				if (!tagged || tagged._gameCostumeIndex != 2)
				{
					fail("tagEngineCostume index");
				};
				if (tagged.paletteSwap != srcPal)
				{
					fail("tagEngineCostume must share paletteSwap ref");
				};
				line("tagEngineCostume share-ref ok");
			};
			if (CostumeSelectorOpenRules.framesForTiles(n, 3) != 7)
			{
				fail("20 tiles / batch 3 must be 7 frames");
			};
			if (CostumeSelectorOpenRules.framesForTiles(14, 14) != 1)
			{
				fail("sync all-14 is one frame (anti-Hayven)");
			};
			line("schedule frames ok");

			/* Depth crawl: depth-12 visits far more nodes than depth-2 (Shell PaletteDeep vs Hayven). */
			shallowVisits = CostumeSelectorOpenRules.treeVisitCount(3, 5, 2);
			deepVisits = CostumeSelectorOpenRules.treeVisitCount(3, 5, 12);
			line("tree visits shallow(d2)=" + shallowVisits + " deep(d12)=" + deepVisits);
			if (deepVisits <= shallowVisits)
			{
				fail("depth-12 must visit more nodes than depth-2");
			};
			if (CostumeSelectorOpenRules.framePaintOk(3, 1, true))
			{
				fail("deep frame paint must fail");
			};
			if (!CostumeSelectorOpenRules.framePaintOk(3, 1, false))
			{
				fail("shallow 3×1ms must pass frame budget");
			};
			if (CostumeSelectorOpenRules.framePaintOk(3, 20, false))
			{
				fail("shallow 3×20ms must exceed frame budget");
			};
			line("depth + framePaintOk gates");

			/* Time list-clone style work Shell still does before reveal (anti-Hayven). */
			cloneMs = timeCloneCost(n);
			shallowMs = Math.max(0.05, cloneMs / Number(n));
			deepMs = shallowMs * (deepVisits / Math.max(1, shallowVisits));
			line("timed cloneMs=" + cloneMs + " shallowMs~=" + shallowMs.toFixed(2)
				+ " deepMs~=" + deepMs.toFixed(2));

			/* Hayven plan: show first, batch 3, light preReveal, shallow, PA on. */
			if (!CostumeSelectorOpenRules.openPlanOk(true, n, 3, 5, 1.0, false, true))
			{
				fail("hayven plan must pass");
			};
			/* Shell anti-patterns that feel laggy vs Hayven. */
			if (CostumeSelectorOpenRules.openPlanOk(false, n, 3, 5, 1.0, false, true))
			{
				fail("show-after-heavy-work must fail");
			};
			if (CostumeSelectorOpenRules.openPlanOk(true, n, 14, 5, 1.0, false, true))
			{
				fail("batch 14 (sync strip) must fail");
			};
			if (CostumeSelectorOpenRules.openPlanOk(true, n, 3, 200, 1.0, false, true))
			{
				fail("preReveal 200ms must fail");
			};
			if (CostumeSelectorOpenRules.openPlanOk(true, n, 3, 5, 1.0, true, true))
			{
				fail("deep crawl must fail");
			};
			if (CostumeSelectorOpenRules.openPlanOk(true, n, 3, 5, 1.0, false, false))
			{
				fail("missing PA must fail");
			};
			/* Live miss: 14× PA deep before fade (~4314ms). */
			if (CostumeSelectorOpenRules.openPlanOk(true, 14, 14, 4314, deepMs, true, true))
			{
				fail("4314ms pa-deep-batch must fail");
			};
			if (CostumeSelectorOpenRules.openPaintOk(4314, true, 0, "pa-deep-batch"))
			{
				fail("openPaintOk must reject pa-deep-batch");
			};
			if (CostumeSelectorOpenRules.openPaintOk(5, true, 0, "stock"))
			{
				fail("openPaintOk must reject stockOnly");
			};
			/* If clone-all-before-reveal alone exceeds budget, that path is not Hayven. */
			if (cloneMs > CostumeSelectorOpenRules.OPEN_BLOCK_MS)
			{
				if (CostumeSelectorOpenRules.preRevealOk(cloneMs))
				{
					fail("clone-all preReveal must fail when timed over budget");
				};
				line("clone-all preReveal rejected cloneMs=" + cloneMs);
			}
			else
			{
				line("clone-all under budget cloneMs=" + cloneMs + " (still require show-first)");
			};
			/* Sync one-shot of all tiles with deep-scaled cost must fail frame budget. */
			if (CostumeSelectorOpenRules.framePaintOk(n, deepMs, false) && deepMs > 0.5)
			{
				fail("unexpected: deep-scaled all-tiles still under frame budget");
			};
			if (CostumeSelectorOpenRules.framePaintOk(n, deepMs, true))
			{
				fail("deep all-tiles frame must fail");
			};
			line("anti-lag gates ok");
			line("costume_open hayven=1 showFirst=1 batch=3 pa=1 deepCrawl=0 syncAll=0");
		}

		/** Clone N costume-like palette objects — Shell browse list style. */
		private function timeCloneCost(count:int):int
		{
			var t0:int;
			var i:int;
			var src:Object;
			var colors:Array;
			var reps:Array;
			var j:int;
			var copy:Object;
			colors = [];
			reps = [];
			for (j = 0; j < 48; j++)
			{
				colors.push(0xFF000000 + j);
				reps.push(0xFF100000 + j);
			};
			src = {
				profile: "Default",
				paletteSwap: { colors: colors, replacements: reps },
				paletteSwapPA: { colors: colors.concat(), replacements: reps.concat() }
			};
			t0 = getTimer();
			for (i = 0; i < count; i++)
			{
				copy = cloneCostume(src);
				if (!copy || !copy.paletteSwap)
				{
					fail("clone produced empty costume");
					return getTimer() - t0;
				};
			};
			return getTimer() - t0;
		}

		private function cloneCostume(src:Object):Object
		{
			var out:Object;
			var ps:Object;
			var pa:Object;
			ps = src.paletteSwap;
			pa = src.paletteSwapPA;
			out = {
				profile: src.profile,
				paletteSwap: {
					colors: (ps.colors as Array).concat(),
					replacements: (ps.replacements as Array).concat()
				},
				paletteSwapPA: {
					colors: (pa.colors as Array).concat(),
					replacements: (pa.replacements as Array).concat()
				}
			};
			return out;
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
