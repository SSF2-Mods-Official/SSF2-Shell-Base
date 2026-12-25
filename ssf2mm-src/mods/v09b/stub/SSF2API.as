package
{
	import flash.display.DisplayObject;
	import flash.display.MovieClip;
	import flash.utils.getDefinitionByName;

	/**
	 * Default-package alias for 0.9b timeline Multinames that use bare SSF2API.
	 * Forwards to engine com.mcleodgaming.ssf2.api.SSF2API via getDefinitionByName
	 * so this stub SWF never imports `com` (Loader would #1065 Variable com).
	 */
	public class SSF2API
	{
		private static var s_eng:* = null;
		private static var s_host:* = null;

		public static function setEngineApi(engCls:*):void
		{
			if (engCls)
			{
				s_eng = engCls;
			};
		}

		private static function eng():*
		{
			if (s_eng)
			{
				return s_eng;
			};
			try
			{
				var cls:* = getDefinitionByName("com.mcleodgaming.ssf2.api.SSF2API");
				if (cls)
				{
					s_eng = cls;
					return cls;
				};
			}
			catch (_:*)
			{
			};
			return s_host;
		}

		public static function init(param1:*):Class
		{
			if (param1)
			{
				s_host = param1;
			};
			try
			{
				var pkg:* = getDefinitionByName("com.mcleodgaming.ssf2api.core.SSF2API");
				if (pkg && ("init" in pkg))
				{
					pkg["init"](param1);
				};
			}
			catch (_:*)
			{
			};
			return SSF2API;
		}

		public static function isReady():Boolean
		{
			return Boolean(eng()["isReady"]());
		}

		public static function getCamera():*
		{
			return eng()["getCamera"]();
		}

		private static function spriteOf(api:*):*
		{
			if (!api)
			{
				return null;
			};
			try
			{
				if ("owner" in api)
				{
					return api.owner;
				};
			}
			catch (err:*)
			{
			};
			return null;
		}

		private static function engineOf(subject:*):*
		{
			var api:*;
			var owner:*;
			if (!subject)
			{
				return null;
			};
			try
			{
				if ("$ext" in subject && subject.$ext && ("getAPI" in subject.$ext))
				{
					api = subject.$ext.getAPI();
					owner = spriteOf(api);
					if (owner)
					{
						return owner;
					};
				};
				if ("owner" in subject && subject.owner)
				{
					return subject.owner;
				};
			}
			catch (err:*)
			{
			};
			return subject;
		}

		private static function characterByDisplay(subject:*):*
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
			list = eng()["getCharacters"]() as Array;
			node = subject;
			while (node)
			{
				if (node is MovieClip && list)
				{
					for (i = 0; i < list.length; i++)
					{
						item = list[i];
						try
						{
							api = (item && ("$ext" in item) && item.$ext && ("getAPI" in item.$ext)) ? item.$ext.getAPI() : item;
						}
						catch (extErr:*)
						{
							api = item;
						};
						owner = spriteOf(api);
						if (owner && (owner.MC == node || owner.Stance == node))
						{
							return owner;
						};
					};
				};
				node = node.parent;
			};
			return null;
		}

		private static function projectileByClip(mc:MovieClip, list:Array):*
		{
			var i:int;
			var item:*;
			var api:*;
			var owner:*;
			if (!mc || !list)
			{
				return null;
			};
			for (i = 0; i < list.length; i++)
			{
				item = list[i];
				try
				{
					api = (item && ("$ext" in item) && item.$ext && ("getAPI" in item.$ext)) ? item.$ext.getAPI() : item;
				}
				catch (extErr:*)
				{
					api = item;
				};
				owner = spriteOf(api);
				if (owner && (owner.MC == mc || owner.Stance == mc))
				{
					return owner;
				};
			};
			return null;
		}

		public static function getObjectType(subject:*):String
		{
			if (!subject)
			{
				return null;
			};
			try
			{
				if ("getType" in subject)
				{
					return String(subject.getType());
				};
			}
			catch (err:*)
			{
			};
			return null;
		}

		public static function getCharacter(subject:*):*
		{
			if (s_host && ("getCharacter" in s_host))
			{
				try
				{
					var hosted:* = s_host.getCharacter(subject);
					if (hosted)
					{
						return hosted;
					};
				}
				catch (hostErr:*)
				{
				};
			};
			var found:* = characterByDisplay(subject);
			if (found)
			{
				return found;
			};
			try
			{
				return engineOf(eng()["getCharacter"](subject));
			}
			catch (err:*)
			{
				return null;
			};
		}

		public static function getPlayer(subject:*):*
		{
			if (subject is MovieClip)
			{
				MovieClip(subject).stop();
			};
			return eng()["getPlayer"](subject);
		}

		public static function getProjectile(subject:*):*
		{
			if (s_host && ("getProjectile" in s_host))
			{
				try
				{
					var hosted:* = s_host.getProjectile(subject);
					if (hosted)
					{
						return hosted;
					};
				}
				catch (hostErr:*)
				{
				};
			};
			var result:* = null;
			if (subject is MovieClip)
			{
				result = projectileByClip(MovieClip(subject), eng()["getProjectiles"]() as Array);
			};
			if (!result)
			{
				result = engineOf(eng()["getProjectile"](subject));
			};
			return result;
		}

		public static function getItem(subject:*):*
		{
			if (s_host && ("getItem" in s_host))
			{
				try
				{
					var hosted:* = s_host.getItem(subject);
					if (hosted)
					{
						return hosted;
					};
				}
				catch (hostErr:*)
				{
				};
			};
			return engineOf(eng()["getItem"](subject));
		}

		public static function getEnemy(subject:*):*
		{
			return engineOf(eng()["getEnemy"](subject));
		}

		public static function getStage():*
		{
			return eng()["getStage"]();
		}

		public static function getCamBounds():*
		{
			return eng()["getCamBounds"]();
		}

		public static function getDeathBounds():*
		{
			return eng()["getDeathBounds"]();
		}

		public static function getPlayers():Array
		{
			return eng()["getPlayers"]() as Array;
		}

		public static function getCharacters():Array
		{
			return eng()["getCharacters"]() as Array;
		}

		public static function playSound(linkage:*, vfx:Boolean = false):int
		{
			return int(eng()["playSound"](linkage, vfx));
		}

		public static function stopSound(id:int):void
		{
			eng()["stopSound"](id);
		}

		public static function shakeCamera(num:int):void
		{
			eng()["shakeCamera"](num);
		}

		public static function lightFlash(fade:Boolean = true):void
		{
			eng()["lightFlash"](fade);
		}

		public static function matchGo():void
		{
			eng()["matchGo"]();
		}

		public static function matchGoComplete():void
		{
			eng()["matchGoComplete"]();
		}

		public static function random():Number
		{
			return Number(eng()["random"]());
		}

		public static function randomInteger(min:int, max:int):int
		{
			return int(eng()["randomInteger"](min, max));
		}

		public static function safeRandom():Number
		{
			return Number(eng()["safeRandom"]());
		}

		public static function safeRandomInteger(min:int, max:int):int
		{
			return int(eng()["safeRandomInteger"](min, max));
		}

		public static function fixBG():void
		{
			eng()["fixBG"]();
		}

		public static function signal(sig:int, data:Object = null):void
		{
			eng()["signal"](sig, data);
		}

		public static function print(text:String):void
		{
			eng()["print"](text);
		}

		/** FMC 9b shape: null owner → stage bus; else owner.addEventListener. */
		public static function addEventListener(owner:*, type:* = null, func:* = null, options:* = null):void
		{
			var API:*;
			if (!isReady())
			{
				return;
			};
			API = eng();
			if (owner is String)
			{
				API["addEventListener"](String(owner), type as Function, func);
				return;
			};
			if (owner)
			{
				owner.addEventListener(String(type), func as Function, options);
				return;
			};
			API["addEventListener"](String(type), func as Function, options);
		}

		public static function removeEventListener(owner:*, type:* = null, func:* = null):void
		{
			var API:*;
			if (!isReady())
			{
				return;
			};
			API = eng();
			if (owner is String)
			{
				API["removeEventListener"](String(owner), type as Function);
				return;
			};
			if (owner)
			{
				owner.removeEventListener(String(type), func as Function);
				return;
			};
			API["removeEventListener"](String(type), func as Function);
		}

		public static function hasEventListener(owner:*, type:* = null, func:* = null):Boolean
		{
			var API:* = eng();
			if (owner is String)
			{
				return Boolean(API["hasEventListener"](String(owner), type as Function));
			};
			if (owner)
			{
				return Boolean(owner.hasEventListener(String(type), func as Function));
			};
			return Boolean(API["hasEventListener"](String(type), func as Function));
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
				stage = eng()["getStage"]();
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
				stage = eng()["getStage"]();
				if (!stage)
				{
					return;
				};
				stage.destroyTimer(owner is Function ? owner as Function : func as Function);
				return;
			};
			if (func == null)
			{
				return;
			};
			try
			{
				owner.destroyTimer(func as Function);
			}
			catch (err:*)
			{
			};
		}

		public static function attachEffect(id:*, options:Object = null):*
		{
			return eng()["attachEffect"](id, options);
		}

		public static function attachEffectOverlay(id:*, options:Object = null):*
		{
			return eng()["attachEffectOverlay"](id, options);
		}

		public static function getProjectiles():Array
		{
			return eng()["getProjectiles"]() as Array;
		}

		public static function getItems():Array
		{
			return eng()["getItems"]() as Array;
		}

		public static function getEnemies():Array
		{
			return eng()["getEnemies"]() as Array;
		}

		public static function getPlatforms(options:Object = null):Array
		{
			return eng()["getPlatforms"](options) as Array;
		}

		public static function getTargets():Array
		{
			return eng()["getTargets"]() as Array;
		}

		public static function hitTestGround(x:Number, y:Number, options:Object = null):*
		{
			return eng()["hitTestGround"](x, y, options);
		}

		public static function hitTestGroundBetweenPoints(p1:*, p2:*, options:Object = null):*
		{
			return eng()["hitTestGroundBetweenPoints"](p1, p2, options);
		}

		public static function hitboxTest(firstObject:*, firstObjectType:uint, secondObject:*, secondObjectType:uint):Array
		{
			return eng()["hitboxTest"](firstObject, firstObjectType, secondObject, secondObjectType) as Array;
		}

		public static function generateItem(id:String, x:Number, y:Number, forceGenerate:Boolean = false):*
		{
			return eng()["generateItem"](id, x, y, forceGenerate);
		}

		public static function makeItem(id:String, x:Number, y:Number, forceGenerate:Boolean = false):*
		{
			return generateItem(id, x, y, forceGenerate);
		}

		public static function spawnProjectile(projectile:Class, owner:* = null):*
		{
			return eng()["spawnProjectile"](projectile, owner);
		}

		public static function spawnItem(item:Class):*
		{
			return eng()["spawnItem"](item);
		}

		public static function spawnEnemy(enemy:*):*
		{
			return eng()["spawnEnemy"](enemy);
		}

		public static function spawnCharacter(character:Class):*
		{
			return eng()["spawnCharacter"](character);
		}

		public static function playMusic(linkage:String, loop:int = 0):void
		{
			eng()["playMusic"](linkage, loop);
		}

		public static function stopMusic():void
		{
			eng()["stopMusic"]();
		}

		public static function getCurrentMusicInfo():Object
		{
			return eng()["getCurrentMusicInfo"]() as Object;
		}

		public static function getElapsedFrames():int
		{
			return int(eng()["getElapsedFrames"]());
		}

		public static function getCharacterStats(statsName:String):Object
		{
			return eng()["getCharacterStats"](statsName) as Object;
		}

		public static function getMCByLinkageName(linkage:String):*
		{
			return eng()["getMCByLinkageName"](linkage);
		}

		public static function isHazardsOn():Boolean
		{
			return Boolean(eng()["isHazardsOn"]());
		}

		public static function calculateKnockback(kb:Number, power:Number, wdsk:Number, attackdamage:Number, victimdamage:Number, weight1:Number, charging:Boolean):Number
		{
			return Number(eng()["calculateKnockback"](kb, power, wdsk, attackdamage, victimdamage, weight1, charging));
		}

		public static function calculateChargeDamage(obj:Object):Number
		{
			return Number(eng()["calculateChargeDamage"](obj));
		}

		public static function getTimestamp():Date
		{
			return eng()["getTimestamp"]() as Date;
		}

		public static function setCamStageFocus(length:int):void
		{
			eng()["setCamStageFocus"](length);
		}

		public static function removeCamStageFocus():void
		{
			eng()["removeCamStageFocus"]();
		}

		public static function spawnAssist(cls:Class, owner:* = null):*
		{
			return eng()["spawnAssist"](cls, owner);
		}

		public static function spawnPokemon(cls:Class, owner:* = null):*
		{
			return eng()["spawnPokemon"](cls, owner);
		}

		public static function spawnPlatform(platform:Class, solidTerrain:Boolean = true):*
		{
			return eng()["spawnPlatform"](platform, solidTerrain);
		}

		public static function spawnCollisionBoundary(collisionBoundary:Class):*
		{
			return eng()["spawnCollisionBoundary"](collisionBoundary);
		}

		public static function getPlatform(subject:*):*
		{
			return eng()["getPlatform"](subject);
		}

		public static function getTarget(subject:*):*
		{
			return eng()["getTarget"](subject);
		}

		public static function getCollisionBoundary(subject:*):*
		{
			return eng()["getCollisionBoundary"](subject);
		}

		public static function getPlatformBetweenPoints(p1:*, p2:*, options:Object = null):*
		{
			return eng()["getPlatformBetweenPoints"](p1, p2, options);
		}

		public static function getCostumeData(statsName:String, team:int, num:int = -1):Object
		{
			return eng()["getCostumeData"](statsName, team, num) as Object;
		}

		public static function getMetalCostume(statsName:String):Object
		{
			return eng()["getMetalCostume"](statsName) as Object;
		}

		public static function addTimedCameraTarget(subject:*, length:int):void
		{
			eng()["addTimedCameraTarget"](subject, length);
		}

		public static function removeTimedCameraTarget(subject:*):void
		{
			eng()["removeTimedCameraTarget"](subject);
		}

		public static function calculateSelfHitStun(selfHitStun:Number, damage:Number):Number
		{
			return Number(eng()["calculateSelfHitStun"](selfHitStun, damage));
		}

		public static function calculateKnockbackVelocity(knockback:Number):Number
		{
			return Number(eng()["calculateKnockbackVelocity"](knockback));
		}

		public static function getUID():int
		{
			return int(eng()["getUID"]());
		}

		public static function generateUID():int
		{
			return int(eng()["generateUID"]());
		}

		public static function isGameStarted():Boolean
		{
			return Boolean(eng()["isGameStarted"]());
		}

		public static function isGameEnded():Boolean
		{
			return Boolean(eng()["isGameEnded"]());
		}

		public static function isDebug():Boolean
		{
			return Boolean(eng()["isDebug"]());
		}

		public static function isFSCutscenePlaying():Boolean
		{
			return Boolean(eng()["isFSCutscenePlaying"]());
		}

		public static function getGameSettings():Object
		{
			return eng()["getGameSettings"]() as Object;
		}

		public static function getMatchSettings():Object
		{
			return eng()["getMatchSettings"]() as Object;
		}

		public static function getQualitySettings():Object
		{
			return eng()["getQualitySettings"]() as Object;
		}

		public static function getWinners():Array
		{
			return eng()["getWinners"]() as Array;
		}

		public static function getLosers():Array
		{
			return eng()["getLosers"]() as Array;
		}

		public static function getRandomAssist():Class
		{
			return eng()["getRandomAssist"]() as Class;
		}

		public static function getRandomPokemon():Class
		{
			return eng()["getRandomPokemon"]() as Class;
		}

		public static function currentActiveFinalSmash():*
		{
			return eng()["currentActiveFinalSmash"]();
		}

		public static function getSmashBallInstance():*
		{
			return eng()["getSmashBallInstance"]();
		}

		public static function freezeInputs(frozenStatus:Boolean):void
		{
			eng()["freezeInputs"](frozenStatus);
		}

		public static function endGame(options:Object = null):void
		{
			eng()["endGame"](options);
		}

		public static function getGameTimer():*
		{
			return eng()["getGameTimer"]();
		}

		public static function getGlobalVar(name:String):*
		{
			return eng()["getGlobalVar"](name);
		}

		public static function setGlobalVar(name:String, value:*):void
		{
			eng()["setGlobalVar"](name, value);
		}

		public static function setColorFilters(mc:*, filters:*):void
		{
			eng()["setColorFilters"](mc, filters);
		}

		public static function getProp(prop:String):*
		{
			var API:* = eng();
			var stage:*;
			if ("getProp" in API)
			{
				return API["getProp"](prop);
			};
			stage = API["getStage"]();
			if (stage && ("getProp" in stage))
			{
				return stage.getProp(prop);
			};
			return null;
		}
	}
}
