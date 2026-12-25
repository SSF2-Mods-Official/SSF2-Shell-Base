package
{
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.geom.Point;
	import flash.utils.Proxy;
	import flash.utils.QName;
	import flash.utils.flash_proxy;
	import flash.utils.getDefinitionByName;

	import ssf2mm.shared.EngineRefs;

	use namespace flash_proxy;

	/**
	 * Ext object 0.9b scripts receive from getCharacter / getProjectile / getItem.
	 * Beta builds it as new classAPI(SSF2Character wrapper). Declared methods cover
	 * the 0.9b aliases FMC's SSF2Character9B adds; everything else forwards to the
	 * wrapper through Proxy. Engine V9B gameplay stays on ModHost hooks/doors.
	 */
	public dynamic class V09bActor extends Proxy
	{
		private static var s_seen:Object = {};
		// CFreeState bit order (first 11) — numeric so the fixture needs no engine SWC.
		private static const FREE_BITS:Array = [
			1 << 0, 1 << 1, 1 << 2, 1 << 3, 1 << 4, 1 << 5,
			1 << 6, 1 << 7, 1 << 8, 1 << 9, 1 << 10
		];
		private static const STATE_INJURED:uint = 14;
		private static const STATE_FLYING:uint = 15;
		private static const STATE_CRASH_LAND:uint = 26;
		private static const STATE_CRASH_GETUP:uint = 27;

		/** FMC Ext $ext: setOwner / spawnAssist need object.$ext.getAPI().owner. */
		public var $ext:Object;

		private var m_wrap:*;
		private var m_effects:Array = [];
		private var m_clearListener:Boolean;
		private var m_animationLock:String;
		private var m_xOffset:*;
		private var m_yOffset:*;
		private var m_autolinkFn:Function;
		private var m_maxPower:Number = 60;
		private var m_receiver:*;
		private var m_receiverType:String;
		private var m_healthBoxFallback:Sprite;
		private var m_globals:Object = {};
		private var m_evtWrappers:Array = [];
		private var m_dynProps:Object = {};

		public function V09bActor(wrap:*)
		{
			var self:V09bActor = this;
			super();
			m_wrap = wrap;
			// Same shape as author SSF2BaseAPIObject.$ext → getAPI().owner
			$ext = {"getAPI": function ():*
			{
				return self.extAPI();
			}};
		}

		/** Wrapper returned by $ext.getAPI(); .owner is the engine Character/Item/Projectile. */
		public function extAPI():*
		{
			return m_wrap;
		}

		private static function api():*
		{
			try
			{
				return getDefinitionByName("com.mcleodgaming.ssf2.api.SSF2API");
			}
			catch (err:*)
			{
				return null;
			};
		}

		private static function evt(name:String):String
		{
			var cls:*;
			try
			{
				cls = getDefinitionByName("com.mcleodgaming.ssf2.api.SSF2Event");
				if (cls && name in cls)
				{
					return String(cls[name]);
				};
			}
			catch (err:*)
			{
			};
			if (name == "GROUND_TOUCH")
			{
				return "groundTouch";
			};
			if (name == "STATE_CHANGE")
			{
				return "stateChange";
			};
			if (name == "ATTACK_HIT")
			{
				return "attackHit";
			};
			return name;
		}

		public function initialize():void
		{
		}

		public function update():void
		{
		}

		public function dispose():void
		{
			stopAutolinkAngle();
			removeAllEffects();
			m_wrap = null;
			$ext = null;
		}

		public function __dispose():void
		{
			dispose();
		}

		public static function wrapActor(raw:*):*
		{
			if (!raw || raw is V09bActor)
			{
				return raw;
			};
			try
			{
				if (("$ext" in raw) || ("getUID" in raw) || ("getDamage" in raw))
				{
					return new V09bActor(raw);
				};
			}
			catch (_wErr:*)
			{
			};
			return raw;
		}

		/** Declared so Adapt owner-first listeners skip Proxy arity retry. */
		public function addEventListener(type:String, func:Function, options:Object = null):void
		{
			var wrapped:Function;
			if (!m_wrap || func == null)
			{
				return;
			};
			wrapped = function (e:* = null):void
			{
				var d:Object;
				var keys:Array;
				var ki:int;
				var k:String;
				if (e && ("data" in e) && e.data)
				{
					d = e.data;
					keys = ["caller", "receiver", "sender", "attacker", "defender", "target", "victim", "character", "grabbed", "grabber", "opponent", "owner"];
					ki = 0;
					while (ki < keys.length)
					{
						k = String(keys[ki]);
						ki++;
						try
						{
							if ((k in d) && d[k] && !(d[k] is V09bActor))
							{
								d[k] = V09bActor.wrapActor(d[k]);
							};
						}
						catch (_dkErr:*)
						{
						};
					};
				};
				try
				{
					func(e);
				}
				catch (argErr:ArgumentError)
				{
					func();
				};
			};
			m_evtWrappers.push({"type": type, "orig": func, "wrap": wrapped});
			m_wrap.addEventListener(type, wrapped, options);
		}

		public function removeEventListener(type:String, func:Function):void
		{
			var i:int;
			var entry:Object;
			if (!m_wrap)
			{
				return;
			};
			i = m_evtWrappers.length - 1;
			while (i >= 0)
			{
				entry = m_evtWrappers[i];
				if (entry && entry.type == type && entry.orig == func)
				{
					m_evtWrappers.splice(i, 1);
					m_wrap.removeEventListener(type, entry.wrap);
				};
				i--;
			};
			try
			{
				m_wrap.removeEventListener(type, func);
			}
			catch (_rmErr:*)
			{
			};
		}

		public function hasEventListener(type:String, func:Function = null):Boolean
		{
			return m_wrap ? Boolean(m_wrap.hasEventListener(type, func)) : false;
		}

		public function createTimer(interval:int, repeats:int, func:Function, options:Object = null):void
		{
			if (m_wrap)
			{
				m_wrap.createTimer(interval, repeats, func, options);
			};
		}

		/** Timeline may pass owner-first (3 args) like SSF2API.destroyTimer. */
		public function destroyTimer(a:*=null, b:*=null, c:*=null):void
		{
			var func:Function;
			if (a is Function)
			{
				func = a as Function;
			}
			else if (b is Function)
			{
				func = b as Function;
			}
			else if (c is Function)
			{
				func = c as Function;
			};
			if (m_wrap && func != null)
			{
				m_wrap.destroyTimer(func);
			};
		}

		public function isStandBy():Boolean
		{
			return m_wrap ? Boolean(m_wrap.isStandby()) : false;
		}

		public function killAllSpeeds():void
		{
			if (m_wrap)
			{
				m_wrap.resetMovement();
			};
		}

		public function get SizeRatio():Number
		{
			return m_wrap ? Number(m_wrap.getSizeRatio()) : 1;
		}

		public function get UsingFinalSmash():Boolean
		{
			return m_wrap ? Boolean(m_wrap.isUsingFinalSmash()) : false;
		}

		public function get HealthBox():*
		{
			var hb:* = null;
			try
			{
				if (m_wrap && ("getHealthBox" in m_wrap))
				{
					hb = m_wrap.getHealthBox();
				};
				if (!hb && m_wrap && ("owner" in m_wrap) && m_wrap.owner)
				{
					if ("DamageCounter" in m_wrap.owner)
					{
						hb = m_wrap.owner.DamageCounter;
					}
					else if ("getDamageCounter" in m_wrap.owner)
					{
						hb = m_wrap.owner.getDamageCounter();
					};
				};
			}
			catch (_:*)
			{
				hb = null;
			};
			if (!hb)
			{
				if (!m_healthBoxFallback)
				{
					m_healthBoxFallback = new Sprite();
				};
				hb = m_healthBoxFallback;
			};
			return hb;
		}

		public function shakeCamera(num:int):void
		{
			var a:*;
			a = api();
			if (a)
			{
				a.shakeCamera(num);
			}
			else if (m_wrap && ("shakeCamera" in m_wrap))
			{
				m_wrap.shakeCamera(num);
			};
		}

		public function flipX(value:Number):Number
		{
			if (m_wrap && m_wrap.isFacingRight())
			{
				return value;
			};
			return value * -1;
		}

		/**
		 * Engine SSF2GameObject.extraHitTests calls the Ext when
		 * `"extraHitTests" in _api`. A Proxy would otherwise forward into the
		 * wrapper and recurse / #1009. FMC's Ext hook is optional and returns false.
		 */
		public function extraHitTests(x_offset:Number, y_offset:Number, caller:* = null):Boolean
		{
			return false;
		}

		public function stopTime(stopState:*, time:int = -1, option:Object = null):void
		{
			if (!m_wrap || !("stopTime" in m_wrap))
			{
				return;
			};
			try
			{
				m_wrap.stopTime(stopState, time, option);
			}
			catch (err:*)
			{
				note("stopTime", 3, -1, "err");
			};
		}

		public function resetForceTransformTimer():void
		{
			if (m_wrap && ("resetForceTransformTimer" in m_wrap))
			{
				m_wrap.resetForceTransformTimer();
			};
		}

		public function getGrabbedOpponent():*
		{
			if (!m_wrap)
			{
				return null;
			}
			if (("getGrabbedOpponents" in m_wrap) && m_wrap.getGrabbedOpponents is Function)
			{
				var arr:Array = m_wrap.getGrabbedOpponents() as Array;
				return arr && arr.length > 0 ? arr[0] : null;
			}
			return m_wrap.getGrabbedOpponent();
		}

		/** Held item Ext — same as SSF2Character.getItem → Character.getItemAPI. */
		public function getItem():*
		{
			return m_wrap && ("getItemAPI" in m_wrap) ? m_wrap.getItemAPI() : null;
		}

		/** Item FrameInterrupt calls forceAttack(name) with one arg; declare so Proxy skip. */
		public function forceAttack(attackName:String, toFrame:* = null, isSpecial:Boolean = false):Boolean
		{
			return m_wrap ? Boolean(m_wrap.forceAttack(attackName, toFrame, isSpecial)) : false;
		}

		/** Energy tank / item scripts call these on getOwner() (Ext); sealed Proxy getProperty must not #1069. */
		public function getStanceMC():*
		{
			return m_wrap && ("getStanceMC" in m_wrap) ? m_wrap.getStanceMC() : null;
		}

		public function stancePlayFrame(frame:*):void
		{
			if (m_wrap && ("stancePlayFrame" in m_wrap))
			{
				m_wrap.stancePlayFrame(frame);
			};
		}

		public function getDamage():Number
		{
			return m_wrap && ("getDamage" in m_wrap) ? Number(m_wrap.getDamage()) : 0;
		}

		public function recover(amount:int):Boolean
		{
			return m_wrap && ("recover" in m_wrap) ? Boolean(m_wrap.recover(amount)) : false;
		}

		public function getCurrentAnimation():String
		{
			return m_wrap && ("getCurrentAnimation" in m_wrap) ? String(m_wrap.getCurrentAnimation()) : null;
		}

		public function dropItem(zDropped:Boolean = false):void
		{
			if (m_wrap && ("dropItem" in m_wrap))
			{
				m_wrap.dropItem(zDropped);
			};
		}

		public function inState(state:*):Boolean
		{
			return m_wrap && ("inState" in m_wrap) ? Boolean(m_wrap.inState(state)) : false;
		}

		public function setSizeStatus(value:int):void
		{
			if (m_wrap && ("setSizeStatus" in m_wrap))
			{
				m_wrap.setSizeStatus(value);
			};
		}

		public function getSizeStatus():int
		{
			return m_wrap && ("getSizeStatus" in m_wrap) ? int(m_wrap.getSizeStatus()) : 0;
		}

		public function getGlobalVariable(name:String):*
		{
			if (m_wrap && ("getGlobalVariable" in m_wrap))
			{
				return m_wrap.getGlobalVariable(name);
			};
			return (m_globals && name in m_globals) ? m_globals[name] : null;
		}

		public function setGlobalVariable(name:String, value:*):void
		{
			if (m_wrap && ("setGlobalVariable" in m_wrap))
			{
				m_wrap.setGlobalVariable(name, value);
				return;
			};
			if (!m_globals)
			{
				m_globals = {};
			};
			m_globals[name] = value;
		}

		public function updateCharacterStats(statValues:Object):void
		{
			if (m_wrap && ("updateCharacterStats" in m_wrap))
			{
				m_wrap.updateCharacterStats(statValues);
			};
		}

		public function replaceCharacter(statsName:String, frame:String = null, jumpFrame:String = null):void
		{
			var cur:String;
			var mapped:String;
			if (!m_wrap || !("replaceCharacter" in m_wrap))
			{
				return;
			};
			cur = "";
			try
			{
				if ("getCharacterStat" in m_wrap)
				{
					cur = String(m_wrap.getCharacterStat("statsName") || "");
				};
			}
			catch (_:*)
			{
			};
			mapped = V09bLoad.resolveFormName(cur, statsName);
			m_wrap.replaceCharacter(mapped, frame, jumpFrame);
		}

		public function getCharacterStat(statName:String):*
		{
			return m_wrap && ("getCharacterStat" in m_wrap) ? m_wrap.getCharacterStat(statName) : null;
		}

		public function getState():uint
		{
			return m_wrap && ("getState" in m_wrap) ? uint(m_wrap.getState()) : 0;
		}

		public function getMC():*
		{
			return m_wrap && ("getMC" in m_wrap) ? m_wrap.getMC() : null;
		}

		public function grabRelease():void
		{
			if (m_wrap && ("grabRelease" in m_wrap))
			{
				m_wrap.grabRelease();
			};
		}

		public function setYSpeed(value:Number, absolute:Boolean = true):void
		{
			if (m_wrap && ("setYSpeed" in m_wrap))
			{
				m_wrap.setYSpeed(value, absolute);
			};
		}

		public function getX():Number
		{
			return m_wrap && ("getX" in m_wrap) ? Number(m_wrap.getX()) : 0;
		}

		public function getY():Number
		{
			return m_wrap && ("getY" in m_wrap) ? Number(m_wrap.getY()) : 0;
		}

		public function setX(value:Number):void
		{
			if (m_wrap && ("setX" in m_wrap))
			{
				m_wrap.setX(value);
			};
		}

		public function setY(value:Number):void
		{
			if (m_wrap && ("setY" in m_wrap))
			{
				m_wrap.setY(value);
			};
		}

		/** Trophy Stand capture / release (FMC TrophyStand.as). */
		public function toBarrel(e:* = null):void
		{
			if (m_wrap && ("toBarrel" in m_wrap))
			{
				m_wrap.toBarrel(e);
			};
		}

		public function toFlying(e:* = null):void
		{
			if (m_wrap && ("toFlying" in m_wrap))
			{
				m_wrap.toFlying(e);
			};
		}

		public function toToss(e:* = null):void
		{
			if (m_wrap && ("toToss" in m_wrap))
			{
				m_wrap.toToss(e);
			};
		}

		public function setVisibility(value:Boolean):void
		{
			if (m_wrap && ("setVisibility" in m_wrap))
			{
				m_wrap.setVisibility(value);
			};
		}

		public function resetMovement():void
		{
			if (m_wrap && ("resetMovement" in m_wrap))
			{
				m_wrap.resetMovement();
			};
		}

		public function getPaletteSwapData():Object
		{
			return m_wrap && ("getPaletteSwapData" in m_wrap) ? m_wrap.getPaletteSwapData() : null;
		}

		public function setPaletteSwapData(data:Object):void
		{
			if (m_wrap && ("setPaletteSwapData" in m_wrap))
			{
				m_wrap.setPaletteSwapData(data);
			};
		}

		public function throbDamageCounter():void
		{
			if (m_wrap && ("throbDamageCounter" in m_wrap))
			{
				m_wrap.throbDamageCounter();
			};
		}

		public function applyKnockback(knockback:Number, angle:Number):void
		{
			if (m_wrap && ("applyKnockback" in m_wrap))
			{
				m_wrap.applyKnockback(knockback, angle);
			};
		}

		public function setDamage(value:Number):void
		{
			if (m_wrap && ("setDamage" in m_wrap))
			{
				m_wrap.setDamage(value);
			};
		}

		/** FMC script uses isStandby(); alias matches wrapper. */
		public function isStandby():Boolean
		{
			return isStandBy();
		}

		/** FMC Ext getType → "SSF2Character" / "SSF2Item" / … (callers slice(4)). */
		public function getType():String
		{
			if (!m_wrap)
			{
				return "SSF2GameObject";
			};
			if ("getCharacterStat" in m_wrap)
			{
				return "SSF2Character";
			};
			if ("getItemStat" in m_wrap)
			{
				return "SSF2Item";
			};
			if ("getProjectileStat" in m_wrap)
			{
				return "SSF2Projectile";
			};
			return "SSF2GameObject";
		}

		public function isDisposed():Boolean
		{
			return m_wrap == null;
		}

		public function isDead():Boolean
		{
			if (!m_wrap)
			{
				return true;
			};
			try
			{
				if ("isDead" in m_wrap)
				{
					return Boolean(m_wrap.isDead());
				};
				if ("owner" in m_wrap && m_wrap.owner && ("isDead" in m_wrap.owner))
				{
					return Boolean(m_wrap.owner.isDead());
				};
			}
			catch (_:*)
			{
			};
			return false;
		}

		public function killCharacter(effects:Boolean = true, deathBounds:Boolean = false):void
		{
			var apiObj:*;
			if (!m_wrap)
			{
				return;
			};
			try
			{
				if ("killCharacter" in m_wrap)
				{
					m_wrap.killCharacter(effects, deathBounds);
					return;
				};
			}
			catch (_kcErr:*)
			{
			};
			try
			{
				if (("$ext" in m_wrap) && m_wrap.$ext && (m_wrap.$ext.getAPI is Function))
				{
					apiObj = m_wrap.$ext.getAPI();
					if (apiObj && ("killCharacter" in apiObj))
					{
						apiObj.killCharacter(effects, deathBounds);
					};
				};
			}
			catch (_kcApiErr:*)
			{
			};
		}

		public function getOpponents():Array
		{
			var raw:Array;
			var out:Array;
			var i:int;
			if (!m_wrap || !("getOpponents" in m_wrap))
			{
				return [];
			};
			raw = m_wrap.getOpponents() as Array;
			if (!raw)
			{
				return [];
			};
			out = [];
			i = 0;
			while (i < raw.length)
			{
				out.push(V09bActor.wrapActor(raw[i]));
				i++;
			};
			return out;
		}

		public function getGrabbed():*
		{
			if (!m_wrap || !("getGrabbed" in m_wrap))
			{
				return null;
			};
			return V09bActor.wrapActor(m_wrap.getGrabbed());
		}

		public function getGrabber():*
		{
			if (!m_wrap || !("getGrabber" in m_wrap))
			{
				return null;
			};
			return V09bActor.wrapActor(m_wrap.getGrabber());
		}

		/** 0.9b ignore-flags as booleans → beta CFreeState bitmask. */
		public function inFreeState(first:* = 0, ... rest):Boolean
		{
			var mask:uint;
			var i:int;
			var flag:*;
			if (!m_wrap)
			{
				return false;
			};
			if (!(first is Boolean) && rest.length == 0)
			{
				return Boolean(m_wrap.inFreeState(uint(first)));
			};
			mask = 0;
			i = 0;
			while (i < FREE_BITS.length)
			{
				flag = i == 0 ? first : (i - 1 < rest.length ? rest[i - 1] : false);
				if (flag)
				{
					mask |= uint(FREE_BITS[i]);
				};
				i++;
			};
			return Boolean(m_wrap.inFreeState(mask));
		}

		public function setLandingLag(continueOnLand:Boolean):void
		{
			var ground:String;
			if (!m_wrap)
			{
				return;
			};
			ground = evt("GROUND_TOUCH");
			if (continueOnLand)
			{
				m_wrap.removeEventListener(ground, toLandSafe);
				m_wrap.addEventListener(ground, jumpToContinue);
				if (m_wrap.isOnGround && m_wrap.isOnGround())
				{
					jumpToContinue();
				};
			}
			else
			{
				m_wrap.removeEventListener(ground, jumpToContinue);
				m_wrap.addEventListener(ground, toLandSafe);
				if (m_wrap.isOnGround && m_wrap.isOnGround())
				{
					toLandSafe();
				};
			};
		}

		private function jumpToContinue(e:* = null):*
		{
			if (!m_wrap)
			{
				return;
			};
			m_wrap.removeEventListener(evt("GROUND_TOUCH"), jumpToContinue);
			if ("updateAttackStats" in m_wrap)
			{
				m_wrap.updateAttackStats({
					allowControl: false,
					cancelWhenAirborne: true
				});
			};
			if ("stancePlayFrame" in m_wrap)
			{
				m_wrap.stancePlayFrame("continue");
			};
		}

		private function toLandSafe(e:* = null):*
		{
			if (m_wrap && ("toLand" in m_wrap))
			{
				m_wrap.toLand();
			};
		}

		public function clearEffectsOnStateChange(clear:Boolean = true):*
		{
			m_clearListener = clear;
			if (m_wrap)
			{
				m_wrap.addEventListener(evt("STATE_CHANGE"), removeAllEffects);
			};
		}

		public function pushEffectBehind(effect:MovieClip):*
		{
			var a:*;
			var stage:*;
			var mid:*;
			a = api();
			if (!a || !m_wrap || !effect)
			{
				return effect;
			};
			stage = a.getStage();
			mid = stage && stage.getMidground ? stage.getMidground() : null;
			if (mid && ("swapChildren" in mid) && m_wrap.getMC)
			{
				mid.swapChildren(m_wrap.getMC(), effect);
			};
			return effect;
		}

		public function addEffectToList(effect:MovieClip):*
		{
			if (effect != null)
			{
				m_effects.push(effect);
				return effect;
			};
			return null;
		}

		public function removeAllEffects(e:* = null):*
		{
			var i:int;
			var stateChange:String;
			i = 0;
			while (i < m_effects.length)
			{
				if (m_effects[i] != null && m_effects[i].parent != null)
				{
					m_effects[i].parent.removeChild(m_effects[i]);
				};
				i++;
			};
			m_effects = [];
			stateChange = evt("STATE_CHANGE");
			if (m_wrap && ((m_clearListener && m_wrap.hasEventListener && m_wrap.hasEventListener(stateChange, removeAllEffects)) || e != null))
			{
				m_wrap.removeEventListener(stateChange, removeAllEffects);
			};
		}

		public function stopListening():*
		{
			m_clearListener = false;
			if (m_wrap)
			{
				m_wrap.removeEventListener(evt("STATE_CHANGE"), removeAllEffects);
			};
		}

		public function setupAutolinkAngle(offset:Point, fn:Function = null, maxPower:Number = 60):*
		{
			stopAutolinkAngle();
			if (!m_wrap)
			{
				return;
			};
			m_animationLock = m_wrap.getCurrentAnimation ? String(m_wrap.getCurrentAnimation()) : null;
			m_xOffset = offset ? offset.x : 0;
			m_yOffset = offset ? offset.y : 0;
			m_autolinkFn = fn;
			m_maxPower = maxPower;
			m_wrap.addEventListener(evt("ATTACK_HIT"), onAutolinkHit);
		}

		public function stopAutolinkAngle():*
		{
			if (m_wrap && m_wrap.hasEventListener && m_wrap.hasEventListener(evt("ATTACK_HIT"), onAutolinkHit))
			{
				m_wrap.removeEventListener(evt("ATTACK_HIT"), onAutolinkHit);
			};
		}

		public function updateAutolinkTarget(offset:Point):*
		{
			if (m_wrap && m_wrap.getCurrentAnimation && m_wrap.getCurrentAnimation() == m_animationLock && offset)
			{
				m_xOffset = offset.x;
				m_yOffset = offset.y;
			};
		}

		public function updateAutolinkFunction(fn:Function):*
		{
			if (m_wrap && m_wrap.getCurrentAnimation && m_wrap.getCurrentAnimation() == m_animationLock)
			{
				m_autolinkFn = fn;
			};
		}

		private function onAutolinkHit(e:* = null):*
		{
			var a:*;
			var xDis:Number;
			var yDis:Number;
			var distance:Number;
			var power:Number;
			var kb:Number;
			var angle:Number;
			var temp:Object;
			var weight:Number;
			a = api();
			if (!m_wrap || !e || !e.data || !a)
			{
				return;
			};
			if (m_wrap.getCurrentAnimation && m_wrap.getCurrentAnimation() != m_animationLock)
			{
				stopAutolinkAngle();
				return;
			};
			m_receiver = e.data.receiver;
			if (!m_receiver || !("getType" in m_receiver))
			{
				return;
			};
			m_receiverType = String(m_receiver.getType()).slice(4);
			if (!((m_receiverType == "Character" && notArmoured(m_receiver)) || m_receiverType == "Item" || m_receiverType == "Enemy" || m_receiverType == "Projectile"))
			{
				return;
			};
			if (!(m_receiver.getGameObjectStat("canReceiveKnockback") && m_receiver.getGameObjectStat("canReceiveHits")))
			{
				return;
			};
			xDis = (m_wrap.getX() + flipX(Number(m_xOffset)) + m_wrap.getXSpeed() * 2) - m_receiver.getX();
			yDis = (m_wrap.getY() + m_wrap.getYSpeed() * 2 - m_receiver.getY()) + Number(m_yOffset);
			yDis = -yDis * Number(m_receiver.getGameObjectStat("gravity"));
			distance = Math.sqrt(Math.pow(Math.abs(xDis), 2) + Math.pow(Math.abs(yDis), 2));
			if (m_autolinkFn != null)
			{
				temp = m_autolinkFn({
					receiver: m_receiver,
					distance: distance,
					attackBoxData: e.data.attackBoxData
				});
				if (temp)
				{
					distance = Number(temp.distance);
				};
			};
			power = 30 + distance * 0.8;
			if (power > m_maxPower)
			{
				power = m_maxPower;
			};
			weight = m_receiverType != "Projectile" ? Number(m_receiver.getGameObjectStat("weight1")) : 100;
			kb = a.calculateKnockback(0, power, 100, e.data.attackBoxData.damage, m_receiver.getDamage(), weight, false);
			angle = Math.atan2(yDis, xDis) * 180 / Math.PI;
			m_receiver.resetKnockback();
			m_receiver.applyKnockback(kb, angle);
			m_receiver.forceHitStun(e.data.attackBoxData.hitStun);
		}

		private function notArmoured(target:*):Boolean
		{
			var state:uint;
			if (!target || !("getState" in target))
			{
				return false;
			};
			state = uint(target.getState());
			return state == STATE_INJURED || state == STATE_FLYING || state == STATE_CRASH_LAND || state == STATE_CRASH_GETUP;
		}

		override flash_proxy function callProperty(name:*, ... rest):*
		{
			var key:String;
			var fn:Function;
			var padded:Array;
			var i:int;
			var result:*;
			key = name is QName ? QName(name).localName : String(name);
			if (statEcho(key))
			{
				return null;
			};
			if (!m_wrap || !(key in m_wrap))
			{
				note(key, rest.length, -1, "absent");
				return null;
			};
			fn = m_wrap[key] as Function;
			if (fn == null)
			{
				return m_wrap[key];
			};
			try
			{
				result = fn.apply(m_wrap, rest);
				return result;
			}
			catch (err:ArgumentError)
			{
				note(key, rest.length, fn.length, "argc");
				padded = [];
				i = 0;
				while (i < rest.length)
				{
					padded.push(rest[i]);
					i++;
				};
				while (padded.length < fn.length)
				{
					padded.push(0);
				};
				try
				{
					result = fn.apply(m_wrap, padded.slice(0, fn.length));
					return result;
				}
				catch (retryErr:*)
				{
					note(key, rest.length, fn.length, "retry");
					return null;
				};
			}
			catch (other:*)
			{
				note(key, rest.length, fn.length, "err");
				return null;
			};
		}

		private static function note(key:String, got:int, need:int, branch:String):void
		{
			var id:String;
			id = key + ":" + branch;
			if (s_seen[id])
			{
				return;
			};
			s_seen[id] = true;
			try
			{
				EngineRefs.gameLog("[v09b] call name=" + key + " argc=" + got + " need=" + need + " branch=" + branch);
			}
			catch (logErr:*)
			{
			};
		}

		override flash_proxy function getProperty(name:*):*
		{
			var key:String;
			key = name is QName ? QName(name).localName : String(name);
			if (m_dynProps.hasOwnProperty(key))
			{
				return m_dynProps[key];
			};
			if (!m_wrap || !(key in m_wrap))
			{
				return undefined;
			};
			try
			{
				return m_wrap[key];
			}
			catch (err:*)
			{
				return undefined;
			};
		}

		override flash_proxy function setProperty(name:*, value:*):void
		{
			var key:String;
			key = name is QName ? QName(name).localName : String(name);
			if (m_wrap && (key in m_wrap))
			{
				try
				{
					m_wrap[key] = value;
					return;
				}
				catch (err:*)
				{
				};
			};
			m_dynProps[key] = value;
		}

		override flash_proxy function hasProperty(name:*):Boolean
		{
			var key:String;
			key = name is QName ? QName(name).localName : String(name);
			// These exist on SSF2GameObject and call back into the Ext. Answering true
			// recurses until the stack dies. The first egg pays that on importItems.
			if (statEcho(key))
			{
				return false;
			};
			return m_wrap && (key in m_wrap);
		}

		private static function statEcho(key:String):Boolean
		{
			return key == "getOwnStats" || key == "getAttackStats" || key == "getItemStats" || key == "getProjectileStats";
		}
	}
}
