package
{
	import flash.display.DisplayObject;
	import flash.display.MovieClip;
	import flash.media.Sound;
	import flash.system.ApplicationDomain;

	import ssf2mm.shared.EngineRefs;

	/**
	 * A 0.9b timeline stores the camera on the document.
	 * Beta reads width, height, and a backgrounds list.
	 */
	public class V09bStage
	{
		private static var s_musicLogged:Object = {};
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
			if (!mc)
			{
				return null;
			};
			loop = ("loopLoc" in mc && mc.loopLoc != null) ? Number(mc.loopLoc) : 0;
			if (mc.v09b_stage_music is Class)
			{
				return {name: "v09b_stage_music", loop: loop};
			};
			if (!("stageMusic" in mc) || !mc.stageMusic)
			{
				return null;
			};
			raw = mc.stageMusic;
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

		/**
		 * Stores the embedded song on the document. A string or class on
		 * stageMusic wins. Otherwise the Sound class whose name contains bgm.
		 */
		public static function captureSong(mc:Object):void
		{
			var domain:ApplicationDomain;
			var names:Vector.<String>;
			var i:int;
			var qn:String;
			var cls:Class;
			var picked:Class;
			var pickedName:String;
			if (!mc || mc.v09b_stage_music is Class)
			{
				return;
			};
			if (("stageMusic" in mc) && mc.stageMusic)
			{
				musicName(mc);
				return;
			};
			if (!mc.loaderInfo)
			{
				return;
			};
			domain = mc.loaderInfo.applicationDomain;
			if (!domain)
			{
				return;
			};
			try
			{
				names = domain.getQualifiedDefinitionNames();
			}
			catch (listErr:*)
			{
				return;
			};
			i = 0;
			while (i < names.length)
			{
				qn = String(names[i]);
				if (qn.toLowerCase().indexOf("bgm") >= 0)
				{
					try
					{
						cls = domain.getDefinition(qn) as Class;
					}
					catch (defErr:*)
					{
						cls = null;
					};
					if (cls && Sound.prototype.isPrototypeOf(cls.prototype))
					{
						if (!picked || qn.toLowerCase().indexOf("fla") < 0)
						{
							picked = cls;
							pickedName = qn;
						};
					};
				};
				i++;
			};
			if (picked)
			{
				mc.v09b_stage_music = picked;
				EngineRefs.gameLog("[v09b] stage music class=" + pickedName);
			};
		}

		/** bg, then bg2 through bg5, when each value is a class-name string. */
		public static function artLinkages(cam:Object):Array
		{
			var keys:Array;
			var out:Array;
			var i:int;
			var key:String;
			keys = ["bg", "bg2", "bg3", "bg4", "bg5"];
			out = [];
			if (!cam)
			{
				return out;
			};
			i = 0;
			while (i < keys.length)
			{
				key = keys[i];
				if (cam[key] is String && String(cam[key]).length > 0)
				{
					out.push(String(cam[key]));
				};
				i++;
			};
			return out;
		}

		/** Puts the camera art on the stage clip. The first child is named background. */
		public static function dress(resource:*, clip:MovieClip):void
		{
			var mc:*;
			var names:Array;
			var i:int;
			var art:DisplayObject;
			var first:DisplayObject;
			var placed:int;
			if (!resource || !clip || !resource.MC || clip.getChildByName("background"))
			{
				return;
			};
			mc = resource.MC;
			if (!("cameraParameters" in mc) || !mc.cameraParameters)
			{
				return;
			};
			names = artLinkages(mc.cameraParameters);
			i = 0;
			placed = 0;
			while (i < names.length)
			{
				art = artFrom(mc, String(names[i]));
				if (art)
				{
					if (!first)
					{
						first = art;
					};
					clip.addChildAt(art, 0);
					placed++;
				};
				i++;
			};
			if (first && !clip.getChildByName("background"))
			{
				first.name = "background";
			};
			if (names.length > 0)
			{
				EngineRefs.gameLog("[v09b] stage art id=" + resource.ID + " n=" + placed);
			};
		}

		private static function artFrom(mc:Object, linkage:String):DisplayObject
		{
			var domain:ApplicationDomain;
			var cls:Class;
			var obj:*;
			var wrap:MovieClip;
			if (!mc || !mc.loaderInfo || !linkage)
			{
				return null;
			};
			domain = mc.loaderInfo.applicationDomain;
			if (!domain || !domain.hasDefinition(linkage))
			{
				return null;
			};
			try
			{
				cls = domain.getDefinition(linkage) as Class;
			}
			catch (defErr:*)
			{
				return null;
			};
			if (!cls)
			{
				return null;
			};
			obj = new cls();
			if (obj is MovieClip)
			{
				return obj as MovieClip;
			};
			if (obj is DisplayObject)
			{
				wrap = new MovieClip();
				wrap.addChild(obj as DisplayObject);
				return wrap;
			};
			return null;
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
			captureSong(res.MC);
			song = musicName(res.MC);
			if (!song)
			{
				if (("cameraParameters" in res.MC) && !s_musicLogged[id])
				{
					s_musicLogged[id] = true;
					EngineRefs.gameLog("[v09b] stage music id=" + id + " missing");
				};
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
