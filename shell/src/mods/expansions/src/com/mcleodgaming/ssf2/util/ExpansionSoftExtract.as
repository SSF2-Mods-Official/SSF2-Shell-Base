package com.mcleodgaming.ssf2.util
{
	import flash.desktop.NativeApplication;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import ssf2mm.shared.EngineRefs;
	import ssf2mm.shared.JsonFile;

	/**
	 * Quiet post-install job from expansions/state/extract.json:
	 * bake only listed character CSS stamps and stagepreview.png, then exit.
	 */
	public class ExpansionSoftExtract
	{
		private static var s_loaded:Boolean;
		private static var s_active:Boolean;
		private static var s_characters:Object;
		private static var s_charCount:int;
		private static var s_stages:Array;
		private static var s_charsDone:Boolean;
		private static var s_stagesDone:Boolean;
		private static var s_exited:Boolean;

		public static function get active():Boolean
		{
			ensureLoaded();
			return s_active;
		}

		public static function get stageIds():Array
		{
			ensureLoaded();
			return s_stages ? s_stages.concat() : [];
		}

		public static function load():void
		{
			ensureLoaded();
		}

		public static function wantsCharacter(id:String):Boolean
		{
			ensureLoaded();
			if (!s_active)
			{
				return true;
			};
			if (!id || !s_characters)
			{
				return false;
			};
			return Boolean(s_characters[id]) || Boolean(s_characters[id.toLowerCase()]);
		}

		public static function hasCharacterFilter():Boolean
		{
			ensureLoaded();
			return s_active;
		}

		public static function noteCharsDone():void
		{
			ensureLoaded();
			if (!s_active)
			{
				return;
			};
			s_charsDone = true;
			softLog("chars done");
			tryFinish();
		}

		public static function noteStagesDone():void
		{
			ensureLoaded();
			if (!s_active)
			{
				return;
			};
			s_stagesDone = true;
			softLog("stages done");
			tryFinish();
		}

		private static function ensureLoaded():void
		{
			var file:File;
			var data:Object;
			var list:Array;
			var i:int;
			var id:String;
			if (s_loaded)
			{
				return;
			};
			s_loaded = true;
			s_active = false;
			s_characters = {};
			s_charCount = 0;
			s_stages = [];
			s_charsDone = false;
			s_stagesDone = false;
			s_exited = false;
			try
			{
				file = File.applicationDirectory.resolvePath("expansions/state/extract.json");
				if (!file.exists)
				{
					return;
				};
				data = JsonFile.read(file);
				if (!data)
				{
					return;
				};
				list = data.characters as Array;
				if (list)
				{
					i = 0;
					while (i < list.length)
					{
						id = String(list[i] || "");
						i++;
						if (id && !s_characters[id])
						{
							s_characters[id] = true;
							s_characters[id.toLowerCase()] = true;
							s_charCount++;
						};
					};
				};
				list = data.stages as Array;
				if (list)
				{
					i = 0;
					while (i < list.length)
					{
						id = String(list[i] || "");
						i++;
						if (id)
						{
							s_stages.push(id);
						};
					};
				};
				s_active = true;
				if (s_charCount < 1)
				{
					s_charsDone = true;
				};
				if (!s_stages || s_stages.length < 1)
				{
					s_stagesDone = true;
				};
				softLog("load chars=" + s_charCount + " stages=" + s_stages.length);
				if (s_charsDone && s_stagesDone)
				{
					tryFinish();
				};
			}
			catch (err:*)
			{
				softLog("load err " + err);
				s_active = false;
			};
		}

		private static function tryFinish():void
		{
			var out:File;
			var stream:FileStream;
			var app:*;
			if (!s_active || s_exited || !s_charsDone || !s_stagesDone)
			{
				return;
			};
			s_exited = true;
			try
			{
				out = File.applicationDirectory.resolvePath("expansions/state/extract.done");
				out = new File(out.nativePath);
				stream = new FileStream();
				stream.open(out, FileMode.WRITE);
				stream.writeUTFBytes("ok\n");
				stream.close();
			}
			catch (writeErr:*)
			{
				softLog("done write err " + writeErr);
			};
			softLog("exit chars=1 stages=1");
			try
			{
				app = NativeApplication.nativeApplication;
				if (app)
				{
					app.exit();
				};
			}
			catch (exitErr:*)
			{
				softLog("exit err " + exitErr);
			};
		}

		private static function softLog(msg:String):void
		{
			var line:String;
			line = "[soft_extract] " + msg;
			try
			{
				EngineRefs.gameLog(line);
			}
			catch (e0:*)
			{
				trace(line);
			};
		}
	}
}
