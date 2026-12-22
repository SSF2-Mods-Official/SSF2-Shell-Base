package
{
	import flash.display.DisplayObject;
	import flash.display.DisplayObjectContainer;
	import flash.display.MovieClip;
	import flash.events.Event;
	import flash.filters.ColorMatrixFilter;
	import flash.geom.ColorTransform;
	import flash.utils.Dictionary;
	import flash.utils.getQualifiedClassName;
	import ssf2mm.shared.EngineRefs;

	/**
	 * Unified Colorize Rainbow Starman visual effect:
	 * - Hides SSF2's stock recolored `effect_heal` overlay during Starman invincibility.
	 * - Maps the entire fighter's luminance into shades of one vivid rainbow color at a time
	 *   (Red -> Orange -> Gold -> Lime -> Cyan -> Blue -> Magenta) and smoothly cycles through
	 *   the full spectrum, preserving crisp black outlines and pixel-art shading.
	 * - Speeds up ~2x in the final ~2.3s as a classic Mario warning cue.
	 * - Snapshots & restores original filters cleanly on expire / KO / match end.
	 */
	internal final class StarmanVisuals
	{
		private static const LUMA_R:Number = 0.299;
		private static const LUMA_G:Number = 0.587;
		private static const LUMA_B:Number = 0.114;

		private var m_root:* = null;
		private var m_active:Dictionary = new Dictionary(true);
		private var m_running:Boolean = false;

		public function startMatch():void
		{
			clearAll();
			try
			{
				var mainCls:* = EngineRefs.ssf2("Main");
				m_root = mainCls ? mainCls.Root : null;
				if (m_root && !m_running)
				{
					// Negative priority runs AFTER StageData/Character step so setBrightness doesn't wash out the hue cycle.
					m_root.addEventListener(Event.ENTER_FRAME, onFrame, false, -100);
					m_running = true;
				};
			}
			catch (err:*)
			{
			};
		}

		public function endMatch():void
		{
			if (m_root && m_running)
			{
				try { m_root.removeEventListener(Event.ENTER_FRAME, onFrame); } catch (err:*) {};
			};
			m_running = false;
			clearAll();
		}

		public function clearAll():void
		{
			for (var p:* in m_active)
			{
				restorePlayer(p, m_active[p]);
				delete m_active[p];
			};
		}

		private function onFrame(e:Event):void
		{
			try
			{
				var gc:* = EngineRefs.GameController;
				var sd:* = gc ? gc.stageData : null;
				if (!sd)
				{
					clearAll();
					return;
				};
				if (sd.Paused) return;
				var players:* = sd.Players;
				if (!players || players.length == 0) return;

				// 1. Detect Starman's stock `effect_heal` overlay (has ColorMatrixFilter from Character.as:756)
				var checkedContainers:Dictionary = new Dictionary(true);
				var pi:int;
				for (pi = 0; pi < players.length; pi++)
				{
					var p:* = players[pi];
					if (!p || !p.MC || !p.MC.parent) continue;
					var par:DisplayObjectContainer = p.MC.parent as DisplayObjectContainer;
					if (!par || checkedContainers[par]) continue;
					checkedContainers[par] = true;

					var nc:int = par.numChildren;
					for (var ci:int = 0; ci < nc; ci++)
					{
						var ch:DisplayObject = par.getChildAt(ci);
						if (!ch || !(ch is MovieClip)) continue;
						var clsName:String = getQualifiedClassName(ch);
						if (!clsName || clsName.indexOf("effect_heal") < 0) continue;
						// Starman's effect_heal has a ColorMatrixFilter; regular heal does not.
						if (!ch.filters || ch.filters.length == 0) continue;

						// Hide the old stock effect completely!
						ch.visible = false;
						ch.alpha = 0;

						// Find the closest invincible player owning this effect
						var owner:* = findClosestInvinciblePlayer(players, ch.x, ch.y);
						if (owner)
						{
							var rec:Object = m_active[owner];
							if (!rec)
							{
								EngineRefs.gameLog("[starman] effect start");
								var ownerMc:DisplayObject = owner.MC as DisplayObject;
								var origF:Array = (ownerMc && ownerMc.filters) ? ownerMc.filters.concat() : [];
								var paClip:DisplayObject = getPlayerHudPa(owner);
								var origPaF:Array = (paClip && paClip.filters) ? paClip.filters.concat() : [];
								m_active[owner] = {
									effectMc: ch,
									remain: 300,
									hue: 0,
									origFilters: origF,
									paClip: paClip,
									origPaFilters: origPaF
								};
							}
							else
							{
								rec.effectMc = ch;
							};
						};
					};
				};

				// 2. Tick & render smooth Hue-Wheel rotation on all active players
				for (var ap:* in m_active)
				{
					var st:Object = m_active[ap];
					var eff:DisplayObject = st.effectMc as DisplayObject;
					var mc:DisplayObject = ap ? (ap.MC as DisplayObject) : null;
					var isDead:Boolean = false;
					var isInvinc:Boolean = true;
					try { isDead = Boolean(ap.Dead); } catch (e1:*) {};
					try { isInvinc = Boolean(ap.Invincible); } catch (e2:*) {};

					// Engine removes effectMc from parent the exact frame Starman timer expires!
					if (!mc || !eff || !eff.parent || isDead || !isInvinc || st.remain <= 0)
					{
						EngineRefs.gameLog("[starman] effect end");
						restorePlayer(ap, st);
						delete m_active[ap];
						continue;
					};

					eff.visible = false;
					eff.alpha = 0;

					st.remain--;
					// Smooth continuous hue wheel spin; ~2x faster in the final ~2.3s as warning cue
					var degStep:Number = (st.remain <= 70) ? 34 : 18;
					st.hue = (st.hue + degStep) % 360;

					applyHueWheel(ap, mc, st);
				};
			}
			catch (frameErr:*)
			{
			};
		}

		private function findClosestInvinciblePlayer(players:*, ex:Number, ey:Number):*
		{
			var best:* = null;
			var bestD:Number = 420;
			for (var i:int = 0; i < players.length; i++)
			{
				var p:* = players[i];
				if (!p || !p.MC) continue;
				var inv:Boolean = false;
				var dead:Boolean = false;
				try { inv = Boolean(p.Invincible); } catch (e1:*) {};
				try { dead = Boolean(p.Dead); } catch (e2:*) {};
				if (!inv || dead) continue;
				var dx:Number = p.MC.x - ex;
				var dy:Number = (p.MC.y - 30) - ey;
				var d:Number = Math.sqrt(dx * dx + dy * dy);
				if (d < bestD)
				{
					bestD = d;
					best = p;
				};
			};
			return best;
		}

		private function getPlayerHudPa(p:*):DisplayObject
		{
			try
			{
				var hb:* = p ? p.HealthBox : null;
				if (hb && hb.charHead) return hb.charHead as DisplayObject;
			}
			catch (err:*)
			{
			};
			return null;
		}

		private function applyHueWheel(p:*, mc:DisplayObject, st:Object):void
		{
			// Keep neutral ColorTransform so Character's invincibility white-flash doesn't wash out the colorize cycle.
			mc.transform.colorTransform = new ColorTransform(1, 1, 1, mc.alpha, 0, 0, 0, 0);

			var cf:ColorMatrixFilter = buildColorizeFilter(Number(st.hue));
			var orig:Array = st.origFilters as Array;
			var nextFilters:Array = orig ? orig.concat() : [];
			nextFilters.push(cf);
			mc.filters = nextFilters;

			// Sync the exact same colorize filter onto the player's HUD PA portrait!
			var pa:DisplayObject = getPlayerHudPa(p);
			if (pa)
			{
				if (st.paClip !== pa)
				{
					st.paClip = pa;
					st.origPaFilters = pa.filters ? pa.filters.concat() : [];
				};
				var origPa:Array = st.origPaFilters as Array;
				var nextPa:Array = origPa ? origPa.concat() : [];
				nextPa.push(cf);
				pa.filters = nextPa;
			};
		}

		/**
		 * Monochrome duotone/colorize matrix: maps pixel luminance (L) into shades of a single
		 * vivid hue (black outlines stay pure black, midtones are rich color, highlights pop bright).
		 */
		private static function buildColorizeFilter(hueDeg:Number):ColorMatrixFilter
		{
			var h:Number = ((hueDeg % 360) + 360) % 360;
			var sector:Number = h / 60;
			var i:int = int(Math.floor(sector));
			var f:Number = sector - i;
			var tr:Number = 0;
			var tg:Number = 0;
			var tb:Number = 0;
			switch (i)
			{
				case 0: tr = 1;     tg = f;     tb = 0;     break;
				case 1: tr = 1 - f; tg = 1;     tb = 0;     break;
				case 2: tr = 0;     tg = 1;     tb = f;     break;
				case 3: tr = 0;     tg = 1 - f; tb = 1;     break;
				case 4: tr = f;     tg = 0;     tb = 1;     break;
				default: tr = 1;    tg = 0;     tb = 1 - f; break;
			};

			// Gain per channel: base tint keeps highlights bright & legible, colorMul gives vivid monochrome saturation
			var gr:Number = 0.16 + 1.18 * tr;
			var gg:Number = 0.16 + 1.18 * tg;
			var gb:Number = 0.16 + 1.18 * tb;

			var m:Array = [
				LUMA_R * gr, LUMA_G * gr, LUMA_B * gr, 0, 0,
				LUMA_R * gg, LUMA_G * gg, LUMA_B * gg, 0, 0,
				LUMA_R * gb, LUMA_G * gb, LUMA_B * gb, 0, 0,
				0,           0,           0,           1, 0
			];
			return new ColorMatrixFilter(m);
		}

		private function restorePlayer(p:*, st:Object):void
		{
			if (!p || !st) return;
			try
			{
				var mc:DisplayObject = p.MC as DisplayObject;
				if (mc)
				{
					mc.transform.colorTransform = new ColorTransform(1, 1, 1, mc.alpha, 0, 0, 0, 0);
					var orig:Array = st.origFilters as Array;
					mc.filters = orig ? orig.concat() : [];
				};
				var pa:DisplayObject = (st.paClip as DisplayObject) || getPlayerHudPa(p);
				if (pa)
				{
					var origPa:Array = st.origPaFilters as Array;
					pa.filters = origPa ? origPa.concat() : [];
				};
			}
			catch (err:*)
			{
			};
			st.origFilters = null;
			st.paClip = null;
			st.origPaFilters = null;
		}
	}
}
