package
{
	import com.mcleodgaming.ssf2.api.SSF2API;
	import flash.display.MovieClip;

	import ssf2mm.shared.EngineRefs;

	/**
	 * Class handed to a 0.9b file's initAPI. The file's own SSF2API stub stores
	 * this class and calls it. Older stubs already split a null owner off the
	 * arguments. Newer stubs pass the owner through, so listeners and timers
	 * accept both shapes.
	 */
	public class V09bApi
	{
		public static function isReady():Boolean
		{
			return SSF2API.isReady();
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
			return SSF2API.getCharacter(subject);
		}

		public static function getProjectile(subject:*):*
		{
			return SSF2API.getProjectile(subject);
		}

		public static function getItem(subject:*):*
		{
			return SSF2API.getItem(subject);
		}

		public static function getEnemy(subject:*):*
		{
			return SSF2API.getEnemy(subject);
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

		public static function getDeathBounds():*
		{
			return SSF2API.getDeathBounds();
		}

		public static function lightFlash(fade:Boolean = true):void
		{
			SSF2API.lightFlash(fade);
		}

		public static function shakeCamera(num:int):void
		{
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

		public static function addEventListener(a:*, b:* = null, c:* = null, d:* = null):void
		{
			if (a == null || a is String)
			{
				if (a == null && b is String)
				{
					SSF2API.addEventListener(String(b), c as Function, d);
				}
				else if (a is String)
				{
					SSF2API.addEventListener(String(a), b as Function, c);
				};
				return;
			};
			a.addEventListener(String(b), c as Function, d);
		}

		public static function removeEventListener(a:*, b:* = null, c:* = null):void
		{
			if (a == null || a is String)
			{
				if (a == null && b is String)
				{
					SSF2API.removeEventListener(String(b), c as Function);
				}
				else if (a is String)
				{
					SSF2API.removeEventListener(String(a), b as Function);
				};
				return;
			};
			a.removeEventListener(String(b), c as Function);
		}

		public static function createTimer(a:*, b:* = null, c:* = null, d:* = null, e:* = null):void
		{
			var stage:*;
			stage = matchStage();
			if (a == null || a is int || a is Number)
			{
				if (!stage)
				{
					return;
				};
				if (a == null && (b is int || b is Number))
				{
					stage.createTimer(int(b), int(c), d as Function, e);
				}
				else
				{
					stage.createTimer(int(a), int(b), c as Function, d);
				};
				return;
			};
			a.createTimer(int(b), int(c), d as Function, e);
		}

		public static function destroyTimer(a:*, b:* = null):void
		{
			var stage:*;
			stage = matchStage();
			if (a == null || a is Function)
			{
				if (!stage)
				{
					return;
				};
				stage.destroyTimer(a == null ? b as Function : a as Function);
				return;
			};
			a.destroyTimer(b as Function);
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
	}
}
