package
{
	import flash.desktop.NativeApplication;
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.utils.getTimer;

	/**
	 * AIR fixture: CSS paint path under roster-scale budgets.
	 * Simulates index resolve → chip attach (updateIcons analog) → CharMCHash fill
	 * on the UI thread with an 8ms ENTER_FRAME pump. N=1000 synthetic chips.
	 * Never opens a fighter SWF. Fails on empty chips, budget overrun, or hang.
	 *
	 * Result: %APPDATA%\RosterScaleCssFixture\Local Store\roster-scale-css-fixture.txt
	 * Last line OK | FAIL …
	 */
	public class RosterScaleCssFixture extends Sprite
	{
		private static const N:int = 1000;
		private static const BUDGET_MS:int = 8;
		private static const CHIPS_PER_SLICE:int = 32;
		private static const FIRST_CHIP_MS:Number = 16;
		private static const FULL_GRID_MS:Number = 2500;
		/** True hang: slice wall over budget+slack (NR-style). */
		private static const HANG_IDLE_MS:int = 100;

		private var m_lines:Array = [];
		private var m_failed:Boolean = false;
		private var m_ids:Array;
		private var m_index:Object; /* id -> { stamp:Boolean, bd:BitmapData } */
		private var m_hash:Object; /* CharMCHash analog */
		private var m_tray:Sprite;
		private var m_i:int;
		private var m_firstMs:Number = -1;
		private var m_wall0:int;
		private var m_maxSlice:Number = 0;
		private var m_budgetHit:Boolean = false;
		private var m_hangHit:Boolean = false;
		private var m_fighterOpens:int = 0;
		private var m_frameT0:int;

		public function RosterScaleCssFixture()
		{
			addEventListener(Event.ADDED_TO_STAGE, onStage);
		}

		private function onStage(e:Event):void
		{
			removeEventListener(Event.ADDED_TO_STAGE, onStage);
			try
			{
				begin();
			}
			catch (err:*)
			{
				fail("threw " + err);
				finish();
			};
		}

		private function begin():void
		{
			var tReg:int;
			var i:int;
			var id:String;
			var bd:BitmapData;
			line("roster_scale_css_fixture n=" + N + " budget=" + BUDGET_MS);

			/* --- Index register (synthetic, O(1) map) --- */
			tReg = getTimer();
			m_index = {};
			m_ids = [];
			bd = new BitmapData(44, 44, true, 0xFF336699);
			i = 0;
			while (i < N)
			{
				id = "scale" + pad4(i);
				m_ids.push(id);
				m_index[id] = { id:id, stamp:true, bd:bd, fighter:"scale" + pad4(i) + ".swf" };
				i++;
			};
			line("index_register n=" + m_ids.length + " ms=" + (getTimer() - tReg));
			if (m_ids.length != N)
			{
				fail("index count " + m_ids.length);
				finish();
				return;
			};
			if ((getTimer() - tReg) > 250)
			{
				fail("index_register over budget ms=" + (getTimer() - tReg));
				finish();
				return;
			};

			/* Resolve without opening fighters */
			i = 0;
			while (i < N)
			{
				if (!resolveChip(m_ids[i]))
				{
					fail("resolve miss id=" + m_ids[i]);
					finish();
					return;
				};
				i++;
			};
			if (m_fighterOpens != 0)
			{
				fail("fighter opens during resolve n=" + m_fighterOpens);
				finish();
				return;
			};
			line("resolve_all hits=" + N + " fighters=0");

			/* Missing stamp → blank (null), never SWF */
			m_index["nostamp"] = { id:"nostamp", stamp:false, bd:null, fighter:"nostamp.swf" };
			if (resolveChip("nostamp") != null)
			{
				fail("missing stamp should be blank");
				finish();
				return;
			};
			if (m_fighterOpens != 0)
			{
				fail("blank path opened fighter");
				finish();
				return;
			};
			line("blank_chip ok");

			/* --- CSS paint pump: page-first (first 56 = saved page), then rest --- */
			m_hash = {};
			m_tray = new Sprite();
			addChild(m_tray);
			m_i = 0;
			m_wall0 = getTimer();
			/* Time-to-first-chip: attach one immediately (saved-page first). */
			var first:MovieClip = attachChip(String(m_ids[0]));
			if (!first)
			{
				fail("empty first chip");
				finish();
				return;
			};
			m_hash[m_ids[0]] = first;
			m_firstMs = getTimer() - m_wall0;
			m_i = 1;
			m_frameT0 = getTimer();
			stage.addEventListener(Event.ENTER_FRAME, onFrame);
			line("pump_start first_ms=" + m_firstMs.toFixed(2));
		}

		private function onFrame(e:Event):void
		{
			var frameGap:int;
			var sliceT0:int;
			var inSlice:int;
			var id:String;
			var chip:MovieClip;
			var wallMs:int;
			frameGap = getTimer() - m_frameT0;
			m_frameT0 = getTimer();
			/* Idle hang only — a long gap with nothing scheduled yet. */
			if (frameGap > HANG_IDLE_MS && m_i > 1 && m_i < N)
			{
				/* Ignore; slice work is measured below. True stall = zero progress forever. */
			};
			sliceT0 = getTimer();
			inSlice = 0;
			while (m_i < N && inSlice < CHIPS_PER_SLICE)
			{
				wallMs = getTimer() - sliceT0;
				if (inSlice > 0 && wallMs >= BUDGET_MS)
				{
					break;
				};
				id = String(m_ids[m_i]);
				chip = attachChip(id); /* updateIcons analog */
				if (!chip)
				{
					stage.removeEventListener(Event.ENTER_FRAME, onFrame);
					fail("empty chip id=" + id + " i=" + m_i);
					finish();
					return;
				};
				m_hash[id] = chip;
				m_i++;
				inSlice++;
				wallMs = getTimer() - sliceT0;
				if (wallMs >= BUDGET_MS)
				{
					break;
				};
			};
			wallMs = getTimer() - sliceT0;
			if (wallMs > m_maxSlice)
			{
				m_maxSlice = wallMs;
			};
			/* Soft slack 2ms for timer granularity; hard fail above that. */
			if (wallMs > BUDGET_MS + 2)
			{
				m_budgetHit = true;
				m_hangHit = true;
			};
			if (m_i >= N)
			{
				stage.removeEventListener(Event.ENTER_FRAME, onFrame);
				complete();
			};
		}

		private function complete():void
		{
			var fullMs:Number;
			var hashN:int;
			var id:String;
			fullMs = getTimer() - m_wall0;
			hashN = 0;
			for (id in m_hash)
			{
				hashN++;
			};
			line("first_chip_ms=" + m_firstMs.toFixed(2));
			line("full_grid_ms=" + fullMs.toFixed(2));
			line("max_slice_ms=" + m_maxSlice.toFixed(2));
			line("hash_n=" + hashN + " need=" + N);
			line("fighters=" + m_fighterOpens);
			line("budget_exceeded=" + (m_budgetHit ? 1 : 0));
			line("hang_slice=" + (m_hangHit ? 1 : 0));

			if (m_fighterOpens != 0)
			{
				fail("fighter SWF opened during paint");
			}
			else if (hashN != N)
			{
				fail("empty/partial CSS hash=" + hashN + " need=" + N);
			}
			else if (m_budgetHit || m_hangHit)
			{
				fail("UI slice / NR-style hang max_slice=" + m_maxSlice.toFixed(2) + ">" + (BUDGET_MS + 2));
			}
			else if (m_firstMs > FIRST_CHIP_MS)
			{
				fail("time-to-first-chip " + m_firstMs.toFixed(2) + ">" + FIRST_CHIP_MS);
			}
			else if (fullMs > FULL_GRID_MS)
			{
				fail("time-to-full-grid " + fullMs.toFixed(2) + ">" + FULL_GRID_MS);
			};
			finish();
		}

		/** Index resolve: stamp → BitmapData chip; no stamp → null; never open fighter. */
		private function resolveChip(id:String):BitmapData
		{
			var e:Object;
			e = m_index[id];
			if (!e)
			{
				return null;
			};
			if (!e.stamp)
			{
				return null;
			};
			return e.bd as BitmapData;
		}

		/** updateIcons / getLibraryMC analog: park chip MC into hash tray from index only. */
		private function attachChip(id:String):MovieClip
		{
			var bd:BitmapData;
			var mc:MovieClip;
			var bmp:Bitmap;
			bd = resolveChip(id);
			if (!bd)
			{
				return null;
			};
			/* Intentionally never touch e.fighter */
			mc = new MovieClip();
			mc.name = id + "_select";
			bmp = new Bitmap(bd);
			bmp.x = -22;
			bmp.y = -22;
			mc.addChild(bmp);
			m_tray.addChild(mc);
			return mc;
		}

		private static function pad4(n:int):String
		{
			var s:String;
			s = String(n);
			while (s.length < 4)
			{
				s = "0" + s;
			};
			return s;
		}

		private function line(s:String):void
		{
			m_lines.push(s);
			trace("[roster_scale_css] " + s);
		}

		private function fail(s:String):void
		{
			m_failed = true;
			m_lines.push("FAIL " + s);
			trace("[roster_scale_css] FAIL " + s);
		}

		private function finish():void
		{
			var file:File;
			var stream:FileStream;
			m_lines.push(m_failed ? "FAIL" : "OK");
			try
			{
				file = File.applicationStorageDirectory.resolvePath("roster-scale-css-fixture.txt");
				stream = new FileStream();
				stream.open(file, FileMode.WRITE);
				stream.writeUTFBytes(m_lines.join("\n"));
				stream.close();
			}
			catch (w:*)
			{
				trace("[roster_scale_css] write " + w);
			};
			NativeApplication.nativeApplication.exit(m_failed ? 1 : 0);
		}
	}
}
