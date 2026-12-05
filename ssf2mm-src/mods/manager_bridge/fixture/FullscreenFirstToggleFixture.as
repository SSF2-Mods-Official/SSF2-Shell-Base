package
{
	import flash.desktop.NativeApplication;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;

	/**
	 * AIR fixture: first cold maximize must enter; leave grace must leave-keep.
	 * Result: %APPDATA%\FullscreenFirstToggleFixture\Local Store\fullscreen-first-toggle-fixture.txt
	 */
	public class FullscreenFirstToggleFixture extends Sprite
	{
		private var m_lines:Array = [];
		private var m_failed:Boolean = false;

		public function FullscreenFirstToggleFixture()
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
			line("fullscreen_first_toggle_fixture");

			if (!FullscreenFirstToggleRules.firstColdMaximizeEnters())
			{
				fail("first cold maximize must enter");
			};
			if (!FullscreenFirstToggleRules.enterUsesSyncGesture())
			{
				fail("enter must use sync user gesture");
			};
			line("first_enter ok");

			if (FullscreenFirstToggleRules.maximizeAction(true, false, false, 99999, 0) != "ignore")
			{
				fail("already fullscreen must ignore");
			};
			if (FullscreenFirstToggleRules.maximizeAction(false, true, false, 99999, 0) != "ignore")
			{
				fail("arming must ignore");
			};
			if (FullscreenFirstToggleRules.maximizeAction(false, false, true, 0, 0) != "leave-keep")
			{
				fail("wasFullscreen must leave-keep");
			};
			if (FullscreenFirstToggleRules.maximizeAction(false, false, false, 100, 0) != "leave-keep")
			{
				fail("leave grace must leave-keep");
			};
			if (FullscreenFirstToggleRules.maximizeAction(false, false, false, 99999, 500) != "leave-keep")
			{
				fail("suppress enter must leave-keep");
			};
			if (FullscreenFirstToggleRules.maximizeAction(false, false, false, 99999, 0) != "enter")
			{
				fail("cold maximize must enter");
			};
			line("maximize_actions ok");

			if (!FullscreenFirstToggleRules.leaveRestoresDefaultSize())
			{
				fail("leave must restore default windowed size");
			};
			var sz:Object = FullscreenFirstToggleRules.defaultWindowContentSize(0, 0);
			if (!sz || int(sz.w) != 850 || int(sz.h) != 480)
			{
				fail("default content must be 850x480");
			};
			sz = FullscreenFirstToggleRules.defaultWindowContentSize(640, 360);
			if (!sz || int(sz.w) != 850 || int(sz.h) != 480)
			{
				fail("stage 640x360 must not become the window");
			};
			sz = FullscreenFirstToggleRules.defaultWindowContentSize(853, 480);
			if (!sz || int(sz.w) != 853 || int(sz.h) != 480)
			{
				fail("Main.Width/Height must win when set");
			};
			var outer:Object = FullscreenFirstToggleRules.windowSizeForContent(850, 480, 16, 39);
			if (!outer || int(outer.w) != 866 || int(outer.h) != 519)
			{
				fail("outer size must add chrome");
			};
			line("leave_default_size ok");
			line("fullscreen first=1 sync=1 leave-keep=1 default-size=1");
		}

		private function line(s:String):void
		{
			m_lines.push(s);
			trace("[fullscreen_first] " + s);
		}

		private function fail(s:String):void
		{
			m_failed = true;
			m_lines.push("FAIL " + s);
			trace("[fullscreen_first] FAIL " + s);
		}

		private function finish():void
		{
			var file:File;
			var stream:FileStream;
			m_lines.push(m_failed ? "FAIL" : "OK");
			try
			{
				file = File.applicationStorageDirectory.resolvePath("fullscreen-first-toggle-fixture.txt");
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
