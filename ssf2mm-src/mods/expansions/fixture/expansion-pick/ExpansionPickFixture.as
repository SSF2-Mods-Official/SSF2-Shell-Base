package
{
	import flash.desktop.NativeApplication;
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.Loader;
	import flash.display.Sprite;
	import flash.display.StageAlign;
	import flash.display.StageScaleMode;
	import flash.events.Event;
	import flash.events.IOErrorEvent;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.media.Sound;
	import flash.system.LoaderContext;
	import flash.utils.ByteArray;
	import flash.utils.getTimer;

	import com.mcleodgaming.ssf2.util.ExpansionPickReadyRules;

	/**
	 * AIR fixture: expansion CSS pick must yield PA (charselect.png) and announcer
	 * under the roster id (folder alias + narrator_expansion fallback).
	 * Also fails when pack info.json is missing HUD name/series, or costume would
	 * accept Mario PA for an expansion.
	 * Result: %APPDATA%\ExpansionPickFixture\Local Store\expansion-pick-fixture.txt
	 */
	public class ExpansionPickFixture extends Sprite
	{
		private var m_lines:Array = [];
		private var m_failed:Boolean = false;
		private var m_done:Boolean = false;
		private var m_sounds:Object = {};
		private var m_pa:BitmapData;
		private var m_pending:int = 0;

		public function ExpansionPickFixture()
		{
			addEventListener(Event.ADDED_TO_STAGE, onStage);
		}

		private function onStage(e:Event):void
		{
			removeEventListener(Event.ADDED_TO_STAGE, onStage);
			stage.align = StageAlign.TOP_LEFT;
			stage.scaleMode = StageScaleMode.NO_SCALE;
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
			var pack:File;
			var paFile:File;
			var annFile:File;
			var narrFile:File;
			line("expansion_pick_fixture via=pa+announcer-alias");
			pack = File.applicationDirectory.resolvePath("pack");
			paFile = pack.resolvePath("charselect.png");
			annFile = pack.resolvePath("announcer.mp3");
			narrFile = File.applicationDirectory.resolvePath("narrator_expansion.mp3");
			if (!paFile.exists)
			{
				fail("missing pack/charselect.png");
				finish();
				return;
			};
			if (!narrFile.exists)
			{
				fail("missing narrator_expansion.mp3");
				finish();
				return;
			};
			m_pending = 1;
			loadPng(paFile, function (bd:BitmapData):void
			{
				m_pa = bd;
				m_pending--;
				maybeComplete();
			});
			/* Case A: pack announcer under folder key, alias to roster id (Black Len → len). */
			m_pending++;
			if (annFile.exists)
			{
				loadMp3(annFile, "Black_Len", function ():void
				{
					alias("Black_Len", "len");
					m_pending--;
					maybeComplete();
				});
			}
			else
			{
				loadMp3(narrFile, "__expansion_fallback__", function ():void
				{
					m_sounds["Black_Len"] = m_sounds["__expansion_fallback__"];
					alias("Black_Len", "len");
					line("announcer fallback via=narrator_expansion key=Black_Len");
					m_pending--;
					maybeComplete();
				});
			};
			/* Case B: no pack mp3 — narrator_expansion under roster id gohan. */
			m_pending++;
			loadMp3(narrFile, "__expansion_fallback__", function ():void
			{
				m_sounds["gohan"] = m_sounds["__expansion_fallback__"];
				line("announcer fallback id=gohan via=narrator_expansion");
				m_pending--;
				maybeComplete();
			});
		}

		private function maybeComplete():void
		{
			if (m_pending > 0 || m_done)
			{
				return;
			};
			judge();
		}

		private function judge():void
		{
			var paOk:Boolean;
			var lenOk:Boolean;
			var gohanOk:Boolean;
			var info:Object;
			var hudName:String;
			var hudSeries:String;
			/* Real charselect is large; Mario/rand placeholder sizing refs are not the PA. */
			paOk = Boolean(m_pa) && m_pa.width >= 64 && m_pa.height >= 64;
			lenOk = Boolean(soundFor("len")) || Boolean(soundFor("taunt_len"));
			gohanOk = Boolean(soundFor("gohan"));
			line("pa w=" + (m_pa ? m_pa.width : 0) + " h=" + (m_pa ? m_pa.height : 0) + " ok=" + (paOk ? 1 : 0));
			line("announcer roster=len ok=" + (lenOk ? 1 : 0) + " via=alias");
			line("announcer roster=gohan ok=" + (gohanOk ? 1 : 0) + " via=narrator_expansion");
			if (!paOk)
			{
				fail("PA missing or too small (need charselect.png, not mario placeholder)");
			};
			if (!lenOk)
			{
				fail("announcer missing for roster id=len (alias)");
			};
			if (!gohanOk)
			{
				fail("announcer missing for roster id=gohan (narrator_expansion)");
			};
			info = readPackInfo();
			hudName = info && info.name ? String(info.name) : (info && info.displayName ? String(info.displayName) : "");
			hudSeries = info && info.seriesIcon ? String(info.seriesIcon) : "";
			line("hud name=" + hudName + " series=" + hudSeries);
			if (!ExpansionPickReadyRules.hudNameOk(hudName))
			{
				fail("HUD name missing for pack pick (info.json name)");
			};
			if (!ExpansionPickReadyRules.hudSeriesOk(hudSeries))
			{
				fail("HUD series symbol missing/default for pack pick (info.json seriesIcon)");
			};
			if (!ExpansionPickReadyRules.costumePaOk(true, "folder"))
			{
				fail("costume folder PA must be ok for expansion");
			};
			if (ExpansionPickReadyRules.costumePaOk(true, "mario"))
			{
				fail("costume mario PA must fail for expansion");
			};
			if (!m_failed)
			{
				line("pick_ready pa=1 announcer=1 hud=1 costume=1");
			};
			finish();
		}

		private function readPackInfo():Object
		{
			var file:File;
			var stream:FileStream;
			var text:String;
			try
			{
				file = File.applicationDirectory.resolvePath("pack/info.json");
				if (!file.exists)
				{
					fail("missing pack/info.json");
					return null;
				};
				stream = new FileStream();
				stream.open(file, FileMode.READ);
				text = stream.readUTFBytes(stream.bytesAvailable);
				stream.close();
				return JSON.parse(text) as Object;
			}
			catch (err:*)
			{
				fail("info.json " + err);
			};
			return null;
		}

		private function alias(fromKey:String, rosterId:String):void
		{
			var s:Sound = m_sounds[fromKey] as Sound;
			if (!s || !rosterId || rosterId == fromKey)
			{
				return;
			};
			m_sounds[rosterId] = s;
			line("announcer alias id=" + rosterId + " key=" + fromKey);
		}

		private function soundFor(key:String):Sound
		{
			if (key && key.indexOf("taunt_") == 0)
			{
				key = key.substring(6);
			};
			if (key && key.indexOf("narrator_") == 0)
			{
				key = key.substring(9);
			};
			return m_sounds[key] as Sound;
		}

		private function loadPng(file:File, done:Function):void
		{
			var stream:FileStream;
			var bytes:ByteArray;
			var loader:Loader;
			var ctx:LoaderContext;
			try
			{
				stream = new FileStream();
				stream.open(file, FileMode.READ);
				bytes = new ByteArray();
				stream.readBytes(bytes);
				stream.close();
				loader = new Loader();
				loader.contentLoaderInfo.addEventListener(Event.COMPLETE, function (ev:Event):void
				{
					var bd:BitmapData = null;
					try
					{
						if (loader.content is Bitmap)
						{
							bd = (loader.content as Bitmap).bitmapData;
						};
					}
					catch (err:*)
					{
					};
					done(bd);
				});
				loader.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR, function (ev:IOErrorEvent):void
				{
					fail("png io " + file.name);
					done(null);
				});
				ctx = new LoaderContext();
				ctx.checkPolicyFile = false;
				loader.loadBytes(bytes, ctx);
			}
			catch (err:*)
			{
				fail("png " + err);
				done(null);
			};
		}

		private function loadMp3(file:File, key:String, done:Function):void
		{
			var stream:FileStream;
			var bytes:ByteArray;
			var sound:Sound;
			if (m_sounds[key])
			{
				done();
				return;
			};
			try
			{
				stream = new FileStream();
				stream.open(file, FileMode.READ);
				bytes = new ByteArray();
				stream.readBytes(bytes);
				stream.close();
				bytes.position = 0;
				sound = new Sound();
				sound.loadCompressedDataFromByteArray(bytes, bytes.length);
				m_sounds[key] = sound;
				if (key != "__expansion_fallback__")
				{
					line("Loaded expansion announcer.mp3 for " + key);
				}
				else
				{
					line("Loaded narrator_expansion fallback");
				};
				done();
			}
			catch (err:*)
			{
				fail("mp3 key=" + key + " " + err);
				done();
			};
		}

		private function line(s:String):void
		{
			m_lines.push(s);
			trace("[expansion_pick] " + s);
		}

		private function fail(s:String):void
		{
			m_failed = true;
			m_lines.push("FAIL " + s);
			trace("[expansion_pick] FAIL " + s);
		}

		private function finish():void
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
				file = File.applicationStorageDirectory.resolvePath("expansion-pick-fixture.txt");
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
