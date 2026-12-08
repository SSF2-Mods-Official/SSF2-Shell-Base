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
		 * FMC scales the 0.9b health-box head and sets firstTime so HudMenu can
		 * shift children into the portrait mask. Shell DamageCounter never set
		 * firstTime, so the scale/offset were skipped and the PA spilled out.
		 */
		public static function onHealthBoxPaint(ctx:Object):*
		{
			var sprite:*;
			var stats:*;
			var head:*;
			var box:*;
			var id:String;
			var first:Boolean;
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
			if (!box)
			{
				return null;
			};
			box.v9b = true;
			/*
			 * DamageCounter sets cacheAsBitmap on the whole box. Nested 0.9b
			 * _head timeline masks then fail to clip, so the PA spills past the
			 * portrait window. Beta cast PAs are already alpha-cut. Leave the
			 * box uncached so the mask clips like FMC’s health box.
			 */
			box.cacheAsBitmap = false;
			/* FMC Character.attachHealthBox sets firstTime on create. Shell does not. */
			first = box.firstTime !== false;
			if (first)
			{
				box.firstTime = true;
			};
			if (head && first)
			{
				head.scaleX = 0.95;
				head.scaleY = 0.95;
				head.x = 0;
				head.y = -9.65;
				id = "-";
				try
				{
					stats = sprite.CharacterStats;
					id = stats && ("StatsName" in stats) ? String(stats.StatsName) : String(sprite.getCharacterStat("statsName"));
				}
				catch (idErr:*)
				{
				};
				EngineRefs.gameLog("[v09b] healthbox pa id=" + id + " first=1 cache=0");
			};
			return null;
		}
	}
}
