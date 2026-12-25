package
{
	import ssf2mm.shared.EngineRefs;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.display.Stage;
	import flash.events.Event;
	import flash.events.KeyboardEvent;
	import flash.system.System;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;
	import flash.utils.getTimer;

	/**
	 * Lightweight 8-player frame profiler (zero engine patches).
	 * Splits every frame into:
	 *   - AS-Logic (StageData.PERFORMALL: gameTickStart -> gameTickEnd)
	 *   - Other-AS (mods/input/other ENTER_FRAME handlers)
	 *   - Render/Idle (Flash CPU rasterizer + GC + vsync/frame sleep)
	 *
	 * Press Ctrl+Shift+P to hide/show overlay.
	 * Logs a rolling 3-second summary to game.log during matches.
	 */
	public class FrameProfilerMod extends Sprite
	{
		private static const MOD_ID:String = "frame_profiler";

		private var m_host:*;
		private var m_stage:Stage;
		private var m_root:MovieClip;
		private var m_efTarget:MovieClip;
		private var m_visible:Boolean;
		private var m_badge:TextField;

		private var m_stageData:*;
		private var m_boundEventMgr:*;

		// Per-frame timestamps
		private var m_prevEfStart:int;
		private var m_prevEfEnd:int;
		private var m_efStart:int;
		private var m_tickStart:int;
		private var m_tickEnd:int;
		private var m_hasTickThisFrame:Boolean;

		// Rolling accumulators (500ms UI window + 3000ms log window)
		private var m_frames:int;
		private var m_sumFrameMs:Number;
		private var m_sumLogicMs:Number;
		private var m_sumOtherMs:Number;
		private var m_sumRenderMs:Number;
		private var m_peakLogicMs:int;
		private var m_peakRenderMs:int;
		private var m_peakFrameMs:int;
		private var m_lastUiMs:int;
		private var m_lastLogMs:int;

		// 3-second log accumulators
		private var m_logFrames:int;
		private var m_logFrameMs:Number;
		private var m_logLogicMs:Number;
		private var m_logOtherMs:Number;
		private var m_logRenderMs:Number;
		private var m_logPeakLogic:int;
		private var m_logPeakRender:int;

		public function FrameProfilerMod()
		{
			super();
			m_visible = true;
			m_prevEfStart = 0;
			m_prevEfEnd = 0;
			m_efStart = 0;
			m_tickStart = 0;
			m_tickEnd = 0;
			m_hasTickThisFrame = false;
			resetAccum();
			resetLogAccum();
			m_lastUiMs = getTimer();
			m_lastLogMs = m_lastUiMs;
		}

		public function onBoot(host:*):void
		{
			m_host = host;
			if (!host) return;
			host.addHook("MATCH_START", onMatchStart);
			host.addHook("MATCH_END", onMatchEnd);
			host.addHook("MODE_END", onMatchEnd);

			try
			{
				var mainCls:* = EngineRefs.Main;
				if (mainCls && mainCls.Root && mainCls.Root.stage)
				{
					m_root = mainCls.Root as MovieClip;
					m_stage = mainCls.Root.stage;
					m_stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyDown, false, 0, true);
					attachEfTarget(m_root);
					createBadge();
				}
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[frame_profiler] boot err: " + err);
			}
		}

		public function onBootEnd():void
		{
			unbindStageData();
			if (m_stage)
			{
				m_stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
			}
			attachEfTarget(null);
			if (m_badge && m_badge.parent) m_badge.parent.removeChild(m_badge);
			m_badge = null;
			if (m_host)
			{
				try
				{
					m_host["removeHook"]("MATCH_START", onMatchStart);
					m_host["removeHook"]("MATCH_END", onMatchEnd);
					m_host["removeHook"]("MODE_END", onMatchEnd);
				}
				catch (err:*) {}
			}
			m_host = null;
		}

		private function onKeyDown(e:KeyboardEvent):void
		{
			// Ctrl + Shift + P toggles overlay
			if (e.ctrlKey && e.shiftKey && e.keyCode == 80)
			{
				m_visible = !m_visible;
				if (m_badge) m_badge.visible = m_visible;
			}
		}

		private function onMatchStart(args:*):void
		{
			unbindStageData();
			resetAccum();
			resetLogAccum();
			bindStageData();
		}

		private function onMatchEnd(args:*):void
		{
			unbindStageData();
		}

		private function getStageData():*
		{
			try
			{
				var gc:* = EngineRefs.GameController;
				return gc ? gc.stageData : null;
			}
			catch (err:*) {}
			return null;
		}

		private function attachEfTarget(target:MovieClip):void
		{
			if (m_efTarget == target) return;
			if (m_efTarget)
			{
				m_efTarget.removeEventListener(Event.ENTER_FRAME, onEfStart);
				m_efTarget.removeEventListener(Event.ENTER_FRAME, onEfEnd);
			}
			m_efTarget = target;
			if (m_efTarget)
			{
				m_efTarget.addEventListener(Event.ENTER_FRAME, onEfStart, false, 10000, true);
				m_efTarget.addEventListener(Event.ENTER_FRAME, onEfEnd, false, -10000, true);
			}
		}

		private function bindStageData():void
		{
			var sd:* = getStageData();
			if (!sd || sd == m_stageData) return;
			unbindStageData();
			m_stageData = sd;
			try
			{
				if (sd.RootRef) attachEfTarget(sd.RootRef as MovieClip);
				var em:* = sd.EventManagerObj;
				if (em)
				{
					em.addEventListener("gameTickStart", onTickStart);
					em.addEventListener("gameTickEnd", onTickEnd);
					m_boundEventMgr = em;
				}
			}
			catch (err:*) {}
		}

		private function unbindStageData():void
		{
			if (m_boundEventMgr)
			{
				try
				{
					m_boundEventMgr.removeEventListener("gameTickStart", onTickStart);
					m_boundEventMgr.removeEventListener("gameTickEnd", onTickEnd);
				}
				catch (err:*) {}
			}
			m_boundEventMgr = null;
			m_stageData = null;
			if (m_root) attachEfTarget(m_root);
		}

		private function onTickStart(e:*):void
		{
			m_tickStart = getTimer();
		}

		private function onTickEnd(e:*):void
		{
			m_tickEnd = getTimer();
			m_hasTickThisFrame = true;
		}

		private function onEfStart(e:Event):void
		{
			var now:int = getTimer();
			if (m_prevEfStart > 0)
			{
				var frameMs:int = now - m_prevEfStart;
				var renderMs:int = (m_prevEfEnd > 0) ? (now - m_prevEfEnd) : 0;
				if (renderMs < 0) renderMs = 0;

				m_sumFrameMs += frameMs;
				m_sumRenderMs += renderMs;
				if (frameMs > m_peakFrameMs) m_peakFrameMs = frameMs;
				if (renderMs > m_peakRenderMs) m_peakRenderMs = renderMs;

				if (m_stageData)
				{
					m_logFrameMs += frameMs;
					m_logRenderMs += renderMs;
					if (renderMs > m_logPeakRender) m_logPeakRender = renderMs;
				}
			}
			m_prevEfStart = now;
			m_efStart = now;
			m_hasTickThisFrame = false;

			// Late-bind if match started after boot
			var sd:* = getStageData();
			if (sd && sd != m_stageData) bindStageData();
			else if (!sd && m_stageData) unbindStageData();
		}

		private function onEfEnd(e:Event):void
		{
			var now:int = getTimer();
			var totalAsMs:int = now - m_efStart;
			var logicMs:int = m_hasTickThisFrame ? (m_tickEnd - m_tickStart) : 0;
			if (logicMs < 0) logicMs = 0;
			var otherMs:int = totalAsMs - logicMs;
			if (otherMs < 0) otherMs = 0;

			m_frames++;
			m_sumLogicMs += logicMs;
			m_sumOtherMs += otherMs;
			if (logicMs > m_peakLogicMs) m_peakLogicMs = logicMs;

			if (m_stageData)
			{
				m_logFrames++;
				m_logLogicMs += logicMs;
				m_logOtherMs += otherMs;
				if (logicMs > m_logPeakLogic) m_logPeakLogic = logicMs;
			}

			m_prevEfEnd = now;

			// Refresh UI every 500ms
			if (now - m_lastUiMs >= 500 && m_frames > 0)
			{
				updateBadge();
				resetAccum();
				m_lastUiMs = now;
			}

			// Write 3-second match summary to game.log
			if (m_stageData && now - m_lastLogMs >= 3000 && m_logFrames > 0)
			{
				logMatchSummary();
				resetLogAccum();
				m_lastLogMs = now;
			}
		}

		private function resetAccum():void
		{
			m_frames = 0;
			m_sumFrameMs = 0;
			m_sumLogicMs = 0;
			m_sumOtherMs = 0;
			m_sumRenderMs = 0;
			m_peakLogicMs = 0;
			m_peakRenderMs = 0;
			m_peakFrameMs = 0;
		}

		private function resetLogAccum():void
		{
			m_logFrames = 0;
			m_logFrameMs = 0;
			m_logLogicMs = 0;
			m_logOtherMs = 0;
			m_logRenderMs = 0;
			m_logPeakLogic = 0;
			m_logPeakRender = 0;
		}

		private function buildSceneInfo():String
		{
			var sd:* = m_stageData;
			var res:String = m_stage ? (m_stage.stageWidth + "x" + m_stage.stageHeight + " " + m_stage.quality) : "";
			if (!sd) return "MENU | " + res;

			var nChars:int = 0;
			var nFilters:int = 0;
			var nProjs:int = 0;
			var nFx:int = 0;
			var shadowsOn:Boolean = false;
			try
			{
				if (sd.Characters)
				{
					nChars = sd.Characters.length;
					for (var i:int = 0; i < nChars; i++)
					{
						var ch:* = sd.Characters[i];
						if (ch && ch.MC && ch.MC.filters && ch.MC.filters.length > 0) nFilters++;
					}
				}
				if (sd.Projectiles) nProjs = sd.Projectiles.length;
				if (sd.StageEffectsRef) nFx = sd.StageEffectsRef.numChildren;
				if ("getQualitySettings" in sd)
				{
					var qs:Object = sd.getQualitySettings();
					if (qs) shadowsOn = Boolean(qs.shadows);
				}
			}
			catch (err:*) {}
			return nChars + "P | filters:" + nFilters + " | shadows:" + (shadowsOn ? "ON" : "OFF") + " | projs:" + nProjs + " | fx:" + nFx + " | " + res;
		}

		private function updateBadge():void
		{
			if (!m_badge || m_frames <= 0) return;
			var avgFrame:Number = m_sumFrameMs / m_frames;
			var fps:Number = (avgFrame > 0.1) ? (1000.0 / avgFrame) : 0;
			var avgLogic:Number = m_sumLogicMs / m_frames;
			var avgOther:Number = m_sumOtherMs / m_frames;
			var avgRender:Number = m_sumRenderMs / m_frames;
			var memMB:Number = System.totalMemory / (1024.0 * 1024.0);

			m_badge.text =
				"PROF | " + fps.toFixed(1) + " FPS (" + avgFrame.toFixed(1) + "ms) | Logic:" + avgLogic.toFixed(1) + "ms OtherAS:" + avgOther.toFixed(1) + "ms Render/Idle:" + avgRender.toFixed(1) + "ms\n" +
				"PEAK | Frame:" + m_peakFrameMs + "ms Logic:" + m_peakLogicMs + "ms Render:" + m_peakRenderMs + "ms | Mem:" + memMB.toFixed(0) + "MB\n" +
				buildSceneInfo() + " [Ctrl+Shift+P]";
		}

		private function logMatchSummary():void
		{
			var avgFrame:Number = m_logFrameMs / m_logFrames;
			var fps:Number = (avgFrame > 0.1) ? (1000.0 / avgFrame) : 0;
			var avgLogic:Number = m_logLogicMs / m_logFrames;
			var avgOther:Number = m_logOtherMs / m_logFrames;
			var avgRender:Number = m_logRenderMs / m_logFrames;
			var memMB:Number = System.totalMemory / (1024.0 * 1024.0);

			EngineRefs.gameLog(
				"[frame_profiler] fps=" + fps.toFixed(1) +
				" frame=" + avgFrame.toFixed(1) + "ms" +
				" logic=" + avgLogic.toFixed(1) + "ms(pk=" + m_logPeakLogic + ")" +
				" otherAS=" + avgOther.toFixed(1) + "ms" +
				" render=" + avgRender.toFixed(1) + "ms(pk=" + m_logPeakRender + ")" +
				" mem=" + memMB.toFixed(0) + "MB | " + buildSceneInfo()
			);
		}

		private function createBadge():void
		{
			if (!m_stage || m_badge) return;
			m_badge = new TextField();
			m_badge.autoSize = TextFieldAutoSize.LEFT;
			m_badge.multiline = true;
			m_badge.selectable = false;
			m_badge.mouseEnabled = false;
			m_badge.background = true;
			m_badge.backgroundColor = 0x000000;
			m_badge.alpha = 0.78;
			m_badge.defaultTextFormat = new TextFormat("_typewriter", 11, 0x00FFAA, true);
			m_badge.x = 6;
			m_badge.y = 4;
			m_badge.visible = m_visible;
			m_stage.addChild(m_badge);
		}
	}
}
