package
{
	import flash.display.DisplayObjectContainer;
	import flash.display.MovieClip;
	import flash.events.Event;
	import flash.filesystem.File;
	import flash.geom.ColorTransform;
	import flash.media.Sound;
	import flash.media.SoundChannel;
	import flash.media.SoundTransform;
	import flash.net.URLRequest;
	import flash.utils.Dictionary;
	import ssf2mm.shared.EngineRefs;

	/**
	 * Applies Peril Roulette gameplay effects per-side:
	 * - Human fighters and same-team allies receive `playerPerils`
	 * - Opposing CPU / boss fighters (including Master Hand) receive `opponentPerils`
	 */
	public class PerilEffects
	{
		private static const BOSS_MUSIC_REL:String = "data/sound/bgm_ssf2_theme.mp3";
		private static const BOSS_THRESHOLDS:Array = [100, 66, 33];

		private var m_elapsedFrames:int = 0;
		private var m_hotFootTicks:Object = {};
		private var m_trainerTimers:Object = {};
		private var m_assistantTimers:Object = {};
		private var m_bombardierTimers:Object = {};
		private var m_powerUpMult:Object = { "p": 1.0, "o": 1.0 };
		private var m_revealFrames:Object = {};
		private var m_hiddenHudBoxes:Array = [];
		private var m_reentrant:Boolean = false;

		private var m_sizeApplied:Object = {};
		private var m_metalApplied:Object = {};
		private var m_armorReadyAt:Object = {};
		private var m_secondWindUsed:Object = {};
		private var m_cursedApplied:Object = {};
		private var m_lastGroundVx:Object = {};
		private var m_vampireFrac:Object = {};
		private var m_timeBombTicks:Object = {};
		private var m_timeBombBlast:Object = {};

		private var m_burnClips:Dictionary = new Dictionary(true);
		private var m_ownedItems:Array = [];

		private var m_bossMusicSound:Sound = null;
		private var m_bossMusicChannel:SoundChannel = null;
		private var m_bossMusicActive:Boolean = false;
		private var m_bossMusicHudShown:Boolean = false;
		private var m_bossHpSet:Boolean = false;
		private var m_fighterPerilsResolver:Function = null;

		public function setFighterPerilsResolver(fn:Function):void
		{
			m_fighterPerilsResolver = fn;
		}

		private function perilsFor(c:*, stageData:*, playerPerils:Array, opponentPerils:Array):Array
		{
			if (m_fighterPerilsResolver != null)
			{
				return m_fighterPerilsResolver(c, playerPerils) as Array;
			};
			return isPlayerSide(c, stageData) ? playerPerils : opponentPerils;
		}

		public static function isPlayerSide(c:*, stageData:*):Boolean
		{
			if (!c) return false;
			if (("IsHuman" in c) && c.IsHuman) return true;
			try
			{
				var p1:* = stageData ? stageData.getPlayerByID(1) : null;
				if (p1 && ("Team" in c) && int(c.Team) > 0 && int(c.Team) == int(p1.Team))
				{
					return true;
				};
			}
			catch (err:*)
			{
			};
			return false;
		}

		public function applyOnModeStart(game:*, playerPerils:Array, opponentPerils:Array, isClassicPeril:Boolean, matchIndex:int, runState:PerilRunState):void
		{
			if (!game || !game.LevelData)
			{
				return;
			};
			try
			{
				var p1Team:int = -1;
				if (game.PlayerSettings && game.PlayerSettings.length > 0 && game.PlayerSettings[0])
				{
					p1Team = int(game.PlayerSettings[0].team);
				};

				var pFocused:Boolean = hasPerilId(playerPerils, "focused");
				var oFocused:Boolean = hasPerilId(opponentPerils, "focused");
				if (pFocused || oFocused)
				{
					game.FinalSmashMeter = true;
					if (game.PlayerSettings)
					{
						for (var pi:int = 0; pi < game.PlayerSettings.length; pi++)
						{
							var ps0:* = game.PlayerSettings[pi];
							if (!ps0) continue;
							var isPSide:Boolean = Boolean(ps0.human) || (p1Team > 0 && int(ps0.team) == p1Team);
							if ((isPSide && pFocused) || (!isPSide && oFocused))
							{
								ps0.finalSmashMeter = true;
							};
						};
					};
				};

				// Progressive CPU difficulty scaling on Peril Roulette Classic runs (opponents only)
				if (isClassicPeril && game.PlayerSettings)
				{
					var baseLvl:int = runState.getProgressiveCpuLevel(matchIndex);
					var targetLvl:int = Math.min(9, baseLvl + (oFocused ? 2 : 0));
					for (var k:int = 0; k < game.PlayerSettings.length; k++)
					{
						var ps:* = game.PlayerSettings[k];
						if (ps && !ps.human && !(p1Team > 0 && int(ps.team) == p1Team))
						{
							ps.level = targetLvl;
						};
					};
				};
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[classic_mode_plus] applyOnModeStart err=" + err);
			};
		}

		public function onMatchStart(stageData:*, runState:PerilRunState):void
		{
			m_elapsedFrames = 0;
			m_hotFootTicks = {};
			m_trainerTimers = { "p": 160, "o": 160 };
			m_assistantTimers = { "p": 200, "o": 200 };
			m_bombardierTimers = { "p": 180, "o": 180 };
			m_powerUpMult = { "p": 1.0, "o": 1.0 };
			m_revealFrames = {};
			m_hiddenHudBoxes = [];
			m_sizeApplied = {};
			m_metalApplied = {};
			m_armorReadyAt = {};
			m_secondWindUsed = {};
			m_cursedApplied = {};
			m_lastGroundVx = {};
			m_vampireFrac = {};
			m_timeBombTicks = {};
			m_timeBombBlast = {};
			m_ownedItems = [];
			clearAllBurnClips();

			m_bossHpSet = false;
			if (runState && runState.isPerilClassicRun() && runState.isMasterHandMatch(runState.currentMatchIndex, runState.currentMatchType))
			{
				runState.resetBossMatchPerils();
				startBossMusic();
			}
			else
			{
				stopBossMusic();
			};
		}

		public function onMatchEnd():void
		{
			stopBossMusic();
			clearAllBurnClips();
			m_ownedItems = [];
			for (var i:int = 0; i < m_hiddenHudBoxes.length; i++)
			{
				try
				{
					if (m_hiddenHudBoxes[i])
					{
						m_hiddenHudBoxes[i].visible = true;
					};
				}
				catch (err:*)
				{
				};
			};
			m_hiddenHudBoxes = [];
			m_revealFrames = {};
			m_hotFootTicks = {};
		}

		public function onTick(stageData:*, runState:PerilRunState, ui:PerilRouletteUI):void
		{
			if (!stageData || !runState) return;
			try
			{
				if (stageData.Paused || stageData.GameEnded)
				{
					return;
				};
			}
			catch (err:*)
			{
				return;
			};

			m_elapsedFrames++;

			// Keep Master Hand custom music active and show "SSF2 Theme" on song HUD
			if (m_bossMusicActive)
			{
				tickBossMusicHudAndSuppressStock();
			};

			// Master Hand final boss twist: 10s bad peril roulette + 100/66/33 HP transfers
			if (runState.bossMode)
			{
				tickMasterHandTwist(stageData, runState, ui);
			};

			var playerPerils:Array = runState.playerPerils;
			var opponentPerils:Array = runState.opponentPerils;

			if (m_fighterPerilsResolver == null && (!playerPerils || playerPerils.length == 0) && (!opponentPerils || opponentPerils.length == 0))
			{
				return;
			};

			if ((m_elapsedFrames % 150) == 0)
			{
				if (hasPerilId(playerPerils, "powering_up"))
				{
					m_powerUpMult["p"] = Math.min(2.2, Math.round((Number(m_powerUpMult["p"]) + 0.12) * 100) / 100);
				};
				if (hasPerilId(opponentPerils, "powering_up"))
				{
					m_powerUpMult["o"] = Math.min(2.2, Math.round((Number(m_powerUpMult["o"]) + 0.12) * 100) / 100);
				};
			};

			var entities:Array = getAllCombatants(stageData);
			for (var i:int = 0; i < entities.length; i++)
			{
				var c:* = entities[i];
				if (!c) continue;
				var pSide:Boolean = isPlayerSide(c, stageData);
				var perils:Array = perilsFor(c, stageData, playerPerils, opponentPerils);
				if (!perils || perils.length == 0)
				{
					setBurnClipActive(c, false);
					continue;
				};

				var key:String = (("ID" in c) && int(c.ID) > 0) ? ("c" + int(c.ID)) : ("e" + i);
				var isDead:Boolean = ("Dead" in c) ? Boolean(c.Dead) : false;
				var isRevival:Boolean = ("Revival" in c) ? Boolean(c.Revival) : false;
				var isInvinc:Boolean = ("Invincible" in c) ? Boolean(c.Invincible) : false;
				var onGround:Boolean = ("isOnGround" in c) ? Boolean(c.isOnGround()) : false;
				var curLives:int = ("getLives" in c) ? int(c.getLives()) : (("Lives" in c) ? int(c.Lives) : 1);

				// Size & Metal status per stock + every-15-frame refresh so Mushroom/Mini never wear off
				if (!isDead && !isRevival && ("setSizeStatus" in c))
				{
					var wantSize:int = hasPerilId(perils, "titan") ? 1 : (hasPerilId(perils, "tiny") ? -1 : 0);
					var prevSize:int = int(m_sizeApplied[key] || 0);
					if (wantSize != 0)
					{
						if (prevSize != wantSize || int(m_sizeApplied[key + "_lives"] || 0) != curLives || (m_elapsedFrames % 15) == 0)
						{
							if (prevSize == -wantSize)
							{
								c.setSizeStatus(wantSize);
							};
							c.setSizeStatus(wantSize);
							m_sizeApplied[key] = wantSize;
							m_sizeApplied[key + "_lives"] = curLives;
						};
					}
					else if (prevSize != 0)
					{
						c.setSizeStatus(0);
						m_sizeApplied[key] = 0;
						m_sizeApplied[key + "_lives"] = curLives;
					};
				};
				if (!isDead && !isRevival)
				{
					if (hasPerilId(perils, "metal") && ("setMetalStatus" in c) && (int(m_metalApplied[key] || 0) != curLives || (m_elapsedFrames % 60) == 0))
					{
						c.setMetalStatus(true);
						m_metalApplied[key] = curLives;
					};
				};
				if (!isDead && curLives > 0 && hasPerilId(perils, "cursed") && int(m_cursedApplied[key] || 0) != curLives)
				{
					m_cursedApplied[key] = curLives;
					var curDmg:Number = Number(c.getDamage());
					if (curDmg < 50)
					{
						if ("setDamage" in c)
						{
							c.setDamage(50);
						}
						else
						{
							c.dealDamage(50 - curDmg);
						};
					};
				};

				// REGEN: recover 5% every 45 frames
				if (hasPerilId(perils, "regen") && (m_elapsedFrames % 45) == 0)
				{
					if (!isDead && ("recover" in c) && Number(c.getDamage()) > 0)
					{
						c.recover(5);
					};
				};

				// SECOND WIND: once per stock at 120%+, heal 35%
				if (hasPerilId(perils, "second_wind"))
				{
					if (!isDead && int(m_secondWindUsed[key] || 0) != curLives && ("recover" in c) && Number(c.getDamage()) >= 120)
					{
						m_secondWindUsed[key] = curLives;
						c.recover(35);
					};
				};

				// TIME BOMB: every 10s (300 frames), warn for 2s then explode unless shielding or invincible
				var bombWarning:Boolean = false;
				var blastRem:int = int(m_timeBombBlast[key] || 0);
				if (blastRem > 0)
				{
					m_timeBombBlast[key] = blastRem - 1;
					bombWarning = true;
				};
				if (hasPerilId(perils, "time_bomb") && !isDead && !isRevival)
				{
					var bt:int = int(m_timeBombTicks[key] || 0) + 1;
					if (bt >= 240 && bt < 300)
					{
						bombWarning = true;
						if (("MC" in c) && c.MC)
						{
							c.MC.transform.colorTransform = ((int((bt - 240) / 5) % 2) == 0)
								? new ColorTransform(1.2, 0.55, 0.55, 1, 90, 0, 0, 0)
								: new ColorTransform();
						};
						if ((bt % 15) == 0)
						{
							playBombSfx("menu_hover");
						};
					};
					if (bt >= 300)
					{
						bt = 0;
						if (("MC" in c) && c.MC)
						{
							c.MC.transform.colorTransform = new ColorTransform();
						};
						if (!isInvinc && !isFighterShielding(c))
						{
							applyTimeBombExplosion(c);
							m_timeBombBlast[key] = 20;
							bombWarning = true;
							playBombSfx("bobomb_explode");
							EngineRefs.gameLog("[classic_mode_plus] TIME BOMB detonated on " + key);
						};
					};
					m_timeBombTicks[key] = bt;
				};

				var burningNow:Boolean = bombWarning;
				if (hasPerilId(perils, "hot_foot"))
				{
					if (!isDead && !isRevival && !isInvinc && onGround)
					{
						burningNow = true;
						var t:int = int(m_hotFootTicks[key] || 0) + 1;
						if (t >= 15)
						{
							t = 0;
							c.dealDamage(1);
							if ("throbDamageCounter" in c) c.throbDamageCounter();
						};
						m_hotFootTicks[key] = t;
					};
				};
				setBurnClipActive(c, burningNow);

				var isInv:Boolean = hasPerilId(perils, "invisible");
				var isStealth:Boolean = hasPerilId(perils, "stealth");
				if ((isInv || isStealth) && ("MC" in c) && c.MC)
				{
					var rev:int = int(m_revealFrames[key] || 0);
					if (rev > 0)
					{
						m_revealFrames[key] = rev - 1;
						c.MC.alpha = 0.85;
					}
					else
					{
						c.MC.alpha = isInv ? 0.0 : 0.10;
					};
				};

				if (hasPerilId(perils, "quick"))
				{
					if (!isDead && ("XSpeed" in c) && Math.abs(Number(c.XSpeed)) > 0.5)
					{
						c.X = Number(c.X) + (Number(c.XSpeed) * 0.50);
					};
				};

				if (hasPerilId(perils, "sluggish"))
				{
					if (!isDead && ("XSpeed" in c) && Math.abs(Number(c.XSpeed)) > 0.5)
					{
						c.XSpeed = Number(c.XSpeed) * 0.66;
					};
				};

				if (hasPerilId(perils, "slippery"))
				{
					if (!isDead && onGround && ("XSpeed" in c))
					{
						var curVx:Number = Number(c.XSpeed);
						var prevVx:Number = Number(m_lastGroundVx[key] || 0);
						if (Math.abs(prevVx) > 0.8 && (Math.abs(curVx) < Math.abs(prevVx) || (curVx * prevVx) < 0))
						{
							var blended:Number = prevVx * 0.80 + curVx * 0.20;
							if (Math.abs(blended) < 0.35 && Math.abs(curVx) < 0.35)
							{
								blended = curVx;
							}
							else
							{
								blended = Math.max(-9, Math.min(9, blended));
							};
							c.XSpeed = blended;
						};
						m_lastGroundVx[key] = Number(c.XSpeed);
					}
					else
					{
						m_lastGroundVx[key] = 0;
					};
				};

				if (hasPerilId(perils, "landlubber"))
				{
					if (!isDead && !isRevival && ("isOnGround" in c) && !onGround)
					{
						c.YSpeed = Number(c.YSpeed) + 0.50;
					};
				};

				if (hasPerilId(perils, "featherweight"))
				{
					if (!isDead && !isRevival && !onGround && Number(c.YSpeed) > 0.3)
					{
						c.YSpeed = Number(c.YSpeed) * 0.90;
					};
				};

				if (hasPerilId(perils, "grounded"))
				{
					if (!isDead && !onGround && ("JumpCount" in c) && ("MaxJump" in c))
					{
						c.JumpCount = int(c.MaxJump);
					};
				};

				if (hasPerilId(perils, "focused") && (m_elapsedFrames % 15) == 0)
				{
					if (("CharacterStats" in c) && c.CharacterStats && c.CharacterStats.FinalSmashMeter && !c.UsingFinalSmash && !c.TransformedSpecial)
					{
						c.FinalSmashMeterCharge = Math.min(1.0, Number(c.FinalSmashMeterCharge) + 0.025);
					};
				};

				if (hasPerilId(perils, "blind"))
				{
					var hb:* = ("HealthBox" in c) ? c.HealthBox : null;
					if (hb && hb.visible)
					{
						hb.visible = false;
						if (m_hiddenHudBoxes.indexOf(hb) < 0)
						{
							m_hiddenHudBoxes.push(hb);
						};
					};
				};
			};

			tickSideItems(stageData, playerPerils, true, "p");
			tickSideItems(stageData, opponentPerils, false, "o");
			enforceItemOwnership(stageData, playerPerils, opponentPerils);
		}

		private function tickMasterHandTwist(stageData:*, runState:PerilRunState, ui:PerilRouletteUI):void
		{
			// Every 10 seconds (300 frames @ 30fps), spin in-match roulette for a bad peril onto Player
			if (m_elapsedFrames > 0 && (m_elapsedFrames % 300) == 0 && runState.bossRemainingBadPool.length > 0)
			{
				var nextBad:Object = runState.bossRemainingBadPool.shift();
				if (nextBad && !hasPerilId(runState.playerPerils, String(nextBad.id)))
				{
					EngineRefs.gameLog("[classic_mode_plus] boss 10s roulette spinning: " + nextBad.name);
					if (ui)
					{
						ui.startInMatchBossSpin(nextBad, function():void
						{
							if (!hasPerilId(runState.playerPerils, String(nextBad.id)))
							{
								runState.playerPerils.push(nextBad);
								EngineRefs.gameLog("[classic_mode_plus] boss 10s roulette applied: " + nextBad.name + " - " + nextBad.description);
							};
						});
					}
					else
					{
						runState.playerPerils.push(nextBad);
					};
				};
			};

			// Check Master Hand HP thresholds: 100, 66, 33 -> transfer 1 good peril from Player to Master Hand each
			try
			{
				var enemies:* = stageData.Enemies;
				if (!enemies || enemies.length == 0) return;
				var mh:* = enemies[0];
				if (!mh) return;

				if (("MASTER_HAND_DESTROYED" in mh) && mh.state == mh.MASTER_HAND_DESTROYED)
				{
					stopBossMusic();
					return;
				};

				if (!m_bossHpSet)
				{
					m_bossHpSet = true;
					try
					{
						if (("APIInstance" in mh) && mh.APIInstance && mh.APIInstance.instance && ("setHP" in mh.APIInstance.instance))
						{
							mh.APIInstance.instance.setHP(500);
						}
						else
						{
							if (("BaseStats" in mh) && mh.BaseStats) mh.BaseStats.Stamina = 500;
							if ("setDamage" in mh) mh.setDamage(500);
						};
						EngineRefs.gameLog("[classic_mode_plus] Master Hand HP set to 500");
					}
					catch (hpErr:*)
					{
					};
				};

				var mhHp:Number = Number(mh.getDamage());
				if (isNaN(mhHp) || mhHp <= 0) return;

				while (runState.bossTransferredCount < BOSS_THRESHOLDS.length && mhHp <= Number(BOSS_THRESHOLDS[runState.bossTransferredCount]))
				{
					runState.bossTransferredCount++;
					var transferIdx:int = -1;
					for (var k:int = 0; k < runState.playerPerils.length; k++)
					{
						if (Boolean(runState.playerPerils[k].good))
						{
							transferIdx = k;
							break;
						};
					};
					if (transferIdx >= 0)
					{
						var stolen:Object = runState.playerPerils.splice(transferIdx, 1)[0];
						if (stolen && !hasPerilId(runState.opponentPerils, String(stolen.id)))
						{
							runState.opponentPerils.push(stolen);
							EngineRefs.gameLog("[classic_mode_plus] Master Hand HP=" + Math.round(mhHp) + " stole " + stolen.name + " from Player!");
						};
					};
				};
			}
			catch (err:*)
			{
			};
		}

		private function getAllCombatants(stageData:*):Array
		{
			var out:Array = [];
			try
			{
				var chars:* = stageData.Characters;
				if (chars)
				{
					for (var i:int = 0; i < chars.length; i++)
					{
						if (chars[i]) out.push(chars[i]);
					};
				};
				var enemies:* = stageData.Enemies;
				if (enemies)
				{
					for (var j:int = 0; j < enemies.length; j++)
					{
						if (enemies[j]) out.push(enemies[j]);
					};
				};
			}
			catch (err:*)
			{
			};
			return out;
		}

		private function setBurnClipActive(c:*, active:Boolean):void
		{
			var clip:MovieClip = m_burnClips[c] as MovieClip;
			if (!active)
			{
				if (clip)
				{
					try
					{
						clip.stop();
						if (clip.parent) clip.parent.removeChild(clip);
					}
					catch (err:*)
					{
					};
					delete m_burnClips[c];
				};
				return;
			};

			try
			{
				var hostMc:DisplayObjectContainer = (c && ("MC" in c)) ? (c.MC as DisplayObjectContainer) : null;
				if (!hostMc || !hostMc.parent) return;

				if (!clip)
				{
					var rm:* = EngineRefs.ResourceManager;
					if (!rm) return;
					clip = rm.getLibraryMC("burn_smoke") as MovieClip;
					if (!clip) return;
					clip.mouseEnabled = false;
					clip.mouseChildren = false;
					clip.play();
					m_burnClips[c] = clip;
				};

				if (clip.parent !== hostMc.parent)
				{
					hostMc.parent.addChild(clip);
				};
				clip.x = Number(c.X);
				clip.y = Number(c.Y) - 10;
				clip.visible = true;
			}
			catch (err2:*)
			{
			};
		}

		private function clearAllBurnClips():void
		{
			for (var c:* in m_burnClips)
			{
				var clip:MovieClip = m_burnClips[c] as MovieClip;
				if (clip)
				{
					try
					{
						clip.stop();
						if (clip.parent) clip.parent.removeChild(clip);
					}
					catch (err:*)
					{
					};
				};
				delete m_burnClips[c];
			};
			m_burnClips = new Dictionary(true);
		}

		private function tickSideItems(stageData:*, perils:Array, nearPlayerSide:Boolean, sideKey:String):void
		{
			if (!perils || perils.length == 0) return;

			if (hasPerilId(perils, "trainer"))
			{
				var tt:int = int(m_trainerTimers[sideKey] || 0) + 1;
				if (tt >= 240)
				{
					tt = 0;
					spawnStageItem(stageData, "pokeball", 3, nearPlayerSide);
				};
				m_trainerTimers[sideKey] = tt;
			};

			if (hasPerilId(perils, "assistant"))
			{
				var at:int = int(m_assistantTimers[sideKey] || 0) + 1;
				if (at >= 300)
				{
					at = 0;
					spawnStageItem(stageData, "assistTrophy", 2, nearPlayerSide);
				};
				m_assistantTimers[sideKey] = at;
			};

			if (hasPerilId(perils, "bombardier"))
			{
				var bt:int = int(m_bombardierTimers[sideKey] || 0) + 1;
				if (bt >= 270)
				{
					bt = 0;
					spawnStageItem(stageData, "bobomb", 3, nearPlayerSide);
				};
				m_bombardierTimers[sideKey] = bt;
			};
		}

		private function enforceItemOwnership(stageData:*, playerPerils:Array, opponentPerils:Array):void
		{
			try
			{
				var iref:* = stageData.ItemsRef;
				var itemsInUse:* = iref ? iref.ItemsInUse : null;
				for (var i:int = m_ownedItems.length - 1; i >= 0; i--)
				{
					var entry:Object = m_ownedItems[i];
					var itm:* = entry ? entry.item : null;
					if (!itm || (itemsInUse && itemsInUse.indexOf(itm) < 0))
					{
						m_ownedItems.splice(i, 1);
						continue;
					};
					if (("PickedUp" in itm) && Boolean(itm.PickedUp))
					{
						continue;
					};
					var ownerChar:* = findSideOwner(stageData, Boolean(entry.forPlayer));
					if (ownerChar)
					{
						itm.setOwnerAPI(ownerChar);
						itm.PlayerID = int(ownerChar.ID);
						itm.TeamID = int(ownerChar.Team);
					};
				};

				var pHasItem:Boolean = hasPerilId(playerPerils, "trainer") || hasPerilId(playerPerils, "assistant") || hasPerilId(playerPerils, "bombardier");
				var oHasItem:Boolean = hasPerilId(opponentPerils, "trainer") || hasPerilId(opponentPerils, "assistant") || hasPerilId(opponentPerils, "bombardier");
				if (pHasItem != oHasItem)
				{
					var sideOwner:* = findSideOwner(stageData, pHasItem);
					if (sideOwner)
					{
						if (itemsInUse)
						{
							for (var ii:int = 0; ii < itemsInUse.length; ii++)
							{
								var iu:* = itemsInUse[ii];
								if (!iu) continue;
								if (("PickedUp" in iu) && Boolean(iu.PickedUp)) continue;
								iu.setOwnerAPI(sideOwner);
								iu.PlayerID = int(sideOwner.ID);
								iu.TeamID = int(sideOwner.Team);
							};
						};
						var enemies:* = stageData.Enemies;
						if (enemies)
						{
							for (var ei:int = 0; ei < enemies.length; ei++)
							{
								var en:* = enemies[ei];
								if (!en) continue;
								var isMh:Boolean = ("LinkageID" in en) && String(en.LinkageID).toLowerCase().indexOf("masterhand") >= 0;
								if (isMh) continue;
								if (("PlayerID" in en) && int(en.PlayerID) > 0)
								{
									en.setOwnerAPI(sideOwner);
									en.PlayerID = int(sideOwner.ID);
									en.TeamID = int(sideOwner.Team);
								};
							};
						};
					};
				};
			}
			catch (err:*)
			{
			};
		}

		private function findSideOwner(stageData:*, forPlayer:Boolean):*
		{
			var list:Array = getAllCombatants(stageData);
			var fallback:* = null;
			for (var i:int = 0; i < list.length; i++)
			{
				var c:* = list[i];
				if (!c || isPlayerSide(c, stageData) != forPlayer) continue;
				if (!fallback) fallback = c;
				if (!(("Dead" in c) && c.Dead))
				{
					return c;
				};
			};
			return fallback;
		}

		public function onBeforeApplyDamage(e:Object, playerPerils:Array, opponentPerils:Array):void
		{
			if (m_reentrant || !e || !e.character) return;

			var target:* = e.character;
			var gc:* = EngineRefs.GameController;
			var sd:* = gc ? gc.stageData : null;

			try
			{
				var targetPerils:Array = perilsFor(target, sd, playerPerils, opponentPerils);
				var key:String = (("ID" in target) && int(target.ID) > 0) ? ("c" + int(target.ID)) : "e0";
				if (hasPerilId(targetPerils, "stealth") || hasPerilId(targetPerils, "invisible"))
				{
					m_revealFrames[key] = 22;
					if (("MC" in target) && target.MC) target.MC.alpha = 0.85;
				};

				if (!e.attack) return;
				var atkDmg:Number = Number(e.attack.Damage);
				if (isNaN(atkDmg) || atkDmg <= 0) return;

				if (hasPerilId(targetPerils, "armored") && m_elapsedFrames >= int(m_armorReadyAt[key] || 0))
				{
					m_armorReadyAt[key] = m_elapsedFrames + 90;
					e.attack.Power = 0;
					e.attack.KBConstant = 0;
				};

				if (hasPerilId(targetPerils, "glass_cannon"))
				{
					e.attack.Power = Number(e.attack.Power) * 1.35;
					e.attack.KBConstant = Number(e.attack.KBConstant) * 1.35;
				};

				var attacker:* = null;
				if (e.attack.Owner)
				{
					attacker = e.attack.Owner;
				}
				else if (int(e.attack.PlayerID) > 0 && sd)
				{
					attacker = sd.getPlayerByID(int(e.attack.PlayerID));
				};
				if (!attacker || attacker === target) return;

				var atkSideIsPlayer:Boolean = isPlayerSide(attacker, sd);
				var atkPerils:Array = perilsFor(attacker, sd, playerPerils, opponentPerils);
				var mult:Number = 1.0;
				if (hasPerilId(atkPerils, "overpowered")) mult *= 1.4;
				if (hasPerilId(atkPerils, "powering_up")) mult *= Number(m_powerUpMult[atkSideIsPlayer ? "p" : "o"] || 1.0);
				if (hasPerilId(targetPerils, "glass_cannon")) mult *= 1.5;

				if (hasPerilId(atkPerils, "turbo") && ("MC" in attacker) && attacker.MC && ("stance" in attacker.MC) && attacker.MC.stance)
				{
					try
					{
						attacker.MC.stance.nextFrame();
						attacker.MC.stance.nextFrame();
					}
					catch (tErr:*)
					{
					};
				};

				var totalDmg:Number = atkDmg * mult;
				m_reentrant = true;
				try
				{
					if (mult > 1.01)
					{
						target.dealDamage(totalDmg - atkDmg);
						if ("throbDamageCounter" in target) target.throbDamageCounter();
					};
					if (hasPerilId(atkPerils, "vampire") && totalDmg > 0)
					{
						var vKey:String = (("ID" in attacker) && int(attacker.ID) > 0) ? ("c" + int(attacker.ID)) : "boss";
						var vPool:Number = Number(m_vampireFrac[vKey] || 0) + (totalDmg * 0.25);
						var healAmt:int = int(Math.floor(vPool));
						m_vampireFrac[vKey] = vPool - healAmt;
						if (healAmt > 0 && ("recover" in attacker))
						{
							attacker.recover(healAmt);
						};
					};
					if (hasPerilId(atkPerils, "vengeance"))
					{
						attacker.dealDamage(totalDmg / 2);
						if ("throbDamageCounter" in attacker) attacker.throbDamageCounter();
					};
				}
				finally
				{
					m_reentrant = false;
				};
			}
			catch (err:*)
			{
			};
		}

		public function onBeforeShieldOrGrab(e:Object, playerPerils:Array, opponentPerils:Array):void
		{
			if (!e || !e.character) return;
			try
			{
				var gc:* = EngineRefs.GameController;
				var sd:* = gc ? gc.stageData : null;
				var perils:Array = perilsFor(e.character, sd, playerPerils, opponentPerils);
				if (hasPerilId(perils, "disarmed"))
				{
					e.cancel = true;
				};
			}
			catch (err:*)
			{
			};
		}

		private function spawnStageItem(stageData:*, linkage:String, maxActive:int, nearPlayerSide:Boolean):void
		{
			try
			{
				var iref:* = stageData.ItemsRef;
				if (!iref) return;

				var activeCount:int = 0;
				if (iref.ItemsInUse)
				{
					for (var ii:int = 0; ii < iref.ItemsInUse.length; ii++)
					{
						if (iref.ItemsInUse[ii] != null) activeCount++;
					};
				};
				if (activeCount >= maxActive) return;

				var itemData:* = iref.getItemByLinkage(linkage);
				if (!itemData)
				{
					var itemDataCls:* = EngineRefs.ssf2("items.ItemData");
					var itemsListCls:* = EngineRefs.ssf2("items.ItemsListData");
					if (itemDataCls && itemsListCls)
					{
						var raw:* = itemsListCls.getItemByID(linkage);
						if (raw)
						{
							itemData = new itemDataCls();
							itemData.importData(raw);
						};
					};
				};
				if (!itemData) return;

				var spawnX:Number = (Math.random() * 160) - 80;
				var spawnY:Number = -90;
				var chars:* = stageData.Characters;
				if (chars)
				{
					for (var i:int = 0; i < chars.length; i++)
					{
						if (chars[i] && !chars[i].Dead && isPlayerSide(chars[i], stageData) == nearPlayerSide)
						{
							spawnX = Number(chars[i].X) + (Math.random() * 140 - 70);
							spawnY = Number(chars[i].Y) - 100;
							break;
						};
					};
				};

				if (linkage == "pokeball" && stageData.Pokemons && stageData.Pokemons.length > 0)
				{
					iref.PokemonClass = stageData.Pokemons[int(Math.random() * stageData.Pokemons.length)];
				}
				else if (linkage == "assistTrophy" && stageData.Assists && stageData.Assists.length > 0)
				{
					iref.AssistClass = stageData.Assists[int(Math.random() * stageData.Assists.length)];
				};

				var spawned:* = iref.generateItemObj(itemData, spawnX, spawnY, true);
				if (spawned)
				{
					var ownerChar:* = findSideOwner(stageData, nearPlayerSide);
					if (ownerChar)
					{
						spawned.setOwnerAPI(ownerChar);
						spawned.PlayerID = int(ownerChar.ID);
						spawned.TeamID = int(ownerChar.Team);
					};
					m_ownedItems.push({ "item": spawned, "forPlayer": nearPlayerSide });
				};
			}
			catch (err:*)
			{
			};
		}

		private function startBossMusic():void
		{
			stopBossMusic();
			try
			{
				var f:File = File.applicationDirectory.resolvePath(BOSS_MUSIC_REL);
				if (!f.exists)
				{
					EngineRefs.gameLog("[classic_mode_plus] boss music missing: " + f.nativePath);
					return;
				};
				var sq:* = EngineRefs.SoundQueue;
				if (sq && sq.instance)
				{
					sq.instance.stopMusic();
				};
				if (!m_bossMusicSound)
				{
					m_bossMusicSound = new Sound(new URLRequest(f.url));
				};
				m_bossMusicActive = true;
				m_bossMusicHudShown = false;
				playBossLoopChannel();
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[classic_mode_plus] startBossMusic err=" + err);
			};
		}

		private function playBossLoopChannel():void
		{
			if (!m_bossMusicActive || !m_bossMusicSound) return;
			try
			{
				if (m_bossMusicChannel)
				{
					m_bossMusicChannel.removeEventListener(Event.SOUND_COMPLETE, onBossMusicComplete);
					m_bossMusicChannel.stop();
				};
				var vol:Number = 0.7;
				try
				{
					var sdCls:* = EngineRefs.SaveData;
					if (sdCls && ("BGVolumeLevel" in sdCls)) vol = Number(sdCls.BGVolumeLevel);
				}
				catch (vErr:*)
				{
				};
				m_bossMusicChannel = m_bossMusicSound.play(0, 0, new SoundTransform(vol));
				if (m_bossMusicChannel)
				{
					m_bossMusicChannel.addEventListener(Event.SOUND_COMPLETE, onBossMusicComplete);
				};
			}
			catch (err:*)
			{
			};
		}

		private function onBossMusicComplete(e:Event):void
		{
			if (m_bossMusicActive)
			{
				playBossLoopChannel();
			};
		}

		private function tickBossMusicHudAndSuppressStock():void
		{
			if (m_elapsedFrames <= 45)
			{
				try
				{
					var sq:* = EngineRefs.SoundQueue;
					if (sq && sq.instance)
					{
						sq.instance.stopMusic();
					};
				}
				catch (err:*)
				{
				};
			};
			if (!m_bossMusicHudShown && m_elapsedFrames >= 12)
			{
				try
				{
					var gc:* = EngineRefs.GameController;
					var hud:* = gc ? gc.hud : null;
					if (hud && ("displayMusicInfo" in hud))
					{
						hud.displayMusicInfo("SSF2 Theme");
						m_bossMusicHudShown = true;
					};
				}
				catch (hudErr:*)
				{
				};
			};
		}

		private function stopBossMusic():void
		{
			m_bossMusicActive = false;
			m_bossMusicHudShown = false;
			if (m_bossMusicChannel)
			{
				try
				{
					m_bossMusicChannel.removeEventListener(Event.SOUND_COMPLETE, onBossMusicComplete);
					m_bossMusicChannel.stop();
				}
				catch (err:*)
				{
				};
				m_bossMusicChannel = null;
			};
		}

		public function onBeforeInputApply(e:Object, playerPerils:Array, opponentPerils:Array):void
		{
			if (!e || !e.character || !e.held || !e.pressed) return;
			try
			{
				var gc:* = EngineRefs.GameController;
				var sd:* = gc ? gc.stageData : null;
				if (!sd || sd.FreezeKeys || sd.StageEvent || sd.Paused || sd.GameEnded) return;
				var c:* = e.character;
				if (!("IsHuman" in c) || !c.IsHuman) return;
				var perils:Array = perilsFor(c, sd, playerPerils, opponentPerils);
				if (!hasPerilId(perils, "reverse")) return;

				var sdCls:* = EngineRefs.SaveData;
				var pidx:int = int(c.ID) - 1;
				if (!sdCls || !sdCls.Controllers || pidx < 0 || pidx >= sdCls.Controllers.length) return;
				var ctrl:* = sdCls.Controllers[pidx];
				if (!ctrl) return;
				var st:* = ctrl.getControlStatus();
				if (!st) return;

				var wasL:Boolean = Boolean(st.LEFT);
				st.LEFT = Boolean(st.RIGHT);
				st.RIGHT = wasL;

				var wasCL:Boolean = Boolean(st.C_LEFT);
				st.C_LEFT = Boolean(st.C_RIGHT);
				st.C_RIGHT = wasCL;

				var prevBits:int = int(e.held.controls);
				var newBits:int = int(st.controls);
				e.pressed.controls = newBits & (~prevBits);
				e.held.controls = newBits;
				e.cancel = true;
			}
			catch (err:*)
			{
			};
		}

		private function applyTimeBombExplosion(c:*):void
		{
			try
			{
				var AtkCls:* = EngineRefs.ssf2("engine.AttackDamage");
				if (AtkCls && ("takeDamage" in c))
				{
					var atk:* = new AtkCls(-1, null);
					atk.Damage = 18;
					atk.Power = 65;
					atk.KBConstant = 35;
					atk.Direction = 80;
					atk.ForceTumbleFall = true;
					atk.IsForward = (Math.random() < 0.5);
					atk.AttackID = m_elapsedFrames + 90000;
					atk.EffectID = "burn";
					c.takeDamage(atk);
					return;
				};
			}
			catch (err:*)
			{
			};
			c.dealDamage(18);
			if ("throbDamageCounter" in c) c.throbDamageCounter();
			c.Y = Number(c.Y) - 8;
			c.YSpeed = -14;
			c.XSpeed = (Math.random() < 0.5) ? -7 : 7;
		}

		private static function playBombSfx(sfxName:String):void
		{
			try
			{
				var sq:* = EngineRefs.SoundQueue;
				if (sq && sq.instance)
				{
					sq.instance.playSoundEffect(sfxName);
				};
			}
			catch (err:*)
			{
			};
		}

		private static function isFighterShielding(c:*):Boolean
		{
			try
			{
				if (("isIntangible" in c) && Boolean(c.isIntangible())) return true;
				var cstate:* = EngineRefs.ssf2("enums.CState");
				if (cstate && ("State" in c))
				{
					var st:uint = uint(c.State);
					if (st == uint(cstate.SHIELDING) || st == uint(cstate.AIR_DODGE)
						|| st == uint(cstate.DODGE_ROLL) || st == uint(cstate.SIDESTEP_DODGE))
					{
						return true;
					};
				};
				if (("InShield" in c) && Boolean(c.InShield)) return true;
			}
			catch (err:*)
			{
			};
			return false;
		}

		private static function hasPerilId(list:Array, id:String):Boolean
		{
			if (!list) return false;
			for (var i:int = 0; i < list.length; i++)
			{
				if (list[i].id == id) return true;
			};
			return false;
		}
	}
}
