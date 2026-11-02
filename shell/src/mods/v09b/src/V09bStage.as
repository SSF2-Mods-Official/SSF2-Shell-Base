package
{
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
			var patched:*;
			var host:*;
			try
			{
				host = EngineRefs.ModHost;
				if (host != null && host.hasPatch != null && Boolean(host.hasPatch("v09b.stageScript")))
				{
					// Pass [] — null args confused some door callers; accept any non-null Class.
					patched = host.door("v09b.stageScript", [], null);
					if (patched != null)
					{
						EngineRefs.gameLog("[v09b] stage script via=patch");
						return patched;
					};
					EngineRefs.gameLog("[v09b] stage script door=null");
				}
				else
				{
					EngineRefs.gameLog("[v09b] stage script via=fallback (no patch)");
				};
			}
			catch (patchErr:*)
			{
				EngineRefs.gameLog("[v09b] stage script err=" + patchErr);
			};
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
				return loggedCamera(mc);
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
			settle(mc);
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

		/**
		 * cameraParameters is assigned in the frame script, after Security.allowDomain.
		 * That call throws Error #3207 in AIR, so the assignment never runs.
		 * Returns true when the record was read from the file.
		 */
		public static function settle(mc:Object):Boolean
		{
			if (!mc || !(mc is MovieClip))
			{
				return false;
			};
			if (("cameraParameters" in mc) && mc.cameraParameters)
			{
				return false;
			};
			return V09bFrame.read(mc);
		}

		/** Runs the frame script. The picture itself is drawn by Vcam from the camera record. */
		public static function dress(resource:*, clip:MovieClip):void
		{
			if (!resource || !resource.MC)
			{
				return;
			};
			settle(resource.MC);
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
			var layers:Array;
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
			layers = backgroundLayers(raw);
			if (layers.length > 0)
			{
				out.backgrounds = layers;
			};
			return out;
		}

		private static function loggedCamera(mc:Object):Object
		{
			var ran:Boolean;
			var cam:Object;
			var n:int;
			var id:String;
			ran = settle(mc);
			cam = camera(mc.cameraParameters);
			try
			{
				if (mc.v09b_camera_logged)
				{
					return cam;
				};
				mc.v09b_camera_logged = true;
			}
			catch (flagErr:*)
			{
			};
			n = (cam && cam.backgrounds is Array) ? cam.backgrounds.length : 0;
			id = "";
			try
			{
				if (mc.v09b_frame_settled)
				{
					ran = true;
				};
			}
			catch (settledErr:*)
			{
			};
			try
			{
				if (("getID" in mc) && (mc.getID is Function))
				{
					id = String((mc.getID as Function)());
				};
			}
			catch (idErr:*)
			{
			};
			EngineRefs.gameLog("[v09b] stage camera id=" + id + " layers=" + n + " settled=" + (ran ? "1" : "0"));
			return cam;
		}

		/** bg, bg2 through bg5, and fg. Pan keys are xPanMultiplier_bg and the same for each name. */
		private static function backgroundLayers(raw:Object):Array
		{
			var keys:Array;
			var out:Array;
			var i:int;
			var entry:Object;
			keys = ["bg", "bg2", "bg3", "bg4", "bg5", "fg"];
			out = [];
			i = 0;
			while (i < keys.length)
			{
				entry = backgroundLayer(raw, String(keys[i]));
				if (entry)
				{
					out.push(entry);
				};
				i++;
			};
			return out;
		}

		private static function backgroundLayer(raw:Object, key:String):Object
		{
			var id:*;
			var entry:Object;
			var fields:Array;
			var i:int;
			var field:String;
			var suffixed:String;
			id = raw[key];
			if (!(id is String) || String(id).length == 0)
			{
				return null;
			};
			entry = {"linkage_id": String(id)};
			if (key == "fg")
			{
				entry.foreground = true;
			};
			fields = ["autoPanMultiplier", "xPanMultiplier", "yPanMultiplier", "horizontalPanLock", "verticalPanLock", "horizontalScroll", "verticalScroll", "x_start", "y_start", "width_override", "height_override", "mode"];
			i = 0;
			while (i < fields.length)
			{
				field = String(fields[i]);
				suffixed = field + "_" + key;
				if (raw[suffixed] !== undefined)
				{
					entry[field] = raw[suffixed];
				};
				i++;
			};
			return entry;
		}
	}
}
