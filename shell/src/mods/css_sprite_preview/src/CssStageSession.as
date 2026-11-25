package
{
	import flash.display.DisplayObject;
	import flash.display.MovieClip;
	import flash.display.Stage;
	import flash.geom.Rectangle;
	import flash.utils.Dictionary;
	import flash.utils.getDefinitionByName;

	/**
	 * External CSS soft-stage session (doors-only engine).
	 * Select = prepareIdle (floor + FreezeKeys settle ticks, CSS chip unlocked).
	 * Idle ticks keep fighter grounded/animating without reading chip controls.
	 * TAUNT = activatePlayground (FreezeKeys off + PERFORMALL + chip lock).
	 * START / Esc = deactivatePort (idle again, chip unlocked).
	 */
	public class CssStageSession
	{
		/** Same portrait metrics as CssSpritePreviewMod.fitSprite (CSS box ~110x140). */
		private static const TARGET_W:Number = 110;
		private static const TARGET_H:Number = 140;
		/** Stage-local spawn — feet mid-portrait (parent nudge places the arena). */
		private static const SPAWN_X:Number = 0;
		private static const SPAWN_Y:Number = 34;
		private static const FLOOR_W:Number = 80;
		private static const FLOOR_H:Number = 16;
		/** Parent offset inside pic — a bit further up + left into the PA frame. */
		private static const PARENT_X_FRAC:Number = 0.40;
		/** Slightly above pic center so feet sit cleanly above the name plate. */
		private static const PARENT_Y_FRAC:Number = -0.02;
		/** Extra downward nudge (pixels in StageParent parent space). */
		private static const PARENT_Y_NUDGE:Number = 3;
		/** StageParent scale cap — ~25% larger than prior 0.72. */
		private static const FIT_SCALE_CAP:Number = 0.90;

		private var m_host:*;
		private var m_stageData:*;
		private var m_livePorts:Object = {};
		private var m_readyPorts:Object = {};
		private var m_floorMC:MovieClip = null;
		private var m_floorPlat:* = null;
		/** StageData is sealed — store floor clips here, not as dynamic props on sd. */
		private var m_floorByStage:Dictionary = new Dictionary(true);
		private var m_platByStage:Dictionary = new Dictionary(true);
		private var m_spawnY:Number = SPAWN_Y;
		private var m_spawnX:Number = SPAWN_X;
		/** Locked StageParent layout — Vcam must not overwrite these. Per StageData. */
		private var m_lockParentX:Number = 0;
		private var m_lockParentY:Number = 0;
		private var m_lockParentScale:Number = 1;
		private var m_lockByStage:Dictionary = new Dictionary(true);
		private var m_Utils:*;
		private var m_PlatformCls:Class;
		private var m_ResourceManager:*;
		/** Per-port toy phases: idle | grab | fling | ko_wait */
		private var m_toyPhase:Object = {};

		public function CssStageSession(host:*)
		{
			m_host = host;
			try
			{
				m_Utils = getDefinitionByName("com.mcleodgaming.ssf2.util.Utils");
			}
			catch (err:*)
			{
			};
			try
			{
				m_PlatformCls = (getDefinitionByName("com.mcleodgaming.ssf2.platforms.Platform") as Class);
			}
			catch (err2:*)
			{
			};
			try
			{
				m_ResourceManager = getDefinitionByName("com.mcleodgaming.ssf2.util.ResourceManager");
			}
			catch (err3:*)
			{
			};
		}

		public function attachHooks():void
		{
			if (!m_host)
			{
				return;
			};
			m_host.addHook("BEFORE_CHIP_UPDATE", onBeforeChipUpdate);
			m_host.addHook("CSS_READY_CONFIRM", onCssReadyConfirm);
		}

		public function detachHooks():void
		{
			if (!m_host)
			{
				return;
			};
			try
			{
				m_host["removeHook"]("BEFORE_CHIP_UPDATE", onBeforeChipUpdate);
				m_host["removeHook"]("CSS_READY_CONFIRM", onCssReadyConfirm);
			}
			catch (err:*)
			{
			};
		}

		public function setStageData(sd:*):void
		{
			if (m_stageData != sd)
			{
				m_floorMC = null;
				m_floorPlat = null;
			};
			m_stageData = sd;
			if (sd && m_floorByStage[sd])
			{
				m_floorMC = (m_floorByStage[sd] as MovieClip);
				m_floorPlat = m_platByStage[sd];
			};
			loadLocksForStage(sd);
		}

		public function get stageData():*
		{
			return (m_stageData);
		}

		public function get spawnX():Number
		{
			return (m_spawnX);
		}

		public function get spawnY():Number
		{
			return (m_spawnY);
		}

		public function isAnyLive():Boolean
		{
			var k:*;
			for (k in m_livePorts)
			{
				if (m_livePorts[k])
				{
					return (true);
				};
			};
			return (false);
		}

		public function isPortLive(port:int):Boolean
		{
			return (Boolean(m_livePorts[port]));
		}

		public function isPortReady(port:int):Boolean
		{
			return (Boolean(m_readyPorts[port]));
		}

		/**
		 * Select path: soft STAGE under CSS pic, invisible floor, place + settle.
		 * FreezeKeys on so CSS chip stays usable. Not live until TAUNT.
		 */
		public function prepareIdle(port:int, pic:MovieClip, character:*):Boolean
		{
			var sprite:MovieClip;
			if (!ensureArena(pic, character))
			{
				return (false);
			};
			try
			{
				if (m_stageData)
				{
					m_stageData.FreezeKeys = true;
					if (m_stageData.setCollisionsEnabled)
					{
						m_stageData.setCollisionsEnabled(true);
					};
				};
				// No settleMenuPreview — idle FLA scripts (Peach/Lloyd blink) #1009
				// without match StageData; arm-only is enough for CSS floor snap.
				placeIdle(character, false);
				sprite = (character.MC as MovieClip);
				if (sprite)
				{
					trace("[CssStageSession] prepareIdle port=" + port
						+ " spawn=(" + m_spawnX + "," + m_spawnY + ")"
						+ " sprite=(" + sprite.x + "," + sprite.y + ")"
						+ " visible=" + sprite.visible
						+ " parent=" + ((sprite.parent) ? sprite.parent.name : "null"));
				};
				m_livePorts[port] = false;
				m_readyPorts[port] = true;
				return (true);
			}
			catch (err:*)
			{
				trace("[CssStageSession] prepareIdle: " + err);
			};
			return (false);
		}

		/**
		 * TAUNT path: FreezeKeys off for full moveset, chip locked via BEFORE_CHIP_UPDATE
		 * (grab/shield still cycle costumes in CssSpritePreviewMod.pollCssPlaygroundInput).
		 */
		public function activatePlayground(port:int, pic:MovieClip, character:*):Boolean
		{
			// Keep the same fixed idle arena — do not re-measure pic (StageParent
			// inflates pic.height and would shove every port down via shared locks).
			try
			{
				if (m_stageData)
				{
					m_stageData.FreezeKeys = false;
					if (m_stageData.setCollisionsEnabled)
					{
						m_stageData.setCollisionsEnabled(true);
					};
				};
				loadLocksForStage(m_stageData);
				lockStageTransform();
				placeIdle(character, false);
				m_livePorts[port] = true;
				m_readyPorts[port] = true;
				return (true);
			}
			catch (err:*)
			{
				trace("[CssStageSession] activatePlayground: " + err);
			};
			return (false);
		}

		/** @deprecated */
		public function activateOnSelect(port:int, pic:MovieClip, character:*):Boolean
		{
			return (prepareIdle(port, pic, character));
		}

		public function deactivatePort(port:int, character:*=null, pic:MovieClip=null):void
		{
			m_livePorts[port] = false;
			if (m_stageData)
			{
				m_stageData.FreezeKeys = true;
			};
			if (!character)
			{
				m_readyPorts[port] = false;
				return;
			};
			try
			{
				if (pic)
				{
					ensureArena(pic, character);
					placeIdle(character, true);
				}
				else if (character.armMenuPreviewIdle)
				{
					character.XSpeed = 0;
					character.YSpeed = 0;
					character.armMenuPreviewIdle();
				};
			}
			catch (err:*)
			{
			};
			m_readyPorts[port] = Boolean(character);
			if (!isAnyLive() && m_stageData && m_stageData.setCollisionsEnabled)
			{
				// Keep collisions for idle settle ticks; only drop when no ready ports.
				if (!hasReadyPorts())
				{
					m_stageData.setCollisionsEnabled(false);
				};
			};
		}

		/** Drop idle/live flags when a port's Character is destroyed. */
		public function clearPort(port:int):void
		{
			m_livePorts[port] = false;
			m_readyPorts[port] = false;
			delete m_toyPhase[port];
		}

		public function setToyPhase(port:int, phase:String):void
		{
			if (!phase || phase == "idle")
			{
				delete m_toyPhase[port];
			}
			else
			{
				m_toyPhase[port] = phase;
			};
		}

		public function getToyPhase(port:int):String
		{
			return (m_toyPhase[port] ? String(m_toyPhase[port]) : "idle");
		}

		/**
		 * Exit side when mostly past a stage edge, or null if still on-screen.
		 * inset > 0 = KO once that many px of the fighter are still inside (snappy).
		 */
		public function getKoExitSide(character:*):String
		{
			var sprite:MovieClip;
			var b:Rectangle;
			var st:Stage;
			var inset:Number;
			var overflowL:Number;
			var overflowR:Number;
			var overflowT:Number;
			var overflowB:Number;
			sprite = (character ? (character.MC as MovieClip) : null);
			if (!sprite || !sprite.stage)
			{
				return (null);
			};
			try
			{
				st = sprite.stage;
				b = sprite.getBounds(st);
				inset = 28;
				overflowL = (inset - b.right);
				overflowR = (b.left - (st.stageWidth - inset));
				overflowT = (inset - b.bottom);
				overflowB = (b.top - (st.stageHeight - inset));
				if (overflowL <= 0 && overflowR <= 0 && overflowT <= 0 && overflowB <= 0)
				{
					return (null);
				};
				if (overflowL >= overflowR && overflowL >= overflowT && overflowL >= overflowB)
				{
					return ("left");
				};
				if (overflowR >= overflowT && overflowR >= overflowB)
				{
					return ("right");
				};
				if (overflowT >= overflowB)
				{
					return ("top");
				};
				return ("bottom");
			}
			catch (err:*)
			{
				return (null);
			};
			return (null);
		}

		/**
		 * True when fighter left the visible stage (screen space).
		 * Do NOT use StageParent local coords — those are tiny (±80) and fire
		 * fireworks while the sprite still looks on the CSS.
		 */
		public function isPastKoBounds(character:*):Boolean
		{
			return (getKoExitSide(character) != null);
		}

		/** Soft-respawn at spawn after toy KO. */
		public function respawnIdle(port:int, character:*, pic:MovieClip=null):void
		{
			setToyPhase(port, "idle");
			if (!character)
			{
				return;
			};
			try
			{
				if (character.setVisibility)
				{
					character.setVisibility(true);
				};
				placeIdle(character, false);
				if (pic)
				{
					prepareIdle(port, pic, character);
				};
			}
			catch (err:*)
			{
			};
		}

		/** Idle: PERFORMALL with FreezeKeys (grounded anim, no chip steal). */
		public function tickIdle(port:int, character:*):void
		{
			var mc:MovieClip;
			var phase:String;
			if (isPortLive(port) || !isPortReady(port) || !character)
			{
				return;
			};
			phase = getToyPhase(port);
			if (phase == "grab" || phase == "ko_wait")
			{
				return;
			};
			try
			{
				mc = (character.MC as MovieClip);
				if (!mc || !mc.parent || !mc.stage)
				{
					m_readyPorts[port] = false;
					return;
				};
				// Fling/drop: integrate velocity only — full PERFORMALL snaps to soft floor/spawn.
				if (phase == "fling")
				{
					tickFlingMotion(character, mc);
					return;
				};
				safeAdvanceStance(character);
			}
			catch (tickErr:*)
			{
				// Nested taunt frame scripts (#1009) must not kill CSS idle ticks.
				try
				{
					safeAdvanceStance(character);
				}
				catch (safeErr:*)
				{
				};
			};
		}

		/** Palette / costume UI is up — stop the preview fighter from reading the pad. */
		public function holdKeys():void
		{
			if (m_stageData)
			{
				m_stageData.FreezeKeys = true;
			};
		}

		/** Playground: full moveset tick (input live, keep FreezeKeys off). */
		public function tickPort(port:int, character:*):void
		{
			var mc:MovieClip;
			var phase:String;
			if (!isPortLive(port) || !character)
			{
				return;
			};
			phase = getToyPhase(port);
			if (phase == "grab" || phase == "ko_wait")
			{
				return;
			};
			try
			{
				mc = (character.MC as MovieClip);
				if (!mc || !mc.parent || !mc.stage)
				{
					m_livePorts[port] = false;
					m_readyPorts[port] = false;
					return;
				};
				if (phase == "fling")
				{
					tickFlingMotion(character, mc);
					return;
				};
				if (m_stageData)
				{
					m_stageData.FreezeKeys = false;
				};
				runPerform(character);
				tickEffects();
				clampToArena(character);
			}
			catch (tickErr:*)
			{
				try
				{
					safeAdvanceStance(character);
				}
				catch (safeErr:*)
				{
				};
			};
		}

		/** Manual air integrate for CSS grab fling/drop (no terrain snap). */
		private function tickFlingMotion(character:*, mc:MovieClip):void
		{
			var vx:Number;
			var vy:Number;
			try
			{
				vx = Number(character.XSpeed);
				vy = Number(character.YSpeed);
				if (isNaN(vx))
				{
					vx = 0;
				};
				if (isNaN(vy))
				{
					vy = 0;
				};
				// Light gravity while falling so soft drops leave the screen.
				if (vy >= 0 && vy < 18)
				{
					vy = (vy + 1.2);
					character.YSpeed = vy;
				};
				mc.x = (mc.x + vx);
				mc.y = (mc.y + vy);
				if (character.advanceMenuPreviewAnim)
				{
					character.advanceMenuPreviewAnim();
				}
				else
				{
					try
					{
						if (mc.stance && ("nextFrame" in mc.stance))
						{
							mc.stance.nextFrame();
						};
					}
					catch (animErr:*)
					{
					};
				};
			}
			catch (flingErr:*)
			{
			};
		}

		private function tickEffects():void
		{
			if (!m_stageData)
			{
				return;
			};
			try
			{
				if (m_stageData.tickMenuPreviewEffects)
				{
					m_stageData.tickMenuPreviewEffects();
				};
			}
			catch (fxErr:*)
			{
			};
		}

		private function hasReadyPorts():Boolean
		{
			var k:*;
			for (k in m_readyPorts)
			{
				if (m_readyPorts[k])
				{
					return (true);
				};
			};
			return (false);
		}

		private function runPerform(character:*):void
		{
			try
			{
				if (character && character.PERFORMALL)
				{
					character.PERFORMALL();
				};
			}
			catch (perfErr:*)
			{
				// Hero Taunts_*/frame scripts null on soft StageData — keep animing safely.
				try
				{
					safeAdvanceStance(character);
				}
				catch (safeErr:*)
				{
				};
			};
			try
			{
				lockStageTransform();
			}
			catch (lockErr:*)
			{
			};
		}

		/**
		 * In-mod stance advance with try-catch on every nested nextFrame.
		 * Used when PERFORMALL throws from match-only taunt frame scripts.
		 */
		private function safeAdvanceStance(character:*):void
		{
			var mc:MovieClip;
			var stance:MovieClip;
			if (!character)
			{
				return;
			};
			try
			{
				mc = (character.MC as MovieClip);
				stance = (mc && mc.stance) ? (mc.stance as MovieClip) : null;
				if (!stance)
				{
					return;
				};
				safeNextFrameDeep(stance, 6);
			}
			catch (err:*)
			{
			};
		}

		private function safeNextFrameDeep(mc:MovieClip, depth:int):void
		{
			var i:int;
			var child:DisplayObject;
			if (!mc || depth < 0)
			{
				return;
			};
			try
			{
				if (mc.bypassTicker)
				{
					return;
				};
			}
			catch (bypassErr:*)
			{
			};
			try
			{
				if (mc.currentFrame >= mc.totalFrames && mc.totalFrames > 1)
				{
					mc.gotoAndStop(1);
				}
				else
				{
					mc.nextFrame();
					mc.stop();
				};
			}
			catch (frameErr:*)
			{
			};
			try
			{
				i = 0;
				while (i < mc.numChildren)
				{
					child = mc.getChildAt(i);
					if (child is MovieClip)
					{
						safeNextFrameDeep(child as MovieClip, depth - 1);
					};
					i++;
				};
			}
			catch (childErr:*)
			{
			};
		}

		/** Re-apply StageParent layout after anything (Vcam) tries to move it. */
		private function lockStageTransform():void
		{
			var parentRef:MovieClip;
			var stageRef:MovieClip;
			if (!m_stageData)
			{
				return;
			};
			try
			{
				parentRef = (m_stageData.StageParentRef as MovieClip);
				stageRef = (m_stageData.StageRef as MovieClip);
				if (parentRef)
				{
					parentRef.x = m_lockParentX;
					parentRef.y = m_lockParentY;
					parentRef.scaleX = m_lockParentScale;
					parentRef.scaleY = m_lockParentScale;
					parentRef.rotation = 0;
				};
				if (stageRef)
				{
					stageRef.x = 0;
					stageRef.y = 0;
					stageRef.scaleX = 1;
					stageRef.scaleY = 1;
					stageRef.rotation = 0;
				};
			}
			catch (lockErr:*)
			{
			};
		}

		private function clampToArena(character:*):void
		{
			var sprite:MovieClip;
			var halfW:Number;
			sprite = (character.MC as MovieClip);
			if (!sprite)
			{
				return;
			};
			if (sprite.y > (m_spawnY + 160) || sprite.y < (m_spawnY - 200))
			{
				sprite.x = SPAWN_X;
				sprite.y = (SPAWN_Y - 1);
				m_spawnX = SPAWN_X;
				m_spawnY = SPAWN_Y;
				try
				{
					character.XSpeed = 0;
					character.YSpeed = 0;
					if (character.armMenuPreviewIdle)
					{
						character.armMenuPreviewIdle();
					};
				}
				catch (respawnErr:*)
				{
				};
			};
			halfW = 40;
			if (sprite.x < -(halfW))
			{
				sprite.x = -(halfW);
			}
			else if (sprite.x > halfW)
			{
				sprite.x = halfW;
			};
		}

		/**
		 * Portrait size for CSS soft-stage layout.
		 * Always use fixed TARGET metrics — never pic.width/height. StageParent is a
		 * child of pic, so DisplayObject.height inflates after layout (~259) and
		 * parentY = h * frac then drops every fighter (and shared locks poison other ports).
		 */
		private function portraitSize(pic:MovieClip):Object
		{
			try
			{
				if (pic && pic.scrollRect && pic.scrollRect.width > 40 && pic.scrollRect.height > 40
					&& pic.scrollRect.width < 220 && pic.scrollRect.height < 220)
				{
					return ({"w": pic.scrollRect.width, "h": pic.scrollRect.height, "ox": 0, "oy": 0});
				};
			}
			catch (szErr:*)
			{
			};
			return ({"w": TARGET_W, "h": TARGET_H, "ox": 0, "oy": 0});
		}

		private function loadLocksForStage(sd:*):void
		{
			var o:Object;
			if (!sd)
			{
				return;
			};
			o = (m_lockByStage[sd] as Object);
			if (o)
			{
				m_lockParentX = Number(o.x);
				m_lockParentY = Number(o.y);
				m_lockParentScale = Number(o.s);
			};
		}

		private function storeLocksForStage():void
		{
			if (!m_stageData)
			{
				return;
			};
			m_lockByStage[m_stageData] = {
				"x": m_lockParentX,
				"y": m_lockParentY,
				"s": m_lockParentScale
			};
		}

		private function ensureArena(pic:MovieClip, character:*):Boolean
		{
			var stageRef:MovieClip;
			var parentRef:MovieClip;
			var sprite:MovieClip;
			var w:Number;
			var h:Number;
			var ox:Number;
			var oy:Number;
			var floorY:Number;
			var floorW:Number;
			var floorH:Number;
			var fitScale:Number;
			var size:Object;
			var i:int;
			var terr:*;
			var camTargets:Vector.<MovieClip>;
			var host:MovieClip;
			if (!m_stageData || !pic || !character || !character.MC)
			{
				return (false);
			};
			parentRef = (m_stageData.StageParentRef as MovieClip);
			stageRef = (m_stageData.StageRef as MovieClip);
			if (!parentRef || !stageRef)
			{
				return (false);
			};
			try
			{
				if (m_stageData.CamRef && m_stageData.CamRef.deleteTargets)
				{
					camTargets = new Vector.<MovieClip>();
					camTargets.push(character.MC as MovieClip);
					m_stageData.CamRef.deleteTargets(camTargets);
				};
			}
			catch (camErr:*)
			{
			};
			size = portraitSize(pic);
			w = Number(size.w);
			h = Number(size.h);
			ox = Number(size.ox);
			oy = Number(size.oy);
			if (!(w > 8))
			{
				w = TARGET_W;
			};
			if (!(h > 8))
			{
				h = TARGET_H;
			};
			if (isNaN(ox))
			{
				ox = 0;
			};
			if (isNaN(oy))
			{
				oy = 0;
			};
			floorW = FLOOR_W;
			floorH = FLOOR_H;
			floorY = SPAWN_Y;
			m_spawnX = SPAWN_X;
			m_spawnY = SPAWN_Y;
			parentRef.scaleX = 1;
			parentRef.scaleY = 1;
			// Parent to the selection box (not pic) so PA stays in pic under playerTxt
			// while the fighter StageParent can sit above the name.
			host = ((pic.parent is MovieClip) ? (pic.parent as MovieClip) : pic);
			if (parentRef.parent != host)
			{
				if (parentRef.parent)
				{
					parentRef.parent.removeChild(parentRef);
				};
				host.addChild(parentRef);
			};
			fitScale = Math.min((w / (floorW + 8)), ((h * 0.5) / (floorY + floorH + 12)), FIT_SCALE_CAP);
			if (fitScale < 0.4)
			{
				fitScale = 0.4;
			};
			m_lockParentScale = fitScale;
			// Slot-local origin relative to pic within the box.
			if (host == pic)
			{
				m_lockParentX = (w * PARENT_X_FRAC);
				m_lockParentY = ((h * PARENT_Y_FRAC) + PARENT_Y_NUDGE);
			}
			else
			{
				m_lockParentX = (pic.x + (w * PARENT_X_FRAC));
				m_lockParentY = (pic.y + (h * PARENT_Y_FRAC) + PARENT_Y_NUDGE);
			};
			storeLocksForStage();
			parentRef.x = m_lockParentX;
			parentRef.y = m_lockParentY;
			parentRef.scaleX = m_lockParentScale;
			parentRef.scaleY = m_lockParentScale;
			lockStageTransform();
			sizeBounds(m_stageData.CamBounds, (-(floorW) * 0.75), (-40), (floorW * 1.5), (floorY + floorH + 80));
			sizeBounds(m_stageData.DeathBounds, (-(floorW) * 2), (-80), (floorW * 4), (floorY + floorH + 200));
			if (!m_floorMC || m_floorMC.parent != stageRef)
			{
				if (m_floorMC && m_floorMC.parent)
				{
					try
					{
						m_floorMC.parent.removeChild(m_floorMC);
					}
					catch (rmErr:*)
					{
					};
				};
				m_floorMC = new MovieClip();
				m_floorMC.name = "css_menu_floor";
				stageRef.addChild(m_floorMC);
				m_floorPlat = null;
			};
			m_floorMC.graphics.clear();
			m_floorMC.graphics.beginFill(0x334455, 0.02);
			m_floorMC.graphics.drawRect(0, 0, floorW, floorH);
			m_floorMC.graphics.endFill();
			m_floorMC.scaleX = 1;
			m_floorMC.scaleY = 1;
			m_floorMC.x = (-(floorW) * 0.5);
			m_floorMC.y = floorY;
			if (m_stageData.Terrains)
			{
				i = (m_stageData.Terrains.length - 1);
				while (i >= 0)
				{
					terr = m_stageData.Terrains[i];
					if (terr != m_floorPlat)
					{
						try
						{
							m_stageData.Terrains.splice(i, 1);
						}
						catch (spErr:*)
						{
						};
					};
					i--;
				};
			};
			if (!m_floorPlat && m_PlatformCls)
			{
				try
				{
					m_floorPlat = new m_PlatformCls(m_floorMC, m_stageData, "ground", true);
					m_stageData.Terrains.push(m_floorPlat);
				}
				catch (platErr:*)
				{
					trace("[CssStageSession] Platform create failed: " + platErr);
				};
			};
			try
			{
				m_floorByStage[m_stageData] = m_floorMC;
				m_platByStage[m_stageData] = m_floorPlat;
			}
			catch (tagErr:*)
			{
			};
			if (m_stageData.setCollisionsEnabled)
			{
				m_stageData.setCollisionsEnabled(true);
			};
			sprite = (character.MC as MovieClip);
			if (sprite.parent != stageRef)
			{
				if (sprite.parent)
				{
					sprite.parent.removeChild(sprite);
				};
				stageRef.addChild(sprite);
			};
			sprite.visible = true;
			sprite.x = m_spawnX;
			sprite.y = (m_spawnY - 1);
			try
			{
				if (character.getTerrainData)
				{
					character.getTerrainData();
				};
			}
			catch (terrRefresh:*)
			{
			};
			trace("[CssStageSession] layout w=" + w + " h=" + h
				+ " ox=" + ox + " oy=" + oy
				+ " fitScale=" + fitScale
				+ " floorY=" + floorY + " floorW=" + floorW
				+ " parent=(" + parentRef.x + "," + parentRef.y + ")"
				+ " spawn=(" + m_spawnX + "," + m_spawnY + ")"
				+ " terrains=" + ((m_stageData.Terrains) ? m_stageData.Terrains.length : -1));
			return (true);
		}

		private function placeIdle(character:*, doSettle:Boolean):void
		{
			var sprite:MovieClip = (character.MC as MovieClip);
			if (!sprite)
			{
				return;
			};
			m_spawnX = SPAWN_X;
			m_spawnY = SPAWN_Y;
			// Leave Character ctor sizeRatio alone (do not fitSprite-scale the host).
			sprite.x = m_spawnX;
			// Sit just above the floor top so settle/attachToGround snaps onto it.
			sprite.y = (m_spawnY - 1);
			try
			{
				character.XSpeed = 0;
				character.YSpeed = 0;
			}
			catch (spdErr:*)
			{
			};
			if (character.getTerrainData)
			{
				try
				{
					character.getTerrainData();
				}
				catch (terrErr:*)
				{
				};
			};
			try
			{
				if (character.armMenuPreviewIdle)
				{
					character.armMenuPreviewIdle();
				};
				if (doSettle && character.settleMenuPreview)
				{
					character.settleMenuPreview(32);
				}
				else if (character.armMenuPreviewIdle)
				{
					character.armMenuPreviewIdle();
				}
				else
				{
					if (character.toIdle)
					{
						character.toIdle();
					};
					if (character.playFrame)
					{
						character.playFrame("stand");
					};
				};
				// Hard re-ground after settle so a prior fall cannot stick.
				sprite.x = m_spawnX;
				sprite.y = (m_spawnY - 1);
				if (character.armMenuPreviewIdle)
				{
					character.armMenuPreviewIdle();
				};
			}
			catch (idleErr:*)
			{
			};
		}

		private function onBeforeChipUpdate(ctx:Object):void
		{
			var pid:int;
			if (!ctx)
			{
				return;
			};
			pid = int(ctx.playerId);
			if (isPortLive(pid))
			{
				ctx.cancel = true;
			};
		}

		private function onCssReadyConfirm(ctx:Object):void
		{
			if (!ctx)
			{
				return;
			};
			if (isAnyLive())
			{
				ctx.cancel = true;
			};
		}

		private function sizeBounds(mc:MovieClip, x:Number, y:Number, w:Number, h:Number):void
		{
			if (!mc)
			{
				return;
			};
			try
			{
				mc.graphics.clear();
				mc.graphics.beginFill(0, 0);
				mc.graphics.drawRect(0, 0, w, h);
				mc.graphics.endFill();
				mc.x = x;
				mc.y = y;
			}
			catch (err:*)
			{
			};
		}
	}
}
