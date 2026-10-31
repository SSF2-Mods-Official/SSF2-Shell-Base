package
{
	import ssf2mm.shared.EngineRefs;

	/**
	 * A 0.9b timeline stores the camera on the document.
	 * Beta reads width, height, and a backgrounds list.
	 */
	public class V09bStage
	{
		/** The class GameController.actuallyStartMatch stores as the stage script. */
		public static function script():Class
		{
			return V09bStageScript;
		}

		public static function prop(name:String, mc:Object):*
		{
			if (!mc)
			{
				return null;
			};
			if (name == "camera")
			{
				return camera(mc.cameraParameters);
			};
			if (name == "musicLoop")
			{
				return mc.loopLoc;
			};
			if (name == "stage")
			{
				return script();
			};
			return null;
		}

		/**
		 * The song embedded on a 0.9b stage. A class is stored on the clip as
		 * v09b_stage_music so SoundQueue can construct it by that name.
		 * A string is the class name already in the file.
		 */
		public static function musicName(mc:Object):Object
		{
			var raw:*;
			var loop:Number;
			var song:Class;
			if (!mc || !("stageMusic" in mc) || !mc.stageMusic)
			{
				return null;
			};
			raw = mc.stageMusic;
			loop = ("loopLoc" in mc && mc.loopLoc != null) ? Number(mc.loopLoc) : 0;
			if (raw is String)
			{
				return {name: String(raw), loop: loop};
			};
			song = raw is Class ? raw as Class : raw.constructor as Class;
			if (!song)
			{
				return null;
			};
			mc.v09b_stage_music = song;
			return {name: "v09b_stage_music", loop: loop};
		}

		/** The current match's embedded song, or null when that stage has none. */
		public static function currentMusic():Object
		{
			var gc:*;
			var rm:*;
			var id:String;
			var res:*;
			var song:Object;
			gc = EngineRefs.GameController;
			rm = EngineRefs.ResourceManager;
			if (!gc || !gc.currentGame || !gc.currentGame.LevelData || !rm)
			{
				return null;
			};
			id = String(gc.currentGame.LevelData.stage || "");
			if (!id)
			{
				return null;
			};
			res = rm.getResourceByID(id);
			if (!res || !res.MC)
			{
				return null;
			};
			song = musicName(res.MC);
			if (!song)
			{
				return null;
			};
			EngineRefs.gameLog("[v09b] stage music id=" + id + " name=" + song.name + " loop=" + song.loop);
			return song;
		}

		public static function camera(raw:Object):Object
		{
			var key:String;
			var out:Object;
			if (!raw)
			{
				return null;
			};
			out = {};
			for (key in raw)
			{
				out[key] = raw[key];
			};
			if (raw.width_override !== undefined)
			{
				out.width = raw.width_override;
			};
			if (raw.height_override !== undefined)
			{
				out.height = raw.height_override;
			};
			if (raw.bg is String)
			{
				out.backgrounds = [{"linkage_id": String(raw.bg)}];
			};
			return out;
		}
	}
}
