package
{
	import flash.desktop.NativeApplication;
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.Loader;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.display.StageAlign;
	import flash.display.StageScaleMode;
	import flash.events.Event;
	import flash.events.IOErrorEvent;
	import flash.events.KeyboardEvent;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.system.LoaderContext;
	import flash.text.TextField;
	import flash.text.TextFormat;
	import flash.ui.Keyboard;
	import flash.utils.ByteArray;
	import flash.utils.getTimer;

	/**
	 * Visible AIR fixture: load 1000 distinct select.png-style stamps via File+loadBytes
	 * (same path shape as ExpansionFolderUi), park ALL on ONE dense CSS page (40×25).
	 * Esc closes. Result: %APPDATA%\RosterScaleCssFixture\Local Store\roster-scale-css-fixture.txt
	 */
	public class RosterScaleCssFixture extends Sprite
	{
		private static const N:int = 1000;
		private static const BUDGET_MS:int = 8;
		private static const KICKS_PER_SLICE:int = 16;
		private static const FIRST_CHIP_MS:Number = 500;
		private static const FULL_GRID_MS:Number = 8000;

		private static const COLS:int = 40;
		private static const ROWS:int = 25;
		private static const CELL:int = 22;
		private static const CHIP:int = 20;
		private static const MARGIN:int = 16;
		private static const TOP_BAR:int = 48;

		private var m_lines:Array = [];
		private var m_failed:Boolean = false;
		private var m_done:Boolean = false;
		private var m_ids:Array;
		private var m_index:Object;
		private var m_hash:Object;
		private var m_cells:Array;

		private var m_grid:Sprite;
		private var m_status:TextField;
		private var m_title:TextField;

		private var m_kickI:int;
		private var m_firstMs:Number = -1;
		private var m_wall0:int;
		private var m_maxSlice:Number = 0;
		private var m_budgetHit:Boolean = false;
		private var m_hangHit:Boolean = false;
		private var m_fighterOpens:int = 0;
		private var m_painted:int = 0;
		private var m_decoded:int = 0;
		private var m_kickStarted:int = 0;
		private var m_ioBytes:Number = 0;
		private var m_pumping:Boolean = false;

		public function RosterScaleCssFixture()
		{
			addEventListener(Event.ADDED_TO_STAGE, onStage);
		}

		private function onStage(e:Event):void
		{
			removeEventListener(Event.ADDED_TO_STAGE, onStage);
			stage.align = StageAlign.TOP_LEFT;
			stage.scaleMode = StageScaleMode.NO_SCALE;
			stage.addEventListener(KeyboardEvent.KEY_DOWN, onKey);
			try
			{
				begin();
			}
			catch (err:*)
			{
				fail("threw " + err);
				finish(false);
			};
		}

		private function begin():void
		{
			var tReg:int;
			var i:int;
			var id:String;
			var col:int;
			var row:int;
			var cell:Sprite;
			var stamps:File;
			var sample:File;
			if (COLS * ROWS != N)
			{
				fail("grid " + COLS + "x" + ROWS + " != N " + N);
				finish(false);
				return;
			};
			line("roster_scale_css_fixture n=" + N + " budget=" + BUDGET_MS
				+ " one_page=" + COLS + "x" + ROWS + " cell=" + CELL + " via=png-loadBytes");

			drawBg();
			m_title = makeLabel(14, 0xE8A020, true);
			m_title.text = "Roster-scale — " + N + " real PNGs on ONE page (" + COLS + "×" + ROWS + ")";
			m_title.x = MARGIN;
			m_title.y = 8;
			addChild(m_title);
			m_status = makeLabel(12, 0xF2F2F2, false);
			m_status.x = MARGIN;
			m_status.y = 28;
			addChild(m_status);

			m_grid = new Sprite();
			m_grid.x = MARGIN;
			m_grid.y = TOP_BAR;
			addChild(m_grid);

			m_cells = [];
			i = 0;
			while (i < N)
			{
				col = i % COLS;
				row = int(i / COLS);
				cell = new Sprite();
				cell.x = col * CELL;
				cell.y = row * CELL;
				cell.graphics.beginFill(0x2A2A36, 1);
				cell.graphics.lineStyle(1, 0xE8A020, 0.4);
				cell.graphics.drawRoundRect(0, 0, CHIP, CHIP, 2, 2);
				cell.graphics.endFill();
				m_grid.addChild(cell);
				m_cells[i] = cell;
				i++;
			};

			stamps = File.applicationDirectory.resolvePath("stamps");
			if (!stamps.exists || !stamps.isDirectory)
			{
				fail("missing stamps/ — run prepare-stamps.ps1");
				finish(false);
				return;
			};
			sample = stamps.resolvePath("scale0000.png");
			if (!sample.exists)
			{
				fail("missing stamps/scale0000.png");
				finish(false);
				return;
			};

			tReg = getTimer();
			m_index = {};
			m_ids = [];
			i = 0;
			while (i < N)
			{
				id = "scale" + pad4(i);
				m_ids.push(id);
				m_index[id] = {
					id:id,
					stamp:true,
					path:"stamps/scale" + pad4(i) + ".png",
					bd:null,
					loading:false,
					slot:i,
					fighter:"scale" + pad4(i) + ".swf"
				};
				i++;
			};
			line("index_register n=" + m_ids.length + " ms=" + (getTimer() - tReg) + " stamps=png");
			if (m_ids.length != N || (getTimer() - tReg) > 250)
			{
				fail("index_register bad n=" + m_ids.length + " ms=" + (getTimer() - tReg));
				finish(false);
				return;
			};

			/* Resolve is path-only until decode — missing stamp stays blank (no fighter open). */
			m_index["nostamp"] = { id:"nostamp", stamp:false, path:null, bd:null, loading:false, slot:-1, fighter:"x.swf" };
			if (resolveChip("nostamp") != null)
			{
				fail("missing stamp should be blank");
				finish(false);
				return;
			};
			line("blank_chip ok");
			if (m_fighterOpens != 0)
			{
				fail("fighter opens during resolve");
				finish(false);
				return;
			};

			m_hash = {};
			m_kickI = 0;
			m_wall0 = getTimer();
			m_pumping = true;
			stage.addEventListener(Event.ENTER_FRAME, onFrame);
			setStatus("loading PNG 0/" + N + "…");
			line("pump_start via=File+loadBytes");
		}

		private function onFrame(e:Event):void
		{
			var sliceT0:int = getTimer();
			var inSlice:int = 0;
			var wallMs:int;
			if (!m_pumping)
			{
				return;
			};
			while (m_kickI < N && inSlice < KICKS_PER_SLICE)
			{
				wallMs = getTimer() - sliceT0;
				if (inSlice > 0 && wallMs >= BUDGET_MS)
				{
					break;
				};
				kickLoad(m_kickI);
				m_kickI++;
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
			if (wallMs > BUDGET_MS + 4)
			{
				m_budgetHit = true;
				m_hangHit = true;
			};
			setStatus("png " + m_decoded + "/" + N + " painted=" + m_painted
				+ " kick=" + m_kickStarted + " maxSlice=" + m_maxSlice.toFixed(0) + "ms");
			if (m_painted >= N)
			{
				stage.removeEventListener(Event.ENTER_FRAME, onFrame);
				m_pumping = false;
				complete();
			};
		}

		private function kickLoad(slot:int):void
		{
			var id:String = String(m_ids[slot]);
			var e:Object = m_index[id];
			var file:File;
			var stream:FileStream;
			var bytes:ByteArray;
			var loader:Loader;
			var ctx:LoaderContext;
			if (!e || !e.stamp || e.bd || e.loading)
			{
				return;
			};
			e.loading = true;
			m_kickStarted++;
			try
			{
				file = File.applicationDirectory.resolvePath(String(e.path));
				if (!file.exists)
				{
					e.loading = false;
					fail("missing png " + e.path);
					stage.removeEventListener(Event.ENTER_FRAME, onFrame);
					m_pumping = false;
					finish(false);
					return;
				};
				stream = new FileStream();
				stream.open(file, FileMode.READ);
				bytes = new ByteArray();
				stream.readBytes(bytes);
				stream.close();
				m_ioBytes += bytes.length;
				loader = new Loader();
				loader.contentLoaderInfo.addEventListener(Event.COMPLETE, function(ev:Event):void
				{
					onPng(slot, id, loader);
				});
				loader.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR, function(ev:IOErrorEvent):void
				{
					e.loading = false;
					fail("png io " + e.path);
					stage.removeEventListener(Event.ENTER_FRAME, onFrame);
					m_pumping = false;
					finish(false);
				});
				ctx = new LoaderContext();
				ctx.checkPolicyFile = false;
				loader.loadBytes(bytes, ctx);
			}
			catch (err:*)
			{
				e.loading = false;
				fail("kick " + id + " " + err);
				stage.removeEventListener(Event.ENTER_FRAME, onFrame);
				m_pumping = false;
				finish(false);
			};
		}

		private function onPng(slot:int, id:String, loader:Loader):void
		{
			var e:Object = m_index[id];
			var content:*;
			var bd:BitmapData;
			if (!e)
			{
				return;
			};
			try
			{
				content = loader.content;
				if (content is Bitmap)
				{
					bd = (content as Bitmap).bitmapData;
				};
			}
			catch (err:*)
			{
				fail("decode " + id + " " + err);
				stage.removeEventListener(Event.ENTER_FRAME, onFrame);
				m_pumping = false;
				finish(false);
				return;
			};
			if (!bd)
			{
				fail("empty decode " + id);
				stage.removeEventListener(Event.ENTER_FRAME, onFrame);
				m_pumping = false;
				finish(false);
				return;
			};
			e.bd = bd;
			e.loading = false;
			m_decoded++;
			if (!parkChip(slot))
			{
				fail("park " + id);
				stage.removeEventListener(Event.ENTER_FRAME, onFrame);
				m_pumping = false;
				finish(false);
				return;
			};
			m_painted++;
			if (m_firstMs < 0)
			{
				m_firstMs = getTimer() - m_wall0;
				line("first_chip_ms=" + m_firstMs.toFixed(2));
			};
			if (m_painted >= N && m_pumping)
			{
				stage.removeEventListener(Event.ENTER_FRAME, onFrame);
				m_pumping = false;
				complete();
			};
		}

		private function complete():void
		{
			var fullMs:Number = getTimer() - m_wall0;
			var hashN:int = 0;
			var id:String;
			for (id in m_hash)
			{
				hashN++;
			};
			if (m_firstMs < 0)
			{
				m_firstMs = fullMs;
			};
			line("full_grid_ms=" + fullMs.toFixed(2));
			line("max_slice_ms=" + m_maxSlice.toFixed(2));
			line("hash_n=" + hashN + " need=" + N);
			line("decoded=" + m_decoded + " kicked=" + m_kickStarted);
			line("io_bytes=" + int(m_ioBytes));
			line("fighters=" + m_fighterOpens);
			line("budget_exceeded=" + (m_budgetHit ? 1 : 0));
			line("hang_slice=" + (m_hangHit ? 1 : 0));
			line("layout=one_page_" + COLS + "x" + ROWS);
			line("via=png-File-loadBytes");

			if (m_fighterOpens != 0)
			{
				fail("fighter SWF opened during paint");
			}
			else if (hashN != N || m_decoded != N)
			{
				fail("empty/partial CSS hash=" + hashN + " decoded=" + m_decoded + " need=" + N);
			}
			else if (m_budgetHit || m_hangHit)
			{
				fail("UI slice hang max_slice=" + m_maxSlice.toFixed(2));
			}
			else if (m_firstMs > FIRST_CHIP_MS)
			{
				fail("time-to-first-chip " + m_firstMs.toFixed(2));
			}
			else if (fullMs > FULL_GRID_MS)
			{
				fail("time-to-full-grid " + fullMs.toFixed(2));
			};

			setStatus((m_failed ? "FAIL" : "OK")
				+ " — " + hashN + "/" + N + " PNG chips one page"
				+ "  first=" + m_firstMs.toFixed(0) + "ms full=" + fullMs.toFixed(0)
				+ "ms maxSlice=" + m_maxSlice.toFixed(1) + "ms  |  Esc closes");
			finish(true);
		}

		private function parkChip(slot:int):MovieClip
		{
			var id:String = String(m_ids[slot]);
			var bd:BitmapData = resolveChip(id);
			var mc:MovieClip;
			var bmp:Bitmap;
			var cell:Sprite;
			if (!bd)
			{
				return null;
			};
			mc = new MovieClip();
			mc.name = id + "_select";
			bmp = new Bitmap(bd);
			bmp.smoothing = true;
			if (bd.width > 0)
			{
				bmp.scaleX = Number(CHIP) / bd.width;
				bmp.scaleY = Number(CHIP) / bd.height;
			};
			mc.addChild(bmp);
			cell = m_cells[slot] as Sprite;
			if (cell)
			{
				while (cell.numChildren > 0)
				{
					cell.removeChildAt(0);
				};
				cell.addChild(mc);
			};
			m_hash[id] = mc;
			return mc;
		}

		private function resolveChip(id:String):BitmapData
		{
			var e:Object = m_index[id];
			if (!e || !e.stamp)
			{
				return null;
			};
			/* Stamp path present but not yet decoded → blank (no fighter open). */
			return e.bd as BitmapData;
		}

		private function drawBg():void
		{
			var w:Number = stage ? stage.stageWidth : 920;
			var h:Number = stage ? stage.stageHeight : 640;
			graphics.clear();
			graphics.beginFill(0x101018, 1);
			graphics.drawRect(0, 0, w, h);
			graphics.endFill();
		}

		private function makeLabel(size:int, color:uint, bold:Boolean):TextField
		{
			var tf:TextField = new TextField();
			tf.defaultTextFormat = new TextFormat("_sans", size, color, bold);
			tf.autoSize = "left";
			tf.selectable = false;
			tf.mouseEnabled = false;
			return tf;
		}

		private function setStatus(s:String):void
		{
			if (m_status)
			{
				m_status.text = s;
			};
		}

		private function onKey(e:KeyboardEvent):void
		{
			if (e.keyCode == Keyboard.ESCAPE)
			{
				NativeApplication.nativeApplication.exit(m_failed ? 1 : 0);
			};
		}

		private static function pad4(n:int):String
		{
			var s:String = String(n);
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

		private function finish(keepOpen:Boolean):void
		{
			var file:File;
			var stream:FileStream;
			if (m_done)
			{
				return;
			};
			m_done = true;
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
			};
			if (!keepOpen)
			{
				NativeApplication.nativeApplication.exit(m_failed ? 1 : 0);
			};
		}
	}
}
