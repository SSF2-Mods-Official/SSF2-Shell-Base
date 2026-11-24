package
{
	import flash.utils.getDefinitionByName;

	/**
	 * Default-package alias for 0.9b timeline Multinames that use bare SSF2API.
	 * Forwards to engine com.mcleodgaming.ssf2.api.SSF2API via getDefinitionByName
	 * so this stub SWF never imports `com` (Loader would #1065 Variable com).
	 */
	public class SSF2API
	{
		private static function eng():*
		{
			return getDefinitionByName("com.mcleodgaming.ssf2.api.SSF2API");
		}

		public static function isReady():Boolean
		{
			return Boolean(eng()["isReady"]());
		}

		public static function getCamera():*
		{
			return eng()["getCamera"]();
		}

		public static function getCharacter(subject:*):*
		{
			return eng()["getCharacter"](subject);
		}

		public static function getPlayer(subject:*):*
		{
			return eng()["getPlayer"](subject);
		}

		public static function getProjectile(subject:*):*
		{
			return eng()["getProjectile"](subject);
		}

		public static function getItem(subject:*):*
		{
			return eng()["getItem"](subject);
		}

		public static function getEnemy(subject:*):*
		{
			return eng()["getEnemy"](subject);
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
			if (!isReady())
			{
				return;
			};
			if (owner == null)
			{
				return;
			};
			if (func == null && !(owner is Function))
			{
				return;
			};
			if (owner is Function)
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
	}
}
