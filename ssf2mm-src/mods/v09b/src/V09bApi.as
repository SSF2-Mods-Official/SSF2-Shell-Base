package
{
	import com.mcleodgaming.ssf2.api.SSF2API;
	import flash.display.DisplayObject;
	import flash.display.MovieClip;

	import ssf2mm.shared.EngineRefs;

	/**
	 * Class handed to a 0.9b file's initAPI (FMC's SSF2API9B role). Stubs that
	 * always forward owner-first calls land here. getCharacter / getProjectile
	 * return the engine InteractiveSprite, matching FMC Adapt.
	 */
	public class V09bApi
	{
		public static function isReady():Boolean
		{
			return SSF2API.isReady();
		}

		public static function getAPIVersion():String
		{
			try
			{
				if ("getAPIVersion" in SSF2API)
				{
					return String(SSF2API["getAPIVersion"]());
				};
			}
			catch (err:*)
			{
			};
			return "0.9b";
		}

		public static function signal(signal:int, data:Object = null):void
		{
			SSF2API.signal(signal, data);
		}

		public static function print(text:String):void
		{
			SSF2API.print(text);
		}

		public static function getObjectType(subject:*):String
		{
			var kind:String;
			if (subject is Object && ("getType" in subject))
			{
				kind = String((subject["getType"] as Function)());
				return kind.length > 4 ? kind.substr(4) : kind;
			};
			if (subject is String)
			{
				return "String";
			};
			if (subject is int)
			{
				return "int";
			};
			if (subject is Number)
			{
				return "Number";
			};
			if (subject is Boolean)
			{
				return "Boolean";
			};
			if (subject is Array)
			{
				return "Array";
			};
			if (subject is Object)
			{
				return "Object";
			};
			return null;
		}

		public static function getPlayer(subject:*):*
		{
			if (subject is MovieClip)
			{
				MovieClip(subject).stop();
			};
			return SSF2API.getPlayer(subject);
		}

		public static function getCharacter(subject:*):*
		{
			var found:*;
			// StageData.getPlayerByMC casts parent to MovieClip. A 0.9b clip whose
			// parent is a Loader (silver groundRef) throws #1034 every frame.
			found = characterByDisplay(subject);
			if (found)
			{
				return found;
			};
			try
			{
				return engineOf(SSF2API.getCharacter(subject));
			}
			catch (err:*)
			{
				return null;
			};
		}

		/** Walk parents and match a live character MC or Stance. Skips Loader casts. */
		public static function characterByDisplay(subject:*):*
		{
			var node:*;
			var list:Array;
			var i:int;
			var item:*;
			var api:*;
			var owner:*;
			if (!(subject is DisplayObject))
			{
				return null;
			};
			list = SSF2API.getCharacters();
			node = subject;
			while (node)
			{
				if (node is MovieClip && list)
				{
					i = 0;
					while (i < list.length)
					{
						item = list[i];
						api = item is V09bActor ? V09bActor(item).extAPI() : item;
						owner = spriteOf(api);
						if (owner && (owner.MC == node || owner.Stance == node))
						{
							return owner;
						};
						i++;
					};
				};
				node = node.parent;
			};
			return null;
		}

		/** Counts engine getProjectile calls. Those read clip.uid. The clip path must stay 0. */
		public static var s_projectileUid:int = 0;

		/**
		 * MovieClip path matches Projectile.MC / Stance on the live list.
		 * Engine getProjectile reads clip.uid first. The egg timeline has no uid trait,
		 * so that read is the cold resolve (2708ms on yoold_eggbomb_91, then 18ms and 12ms).
		 */
		public static function getProjectile(subject:*):*
		{
			var result:*;
			result = null;
			if (subject is MovieClip)
			{
				result = projectileByClip(MovieClip(subject), SSF2API.getProjectiles());
			};
			if (!result)
			{
				s_projectileUid++;
				result = engineOf(SSF2API.getProjectile(subject));
			};
			return result;
		}

		/** Live list entries are Ext instances. Match the engine sprite's MC. No .uid read. */
		public static function projectileByClip(mc:MovieClip, list:Array):*
		{
			var i:int;
			var item:*;
			var api:*;
			var owner:*;
			if (!mc || !list)
			{
				return null;
			};
			i = 0;
			while (i < list.length)
			{
				item = list[i];
				api = item is V09bActor ? V09bActor(item).extAPI() : item;
				owner = spriteOf(api);
				if (owner && (owner.MC == mc || owner.Stance == mc))
				{
					return owner;
				};
				i++;
			};
			return null;
		}

		public static function getItem(subject:*):*
		{
			return engineOf(SSF2API.getItem(subject));
		}

		public static function getEnemy(subject:*):*
		{
			return engineOf(SSF2API.getEnemy(subject));
		}

		/** Engine InteractiveSprite behind an Ext (FMC Adapt get* return). */
		public static function getCharacterEngine(subject:*):*
		{
			return engineOf(SSF2API.getCharacter(subject));
		}

		/** Engine sprite on an Ext or API wrapper. SandbagExt is sealed and has no owner. */
		private static function spriteOf(api:*):*
		{
			var inner:*;
			if (!api)
			{
				return null;
			};
			try
			{
				if (("$ext" in api) && api.$ext && ("getAPI" in api.$ext) && (api.$ext.getAPI is Function))
				{
					inner = api.$ext.getAPI();
					if (inner && ("owner" in inner))
					{
						return inner.owner;
					};
				};
			}
			catch (err:*)
			{
			};
			try
			{
				if ("owner" in api)
				{
					return api.owner;
				};
			}
			catch (err2:*)
			{
			};
			return null;
		}

		/** Ext → $ext.getAPI().owner / .owner (engine). Already-engine subjects pass through. */
		public static function engineOf(subject:*):*
		{
			var api:*;
			var owner:*;
			if (!subject)
			{
				return null;
			};
			if (subject is V09bActor)
			{
				api = V09bActor(subject).extAPI();
				owner = api ? api.owner : null;
				return owner ? owner : subject;
			};
			try
			{
				if (("$ext" in subject) && subject.$ext && ("getAPI" in subject.$ext) && (subject.$ext.getAPI is Function))
				{
					api = subject.$ext.getAPI();
					if (api && ("owner" in api) && api.owner)
					{
						return api.owner;
					};
				};
			}
			catch (err:*)
			{
			};
			try
			{
				if ("owner" in subject && subject.owner)
				{
					return subject.owner;
				};
			}
			catch (err2:*)
			{
			};
			return subject;
		}

		public static function getPlayers():Array
		{
			return SSF2API.getPlayers();
		}

		public static function getCharacters():Array
		{
			return SSF2API.getCharacters();
		}

		public static function getStage():*
		{
			return SSF2API.getStage();
		}

		public static function getCamBounds():*
		{
			return SSF2API.getCamBounds();
		}

		/** 0.9b timelines call SSF2API.getCamera(); Adapt name is the same on beta. */
		public static function getCamera():*
		{
			return SSF2API.getCamera();
		}

		public static function getDeathBounds():*
		{
			var st:* = SSF2API.getStage();
			if (st && ("getDeathBounds" in st) && st.getDeathBounds is Function)
			{
				return st.getDeathBounds();
			}
			return SSF2API.getDeathBounds();
		}

		public static function lightFlash(fade:Boolean = true):void
		{
			var cam:* = SSF2API.getCamera();
			if (cam && ("lightFlash" in cam) && cam.lightFlash is Function)
			{
				cam.lightFlash(fade);
				return;
			}
			SSF2API.lightFlash(fade);
		}

		public static function shakeCamera(num:int):void
		{
			var cam:* = SSF2API.getCamera();
			if (cam && ("shake" in cam) && cam.shake is Function)
			{
				cam.shake(num);
				return;
			}
			SSF2API.shakeCamera(num);
		}

		public static function playSound(linkage:*, vfx:Boolean = false):int
		{
			return SSF2API.playSound(linkage, vfx);
		}

		public static function stopSound(id:int):void
		{
			SSF2API.stopSound(id);
		}

		public static function matchGo():void
		{
			SSF2API.matchGo();
		}

		public static function matchGoComplete():void
		{
			SSF2API.matchGoComplete();
		}

		public static function random():Number
		{
			return SSF2API.random();
		}

		public static function randomInteger(min:int, max:int):int
		{
			return SSF2API.randomInteger(min, max);
		}

		public static function safeRandom():Number
		{
			return SSF2API.safeRandom();
		}

		public static function safeRandomInteger(min:int, max:int):int
		{
			return SSF2API.safeRandomInteger(min, max);
		}

		public static function fixBG():void
		{
			SSF2API.fixBG();
		}

		/** FMC SSF2API9B: owner-first. Null owner → stage bus. String-first keeps the updated stub's null path. */
		public static function addEventListener(owner:*, type:* = null, func:* = null, options:* = null):void
		{
			var branch:String;
			if (!isReady())
			{
				return;
			};
			if (owner is String)
			{
				branch = "str";
				SSF2API.addEventListener(String(owner), type as Function, func);
			}
			else if (owner)
			{
				branch = "own";
				owner.addEventListener(String(type), func as Function, options);
			}
			else
			{
				branch = "stage";
				SSF2API.addEventListener(String(type), func as Function, options);
			};
			try
			{
				EngineRefs.gameLog("[v09b] listen branch=" + branch + " type=" + String(type) + " owner=" + (owner ? typeof owner : "null"));
			}
			catch (logErr:*)
			{
			};
		}

		public static function hasEventListener(owner:*, type:*, func:* = null):Boolean
		{
			if (owner is String)
			{
				return SSF2API.hasEventListener(String(owner), type as Function);
			};
			if (owner)
			{
				return Boolean(owner.hasEventListener(String(type), func as Function));
			};
			return SSF2API.hasEventListener(String(type), func as Function);
		}

		public static function removeEventListener(owner:*, type:* = null, func:* = null):void
		{
			if (!isReady())
			{
				return;
			};
			if (owner is String)
			{
				SSF2API.removeEventListener(String(owner), type as Function);
				return;
			};
			if (owner)
			{
				owner.removeEventListener(String(type), func as Function);
			}
			else
			{
				SSF2API.removeEventListener(String(type), func as Function);
			};
		}

		public static function createTimer(owner:*, interval:* = null, repeats:* = null, func:* = null, options:* = null):void
		{
			var stage:*;
			if (!isReady())
			{
				return;
			};
			if (owner == null || owner is int || owner is Number)
			{
				stage = matchStage();
				if (!stage)
				{
					return;
				};
				if (owner == null)
				{
					stage.createTimer(int(interval), int(repeats), func as Function, options);
				}
				else
				{
					stage.createTimer(int(owner), int(interval), repeats as Function, func);
				};
				return;
			};
			owner.createTimer(int(interval), int(repeats), func as Function, options);
		}

		public static function destroyTimer(owner:*, func:* = null):void
		{
			var stage:*;
			if (!isReady())
			{
				return;
			};
			if (owner == null || owner is Function)
			{
				stage = matchStage();
				if (!stage)
				{
					return;
				};
				stage.destroyTimer(owner == null ? func as Function : owner as Function);
				return;
			};
			owner.destroyTimer(func as Function);
		}

		private static function matchStage():*
		{
			var game:*;
			try
			{
				game = EngineRefs.GameController;
				return game ? game.stageData : null;
			}
			catch (err:*)
			{
				return null;
			};
		}

		public static function attachEffect(id:*, options:Object = null):*
		{
			return SSF2API.attachEffect(id, options);
		}

		public static function attachEffectOverlay(id:*, options:Object = null):*
		{
			return SSF2API.attachEffectOverlay(id, options);
		}

		public static function calculateKnockback(kb:Number, power:Number, wdsk:Number, attackdamage:Number, victimdamage:Number, weight1:Number, charging:Boolean):Number
		{
			return SSF2API.calculateKnockback(kb, power, wdsk, attackdamage, victimdamage, weight1, charging);
		}

		public static function calculateChargeDamage(obj:Object):Number
		{
			return SSF2API.calculateChargeDamage(obj);
		}

		public static function getTimestamp():Date
		{
			return SSF2API.getTimestamp();
		}

		public static function isHazardsOn():Boolean
		{
			return SSF2API.isHazardsOn();
		}

		public static function spawnProjectile(projectile:Class, owner:* = null):*
		{
			return SSF2API.spawnProjectile(projectile, owner);
		}

		public static function spawnItem(item:Class):*
		{
			return SSF2API.spawnItem(item);
		}

		public static function spawnEnemy(enemy:*):*
		{
			return call("spawnEnemy", [enemy]);
		}

		public static function spawnCharacter(character:Class):*
		{
			return call("spawnCharacter", [character]);
		}

		public static function spawnAssist(cls:Class, owner:* = null):*
		{
			return call("spawnAssist", [cls, owner]);
		}

		public static function spawnPokemon(cls:Class, owner:* = null):*
		{
			return call("spawnPokemon", [cls, owner]);
		}

		public static function spawnPlatform(platform:Class, solidTerrain:Boolean = true):*
		{
			return call("spawnPlatform", [platform, solidTerrain]);
		}

		public static function spawnCollisionBoundary(collisionBoundary:Class):*
		{
			return call("spawnCollisionBoundary", [collisionBoundary]);
		}

		public static function getProjectiles():Array
		{
			return call("getProjectiles") as Array;
		}

		public static function getItems():Array
		{
			return call("getItems") as Array;
		}

		public static function getEnemies():Array
		{
			return call("getEnemies") as Array;
		}

		public static function getPlatforms(options:Object = null):Array
		{
			return call("getPlatforms", [options]) as Array;
		}

		public static function getPlatform(subject:*):*
		{
			return call("getPlatform", [subject]);
		}

		public static function getTarget(subject:*):*
		{
			return call("getTarget", [subject]);
		}

		public static function getTargets():Array
		{
			return call("getTargets") as Array;
		}

		public static function getCollisionBoundary(subject:*):*
		{
			return call("getCollisionBoundary", [subject]);
		}

		public static function hitTestGround(x:Number, y:Number, options:Object = null):*
		{
			return call("hitTestGround", [x, y, options]);
		}

		public static function hitTestGroundBetweenPoints(p1:*, p2:*, options:Object = null):*
		{
			return call("hitTestGroundBetweenPoints", [p1, p2, options]);
		}

		public static function getPlatformBetweenPoints(p1:*, p2:*, options:Object = null):*
		{
			return call("getPlatformBetweenPoints", [p1, p2, options]);
		}

		public static function hitboxTest(firstObject:*, firstObjectType:uint, secondObject:*, secondObjectType:uint):Array
		{
			return call("hitboxTest", [firstObject, firstObjectType, secondObject, secondObjectType]) as Array;
		}

		public static function generateItem(id:String, x:Number, y:Number, forceGenerate:Boolean = false):*
		{
			return call("generateItem", [id, x, y, forceGenerate]);
		}

		/** Alias some 0.9b packs use for generateItem. */
		public static function makeItem(id:String, x:Number, y:Number, forceGenerate:Boolean = false):*
		{
			return generateItem(id, x, y, forceGenerate);
		}

		public static function playMusic(linkage:String, loop:int = 0):void
		{
			call("playMusic", [linkage, loop]);
		}

		public static function stopMusic():void
		{
			call("stopMusic");
		}

		public static function getCurrentMusicInfo():Object
		{
			return call("getCurrentMusicInfo") as Object;
		}

		public static function getElapsedFrames():int
		{
			return int(call("getElapsedFrames"));
		}

		public static function getCharacterStats(statsName:String):Object
		{
			return call("getCharacterStats", [statsName]) as Object;
		}

		public static function getMCByLinkageName(linkage:String):MovieClip
		{
			return call("getMCByLinkageName", [linkage]) as MovieClip;
		}

		public static function getCostumeData(statsName:String, team:int, num:int = -1):Object
		{
			return call("getCostumeData", [statsName, team, num]) as Object;
		}

		public static function getMetalCostume(statsName:String):Object
		{
			return call("getMetalCostume", [statsName]) as Object;
		}

		public static function setCamStageFocus(length:int):void
		{
			call("setCamStageFocus", [length]);
		}

		public static function removeCamStageFocus():void
		{
			call("removeCamStageFocus");
		}

		public static function addTimedCameraTarget(subject:*, length:int):void
		{
			call("addTimedCameraTarget", [subject, length]);
		}

		public static function removeTimedCameraTarget(subject:*):void
		{
			call("removeTimedCameraTarget", [subject]);
		}

		public static function calculateSelfHitStun(selfHitStun:Number, damage:Number):Number
		{
			return Number(call("calculateSelfHitStun", [selfHitStun, damage]));
		}

		public static function calculateKnockbackVelocity(knockback:Number):Number
		{
			return Number(call("calculateKnockbackVelocity", [knockback]));
		}

		public static function getUID():int
		{
			return int(call("getUID"));
		}

		public static function generateUID():int
		{
			return int(call("generateUID"));
		}

		public static function getProp(prop:String):*
		{
			var stage:*;
			var result:*;
			result = call("getProp", [prop]);
			if (result != null)
			{
				return result;
			};
			stage = getStage();
			if (stage && ("getProp" in stage))
			{
				return stage.getProp(prop);
			};
			return null;
		}

		public static function isGameStarted():Boolean
		{
			return Boolean(call("isGameStarted"));
		}

		public static function isGameEnded():Boolean
		{
			return Boolean(call("isGameEnded"));
		}

		public static function isDebug():Boolean
		{
			return Boolean(call("isDebug"));
		}

		public static function isFSCutscenePlaying():Boolean
		{
			return Boolean(call("isFSCutscenePlaying"));
		}

		public static function getGameSettings():Object
		{
			return call("getGameSettings") as Object;
		}

		public static function getMatchSettings():Object
		{
			return call("getMatchSettings") as Object;
		}

		public static function getQualitySettings():Object
		{
			return call("getQualitySettings") as Object;
		}

		public static function getWinners():Array
		{
			return call("getWinners") as Array;
		}

		public static function getLosers():Array
		{
			return call("getLosers") as Array;
		}

		public static function getRandomAssist():Class
		{
			return call("getRandomAssist") as Class;
		}

		public static function getRandomPokemon():Class
		{
			return call("getRandomPokemon") as Class;
		}

		public static function currentActiveFinalSmash():*
		{
			return call("currentActiveFinalSmash");
		}

		public static function getSmashBallInstance():*
		{
			return call("getSmashBallInstance");
		}

		public static function freezeInputs(frozenStatus:Boolean):void
		{
			call("freezeInputs", [frozenStatus]);
		}

		public static function endGame(options:Object = null):void
		{
			call("endGame", [options]);
		}

		public static function getGameTimer():*
		{
			return call("getGameTimer");
		}

		public static function getGlobalVar(name:String):*
		{
			return call("getGlobalVar", [name]);
		}

		public static function setGlobalVar(name:String, value:*):void
		{
			call("setGlobalVar", [name, value]);
		}

		public static function setColorFilters(mc:*, filters:*):void
		{
			call("setColorFilters", [mc, filters]);
		}

		/** Safe forward: missing engine method logs once-style and returns null. */
		private static function call(name:String, args:Array = null):*
		{
			var fn:*;
			try
			{
				fn = SSF2API[name];
				if (fn == null)
				{
					EngineRefs.gameLog("[v09b] api miss name=" + name);
					return null;
				};
				return fn.apply(null, args);
			}
			catch (err:*)
			{
				try
				{
					EngineRefs.gameLog("[v09b] api err name=" + name + " " + String(err));
				}
				catch (logErr:*)
				{
				};
				return null;
			};
		}
	}
}
