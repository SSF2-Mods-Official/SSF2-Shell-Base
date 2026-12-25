package
{
	import flash.display.DisplayObject;
	import flash.display.Sprite;
	import flash.geom.Rectangle;

	/**
	 * Smart CPU Recovery for dynamic / moving-platform stages (Poke Floats,
	 * RoA Workshop stages, scrolling stages) — optimized for ~0ms CPU overhead:
	 *
	 *  - DeathBounds cached once per match.
	 *  - Active platforms scanned once every 3 frames (10 Hz) shared across ALL CPUs
	 *    into pre-allocated flat Vectors (zero per-frame Array/Object/String allocations).
	 *  - Early-exits on static stages when grounded and away from blastzones.
	 *  - Keeps float velocity prediction, sinking-float abandonment, edge braking,
	 *    solid-underside clearance, and decisive jump/Up-B recovery.
	 */
	public class DynamicAiRecoveryMod extends Sprite
	{
		private static const MOD_ID:String = "dynamic_ai_recovery";
		private static const SAVE_ENABLED_KEY:String = "dynamic_ai_recovery.enabled";

		private static const LEAD_FRAMES:Number = 16.0;
		private static const SCAN_STRIDE:int = 3;
		private static const MAX_PLATS:int = 64;

		private var m_host:*;
		private var m_enabled:Boolean;
		private var m_tickByPlayer:Vector.<int>;

		// Cached death bounds (computed once per match)
		private var m_deathCached:Boolean;
		private var m_dLeft:Number;
		private var m_dRight:Number;
		private var m_dTop:Number;
		private var m_dBottom:Number;

		// Shared per-frame (10 Hz) active platform cache (flat Vectors, zero allocations)
		private var m_lastScanFrame:int;
		private var m_hasMovingPlats:Boolean;
		private var m_pCount:int;
		private var m_pLeft:Vector.<Number>;
		private var m_pRight:Vector.<Number>;
		private var m_pTop:Vector.<Number>;
		private var m_pBot:Vector.<Number>;
		private var m_pVx:Vector.<Number>;
		private var m_pVy:Vector.<Number>;
		private var m_pSolid:Vector.<Boolean>;

		// Previous position tracking by flat slot index (terrains 0..127, platforms 128..255)
		private var m_prevX:Vector.<Number>;
		private var m_prevY:Vector.<Number>;
		private var m_prevVx:Vector.<Number>;
		private var m_prevVy:Vector.<Number>;
		private var m_prevFrame:Vector.<int>;

		public function DynamicAiRecoveryMod()
		{
			super();
			m_host = null;
			m_enabled = true;
			m_tickByPlayer = new Vector.<int>(16, true);

			m_pLeft = new Vector.<Number>(MAX_PLATS, true);
			m_pRight = new Vector.<Number>(MAX_PLATS, true);
			m_pTop = new Vector.<Number>(MAX_PLATS, true);
			m_pBot = new Vector.<Number>(MAX_PLATS, true);
			m_pVx = new Vector.<Number>(MAX_PLATS, true);
			m_pVy = new Vector.<Number>(MAX_PLATS, true);
			m_pSolid = new Vector.<Boolean>(MAX_PLATS, true);

			m_prevX = new Vector.<Number>(256, true);
			m_prevY = new Vector.<Number>(256, true);
			m_prevVx = new Vector.<Number>(256, true);
			m_prevVy = new Vector.<Number>(256, true);
			m_prevFrame = new Vector.<int>(256, true);

			resetMatchState();
		}

		private function resetMatchState():void
		{
			var i:int;
			for (i = 0; i < 16; i++) m_tickByPlayer[i] = 0;
			for (i = 0; i < 256; i++)
			{
				m_prevFrame[i] = -1;
				m_prevVx[i] = 0;
				m_prevVy[i] = 0;
			}
			m_deathCached = false;
			m_dLeft = -600;
			m_dRight = 600;
			m_dTop = -400;
			m_dBottom = 400;
			m_lastScanFrame = -999;
			m_hasMovingPlats = false;
			m_pCount = 0;
		}

		public function onBoot(host:*):void
		{
			m_host = host;
			if (!host) return;
			loadEnabled();
			host.addHook("MATCH_START", onMatchStart);
			host.addHook("MATCH_END", onMatchEnd);
			host.addHook("AI_DECIDE", onAiDecide);
			host.addEventListener("mod_menu.ready", onMenuReady);
			registerMenu();
		}

		public function onBootEnd():void
		{
			resetMatchState();
			if (m_host)
			{
				try
				{
					m_host["removeHook"]("MATCH_START", onMatchStart);
					m_host["removeHook"]("MATCH_END", onMatchEnd);
					m_host["removeHook"]("AI_DECIDE", onAiDecide);
					m_host["removeEventListener"]("mod_menu.ready", onMenuReady);
					m_host.emit("mod_menu.unregister", {"id": MOD_ID});
				}
				catch (err:*) {}
			}
			m_host = null;
		}

		private function loadEnabled():void
		{
			m_enabled = true;
			if (!m_host) return;
			try
			{
				var v:* = m_host.saveExtGet(SAVE_ENABLED_KEY, true);
				m_enabled = (v !== false && v !== "false" && v !== 0);
			}
			catch (err:*) {}
		}

		private function saveEnabled():void
		{
			if (!m_host) return;
			try { m_host.saveExtSet(SAVE_ENABLED_KEY, m_enabled); } catch (err:*) {}
		}

		private function onMenuReady(e:*):void
		{
			registerMenu();
		}

		private function registerMenu():void
		{
			if (!m_host) return;
			try
			{
				m_host.emit("mod_menu.register", {
					"id": MOD_ID,
					"label": "Smart CPU Recovery: " + (m_enabled ? "On" : "Off"),
					"section": "Extras",
					"notes": "Guides CPUs to stay on and recover onto active platforms on dynamic/moving stages like Poke Floats.",
					"onSelect": toggleEnabled
				});
			}
			catch (err:*) {}
		}

		private function toggleEnabled():void
		{
			m_enabled = !m_enabled;
			saveEnabled();
			registerMenu();
			try
			{
				if (m_host)
				{
					m_host.emit("mod_menu.toast", {"text": "Smart CPU Recovery: " + (m_enabled ? "On" : "Off")});
				}
			}
			catch (err:*) {}
		}

		private function onMatchStart(args:*):void
		{
			resetMatchState();
		}

		private function onMatchEnd(args:*):void
		{
			resetMatchState();
		}

		private function ensureDeathBounds(stage:*, stageRef:DisplayObject):void
		{
			if (m_deathCached) return;
			m_deathCached = true;
			try
			{
				var db:DisplayObject = stage.DeathBounds as DisplayObject;
				if (db)
				{
					var r:Rectangle = db.getBounds(stageRef);
					if (r && r.width > 50 && r.height > 50)
					{
						m_dLeft = r.left;
						m_dRight = r.right;
						m_dTop = r.top;
						m_dBottom = r.bottom;
					}
				}
			}
			catch (err:*) {}
		}

		private function refreshPlatformCache(stage:*, stageRef:DisplayObject, stageFrame:int):void
		{
			if (stageFrame - m_lastScanFrame < SCAN_STRIDE && m_lastScanFrame >= 0)
			{
				return;
			}
			m_lastScanFrame = stageFrame;
			m_pCount = 0;

			scanPlatVector(stage.Terrains, stageRef, stageFrame, 0, true);
			scanPlatVector(stage.Platforms, stageRef, stageFrame, 128, false);
		}

		private function scanPlatVector(vec:*, stageRef:DisplayObject, stageFrame:int, slotBase:int, isSolid:Boolean):void
		{
			if (!vec) return;
			var len:int = vec.length;
			var i:int;
			for (i = 0; i < len && m_pCount < MAX_PLATS; i++)
			{
				var plat:* = vec[i];
				if (!plat) continue;
				var mc:DisplayObject = plat.Container as DisplayObject;
				if (!mc || mc.y > 5000 || mc.y < -5000) continue;

				var r:Rectangle = mc.getBounds(stageRef);
				if (!r || r.width < 12 || r.height < 2) continue;
				if (r.top > m_dBottom - 16 || r.bottom < m_dTop + 16 || r.right < m_dLeft + 16 || r.left > m_dRight - 16)
				{
					continue;
				}

				var slot:int = slotBase + (i < 128 ? i : 127);
				var pvx:Number = 0;
				var pvy:Number = 0;
				var prevF:int = m_prevFrame[slot];
				if (prevF >= 0)
				{
					var df:int = stageFrame - prevF;
					if (df > 0 && df <= 10)
					{
						var nvx:Number = (r.x - m_prevX[slot]) / df;
						var nvy:Number = (r.y - m_prevY[slot]) / df;
						if (nvx > -25 && nvx < 25 && nvy > -25 && nvy < 25)
						{
							pvx = m_prevVx[slot] * 0.5 + nvx * 0.5;
							pvy = m_prevVy[slot] * 0.5 + nvy * 0.5;
							if (pvx > 0.08 || pvx < -0.08 || pvy > 0.08 || pvy < -0.08)
							{
								m_hasMovingPlats = true;
							}
						}
					}
				}
				m_prevX[slot] = r.x;
				m_prevY[slot] = r.y;
				m_prevVx[slot] = pvx;
				m_prevVy[slot] = pvy;
				m_prevFrame[slot] = stageFrame;

				var idx:int = m_pCount++;
				m_pLeft[idx] = r.left;
				m_pRight[idx] = r.right;
				m_pTop[idx] = r.top;
				m_pBot[idx] = r.bottom;
				m_pVx[idx] = pvx;
				m_pVy[idx] = pvy;
				m_pSolid[idx] = isSolid;
			}
		}

		private function onAiDecide(args:*):void
		{
			if (!m_enabled || !args) return;
			var ai:* = args["ai"];
			var player:* = args["player"];
			var stage:* = args["stage"];
			if (!ai || !player || !stage) return;

			var keys:* = ai.ControlsObj;
			if (!keys || player.StandBy) return;

			var grounded:Boolean = Boolean(player.OnPlatform || (player.CollisionObj && player.CollisionObj.ground));
			var px:Number = Number(player.X);
			var py:Number = Number(player.Y);

			// Fast exit on static stages when grounded & safely inside the blastzones (zero work!).
			if (grounded && m_deathCached && !m_hasMovingPlats
				&& px > m_dLeft + 110 && px < m_dRight - 110 && py < m_dBottom - 100)
			{
				return;
			}

			var stageRef:DisplayObject = stage.StageRef as DisplayObject;
			if (!stageRef) return;

			ensureDeathBounds(stage, stageRef);
			refreshPlatformCache(stage, stageRef, int(stage.ElapsedFrames));

			if (m_pCount == 0) return;

			var vy:Number = Number(player.YSpeed);
			var hasGroundBelow:Boolean = false;
			var standIdx:int = -1;
			var bestStandDist:Number = 1e9;

			var bestScore:Number = 1e12;
			var bestX:Number = 0;
			var bestY:Number = 0;
			var bestLeft:Number = 0;
			var bestRight:Number = 0;
			var bestTop:Number = 0;
			var bestIsSolid:Boolean = false;
			var foundTarget:Boolean = false;

			var i:int;
			for (i = 0; i < m_pCount; i++)
			{
				var rLeft:Number = m_pLeft[i];
				var rRight:Number = m_pRight[i];
				var rTop:Number = m_pTop[i];
				var rBot:Number = m_pBot[i];
				var pvx:Number = m_pVx[i];
				var pvy:Number = m_pVy[i];

				if (px >= rLeft - 8 && px <= rRight + 8 && rBot >= py - 12 && rTop <= m_dBottom - 36)
				{
					if (rLeft < m_dRight - 40 && rRight > m_dLeft + 40)
					{
						hasGroundBelow = true;
						var sd:Number = rTop - py;
						if (sd < 0) sd = -sd;
						if (sd < bestStandDist)
						{
							bestStandDist = sd;
							standIdx = i;
						}
					}
				}

				var predLeft:Number = rLeft + pvx * LEAD_FRAMES;
				var predRight:Number = rRight + pvx * LEAD_FRAMES;
				var predTop:Number = rTop + pvy * LEAD_FRAMES;

				if (predTop > m_dBottom - 35 || predRight < m_dLeft + 30 || predLeft > m_dRight - 30)
				{
					continue;
				}

				var rw:Number = rRight - rLeft;
				var inset:Number = rw * 0.28;
				if (inset > 26) inset = 26;
				var tx:Number = clamp(px, predLeft + inset, predRight - inset);
				var ty:Number = predTop;

				var edgePenalty:Number = 0;
				if (tx < m_dLeft + 110) edgePenalty += (m_dLeft + 110 - tx) * 3.5;
				if (tx > m_dRight - 110) edgePenalty += (tx - (m_dRight - 110)) * 3.5;
				if (ty > m_dBottom - 100) edgePenalty += (ty - (m_dBottom - 100)) * 5.0;
				if (pvy > 0.15) edgePenalty += pvy * 140.0;
				else if (pvy < -0.15) edgePenalty -= 30.0;

				var dx:Number = tx - px;
				var dy:Number = ty - py;
				var score:Number = (dx < 0 ? -dx : dx) + (dy < 0 ? -dy : dy) * 1.3 + edgePenalty;
				if (score < bestScore)
				{
					bestScore = score;
					bestX = tx;
					bestY = ty;
					bestLeft = predLeft;
					bestRight = predRight;
					bestTop = predTop;
					bestIsSolid = m_pSolid[i];
					foundTarget = true;
				}
			}

			if (!foundTarget) return;

			if (grounded)
			{
				var ridingDanger:Boolean = (px < m_dLeft + 85 || px > m_dRight - 85 || py > m_dBottom - 80);
				if (!ridingDanger && standIdx >= 0 && m_pCount > 1)
				{
					if (m_pVy[standIdx] > 0.2 && py > m_dBottom - 140 && bestY < py - 25)
					{
						ridingDanger = true;
					}
				}
				if (ridingDanger)
				{
					steerAirborne(keys, player, px, py, vy, bestX, bestY, bestLeft, bestRight, bestTop, bestIsSolid, true);
					return;
				}

				// Proactive edge braking on moving stages
				if (m_hasMovingPlats && standIdx >= 0)
				{
					var sLeft:Number = m_pLeft[standIdx];
					var sRight:Number = m_pRight[standIdx];
					if (px < sLeft + 26 && keys.LEFT)
					{
						keys.LEFT = false;
						keys.DASH = false;
						keys.BUTTON2 = false;
						if (px < sLeft + 12) keys.RIGHT = true;
					}
					else if (px > sRight - 26 && keys.RIGHT)
					{
						keys.RIGHT = false;
						keys.DASH = false;
						keys.BUTTON2 = false;
						if (px > sRight - 12) keys.LEFT = true;
					}
				}
				return;
			}

			if (hasGroundBelow && py < m_dBottom - 95)
			{
				return;
			}

			var adx:Number = bestX - px;
			if (adx < 0) adx = -adx;
			if (py <= bestY - 14 && adx <= 55 && vy < 1.5)
			{
				return;
			}

			steerAirborne(keys, player, px, py, vy, bestX, bestY, bestLeft, bestRight, bestTop, bestIsSolid, false);
		}

		private function steerAirborne(
			keys:*,
			player:*,
			px:Number,
			py:Number,
			vy:Number,
			targetX:Number,
			targetY:Number,
			platLeft:Number,
			platRight:Number,
			platTop:Number,
			isSolid:Boolean,
			forceJump:Boolean
		):void
		{
			var pid:int = int(player.ID) & 15;
			var tick:int = m_tickByPlayer[pid] + 1;
			m_tickByPlayer[pid] = tick;

			var hasJump:Boolean = Boolean(player.HasMidAirJumps);

			var steerX:Number = targetX;
			if (isSolid && !forceJump && py > platTop + 20 && px > platLeft - 24 && px < platRight + 24)
			{
				var leftExit:Number = platLeft - 38;
				var rightExit:Number = platRight + 38;
				var leftSafe:Boolean = (leftExit > m_dLeft + 40);
				var rightSafe:Boolean = (rightExit < m_dRight - 40);
				if (leftSafe && rightSafe)
				{
					var dl:Number = px - leftExit; if (dl < 0) dl = -dl;
					var dr:Number = px - rightExit; if (dr < 0) dr = -dr;
					steerX = (dl <= dr) ? leftExit : rightExit;
				}
				else if (leftSafe) steerX = leftExit;
				else if (rightSafe) steerX = rightExit;
			}

			keys.BUTTON1 = false;
			keys.BUTTON2 = false;
			keys.SHIELD = false;
			keys.GRAB = false;
			keys.DOWN = false;
			keys.UP = false;
			keys.JUMP = false;
			keys.DASH = false;

			var dx:Number = steerX - px;
			if (dx > 10)
			{
				keys.RIGHT = true;
				keys.LEFT = false;
			}
			else if (dx < -10)
			{
				keys.LEFT = true;
				keys.RIGHT = false;
			}
			else
			{
				keys.LEFT = false;
				keys.RIGHT = false;
			}

			if (forceJump)
			{
				keys.JUMP = ((tick & 3) < 2);
				return;
			}

			if (hasJump)
			{
				if (py > targetY - 22 || vy > 2.8)
				{
					keys.JUMP = ((tick & 3) < 2);
				}
			}
			else if (py > targetY - 12 && vy > 0.0)
			{
				keys.UP = true;
				keys.BUTTON2 = ((tick & 3) < 2);
			}
		}

		private static function clamp(val:Number, lo:Number, hi:Number):Number
		{
			if (val < lo) return lo;
			if (val > hi) return hi;
			return val;
		}
	}
}
