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

		/**
		 * Beta item scripts forceAttack("item_jab"); 0.9b aData has no those keys.
		 * Use Mario-shaped templates — do not clone a_forwardsmash/b (chargeClick + specials break charge/shoot).
		 */
		private static const ITEM_ATTACK_TEMPLATES:Object = {
			item_jab: {allowControl:false, maintainSpeed:false, cancelWhenAirborne:true, canFallOff:false, canUseInAir:false},
			item_fan: {allowControl:false, maintainSpeed:false, cancelWhenAirborne:true, canFallOff:false, canUseInAir:false},
			item_tilt: {allowControl:false, maintainSpeed:false, cancelWhenAirborne:true, canFallOff:false, canUseInAir:false},
			item_dash: {allowControl:false, maintainSpeed:false, cancelWhenAirborne:true, canFallOff:false, canUseInAir:false},
			item_smash: {chargetime_max:40, chargeClick:true, allowControl:false, maintainSpeed:false, cancelWhenAirborne:true, canFallOff:false, canUseInAir:false},
			item_homerun: {allowControl:false, maintainSpeed:false, cancelWhenAirborne:true, canFallOff:false, canUseInAir:false},
			item_heavyshoot: {allowControl:false, maintainSpeed:false, canFallOff:false},
			item_shoot: {allowControl:false, maintainSpeed:false, canFallOff:false},
			item_raise: {maintainSpeed:false, canFallOff:false},
			item_screw: {refreshRate:1, allowControl:true, air_ease:0, maintainSpeed:true, cancelWhenAirborne:false, canFallOff:false, canUseInAir:true},
			item_firedash: {allowControl:false, air_ease:0, maintainSpeed:true, cancelWhenAirborne:false, canFallOff:false, canUseInAir:true},
			item_bubblebounce: {allowControl:true, air_ease:-1, maintainSpeed:true, cancelWhenAirborne:false, canFallOff:false, canUseInAir:true}
		};

		private static function ensureItemAttacks(record:Object):void
		{
			var name:String;
			var added:Array;
			if (!record || !record.aData)
			{
				return;
			};
			added = [];
			for (name in ITEM_ATTACK_TEMPLATES)
			{
				if (record.aData[name])
				{
					continue;
				};
				record.aData[name] = cloneObject(ITEM_ATTACK_TEMPLATES[name]);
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
