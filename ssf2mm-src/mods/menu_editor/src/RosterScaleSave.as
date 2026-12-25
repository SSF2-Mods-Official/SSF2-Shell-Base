package
{
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;

	/**
	 * menu_editor-side reader for expansions/state roster-scale files.
	 * Does not import the expansions mod (separate SWF).
	 */
	public class RosterScaleSave
	{
		public static const INDEX_REL:String = "expansions/state/roster-index.json";
		public static const KILL_REL:String = "expansions/state/roster-scale.off";
		public static const PAGES_REL:String = "expansions/state/roster-scale-pages.json";

		private static var s_loaded:Boolean;
		private static var s_enabled:Boolean;
		private static var s_ids:Array;
		private static var s_idMap:Object;
		private static var s_nameMap:Object;
		private static var s_echoMap:Object;
		private static var s_pages:Array;

		public static function reset():void
		{
			s_loaded = false;
			s_enabled = false;
			s_ids = null;
			s_idMap = null;
			s_nameMap = null;
			s_echoMap = null;
			s_pages = null;
		}

		public static function enabled():Boolean
		{
			ensure();
			return s_enabled;
		}

		public static function orderedIds():Array
		{
			ensure();
			return s_ids ? s_ids : [];
		}

		public static function hasId(id:String):Boolean
		{
			ensure();
			return Boolean(id && s_idMap && s_idMap[id]);
		}

		public static function isEchoId(id:String):Boolean
		{
			ensure();
			return Boolean(id && s_echoMap && s_echoMap[id]);
		}

		public static function displayName(id:String):String
		{
			ensure();
			if (id && s_nameMap && s_nameMap[id])
			{
				return String(s_nameMap[id]);
			};
			return id ? id : "";
		}

		public static function fixturePages():Array
		{
			ensure();
			return s_pages;
		}

		private static function ensure():void
		{
			var kill:File;
			var file:File;
			var stream:FileStream;
			var raw:String;
			var data:Object;
			var entries:Array;
			var i:int;
			var e:Object;
			var id:String;
			if (s_loaded)
			{
				return;
			};
			s_loaded = true;
			s_enabled = false;
			s_ids = [];
			s_idMap = {};
			s_nameMap = {};
			s_echoMap = {};
			s_pages = null;
			try
			{
				kill = File.applicationDirectory.resolvePath(KILL_REL);
				if (kill && kill.exists)
				{
					return;
				};
			}
			catch (killErr:*)
			{
			};
			try
			{
				file = File.applicationDirectory.resolvePath(INDEX_REL);
				if (file && file.exists)
				{
					stream = new FileStream();
					stream.open(file, FileMode.READ);
					raw = stream.readUTFBytes(stream.bytesAvailable);
					stream.close();
					data = JSON.parse(raw);
					entries = null;
					if (data && (data.Entries is Array))
					{
						entries = data.Entries as Array;
					}
					else if (data && (data.entries is Array))
					{
						entries = data.entries as Array;
					}
					if (entries)
					{
						i = 0;
						while (i < entries.length)
						{
							e = entries[i];
							if (e)
							{
								id = String(e.Id || e.id || "");
								if (e.IsEcho === true || e.isEcho === true)
								{
									if (id)
									{
										s_echoMap[id] = true;
									};
									i++;
									continue;
								};
								if (id)
								{
									s_ids.push(id);
									s_idMap[id] = true;
									if (e.DisplayName || e.displayName)
									{
										s_nameMap[id] = String(e.DisplayName || e.displayName);
									};
								};
							};
							i++;
						};
						s_enabled = s_ids.length > 0;
					};
				};
			}
			catch (idxErr:*)
			{
			};
			try
			{
				file = File.applicationDirectory.resolvePath(PAGES_REL);
				if (file && file.exists)
				{
					stream = new FileStream();
					stream.open(file, FileMode.READ);
					raw = stream.readUTFBytes(stream.bytesAvailable);
					stream.close();
					data = JSON.parse(raw);
					if (data && (data.pages is Array))
					{
						s_pages = data.pages as Array;
					}
					else if (data is Array)
					{
						s_pages = data as Array;
					};
				};
			}
			catch (pagesErr:*)
			{
			};
		}
	}
}
