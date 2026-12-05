package ssf2mm.shared
{
	import flash.filesystem.File;

	/**
	 * Packs under expansions/stage_backgrounds. Each folder is one stage-select slot
	 * that can play a custom background (png/gif/mp4) when the icon is used.
	 */
	public class StageBackgroundCatalog
	{
		public static const REL:String = "expansions/stage_backgrounds";
		public static const FLAG:String = "stage_background.path";
		private static var s_map:Object;

		public static function dir():File
		{
			var at:File = File.applicationDirectory.resolvePath(REL);
			return (new File(at.nativePath));
		}

		public static function invalidate():void
		{
			s_map = null;
		}

		public static function reload():Object
		{
			var root:File;
			var list:Array;
			var i:int;
			var folder:File;
			var info:Object;
			var id:String;
			var preview:File;
			var asset:File;
			s_map = {};
			root = dir();
			if (!root.exists)
			{
				return (s_map);
			};
			list = root.getDirectoryListing();
			i = 0;
			while (list && i < list.length)
			{
				folder = list[i] as File;
				i++;
				if (!folder || !folder.isDirectory)
				{
					continue;
				};
				info = JsonFile.read(folder.resolvePath("info.json"));
				if (!info || info.enabled == false)
				{
					continue;
				};
				id = String(info.id || folder.name);
				preview = folder.resolvePath("preview.png");
				if (!preview.exists)
				{
					preview = folder.resolvePath("stagepreview.png");
				};
				asset = folder.resolvePath(String(info.asset || "background.png"));
				if (!asset.exists)
				{
					asset = folder.resolvePath("background.gif");
				};
				if (!asset.exists)
				{
					asset = folder.resolvePath("background.mp4");
				};
				s_map[id] = {
					"defaultStage": String(info.defaultStage || info.sourceStage || ""),
					"name": String(info.name || id),
					"preview": preview.exists ? preview.nativePath : "",
					"asset": asset.exists ? asset.nativePath : "",
					"folder": folder.nativePath
				};
			};
			return (s_map);
		}

		public static function map():Object
		{
			if (s_map == null)
			{
				reload();
			};
			return (s_map);
		}

		public static function row(id:String):Object
		{
			if (!id)
			{
				return (null);
			};
			return (map()[id]);
		}

		public static function resolve(id:String):Object
		{
			return StageBackgroundPick.resolve(id, map());
		}
	}
}
