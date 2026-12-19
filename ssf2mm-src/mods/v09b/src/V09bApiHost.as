package
{

	import ssf2mm.shared.EngineRefs;

	/**
	 * Instance handed to a 0.9b file's initAPI. The character stub stores this as
	 * m_api and calls instance methods. A Class reference from another SWF does
	 * not reliably bind static Adapt methods (4-arg addEventListener → #1063
	 * before the body runs). FMC's updated stub null-splits here too.
	 */
	public class V09bApiHost
	{
		private static var s_host:V09bApiHost;

		public static function instance():V09bApiHost
		{
			if (!s_host)
			{
				s_host = new V09bApiHost();
			};
			return s_host;
		}

		public function isReady():Boolean
		{
			return V09bApi.isReady();
		}

		public function signal(signal:int, data:Object = null):void
		{
			V09bApi.signal(signal, data);
		}

		public function print(text:String):void
		{
			V09bApi.print(text);
		}

		public function getObjectType(subject:*):String
		{
			return V09bApi.getObjectType(subject);
		}

		public function getPlayer(subject:*):*
		{
			return V09bApi.getPlayer(subject);
		}

		public function getCharacter(subject:*):*
		{
			return V09bApi.getCharacter(subject);
		}

		public function getCharacter9B(subject:*):*
		{
			return V09bApi.getCharacter(subject);
		}

		public function getProjectile(subject:*):*
		{
			return V09bApi.getProjectile(subject);
		}

		public function getProjectile9B(subject:*):*
		{
			return V09bApi.getProjectile(subject);
		}

		public function getItem(subject:*):*
		{
			return V09bApi.getItem(subject);
		}

		public function getItem9B(subject:*):*
		{
			return V09bApi.getItem(subject);
		}

		public function getEnemy(subject:*):*
		{
			return V09bApi.getEnemy(subject);
		}

		public function getEnemy9B(subject:*):*
		{
			return V09bApi.getEnemy(subject);
		}

		public function is9B():Boolean
		{
			return true;
		}

		public function getAPIVersion():String
		{
			return V09bApi.getAPIVersion();
		}

		public function getPlayers():Array
		{
			return V09bApi.getPlayers();
		}

		public function getCharacters():Array
		{
			return V09bApi.getCharacters();
		}

		public function getStage():*
		{
			return V09bApi.getStage();
		}

		public function getCamBounds():*
		{
			return V09bApi.getCamBounds();
		}

		public function getCamera():*
		{
			return V09bApi.getCamera();
		}

		public function getDeathBounds():*
		{
			return V09bApi.getDeathBounds();
		}

		public function lightFlash(fade:Boolean = true):void
		{
			V09bApi.lightFlash(fade);
		}

		public function shakeCamera(num:int):void
		{
			V09bApi.shakeCamera(num);
		}

		public function playSound(linkage:*, vfx:Boolean = false):int
		{
			return V09bApi.playSound(linkage, vfx);
		}

		public function stopSound(id:int):void
		{
			V09bApi.stopSound(id);
		}

		public function matchGo():void
		{
			V09bApi.matchGo();
		}

		public function matchGoComplete():void
		{
			V09bApi.matchGoComplete();
		}

		public function random():Number
		{
			return V09bApi.random();
		}

		public function randomInteger(min:int, max:int):int
		{
			return V09bApi.randomInteger(min, max);
		}

		public function safeRandom():Number
		{
			return V09bApi.safeRandom();
		}

		public function safeRandomInteger(min:int, max:int):int
		{
			return V09bApi.safeRandomInteger(min, max);
		}

		public function fixBG():void
		{
			V09bApi.fixBG();
		}

		/**
		 * FMC "SSF2API update for 9b" shape: null owner → stage bus (3-arg);
		 * else owner.addEventListener directly (never re-enter Adapt).
		 */
		public function addEventListener(owner:*, type:* = null, func:* = null, options:* = null):void
		{
			if (!isReady())
			{
				return;
			};
			if (owner == null || owner is String)
			{
				V09bApi.addEventListener(owner, type, func, options);
			}
			else
			{
				owner.addEventListener(type, func, options);
			};
		}

		public function hasEventListener(owner:*, type:* = null, func:* = null):Boolean
		{
			return V09bApi.hasEventListener(owner, type, func);
		}

		public function removeEventListener(owner:*, type:* = null, func:* = null):void
		{
			if (!isReady())
			{
				return;
			};
			if (owner == null)
			{
				V09bApi.removeEventListener(null, type, func);
			}
			else
			{
				owner.removeEventListener(type, func);
			};
		}

		public function createTimer(owner:*, interval:* = null, repeats:* = null, func:* = null, options:* = null):void
		{
			if (!isReady())
			{
				return;
			};
			if (owner == null)
			{
				V09bApi.createTimer(null, interval, repeats, func, options);
			}
			else
			{
				owner.createTimer(interval, repeats, func, options);
			};
		}

		public function destroyTimer(owner:*, func:* = null):void
		{
			if (!isReady())
			{
				return;
			};
			if (owner == null)
			{
				V09bApi.destroyTimer(null, func);
			}
			else
			{
				owner.destroyTimer(func);
			};
		}

		public function attachEffect(id:*, options:Object = null):*
		{
			return V09bApi.attachEffect(id, options);
		}

		public function attachEffectOverlay(id:*, options:Object = null):*
		{
			return V09bApi.attachEffectOverlay(id, options);
		}

		public function calculateKnockback(kb:Number, power:Number, wdsk:Number, attackdamage:Number, victimdamage:Number, weight1:Number, charging:Boolean):Number
		{
			return V09bApi.calculateKnockback(kb, power, wdsk, attackdamage, victimdamage, weight1, charging);
		}

		public function calculateChargeDamage(obj:Object):Number
		{
			return V09bApi.calculateChargeDamage(obj);
		}

		public function getTimestamp():Date
		{
			return V09bApi.getTimestamp();
		}

		public function isHazardsOn():Boolean
		{
			return V09bApi.isHazardsOn();
		}

		public function spawnProjectile(projectile:Class, owner:* = null):*
		{
			return V09bApi.spawnProjectile(projectile, owner);
		}

		public function spawnItem(item:Class):*
		{
			return V09bApi.spawnItem(item);
		}

		public function setStageFocus(id:int):void
		{
			var stage:*;
			stage = V09bApi.getStage();
			if (stage && ("setStageFocus" in stage))
			{
				stage.setStageFocus(id);
			};
		}

		public function removeStageFocus():void
		{
			var stage:*;
			stage = V09bApi.getStage();
			if (stage && ("removeStageFocus" in stage))
			{
				stage.removeStageFocus();
			};
		}

		public function spawnEnemy(enemy:*):*
		{
			return V09bApi.spawnEnemy(enemy);
		}

		public function spawnCharacter(character:Class):*
		{
			return V09bApi.spawnCharacter(character);
		}

		public function spawnAssist(cls:Class, owner:* = null):*
		{
			return V09bApi.spawnAssist(cls, owner);
		}

		public function spawnPokemon(cls:Class, owner:* = null):*
		{
			return V09bApi.spawnPokemon(cls, owner);
		}

		public function spawnPlatform(platform:Class, solidTerrain:Boolean = true):*
		{
			return V09bApi.spawnPlatform(platform, solidTerrain);
		}

		public function spawnCollisionBoundary(collisionBoundary:Class):*
		{
			return V09bApi.spawnCollisionBoundary(collisionBoundary);
		}

		public function getProjectiles():Array
		{
			return V09bApi.getProjectiles();
		}

		public function getItems():Array
		{
			return V09bApi.getItems();
		}

		public function getEnemies():Array
		{
			return V09bApi.getEnemies();
		}

		public function getPlatforms(options:Object = null):Array
		{
			return V09bApi.getPlatforms(options);
		}

		public function getPlatform(subject:*):*
		{
			return V09bApi.getPlatform(subject);
		}

		public function getTarget(subject:*):*
		{
			return V09bApi.getTarget(subject);
		}

		public function getTargets():Array
		{
			return V09bApi.getTargets();
		}

		public function getCollisionBoundary(subject:*):*
		{
			return V09bApi.getCollisionBoundary(subject);
		}

		public function hitTestGround(x:Number, y:Number, options:Object = null):*
		{
			return V09bApi.hitTestGround(x, y, options);
		}

		public function hitTestGroundBetweenPoints(p1:*, p2:*, options:Object = null):*
		{
			return V09bApi.hitTestGroundBetweenPoints(p1, p2, options);
		}

		public function getPlatformBetweenPoints(p1:*, p2:*, options:Object = null):*
		{
			return V09bApi.getPlatformBetweenPoints(p1, p2, options);
		}

		public function hitboxTest(firstObject:*, firstObjectType:uint, secondObject:*, secondObjectType:uint):Array
		{
			return V09bApi.hitboxTest(firstObject, firstObjectType, secondObject, secondObjectType);
		}

		public function generateItem(id:String, x:Number, y:Number, forceGenerate:Boolean = false):*
		{
			return V09bApi.generateItem(id, x, y, forceGenerate);
		}

		public function makeItem(id:String, x:Number, y:Number, forceGenerate:Boolean = false):*
		{
			return V09bApi.makeItem(id, x, y, forceGenerate);
		}

		public function playMusic(linkage:String, loop:int = 0):void
		{
			V09bApi.playMusic(linkage, loop);
		}

		public function stopMusic():void
		{
			V09bApi.stopMusic();
		}

		public function getCurrentMusicInfo():Object
		{
			return V09bApi.getCurrentMusicInfo();
		}

		public function getElapsedFrames():int
		{
			return V09bApi.getElapsedFrames();
		}

		public function getCharacterStats(statsName:String):Object
		{
			return V09bApi.getCharacterStats(statsName);
		}

		public function getMCByLinkageName(linkage:String):*
		{
			return V09bApi.getMCByLinkageName(linkage);
		}

		public function getCostumeData(statsName:String, team:int, num:int = -1):Object
		{
			return V09bApi.getCostumeData(statsName, team, num);
		}

		public function getMetalCostume(statsName:String):Object
		{
			return V09bApi.getMetalCostume(statsName);
		}

		public function setCamStageFocus(length:int):void
		{
			V09bApi.setCamStageFocus(length);
		}

		public function removeCamStageFocus():void
		{
			V09bApi.removeCamStageFocus();
		}

		public function addTimedCameraTarget(subject:*, length:int):void
		{
			V09bApi.addTimedCameraTarget(subject, length);
		}

		public function removeTimedCameraTarget(subject:*):void
		{
			V09bApi.removeTimedCameraTarget(subject);
		}

		public function calculateSelfHitStun(selfHitStun:Number, damage:Number):Number
		{
			return V09bApi.calculateSelfHitStun(selfHitStun, damage);
		}

		public function calculateKnockbackVelocity(knockback:Number):Number
		{
			return V09bApi.calculateKnockbackVelocity(knockback);
		}

		public function getUID():int
		{
			return V09bApi.getUID();
		}

		public function generateUID():int
		{
			return V09bApi.generateUID();
		}

		public function getProp(prop:String):*
		{
			return V09bApi.getProp(prop);
		}

		public function isGameStarted():Boolean
		{
			return V09bApi.isGameStarted();
		}

		public function isGameEnded():Boolean
		{
			return V09bApi.isGameEnded();
		}

		public function isDebug():Boolean
		{
			return V09bApi.isDebug();
		}

		public function isFSCutscenePlaying():Boolean
		{
			return V09bApi.isFSCutscenePlaying();
		}

		public function getGameSettings():Object
		{
			return V09bApi.getGameSettings();
		}

		public function getMatchSettings():Object
		{
			return V09bApi.getMatchSettings();
		}

		public function getQualitySettings():Object
		{
			return V09bApi.getQualitySettings();
		}

		public function getWinners():Array
		{
			return V09bApi.getWinners();
		}

		public function getLosers():Array
		{
			return V09bApi.getLosers();
		}

		public function getRandomAssist():Class
		{
			return V09bApi.getRandomAssist();
		}

		public function getRandomPokemon():Class
		{
			return V09bApi.getRandomPokemon();
		}

		public function currentActiveFinalSmash():*
		{
			return V09bApi.currentActiveFinalSmash();
		}

		public function getSmashBallInstance():*
		{
			return V09bApi.getSmashBallInstance();
		}

		public function freezeInputs(frozenStatus:Boolean):void
		{
			V09bApi.freezeInputs(frozenStatus);
		}

		public function endGame(options:Object = null):void
		{
			V09bApi.endGame(options);
		}

		public function getGameTimer():*
		{
			return V09bApi.getGameTimer();
		}

		public function getGlobalVar(name:String):*
		{
			return V09bApi.getGlobalVar(name);
		}

		public function setGlobalVar(name:String, value:*):void
		{
			V09bApi.setGlobalVar(name, value);
		}

		public function setColorFilters(mc:*, filters:*):void
		{
			V09bApi.setColorFilters(mc, filters);
		}
	}
}
