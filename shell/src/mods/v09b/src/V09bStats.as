package
{
	import ssf2mm.shared.EngineRefs;

	/**
	 * A 0.9b getChar record uses the same cData / aData / pData / iData shape as a
	 * beta character. The match loader still needs the 0.9b flag, the actor class,
	 * and two stats beta renamed.
	 *
	 * ItemData.importData uses this["m_"+key] on a sealed class; a missing field
	 * throws Error #1069 before the "doesn't exist" branch. Drop unknown iData
	 * keys here so beta import matches FMC's soft skip.
	 */
	public class V09bStats
	{
		/** Keys ItemData + InteractiveSpriteStats accept (no m_ prefix). */
		private static const ITEM_FIELDS:Object = {
			classAPI: true,
			width: true,
			height: true,
			weight1: true,
			linkage_id: true,
			gravity: true,
			max_ySpeed: true,
			max_projectile: true,
			ghost: true,
			surviveDeathBounds: true,
			canReceiveKnockback: true,
			canReceiveDamage: true,
			canReceiveHits: true,
			bypassCollisionTesting: true,
			shadow: true,
			reflection: true,
			stamina: true,
			knee_x_offset: true,
			knee_y_offset: true,
			hurtByOwner: true,
			hurtByTeam: true,
			statsName: true,
			type: true,
			class_id: true,
			inheritPalette: true,
			displayName: true,
			retainPlayerID: true,
			disableFlip: true,
			sizeRatio: true,
			canBeReversed: true,
			canPickup: true,
			canToss: true,
			canBackToss: true,
			canJumpWith: true,
			canAttackWith: true,
			canHangWith: true,
			canShieldWith: true,
			canRunWith: true,
			canBePushed: true,
			pushCharacters: true,
			time_max: true,
			max_gravity: true,
			effectSound: true,
			landSound: true,
			spawnEffect: true,
			deathEffect: true,
			bounce: true,
			bounce_decay: true,
			bounce_limit: true,
			bounce_max_height: true,
			initialBounce: true,
			slideDecay: true,
			dangerous: true,
			redirects: true,
			tossSpeed: true,
			rotate: true,
			spawnLimit: true,
			projectiles: true
		};

		public static function transform(record:Object, actor:Object, statsName:String = null):Object
		{
			var projectile:*;
			var item:*;
			var itemName:*;
			var cutinId:String;
			if (!record || !record.cData)
			{
				return record;
			};
			record.cData.v9b = true;
			record.cData.classAPI = actor;
			if (statsName)
			{
				record.cData.statsName = statsName;
			};
			record.cData.groundToAirMultiplier = 0.9;
			if (record.cData.roll_delay)
			{
				record.cData.climb_roll_delay = record.cData.roll_delay;
			};
			// 0.9b SWFs rarely ship finalSmashCutin — folder PA via _fs_cutin (scaled for the triangle).
			if (!record.cData.finalSmashCutin)
			{
				cutinId = statsName ? String(statsName) : String(record.cData.statsName || "");
				if (cutinId)
				{
					record.cData.finalSmashCutin = cutinId + "_fs_cutin";
				}
				else
				{
					record.cData.finalSmashCutin = "char_fs_cutin_template";
				};
			};
			if (record.pData)
			{
				for each (projectile in record.pData)
				{
					if (!projectile)
					{
						continue;
					};
					projectile.classAPI = actor;
					if (projectile.limitOverwrite === undefined)
					{
						projectile.limitOverwrite = false;
					};
				};
			};
			if (record.iData)
			{
				for (itemName in record.iData)
				{
					item = record.iData[itemName];
					if (!item)
					{
						continue;
					};
					item.classAPI = actor;
					scrubItem(item, String(itemName));
				};
			};
			ensureItemAttacks(record);
			return record;
		}

		/** Beta item scripts forceAttack("item_jab"); 0.9b aData has no those keys. */
		private static const ITEM_ATTACK_DONORS:Object = {
			item_jab: "a",
			item_fan: "a",
			item_screw: "a",
			item_bubblebounce: "a",
			item_tilt: "a_forward_tilt",
			item_dash: "a_forward",
			item_firedash: "a_forward",
			item_smash: "a_forwardsmash",
			item_homerun: "a_forwardsmash",
			item_heavyshoot: "a_forwardsmash",
			item_raise: "a_up",
			item_shoot: "b"
		};

		private static function ensureItemAttacks(record:Object):void
		{
			var name:String;
			var donor:String;
			var src:Object;
			var added:Array;
			if (!record || !record.aData)
			{
				return;
			};
			added = [];
			for (name in ITEM_ATTACK_DONORS)
			{
				if (record.aData[name])
				{
					continue;
				};
				donor = String(ITEM_ATTACK_DONORS[name]);
				src = record.aData[donor];
				if (!src && donor == "a_forward_tilt")
				{
					src = record.aData["a_forward"] || record.aData["a"];
				};
				if (!src && donor != "a")
				{
					src = record.aData["a"];
				};
				if (!src)
				{
					continue;
				};
				record.aData[name] = cloneObject(src);
				added.push(name);
			};
			if (added.length > 0)
			{
				try
				{
					EngineRefs.gameLog("[v09b] item atk id=" + String(record.cData.statsName || "") + " add=" + added.join(","));
				}
				catch (err:*)
				{
				};
			};
		}

		private static function cloneObject(src:Object):Object
		{
			var out:Object;
			var key:*;
			out = {};
			for (key in src)
			{
				out[key] = src[key];
			};
			return out;
		}

		private static function scrubItem(item:Object, itemName:String):void
		{
			var key:*;
			var drop:Array;
			drop = [];
			for (key in item)
			{
				if (ITEM_FIELDS[key])
				{
					continue;
				};
				if (String(key).indexOf("attack_") == 0)
				{
					continue;
				};
				drop.push(key);
				delete item[key];
			};
			if (drop.length > 0)
			{
				try
				{
					EngineRefs.gameLog("[v09b] item scrub id=" + itemName + " drop=" + drop.join(","));
				}
				catch (err:*)
				{
				};
			};
		}
	}
}
