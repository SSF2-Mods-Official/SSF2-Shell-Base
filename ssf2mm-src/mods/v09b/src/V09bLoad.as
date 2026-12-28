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
		private static var s_formMaps:Object = {};
		private static var s_origNames:Object = {};

		/**
		 * Returns the original unmapped 0.9b statsName (e.g. "vegitovgtkk") for a
		 * remapped Beta statsName (e.g. "Vegito__vegitovgtkk"), or "" if none was recorded.
		 */
		public static function origStatsName(mappedName:String):String
		{
			if (!mappedName)
			{
				return "";
			};
			return s_origNames[mappedName] ? String(s_origNames[mappedName]) : "";
		}

		/**
		 * Transforms a 5-arg 0.9b Stats.writeStats(name, cData, aData, pData, iData)
		 * record so dynamic form swaps (e.g. Goku BD3 Kaioken/SSJ) get v9b=true,
		 * classAPI=V09bActor, and scrubbed attack/item/projectile stats.
		 */
		public static function transformRecord(raw:Object):Object
		{
			if (!raw || !raw.cData)
			{
				return raw;
			};
			return V09bStats.transform(raw, V09bActor);
		}

		/**
		 * Resolves an unmapped 0.9b secondary form name (e.g. "seriousgojo") to its
		 * remapped Beta statsName (e.g. "gojo__seriousgojo") using the table recorded
		 * by remapForms().
		 */
		public static function resolveFormName(currentStatsName:String, targetStatsName:String):String
		{
			var baseId:String;
			var sep:int;
			var map:Object;
			var k:String;
			if (!targetStatsName)
			{
				return targetStatsName;
			};
			if (currentStatsName)
			{
				sep = currentStatsName.indexOf("__");
				baseId = sep > 0 ? currentStatsName.substring(0, sep) : currentStatsName;
				map = s_formMaps[baseId];
				if (map && map[targetStatsName])
				{
					return String(map[targetStatsName]);
				};
				for (k in s_formMaps)
				{
					map = s_formMaps[k];
					if (map && map[currentStatsName] && map[targetStatsName])
					{
						return String(map[targetStatsName]);
					};
				};
			};
			return targetStatsName;
		}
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
				try
				{
					initFn(V09bApiHost.instance());
				}
				catch (initErr:*)
				{
					EngineRefs.gameLog("[v09b] initAPI fallback id=" + id + " err=" + initErr);
				};
			};
			try
			{
				if (mc.loaderInfo && mc.loaderInfo.applicationDomain)
				{
					var ad:ApplicationDomain = mc.loaderInfo.applicationDomain as ApplicationDomain;
					if (ad && ad.hasDefinition("SSF2API"))
					{
						var bareApi:* = ad.getDefinition("SSF2API");
						if (bareApi && ("setEngineApi" in bareApi))
						{
							bareApi["setEngineApi"](EngineRefs.ssf2("api.SSF2API"));
						};
						if (bareApi && ("init" in bareApi))
						{
							bareApi["init"](V09bApiHost.instance());
						};
					};
					if (ad && ad.hasDefinition("com.mcleodgaming.ssf2api.core.SSF2API"))
					{
						var pkgApi:* = ad.getDefinition("com.mcleodgaming.ssf2api.core.SSF2API");
						if (pkgApi && ("init" in pkgApi))
						{
							pkgApi["init"](V09bApiHost.instance());
						};
					};
				};
			}
			catch (_pkgErr:*)
			{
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
			var rawRows:Array = [];
			n = 1;
			while (("getChar" + n) in mc)
			{
				readFn = mc["getChar" + n] as Function;
				row = readFn(null) as Object;
				if (!row)
				{
					break;
				};
				rawRows.push(row);
				n++;
			};
			list = remapForms(rawRows, id);
			EngineRefs.gameLog("[v09b] characters id=" + id + " n=" + list.length);
			return list;
		}

		/**
		 * Remaps base and secondary form statsName / normalStats_id / specialStats_id / deathSwitch_id
		 * so 0.9b multi-form characters (e.g. All Star Sonic's "sonic" + "supersonic") do not collide
		 * with vanilla Beta fighters or freeze on endFinalForm().
		 */
		public static function remapForms(rawRows:Array, id:String):Array
		{
			var list:Array = [];
			var secondaryNames:Object = {};
			var formMap:Object = {};
			var k:int;
			var row:Object;
			var cData:Object;
			var baseOrig:String;
			var baseNormal:String;
			var origForm:String;
			var mappedName:String;
			if (!rawRows || rawRows.length == 0)
			{
				return list;
			};
			for (k = 1; k < rawRows.length; k++)
			{
				row = rawRows[k];
				cData = row ? row.cData : null;
				if (cData && cData.statsName)
				{
					secondaryNames[String(cData.statsName)] = true;
				};
			};
			if (id && rawRows[0] && rawRows[0].cData)
			{
				baseOrig = String(rawRows[0].cData.statsName || "");
				if (baseOrig)
				{
					formMap[baseOrig] = id;
				};
				baseNormal = String(rawRows[0].cData.normalStats_id || "");
				if (baseNormal && !secondaryNames[baseNormal])
				{
					formMap[baseNormal] = id;
				};
			};
			for (k = 1; k < rawRows.length; k++)
			{
				row = rawRows[k];
				cData = row ? row.cData : null;
				origForm = cData && cData.statsName ? String(cData.statsName) : "";
				if (origForm && id)
				{
					if (origForm.indexOf(id + "_") != 0 && origForm != id)
					{
						formMap[origForm] = id + "__" + origForm;
					}
					else
					{
						formMap[origForm] = origForm;
					};
				};
			};
			if (id)
			{
				s_formMaps[id] = formMap;
				if (baseOrig)
				{
					s_origNames[id] = baseOrig;
				};
				for (k = 1; k < rawRows.length; k++)
				{
					row = rawRows[k];
					cData = row ? row.cData : null;
					origForm = cData && cData.statsName ? String(cData.statsName) : "";
					if (origForm && formMap[origForm])
					{
						s_origNames[String(formMap[origForm])] = origForm;
					};
				};
			};
			for (k = 0; k < rawRows.length; k++)
			{
				row = rawRows[k];
				cData = row ? row.cData : null;
				if (k == 0)
				{
					mappedName = id;
				}
				else
				{
					mappedName = cData && cData.statsName && formMap[String(cData.statsName)]
						? String(formMap[String(cData.statsName)])
						: null;
				};
				if (cData)
				{
					if (cData.normalStats_id && formMap[String(cData.normalStats_id)])
					{
						cData.normalStats_id = formMap[String(cData.normalStats_id)];
					}
					else if (k == 0 && id && cData.normalStats_id && !secondaryNames[String(cData.normalStats_id)])
					{
						cData.normalStats_id = id;
					};
					if (cData.specialStats_id && formMap[String(cData.specialStats_id)])
					{
						cData.specialStats_id = formMap[String(cData.specialStats_id)];
					};
					if (cData.deathSwitch_id && formMap[String(cData.deathSwitch_id)])
					{
						cData.deathSwitch_id = formMap[String(cData.deathSwitch_id)];
					};
				};
				list.push(V09bStats.transform(row, V09bActor, mappedName));
			};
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
		public static function fsHud(linkage:String, fallbackId:String = null):MovieClip
		{
			var name:String;
			var resource:*;
			var domain:ApplicationDomain;
			var names:*;
			var i:int;
			var n:String;
			var huds:Array;
			var lowerLink:String;
			var lastUnderscore:int;
			var tailToken:String;
			var baseName:String;
			var bestName:String;
			var bestLen:int;
			if (!linkage && !fallbackId)
			{
				return null;
			};
			if (!linkage)
			{
				linkage = fallbackId;
			};
			resource = EngineRefs.ResourceManager.getResourceByID(linkage);
			if (!resource && fallbackId && fallbackId != linkage)
			{
				resource = EngineRefs.ResourceManager.getResourceByID(fallbackId);
			};
			name = s_hudNames[linkage];
			if (name == null)
			{
				name = "";
				try
				{
					domain = (resource && resource.MC && resource.MC.loaderInfo) ? resource.MC.loaderInfo.applicationDomain as ApplicationDomain : null;
					if (domain)
					{
						huds = [];
						names = domain["getQualifiedDefinitionNames"]();
						for (i = 0; i < names.length; i++)
						{
							n = String(names[i]);
							if (n.length > 4 && n.lastIndexOf("_hud") == n.length - 4)
							{
								huds.push(n);
							};
						};
						if (huds.length > 0)
						{
							lowerLink = linkage.toLowerCase();
							lastUnderscore = lowerLink.lastIndexOf("_");
							tailToken = lastUnderscore >= 0 ? lowerLink.substr(lastUnderscore + 1) : "";
							bestName = "";
							bestLen = -1;
							for (i = 0; i < huds.length; i++)
							{
								n = String(huds[i]);
								baseName = n.substring(0, n.length - 4).toLowerCase();
								if (baseName == lowerLink)
								{
									bestName = n;
									break;
								};
								if (tailToken.length > 0 && baseName == tailToken)
								{
									bestName = n;
									bestLen = 1000000;
								}
								else if (bestLen < baseName.length && lowerLink.indexOf(baseName) >= 0)
								{
									bestName = n;
									bestLen = baseName.length;
								};
							};
							name = bestName.length > 0 ? bestName : String(huds[0]);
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
			return clipInDomain(resource, name);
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
