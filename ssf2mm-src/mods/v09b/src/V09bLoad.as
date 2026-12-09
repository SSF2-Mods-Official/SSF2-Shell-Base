package
{
	import flash.display.MovieClip;
	import flash.system.ApplicationDomain;

	import ssf2mm.shared.EngineRefs;

	/**
	 * Turns a loaded 0.9b SWF into the records and stage props the beta loader already reads.
	 */
	public class V09bLoad
	{
		/**
		 * Match reload fires RESOURCE_LOADED without v09b.characters. Re-run
		 * initAPI + SSF2Event ensure on the fresh MC so stub m_api is live.
		 */
		public static function rebind(resource:*):*
		{
			var mc:*;
			var id:String;
			if (!resource)
			{
				return null;
			};
			id = String(resource.ID || "");
			mc = resource.MC;
			if (!mc || !("getChar1" in mc) || !("initAPI" in mc))
			{
				return null;
			};
			wireApi(mc, id);
			EngineRefs.gameLog("[v09b] rebind id=" + id);
			return null;
		}

		private static function wireApi(mc:*, id:String):void
		{
			var initFn:Function;
			try
			{
				if (mc.loaderInfo && mc.loaderInfo.applicationDomain)
				{
					V09bSsf2EventInject.ensureInDomain(mc.loaderInfo.applicationDomain as ApplicationDomain, id, function():void
					{
						if ("initAPI" in mc)
						{
							try
							{
								(mc["initAPI"] as Function)(V09bApiHost.instance());
							}
							catch (_:*)
							{
							};
						};
					});
				}
				else
				{
					V09bSsf2EventInject.ensureInDomain(null, id);
				};
			}
			catch (ssf2Err:*)
			{
				EngineRefs.gameLog("[v09b] SSF2Event char id=" + id + " err=" + ssf2Err);
			};
			if ("initAPI" in mc)
			{
				initFn = mc["initAPI"] as Function;
				// Instance host: character stubs call m_api.addEventListener with 4
				// args. A Class from this SWF does not bind those statics (Error #1063
				// before the body). FMC's Adapt update does the same null-split on the host.
				initFn(V09bApiHost.instance());
			};
		}

		public static function characters(resource:*):Array
		{
			var mc:*;
			var n:int;
			var row:Object;
			var list:Array;
			var readFn:Function;
			var id:String;
			if (!resource)
			{
				return null;
			};
			id = String(resource.ID || "");
			mc = resource.MC;
			if (!mc || !("getChar1" in mc))
			{
				EngineRefs.gameLog("[v09b] characters miss id=" + id + " mc=" + (mc ? "1" : "0") + " getChar1=0");
				return null;
			};
			wireApi(mc, id);
			list = [];
			n = 1;
			while (("getChar" + n) in mc)
			{
				readFn = mc["getChar" + n] as Function;
				row = readFn(null) as Object;
				if (!row)
				{
					break;
				};
				// Folder id remaps only getChar1 (base form). getChar2+ keep the SWF
				// statsName so Hyper/Super forms do not overwrite the base id.
				list.push(V09bStats.transform(row, V09bActor, n == 1 ? id : null));
				n++;
			};
			EngineRefs.gameLog("[v09b] characters id=" + id + " n=" + list.length);
			return list;
		}

		public static function prepareStage(resource:*):void
		{
			var mc:*;
			if (!resource)
			{
				return;
			};
			mc = resource.MC;
			if (!mc || ("getProp" in mc))
			{
				return;
			};
			if (!("cameraParameters" in mc) && !("stageMusic" in mc))
			{
				return;
			};
			mc["getProp"] = function(name:String):*
			{
				return V09bStage.prop(name, mc);
			};
			V09bStage.captureSong(mc);
			EngineRefs.gameLog("[v09b] stage props id=" + resource.ID);
		}

		public static function stageLinkage(resource:*):String
		{
			var mc:*;
			var id:String;
			if (!resource)
			{
				return null;
			};
			mc = resource.MC;
			if (!mc || !("getID" in mc))
			{
				return null;
			};
			id = String((mc["getID"] as Function)());
			if (!id)
			{
				return null;
			};
			return "stage_" + id;
		}

		/** linkage -> resolved "*_hud" class name in that character's SWF, "" when it has none. */
		private static var s_hudNames:Object = {};

		/**
		 * Engine triggerFSCutscene asks for LinkageID + "_hud". 0.9b ports often keep the
		 * base character's name (Spider-Man ships "falcon_hud"). Find the SWF's own *_hud clip.
		 */
		public static function fsHud(linkage:String):MovieClip
		{
			var name:String;
			var resource:*;
			var domain:ApplicationDomain;
			var names:*;
			var i:int;
			var n:String;
			if (!linkage)
			{
				return null;
			};
			name = s_hudNames[linkage];
			if (name == null)
			{
				name = "";
				try
				{
					resource = EngineRefs.ResourceManager.getResourceByID(linkage);
					domain = (resource && resource.MC && resource.MC.loaderInfo) ? resource.MC.loaderInfo.applicationDomain as ApplicationDomain : null;
					if (domain)
					{
						names = domain["getQualifiedDefinitionNames"]();
						for (i = 0; i < names.length; i++)
						{
							n = String(names[i]);
							if (n.length > 4 && n.lastIndexOf("_hud") == n.length - 4)
							{
								name = n;
								break;
							};
						};
					};
				}
				catch (err:*)
				{
					name = "";
				};
				s_hudNames[linkage] = name;
				EngineRefs.gameLog("[v09b] fsHud id=" + linkage + " alias=" + (name.length > 0 ? name : "none"));
			};
			if (name.length < 1)
			{
				return null;
			};
			return clipInDomain(EngineRefs.ResourceManager.getResourceByID(linkage), name);
		}

		public static function clipInDomain(resource:*, linkage:String):MovieClip
		{
			var domain:ApplicationDomain;
			var cls:Class;
			if (!resource || !resource.MC || !resource.MC.loaderInfo || !linkage)
			{
				return null;
			};
			domain = resource.MC.loaderInfo.applicationDomain;
			if (!domain || !domain.hasDefinition(linkage))
			{
				return null;
			};
			cls = domain.getDefinition(linkage) as Class;
			return cls ? new cls() as MovieClip : null;
		}
	}
}
