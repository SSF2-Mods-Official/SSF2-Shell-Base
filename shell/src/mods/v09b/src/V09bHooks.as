package
{
	import ssf2mm.shared.EngineRefs;

	/**
	 * Hook handlers for 0.9b characters. Prefer these over Character.as V9B forks.
	 */
	public class V09bHooks
	{
		/**
		 * Match reload loads the SWF via handleLoaded (RESOURCE_LOADED) without
		 * validateResource / v09b.characters, so stub m_api is unset until rebind.
		 */
		public static function onResourceLoaded(ctx:Object):*
		{
			var res:*;
			if (!ctx)
			{
				return null;
			};
			res = ctx.resource;
			if (!res)
			{
				return null;
			};
			V09bLoad.rebind(res);
			return null;
		}

		public static function onCharacterSpawn(ctx:Object):*
		{
			var character:*;
			var stats:*;
			var id:String;
			if (!ctx)
			{
				return null;
			};
			character = ctx.character;
			if (!character || !("getCharacterStat" in character))
			{
				return null;
			};
			/* Engine without m_v9b throws #1069 on sealed CharacterData — skip non-0.9b. */
			try
			{
				if (!character.getCharacterStat("v9b"))
				{
					return null;
				};
			}
			catch (v9bErr:*)
			{
				return null;
			};
			stats = character.CharacterStats;
			id = stats && ("StatsName" in stats) ? String(stats.StatsName) : String(character.getCharacterStat("statsName"));
			EngineRefs.gameLog("[v09b] spawn id=" + id + " player=" + ctx.playerId);
			logSsf2EventDomain(character, id);
			return null;
		}

		/** Decision facts for timeline #1065 — leave until SSF2Event resolve is confirmed. */
		private static function logSsf2EventDomain(character:*, id:String):void
		{
			var spr:*;
			var stats:*;
			var res:*;
			var info:*;
			var dom:*;
			var bare:int;
			var pkg:int;
			var stub:int;
			var via:String;
			bare = -1;
			pkg = -1;
			stub = -1;
			via = "none";
			try
			{
				stats = character.CharacterStats;
				res = stats && ("resource" in stats) ? stats.resource : null;
				if (res && ("MC" in res) && res.MC && res.MC.loaderInfo)
				{
					dom = res.MC.loaderInfo.applicationDomain;
					via = "resource";
				};
				if (!dom)
				{
					spr = ("owner" in character) ? character.owner : character;
					if (spr && ("loaderInfo" in spr) && spr.loaderInfo)
					{
						info = spr.loaderInfo;
						dom = info.applicationDomain;
						via = "owner";
					};
					if (!dom && spr && ("root" in spr) && spr.root && spr.root.loaderInfo)
					{
						dom = spr.root.loaderInfo.applicationDomain;
						via = "root";
					};
				};
				if (dom)
				{
					bare = dom.hasDefinition("SSF2Event") ? 1 : 0;
					pkg = dom.hasDefinition("com.mcleodgaming.ssf2api.core.SSF2Event") ? 1 : 0;
					stub = dom.hasDefinition("StubMain") ? 1 : 0;
					if (bare == 0 || !dom.hasDefinition("SSF2API") || !dom.hasDefinition("InteractiveSprite"))
					{
						V09bSsf2EventInject.ensureInDomain(dom, id);
					};
				};
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[v09b] SSF2Event domain id=" + id + " err=" + err);
				return;
			};
			EngineRefs.gameLog("[v09b] SSF2Event domain id=" + id + " bare=" + bare + " pkg=" + pkg + " stub=" + stub + " via=" + via);
		}

		/**
		 * FMC scales the 0.9b health-box head. Uses BEFORE_HEALTHBOX_PAINT so
		 * Character.attachHealthBox does not need a V9B branch.
		 */
		public static function onHealthBoxPaint(ctx:Object):*
		{
			var sprite:*;
			var stats:*;
			var head:*;
			var box:*;
			if (!ctx)
			{
				return null;
			};
			sprite = ctx.sprite;
			if (!sprite || !("getCharacterStat" in sprite))
			{
				return null;
			};
			try
			{
				if (!sprite.getCharacterStat("v9b"))
				{
					return null;
				};
			}
			catch (v9bErr:*)
			{
				return null;
			};
			box = ctx.healthBox;
			head = ctx.charHead;
			if (box)
			{
				box.v9b = true;
			};
			if (head && box && box.firstTime)
			{
				head.scaleX = 0.95;
				head.scaleY = 0.95;
				head.x = 0;
				head.y = -9.65;
			};
			return null;
		}
	}
}
