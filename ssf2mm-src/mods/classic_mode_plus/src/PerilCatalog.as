package
{
	/**
	 * Catalog of all 30 Peril Roulette perils (15 original classic_mode.swf perils +
	 * 15 custom Lucide-styled perils), tagged with good/bad, side exclusivity, and mode filters.
	 */
	public class PerilCatalog
	{
		public static const PERILS:Array = [
			// --- Original 15 ---
			{
				"id": "vengeance",
				"name": "VENGEANCE",
				"frame": 66,
				"good": false,
				"side": null,
				"bonusOk": false,
				"bossUsable": false,
				"description": "Receive half of the damage you deal to foes!"
			},
			{
				"id": "invisible",
				"name": "INVISIBLE",
				"frame": 68,
				"good": false,
				"side": "player",
				"bonusOk": true,
				"bossUsable": false,
				"description": "Invisible except when hit!"
			},
			{
				"id": "stealth",
				"name": "STEALTH",
				"frame": 70,
				"good": true,
				"side": "opponent",
				"bonusOk": false,
				"bossUsable": false,
				"description": "Cloaked into stealth until struck!"
			},
			{
				"id": "sluggish",
				"name": "SLUGGISH",
				"frame": 72,
				"good": false,
				"side": null,
				"bonusOk": true,
				"bossUsable": false,
				"description": "Greatly reduced movement speed!"
			},
			{
				"id": "trainer",
				"name": "TRAINER",
				"frame": 74,
				"good": true,
				"side": null,
				"bonusOk": false,
				"bossUsable": false,
				"description": "Poke Balls spawn for your side!"
			},
			{
				"id": "focused",
				"name": "FOCUSED",
				"frame": 76,
				"good": true,
				"side": null,
				"bonusOk": false,
				"bossUsable": false,
				"description": "Final Smash Meter charges up!"
			},
			{
				"id": "overpowered",
				"name": "OVERPOWERED",
				"frame": 78,
				"good": true,
				"side": null,
				"bonusOk": false,
				"bossUsable": true,
				"description": "Attacks deal 1.4x damage!"
			},
			{
				"id": "blind",
				"name": "BLIND",
				"frame": 80,
				"good": false,
				"side": null,
				"bonusOk": false,
				"bossUsable": false,
				"description": "HUD damage & stocks are hidden!"
			},
			{
				"id": "quick",
				"name": "QUICK",
				"frame": 82,
				"good": true,
				"side": null,
				"bonusOk": true,
				"bossUsable": true,
				"description": "Greatly boosted movement speed!"
			},
			{
				"id": "disarmed",
				"name": "DISARMED",
				"frame": 84,
				"good": false,
				"side": null,
				"bonusOk": false,
				"bossUsable": false,
				"description": "Cannot shield or grab!"
			},
			{
				"id": "powering_up",
				"name": "POWERING UP",
				"frame": 86,
				"good": true,
				"side": null,
				"bonusOk": false,
				"bossUsable": true,
				"description": "Damage dealt grows stronger over time!"
			},
			{
				"id": "hot_foot",
				"name": "HOT FOOT",
				"frame": 88,
				"good": false,
				"side": null,
				"bonusOk": true,
				"bossUsable": false,
				"description": "Burn and take damage while standing on the ground!"
			},
			{
				"id": "vampire",
				"name": "VAMPIRE",
				"frame": 90,
				"good": true,
				"side": null,
				"bonusOk": false,
				"bossUsable": true,
				"description": "Recover half of the damage you deal!"
			},
			{
				"id": "landlubber",
				"name": "LANDLUBBER",
				"frame": 92,
				"good": false,
				"side": null,
				"bonusOk": true,
				"bossUsable": false,
				"description": "Heavy gravity pulls you down!"
			},
			{
				"id": "assistant",
				"name": "ASSISTANT",
				"frame": 94,
				"good": true,
				"side": null,
				"bonusOk": false,
				"bossUsable": false,
				"description": "Assist Trophies spawn for your side!"
			},

			// --- New 15 (8 Good, 7 Bad) ---
			{
				"id": "titan",
				"name": "TITAN",
				"frame": 66,
				"custom": true,
				"good": true,
				"side": null,
				"bonusOk": false,
				"bossUsable": false,
				"description": "Permanent Mega size with heavier hits!"
			},
			{
				"id": "metal",
				"name": "METAL",
				"frame": 66,
				"custom": true,
				"good": true,
				"side": null,
				"bonusOk": false,
				"bossUsable": false,
				"description": "Metallic body with extra weight & knockback resistance!"
			},
			{
				"id": "featherweight",
				"name": "FEATHERWEIGHT",
				"frame": 66,
				"custom": true,
				"good": true,
				"side": null,
				"bonusOk": true,
				"bossUsable": false,
				"description": "Floaty low gravity for easier air control!"
			},
			{
				"id": "regen",
				"name": "REGEN",
				"frame": 66,
				"custom": true,
				"good": true,
				"side": null,
				"bonusOk": false,
				"bossUsable": true,
				"description": "Slowly recover 5% damage over time!"
			},
			{
				"id": "armored",
				"name": "ARMORED",
				"frame": 66,
				"custom": true,
				"good": true,
				"side": null,
				"bonusOk": false,
				"bossUsable": true,
				"description": "Ignore flinch & knockback once every 3 seconds!"
			},
			{
				"id": "turbo",
				"name": "TURBO",
				"frame": 66,
				"custom": true,
				"good": true,
				"side": null,
				"bonusOk": false,
				"bossUsable": false,
				"description": "Speed up attack recovery on hit!"
			},
			{
				"id": "bombardier",
				"name": "BOMBARDIER",
				"frame": 66,
				"custom": true,
				"good": true,
				"side": null,
				"bonusOk": false,
				"bossUsable": true,
				"description": "Bob-ombs spawn for your side!"
			},
			{
				"id": "second_wind",
				"name": "SECOND WIND",
				"frame": 66,
				"custom": true,
				"good": true,
				"side": null,
				"bonusOk": false,
				"bossUsable": false,
				"description": "Once per stock at 120%+, heal 35% damage!"
			},
			{
				"id": "tiny",
				"name": "TINY",
				"frame": 66,
				"custom": true,
				"good": false,
				"side": null,
				"bonusOk": true,
				"bossUsable": false,
				"description": "Permanent Mini size with lighter weight!"
			},
			{
				"id": "glass_cannon",
				"name": "GLASS CANNON",
				"frame": 66,
				"custom": true,
				"good": false,
				"side": null,
				"bonusOk": false,
				"bossUsable": false,
				"description": "Take 1.5x damage & extra knockback!"
			},
			{
				"id": "reverse",
				"name": "REVERSE",
				"frame": 66,
				"custom": true,
				"good": false,
				"side": "player",
				"bonusOk": true,
				"bossUsable": false,
				"description": "Left & Right movement controls are inverted!"
			},
			{
				"id": "cursed",
				"name": "CURSED",
				"frame": 66,
				"custom": true,
				"good": false,
				"side": null,
				"bonusOk": false,
				"bossUsable": false,
				"description": "Start every stock at 50% damage!"
			},
			{
				"id": "slippery",
				"name": "SLIPPERY",
				"frame": 66,
				"custom": true,
				"good": false,
				"side": null,
				"bonusOk": true,
				"bossUsable": false,
				"description": "Ice physics! Low ground traction!"
			},
			{
				"id": "grounded",
				"name": "GROUNDED",
				"frame": 66,
				"custom": true,
				"good": false,
				"side": null,
				"bonusOk": true,
				"bossUsable": false,
				"description": "No midair jumps!"
			},
			{
				"id": "time_bomb",
				"name": "TIME BOMB",
				"frame": 66,
				"custom": true,
				"good": false,
				"side": null,
				"bonusOk": true,
				"bossUsable": false,
				"description": "Explode every 10 seconds unless shielding or invincible!"
			}
		];

		public static function getByAlignment(isGood:Boolean):Array
		{
			return getPool(isGood, false, false, false, false);
		}

		public static function getPool(isGood:Boolean, forOpponent:Boolean, bonusOnly:Boolean = false, bossUsableOnly:Boolean = false, enforceSide:Boolean = true):Array
		{
			var out:Array = [];
			for (var i:int = 0; i < PERILS.length; i++)
			{
				var p:Object = PERILS[i];
				if (Boolean(p.good) != isGood) continue;
				if (enforceSide && p.side != null)
				{
					if (forOpponent && p.side != "opponent") continue;
					if (!forOpponent && p.side != "player") continue;
				};
				if (bonusOnly && !Boolean(p.bonusOk)) continue;
				if (bossUsableOnly && !Boolean(p.bossUsable)) continue;
				out.push(p);
			};
			return out;
		}

		public static function getAllBadForPlayer():Array
		{
			return getPool(false, false, false, false, true);
		}

		public static function getAllBadForBoss():Array
		{
			var all:Array = getAllBadForPlayer();
			var out:Array = [];
			for (var i:int = 0; i < all.length; i++)
			{
				if (all[i].id != "reverse")
				{
					out.push(all[i]);
				};
			};
			return out;
		}

		public static function findById(raw:String):Object
		{
			if (!raw)
			{
				return null;
			};
			var key:String = String(raw).toLowerCase().replace(/[\s\-]+/g, "_");
			for (var i:int = 0; i < PERILS.length; i++)
			{
				if (PERILS[i].id == key)
				{
					return PERILS[i];
				};
			};
			for (i = 0; i < PERILS.length; i++)
			{
				if (String(PERILS[i].id).indexOf(key) == 0)
				{
					return PERILS[i];
				};
			};
			return null;
		}

		public static function conflicts(a:Object, b:Object):Boolean
		{
			if (!a || !b)
			{
				return false;
			};
			if (a.id == b.id)
			{
				return true;
			};
			if ((a.id == "sluggish" && b.id == "quick") || (a.id == "quick" && b.id == "sluggish"))
			{
				return true;
			};
			if ((a.id == "invisible" && b.id == "stealth") || (a.id == "stealth" && b.id == "invisible"))
			{
				return true;
			};
			if ((a.id == "titan" && b.id == "tiny") || (a.id == "tiny" && b.id == "titan"))
			{
				return true;
			};
			if ((a.id == "featherweight" && b.id == "landlubber") || (a.id == "landlubber" && b.id == "featherweight"))
			{
				return true;
			};
			return false;
		}

		public static function getAllFrames():Array
		{
			var out:Array = [];
			for (var i:int = 0; i < PERILS.length; i++)
			{
				out.push(PERILS[i].frame);
			};
			return out;
		}
	}
}
