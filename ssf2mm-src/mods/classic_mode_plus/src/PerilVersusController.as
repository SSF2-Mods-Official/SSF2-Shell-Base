package
{
	import ssf2mm.shared.EngineRefs;

	/**
	 * Manages Peril Versus match flow:
	 * - Spins the in-match Peril Roulette at match start and 10s after each claim.
	 * - Next hit after spin lands claims the peril:
	 *     GOOD peril -> granted to the attacker.
	 *     BAD peril  -> inflicted on the struck opponent.
	 * - Losing a stock (KO) clears all active perils (good and bad) on that fighter.
	 */
	public class PerilVersusController
	{
		private static const INITIAL_SPIN_FRAMES:int = 60;
		private static const RESPIN_COOLDOWN_FRAMES:int = 360;
		private static const MAX_UNCLAIMED_FRAMES:int = 600;

		public var active:Boolean = false;
		public var fighterPerils:Object = {};
		private var m_prevLives:Object = {};
		private var m_pendingPeril:Object = null;
		private var m_pendingSince:int = 0;
		private var m_spinning:Boolean = false;
		private var m_nextSpinAt:int = 0;
		private var m_elapsed:int = 0;

		public function reset(isActive:Boolean):void
		{
			active = isActive;
			fighterPerils = {};
			m_prevLives = {};
			m_pendingPeril = null;
			m_pendingSince = 0;
			m_spinning = false;
			m_elapsed = 0;
			m_nextSpinAt = INITIAL_SPIN_FRAMES;
		}

		public function hasAnyPerils():Boolean
		{
			for (var k:String in fighterPerils)
			{
				var arr:Array = fighterPerils[k] as Array;
				if (arr && arr.length > 0) return true;
			};
			return false;
		}

		public function getPerilsForCharacter(c:*, basePerils:Array):Array
		{
			var uid:String = keyFor(c);
			var list:Array = uid ? (fighterPerils[uid] as Array) : null;
			if (!list || list.length == 0)
			{
				return basePerils ? basePerils : [];
			};
			if (!basePerils || basePerils.length == 0)
			{
				return list;
			};
			return basePerils.concat(list);
		}

		public function onTick(stageData:*, ui:PerilRouletteUI, basePerils:Array):void
		{
			if (!active || !stageData) return;
			try
			{
				if (stageData.Paused || stageData.GameEnded) return;
			}
			catch (err:*)
			{
				return;
			};
			m_elapsed++;

			// Check stock losses -> clear all perils on KO'd fighter
			var chars:* = stageData.Characters;
			if (chars)
			{
				for (var i:int = 0; i < chars.length; i++)
				{
					var c:* = chars[i];
					if (!c) continue;
					var uid:String = keyFor(c);
					if (!uid) continue;
					var curLives:int = ("getLives" in c) ? int(c.getLives()) : (("Lives" in c) ? int(c.Lives) : 0);
					if (m_prevLives[uid] !== undefined && curLives < int(m_prevLives[uid]))
					{
						if (fighterPerils[uid] && (fighterPerils[uid] as Array).length > 0)
						{
							fighterPerils[uid] = [];
							EngineRefs.gameLog("[peril_versus] KO cleared perils for " + uid);
						};
					};
					m_prevLives[uid] = curLives;
				};
			};

			// Timeout unclaimed peril after 20s so roulette keeps spinning at least every 20s
			if (!m_spinning && m_pendingPeril && (m_elapsed - m_pendingSince) >= MAX_UNCLAIMED_FRAMES)
			{
				m_pendingPeril = null;
				ui.clearInMatchBossSpin();
				m_nextSpinAt = m_elapsed;
			};

			// Trigger next roulette spin when idle & no unclaimed peril waiting
			if (!m_spinning && !m_pendingPeril && m_elapsed >= m_nextSpinAt)
			{
				var pool:Array = PerilCatalog.PERILS;
				var picked:Object = pool[int(Math.random() * pool.length)];
				m_spinning = true;
				ui.startInMatchBossSpin(picked, function(landed:Object):void
				{
					m_spinning = false;
					m_pendingPeril = landed;
					m_pendingSince = m_elapsed;
					EngineRefs.gameLog("[peril_versus] roulette landed on " + landed.name + " (" + (landed.good ? "GOOD" : "BAD") + ") — next hit claims!");
				});
			};
		}

		public function onHit(attacker:*, victim:*, ui:PerilRouletteUI):void
		{
			if (!active || !m_pendingPeril || !attacker || !victim || attacker === victim)
			{
				return;
			};
			var p:Object = m_pendingPeril;
			m_pendingPeril = null;
			m_nextSpinAt = m_elapsed + RESPIN_COOLDOWN_FRAMES;

			var recipient:* = Boolean(p.good) ? attacker : victim;
			var uid:String = keyFor(recipient);
			if (uid)
			{
				if (!fighterPerils[uid]) fighterPerils[uid] = [];
				var arr:Array = fighterPerils[uid] as Array;
				var exists:Boolean = false;
				for (var i:int = 0; i < arr.length; i++)
				{
					if (arr[i].id == p.id) { exists = true; break; };
				};
				if (!exists)
				{
					arr.push(p);
				};
				EngineRefs.gameLog("[peril_versus] claimed " + p.name + " -> " + uid);
			};
			ui.clearInMatchBossSpin();
		}

		public static function keyFor(c:*):String
		{
			if (!c) return "";
			if (("ID" in c) && int(c.ID) > 0) return "c" + int(c.ID);
			if (("PlayerID" in c) && int(c.PlayerID) > 0) return "c" + int(c.PlayerID);
			if (("m_id" in c) && int(c.m_id) > 0) return "c" + int(c.m_id);
			return "";
		}
	}
}
