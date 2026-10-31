package
{
	import flash.utils.Proxy;
	import flash.utils.flash_proxy;

	import ssf2mm.shared.EngineRefs;

	use namespace flash_proxy;

	/**
	 * The object 0.9b frame scripts receive from getCharacter / getProjectile / getItem.
	 * Calls the beta wrapper already has go straight through. Names only 0.9b used
	 * are handled here.
	 */
	public dynamic class V09bActor extends Proxy
	{
		private static var s_seen:Object = {};
		private var m_wrap:*;

		public function V09bActor(wrap:*)
		{
			super();
			m_wrap = wrap;
		}

		public function initialize():void
		{
		}

		public function update():void
		{
		}

		public function dispose():void
		{
			m_wrap = null;
		}

		public function __dispose():void
		{
			dispose();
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
			return m_wrap ? m_wrap.getHealthBox() : null;
		}

		public function shakeCamera(num:int):void
		{
			if (m_wrap)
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
		 * 0.9b passes ignore-flags as separate booleans. Beta takes one bitmask.
		 * A boolean argument uses the full beta free-state check.
		 */
		public function inFreeState(first:* = 0, ... rest):Boolean
		{
			if (!m_wrap)
			{
				return false;
			};
			if (first is Boolean)
			{
				return Boolean(m_wrap.inFreeState(0));
			};
			return Boolean(m_wrap.inFreeState(uint(first)));
		}

		override flash_proxy function callProperty(name:*, ... rest):*
		{
			var key:String;
			var fn:Function;
			var padded:Array;
			var i:int;
			key = String(name);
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
				return fn.apply(m_wrap, rest);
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
					return fn.apply(m_wrap, padded);
				}
				catch (retryErr:*)
				{
					note(key, rest.length, fn.length, "retry");
					return null;
				};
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
			EngineRefs.gameLog("[v09b] call name=" + key + " argc=" + got + " need=" + need + " branch=" + branch);
		}

		override flash_proxy function getProperty(name:*):*
		{
			if (!m_wrap)
			{
				return null;
			};
			return m_wrap[name];
		}

		override flash_proxy function setProperty(name:*, value:*):void
		{
			if (m_wrap)
			{
				m_wrap[name] = value;
			};
		}

		override flash_proxy function hasProperty(name:*):Boolean
		{
			return m_wrap && (name in m_wrap);
		}
	}
}
