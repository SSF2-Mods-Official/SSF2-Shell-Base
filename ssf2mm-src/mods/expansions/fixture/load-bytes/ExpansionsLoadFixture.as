package
{
	import flash.desktop.NativeApplication;
	import flash.display.Loader;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.events.IOErrorEvent;
	import flash.events.ProgressEvent;
	import flash.events.SecurityErrorEvent;
	import flash.events.TimerEvent;
	import flash.events.UncaughtErrorEvent;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.system.ApplicationDomain;
	import flash.system.LoaderContext;
	import flash.utils.ByteArray;
	import flash.utils.Timer;

	public class ExpansionsLoadFixture extends Sprite
	{
		private var m_lines:Array = [];
		private var m_swf:File;
		private var m_control:File;
		private var m_pending:int = 0;
		private var m_expansionsInit:Boolean = false;
		private var m_watch:Timer;

		private var m_parentLoader:Loader;
		private var m_parentDomain:ApplicationDomain;

		public function ExpansionsLoadFixture()
		{
			loaderInfo.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, onUncaught);
			m_swf = File.applicationDirectory.resolvePath("expansions.swf");
			m_control = File.applicationDirectory.resolvePath("control.swf");
			var engine1:File = File.applicationDirectory.resolvePath("engine1.swf");
			var parentFile:File = File.applicationDirectory.resolvePath("parent.swf");
			if (!m_swf.exists)
			{
				m_lines.push("missing expansions.swf");
				finish(true);
				return;
			}
			if (engine1.exists && parentFile.exists)
			{
				loadOne(engine1, "engine1", ApplicationDomain.currentDomain);
			}
			else if (parentFile.exists)
			{
				loadOne(parentFile, "parent", ApplicationDomain.currentDomain);
			}
			else
			{
				loadOne(m_control, "control", ApplicationDomain.currentDomain);
				loadOne(m_swf, "expansions", ApplicationDomain.currentDomain);
			}
			m_watch = new Timer(1000);
			m_watch.addEventListener(TimerEvent.TIMER, onWatch);
			m_watch.start();
		}

		private function onUncaught(e:UncaughtErrorEvent):void
		{
			m_lines.push("uncaught " + e.error);
			e.preventDefault();
		}

		private function loadOne(file:File, id:String, parentDomain:ApplicationDomain):void
		{
			var bytes:ByteArray;
			var stream:FileStream;
			var loader:Loader;
			var parent:ApplicationDomain;
			var ctx:LoaderContext;
			if (!file.exists)
			{
				m_lines.push(id + " missing");
				return;
			}
			stream = new FileStream();
			stream.open(file, FileMode.READ);
			bytes = new ByteArray();
			stream.readBytes(bytes);
			stream.close();
			loader = new Loader();
			parent = parentDomain;
			ctx = new LoaderContext(false, new ApplicationDomain(parent));
			try
			{
				ctx.allowCodeImport = true;
			}
			catch (allowErr:*)
			{
			}
			m_pending++;
			m_lines.push(id + " step=call api=loadBytes n=" + bytes.length);
			loader.contentLoaderInfo.addEventListener(Event.INIT, function (e:Event):void
			{
				m_lines.push(id + " step=init");
				if (id == "expansions")
				{
					m_expansionsInit = true;
				}
			});
			loader.contentLoaderInfo.addEventListener(Event.COMPLETE, function (e:Event):void
			{
				m_lines.push(id + " step=complete");
				if (id == "engine1")
				{
					var parentFile:File = File.applicationDirectory.resolvePath("parent.swf");
					loadOne(parentFile, "parent", loader.contentLoaderInfo.applicationDomain);
				}
				if (id == "parent")
				{
					m_parentDomain = loader.contentLoaderInfo.applicationDomain;
					m_lines.push("parent has EventMenu=" + m_parentDomain.hasDefinition("com.mcleodgaming.ssf2.menus.EventMenu"));
					loadOne(m_swf, "expansions", m_parentDomain);
				}
				doneOne();
			});
			loader.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR, function (e:IOErrorEvent):void
			{
				m_lines.push(id + " step=io " + e.text);
				doneOne();
			});
			loader.contentLoaderInfo.addEventListener(SecurityErrorEvent.SECURITY_ERROR, function (e:SecurityErrorEvent):void
			{
				m_lines.push(id + " step=security " + e.text);
				doneOne();
			});
			loader.contentLoaderInfo.addEventListener(ProgressEvent.PROGRESS, function (e:ProgressEvent):void
			{
				if (id == "expansions")
				{
					m_lines.push("expansions step=progress loaded=" + e.bytesLoaded + " total=" + e.bytesTotal);
				}
			});
			try
			{
				loader.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, function (e:UncaughtErrorEvent):void
				{
					m_lines.push(id + " step=uncaught " + e.error);
				});
			}
			catch (watchErr:*)
			{
			}
			loader.loadBytes(bytes, ctx);
		}

		private function onWatch(e:TimerEvent):void
		{
			m_lines.push("step=wait ticks=" + m_watch.currentCount + " pending=" + m_pending + " expansionsInit=" + m_expansionsInit);
			if (m_watch.currentCount >= 8)
			{
				finish(!m_expansionsInit);
			}
		}

		private function doneOne():void
		{
			m_pending--;
			if (m_pending <= 0)
			{
				finish(!m_expansionsInit);
			}
		}

		private function finish(failed:Boolean):void
		{
			if (m_watch)
			{
				m_watch.stop();
			}
			m_lines.push(failed ? "FAIL" : "OK");
			var out:File = File.applicationStorageDirectory.resolvePath("expansions-load-fixture.txt");
			var stream:FileStream = new FileStream();
			stream.open(out, FileMode.WRITE);
			stream.writeUTFBytes(m_lines.join("\n"));
			stream.close();
			NativeApplication.nativeApplication.exit(failed ? 1 : 0);
		}
	}
}
