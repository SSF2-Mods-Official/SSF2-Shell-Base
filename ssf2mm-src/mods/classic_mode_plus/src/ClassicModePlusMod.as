package
{
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.utils.getQualifiedClassName;
	import ssf2mm.shared.EngineRefs;

	/**
	 * Classic Mode Plus — adds SSF2's scrapped Peril Roulette difficulty (6)
	 * after Insane, using only existing classic_mode.swf assets.
	 */
	public class ClassicModePlusMod extends Sprite
	{
		private var m_host:*;
		private var m_runState:PerilRunState;
		private var m_effects:PerilEffects;
		private var m_ui:PerilRouletteUI;
		private var m_store:PerilSpecialSmashStore;
		private var m_unlockScreen:PerilUnlockScreen;
		private var m_specialMenu:PerilSpecialSmashMenu;
		private var m_versus:PerilVersusController;
		private var m_pendingVictoryUnlocks:Boolean = false;
		private var m_inMatch:Boolean = false;
		private var m_stageListening:Boolean = false;

		public function ClassicModePlusMod()
		{
			super();
			m_runState = new PerilRunState();
			m_effects = new PerilEffects();
			m_ui = new PerilRouletteUI();
			m_store = new PerilSpecialSmashStore();
			m_unlockScreen = new PerilUnlockScreen(m_ui.getPerilIconBitmapData);
			m_specialMenu = new PerilSpecialSmashMenu(m_store, m_ui.getPerilIconBitmapData);
			m_versus = new PerilVersusController();
		}

		public function onBoot(host:*):void
		{
			m_host = host;
			if (!host)
			{
				return;
			};

			setDifficultyRegistered(true);

			host.addHook("MODE_START", onModeStart);
			host.addHook("MATCH_START", onMatchStart);
			host.addHook("MATCH_END", onMatchEnd);
			host.addHook("MODE_END", onModeEnd);
			host.addHook("MENU_SHOW", onMenuShow);
			host.addHook("BEFORE_APPLY_DAMAGE", onBeforeApplyDamage);
			host.addHook("BEFORE_SHIELD", onBeforeShieldOrGrab);
			host.addHook("BEFORE_GRAB", onBeforeShieldOrGrab);
			host.addHook("BEFORE_INPUT_APPLY", onBeforeInputApply);
			host.patch("classic_plus.cmd", onDebugCommand);

			ensureStageListener(true);
			EngineRefs.gameLog("[classic_mode_plus] boot");
		}

		public function onBootEnd():void
		{
			setDifficultyRegistered(false);
			ensureStageListener(false);
			m_effects.onMatchEnd();
			m_ui.removeMatchHudIcons();
			m_ui.resetMenuState();
			m_specialMenu.detach();
			m_unlockScreen.closeCurrent();
			m_versus.reset(false);
			m_runState.resetRun();
			m_inMatch = false;

			if (m_host)
			{
				try
				{
					m_host["removeHook"]("MODE_START", onModeStart);
					m_host["removeHook"]("MATCH_START", onMatchStart);
					m_host["removeHook"]("MATCH_END", onMatchEnd);
					m_host["removeHook"]("MODE_END", onModeEnd);
					m_host["removeHook"]("MENU_SHOW", onMenuShow);
					m_host["removeHook"]("BEFORE_APPLY_DAMAGE", onBeforeApplyDamage);
					m_host["removeHook"]("BEFORE_SHIELD", onBeforeShieldOrGrab);
					m_host["removeHook"]("BEFORE_GRAB", onBeforeShieldOrGrab);
					m_host["removeHook"]("BEFORE_INPUT_APPLY", onBeforeInputApply);
					m_host["unpatch"]("classic_plus.cmd");
				}
				catch (err:*)
				{
				};
			};
			m_host = null;
		}

		private function setDifficultyRegistered(enable:Boolean):void
		{
			try
			{
				var menuCls:* = EngineRefs.ssf2("menus.ClassicModeMenu");
				if (!menuCls || !menuCls.difficultyList) return;
				var list:Array = menuCls.difficultyList as Array;
				var idx:int = list.indexOf(PerilRunState.DIFFICULTY_PERIL_ROULETTE);
				if (enable && idx < 0)
				{
					list.push(PerilRunState.DIFFICULTY_PERIL_ROULETTE);
				}
				else if (!enable && idx >= 0)
				{
					list.splice(idx, 1);
					if (uint(menuCls.difficulty) >= list.length)
					{
						menuCls.difficulty = 0;
					};
				};
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[classic_mode_plus] difficulty reg err=" + err);
			};
		}

		private function ensureStageListener(enable:Boolean):void
		{
			try
			{
				var mainCls:* = EngineRefs.Main;
				var stg:* = (mainCls && mainCls.Root) ? mainCls.Root.stage : null;
				if (!stg) return;
				if (enable && !m_stageListening)
				{
					stg.addEventListener(Event.ENTER_FRAME, onEnterFrame);
					m_stageListening = true;
				}
				else if (!enable && m_stageListening)
				{
					stg.removeEventListener(Event.ENTER_FRAME, onEnterFrame);
					m_stageListening = false;
				};
			}
			catch (err:*)
			{
			};
		}

		private function onEnterFrame(e:Event):void
		{
			if (m_inMatch)
			{
				var gc:* = EngineRefs.GameController;
				var sd:* = gc ? gc.stageData : null;
				if (sd)
				{
					m_versus.onTick(sd, m_ui, m_runState.playerPerils);
					m_effects.onTick(sd, m_runState, m_ui);
					m_ui.tickInMatchSpin();
					m_ui.tickMatchStartCard();
					if (m_runState.hasAnyActive() || m_versus.active)
					{
						var hudResolver:Function = m_versus.active ? m_versus.getPerilsForCharacter : null;
						m_ui.tickMatchHudIcons(sd, m_runState.playerPerils, m_runState.opponentPerils, hudResolver);
						m_ui.updatePauseOverlay(sd, m_runState.playerPerils, m_runState.opponentPerils, hudResolver);
					};
				};
				return;
			};

			if (m_runState.isPerilClassicRun() || m_runState.forcedPlayerPerils.length > 0 || m_runState.forcedOpponentPerils.length > 0)
			{
				m_ui.tickPreMatchMenu(m_runState);
			};
		}

		private function onModeStart(e:Object):void
		{
			var game:* = (e && e.game) ? e.game : null;
			var isClassicPeril:Boolean = m_runState.isPerilClassicRun();
			var hasForced:Boolean = m_runState.forcedPlayerPerils.length > 0 || m_runState.forcedOpponentPerils.length > 0;
			var specialExtra:Array = (!isClassicPeril && !hasForced) ? m_store.getSelectedPerilObjects() : [];
			var specialVersusOn:Boolean = (!isClassicPeril && !hasForced) && m_store.perilVersusSelected;
			if (!isClassicPeril && !hasForced && specialExtra.length == 0 && !specialVersusOn)
			{
				m_runState.runActive = false;
				m_runState.bossMode = false;
				m_runState.playerPerils = [];
				m_runState.opponentPerils = [];
				m_versus.reset(false);
				m_effects.setFighterPerilsResolver(null);
				return;
			};

			if (!isClassicPeril && !hasForced)
			{
				m_runState.runActive = false;
				m_runState.bossMode = false;
				m_runState.playerPerils = specialExtra.slice();
				m_runState.opponentPerils = specialExtra.slice();
				m_versus.reset(specialVersusOn);
				m_effects.setFighterPerilsResolver(specialVersusOn ? m_versus.getPerilsForCharacter : null);
				m_effects.applyOnModeStart(game, m_runState.playerPerils, m_runState.opponentPerils, false, 0, m_runState);
				return;
			};

			m_versus.reset(false);
			m_effects.setFighterPerilsResolver(null);
			m_runState.runActive = isClassicPeril;
			var matchIndex:int = 0;
			var matchType:String = "";
			var continues:int = 0;
			if (isClassicPeril)
			{
				try
				{
					var api:* = EngineRefs.ssf2("api.SSF2API");
					if (api)
					{
						var n:* = api.getGlobalVar("classic_mode_current_match_count");
						if (n != null) matchIndex = int(n);
						var list:* = api.getGlobalVar("classic_mode_match_list_data");
						if (list && matchIndex >= 0 && matchIndex < list.length && list[matchIndex] && list[matchIndex].data)
						{
							matchType = String(list[matchIndex].data.type || "");
						};
						var cont:* = api.getGlobalVar("classic_mode_continues");
						if (cont != null) continues = int(cont);
					};
				}
				catch (err:*)
				{
				};
			};

			m_runState.currentMatchIndex = matchIndex;
			m_runState.currentMatchType = matchType;

			if (m_runState.lastRolledMatchIndex != matchIndex)
			{
				m_runState.rollForMatch(matchIndex, matchType);
			}
			else if (hasForced)
			{
				if (m_runState.forcedPlayerPerils.length > 0) m_runState.playerPerils = m_runState.forcedPlayerPerils.slice();
				if (m_runState.forcedOpponentPerils.length > 0) m_runState.opponentPerils = m_runState.forcedOpponentPerils.slice();
				m_runState.bossMode = isClassicPeril && m_runState.isMasterHandMatch(matchIndex, matchType);
			};

			if (isClassicPeril)
			{
				m_runState.checkContinueMercy(continues);
				m_runState.recordEquipped(m_runState.playerPerils);
				m_runState.recordEquipped(m_runState.opponentPerils);
			};

			m_effects.applyOnModeStart(game, m_runState.playerPerils, m_runState.opponentPerils, isClassicPeril, matchIndex, m_runState);
		}

		private function onMatchStart(e:Object):void
		{
			m_inMatch = true;
			m_ui.resetMenuState();
			var gc:* = EngineRefs.GameController;
			var sd:* = gc ? gc.stageData : null;
			m_effects.onMatchStart(sd, m_runState);
			m_ui.initMatchHudIcons();
			if (m_runState.isPerilClassicRun() && m_runState.hasAnyActive())
			{
				m_ui.showMatchStartCard(sd, m_runState.playerPerils, m_runState.opponentPerils);
			};
			if (m_runState.hasAnyActive())
			{
				EngineRefs.gameLog("[classic_mode_plus] match start player=[" + formatPerilNames(m_runState.playerPerils)
					+ "] opp=[" + formatPerilNames(m_runState.opponentPerils) + "]");
				logSideDescriptions("PLAYER", m_runState.playerPerils);
				logSideDescriptions("OPP", m_runState.opponentPerils);
			};
		}

		private function onMatchEnd(e:Object):void
		{
			m_inMatch = false;
			if (m_runState.runActive && m_runState.bossMode)
			{
				try
				{
					var gc:* = EngineRefs.GameController;
					var sd:* = gc ? gc.stageData : null;
					var bossDead:Boolean = false;
					if (sd && sd.Enemies)
					{
						for (var ei:int = 0; ei < sd.Enemies.length; ei++)
						{
							var en:* = sd.Enemies[ei];
							if (en && (("Dead" in en && en.Dead) || ("HP" in en && Number(en.HP) <= 0)))
							{
								bossDead = true;
								break;
							};
						};
					};
					if (bossDead)
					{
						m_pendingVictoryUnlocks = true;
					};
				}
				catch (winErr:*)
				{
				};
			};
			m_effects.onMatchEnd();
			m_ui.removeMatchHudIcons();
			if (!m_runState.runActive && m_runState.forcedPlayerPerils.length == 0 && m_runState.forcedOpponentPerils.length == 0)
			{
				m_runState.playerPerils = [];
				m_runState.opponentPerils = [];
			};
		}

		private function onModeEnd(e:Object):void
		{
			m_inMatch = false;
			m_effects.onMatchEnd();
			m_ui.removeMatchHudIcons();
			m_ui.resetMenuState();
		}

		private function onMenuShow(e:Object):void
		{
			if (!e || !e.menu) return;
			var qn:String = getQualifiedClassName(e.menu);
			if (qn.indexOf("SpecialModeMenu") >= 0)
			{
				m_specialMenu.attachIfSpecialMenu(e.menu);
			}
			else
			{
				m_specialMenu.detach();
			};
			if (qn.indexOf("ClassicModeMenu") >= 0 || qn.indexOf("SoloMenu") >= 0
				|| qn.indexOf("TitleMenu") >= 0 || qn.indexOf("MainMenu") >= 0
				|| qn.indexOf("VSMenu") >= 0 || qn.indexOf("VersusMenu") >= 0)
			{
				if (m_pendingVictoryUnlocks && qn.indexOf("PreUnlockMenu") < 0 && qn.indexOf("PostUnlockMenu") < 0 && qn.indexOf("CreditsMenu") < 0)
				{
					m_pendingVictoryUnlocks = false;
					var unlockQueue:Array = m_store.recordRunClear(m_runState.equippedThisRun);
					if (unlockQueue.length > 0)
					{
						m_unlockScreen.showQueue(unlockQueue);
					};
				};
				if (qn.indexOf("CharacterSelectMenu") < 0)
				{
					m_store.clearSelections();
				};
				m_versus.reset(false);
				m_effects.setFighterPerilsResolver(null);
				m_runState.resetRun();
				m_runState.runActive = false;
				try
				{
					var mh:* = EngineRefs.ModHost;
					if (mh)
					{
						mh.setSessionFlag("perilRoulette", false);
					};
				}
				catch (err:*)
				{
				};
			};
		}

		private function onBeforeApplyDamage(e:Object):void
		{
			if (m_inMatch && m_versus.active && e && e.character && e.attack)
			{
				var gc:* = EngineRefs.GameController;
				var sd:* = gc ? gc.stageData : null;
				var atk:* = null;
				try
				{
					if ("Owner" in e.attack && e.attack.Owner) atk = e.attack.Owner;
					else if ("attacker" in e && e.attacker) atk = e.attacker;
					else if ("getOwner" in e.attack && e.attack.getOwner is Function) atk = e.attack.getOwner();
					else if ("PlayerID" in e.attack && int(e.attack.PlayerID) > 0 && sd && sd.getPlayerByID) atk = sd.getPlayerByID(int(e.attack.PlayerID));
				}
				catch (atkErr:*)
				{
				};
				if (atk && atk !== e.character)
				{
					m_versus.onHit(atk, e.character, m_ui);
				};
			};
			if (m_inMatch && (m_runState.hasAnyActive() || m_versus.active))
			{
				m_effects.onBeforeApplyDamage(e, m_runState.playerPerils, m_runState.opponentPerils);
			};
		}

		private function onBeforeShieldOrGrab(e:Object):void
		{
			if (m_inMatch && (m_runState.hasAnyActive() || m_versus.active))
			{
				m_effects.onBeforeShieldOrGrab(e, m_runState.playerPerils, m_runState.opponentPerils);
			};
		}

		private function onBeforeInputApply(e:Object):void
		{
			if (m_inMatch && (m_runState.hasAnyActive() || m_versus.active))
			{
				m_effects.onBeforeInputApply(e, m_runState.playerPerils, m_runState.opponentPerils);
			};
		}

		private function onDebugCommand(args:Array):String
		{
			if (!args || args.length == 0)
			{
				return "Usage: peril <list|status|clear|hud|unlock [all|reset|screen [id]]|random [n]|boss|stage <0-14>|p <ids...>|o <ids...>|<ids...>>";
			};
			var sub:String = String(args[0]).toLowerCase();

			if (sub == "unlock")
			{
				var uSub:String = args.length >= 2 ? String(args[1]).toLowerCase() : "all";
				if (uSub == "reset" || uSub == "off")
				{
					m_store.tempUnlockAll = false;
					return "Cleared temporary Special Smash unlocks.";
				};
				if (uSub == "screen" || uSub == "preview")
				{
					var key:String = args.length >= 3 ? String(args[2]) : "modes";
					m_unlockScreen.showQueue([m_store.buildUnlockPreviewEntry(key)]);
					return "Showing unlock screen preview for '" + key + "'.";
				};
				m_store.tempUnlockAll = true;
				return "Temporarily unlocked all 18 Extra Special Smash modes + Peril Versus (session-only).";
			};

			if (sub == "list")
			{
				var lines:Array = ["Peril Roulette (" + PerilCatalog.PERILS.length + " perils):"];
				for (var i:int = 0; i < PerilCatalog.PERILS.length; i++)
				{
					var p:Object = PerilCatalog.PERILS[i];
					lines.push("  " + p.id + " [" + (p.good ? "GOOD" : "BAD") + "] - " + p.description);
				};
				return lines.join("\n");
			};

			if (sub == "status")
			{
				return "ClassicPeril=" + m_runState.isPerilClassicRun()
					+ " boss=" + m_runState.bossMode
					+ " player=[" + formatPerilNames(m_runState.playerPerils) + "]"
					+ " opp=[" + formatPerilNames(m_runState.opponentPerils) + "]";
			};

			if (sub == "clear")
			{
				m_runState.forcedPlayerPerils = [];
				m_runState.forcedOpponentPerils = [];
				if (!m_runState.runActive)
				{
					m_runState.playerPerils = [];
					m_runState.opponentPerils = [];
					m_effects.onMatchEnd();
					m_ui.removeMatchHudIcons();
				};
				return "Cleared forced peril overrides.";
			};

			if (sub == "hud")
			{
				if (args.length >= 2 && String(args[1]).toLowerCase() == "reset")
				{
					m_ui.resetAllHudOffsets();
					return "Reset all peril HUD offsets: " + m_ui.getHudOffsetString();
				};
				if (args.length >= 4 && !isNaN(Number(args[2])) && !isNaN(Number(args[3])))
				{
					var slot:String = String(args[1]).toLowerCase();
					m_ui.setHudOffset(slot, Number(args[2]), Number(args[3]));
					return "Set peril HUD offset [" + slot + "]: " + m_ui.getHudOffsetString();
				};
				if (args.length >= 3 && !isNaN(Number(args[1])) && !isNaN(Number(args[2])))
				{
					m_ui.setHudOffset("p1", Number(args[1]), Number(args[2]));
					return "Set peril HUD offset [p1]: " + m_ui.getHudOffsetString();
				};
				return "Peril HUD offsets: " + m_ui.getHudOffsetString() + " (drag icons per HUD, or 'peril hud <p1|p2|p3|p4|boss> <dx> <dy>' / 'peril hud reset')";
			};

			if (sub == "boss")
			{
				var api:* = EngineRefs.ssf2("api.SSF2API");
				if (api) api.setGlobalVar("classic_start", 14);
				return "classic_start=14 (Master Hand). Start Classic Mode on Peril Roulette!";
			};

			if (sub == "stage")
			{
				if (args.length < 2 || isNaN(parseInt(args[1]))) return "Usage: peril stage <0-14>";
				var stIdx:int = Math.max(0, Math.min(14, parseInt(args[1])));
				var api2:* = EngineRefs.ssf2("api.SSF2API");
				if (api2) api2.setGlobalVar("classic_start", stIdx);
				return "classic_start=" + stIdx + ". Start Classic Mode to jump to match #" + stIdx + ".";
			};

			if (sub == "random")
			{
				var cnt:int = (args.length >= 2 && !isNaN(parseInt(args[1]))) ? Math.max(1, Math.min(4, parseInt(args[1]))) : 1;
				m_runState.forcedPlayerPerils = m_runState.rollWeightedSide(cnt, 0.05, false);
				m_runState.forcedOpponentPerils = m_runState.rollWeightedSide(cnt, 0.95, true);
				m_runState.playerPerils = m_runState.forcedPlayerPerils.slice();
				m_runState.opponentPerils = m_runState.forcedOpponentPerils.slice();
				applyLiveIfInMatch();
				return "Forced random (" + cnt + "x): player=[" + formatPerilNames(m_runState.playerPerils)
					+ "] opp=[" + formatPerilNames(m_runState.opponentPerils) + "]";
			};

			var forOpp:Boolean = (sub == "o" || sub == "opp" || sub == "opponent");
			var forPlr:Boolean = (sub == "p" || sub == "player");
			var startAt:int = (forOpp || forPlr) ? 1 : 0;
			if (args.length <= startAt)
			{
				return "Specify at least one peril ID. Run 'peril list' for IDs.";
			};

			var picked:Array = [];
			for (i = startAt; i < args.length; i++)
			{
				var found:Object = PerilCatalog.findById(String(args[i]));
				if (!found) return "Unknown peril '" + args[i] + "'. Run 'peril list'.";
				picked.push(found);
			};

			if (forOpp)
			{
				m_runState.forcedOpponentPerils = picked.slice();
				m_runState.opponentPerils = picked.slice();
			}
			else
			{
				m_runState.forcedPlayerPerils = picked.slice();
				m_runState.playerPerils = picked.slice();
			};
			applyLiveIfInMatch();
			return "Forced " + (forOpp ? "opponent" : "player") + ": [" + formatPerilNames(picked) + "]";
		}

		private function applyLiveIfInMatch():void
		{
			if (!m_inMatch) return;
			var gc:* = EngineRefs.GameController;
			var sd:* = gc ? gc.stageData : null;
			var game:* = gc ? gc.currentGame : null;
			m_effects.onMatchEnd();
			if (game)
			{
				m_effects.applyOnModeStart(game, m_runState.playerPerils, m_runState.opponentPerils, false, 0, m_runState);
			};
			if (sd)
			{
				if (sd.Characters)
				{
					for (var i:int = 0; i < sd.Characters.length; i++)
					{
						var ch:* = sd.Characters[i];
						if (ch && ("setSizeStatus" in ch))
						{
							try
							{
								ch.setSizeStatus(0);
							}
							catch (szErr:*)
							{
							};
						};
					};
				};
				m_effects.onMatchStart(sd, m_runState);
				m_ui.initMatchHudIcons();
			};
		}

		private static function logSideDescriptions(side:String, list:Array):void
		{
			if (!list) return;
			for (var i:int = 0; i < list.length; i++)
			{
				var p:Object = list[i];
				EngineRefs.gameLog("[classic_mode_plus]   " + side + ": " + p.name + " [" + (p.good ? "GOOD" : "BAD") + "] - " + p.description);
			};
		}

		private static function formatPerilNames(list:Array):String
		{
			if (!list || list.length == 0) return "none";
			var out:Array = [];
			for (var i:int = 0; i < list.length; i++)
			{
				out.push(list[i].name);
			};
			return out.join(" + ");
		}
	}
}
