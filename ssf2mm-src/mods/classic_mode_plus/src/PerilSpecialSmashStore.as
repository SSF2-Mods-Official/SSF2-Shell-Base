package
{
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import ssf2mm.shared.EngineRefs;

	/**
	 * Tracks Special Smash extra peril mode unlocks (from Classic Plus clears),
	 * active Special Smash selections, and session-only debug unlocks.
	 */
	public class PerilSpecialSmashStore
	{
		private static const SAVE_REL:String = "expansions/state/peril_unlocks.json";

		public static const EXTRA_MODES:Array = [
			{ "id": "bombardier",  "name": "BOMBARDIER",  "tagline": "EXPLOSION!",             "desc": "Bob-ombs rain down during the match!" },
			{ "id": "time_bomb",   "name": "TIME BOMB",   "tagline": "TICK TOCK!",             "desc": "Explode every 10 seconds unless shielding or invincible!" },
			{ "id": "hot_foot",    "name": "HOT FOOT",    "tagline": "THE FLOOR IS LAVA!",     "desc": "Take burn damage while standing on the ground!" },
			{ "id": "reverse",     "name": "REVERSE",     "tagline": "LEFT IS RIGHT!",         "desc": "Left and Right movement controls are inverted!" },
			{ "id": "slippery",    "name": "SLIPPERY",    "tagline": "ICE PHYSICS!",           "desc": "Low ground traction — slide across the stage!" },
			{ "id": "grounded",    "name": "GROUNDED",    "tagline": "NO DOUBLE JUMPS!",       "desc": "Midair jumps are disabled!" },
			{ "id": "cursed",      "name": "CURSED",      "tagline": "50% HEAD START!",        "desc": "Every fighter starts each stock at 50% damage!" },
			{ "id": "glass_cannon","name": "GLASS CANNON","tagline": "HANDLE WITH CARE!",      "desc": "Fighters take 1.5x damage and extra knockback!" },
			{ "id": "armored",     "name": "ARMORED",     "tagline": "UNFLINCHING!",           "desc": "Ignore flinch and knockback once every 3 seconds!" },
			{ "id": "regen",       "name": "REGEN",       "tagline": "HEALING FACTOR!",        "desc": "Slowly recover 5% damage over time!" },
			{ "id": "second_wind", "name": "SECOND WIND", "tagline": "CLUTCH RECOVERY!",       "desc": "Once per stock at 120%+, heal 35% damage!" },
			{ "id": "overpowered", "name": "OVERPOWERED", "tagline": "1.4X DAMAGE!",           "desc": "All attacks deal 1.4x damage!" },
			{ "id": "powering_up", "name": "POWERING UP", "tagline": "GROWING STRONGER!",      "desc": "Damage dealt grows stronger as the match goes on!" },
			{ "id": "focused",     "name": "FOCUSED",     "tagline": "FINAL SMASH READY!",     "desc": "Final Smash Meter charges up automatically!" },
			{ "id": "disarmed",    "name": "DISARMED",    "tagline": "NO SHIELD OR GRAB!",     "desc": "Shielding and grabbing are disabled!" },
			{ "id": "blind",       "name": "BLIND",       "tagline": "NO HUD!",                "desc": "HUD damage percentages and stocks are hidden!" },
			{ "id": "trainer",     "name": "TRAINER",     "tagline": "GO POKE BALLS!",         "desc": "Poke Balls spawn periodically during battle!" },
			{ "id": "assistant",   "name": "ASSISTANT",   "tagline": "CALL FOR BACKUP!",       "desc": "Assist Trophies spawn periodically during battle!" }
		];

		private var m_clearedOnce:Boolean = false;
		private var m_unlockedModes:Object = {};
		private var m_perilVersusUnlocked:Boolean = false;
		private var m_tempUnlockAll:Boolean = false;

		public var selectedModeIds:Object = {};
		public var perilVersusSelected:Boolean = false;

		public function PerilSpecialSmashStore()
		{
			load();
		}

		public function get tempUnlockAll():Boolean
		{
			return m_tempUnlockAll;
		}

		public function set tempUnlockAll(val:Boolean):void
		{
			m_tempUnlockAll = val;
		}

		public function isPanelUnlocked():Boolean
		{
			return m_tempUnlockAll || m_clearedOnce;
		}

		public function isModeUnlocked(id:String):Boolean
		{
			return m_tempUnlockAll || Boolean(m_unlockedModes[id]);
		}

		public function isPerilVersusUnlocked():Boolean
		{
			return m_tempUnlockAll || m_perilVersusUnlocked;
		}

		public function areAllExtraModesUnlocked():Boolean
		{
			for (var i:int = 0; i < EXTRA_MODES.length; i++)
			{
				if (!m_unlockedModes[EXTRA_MODES[i].id])
				{
					return false;
				};
			};
			return true;
		}

		public function clearSelections():void
		{
			selectedModeIds = {};
			perilVersusSelected = false;
		}

		public function getSelectedPerilObjects():Array
		{
			var out:Array = [];
			for (var i:int = 0; i < EXTRA_MODES.length; i++)
			{
				var id:String = String(EXTRA_MODES[i].id);
				if (selectedModeIds[id])
				{
					var p:Object = PerilCatalog.findById(id);
					if (p)
					{
						out.push(p);
					};
				};
			};
			return out;
		}

		public static function findModeMeta(id:String):Object
		{
			for (var i:int = 0; i < EXTRA_MODES.length; i++)
			{
				if (EXTRA_MODES[i].id == id)
				{
					return EXTRA_MODES[i];
				};
			};
			return null;
		}

		/**
		 * Called when the player completes a Classic Plus run.
		 * Returns queued unlock notification objects for PerilUnlockScreen.
		 */
		public function recordRunClear(equippedIds:Object):Array
		{
			var queue:Array = [];
			var dirty:Boolean = false;

			if (!m_clearedOnce)
			{
				m_clearedOnce = true;
				dirty = true;
				queue.push({
					"kind": "modes",
					"id": "special_smash_panel",
					"title": "NEW SPECIAL SMASH MODES UNLOCKED!",
					"subtitle": "New modes have been added to Special Smash!",
					"peril": null
				});
			};

			if (equippedIds)
			{
				for (var i:int = 0; i < EXTRA_MODES.length; i++)
				{
					var meta:Object = EXTRA_MODES[i];
					var id:String = String(meta.id);
					if (equippedIds[id] && !m_unlockedModes[id])
					{
						m_unlockedModes[id] = true;
						dirty = true;
						queue.push({
							"kind": "mode",
							"id": id,
							"title": meta.name + " UNLOCKED! " + meta.tagline,
							"subtitle": meta.desc,
							"peril": PerilCatalog.findById(id)
						});
					};
				};
			};

			if (!m_perilVersusUnlocked && areAllExtraModesUnlocked())
			{
				m_perilVersusUnlocked = true;
				dirty = true;
				queue.push({
					"kind": "peril_versus",
					"id": "peril_versus",
					"title": "PERIL VERSUS UNLOCKED!",
					"subtitle": "Spin the Peril Roulette in Versus! Next hit claims the peril!",
					"peril": null
				});
			};

			if (dirty)
			{
				save();
			};
			return queue;
		}

		public function buildUnlockPreviewEntry(key:String):Object
		{
			var k:String = String(key || "modes").toLowerCase();
			if (k == "modes" || k == "panel")
			{
				return {
					"kind": "modes",
					"id": "special_smash_panel",
					"title": "NEW SPECIAL SMASH MODES UNLOCKED!",
					"subtitle": "New modes have been added to Special Smash!",
					"peril": null
				};
			};
			if (k == "peril_versus" || k == "versus")
			{
				return {
					"kind": "peril_versus",
					"id": "peril_versus",
					"title": "PERIL VERSUS UNLOCKED!",
					"subtitle": "Spin the Peril Roulette in Versus! Next hit claims the peril!",
					"peril": null
				};
			};
			var meta:Object = findModeMeta(k);
			if (!meta)
			{
				meta = EXTRA_MODES[0];
			};
			return {
				"kind": "mode",
				"id": meta.id,
				"title": meta.name + " UNLOCKED! " + meta.tagline,
				"subtitle": meta.desc,
				"peril": PerilCatalog.findById(String(meta.id))
			};
		}

		public function load():void
		{
			try
			{
				var f:File = File.applicationDirectory.resolvePath(SAVE_REL);
				if (!f || !f.exists) return;
				var s:FileStream = new FileStream();
				s.open(f, FileMode.READ);
				var raw:String = s.readUTFBytes(s.bytesAvailable);
				s.close();
				var obj:Object = JSON.parse(raw);
				if (!obj) return;
				m_clearedOnce = Boolean(obj.clearedOnce);
				m_perilVersusUnlocked = Boolean(obj.perilVersus);
				m_unlockedModes = (obj.modes is Object) ? obj.modes : {};
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[classic_mode_plus] peril_unlocks load err=" + err);
			};
		}

		public function save():void
		{
			try
			{
				var f:File = File.applicationDirectory.resolvePath(SAVE_REL);
				if (f.parent && !f.parent.exists)
				{
					f.parent.createDirectory();
				};
				var s:FileStream = new FileStream();
				s.open(f, FileMode.WRITE);
				s.writeUTFBytes(JSON.stringify({
					"clearedOnce": m_clearedOnce,
					"perilVersus": m_perilVersusUnlocked,
					"modes": m_unlockedModes
				}, null, 2));
				s.close();
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[classic_mode_plus] peril_unlocks save err=" + err);
			};
		}
	}
}
