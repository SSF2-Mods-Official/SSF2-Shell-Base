package
{
	import ssf2mm.shared.EngineRefs;

	/**
	 * A 0.9b getChar record uses the same cData / aData / pData / iData shape as a
	 * beta character. The match loader still needs the 0.9b flag, the actor class,
	 * and remaps for stats beta renamed or deleted.
	 *
	 * ItemData / ProjectileAttack / AttackObject.importData use this["m_"+key] on
	 * sealed classes; a missing field throws Error #1069 before the soft branch.
	 * Remap recoverable keys, then drop the rest so import matches FMC's soft skip.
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

		/** Keys ProjectileAttack + InteractiveSpriteStats accept. */
		private static const PROJECTILE_FIELDS:Object = {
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
			inheritPalette: true,
			time_max: true,
			xdecay: true,
			trailEffect: true,
			trailEffectInterval: true,
			trailEffectRotate: true,
			homingSpeed: true,
			homingEase: true,
			xspeed: true,
			yspeed: true,
			calcAngle: true,
			influenceXMovement: true,
			influenceYMovement: true,
			influenceXFactor: true,
			influenceYFactor: true,
			controlInitDirection: true,
			controlDirection: true,
			rocketSpeed: true,
			rocketDecay: true,
			rocketAngleAbsolute: true,
			rocketRotation: true,
			rotate: true,
			cancel: true,
			cancelSoundOnEnd: true,
			cancelVoiceOnEnd: true,
			maxgravity: true,
			rideGround: true,
			disableHurtSound: true,
			disableHurtFallOff: true,
			disableLastHitUpdate: true,
			stale: true,
			pushCharacters: true,
			bounce: true,
			bounce_decay: true,
			bounce_limit: true,
			bounce_max_height: true,
			followUser: true,
			xoffset: true,
			yoffset: true,
			canBeReversed: true,
			canBeAbsorbed: true,
			canBePocketed: true,
			sticky: true,
			latch: true,
			latch_x_offset: true,
			latch_y_offset: true,
			suction: true,
			boomerang: true,
			limit: true,
			limitOverwrite: true,
			linkAttackID: true,
			lockTrajectory: true,
			canFallOff: true,
			noFlip: true,
			lockSize: true,
			dangerous: true,
			suspend: true,
			sizeStatus: true
		};

		/** Keys AttackObject accepts (plus attackBoxes / attackVoice|SoundN_id patterns). */
		private static const ATTACK_FIELDS:Object = {
			name: true,
			refreshRate: true,
			resetMovement: true,
			attackDelay: true,
			cancel: true,
			cancelWhenAirborne: true,
			cancelSoundOnEnd: true,
			cancelVoiceOnEnd: true,
			jumpCancel: true,
			jumpCancelAttack: true,
			doubleJumpCancel: true,
			doubleJumpCancelAttack: true,
			airCancel: true,
			airCancelSpecial: true,
			mustCharge: true,
			xVelocityDecay: true,
			yVelocityDecay: true,
			xSpeedAccel: true,
			xSpeedAccelAir: true,
			xSpeedDecay: true,
			xSpeedDecayAir: true,
			conserveJumpConstant: true,
			invincible: true,
			superArmor: true,
			heavyArmor: true,
			launchResistance: true,
			air_ease: true,
			hit_ease: true,
			xSpeedCap: true,
			allowControl: true,
			allowControlGround: true,
			chargetime: true,
			chargetime_max: true,
			charge_retain: true,
			linkCharge: true,
			combo_max: true,
			forceComboContinue: true,
			forceUseAtMaxCharge: true,
			forceGrabbable: true,
			holdRepeat: true,
			rotate: true,
			stale: true,
			flip: true,
			canBeAbsorbed: true,
			canFallOff: true,
			canGrabInverseLedges: true,
			forceFallthrough: true,
			hitEffect: true,
			disableOnHit: true,
			maintainSpeed: true,
			jumpFrame: true,
			parentAttack: true,
			secondaryAttack: true,
			isHorizontalRecoveryMove: true,
			isRecoveryMove: true,
			isLongRangeMove: true,
			disableForCPU: true,
			cpuAttackQueue: true,
			facedLedgesOnly: true,
			chargeInAir: true,
			canUseInAir: true,
			allowJump: true,
			allowFastFall: true,
			allowRun: true,
			allowTurn: true,
			allowDoubleJump: true,
			allowFullInterrupt: true,
			linkFrames: true,
			isDisabled: true,
			enabled: true,
			disableMove: true,
			reenableEffect: true,
			reenableTimer: true,
			reenableTimerCount: true,
			disableJump: true,
			controlDirection: true,
			homingSpeed: true,
			chargeClick: true,
			lastUsed: true,
			lastUsed_previous: true,
			customChargeGlow: true,
			useChargeBar: true,
			lock_x_target: true,
			lock_y_target: true,
			ledgeFrame: true,
			ignorePlatformInfluence: true,
			IASA: true,
			grabBehind: true,
			attackBoxes: true,
			attackVoices: true,
			attackSounds: true
		};

		public static function transform(record:Object, actor:Object, statsName:String = null):Object
		{
			var projectile:*;
			var item:*;
			var itemName:*;
			var attackName:*;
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
					scrubProjectile(projectile);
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
			if (record.aData)
			{
				for (attackName in record.aData)
				{
					if (!record.aData[attackName] || !(record.aData[attackName] is Object))
					{
						continue;
					};
					scrubAttack(record.aData[attackName], String(attackName));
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
			var remap:Array;
			var bounceVal:Number;
			drop = [];
			remap = [];
			// 0.9b iData uses throwSpeed; beta ItemData declares tossSpeed.
			if (item["throwSpeed"] != null && item["tossSpeed"] == null)
			{
				item["tossSpeed"] = item["throwSpeed"];
				remap.push("throwSpeed:tossSpeed");
			};
			if (item["ricochet"] != null && (item["bounce"] == null || item["bounce"] === 0))
			{
				bounceVal = Number(item["ricochet"]);
				if (isNaN(bounceVal) || item["ricochet"] === true)
				{
					bounceVal = 4;
				};
				if (bounceVal > 0)
				{
					item["bounce"] = bounceVal;
					remap.push("ricochet:bounce");
				};
			};
			if ((item["midairPickup"] || item["autopickup"]) && !item["canPickup"])
			{
				item["canPickup"] = true;
				remap.push((item["midairPickup"] ? "midairPickup" : "autopickup") + ":canPickup");
			};
			if (item["ability"] != null)
			{
				if (String(item["ability"]).toLowerCase() == "attack" && item["canAttackWith"] == null)
				{
					item["canAttackWith"] = true;
					remap.push("ability:canAttackWith");
				};
			};
			if (item["isHeavy"] && item["canRunWith"] == null)
			{
				item["canRunWith"] = false;
				remap.push("isHeavy:canRunWith");
			};
			if (item["dieInAir"] && item["surviveDeathBounds"] == null)
			{
				item["surviveDeathBounds"] = false;
				remap.push("dieInAir:surviveDeathBounds");
			};
			if (item["affectsOwner"] != null && item["hurtByOwner"] == null)
			{
				item["hurtByOwner"] = Boolean(item["affectsOwner"]);
				remap.push("affectsOwner:hurtByOwner");
			};
			if (item["ownerCanAffect"] != null && item["hurtByOwner"] == null)
			{
				item["hurtByOwner"] = Boolean(item["ownerCanAffect"]);
				remap.push("ownerCanAffect:hurtByOwner");
			};
			if (item["consume"] && item["type"] == null)
			{
				item["type"] = "consumable";
				remap.push("consume:type");
			};
			if (item["attack_throw"] != null && item["attack_toss"] == null)
			{
				item["attack_toss"] = item["attack_throw"];
				remap.push("attack_throw:attack_toss");
			};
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
			logScrub("item scrub id=" + itemName, remap, drop);
		}

		private static function scrubProjectile(proj:Object):void
		{
			var key:*;
			var drop:Array;
			var id:String;
			drop = [];
			id = String(proj["statsName"] || proj["linkage_id"] || "proj");
			for (key in proj)
			{
				if (PROJECTILE_FIELDS[key])
				{
					continue;
				};
				if (String(key).indexOf("attack_") == 0)
				{
					continue;
				};
				drop.push(key);
				delete proj[key];
			};
			logScrub("proj scrub id=" + id, null, drop);
		}

		private static function scrubAttack(attack:Object, attackName:String):void
		{
			var key:*;
			var drop:Array;
			var name:String;
			drop = [];
			for (key in attack)
			{
				name = String(key);
				if (ATTACK_FIELDS[key])
				{
					continue;
				};
				if (name.match(/^attackVoice\d+_id$/) || name.match(/^attackSound\d+_id$/))
				{
					continue;
				};
				drop.push(key);
				delete attack[key];
			};
			logScrub("atk scrub id=" + attackName, null, drop);
		}

		private static function logScrub(prefix:String, remap:Array, drop:Array):void
		{
			if ((!remap || remap.length == 0) && (!drop || drop.length == 0))
			{
				return;
			};
			try
			{
				EngineRefs.gameLog("[v09b] " + prefix
					+ (remap && remap.length > 0 ? " remap=" + remap.join(",") : "")
					+ (drop && drop.length > 0 ? " drop=" + drop.join(",") : ""));
			}
			catch (err:*)
			{
			};
		}
	}
}
