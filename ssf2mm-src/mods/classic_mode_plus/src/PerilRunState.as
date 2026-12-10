package
{
	import ssf2mm.shared.EngineRefs;

	/**
	 * Tracks per-side Peril Roulette run state:
	 * - Opponent: 95% Good (buff) / 5% Bad (handicap), stealth is opponent-only
	 * - Player:   5% Good (buff) / 95% Bad (handicap), invisible is player-only, no back-to-back repeats
	 * - Bonus stages: reduced pool of perils that affect solo bonus gameplay
	 * - Master Hand: starts with 3 boss-usable good perils on Player, 0 on Master Hand;
	 *   bad perils spin onto Player every 10s; good perils transfer to Master Hand at 100/66/33 HP.
	 */
	public class PerilRunState
	{
		public static const DIFFICULTY_PERIL_ROULETTE:uint = 6;

		public var playerPerils:Array = [];
		public var opponentPerils:Array = [];
		public var forcedPlayerPerils:Array = [];
		public var forcedOpponentPerils:Array = [];
		public var prevPlayerPerilIds:Array = [];
		public var lastRolledMatchIndex:int = -1;
		public var currentMatchIndex:int = 0;
		public var currentMatchType:String = "";
		public var lastContinueCount:int = 0;
		public var stageFailCount:int = 0;
		public var runActive:Boolean = false;

		public var bossMode:Boolean = false;
		public var bossInitialPlayerPerils:Array = [];
		public var bossRemainingBadPool:Array = [];
		public var bossTransferredCount:int = 0;
		public var equippedThisRun:Object = {};

		public function resetRun():void
		{
			playerPerils = [];
			opponentPerils = [];
			prevPlayerPerilIds = [];
			lastRolledMatchIndex = -1;
			currentMatchIndex = 0;
			currentMatchType = "";
			lastContinueCount = 0;
			stageFailCount = 0;
			bossMode = false;
			bossInitialPlayerPerils = [];
			bossRemainingBadPool = [];
			bossTransferredCount = 0;
			equippedThisRun = {};
		}

		public function recordEquipped(perils:Array):void
		{
			if (!perils) return;
			for (var i:int = 0; i < perils.length; i++)
			{
				if (perils[i] && perils[i].id)
				{
					equippedThisRun[String(perils[i].id)] = true;
				};
			};
		}

		public function isPerilClassicRun():Boolean
		{
			try
			{
				var mh:* = EngineRefs.ModHost;
				if (mh && Boolean(mh.getSessionFlag("perilRoulette", false)))
				{
					return true;
				};
			}
			catch (err:*)
			{
			};
			return false;
		}

		public function isBonusMatchType(matchType:String):Boolean
		{
			return matchType == "btt" || matchType == "crystal" || matchType == "race";
		}

		public function isMasterHandMatch(matchIndex:int, matchType:String):Boolean
		{
			return matchType == "boss" || matchIndex >= 14;
		}

		/**
		 * Maps Classic Mode matchIndex (0..14, skipping bonus stages 3, 7, 11)
		 * to 0-based combat match index (0..11).
		 */
		public function getCombatIndex(matchIndex:int):int
		{
			var bonusBefore:int = 0;
			if (matchIndex > 3) bonusBefore++;
			if (matchIndex > 7) bonusBefore++;
			if (matchIndex > 11) bonusBefore++;
			return Math.max(0, matchIndex - bonusBefore);
		}

		public function getSpinsForMatch(matchIndex:int, matchType:String, forOpponent:Boolean):int
		{
			if (isBonusMatchType(matchType))
			{
				return 0;
			};
			if (isMasterHandMatch(matchIndex, matchType))
			{
				return forOpponent ? 0 : 3;
			};
			var combatIdx:int = getCombatIndex(matchIndex);
			var spins:int = 1 + int(combatIdx / 2);
			return Math.min(4, spins);
		}

		public function getProgressiveCpuLevel(matchIndex:int):int
		{
			if (matchIndex <= 2) return 3;
			if (matchIndex <= 6) return 5;
			if (matchIndex <= 10) return 7;
			if (matchIndex <= 13) return 8;
			return 9;
		}

		public function rollForMatch(matchIndex:int, matchType:String):void
		{
			currentMatchIndex = matchIndex;
			currentMatchType = matchType;

			if (lastRolledMatchIndex == matchIndex && (playerPerils.length > 0 || opponentPerils.length > 0))
			{
				return;
			};

			bossMode = false;
			bossRemainingBadPool = [];
			bossTransferredCount = 0;
			stageFailCount = 0;

			if (forcedPlayerPerils.length > 0 || forcedOpponentPerils.length > 0)
			{
				if (forcedPlayerPerils.length > 0)
				{
					playerPerils = forcedPlayerPerils.slice();
				}
				else if (isBonusMatchType(matchType))
				{
					playerPerils = rollWeightedSide(1, 0.05, false, prevPlayerPerilIds, true, false);
				}
				else if (isMasterHandMatch(matchIndex, matchType))
				{
					playerPerils = rollWeightedSide(3, 1.0, false, prevPlayerPerilIds, false, true);
				}
				else
				{
					playerPerils = rollWeightedSide(getSpinsForMatch(matchIndex, matchType, false), 0.05, false, prevPlayerPerilIds, false, false);
				};

				if (isBonusMatchType(matchType) || isMasterHandMatch(matchIndex, matchType))
				{
					opponentPerils = forcedOpponentPerils.slice();
				}
				else if (forcedOpponentPerils.length > 0)
				{
					opponentPerils = forcedOpponentPerils.slice();
				}
				else
				{
					opponentPerils = rollWeightedSide(getSpinsForMatch(matchIndex, matchType, true), 0.95, true, null, false, false);
				};

				if (isMasterHandMatch(matchIndex, matchType))
				{
					bossMode = true;
					bossRemainingBadPool = shuffledCopy(PerilCatalog.getAllBadForBoss());
					bossTransferredCount = 0;
				};
				lastRolledMatchIndex = matchIndex;
				return;
			};

			if (isBonusMatchType(matchType))
			{
				playerPerils = rollWeightedSide(1, 0.05, false, prevPlayerPerilIds, true, false);
				opponentPerils = [];
				recordPlayerPerils(playerPerils);
				lastRolledMatchIndex = matchIndex;
				return;
			};

			if (isMasterHandMatch(matchIndex, matchType))
			{
				bossMode = true;
				playerPerils = rollWeightedSide(3, 1.0, false, prevPlayerPerilIds, false, true);
				bossInitialPlayerPerils = playerPerils.slice();
				opponentPerils = [];
				bossRemainingBadPool = shuffledCopy(PerilCatalog.getAllBadForBoss());
				bossTransferredCount = 0;
				recordPlayerPerils(playerPerils);
				lastRolledMatchIndex = matchIndex;
				return;
			};

			var pSpins:int = getSpinsForMatch(matchIndex, matchType, false);
			var oSpins:int = getSpinsForMatch(matchIndex, matchType, true);
			playerPerils = rollWeightedSide(pSpins, 0.05, false, prevPlayerPerilIds, false, false);
			opponentPerils = rollWeightedSide(oSpins, 0.95, true, null, false, false);
			recordPlayerPerils(playerPerils);
			lastRolledMatchIndex = matchIndex;
		}

		public function resetBossMatchPerils():void
		{
			bossMode = true;
			playerPerils = (bossInitialPlayerPerils && bossInitialPlayerPerils.length > 0)
				? bossInitialPlayerPerils.slice()
				: rollWeightedSide(3, 1.0, false, prevPlayerPerilIds, false, true);
			opponentPerils = [];
			bossRemainingBadPool = shuffledCopy(PerilCatalog.getAllBadForBoss());
			bossTransferredCount = 0;
		}

		public function initBossRuntimeState():void
		{
			bossMode = true;
			if (!bossRemainingBadPool || bossRemainingBadPool.length == 0)
			{
				bossRemainingBadPool = shuffledCopy(PerilCatalog.getAllBadForBoss());
			};
			bossTransferredCount = 0;
		}

		public function checkContinueMercy(continues:int):Boolean
		{
			if (continues <= lastContinueCount)
			{
				return false;
			};
			stageFailCount += (continues - lastContinueCount);
			lastContinueCount = continues;
			if (bossMode)
			{
				return false;
			};
			if (stageFailCount > 10 && playerPerils.length > 0)
			{
				var rmIdx:int = -1;
				for (var i:int = playerPerils.length - 1; i >= 0; i--)
				{
					if (!Boolean(playerPerils[i].good))
					{
						rmIdx = i;
						break;
					};
				};
				if (rmIdx < 0)
				{
					rmIdx = playerPerils.length - 1;
				};
				var removed:Object = playerPerils.splice(rmIdx, 1)[0];
				EngineRefs.gameLog("[classic_mode_plus] continue mercy (stageFails=" + stageFailCount + " continues=" + continues + ") removed " + (removed ? removed.name : "?"));
				return true;
			};
			return false;
		}

		private function recordPlayerPerils(list:Array):void
		{
			prevPlayerPerilIds = [];
			if (!list) return;
			for (var i:int = 0; i < list.length; i++)
			{
				prevPlayerPerilIds.push(list[i].id);
			};
		}

		public function rollWeightedSide(count:int, goodChance:Number, forOpponent:Boolean = false, excludeIds:Array = null, bonusOnly:Boolean = false, bossUsableOnly:Boolean = false):Array
		{
			var picked:Array = [];
			var goodPool:Array = PerilCatalog.getPool(true, forOpponent, bonusOnly, bossUsableOnly, true);
			var badPool:Array = PerilCatalog.getPool(false, forOpponent, bonusOnly, false, true);

			for (var i:int = 0; i < count; i++)
			{
				var wantGood:Boolean = Math.random() < goodChance;
				var primary:Array = wantGood ? goodPool : badPool;
				var fallback:Array = wantGood ? badPool : goodPool;

				var cand:Object = pickNonConflicting(primary, picked, excludeIds);
				if (!cand) cand = pickNonConflicting(primary, picked, null);
				if (!cand) cand = pickNonConflicting(fallback, picked, excludeIds);
				if (!cand) cand = pickNonConflicting(fallback, picked, null);

				if (cand)
				{
					picked.push(cand);
				};
			};
			return picked;
		}

		private function pickNonConflicting(pool:Array, existing:Array, excludeIds:Array):Object
		{
			var avail:Array = [];
			for (var i:int = 0; i < pool.length; i++)
			{
				var c:Object = pool[i];
				if (excludeIds && excludeIds.indexOf(c.id) >= 0) continue;
				var bad:Boolean = false;
				for (var j:int = 0; j < existing.length; j++)
				{
					if (PerilCatalog.conflicts(c, existing[j]))
					{
						bad = true;
						break;
					};
				};
				if (!bad)
				{
					avail.push(c);
				};
			};
			if (avail.length == 0)
			{
				return null;
			};
			return avail[int(Math.random() * avail.length)];
		}

		private static function shuffledCopy(src:Array):Array
		{
			var arr:Array = src ? src.slice() : [];
			for (var i:int = arr.length - 1; i > 0; i--)
			{
				var j:int = int(Math.random() * (i + 1));
				var tmp:Object = arr[i];
				arr[i] = arr[j];
				arr[j] = tmp;
			};
			return arr;
		}

		public function hasAnyActive():Boolean
		{
			return playerPerils.length > 0 || opponentPerils.length > 0;
		}
	}
}
