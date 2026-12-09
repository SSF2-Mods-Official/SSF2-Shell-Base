package
{
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.DisplayObject;
	import flash.display.DisplayObjectContainer;
	import flash.display.InteractiveObject;
	import flash.display.Loader;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.events.IOErrorEvent;
	import flash.events.KeyboardEvent;
	import flash.events.MouseEvent;
	import flash.geom.Rectangle;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.geom.Matrix;
	import flash.system.ApplicationDomain;
	import flash.text.TextField;
	import flash.text.TextFieldType;
	import flash.text.TextFormat;
	import flash.text.TextFormatAlign;
	import flash.ui.Keyboard;
	import flash.utils.ByteArray;
	import flash.utils.getDefinitionByName;
	import flash.utils.getQualifiedClassName;

	/**
	 * JUMP2 on CSS: Classic map soft-starts real ClassicMode and freezes on match 1.
	 * Pool editor: vanilla or named shared universes (+ New… name) + partners. Also All-Star / congrats / select.
	 */
	public class ClassicClearPreviewMod extends Sprite
	{
		private static const UNIVERSE_NEW:String = "__new__";
		/** Stock Classic universes — only non-stock get `*` / registry entries. */
		/** Vanilla ClassicModeData.stagesList keys only (not named customs). */
		private static const STOCK_UNIVERSE:Object = {
			"smash": 1, "zelda": 1, "kirby": 1, "sonic": 1, "mario": 1, "kingdomhearts": 1,
			"bleach": 1, "naruto": 1, "megaman": 1, "streetfighter": 1, "starfox": 1,
			"talesof": 1, "earthbound": 1, "donkeykong": 1, "wario": 1, "yoshi": 1,
			"dragonball": 1, "finalfantasy": 1, "kidicarus": 1, "pokemon": 1, "metroid": 1,
			"misc": 1, "fzero": 1, "fireemblem": 1, "bomberman": 1, "castlevania": 1,
			"chibirobo": 1, "pacman": 1, "goldensun": 1, "gameandwatch": 1, "onepiece": 1,
			"rayman": 1
		};

		private static const RESOURCE_CLASSIC:String = "classic_mode";
		private static const RESOURCE_ALLSTAR:String = "allstar_mode";
		private static const RESOURCE_RESTAREA:String = "restarea";
		private static const MODE_MAP:int = 0;
		private static const MODE_ALLSTAR:int = 1;
		private static const MODE_CONGRATS:int = 2;
		private static const MODE_SELECT:int = 3;
		private static const MODE_COUNT:int = 4;
		private static const PICK_NONE:int = 0;
		private static const PICK_CHAR:int = 1;
		private static const PICK_STAGE:int = 2;
		private static const PICK_UNIVERSE:int = 3;
		/** ClassicMode builds 15 matches; sidebar has stage1…stage15. */
		private static const MAP_SLOT_COUNT:int = 15;
		private static const POOL_CHIP:Number = 36;
		private static const POOL_STAGE_W:Number = 52;
		private static const POOL_STAGE_H:Number = 30;
		/** Live folder-UI fit boxes (same as ExpansionFolderUi SLOT_SIZE). */
		private static const FIT_MAP:Array = [146, 140];
		private static const FIT_ALLSTAR:Array = [146, 140];
		private static const FIT_RESULTS:Array = [146, 140];
		private static const FIT_SELECT:Array = [74, 62];

		private var m_host:*;
		private var m_jumpWasDown:Boolean = false;
		private var m_previewMode:int = MODE_MAP;
		private var m_lastPort:int = 1;
		private var m_lastCharacter:String = null;
		private var m_opening:Boolean = false;
		private var m_overlay:Sprite = null;
		private var m_menu:MovieClip = null;
		private var m_pa:DisplayObject = null;
		private var m_paParent:DisplayObjectContainer = null;
		private var m_hud:TextField = null;
		private var m_hint:TextField = null;
		private var m_btnSave:Sprite = null;
		private var m_btnReset:Sprite = null;
		private var m_dragging:Boolean = false;
		private var m_dragOffX:Number = 0;
		private var m_dragOffY:Number = 0;
		private var m_baseX:Number = 0;
		private var m_baseY:Number = 0;
		private var m_fitScale:Number = 1;
		private var m_userScale:Number = 1;
		private var m_statsName:String = null;
		private var m_frameArmed:Boolean = false;
		private var m_charBd:BitmapData = null;
		private var m_selectBd:BitmapData = null;
		private var m_maskClip:DisplayObject = null;
		private var m_frameWait:int = 0;
		private var m_marioRef:DisplayObject = null;
		/** 0=hidden, 1=in front of pack PA, 2=behind pack PA. */
		private var m_marioLayer:int = 0;
		private var m_routeSeries:String = "misc";
		private var m_routeTeammates:Array = [];
		private var m_routeStages:Array = [];
		/** Universe key (vanilla slug or named registry slug). */
		private var m_universeTemplate:String = "misc";
		/** True when stages row is editable (named / legacy pack-id custom). */
		private var m_stagesEditable:Boolean = false;
		/** Session cache of named/custom universe slugs (survives registry miss). */
		private var m_namedSlugs:Object = {};
		private var m_namePrompt:Sprite = null;
		private var m_nameInput:TextField = null;
		private var m_pickState:int = PICK_NONE;
		private var m_pickSlot:int = -1;
		private var m_pickChar:String = null;
		private var m_mapMc:* = null;
		private var m_stageMenu:* = null;
		private var m_cssHiddenPorts:Array = null;
		/** Soft ClassicMode from JUMP map preview. */
		private var m_softMode:* = null;
		private var m_softCssMenu:* = null;
		private var m_softPoll:int = 0;
		private var m_softInfo:Object = null;
		private var m_softBound:Boolean = false;
		private var m_softSkipped:Boolean = false;
		private var m_softStubbed:Boolean = false;
		private var m_softInner:MovieClip = null;
		private var m_foeSlot:DisplayObjectContainer = null;
		private var m_poolPanel:Sprite = null;
		private var m_btnUniverse:Sprite = null;
		private var m_btnRemoveUniverse:Sprite = null;
		private var m_partnerRow:Sprite = null;
		private var m_stageRow:Sprite = null;
		private var m_dropPanel:Sprite = null;
		private var m_dropKind:String = null;
		private var m_stagePreview:Sprite = null;
		private var m_spIcon:DisplayObject = null;
		private var m_spLabel:TextField = null;
		private var m_spHandle:Sprite = null;
		private var m_spStageId:String = null;
		/** Baked from live Copy dims (corner under P1 PA). */
		private var m_spX:Number = -9;
		private var m_spY:Number = 252;
		private var m_spW:Number = 227;
		private var m_spH:Number = 110;
		private var m_spIconScale:Number = 0;
		private var m_spContentMask:Sprite = null;
		private var m_matchTf:* = null;
		private var m_foeTag:* = null;
		private var m_foeContainer:* = null;

		public function ClassicClearPreviewMod()
		{
			super();
		}

		public function onBoot(host:*):void
		{
			m_host = host;
			if (!host)
			{
				return;
			};
			host.addHook("CSS_SELECT_CHARACTER", onCssSelect);
			host.addHook("STAGE_SELECT", onStageSelectHook);
			host.addHook("KEY_EVENT", onKeyEvent);
			host.addHook("MENU_SHOW", onMenuShowAttach);
			host.addKeyListener(onKeyListener);
			attachFrame();
			gameLog("boot — JUMP2 soft Classic map-1; pool editor; Save/Reset S/R");
		}

		public function onBootEnd():void
		{
			closeOverlay();
			detachFrame();
			if (m_host)
			{
				try
				{
					m_host["removeHook"]("CSS_SELECT_CHARACTER", onCssSelect);
					m_host["removeHook"]("STAGE_SELECT", onStageSelectHook);
					m_host["removeHook"]("KEY_EVENT", onKeyEvent);
					m_host["removeHook"]("MENU_SHOW", onMenuShowAttach);
					m_host["removeKeyListener"](onKeyListener);
				}
				catch (err:*)
				{
				};
			};
			m_host = null;
		}

		private function onMenuShowAttach(ctx:Object):void
		{
			var menu:* = ctx ? ctx.menu : null;
			var q:String = menu ? getQualifiedClassName(menu) : "";
			if (m_overlay != null || q.indexOf("Classic") >= 0 || q.indexOf("MatchResults") >= 0)
			{
				attachFrame();
			}
			else
			{
				detachFrame();
			};
		}

		private function onCssSelect(ctx:Object):void
		{
			if (!ctx)
			{
				return;
			};
			if (ctx.port != null)
			{
				m_lastPort = int(ctx.port);
			};
			if (ctx.character)
			{
				m_lastCharacter = String(ctx.character);
				if (m_pickState == PICK_CHAR && (ctx.port == null || int(ctx.port) <= 1))
				{
					m_pickChar = String(ctx.character);
				};
			};
		}

		private function onStageSelectHook(ctx:Object):void
		{
			/* Route edit uses in-map dropdowns — ignore SSS. */
		}

		private function onKeyListener(e:KeyboardEvent):Boolean
		{
			if (!m_overlay || !e)
			{
				return (false);
			};
			if (e.keyCode == Keyboard.ESCAPE)
			{
				if (m_namePrompt)
				{
					closeNamePrompt();
					return (true);
				};
				if (m_dropPanel)
				{
					closeRouteDropdown();
					return (true);
				};
				closeOverlay();
				return (true);
			};
			if (m_namePrompt)
			{
				if (e.keyCode == Keyboard.ENTER)
				{
					confirmNamePrompt();
					return (true);
				};
				return (false);
			};
			if (m_dropPanel)
			{
				return (false);
			};
			if (e.keyCode == Keyboard.S)
			{
				saveCurrent();
				return (true);
			};
			if (e.keyCode == Keyboard.R)
			{
				resetCurrent();
				return (true);
			};
			if (e.keyCode == Keyboard.P)
			{
				toggleMarioRef();
				return (true);
			};
			if (e.keyCode == Keyboard.TAB || e.keyCode == 221)
			{
				cyclePreview();
				return (true);
			};
			if (e.keyCode == Keyboard.EQUAL || e.keyCode == Keyboard.NUMPAD_ADD)
			{
				nudgeScale(0.05);
				return (true);
			};
			if (e.keyCode == Keyboard.MINUS || e.keyCode == Keyboard.NUMPAD_SUBTRACT)
			{
				nudgeScale(-0.05);
				return (true);
			};
			if (e.keyCode >= Keyboard.NUMBER_1 && e.keyCode <= Keyboard.NUMBER_4)
			{
				jumpToMode(e.keyCode - Keyboard.NUMBER_1);
				return (true);
			};
			if (m_pa && nudgeFromKey(e))
			{
				return (true);
			};
			return (false);
		}

		private function onKeyEvent(ctx:Object):void
		{
			var e:KeyboardEvent;
			if (!m_overlay || !ctx)
			{
				return;
			};
			e = (ctx.event as KeyboardEvent) || (ctx["e"] as KeyboardEvent);
			if (!e)
			{
				return;
			};
			if (e.keyCode == Keyboard.ESCAPE)
			{
				if (m_namePrompt)
				{
					closeNamePrompt();
				}
				else if (m_dropPanel)
				{
					closeRouteDropdown();
				}
				else
				{
					closeOverlay();
				};
				ctx.cancel = true;
				ctx.consume = true;
			}
			else if (m_namePrompt)
			{
				if (e.keyCode == Keyboard.ENTER)
				{
					confirmNamePrompt();
					ctx.cancel = true;
					ctx.consume = true;
				};
				return;
			}
			else if (m_dropPanel)
			{
				return;
			}
			else if (e.keyCode == Keyboard.S)
			{
				saveCurrent();
				ctx.cancel = true;
				ctx.consume = true;
			}
			else if (e.keyCode == Keyboard.R)
			{
				resetCurrent();
				ctx.cancel = true;
				ctx.consume = true;
			}
			else if (e.keyCode == Keyboard.P)
			{
				toggleMarioRef();
				ctx.cancel = true;
				ctx.consume = true;
			}
			else if (e.keyCode >= Keyboard.NUMBER_1 && e.keyCode <= Keyboard.NUMBER_4)
			{
				jumpToMode(e.keyCode - Keyboard.NUMBER_1);
				ctx.cancel = true;
				ctx.consume = true;
			}
			else if (e.keyCode == Keyboard.TAB)
			{
				cyclePreview();
				ctx.cancel = true;
				ctx.consume = true;
			};
		}

		private function attachFrame():void
		{
			var st:* = rootStage();
			if (!st || m_frameArmed)
			{
				return;
			};
			st.addEventListener(Event.ENTER_FRAME, onEnterFrame, false, 0, true);
			m_frameArmed = true;
		}

		private function detachFrame():void
		{
			var st:* = rootStage();
			if (st && m_frameArmed)
			{
				st.removeEventListener(Event.ENTER_FRAME, onEnterFrame);
			};
			m_frameArmed = false;
		}

		private function onEnterFrame(e:Event):void
		{
			var jump:Boolean = anyJump2Down();
			if (m_overlay && m_menu && m_frameWait > 0)
			{
				m_frameWait--;
				if (tryBindResultsPa(m_menu) || m_frameWait == 0)
				{
					m_frameWait = 0;
					finishResultsPa();
				};
			};
			if (jump && !m_jumpWasDown)
			{
				if (m_overlay)
				{
					cyclePreview();
				}
				else if (isCssOnscreen())
				{
					requestOpen();
				};
			};
			m_jumpWasDown = jump;
			refreshHud();
		}

		/** JUMP2 only — JUMP1 stays free for CSS costume alts. */
		private function anyJump2Down():Boolean
		{
			var SaveData:*;
			var list:*;
			var i:int;
			var c:*;
			try
			{
				SaveData = getDefinitionByName("com.mcleodgaming.ssf2.util.SaveData");
				list = SaveData["Controllers"];
				if (!list)
				{
					return (false);
				};
				for (i = 0; i < list.length; i++)
				{
					c = list[i];
					if (c && c.IsDown(c._JUMP2))
					{
						return (true);
					};
				};
			}
			catch (err:*)
			{
			};
			return (false);
		}

		private function isCssOnscreen():Boolean
		{
			var MenuController:*;
			var menu:*;
			try
			{
				MenuController = getDefinitionByName("com.mcleodgaming.ssf2.controllers.MenuController");
				menu = MenuController["CurrentCharacterSelectMenu"];
				if (menu && menu.isOnscreen && menu.isOnscreen())
				{
					return (true);
				};
			}
			catch (err:*)
			{
			};
			return (false);
		}

		private function cyclePreview():void
		{
			m_previewMode = (m_previewMode + 1) % MODE_COUNT;
			gameLog("cycle mode=" + m_previewMode + " (" + modeLabel() + ")");
			jumpToMode(m_previewMode);
		}

		private function jumpToMode(mode:int):void
		{
			if (mode < 0 || mode >= MODE_COUNT)
			{
				mode = MODE_MAP;
			};
			m_previewMode = mode;
			if (m_overlay)
			{
				closeOverlay();
			};
			m_opening = false;
			if (isCssOnscreen())
			{
				requestOpen();
			};
		}

		private function requestOpen():void
		{
			var info:Object;
			var ids:Array;
			if (m_opening || m_overlay)
			{
				return;
			};
			info = resolveSelectedCharacter();
			if (!info || !info.statsName)
			{
				notifyHost("Portrait preview: select a character first");
				return;
			};
			m_statsName = String(info.statsName);
			m_opening = true;
			gameLog("requestOpen mode=" + m_previewMode + " (" + modeLabel() + ") char=" + m_statsName);
			ids = resourceIdsForMode();
			if (ids.length == 0)
			{
				m_opening = false;
				openOverlay(info);
				return;
			};
			if (m_host && m_host.ensureResourcesLoaded)
			{
				m_host.ensureResourcesLoaded(ids, function():void
				{
					m_opening = false;
					openOverlay(info);
				}, function():void
				{
					m_opening = false;
					gameLog("resource fail ids=" + ids.join(","));
					openOverlay(info);
				});
			}
			else
			{
				m_opening = false;
				openOverlay(info);
			};
		}

		private function resourceIdsForMode():Array
		{
			if (m_previewMode == MODE_ALLSTAR)
			{
				return [RESOURCE_RESTAREA];
			};
			if (m_previewMode == MODE_SELECT)
			{
				return [];
			};
			return [RESOURCE_CLASSIC];
		}

		private function viewKey():String
		{
			if (m_previewMode == MODE_ALLSTAR)
			{
				return "allstar";
			};
			if (m_previewMode == MODE_CONGRATS)
			{
				return "results";
			};
			if (m_previewMode == MODE_SELECT)
			{
				return "select";
			};
			return "classicMap";
		}

		private function modeLabel():String
		{
			if (m_previewMode == MODE_ALLSTAR)
			{
				return "All-Star stage";
			};
			if (m_previewMode == MODE_CONGRATS)
			{
				return "Congratulations";
			};
			if (m_previewMode == MODE_SELECT)
			{
				return "Select chip";
			};
			return "Classic map";
		}

		private function fitSize():Array
		{
			if (m_previewMode == MODE_ALLSTAR)
			{
				return FIT_ALLSTAR;
			};
			if (m_previewMode == MODE_CONGRATS)
			{
				return FIT_RESULTS;
			};
			if (m_previewMode == MODE_SELECT)
			{
				return FIT_SELECT;
			};
			return FIT_MAP;
		}

		private function resolveSelectedCharacter():Object
		{
			var MenuController:*;
			var menu:*;
			var settings:*;
			var idx:int;
			var character:String;
			var costume:int;
			var team:int;
			var statsName:String;
			var ResourceManager:*;
			try
			{
				MenuController = getDefinitionByName("com.mcleodgaming.ssf2.controllers.MenuController");
				menu = MenuController["CurrentCharacterSelectMenu"];
				if (menu && menu.GameObj && menu.GameObj.PlayerSettings)
				{
					settings = menu.GameObj.PlayerSettings;
					idx = m_lastPort - 1;
					if (idx < 0 || idx >= settings.length)
					{
						idx = 0;
					};
					character = String(settings[idx].character || "");
					costume = int(settings[idx].costume);
					team = int(settings[idx].team);
					if ((!character || character == "null") && m_lastCharacter)
					{
						character = m_lastCharacter;
					};
					if (!character || character == "random")
					{
						return (null);
					};
					statsName = character;
					try
					{
						ResourceManager = getDefinitionByName("com.mcleodgaming.ssf2.util.ResourceManager");
						if (ResourceManager && ResourceManager.resolveCostumeStatsName)
						{
							statsName = String(ResourceManager.resolveCostumeStatsName(character) || character);
						};
					}
					catch (err2:*)
					{
					};
					return ({
						"character": character,
						"statsName": statsName,
						"costume": costume,
						"team": team,
						"port": (idx + 1)
					});
				};
			}
			catch (err:*)
			{
			};
			if (m_lastCharacter && m_lastCharacter != "random")
			{
				return ({
					"character": m_lastCharacter,
					"statsName": m_lastCharacter,
					"costume": -1,
					"team": -1,
					"port": m_lastPort
				});
			};
			return (null);
		}

		private function openOverlay(info:Object):void
		{
			var root:*;
			var bg:Sprite;
			var st:*;
			if (m_overlay)
			{
				closeOverlay();
			};
			root = hostRoot();
			if (!root)
			{
				return;
			};
			m_overlay = new Sprite();
			m_overlay.name = "classic_clear_preview_overlay";
			bg = new Sprite();
			/* Soft Classic draws under the HUD — keep map mode transparent. */
			if (m_previewMode == MODE_MAP)
			{
				bg.graphics.beginFill(0x000000, 0);
				m_overlay.mouseEnabled = false;
			}
			else
			{
				bg.graphics.beginFill(0x000000, 0.55);
			};
			bg.graphics.drawRect(-2000, -2000, 5000, 5000);
			bg.graphics.endFill();
			bg.mouseEnabled = false;
			m_overlay.addChild(bg);
			st = rootStage();
			if (st)
			{
				st.addEventListener(MouseEvent.MOUSE_WHEEL, onWheel, false, 0, true);
			};
			loadPng(String(info.statsName), "charselect.png", function(bd:BitmapData):void
			{
				m_charBd = bd;
				loadPng(String(info.statsName), "select.png", function(sel:BitmapData):void
				{
					m_selectBd = sel;
					if (m_previewMode == MODE_SELECT)
					{
						buildSelectChip(info);
					}
					else if (m_previewMode == MODE_ALLSTAR)
					{
						buildAllstarStage(info);
					}
					else if (m_previewMode == MODE_CONGRATS)
					{
						buildCongratulations(info);
					}
					else
					{
						/* Map chrome (HUD / Save / pool) waits for soft settle. */
						softStartClassicMap(info);
						return;
					};
					showMapEditorChrome(info);
				});
			});
			root.addChild(m_overlay);
			if (m_host && m_host.setInputBlocked)
			{
				m_host.setInputBlocked(true);
			};
			if (m_previewMode != MODE_MAP)
			{
				notifyHost(modeLabel() + ": " + info.statsName);
			};
		}

		/** HUD + Save/Reset + hint — for Classic map, only after soft settle. */
		private function showMapEditorChrome(info:Object):void
		{
			if (!m_overlay)
			{
				return;
			};
			if (!m_hud)
			{
				m_hud = makeHud();
				m_hud.mouseEnabled = false;
				m_overlay.addChild(m_hud);
			};
			if (!m_hint)
			{
				m_hint = makeHint();
				m_hint.mouseEnabled = false;
				m_overlay.addChild(m_hint);
			};
			if (!m_btnSave || !m_btnReset)
			{
				addActionButtons();
			};
			refreshHud();
			raiseOverlayChrome();
			notifyHost(modeLabel() + ": " + (info && info.statsName ? info.statsName : "")
				+ (m_previewMode == MODE_MAP ? " — universe + partner pools" : ""));
			if (m_previewMode == MODE_MAP)
			{
				gameLog("map editor ready=1");
			};
		}

		private function onWheel(e:MouseEvent):void
		{
			if (!m_overlay || !m_pa)
			{
				return;
			};
			/* Dropdown / name prompt owns the wheel — do not scale PA. */
			if (m_dropPanel || m_namePrompt)
			{
				return;
			};
			nudgeScale(e.delta > 0 ? 0.05 : -0.05);
			e.stopPropagation();
		}

		private function addActionButtons():void
		{
			m_btnSave = makeButton("Save (S)", 0x2a6a2a, 10, 56);
			m_btnReset = makeButton("Reset (R)", 0x6a2a2a, 120, 56);
			/* Strong refs — weak listeners on these closures were GC'd before settle. */
			m_btnSave.addEventListener(MouseEvent.CLICK, onSaveClick, false, 0, false);
			m_btnReset.addEventListener(MouseEvent.CLICK, onResetClick, false, 0, false);
			m_overlay.addChild(m_btnSave);
			m_overlay.addChild(m_btnReset);
		}

		private function onSaveClick(e:MouseEvent):void
		{
			if (e)
			{
				e.stopPropagation();
			};
			if (m_dropPanel)
			{
				closeRouteDropdown();
			};
			saveCurrent();
		}

		private function onResetClick(e:MouseEvent):void
		{
			if (e)
			{
				e.stopPropagation();
			};
			if (m_dropPanel)
			{
				closeRouteDropdown();
			};
			resetCurrent();
		}

		/** Keep Save / Reset / pool chrome above the soft Classic menu. */
		private function raiseOverlayChrome():void
		{
			var root:*;
			if (!m_overlay)
			{
				return;
			};
			root = m_overlay.parent;
			if (root)
			{
				root.addChild(m_overlay);
			};
			m_overlay.mouseEnabled = false;
			m_overlay.mouseChildren = true;
			if (m_btnSave)
			{
				m_overlay.addChild(m_btnSave);
			};
			if (m_btnReset)
			{
				m_overlay.addChild(m_btnReset);
			};
			if (m_poolPanel)
			{
				m_overlay.addChild(m_poolPanel);
			};
			if (m_hud)
			{
				m_overlay.addChild(m_hud);
			};
			if (m_hint)
			{
				m_overlay.addChild(m_hint);
			};
			if (m_dropPanel)
			{
				m_overlay.addChild(m_dropPanel);
			};
			if (m_namePrompt)
			{
				m_overlay.addChild(m_namePrompt);
			};
		}

		private function makeButton(label:String, color:uint, x:Number, y:Number):Sprite
		{
			var s:Sprite = new Sprite();
			var tf:TextField;
			s.graphics.beginFill(color, 0.95);
			s.graphics.lineStyle(1, 0xffffff, 0.9);
			s.graphics.drawRect(0, 0, 100, 28);
			s.graphics.endFill();
			s.x = x;
			s.y = y;
			s.buttonMode = true;
			s.mouseChildren = false;
			tf = new TextField();
			tf.defaultTextFormat = new TextFormat("Arial", 13, 0xffffff, true, null, null, null, null, TextFormatAlign.CENTER);
			tf.text = label;
			tf.width = 100;
			tf.height = 24;
			tf.y = 4;
			tf.mouseEnabled = false;
			s.addChild(tf);
			return (s);
		}

		/**
		 * Soft-start real ClassicMode (same as CSS ready → initMatch) and freeze
		 * before nextMatch so JUMP stays on match-1 map for PA edit.
		 */
		private function softStartClassicMap(info:Object):void
		{
			var MenuController:*;
			var ResourceManager:*;
			var ClassicModeClass:Class;
			var ClassicMenuClass:Class;
			var SSF2API:*;
			var menu:*;
			var game:*;
			var res:*;
			var modeApi:*;
			var lives:int;
			tearDownSoftClassic(false);
			m_softInfo = info;
			m_softBound = false;
			m_softSkipped = false;
			m_softStubbed = false;
			m_softPoll = 0;
			try
			{
				MenuController = getDefinitionByName("com.mcleodgaming.ssf2.controllers.MenuController");
				ResourceManager = getDefinitionByName("com.mcleodgaming.ssf2.util.ResourceManager");
				ClassicModeClass = getDefinitionByName("com.mcleodgaming.ssf2.modes.ClassicMode") as Class;
				menu = MenuController["CurrentCharacterSelectMenu"];
				if (!menu || !menu.GameObj)
				{
					gameLog("map soft fail via=no-css");
					buildPlainBoard(info, "Classic map (no CSS)");
					showMapEditorChrome(info);
					return;
				};
				game = menu.GameObj;
				res = ResourceManager.getResourceByID(RESOURCE_CLASSIC);
				if (!res || !res.getProp)
				{
					gameLog("map soft fail via=no-classic_mode");
					buildPlainBoard(info, "Classic map (no resource)");
					showMapEditorChrome(info);
					return;
				};
				modeApi = res.getProp("mode");
				if (!modeApi)
				{
					gameLog("map soft fail via=no-mode-api");
					buildPlainBoard(info, "Classic map (no mode)");
					showMapEditorChrome(info);
					return;
				};
				try
				{
					ClassicMenuClass = getDefinitionByName("com.mcleodgaming.ssf2.menus.ClassicModeMenu") as Class;
					if (ClassicMenuClass)
					{
						lives = int(ClassicMenuClass["lives"]);
						if (lives < 1)
						{
							lives = 3;
						};
						if (game.LevelData)
						{
							game.LevelData.lives = lives;
							game.LevelData.difficulty = ClassicMenuClass["difficultyList"][ClassicMenuClass["difficulty"]];
						};
					};
				}
				catch (errLives:*)
				{
				};
				try
				{
					SSF2API = getDefinitionByName("com.mcleodgaming.ssf2.api.SSF2API");
					if (SSF2API && SSF2API.setGlobalVar)
					{
						SSF2API.setGlobalVar("classic_start", 0);
					};
				}
				catch (errG:*)
				{
				};
				m_softCssMenu = menu;
				try
				{
					if (menu.removeSelf)
					{
						menu.removeSelf();
					};
				}
				catch (errRm:*)
				{
				};
				loadRouteFromInfo(String(info.statsName));
				applyLiveClassicMode(String(info.statsName));
				/* 4th arg stub=true → CustomMode.startMatch returns without launching. */
				m_softMode = new ClassicModeClass(game, {}, {"classAPI": modeApi}, true);
				m_softMode.PreviousMenu = m_softCssMenu;
				addEventListener(Event.ENTER_FRAME, onSoftClassicPoll, false, 0, true);
				gameLog("map soft start char=" + info.statsName + " stub=1");
				return;
			}
			catch (err:*)
			{
				gameLog("map soft fail err=" + err);
			};
			tearDownSoftClassic(false);
			buildPlainBoard(info, "Classic map (fallback)");
			showMapEditorChrome(info);
		}

		private function onSoftClassicPoll(e:Event):void
		{
			var root:*;
			var menu:MovieClip;
			var inner:MovieClip;
			var render:*;
			var player:*;
			var slot:DisplayObjectContainer;
			var frame:int;
			var settled:int;
			m_softPoll++;
			if (m_softBound)
			{
				holdSoftMapFrame();
				return;
			};
			if (m_softPoll > 240)
			{
				removeEventListener(Event.ENTER_FRAME, onSoftClassicPoll);
				gameLog("map soft timeout poll=" + m_softPoll);
				showMapEditorChrome(m_softInfo);
				return;
			};
			root = hostRoot();
			if (!root)
			{
				return;
			};
			menu = findMenuClassicMode(root as DisplayObjectContainer);
			if (!menu)
			{
				return;
			};
			m_menu = menu;
			inner = menu["menu"] as MovieClip;
			if (!inner)
			{
				return;
			};
			m_softInner = inner;
			/*
			 * Real onSkipped uses frame 180. A nested clip with totalFrames=150 ends on
			 * the nextMatch script — never treat last-frame as settled.
			 */
			settled = softSettledFrame(inner);
			frame = int(inner.currentFrame);
			render = inner["renderMovement"];
			player = render ? render["playerContainer"] : null;
			slot = player ? (player["pixelArt0"] as DisplayObjectContainer) : null;
			if (!slot)
			{
				slot = findNamedDescendant(menu, "pixelArt0", 12);
			};
			if (!slot)
			{
				return;
			};
			/*
			 * modeInstance is typed ClassicMode — assigning an Object throws #1034 every
			 * frame. Freeze with holdSoftMapFrame / settled skip instead; never assign.
			 */
			if (!m_softStubbed)
			{
				m_softStubbed = true;
				gameLog("map soft stub skip typed=1 frame=" + frame + " total=" + inner.totalFrames);
			};
			if (!m_softSkipped)
			{
				m_softSkipped = true;
				try
				{
					if (menu["readyToSkip"] !== undefined)
					{
						menu["readyToSkip"] = true;
					};
					inner.gotoAndPlay(settled);
					gameLog("map soft skip play=" + settled + " from=" + frame + " total=" + inner.totalFrames);
				}
				catch (errSkip:*)
				{
					gameLog("map soft skip fail err=" + errSkip);
				};
				return;
			};
			frame = int(inner.currentFrame);
			if (frame < settled && m_softPoll < 180)
			{
				return;
			};
			holdSoftMapFrame();
			frame = int(inner.currentFrame);
			try
			{
				m_mapMc = inner["sidebar"] ? inner["sidebar"]["map"] : null;
			}
			catch (errMap:*)
			{
				m_mapMc = null;
			};
			m_paParent = slot;
			try
			{
				m_foeSlot = null;
				m_foeTag = null;
				m_foeContainer = null;
				if (render && render["foeContainer"])
				{
					m_foeContainer = render["foeContainer"];
					if (m_foeContainer["pixelArt0"])
					{
						m_foeSlot = m_foeContainer["pixelArt0"] as DisplayObjectContainer;
					};
					m_foeTag = m_foeContainer["tag"];
				};
				m_matchTf = inner["match_mc"] ? inner["match_mc"]["match"] : null;
			}
			catch (errFoe:*)
			{
				m_foeSlot = null;
			};
			armLiveMapPa(slot, m_softInfo);
			paintMapAsPickedCharacter();
			addPoolPanel();
			showMapEditorChrome(m_softInfo);
			logLivePoolCheck(String(m_statsName || ""));
			m_softBound = true;
			gameLog("map via=soft frame=" + frame + " map=" + (m_mapMc ? 1 : 0)
				+ " partners=" + m_routeTeammates.length + " stages=" + m_routeStages.length
				+ " universe=" + m_universeTemplate + " stock=" + String(m_statsName || ""));
		}

		/** Prove live ClassicModeData pools for this id (same getters Classic uses). */
		private function logLivePoolCheck(packId:String):void
		{
			var ClassicModeClass:Class;
			var data:*;
			var series:String = "?";
			var stage:String = "?";
			var partner:String = "?";
			var teammates:String = "?";
			if (!packId)
			{
				return;
			};
			try
			{
				data = classicModeDataClass();
				if (data && data.seriesList)
				{
					series = data.seriesList[packId] != null ? String(data.seriesList[packId]) : "";
				};
				if (data && data.teammateList && data.teammateList[packId] != null)
				{
					teammates = String(data.teammateList[packId]);
				};
				ClassicModeClass = getDefinitionByName("com.mcleodgaming.ssf2.modes.ClassicMode") as Class;
				if (ClassicModeClass)
				{
					if (ClassicModeClass["getNextStage"] != null)
					{
						stage = String(ClassicModeClass["getNextStage"](packId, []));
					};
					if (ClassicModeClass["getRandomTeammate"] != null)
					{
						partner = String(ClassicModeClass["getRandomTeammate"](packId, []));
					};
				};
			}
			catch (err:*)
			{
				gameLog("pool live fail id=" + packId + " err=" + err);
				return;
			};
			gameLog("pool live id=" + packId + " series=" + series
				+ " stage=" + stage + " partner=" + partner
				+ " teammates=" + teammates);
		}

		/**
		 * Keep live updateCharPA transform. Do not re-apply classicMap here — that moved preview off live.
		 * Drag edits the inner PA (or root); Save writes absolute x/y/scale.
		 */
		private function armLiveMapPa(slot:DisplayObjectContainer, info:Object):void
		{
			var rootPa:DisplayObject;
			var inner:DisplayObject;
			if (!slot)
			{
				gameLog("map pa miss slot=0");
				return;
			};
			rootPa = findLiveClassicPa(slot);
			if (!rootPa)
			{
				gameLog("map pa miss via=empty");
				return;
			};
			inner = null;
			try
			{
				if (rootPa is DisplayObjectContainer)
				{
					inner = (rootPa as DisplayObjectContainer).getChildByName("PA");
				};
			}
			catch (errIn:*)
			{
			};
			m_pa = inner ? inner : rootPa;
			m_fitScale = 1;
			m_baseX = 0;
			m_baseY = 0;
			m_userScale = m_pa.scaleX > 0 ? Number(m_pa.scaleX) : 1;
			armDrag(m_pa);
			gameLog("map pa via=live inner=" + (inner ? 1 : 0)
				+ " x=" + int(m_pa.x) + " y=" + int(m_pa.y)
				+ " scale=" + m_userScale.toFixed(2));
		}

		private function findLiveClassicPa(slot:DisplayObjectContainer):DisplayObject
		{
			var i:int;
			var child:DisplayObject;
			if (!slot)
			{
				return null;
			};
			for (i = 0; i < slot.numChildren; i++)
			{
				child = slot.getChildAt(i);
				if (!child)
				{
					continue;
				};
				try
				{
					if (child.name == "placeholder")
					{
						continue;
					};
				}
				catch (err:*)
				{
				};
				return child;
			};
			return null;
		}

		/** Click handlers only — leave updateSidebar costume stocks alone. */
		private function armExistingMapStocks():void
		{
			var i:int;
			var stageNode:*;
			var n:int = 0;
			if (!m_mapMc)
			{
				gameLog("map sidebar miss");
				return;
			};
			try
			{
				i = 1;
				while (m_mapMc.stages && m_mapMc.stages["stage" + i])
				{
					stageNode = m_mapMc.stages["stage" + i];
					armStockClick(stageNode, i - 1);
					n++;
					i++;
					if (i > MAP_SLOT_COUNT)
					{
						break;
					};
				};
			}
			catch (errSt:*)
			{
				gameLog("map sidebar arm fail: " + errSt);
			};
			gameLog("map sidebar arm=" + n);
		}

		/** Pin settled map frame every tick after paint. */
		private function holdSoftMapFrame():void
		{
			var inner:MovieClip = m_softInner;
			var settled:int;
			if (!inner)
			{
				return;
			};
			try
			{
				settled = softSettledFrame(inner);
				if (int(inner.currentFrame) != settled)
				{
					inner.gotoAndStop(settled);
				};
				inner.stop();
				if (m_menu)
				{
					m_menu.stop();
				};
			}
			catch (err:*)
			{
			};
		}

		/**
		 * Classic onSkipped → frame 180. Never use the last frame of a short timeline
		 * (e.g. 150) — that script calls nextMatch.
		 */
		private function softSettledFrame(inner:MovieClip):int
		{
			var total:int;
			if (!inner)
			{
				return (1);
			};
			total = int(inner.totalFrames);
			if (total >= 180)
			{
				return (180);
			};
			if (total > 40)
			{
				return (total - 30);
			};
			return (Math.max(1, total - 1));
		}

		/** Stub modeInstance so timeline/AS nextMatch cannot start the fight. */
		private function softModeStub(real:*):Object
		{
			var data:Object = {};
			try
			{
				if (real && real.m_modeData)
				{
					data = real.m_modeData;
				};
			}
			catch (err:*)
			{
			};
			return ({
				"m_modeData": data,
				"nextMatch": function ():void
				{
					gameLog("map freeze nextMatch");
				},
				"continueMatch": function ():void
				{
					gameLog("map freeze continueMatch");
				},
				"getCurrentMatch": function ():*
				{
					try
					{
						if (real && real.getCurrentMatch)
						{
							return (real.getCurrentMatch());
						};
					}
					catch (err2:*)
					{
					};
					return (null);
				}
			});
		}

		private function findMenuClassicMode(root:DisplayObjectContainer):MovieClip
		{
			var i:int;
			var child:DisplayObject;
			var found:MovieClip;
			if (!root)
			{
				return (null);
			};
			try
			{
				for (i = 0; i < root.numChildren; i++)
				{
					child = root.getChildAt(i);
					if (child is MovieClip)
					{
						if (child["menu"] is MovieClip && (child["modeInstance"] != null || child.name.indexOf("classic") >= 0))
						{
							if (MovieClip(child)["menu"]["renderMovement"] || MovieClip(child)["menu"]["sidebar"])
							{
								return (child as MovieClip);
							};
						};
						found = findMenuClassicMode(child as DisplayObjectContainer);
						if (found)
						{
							return (found);
						};
					}
					else if (child is DisplayObjectContainer)
					{
						found = findMenuClassicMode(child as DisplayObjectContainer);
						if (found)
						{
							return (found);
						};
					};
				};
			}
			catch (err:*)
			{
			};
			return (null);
		}

		private function tearDownSoftClassic(restoreCss:Boolean = true):void
		{
			var api:*;
			var css:*;
			var menu:*;
			removeEventListener(Event.ENTER_FRAME, onSoftClassicPoll);
			menu = m_menu;
			m_menu = null;
			try
			{
				if (menu)
				{
					if (menu["removeSelf"])
					{
						menu["removeSelf"]();
					}
					else if (menu.parent)
					{
						menu.parent.removeChild(menu);
					};
				};
			}
			catch (errMenu:*)
			{
			};
			try
			{
				if (m_softMode)
				{
					api = m_softMode.APIInstance;
					if (api && api.dispose)
					{
						api.dispose();
					};
					if (m_softMode["removeSelf"])
					{
						m_softMode["removeSelf"]();
					};
					if (m_softMode["destroy"])
					{
						m_softMode["destroy"]();
					};
				};
			}
			catch (err:*)
			{
			};
			m_softMode = null;
			m_softBound = false;
			m_softSkipped = false;
			m_softStubbed = false;
			m_softPoll = 0;
			m_softInfo = null;
			m_softInner = null;
			m_mapMc = null;
			css = m_softCssMenu;
			m_softCssMenu = null;
			if (restoreCss && css)
			{
				try
				{
					if (css.show)
					{
						css.show();
					}
					else if (css["addSelf"])
					{
						css["addSelf"]();
					};
				}
				catch (err2:*)
				{
				};
				gameLog("map soft teardown restoreCss=1");
			}
			else
			{
				gameLog("map soft teardown restoreCss=0");
			};
		}

		/** Opponent PA on foeContainer.pixelArt0 (display only; drag edits P1). Base costume. */
		private function installFoePa(slot:DisplayObjectContainer, charId:String, afterPreload:Boolean = false):void
		{
			var mc:MovieClip;
			var ph:DisplayObject;
			if (!slot || !charId)
			{
				return;
			};
			try
			{
				while (slot.numChildren > 0)
				{
					slot.removeChildAt(0);
				};
			}
			catch (err:*)
			{
			};
			mc = getLibraryMc(charId + "_classic");
			if (!mc && !afterPreload)
			{
				/* Expansion charselect.png may still be decoding — warm then retry. */
				gameLog("map foe miss=" + charId);
				preloadExpansionFolder(charId, function ():void
				{
					if (m_pickChar == charId && m_foeSlot == slot)
					{
						gameLog("map foe retry=" + charId);
						installFoePa(slot, charId, true);
					};
				});
			};
			if (!mc)
			{
				mc = getLibraryMc("placeholder_classic");
			};
			if (!mc)
			{
				return;
			};
			try
			{
				ph = slot["placeholder"] as DisplayObject;
				if (ph)
				{
					mc.x = ph.x;
					mc.y = ph.y;
					if (ph.parent)
					{
						ph.parent.removeChild(ph);
					};
				};
			}
			catch (err2:*)
			{
			};
			applyBaseCostume(mc, charId, true);
			slot.addChild(mc);
			setFoeTag(charId);
			gameLog("map foe base=" + charId);
		}

		/** Base costume (-1): AdjustColor + paletteSwap / paletteSwapPA. */
		private function applyBaseCostume(mc:DisplayObject, charId:String, usePaPalette:Boolean):void
		{
			var SSF2API:*;
			var Utils:*;
			var costumeData:Object;
			var swap:Object;
			if (!mc || !charId)
			{
				return;
			};
			try
			{
				SSF2API = getDefinitionByName("com.mcleodgaming.ssf2.api.SSF2API");
				Utils = getDefinitionByName("com.mcleodgaming.ssf2.util.Utils");
				if (!SSF2API || !SSF2API.getCostumeData || !Utils)
				{
					return;
				};
				costumeData = SSF2API.getCostumeData(charId, -1, -1) as Object;
				if (!costumeData)
				{
					costumeData = {};
				};
				if (Utils.setColorFilters)
				{
					Utils.setColorFilters(mc, costumeData);
				};
				if (usePaPalette)
				{
					swap = costumeData.paletteSwapPA;
					if (swap && Utils.replacePalette)
					{
						Utils.replacePalette(mc, swap);
					};
				}
				else
				{
					swap = costumeData.paletteSwap;
					if (!swap)
					{
						swap = {"colors": [], "replacements": []};
					};
					if (Utils.replacePalette)
					{
						Utils.replacePalette(mc, swap, 2, false, true);
					};
				};
			}
			catch (err:*)
			{
			};
		}

		private function setFoeTag(charId:String):void
		{
			var SSF2API:*;
			var stats:*;
			var name:String;
			var tag:* = m_foeTag;
			if (!charId)
			{
				return;
			};
			try
			{
				if (!tag && m_foeContainer)
				{
					tag = m_foeContainer["tag"];
					m_foeTag = tag;
				};
				if (!tag)
				{
					return;
				};
				name = charId.toUpperCase();
				SSF2API = getDefinitionByName("com.mcleodgaming.ssf2.api.SSF2API");
				if (SSF2API && SSF2API.getCharacterStats)
				{
					stats = SSF2API.getCharacterStats(charId);
					if (stats && stats.displayName)
					{
						name = String(stats.displayName).toUpperCase();
					};
				};
				if (tag.text != null)
				{
					tag.text = name;
				}
				else if (tag["name_txt"])
				{
					tag["name_txt"].text = name;
				};
			}
			catch (err:*)
			{
			};
		}

		private function buildAllstarStage(info:Object):void
		{
			var stageMc:MovieClip;
			var names:Array = ["stage_restarea", "restarea_bg"];
			var i:int;
			var board:Sprite;
			var holder:Sprite;
			var back:MovieClip;
			for (i = 0; i < names.length; i++)
			{
				stageMc = getLibraryMc(String(names[i]));
				if (stageMc)
				{
					break;
				};
			};
			if (stageMc)
			{
				m_menu = stageMc;
				stageMc.x = 320;
				stageMc.y = 180;
				// Fit 640×360 stage into the overlay without blowing PA.
				try
				{
					stageMc.scaleX = 0.9;
					stageMc.scaleY = 0.9;
				}
				catch (err:*)
				{
				};
				m_overlay.addChild(stageMc);
				holder = new Sprite();
				holder.x = 0;
				holder.y = -20;
				stageMc.addChild(holder);
				m_paParent = holder;
				m_baseX = 0;
				m_baseY = 0;
				installCharPa(info, holder);
				gameLog("allstar via=stage_restarea");
				return;
			};
			board = new Sprite();
			board.graphics.beginFill(0x0a1220, 0.96);
			board.graphics.drawRect(40, 30, 560, 320);
			board.graphics.endFill();
			m_overlay.addChild(board);
			back = getLibraryMc("allstar_back");
			if (back)
			{
				back.x = 320;
				back.y = 200;
				board.addChild(back);
			};
			gameLog("restarea stage miss — allstar_back fallback");
			m_paParent = board;
			m_baseX = 320;
			m_baseY = 200;
			installCharPa(info, board);
		}

		private function buildCongratulations(info:Object):void
		{
			var menu:MovieClip = getLibraryMc("menu_classic_congratulations");
			if (!menu)
			{
				menu = getLibraryMc("menu_allstar_congratulations");
			};
			if (!menu)
			{
				buildPlainBoard(info, "Congratulations (fallback)");
				return;
			};
			m_menu = menu;
			menu.x = 320;
			menu.y = 180;
			installMenuStubs(menu, info);
			m_overlay.addChild(menu);
			tryAdvanceToTrophyFrame(menu);
			if (!tryBindResultsPa(menu))
			{
				m_frameWait = 90;
			}
			else
			{
				finishResultsPa();
			};
		}

		private function installMenuStubs(menu:MovieClip, info:Object):void
		{
			var stub:Object;
			var settings:Object;
			if (!menu)
			{
				return;
			};
			settings = {
				"playerSettings": [{
					"character": info.character || "mario",
					"costume": int(info.costume),
					"team": int(info.team)
				}],
				"levelData": {"difficulty": 3}
			};
			stub = {
				"topIndex": 0,
				"bonusLimit": 8,
				"updateCharPA": function(a:*=null, b:*=null):void
				{
				},
				"getStandState": function():int
				{
					return (1);
				}
			};
			try
			{
				menu["self"] = stub;
				menu["modeInstance"] = {"m_modeData": {}};
				menu["readyToSkip"] = true;
				menu["readyToSpeed"] = false;
				menu["readyToSkipEnd"] = false;
				menu["readyToScroll"] = false;
				menu["speeding"] = false;
				menu["gameSettings"] = settings;
				menu["playerSettings"] = settings.playerSettings;
			}
			catch (err:*)
			{
			};
		}

		private function tryAdvanceToTrophyFrame(menu:MovieClip):void
		{
			var i:int;
			var total:int;
			if (!menu)
			{
				return;
			};
			try
			{
				total = int(menu.totalFrames);
				for (i = 0; i < total; i++)
				{
					menu.addFrameScript(i, null);
				};
			}
			catch (err:*)
			{
			};
			try
			{
				menu.gotoAndStop(Math.max(1, total - 5));
			}
			catch (err2:*)
			{
				try
				{
					menu.gotoAndStop("congrats");
				}
				catch (err3:*)
				{
					menu.stop();
				};
			};
		}

		private function tryBindResultsPa(menu:MovieClip):Boolean
		{
			var holder:DisplayObjectContainer;
			if (!menu)
			{
				return (false);
			};
			holder = findNamedDescendant(menu, "pa", 10);
			if (!holder)
			{
				holder = findNamedDescendant(menu, "placeholder", 10);
			};
			if (!holder)
			{
				return (false);
			};
			m_paParent = holder;
			return (true);
		}

		private function finishResultsPa():void
		{
			var info:Object = resolveSelectedCharacter();
			if (!m_paParent || !info)
			{
				return;
			};
			installCharPa(info, m_paParent);
		}

		/**
		 * Select chip editor: 74×62 plate (2× display for clarity).
		 * Charselect cover-fits into that box; optional select.png chrome as outline only
		 * (do not draw baked PA from select.png — that was blowing up the preview).
		 */
		private function buildSelectChip(info:Object):void
		{
			var board:Sprite;
			var plate:Sprite;
			var maskShape:Sprite;
			var title:TextField;
			var dispW:Number = FIT_SELECT[0] * 2;
			var dispH:Number = FIT_SELECT[1] * 2;
			var chipBmp:Bitmap;
			var chipFit:Number;
			board = new Sprite();
			board.graphics.beginFill(0x101820, 0.96);
			board.graphics.drawRect(40, 30, 560, 320);
			board.graphics.endFill();
			m_overlay.addChild(board);
			title = new TextField();
			title.defaultTextFormat = new TextFormat("Arial", 16, 0xE8D080, true);
			title.text = "Select chip — PA cover-fits 74×62 · Save re-bakes select.png";
			title.width = 540;
			title.height = 24;
			title.x = 56;
			title.y = 40;
			title.mouseEnabled = false;
			m_overlay.addChild(title);
			plate = new Sprite();
			plate.x = 320;
			plate.y = 200;
			// Light-blue CSS plate behind PA.
			plate.graphics.beginFill(0x4a90d9, 1);
			plate.graphics.drawRect(-dispW * 0.5, -dispH * 0.5, dispW, dispH);
			plate.graphics.endFill();
			board.addChild(plate);
			maskShape = new Sprite();
			maskShape.graphics.beginFill(0xffffff, 1);
			maskShape.graphics.drawRect(-dispW * 0.5, -dispH * 0.5, dispW, dispH);
			maskShape.graphics.endFill();
			plate.addChild(maskShape);
			m_maskClip = maskShape;
			m_paParent = plate;
			m_baseX = 0;
			m_baseY = 0;
			// Fit box is display size so PA matches the visible plate (not tiny 74×62 under 2× zoom).
			installCharPaSized(info, plate, dispW, dispH, true);
			if (m_pa && m_maskClip)
			{
				m_pa.mask = m_maskClip;
			};
			// Reference: faint outline of current select.png fitted into the plate.
			if (m_selectBd)
			{
				chipFit = Math.min(dispW / m_selectBd.width, dispH / m_selectBd.height);
				chipBmp = new Bitmap(m_selectBd.clone());
				chipBmp.smoothing = true;
				chipBmp.scaleX = chipFit;
				chipBmp.scaleY = chipFit;
				chipBmp.x = -m_selectBd.width * chipFit * 0.5;
				chipBmp.y = -m_selectBd.height * chipFit * 0.5;
				chipBmp.alpha = 0.35;
				plate.addChild(chipBmp);
			};
		}

		private function buildPlainBoard(info:Object, label:String):void
		{
			var board:Sprite;
			var title:TextField;
			board = new Sprite();
			board.graphics.beginFill(0x101820, 0.95);
			board.graphics.drawRect(40, 30, 560, 320);
			board.graphics.endFill();
			m_overlay.addChild(board);
			title = new TextField();
			title.defaultTextFormat = new TextFormat("Arial", 16, 0xE8D080, true);
			title.text = label;
			title.width = 500;
			title.height = 24;
			title.x = 56;
			title.y = 40;
			title.mouseEnabled = false;
			m_overlay.addChild(title);
			m_paParent = board;
			m_baseX = 320;
			m_baseY = 200;
			installCharPa(info, board);
		}

		private function installCharPa(info:Object, parent:DisplayObjectContainer):void
		{
			var fit:Array = fitSize();
			installCharPaSized(info, parent, Number(fit[0]), Number(fit[1]), m_previewMode == MODE_SELECT);
		}

		/**
		 * @param cover if true, scale = max (fill box); else min (contain). Select chip uses cover.
		 */
		private function installCharPaSized(info:Object, parent:DisplayObjectContainer, fitW:Number, fitH:Number, cover:Boolean):void
		{
			var bmp:Bitmap;
			var wrap:Sprite;
			var t:Object;
			var placeholder:DisplayObject;
			var sx:Number;
			var sy:Number;
			if (!parent || !m_charBd)
			{
				notifyHost(modeLabel() + ": missing charselect.png for " + (info ? info.statsName : "?"));
				gameLog("pa miss charselect bd=" + (m_charBd ? 1 : 0));
				return;
			};
			placeholder = null;
			try
			{
				placeholder = parent["placeholder"] as DisplayObject;
			}
			catch (err:*)
			{
			};
			if (placeholder)
			{
				m_baseX = placeholder.x;
				m_baseY = placeholder.y;
				if (placeholder.parent)
				{
					placeholder.parent.removeChild(placeholder);
				};
			};
			clearChildrenExceptMask(parent);
			sx = fitW / Math.max(1, m_charBd.width);
			sy = fitH / Math.max(1, m_charBd.height);
			m_fitScale = cover ? Math.max(sx, sy) : Math.min(sx, sy);
			t = readViewLocal(String(info.statsName), viewKey());
			m_userScale = Number(t.scale > 0 ? t.scale : 1);
			wrap = new Sprite();
			bmp = new Bitmap(m_charBd.clone());
			bmp.smoothing = true;
			bmp.x = -m_charBd.width * 0.5;
			bmp.y = -m_charBd.height * 0.5;
			wrap.addChild(bmp);
			wrap.scaleX = m_fitScale * m_userScale;
			wrap.scaleY = m_fitScale * m_userScale;
			wrap.x = m_baseX + Number(t.x);
			wrap.y = m_baseY + Number(t.y);
			parent.addChild(wrap);
			m_pa = wrap;
			if (m_maskClip && parent == m_paParent)
			{
				m_pa.mask = m_maskClip;
			};
			armDrag(wrap);
			drawFitOutline(parent, fitW, fitH);
			gameLog("pa install fit=" + int(fitW) + "x" + int(fitH)
				+ " bd=" + m_charBd.width + "x" + m_charBd.height
				+ " fitScale=" + m_fitScale.toFixed(3)
				+ " user=" + m_userScale.toFixed(2)
				+ " cover=" + (cover ? 1 : 0));
		}

		/** Cyan outline = live fit box so scale matches in-game. */
		private function drawFitOutline(parent:DisplayObjectContainer, w:Number = 0, h:Number = 0):void
		{
			var g:Sprite;
			var fit:Array;
			if (!m_overlay || !parent)
			{
				return;
			};
			if (w <= 0 || h <= 0)
			{
				fit = fitSize();
				w = Number(fit[0]);
				h = Number(fit[1]);
			};
			g = new Sprite();
			g.graphics.lineStyle(1, 0x00ffff, 0.7);
			g.graphics.drawRect(m_baseX - w * 0.5, m_baseY - h * 0.5, w, h);
			g.mouseEnabled = false;
			parent.addChild(g);
		}

		private function clearChildrenExceptMask(node:DisplayObjectContainer):void
		{
			var i:int;
			var child:DisplayObject;
			if (!node)
			{
				return;
			};
			for (i = node.numChildren - 1; i >= 0; i--)
			{
				child = node.getChildAt(i);
				if (child == m_maskClip)
				{
					continue;
				};
				node.removeChildAt(i);
			};
		}


		private function loadRouteFromInfo(packId:String):void
		{
			var info:Object = readInfoLocal(packId);
			var classic:Object;
			m_routeSeries = "misc";
			m_routeTeammates = [];
			m_routeStages = [];
			if (!info)
			{
				return;
			};
			classic = info.classicMode as Object;
			if (!classic)
			{
				return;
			};
			if (classic.series != null)
			{
				m_routeSeries = String(classic.series);
			};
			m_routeTeammates = csvOrArrayToList(classic.teammates);
			m_routeStages = csvOrArrayToList(classic.stages);
			refreshNamedSlugCache();
			/* Named/custom always editable; stock vanilla read-only. */
			if (m_routeSeries && (isNamedClassicUniverse(m_routeSeries) || !isStockUniverse(m_routeSeries)))
			{
				if (m_routeSeries == packId || m_routeSeries == "custom")
				{
					m_universeTemplate = packId;
					m_routeSeries = packId;
				}
				else
				{
					m_universeTemplate = m_routeSeries;
					rememberNamedSlug(m_routeSeries);
				};
				m_stagesEditable = true;
				syncStagesFromUniverse();
			}
			else
			{
				m_universeTemplate = m_routeSeries;
				m_stagesEditable = false;
				if (!m_universeTemplate)
				{
					m_universeTemplate = detectUniverseTemplate();
					if (m_universeTemplate == "custom" || m_universeTemplate == packId || !isStockUniverse(m_universeTemplate))
					{
						if (m_universeTemplate == "custom" || m_universeTemplate == packId)
						{
							m_universeTemplate = "misc";
						};
					};
					m_routeSeries = m_universeTemplate;
				};
				m_stagesEditable = m_routeSeries ? !isStockUniverse(m_routeSeries) : false;
				syncStagesFromUniverse();
			};
		}

		/** Editable shared pool — any non-stock (custom/named) universe, always. */
		private function isCustomUniverse():Boolean
		{
			var key:String = m_universeTemplate || m_routeSeries;
			if (m_stagesEditable)
			{
				return (true);
			};
			if (!key)
			{
				return (false);
			};
			return (!isStockUniverse(key));
		}

		private function expansionPacksClass():Class
		{
			try
			{
				return (getDefinitionByName("com.mcleodgaming.ssf2.util.ExpansionCharacterPacks") as Class);
			}
			catch (err:*)
			{
			};
			return (null);
		}

		private function rememberNamedSlug(slug:String):void
		{
			if (slug)
			{
				m_namedSlugs[slug] = true;
			};
		}

		private function refreshNamedSlugCache():void
		{
			var Packs:Class = expansionPacksClass();
			var fn:Function;
			var reg:Object;
			var k:String;
			var root:File;
			var listing:Array;
			var i:int;
			var folder:File;
			var info:Object;
			var classic:Object;
			var series:String;
			var stages:String;
			var cleaned:Object;
			m_namedSlugs = {};
			pruneStockFromUniversesFile();
			try
			{
				fn = Packs ? Packs["readClassicUniverseRegistry"] as Function : null;
				if (fn != null)
				{
					reg = fn();
					for (k in reg)
					{
						if (!isStockUniverseKey(k))
						{
							rememberNamedSlug(k);
						};
					};
				};
			}
			catch (err:*)
			{
			};
			/* Recover only non-stock series from character info.json. */
			try
			{
				root = new File(File.applicationDirectory.resolvePath("expansions/character").nativePath);
				if (!root.exists)
				{
					return;
				};
				listing = root.getDirectoryListing();
				i = 0;
				while (i < listing.length)
				{
					folder = listing[i] as File;
					i++;
					if (!folder || !folder.isDirectory)
					{
						continue;
					};
					info = readInfoLocal(folder.name);
					classic = info ? info.classicMode as Object : null;
					if (!classic || classic.series == null)
					{
						continue;
					};
					series = String(classic.series);
					if (!series || isStockUniverseKey(series) || series == folder.name)
					{
						continue;
					};
					rememberNamedSlug(series);
					stages = classic.stages is Array
						? (classic.stages as Array).join(",")
						: (classic.stages != null ? String(classic.stages) : "");
					writeUniversesFileLocal(series, series, stages);
				};
			}
			catch (errScan:*)
			{
			};
		}

		private function isStockUniverseKey(slug:String):Boolean
		{
			return Boolean(slug) && STOCK_UNIVERSE[slug] == 1;
		}

		private function isNamedClassicUniverse(slug:String):Boolean
		{
			var Packs:Class = expansionPacksClass();
			var fn:Function;
			if (!slug || isStockUniverseKey(slug))
			{
				return (false);
			};
			if (m_namedSlugs[slug])
			{
				return (true);
			};
			if (!Packs)
			{
				return (false);
			};
			try
			{
				fn = Packs["isNamedClassicUniverse"] as Function;
				if (fn != null && Boolean(fn(slug)))
				{
					rememberNamedSlug(slug);
					return (true);
				};
			}
			catch (err:*)
			{
			};
			return (false);
		}

		/** Stock vanilla stage pools only — everything else is custom. */
		private function isStockUniverse(slug:String):Boolean
		{
			if (!slug || slug == "custom")
			{
				return (false);
			};
			if (m_statsName != null && slug == m_statsName)
			{
				return (false);
			};
			return (isStockUniverseKey(slug));
		}

		private function universeDisplayName(slug:String, withStar:Boolean = false):String
		{
			var Packs:Class = expansionPacksClass();
			var reg:Object;
			var entry:Object;
			var fn:Function;
			var label:String;
			var custom:Boolean;
			if (!slug)
			{
				return ("");
			};
			label = slug;
			/* Star only named customs — never stock ClassicModeData keys. */
			custom = slug != UNIVERSE_NEW && !isStockUniverseKey(slug)
				&& (Boolean(m_namedSlugs[slug]) || isNamedClassicUniverse(slug)
					|| (m_statsName != null && slug == m_statsName));
			try
			{
				fn = Packs ? Packs["readClassicUniverseRegistry"] as Function : null;
				if (fn != null)
				{
					reg = fn();
					entry = reg && reg[slug] ? reg[slug] as Object : null;
					if (entry && entry["name"] != null && String(entry["name"]).length > 0)
					{
						label = String(entry["name"]);
					};
				};
			}
			catch (err:*)
			{
			};
			if (withStar && custom)
			{
				label = label + " *";
			};
			return (label);
		}

		/** Drop stock keys that were wrongly written into classic_universes.json. */
		private function pruneStockFromUniversesFile():void
		{
			var file:File;
			var stream:FileStream;
			var raw:Object;
			var cleaned:Object;
			var k:String;
			var dirty:Boolean = false;
			try
			{
				file = new File(File.applicationDirectory.resolvePath("expansions/classic_universes.json").nativePath);
				if (!file.exists)
				{
					return;
				};
				stream = new FileStream();
				stream.open(file, FileMode.READ);
				raw = JSON.parse(stream.readUTFBytes(stream.bytesAvailable)) as Object;
				stream.close();
				if (!raw)
				{
					return;
				};
				cleaned = {};
				for (k in raw)
				{
					if (isStockUniverseKey(k))
					{
						dirty = true;
						continue;
					};
					cleaned[k] = raw[k];
				};
				if (!dirty)
				{
					return;
				};
				stream = new FileStream();
				stream.open(file, FileMode.WRITE);
				stream.writeUTFBytes(JSON.stringify(cleaned));
				stream.close();
				gameLog("universes prune stock=1");
			}
			catch (err:*)
			{
				gameLog("universes prune fail: " + err);
			};
		}

		/** Always write registry via nativePath so customs stick across boots. */
		private function writeUniversesFileLocal(slug:String, displayName:String, stagesCsv:String):Boolean
		{
			var file:File;
			var stream:FileStream;
			var raw:Object = {};
			var text:String;
			var k:String;
			var stages:Array;
			var name:String;
			if (!slug || isStockUniverseKey(slug))
			{
				return (false);
			};
			try
			{
				file = new File(File.applicationDirectory.resolvePath("expansions/classic_universes.json").nativePath);
				if (file.exists)
				{
					stream = new FileStream();
					stream.open(file, FileMode.READ);
					text = stream.readUTFBytes(stream.bytesAvailable);
					stream.close();
					raw = JSON.parse(text) as Object;
					if (!raw)
					{
						raw = {};
					};
				};
				stages = stagesCsv && stagesCsv.length > 0 ? stagesCsv.split(",") : [];
				name = displayName && displayName.length > 0 ? displayName : slug;
				if (raw[slug] && raw[slug]["name"] && (!displayName || displayName == slug))
				{
					name = String(raw[slug]["name"]);
				};
				raw[slug] = {"name": name, "stages": stages};
				if (!file.parent.exists)
				{
					file.parent.createDirectory();
				};
				stream = new FileStream();
				stream.open(file, FileMode.WRITE);
				stream.writeUTFBytes(JSON.stringify(raw));
				stream.close();
				gameLog("universes write ok=1 slug=" + slug + " path=" + file.nativePath);
				return (true);
			}
			catch (err:*)
			{
				gameLog("universes write fail: " + err);
			};
			return (false);
		}

		private function upsertNamedUniverse(slug:String, displayName:String, stagesCsv:String):String
		{
			var Packs:Class = expansionPacksClass();
			var fn:Function;
			var out:String = slug;
			try
			{
				fn = Packs ? Packs["upsertClassicUniverse"] as Function : null;
				if (fn != null)
				{
					out = String(fn(slug, displayName, stagesCsv));
				};
			}
			catch (err:*)
			{
			};
			writeUniversesFileLocal(out, displayName, stagesCsv);
			rememberNamedSlug(out);
			m_stagesEditable = true;
			return (out);
		}

		/** Delete custom universe from registry + live stagesList; retarget packs to misc. */
		private function removeNamedUniverse(slug:String):void
		{
			var Packs:Class;
			var fn:Function;
			var data:*;
			var stagesList:Object;
			var seriesList:Object;
			var k:String;
			var file:File;
			var stream:FileStream;
			var raw:Object;
			var cleaned:Object;
			var root:File;
			var listing:Array;
			var i:int;
			var folder:File;
			var info:Object;
			var classic:Object;
			if (!slug || isStockUniverseKey(slug) || slug == UNIVERSE_NEW)
			{
				notifyHost("Only custom universes can be removed");
				return;
			};
			try
			{
				Packs = expansionPacksClass();
				fn = Packs ? Packs["deleteClassicUniverse"] as Function : null;
				if (fn != null)
				{
					fn(slug);
				};
			}
			catch (errDel:*)
			{
			};
			try
			{
				file = new File(File.applicationDirectory.resolvePath("expansions/classic_universes.json").nativePath);
				if (file.exists)
				{
					stream = new FileStream();
					stream.open(file, FileMode.READ);
					raw = JSON.parse(stream.readUTFBytes(stream.bytesAvailable)) as Object;
					stream.close();
					cleaned = {};
					for (k in raw)
					{
						if (k != slug)
						{
							cleaned[k] = raw[k];
						};
					};
					stream = new FileStream();
					stream.open(file, FileMode.WRITE);
					stream.writeUTFBytes(JSON.stringify(cleaned));
					stream.close();
				};
			}
			catch (errFile:*)
			{
				gameLog("universes remove file fail: " + errFile);
			};
			try
			{
				data = classicModeDataClass();
				stagesList = data ? data.stagesList as Object : null;
				seriesList = data ? data.seriesList as Object : null;
				if (stagesList && stagesList[slug] != null)
				{
					delete stagesList[slug];
				};
				if (seriesList)
				{
					for (k in seriesList)
					{
						if (String(seriesList[k]) == slug)
						{
							seriesList[k] = "misc";
						};
					};
				};
			}
			catch (errLive:*)
			{
			};
			try
			{
				root = new File(File.applicationDirectory.resolvePath("expansions/character").nativePath);
				if (root.exists)
				{
					listing = root.getDirectoryListing();
					i = 0;
					while (i < listing.length)
					{
						folder = listing[i] as File;
						i++;
						if (!folder || !folder.isDirectory)
						{
							continue;
						};
						info = readInfoLocal(folder.name);
						classic = info ? info.classicMode as Object : null;
						if (!classic || String(classic.series) != slug)
						{
							continue;
						};
						classic.series = "misc";
						info.classicMode = classic;
						try
						{
							file = new File(folder.resolvePath("info.json").nativePath);
							stream = new FileStream();
							stream.open(file, FileMode.WRITE);
							stream.writeUTFBytes(JSON.stringify(info));
							stream.close();
						}
						catch (errW:*)
						{
						};
					};
				};
			}
			catch (errScan:*)
			{
			};
			if (m_namedSlugs)
			{
				delete m_namedSlugs[slug];
			};
			m_universeTemplate = "misc";
			m_routeSeries = "misc";
			m_stagesEditable = false;
			try
			{
				data = classicModeDataClass();
				stagesList = data ? data.stagesList as Object : null;
				if (stagesList && stagesList["misc"])
				{
					m_routeStages = csvOrArrayToList(String(stagesList["misc"]));
				};
			}
			catch (errMisc:*)
			{
			};
			writeClassicModeLocal(m_statsName);
			applyLiveClassicMode(m_statsName);
			refreshPoolRows();
			gameLog("universes remove ok=1 slug=" + slug);
			notifyHost("Removed universe " + slug);
			refreshHud();
		}

		private function uniqueUniverseSlug(displayName:String):String
		{
			var Packs:Class = expansionPacksClass();
			var fn:Function;
			try
			{
				fn = Packs ? Packs["uniqueUniverseSlug"] as Function : null;
				if (fn != null)
				{
					return (String(fn(displayName, null)));
				};
			}
			catch (err:*)
			{
			};
			return (String(displayName || "universe").toLowerCase().replace(/[^a-z0-9]+/g, "_"));
		}

		private function syncStagesFromUniverse():void
		{
			var data:* = classicModeDataClass();
			var stagesList:Object;
			var csv:String;
			try
			{
				stagesList = data ? data.stagesList as Object : null;
				if (stagesList && m_universeTemplate && stagesList[m_universeTemplate])
				{
					csv = String(stagesList[m_universeTemplate]);
					if (csv.length > 0)
					{
						m_routeStages = csvOrArrayToList(csv);
					};
				};
			}
			catch (err:*)
			{
			};
		}

		/** Warm folder PNGs so `{id}_classic` resolveLibraryMC can hit charselect. */
		private function preloadExpansionFolder(packId:String, onDone:Function):void
		{
			var FolderUi:Class;
			if (!packId)
			{
				if (onDone != null)
				{
					onDone();
				};
				return;
			};
			try
			{
				FolderUi = getDefinitionByName("com.mcleodgaming.ssf2.util.ExpansionFolderUi") as Class;
				if (FolderUi && FolderUi["preloadPack"])
				{
					FolderUi["preloadPack"](packId, onDone);
					return;
				};
			}
			catch (err:*)
			{
			};
			if (onDone != null)
			{
				onDone();
			};
		}

		private function csvOrArrayToList(value:*):Array
		{
			var out:Array = [];
			var arr:Array;
			var parts:Array;
			var i:int;
			var s:String;
			if (value == null)
			{
				return (out);
			};
			if (value is Array)
			{
				arr = value as Array;
				for (i = 0; i < arr.length; i++)
				{
					s = String(arr[i]).replace(/^\s+|\s+$/g, "");
					if (s.length > 0)
					{
						out.push(s);
					};
				};
				return (out);
			};
			parts = String(value).split(",");
			for (i = 0; i < parts.length; i++)
			{
				s = String(parts[i]).replace(/^\s+|\s+$/g, "");
				if (s.length > 0)
				{
					out.push(s);
				};
			};
			return (out);
		}

		private function ensureRouteSlotArrays(minSlots:int):void
		{
			while (m_routeTeammates.length < minSlots)
			{
				m_routeTeammates.push("mario");
			};
			while (m_routeStages.length < minSlots)
			{
				m_routeStages.push("battlefield");
			};
		}

		private function fillClassicSidebar(packId:String):void
		{
			var i:int;
			var stageNode:*;
			var p1Node:*;
			var charId:String;
			var n:int = 0;
			if (!m_mapMc)
			{
				gameLog("map sidebar miss");
				return;
			};
			ensureRouteSlotArrays(1);
			try
			{
				i = 1;
				while (m_mapMc["p1_match" + i])
				{
					p1Node = m_mapMc["p1_match" + i];
					if (i == 1)
					{
						p1Node.visible = true;
						placeStockOnIcon(p1Node, packId);
					}
					else
					{
						p1Node.visible = false;
					};
					i++;
				};
			}
			catch (errP1:*)
			{
			};
			try
			{
				i = 1;
				while (m_mapMc.stages && m_mapMc.stages["stage" + i])
				{
					stageNode = m_mapMc.stages["stage" + i];
					charId = (i - 1 < m_routeTeammates.length) ? String(m_routeTeammates[i - 1]) : "mario";
					placeStockOnIcon(stageNode, charId);
					armStockClick(stageNode, i - 1);
					stageNode.visible = true;
					n++;
					i++;
					if (i > MAP_SLOT_COUNT)
					{
						break;
					};
				};
			}
			catch (errSt:*)
			{
				gameLog("map sidebar stages fail: " + errSt);
			};
			gameLog("map sidebar slots=" + n);
		}

		private function placeStockOnIcon(iconRoot:*, charId:String):void
		{
			var container:*;
			var stock:MovieClip;
			var ph:*;
			var old:DisplayObject;
			var j:int;
			var ox:Number = 0;
			var oy:Number = 0;
			if (!iconRoot || !charId)
			{
				return;
			};
			try
			{
				container = iconRoot.container != null ? iconRoot.container : iconRoot;
				stock = getLibraryMc(charId + "_stock");
				if (!stock)
				{
					stock = getLibraryMc("random_stock");
				};
				if (!stock)
				{
					return;
				};
				ph = container["placeholder"];
				if (ph)
				{
					ox = ph.x;
					oy = ph.y;
				}
				else if (container.numChildren > 0)
				{
					old = container.getChildAt(0) as DisplayObject;
					if (old)
					{
						ox = old.x;
						oy = old.y;
					};
				};
				for (j = container.numChildren - 1; j >= 0; j--)
				{
					old = container.getChildAt(j) as DisplayObject;
					if (old && old != ph)
					{
						container.removeChildAt(j);
					};
				};
				stock.x = ox;
				stock.y = oy;
				if (ph)
				{
					try
					{
						if (ph.parent)
						{
							ph.parent.removeChild(ph);
						};
					}
					catch (ePh:*)
					{
					};
				};
				applyBaseCostume(stock, charId, false);
				container.addChild(stock);
			}
			catch (err:*)
			{
			};
		}

		/**
		 * JUMP preview: every sidebar node + stage-1 foe PA use the picked character's stock / classic.
		 * Does not change live Classic match data — editor cosmetics only.
		 */
		private function paintMapAsPickedCharacter():void
		{
			var i:int;
			var stageNode:*;
			var id:String;
			var n:int = 0;
			var stageId:String = null;
			id = m_statsName;
			if (!id)
			{
				return;
			};
			if (!m_mapMc || !m_mapMc.stages)
			{
				gameLog("map stocks pick miss map");
			}
			else
			{
				i = 1;
				while (m_mapMc.stages["stage" + i] && i <= MAP_SLOT_COUNT)
				{
					stageNode = m_mapMc.stages["stage" + i];
					placeStockOnIcon(stageNode, id);
					armStockClick(stageNode, i - 1);
					n++;
					i++;
				};
			};
			if (m_routeStages.length > 0)
			{
				stageId = String(m_routeStages[0]);
			};
			m_pickSlot = 0;
			m_pickChar = id;
			/* Foe PA only — skip corner stage chip (pool panel owns that space). */
			if (m_foeSlot)
			{
				installFoePa(m_foeSlot, id);
			};
			try
			{
				if (m_matchTf)
				{
					m_matchTf.text = "STAGE 1";
				};
			}
			catch (errM:*)
			{
			};
			try
			{
				if (m_foeTag && m_foeTag["name_txt"])
				{
					m_foeTag["name_txt"].text = id;
				};
			}
			catch (errT:*)
			{
			};
			gameLog("map stocks pick id=" + id + " n=" + n + " stage1=" + String(stageId || ""));
		}

		/** Legacy name — same as paintMapAsPickedCharacter. */
		private function recolorAllMapStocksToBase():void
		{
			paintMapAsPickedCharacter();
		}

		/** One edited sidebar stock after route pick — leave other live costume stocks alone. */
		private function refreshMapStockSlot(slot:int, charId:String):void
		{
			var stageNode:*;
			if (!m_mapMc || slot < 0 || !charId)
			{
				return;
			};
			try
			{
				stageNode = m_mapMc.stages ? m_mapMc.stages["stage" + (slot + 1)] : null;
				if (!stageNode)
				{
					gameLog("map stock refresh miss slot=" + slot);
					return;
				};
				placeStockOnIcon(stageNode, charId);
				armStockClick(stageNode, slot);
				gameLog("map stock refresh slot=" + slot + " char=" + charId);
			}
			catch (err:*)
			{
				gameLog("map stock refresh fail: " + err);
			};
		}

		private function armStockClick(iconRoot:*, slotIndex:int):void
		{
			var target:Sprite;
			if (!iconRoot)
			{
				return;
			};
			target = iconRoot as Sprite;
			if (!target)
			{
				return;
			};
			try
			{
				target.mouseChildren = true;
				target.buttonMode = true;
				target.useHandCursor = true;
				target.removeEventListener(MouseEvent.CLICK, onStockClick);
				target.addEventListener(MouseEvent.CLICK, onStockClick, false, 0, true);
				target["__routeSlot"] = slotIndex;
			}
			catch (err:*)
			{
			};
		}

		private function onStockClick(e:MouseEvent):void
		{
			var slot:int = -1;
			var t:*;
			if (m_dropPanel || m_previewMode != MODE_MAP)
			{
				return;
			};
			t = e.currentTarget;
			try
			{
				slot = int(t["__routeSlot"]);
			}
			catch (err:*)
			{
				slot = -1;
			};
			if (slot < 0)
			{
				return;
			};
			e.stopPropagation();
			selectMapSlot(slot);
		}

		private function selectMapSlot(slot:int):void
		{
			var charId:String = null;
			var stageId:String = null;
			if (slot < 0)
			{
				return;
			};
			closeRouteDropdown();
			m_pickSlot = slot;
			if (slot < m_routeTeammates.length && m_routeTeammates[slot])
			{
				charId = String(m_routeTeammates[slot]);
			};
			if (!charId)
			{
				charId = charIdFromStockSlot(slot);
			};
			if (slot < m_routeStages.length && m_routeStages[slot])
			{
				stageId = String(m_routeStages[slot]);
			};
			m_pickChar = charId;
			paintSlotPreview(slot, charId, stageId);
			gameLog("map slot=" + slot + " char=" + String(charId || "?") + " stage=" + String(stageId || "?"));
			if (m_hint)
			{
				m_hint.text = "Slot " + (slot + 1) + " — Change Character / Stage · Esc closes list";
			};
			refreshHud();
		}

		/** Read opponent id from the live sidebar stock linkage when route has no row. */
		private function charIdFromStockSlot(slot:int):String
		{
			var stageNode:*;
			var container:*;
			var child:DisplayObject;
			var j:int;
			var qn:String;
			if (!m_mapMc || !m_mapMc.stages || slot < 0)
			{
				return (null);
			};
			try
			{
				stageNode = m_mapMc.stages["stage" + (slot + 1)];
				if (!stageNode)
				{
					return (null);
				};
				container = stageNode.container != null ? stageNode.container : stageNode;
				j = 0;
				while (j < container.numChildren)
				{
					child = container.getChildAt(j) as DisplayObject;
					j++;
					if (!child)
					{
						continue;
					};
					qn = getQualifiedClassName(child);
					if (qn && qn.indexOf("::") >= 0)
					{
						qn = qn.split("::")[1];
					};
					if (qn && qn.indexOf("_stock") > 0)
					{
						return (qn.substring(0, qn.indexOf("_stock")));
					};
				};
			}
			catch (err:*)
			{
			};
			return (null);
		}

		private function paintSlotPreview(slot:int, charId:String, stageId:String):void
		{
			var foe:DisplayObjectContainer = m_foeSlot;
			if (charId && foe)
			{
				installFoePa(foe, charId);
			};
			try
			{
				if (m_matchTf)
				{
					m_matchTf.text = "STAGE " + (slot + 1);
				};
			}
			catch (errM:*)
			{
			};
			showStagePreview(stageId);
		}

		private function showStagePreview(stageId:String):void
		{
			var mc:MovieClip;
			var holder:Sprite;
			var via:String = "miss";
			if (stageId != m_spStageId)
			{
				m_spIconScale = 0;
			};
			m_spStageId = stageId;
			if (m_stagePreview && m_stagePreview.parent)
			{
				m_stagePreview.parent.removeChild(m_stagePreview);
			};
			m_stagePreview = null;
			m_spIcon = null;
			m_spLabel = null;
			m_spHandle = null;
			m_spContentMask = null;
			if (!m_overlay)
			{
				return;
			};
			holder = new Sprite();
			holder.x = m_spX;
			holder.y = m_spY;
			holder.mouseEnabled = false;
			holder.mouseChildren = false;
			m_spLabel = new TextField();
			m_spLabel.defaultTextFormat = new TextFormat("Arial", 11, 0xffffff, true);
			m_spLabel.height = 18;
			m_spLabel.x = 6;
			m_spLabel.y = 2;
			m_spLabel.mouseEnabled = false;
			m_spLabel.text = stageId ? ("Stage: " + stageId) : "Stage: (none)";
			holder.addChild(m_spLabel);
			if (stageId)
			{
				mc = getLibraryMc(stageId + "_stage_select");
				if (!mc)
				{
					mc = getLibraryMc(stageId);
				};
				if (mc)
				{
					try
					{
						mc.gotoAndStop(1);
					}
					catch (eGs:*)
					{
					};
					mc.mouseEnabled = false;
					mc.mouseChildren = false;
					m_spIcon = mc;
					holder.addChild(mc);
					via = "icon";
				}
				else
				{
					via = "text";
				};
			}
			else
			{
				via = "empty";
			};
			m_spContentMask = new Sprite();
			m_spContentMask.mouseEnabled = false;
			holder.addChild(m_spContentMask);
			m_overlay.addChild(holder);
			m_stagePreview = holder;
			layoutStagePreview();
			gameLog("map stage preview id=" + String(stageId || "") + " via=" + via
				+ " x=" + int(m_spX) + " y=" + int(m_spY) + " w=" + int(m_spW) + " h=" + int(m_spH)
				+ " iconScale=" + m_spIconScale.toFixed(3));
		}

		/** Opaque pixel bounds — stage_select MCs often have huge empty getBounds. */
		private function opaqueIconBounds(mc:DisplayObject):Rectangle
		{
			var raw:Rectangle;
			var bd:BitmapData;
			var mat:Matrix;
			var trimmed:Rectangle;
			var out:Rectangle;
			var w:int;
			var h:int;
			raw = mc.getBounds(mc);
			if (!raw || raw.width < 1 || raw.height < 1)
			{
				return (raw);
			};
			w = Math.ceil(raw.width);
			h = Math.ceil(raw.height);
			if (w > 512)
			{
				w = 512;
			};
			if (h > 512)
			{
				h = 512;
			};
			try
			{
				bd = new BitmapData(w, h, true, 0x00000000);
				mat = new Matrix();
				mat.translate(-raw.x, -raw.y);
				if (raw.width > w || raw.height > h)
				{
					mat.scale(w / raw.width, h / raw.height);
				};
				bd.draw(mc, mat, null, null, null, true);
				trimmed = bd.getColorBoundsRect(0xFF000000, 0x00000000, false);
				bd.dispose();
				if (!trimmed || trimmed.width < 2 || trimmed.height < 2)
				{
					return (raw);
				};
				out = new Rectangle(raw.x + trimmed.x * (raw.width / w), raw.y + trimmed.y * (raw.height / h),
					trimmed.width * (raw.width / w), trimmed.height * (raw.height / h));
				return (out);
			}
			catch (err:*)
			{
			};
			return (raw);
		}

		private function layoutStagePreview():void
		{
			var pad:Number = 4;
			var labelH:Number = 18;
			var contentW:Number;
			var contentH:Number;
			var b:Rectangle;
			var sx:Number;
			var sy:Number;
			var s:Number;
			if (!m_stagePreview)
			{
				return;
			};
			m_stagePreview.x = m_spX;
			m_stagePreview.y = m_spY;
			m_stagePreview.graphics.clear();
			m_stagePreview.graphics.beginFill(0x000000, 0.82);
			m_stagePreview.graphics.lineStyle(1, 0xffffff, 0.9);
			m_stagePreview.graphics.drawRect(0, 0, m_spW, m_spH);
			m_stagePreview.graphics.endFill();
			if (m_spLabel)
			{
				m_spLabel.width = Math.max(40, m_spW - 12);
				m_spLabel.text = m_spStageId ? ("Stage: " + m_spStageId) : "Stage: (none)";
			};
			contentW = m_spW - pad * 2;
			contentH = m_spH - labelH - pad;
			if (contentH < 20)
			{
				contentH = 20;
			};
			if (m_spContentMask)
			{
				m_spContentMask.graphics.clear();
				m_spContentMask.graphics.beginFill(0xff0000, 1);
				m_spContentMask.graphics.drawRect(pad, labelH, contentW, contentH);
				m_spContentMask.graphics.endFill();
			};
			if (m_spIcon)
			{
				try
				{
					if (m_spIcon is InteractiveObject)
					{
						(m_spIcon as InteractiveObject).mouseEnabled = false;
					};
					if (m_spIcon is DisplayObjectContainer)
					{
						(m_spIcon as DisplayObjectContainer).mouseChildren = false;
					};
					m_spIcon.x = 0;
					m_spIcon.y = 0;
					m_spIcon.scaleX = 1;
					m_spIcon.scaleY = 1;
					b = opaqueIconBounds(m_spIcon);
					if (b.width > 1 && b.height > 1)
					{
						sx = contentW / b.width;
						sy = contentH / b.height;
						s = Math.max(sx, sy);
					}
					else
					{
						s = 2;
					};
					if (s < 0.2)
					{
						s = 0.2;
					};
					if (s > 12)
					{
						s = 12;
					};
					m_spIcon.scaleX = s;
					m_spIcon.scaleY = s;
					m_spIconScale = s;
					m_spIcon.x = pad + contentW * 0.5 - (b.x + b.width * 0.5) * s;
					m_spIcon.y = labelH + contentH * 0.5 - (b.y + b.height * 0.5) * s;
					if (m_spContentMask)
					{
						m_spIcon.mask = m_spContentMask;
					};
				}
				catch (errLay:*)
				{
				};
			};
		}

		private function detectUniverseTemplate():String
		{
			var data:* = classicModeDataClass();
			var stagesList:Object;
			var mine:String;
			var k:String;
			var csv:String;
			if (!data || m_routeStages.length <= 0)
			{
				return ("custom");
			};
			try
			{
				stagesList = data.stagesList as Object;
				mine = m_routeStages.join(",");
				if (stagesList)
				{
					for (k in stagesList)
					{
						csv = stagesList[k] != null ? String(stagesList[k]) : "";
						if (csv.length > 0 && csv == mine)
						{
							return (String(k));
						};
					};
				};
			}
			catch (err:*)
			{
			};
			return ("custom");
		}

		private function listUniverseKeys():Array
		{
			var data:* = classicModeDataClass();
			var stagesList:Object;
			var out:Array = [];
			var seen:Object = {};
			var k:String;
			var FolderUi:Class;
			var isXp:Function = null;
			var reg:Object;
			var readReg:Function;
			try
			{
				FolderUi = expansionPacksClass();
				if (FolderUi && FolderUi["isExpansionStatsName"])
				{
					isXp = FolderUi["isExpansionStatsName"] as Function;
				};
				readReg = FolderUi ? FolderUi["readClassicUniverseRegistry"] as Function : null;
			}
			catch (errXp:*)
			{
			};
			try
			{
				stagesList = data ? data.stagesList as Object : null;
				if (stagesList)
				{
					for (k in stagesList)
					{
						if (!k || k == "xp" || !stagesList[k] || String(stagesList[k]).length <= 0)
						{
							continue;
						};
						if (isXp != null && isXp(k))
						{
							continue;
						};
						out.push(String(k));
						seen[k] = true;
					};
				};
				if (readReg != null)
				{
					reg = readReg();
					for (k in reg)
					{
						if (!k || seen[k])
						{
							continue;
						};
						out.push(String(k));
						seen[k] = true;
					};
				};
			}
			catch (err:*)
			{
			};
			out.sort();
			return (out);
		}

		private function addPoolPanel():void
		{
			var root:*;
			var tf:TextField;
			if (!m_overlay || m_previewMode != MODE_MAP)
			{
				return;
			};
			root = m_overlay.parent;
			if (root)
			{
				root.addChild(m_overlay);
			};
			raiseOverlayChrome();
			if (m_poolPanel && m_poolPanel.parent)
			{
				m_poolPanel.parent.removeChild(m_poolPanel);
			};
			if (m_stagePreview && m_stagePreview.parent)
			{
				m_stagePreview.parent.removeChild(m_stagePreview);
			};
			m_stagePreview = null;
			refreshNamedSlugCache();
			if (!isStockUniverse(m_routeSeries || m_universeTemplate))
			{
				m_universeTemplate = m_routeSeries || m_universeTemplate || m_statsName;
				m_routeSeries = m_universeTemplate;
				m_stagesEditable = true;
				rememberNamedSlug(m_universeTemplate);
			}
			else if (!m_universeTemplate)
			{
				m_universeTemplate = detectUniverseTemplate();
				if (m_universeTemplate == "custom" || m_universeTemplate == m_statsName)
				{
					m_universeTemplate = "misc";
				};
				m_routeSeries = m_universeTemplate;
				m_stagesEditable = false;
			}
			else
			{
				m_stagesEditable = !isStockUniverse(m_universeTemplate);
			};
			m_poolPanel = new Sprite();
			m_poolPanel.x = 8;
			m_poolPanel.y = 248;
			m_poolPanel.graphics.beginFill(0x0a1220, 0.92);
			m_poolPanel.graphics.lineStyle(1, 0xffffff, 0.75);
			m_poolPanel.graphics.drawRect(0, 0, 624, 118);
			m_poolPanel.graphics.endFill();
			tf = new TextField();
			tf.defaultTextFormat = new TextFormat("Arial", 11, 0xaaccff, true);
			tf.text = "Universe";
			tf.width = 70;
			tf.height = 18;
			tf.x = 6;
			tf.y = 6;
			tf.mouseEnabled = false;
			m_poolPanel.addChild(tf);
			m_btnUniverse = makeWideButton("Universe: " + universeDisplayName(m_universeTemplate, true), 0x2a4a6a, 78, 4, 220);
			m_btnUniverse.addEventListener(MouseEvent.CLICK, onUniverseClick, false, 0, false);
			m_poolPanel.addChild(m_btnUniverse);
			m_btnRemoveUniverse = makeWideButton("Remove", 0x6a2a2a, 306, 4, 72);
			m_btnRemoveUniverse.addEventListener(MouseEvent.CLICK, onRemoveUniverseClick, false, 0, false);
			m_btnRemoveUniverse.visible = isCustomUniverse();
			m_poolPanel.addChild(m_btnRemoveUniverse);
			tf = new TextField();
			tf.defaultTextFormat = new TextFormat("Arial", 11, 0xaaccff, true);
			tf.text = "Partners";
			tf.width = 70;
			tf.height = 18;
			tf.x = 6;
			tf.y = 38;
			tf.mouseEnabled = false;
			m_poolPanel.addChild(tf);
			m_partnerRow = new Sprite();
			m_partnerRow.x = 78;
			m_partnerRow.y = 34;
			m_poolPanel.addChild(m_partnerRow);
			tf = new TextField();
			tf.defaultTextFormat = new TextFormat("Arial", 11, 0xaaccff, true);
			tf.text = "Stages";
			tf.width = 70;
			tf.height = 18;
			tf.x = 6;
			tf.y = 78;
			tf.mouseEnabled = false;
			m_poolPanel.addChild(tf);
			m_stageRow = new Sprite();
			m_stageRow.x = 78;
			m_stageRow.y = 74;
			m_poolPanel.addChild(m_stageRow);
			m_overlay.addChild(m_poolPanel);
			refreshPoolRows();
			if (m_hud)
			{
				m_overlay.setChildIndex(m_hud, m_overlay.numChildren - 1);
			};
			if (m_hint)
			{
				m_overlay.setChildIndex(m_hint, m_overlay.numChildren - 1);
			};
			raiseOverlayChrome();
			gameLog("map pool ui=1 universe=" + m_universeTemplate
				+ " partners=" + m_routeTeammates.length + " stages=" + m_routeStages.length
				+ " edit=" + (isCustomUniverse() ? 1 : 0));
		}

		private function refreshPoolRows():void
		{
			var i:int;
			var chip:Sprite;
			var addBtn:Sprite;
			var id:String;
			if (!m_partnerRow || !m_stageRow)
			{
				return;
			};
			while (m_partnerRow.numChildren > 0)
			{
				m_partnerRow.removeChildAt(0);
			};
			while (m_stageRow.numChildren > 0)
			{
				m_stageRow.removeChildAt(0);
			};
			i = 0;
			while (i < m_routeTeammates.length)
			{
				id = String(m_routeTeammates[i]);
				chip = makePartnerChip(id, i);
				chip.x = i * (POOL_CHIP + 4);
				m_partnerRow.addChild(chip);
				i++;
			};
			addBtn = makePlusChip(POOL_CHIP, POOL_CHIP);
			addBtn.x = i * (POOL_CHIP + 4);
			addBtn.addEventListener(MouseEvent.CLICK, onAddPartnerClick, false, 0, true);
			m_partnerRow.addChild(addBtn);
			i = 0;
			while (i < m_routeStages.length)
			{
				id = String(m_routeStages[i]);
				chip = makeStageChip(id, i);
				chip.x = i * (POOL_STAGE_W + 4);
				m_stageRow.addChild(chip);
				i++;
			};
			/* Custom universe: editable stage pool. Vanilla: change Universe to swap. */
			if (isCustomUniverse())
			{
				addBtn = makePlusChip(POOL_STAGE_W, POOL_STAGE_H);
				addBtn.x = i * (POOL_STAGE_W + 4);
				addBtn.addEventListener(MouseEvent.CLICK, onAddStageClick, false, 0, true);
				m_stageRow.addChild(addBtn);
			};
			if (m_btnUniverse)
			{
				try
				{
					(m_btnUniverse.getChildAt(0) as TextField).text =
						"Universe: " + universeDisplayName(m_universeTemplate || m_routeSeries, true);
				}
				catch (errLab:*)
				{
				};
			};
			if (m_btnRemoveUniverse)
			{
				m_btnRemoveUniverse.visible = isCustomUniverse();
			};
		}

		private function onRemoveUniverseClick(e:MouseEvent):void
		{
			if (e)
			{
				e.stopPropagation();
			};
			removeNamedUniverse(m_universeTemplate || m_routeSeries);
		}

		private function makePlusChip(w:Number, h:Number):Sprite
		{
			var s:Sprite = new Sprite();
			var tf:TextField;
			s.graphics.beginFill(0x2a3a4a, 0.95);
			s.graphics.lineStyle(1, 0xffffff, 0.8);
			s.graphics.drawRect(0, 0, w, h);
			s.graphics.endFill();
			s.buttonMode = true;
			s.mouseChildren = false;
			tf = new TextField();
			tf.defaultTextFormat = new TextFormat("Arial", 16, 0xffffff, true, null, null, null, null, TextFormatAlign.CENTER);
			tf.text = "+";
			tf.width = w;
			tf.height = h;
			tf.y = (h - 22) * 0.5;
			tf.mouseEnabled = false;
			s.addChild(tf);
			return (s);
		}

		private function makePartnerChip(charId:String, index:int):Sprite
		{
			var s:Sprite = new Sprite();
			var stock:DisplayObject;
			var b:Rectangle;
			var sc:Number;
			s.graphics.beginFill(0x152030, 1);
			s.graphics.lineStyle(1, 0xffffff, 0.7);
			s.graphics.drawRect(0, 0, POOL_CHIP, POOL_CHIP);
			s.graphics.endFill();
			s.buttonMode = true;
			s.name = "p:" + index;
			s.addEventListener(MouseEvent.CLICK, onPartnerChipClick, false, 0, true);
			stock = getLibraryMc(charId + "_stock");
			if (stock)
			{
				try
				{
					applyBaseCostume(stock, charId, false);
				}
				catch (errC:*)
				{
				};
				if (stock is InteractiveObject)
				{
					(stock as InteractiveObject).mouseEnabled = false;
				};
				b = stock.getBounds(stock);
				if (b && b.width > 0 && b.height > 0)
				{
					sc = Math.min((POOL_CHIP - 4) / b.width, (POOL_CHIP - 4) / b.height);
					stock.scaleX = sc;
					stock.scaleY = sc;
					stock.x = POOL_CHIP * 0.5 - (b.x + b.width * 0.5) * sc;
					stock.y = POOL_CHIP * 0.5 - (b.y + b.height * 0.5) * sc;
				};
				s.addChild(stock);
			};
			return (s);
		}

		private function makeStageChip(stageId:String, index:int):Sprite
		{
			var s:Sprite = new Sprite();
			var mc:MovieClip;
			var b:Rectangle;
			var sc:Number;
			var tf:TextField;
			s.graphics.beginFill(0x152030, 1);
			s.graphics.lineStyle(1, 0xffffff, 0.7);
			s.graphics.drawRect(0, 0, POOL_STAGE_W, POOL_STAGE_H);
			s.graphics.endFill();
			s.buttonMode = true;
			s.name = "s:" + index;
			s.addEventListener(MouseEvent.CLICK, onStageChipClick, false, 0, true);
			mc = getLibraryMc(stageId + "_stage_select");
			if (!mc)
			{
				mc = getLibraryMc(stageId);
			};
			if (mc)
			{
				try
				{
					mc.gotoAndStop(1);
				}
				catch (errG:*)
				{
				};
				mc.mouseEnabled = false;
				mc.mouseChildren = false;
				b = opaqueIconBounds(mc);
				if (!b || b.width < 1)
				{
					b = mc.getBounds(mc);
				};
				if (b && b.width > 0 && b.height > 0)
				{
					sc = Math.min((POOL_STAGE_W - 2) / b.width, (POOL_STAGE_H - 2) / b.height);
					mc.scaleX = sc;
					mc.scaleY = sc;
					mc.x = POOL_STAGE_W * 0.5 - (b.x + b.width * 0.5) * sc;
					mc.y = POOL_STAGE_H * 0.5 - (b.y + b.height * 0.5) * sc;
				};
				s.addChild(mc);
			}
			else
			{
				tf = new TextField();
				tf.defaultTextFormat = new TextFormat("Arial", 8, 0xffffff, true);
				tf.text = stageId;
				tf.width = POOL_STAGE_W;
				tf.height = POOL_STAGE_H;
				tf.mouseEnabled = false;
				s.addChild(tf);
			};
			return (s);
		}

		private function makeWideButton(label:String, color:uint, x:Number, y:Number, w:Number = 110):Sprite
		{
			var s:Sprite = new Sprite();
			var tf:TextField;
			s.graphics.beginFill(color, 0.95);
			s.graphics.lineStyle(1, 0xffffff, 0.9);
			s.graphics.drawRect(0, 0, w, 28);
			s.graphics.endFill();
			s.x = x;
			s.y = y;
			s.buttonMode = true;
			s.mouseChildren = false;
			tf = new TextField();
			tf.defaultTextFormat = new TextFormat("Arial", 12, 0xffffff, true, null, null, null, null, TextFormatAlign.CENTER);
			tf.text = label;
			tf.width = w;
			tf.height = 24;
			tf.y = 4;
			tf.mouseEnabled = false;
			s.addChild(tf);
			return (s);
		}

		private function onUniverseClick(e:MouseEvent):void
		{
			e.stopPropagation();
			showPoolDropdown("universe");
		}

		private function onAddPartnerClick(e:MouseEvent):void
		{
			e.stopPropagation();
			showPoolDropdown("char");
		}

		private function onAddStageClick(e:MouseEvent):void
		{
			e.stopPropagation();
			showPoolDropdown("stage");
		}

		private function onPartnerChipClick(e:MouseEvent):void
		{
			var name:String;
			var idx:int;
			e.stopPropagation();
			name = e.currentTarget && e.currentTarget.name ? String(e.currentTarget.name) : "";
			if (name.indexOf("p:") != 0)
			{
				return;
			};
			idx = int(name.substr(2));
			if (idx < 0 || idx >= m_routeTeammates.length)
			{
				return;
			};
			m_routeTeammates.splice(idx, 1);
			persistPools("partner-remove");
		}

		private function onStageChipClick(e:MouseEvent):void
		{
			var name:String;
			var idx:int;
			e.stopPropagation();
			name = e.currentTarget && e.currentTarget.name ? String(e.currentTarget.name) : "";
			if (name.indexOf("s:") != 0)
			{
				return;
			};
			idx = int(name.substr(2));
			if (idx < 0 || idx >= m_routeStages.length)
			{
				return;
			};
			if (!isCustomUniverse())
			{
				notifyHost("Pick Universe → + New… to edit stages");
				return;
			};
			m_routeStages.splice(idx, 1);
			persistPools("stage-remove");
		}

		private function persistPools(via:String):void
		{
			var label:String;
			if (!m_statsName)
			{
				return;
			};
			if (m_stagesEditable || isNamedClassicUniverse(m_universeTemplate) || isNamedClassicUniverse(m_routeSeries)
				|| (m_statsName && (m_routeSeries == m_statsName || m_universeTemplate == m_statsName)))
			{
				m_routeSeries = m_universeTemplate || m_routeSeries || m_statsName;
				m_universeTemplate = m_routeSeries;
				m_stagesEditable = true;
				upsertNamedUniverse(m_routeSeries, universeDisplayName(m_routeSeries), m_routeStages.join(","));
			}
			else
			{
				m_routeSeries = m_universeTemplate && m_universeTemplate != "custom"
					? m_universeTemplate
					: (m_routeSeries && m_routeSeries != m_statsName ? m_routeSeries : "misc");
				m_universeTemplate = m_routeSeries;
				m_stagesEditable = false;
			};
			writeClassicModeLocal(m_statsName);
			applyLiveClassicMode(m_statsName);
			refreshPoolRows();
			label = universeDisplayName(m_universeTemplate);
			gameLog("pool save via=" + via + " partners=" + m_routeTeammates.length
				+ " stages=" + m_routeStages.length + " universe=" + m_universeTemplate);
			notifyHost("Pools saved (" + label + ")");
			refreshHud();
		}

		private function showPoolDropdown(kind:String):void
		{
			var ids:Array;
			var panel:Sprite;
			var list:Sprite;
			var i:int;
			var row:Sprite;
			var tf:TextField;
			var id:String;
			var maskSp:Sprite;
			var scrollY:Object;
			var title:String;
			var back:Sprite;
			var rowH:int;
			var panelW:int;
			var listH:int;
			var label:String;
			var icon:DisplayObject;
			if (!m_overlay)
			{
				return;
			};
			closeRouteDropdown();
			if (kind == "universe")
			{
				ids = listUniverseKeys();
				ids.unshift(UNIVERSE_NEW);
				title = "Universe  (* = custom)";
				m_pickState = PICK_UNIVERSE;
				rowH = 24;
			}
			else if (kind == "stage")
			{
				if (!isCustomUniverse())
				{
					notifyHost("Pick Universe → + New… to edit stages");
					return;
				};
				ids = listStageIds();
				title = "Add stage";
				m_pickState = PICK_STAGE;
				rowH = 40;
			}
			else
			{
				ids = listCharacterIds();
				title = "Add partner";
				m_pickState = PICK_CHAR;
				rowH = 32;
			};
			if (!ids || ids.length <= 0)
			{
				gameLog("map dropdown empty kind=" + kind);
				notifyHost("No " + kind + " ids found");
				return;
			};
			m_dropKind = kind;
			scrollY = {"v": 0};
			panelW = (kind == "stage" || kind == "char") ? 340 : 300;
			listH = 200;
			panel = new Sprite();
			panel.x = 160;
			panel.y = 70;
			panel.graphics.beginFill(0x101820, 0.97);
			panel.graphics.lineStyle(1, 0xffffff, 0.9);
			panel.graphics.drawRect(0, 0, panelW, listH + 56);
			panel.graphics.endFill();
			back = makeWideButton("← Back", 0x4a2a2a, 6, 4, 88);
			back.addEventListener(MouseEvent.CLICK, onDropdownBackClick, false, 0, false);
			panel.addChild(back);
			tf = new TextField();
			tf.defaultTextFormat = new TextFormat("Arial", 13, 0xffffff, true);
			tf.text = title;
			tf.width = panelW - 110;
			tf.height = 22;
			tf.x = 100;
			tf.y = 8;
			tf.mouseEnabled = false;
			panel.addChild(tf);
			list = new Sprite();
			list.x = 4;
			list.y = 40;
			i = 0;
			while (i < ids.length)
			{
				id = String(ids[i]);
				row = new Sprite();
				row.graphics.beginFill(i % 2 == 0 ? 0x1a2838 : 0x152030, 1);
				row.graphics.drawRect(0, 0, panelW - 8, rowH);
				row.graphics.endFill();
				row.y = i * rowH;
				row.buttonMode = true;
				row.name = id;
				icon = null;
				if (kind == "char")
				{
					icon = makeDropdownStockIcon(id);
				}
				else if (kind == "stage")
				{
					icon = makeDropdownStageIcon(id);
				};
				if (icon)
				{
					icon.x = 4;
					icon.y = 2;
					row.addChild(icon);
				};
				if (kind == "universe" && id == UNIVERSE_NEW)
				{
					label = "+ New…";
				}
				else if (kind == "universe")
				{
					label = universeDisplayName(id, true);
				}
				else if (kind == "char")
				{
					label = characterDisplayName(id);
				}
				else
				{
					label = stageDisplayName(id);
				};
				tf = new TextField();
				tf.defaultTextFormat = new TextFormat("Arial", 12, 0xffffff);
				tf.text = label;
				tf.height = rowH - 4;
				if (kind == "stage")
				{
					tf.x = 62;
					tf.width = panelW - 72;
				}
				else if (kind == "char")
				{
					tf.x = 40;
					tf.width = panelW - 50;
				}
				else
				{
					tf.x = 6;
					tf.width = panelW - 16;
				};
				tf.y = (rowH - 18) * 0.5;
				tf.mouseEnabled = false;
				row.addChild(tf);
				row.addEventListener(MouseEvent.CLICK, onDropdownRowClick, false, 0, false);
				list.addChild(row);
				i++;
			};
			maskSp = new Sprite();
			maskSp.graphics.beginFill(0xff0000, 1);
			maskSp.graphics.drawRect(0, 0, panelW - 8, listH);
			maskSp.graphics.endFill();
			maskSp.x = 4;
			maskSp.y = 40;
			panel.addChild(list);
			panel.addChild(maskSp);
			list.mask = maskSp;
			panel.addEventListener(MouseEvent.MOUSE_WHEEL, function(ev:MouseEvent):void
			{
				var maxScroll:Number = Math.max(0, ids.length * rowH - listH);
				scrollY.v -= ev.delta * 24;
				if (scrollY.v < 0)
				{
					scrollY.v = 0;
				};
				if (scrollY.v > maxScroll)
				{
					scrollY.v = maxScroll;
				};
				list.y = 40 - Number(scrollY.v);
				ev.stopImmediatePropagation();
				ev.stopPropagation();
			}, false, 0, false);
			m_overlay.addChild(panel);
			m_dropPanel = panel;
			raiseOverlayChrome();
			gameLog("map dropdown kind=" + kind + " n=" + ids.length);
			refreshHud();
		}

		private function onDropdownBackClick(e:MouseEvent):void
		{
			if (e)
			{
				e.stopPropagation();
			};
			closeRouteDropdown();
			notifyHost("Closed");
		}

		private function characterDisplayName(id:String):String
		{
			var ResourceManager:*;
			var mappings:Object;
			var meta:Object;
			var row:Object;
			var SSF2API:*;
			var stats:*;
			var info:Object;
			try
			{
				ResourceManager = getDefinitionByName("com.mcleodgaming.ssf2.util.ResourceManager");
				mappings = ResourceManager.getResourceByID("mappings");
				meta = mappings && mappings.getProp ? mappings.getProp("metadata") : null;
				if (meta && meta.character && meta.character[id])
				{
					row = meta.character[id];
					if (row && row.name)
					{
						return (String(row.name));
					};
				};
			}
			catch (errMap:*)
			{
			};
			try
			{
				SSF2API = getDefinitionByName("com.mcleodgaming.ssf2.api.SSF2API");
				if (SSF2API && SSF2API.getCharacterStats)
				{
					stats = SSF2API.getCharacterStats(id);
					if (stats && stats.displayName)
					{
						return (String(stats.displayName));
					};
				};
			}
			catch (err:*)
			{
			};
			info = readInfoLocal(id);
			if (info && info.name)
			{
				return (String(info.name));
			};
			return (id);
		}

		private function stageDisplayName(id:String):String
		{
			var ResourceManager:*;
			var mappings:Object;
			var meta:Object;
			var row:Object;
			try
			{
				ResourceManager = getDefinitionByName("com.mcleodgaming.ssf2.util.ResourceManager");
				mappings = ResourceManager.getResourceByID("mappings");
				meta = mappings && mappings.getProp ? mappings.getProp("metadata") : null;
				if (meta && meta.stage && meta.stage[id])
				{
					row = meta.stage[id];
					if (row && row.name)
					{
						return (String(row.name));
					};
				};
			}
			catch (err:*)
			{
			};
			return (id);
		}

		private function makeDropdownStockIcon(charId:String):DisplayObject
		{
			var stock:DisplayObject;
			var wrap:Sprite;
			var b:Rectangle;
			var sc:Number;
			wrap = new Sprite();
			wrap.mouseEnabled = false;
			wrap.mouseChildren = false;
			stock = getLibraryMc(charId + "_stock");
			if (!stock)
			{
				stock = getLibraryMc("random_stock");
			};
			if (!stock)
			{
				return (null);
			};
			try
			{
				if (stock is InteractiveObject)
				{
					(stock as InteractiveObject).mouseEnabled = false;
				};
			}
			catch (errM:*)
			{
			};
			applyBaseCostume(stock, charId, false);
			b = stock.getBounds(stock);
			if (b && b.width > 0 && b.height > 0)
			{
				sc = Math.min(28 / b.width, 28 / b.height);
				stock.scaleX = sc;
				stock.scaleY = sc;
				stock.x = 14 - (b.x + b.width * 0.5) * sc;
				stock.y = 14 - (b.y + b.height * 0.5) * sc;
			};
			wrap.addChild(stock);
			return (wrap);
		}

		private function makeDropdownStageIcon(stageId:String):DisplayObject
		{
			var mc:MovieClip;
			var wrap:Sprite;
			var b:Rectangle;
			var sc:Number;
			wrap = new Sprite();
			wrap.mouseEnabled = false;
			wrap.mouseChildren = false;
			mc = getLibraryMc(stageId + "_stage_select");
			if (!mc)
			{
				mc = getLibraryMc(stageId);
			};
			if (!mc)
			{
				return (null);
			};
			try
			{
				mc.gotoAndStop(1);
			}
			catch (errG:*)
			{
			};
			mc.mouseEnabled = false;
			mc.mouseChildren = false;
			b = opaqueIconBounds(mc);
			if (!b || b.width < 1)
			{
				b = mc.getBounds(mc);
			};
			if (b && b.width > 0 && b.height > 0)
			{
				sc = Math.min(52 / b.width, 34 / b.height);
				mc.scaleX = sc;
				mc.scaleY = sc;
				mc.x = 26 - (b.x + b.width * 0.5) * sc;
				mc.y = 18 - (b.y + b.height * 0.5) * sc;
			};
			wrap.addChild(mc);
			return (wrap);
		}

		private function onDropdownRowClick(e:MouseEvent):void
		{
			var row:*;
			var id:String;
			var kind:String;
			row = e.currentTarget;
			id = row && row.name ? String(row.name) : null;
			kind = m_dropKind;
			if (!id || !kind)
			{
				return;
			};
			e.stopPropagation();
			applyPoolPick(kind, id);
		}

		private function applyPoolPick(kind:String, id:String):void
		{
			var data:*;
			var stagesList:Object;
			var csv:String;
			if (!id || !m_statsName)
			{
				return;
			};
			if (kind == "universe")
			{
				if (id == UNIVERSE_NEW)
				{
					closeRouteDropdown();
					showNamePrompt();
					return;
				};
				data = classicModeDataClass();
				try
				{
					stagesList = data ? data.stagesList as Object : null;
					csv = stagesList && stagesList[id] != null ? String(stagesList[id]) : "";
				}
				catch (errU:*)
				{
					csv = "";
				};
				if (csv.length > 0 || isNamedClassicUniverse(id))
				{
					if (csv.length > 0)
					{
						m_routeStages = csvOrArrayToList(csv);
					};
					m_universeTemplate = id;
					m_routeSeries = id;
					m_stagesEditable = !isStockUniverse(id);
					if (m_stagesEditable)
					{
						rememberNamedSlug(id);
					};
					gameLog("map pick universe=" + id + " stages=" + m_routeStages.length
						+ (m_stagesEditable ? " named=1" : "")
						+ " edit=" + (m_stagesEditable ? 1 : 0));
				}
				else
				{
					notifyHost("No stages for " + id);
					closeRouteDropdown();
					return;
				};
				closeRouteDropdown();
				persistPools("universe");
				return;
			};
			if (kind == "stage")
			{
				if (!isCustomUniverse())
				{
					closeRouteDropdown();
					notifyHost("Pick Universe → + New… to edit stages");
					return;
				};
				if (m_routeStages.indexOf(id) < 0)
				{
					m_routeStages.push(id);
				};
				gameLog("map pick stage-add=" + id);
				closeRouteDropdown();
				persistPools("stage-add");
				return;
			};
			if (m_routeTeammates.indexOf(id) < 0)
			{
				m_routeTeammates.push(id);
			};
			gameLog("map pick partner-add=" + id);
			closeRouteDropdown();
			persistPools("partner-add");
		}

		private function closeRouteDropdown():void
		{
			if (m_dropPanel && m_dropPanel.parent)
			{
				m_dropPanel.parent.removeChild(m_dropPanel);
			};
			m_dropPanel = null;
			m_dropKind = null;
			m_pickState = PICK_NONE;
		}

		private function showNamePrompt():void
		{
			var panel:Sprite;
			var tf:TextField;
			var ok:Sprite;
			var cancel:Sprite;
			if (!m_overlay)
			{
				return;
			};
			closeNamePrompt();
			panel = new Sprite();
			panel.x = 200;
			panel.y = 140;
			panel.graphics.beginFill(0x101820, 0.97);
			panel.graphics.lineStyle(1, 0xffffff, 0.9);
			panel.graphics.drawRect(0, 0, 320, 110);
			panel.graphics.endFill();
			tf = new TextField();
			tf.defaultTextFormat = new TextFormat("Arial", 13, 0xffffff, true);
			tf.text = "Name this universe";
			tf.width = 300;
			tf.height = 22;
			tf.x = 10;
			tf.y = 8;
			tf.mouseEnabled = false;
			panel.addChild(tf);
			m_nameInput = new TextField();
			m_nameInput.type = TextFieldType.INPUT;
			m_nameInput.border = true;
			m_nameInput.borderColor = 0xffffff;
			m_nameInput.background = true;
			m_nameInput.backgroundColor = 0x1a2838;
			m_nameInput.textColor = 0xffffff;
			m_nameInput.defaultTextFormat = new TextFormat("Arial", 14, 0xffffff);
			m_nameInput.text = "";
			m_nameInput.width = 300;
			m_nameInput.height = 24;
			m_nameInput.x = 10;
			m_nameInput.y = 36;
			panel.addChild(m_nameInput);
			ok = makeWideButton("Create", 0x2a6a4a, 10, 70, 100);
			ok.addEventListener(MouseEvent.CLICK, function(ev:MouseEvent):void
			{
				ev.stopPropagation();
				confirmNamePrompt();
			}, false, 0, true);
			panel.addChild(ok);
			cancel = makeWideButton("Cancel", 0x4a2a2a, 120, 70, 100);
			cancel.addEventListener(MouseEvent.CLICK, function(ev:MouseEvent):void
			{
				ev.stopPropagation();
				closeNamePrompt();
			}, false, 0, true);
			panel.addChild(cancel);
			m_overlay.addChild(panel);
			m_namePrompt = panel;
			try
			{
				m_overlay.stage.focus = m_nameInput;
			}
			catch (errF:*)
			{
			};
			gameLog("map universe name-prompt=1");
		}

		private function closeNamePrompt():void
		{
			if (m_namePrompt && m_namePrompt.parent)
			{
				m_namePrompt.parent.removeChild(m_namePrompt);
			};
			m_namePrompt = null;
			m_nameInput = null;
		}

		private function confirmNamePrompt():void
		{
			var name:String;
			var slug:String;
			var data:*;
			var stagesList:Object;
			if (!m_nameInput)
			{
				return;
			};
			name = String(m_nameInput.text || "").replace(/^\s+|\s+$/g, "");
			if (!name)
			{
				notifyHost("Type a universe name");
				return;
			};
			if (m_routeStages.length <= 0)
			{
				m_routeStages = csvOrArrayToList("battlefield,smashville");
			};
			slug = uniqueUniverseSlug(name);
			slug = upsertNamedUniverse(slug, name, m_routeStages.join(","));
			m_universeTemplate = slug;
			m_routeSeries = slug;
			m_stagesEditable = true;
			rememberNamedSlug(slug);
			data = classicModeDataClass();
			try
			{
				stagesList = data ? data.stagesList as Object : null;
				if (stagesList)
				{
					stagesList[slug] = m_routeStages.join(",");
				};
			}
			catch (errL:*)
			{
			};
			closeNamePrompt();
			gameLog("map pick universe=" + slug + " named=1 stages=" + m_routeStages.length + " edit=1");
			persistPools("universe-new");
			notifyHost("Universe: " + name);
		}

		private function listCharacterIds():Array
		{
			var Stats:*;
			var out:Array = [];
			var seen:Object = {};
			var list:*;
			var i:int;
			var id:String;
			var data:*;
			var k:String;
			try
			{
				Stats = getDefinitionByName("com.mcleodgaming.ssf2.engine.Stats");
				if (Stats && Stats.getCharacterList)
				{
					list = Stats.getCharacterList(false, true);
				};
			}
			catch (err:*)
			{
			};
			if (list)
			{
				i = 0;
				while (i < list.length)
				{
					id = String(list[i]);
					i++;
					if (!id || id == "random" || seen[id])
					{
						continue;
					};
					seen[id] = true;
					out.push(id);
				};
			};
			data = classicModeDataClass();
			try
			{
				if (data && data.seriesList)
				{
					for (k in data.seriesList)
					{
						id = String(k);
						if (!id || id == "xp" || seen[id])
						{
							continue;
						};
						seen[id] = true;
						out.push(id);
					};
				};
			}
			catch (err2:*)
			{
			};
			out.sort();
			return (out);
		}

		private function listStageIds():Array
		{
			var ResourceManager:*;
			var Utils:*;
			var mappings:Object;
			var meta:Object;
			var out:Array = [];
			var seen:Object = {};
			var normalObj:Object;
			var pastObj:Object;
			var flat:Array;
			var i:int;
			var id:String;
			var k:String;
			try
			{
				ResourceManager = getDefinitionByName("com.mcleodgaming.ssf2.util.ResourceManager");
				Utils = getDefinitionByName("com.mcleodgaming.ssf2.util.Utils");
				mappings = ResourceManager.getResourceByID("mappings");
				meta = mappings && mappings.getProp ? mappings.getProp("metadata") : null;
				if (meta && meta.stage_select_screen && Utils)
				{
					normalObj = meta.stage_select_screen.normal;
					pastObj = meta.stage_select_screen.past;
					flat = Utils.union(Utils.flatten(Utils.flatten(normalObj.rows as Array).concat(Utils.flatten(pastObj.rows as Array))));
					i = 0;
					while (i < flat.length)
					{
						id = String(flat[i]);
						i++;
						if (!id || id == "xpstage" || id == "random" || seen[id])
						{
							continue;
						};
						if (meta.stage && !meta.stage[id])
						{
							continue;
						};
						seen[id] = true;
						out.push(id);
					};
				};
				if (meta && meta.stage)
				{
					for (k in meta.stage)
					{
						id = String(k);
						if (!id || seen[id])
						{
							continue;
						};
						seen[id] = true;
						out.push(id);
					};
				};
			}
			catch (err:*)
			{
				gameLog("map stage list fail: " + err);
			};
			out.sort();
			return (out);
		}

		private function hideStageMenu():void
		{
			try
			{
				if (m_stageMenu)
				{
					if (m_stageMenu.removeSelf)
					{
						m_stageMenu.removeSelf();
					}
					else if (m_stageMenu.hide)
					{
						m_stageMenu.hide();
					}
					else if (m_stageMenu.remove)
					{
						m_stageMenu.remove();
					};
				};
			}
			catch (err:*)
			{
			};
			m_stageMenu = null;
		}

		private function setCssPortsP1Only(enable:Boolean):void
		{
			var MenuController:*;
			var menu:*;
			var boxes:*;
			var i:int;
			var box:*;
			try
			{
				MenuController = getDefinitionByName("com.mcleodgaming.ssf2.controllers.MenuController");
				menu = MenuController["CurrentCharacterSelectMenu"];
				if (!menu)
				{
					return;
				};
				boxes = menu["PlayerBoxes"] || menu["playerBoxes"] || menu["m_playerBoxes"];
				if (!boxes)
				{
					return;
				};
				if (enable)
				{
					m_cssHiddenPorts = [];
					i = 1;
					while (i < boxes.length)
					{
						box = boxes[i];
						if (box)
						{
							m_cssHiddenPorts.push({box: box, vis: box.visible});
							try
							{
								box.visible = false;
							}
							catch (e1:*)
							{
							};
						};
						i++;
					};
				}
				else if (m_cssHiddenPorts)
				{
					for (i = 0; i < m_cssHiddenPorts.length; i++)
					{
						try
						{
							m_cssHiddenPorts[i].box.visible = m_cssHiddenPorts[i].vis;
						}
						catch (e2:*)
						{
						};
					};
					m_cssHiddenPorts = null;
				};
			}
			catch (err:*)
			{
			};
		}

		private function writeClassicModeLocal(packId:String, clear:Boolean = false):Boolean
		{
			var folder:File;
			var meta:File;
			var stream:FileStream;
			var info:Object;
			folder = resolveCharacterFolder(packId);
			if (!folder)
			{
				gameLog("route save fail: no folder for " + packId);
				return (false);
			};
			info = readInfoLocal(packId);
			if (!info)
			{
				info = {};
			};
			if (clear || (m_routeTeammates.length == 0 && m_routeStages.length == 0))
			{
				delete info.classicMode;
			}
			else
			{
				if (isNamedClassicUniverse(m_universeTemplate) || isNamedClassicUniverse(m_routeSeries))
				{
					m_routeSeries = isNamedClassicUniverse(m_universeTemplate) ? m_universeTemplate : m_routeSeries;
					m_universeTemplate = m_routeSeries;
				}
				else if (m_routeSeries == packId || m_universeTemplate == packId || m_routeSeries == "custom")
				{
					m_routeSeries = packId;
					m_universeTemplate = packId;
				}
				else if (!m_routeSeries || m_routeSeries == "custom")
				{
					m_routeSeries = m_universeTemplate && m_universeTemplate != "custom"
						? m_universeTemplate
						: "misc";
				};
				info.classicMode = {
					"series": m_routeSeries,
					"teammates": m_routeTeammates.concat(),
					"stages": m_routeStages.concat()
				};
			};
			try
			{
				meta = new File(folder.resolvePath("info.json").nativePath);
				stream = new FileStream();
				stream.open(meta, FileMode.WRITE);
				stream.writeUTFBytes(JSON.stringify(info));
				stream.close();
				return (true);
			}
			catch (err:*)
			{
				gameLog("route save fail write: " + err);
			};
			return (false);
		}

		private function applyLiveClassicMode(packId:String):void
		{
			var data:* = classicModeDataClass();
			var seriesList:Object;
			var teammateList:Object;
			var stagesList:Object;
			var pool:Array = [];
			var k:String;
			var teammates:String;
			if (!data || !packId)
			{
				return;
			};
			try
			{
				seriesList = data.seriesList as Object;
				teammateList = data.teammateList as Object;
				stagesList = data.stagesList as Object;
				for (k in seriesList)
				{
					if (k && k != "xp")
					{
						pool.push(k);
					};
				};
				pool.sort();
				teammates = m_routeTeammates.length > 0 ? m_routeTeammates.join(",") : pool.join(",");
				if (isNamedClassicUniverse(m_universeTemplate) || isNamedClassicUniverse(m_routeSeries))
				{
					m_routeSeries = isNamedClassicUniverse(m_universeTemplate) ? m_universeTemplate : m_routeSeries;
					m_universeTemplate = m_routeSeries;
					seriesList[packId] = m_routeSeries;
					teammateList[packId] = teammates;
					if (stagesList)
					{
						stagesList[m_routeSeries] = m_routeStages.length > 0
							? m_routeStages.join(",")
							: "battlefield,smashville";
					};
					upsertNamedUniverse(m_routeSeries, universeDisplayName(m_routeSeries),
						m_routeStages.join(","));
					gameLog("pool live id=" + packId + " series=" + m_routeSeries + " named=1 stages="
						+ m_routeStages.length + " partners=" + m_routeTeammates.length);
				}
				else if (m_routeSeries == packId || m_universeTemplate == packId)
				{
					m_routeSeries = packId;
					m_universeTemplate = packId;
					seriesList[packId] = packId;
					teammateList[packId] = teammates;
					if (stagesList)
					{
						stagesList[packId] = m_routeStages.length > 0
							? m_routeStages.join(",")
							: "battlefield,smashville";
					};
					gameLog("pool live id=" + packId + " series=" + packId + " stages="
						+ m_routeStages.length + " partners=" + m_routeTeammates.length);
				}
				else
				{
					if (!m_routeSeries || m_routeSeries == "custom")
					{
						m_routeSeries = m_universeTemplate && m_universeTemplate != "custom"
							? m_universeTemplate
							: "misc";
					};
					seriesList[packId] = m_routeSeries;
					teammateList[packId] = teammates;
					gameLog("pool live id=" + packId + " series=" + m_routeSeries
						+ " partners=" + m_routeTeammates.length);
				};
			}
			catch (err:*)
			{
				gameLog("route live fail: " + err);
			};
		}

		private function classicModeDataClass():*
		{
			var ResourceManager:*;
			var res:*;
			var domain:ApplicationDomain;
			try
			{
				ResourceManager = getDefinitionByName("com.mcleodgaming.ssf2.util.ResourceManager");
				res = ResourceManager.getResourceByID("classic_mode");
				if (!res || !res.Loaded || !res.MC || !res.MC.loaderInfo)
				{
					return (null);
				};
				domain = res.MC.loaderInfo.applicationDomain as ApplicationDomain;
				if (!domain || !domain.hasDefinition("ClassicModeData"))
				{
					return (null);
				};
				return (domain.getDefinition("ClassicModeData"));
			}
			catch (err:*)
			{
			};
			return (null);
		}

		private function saveCurrent():void
		{
			var dx:Number;
			var dy:Number;
			var ok:Boolean;
			if (m_pickState != PICK_NONE)
			{
				notifyHost("Finish or Esc the pick first");
				return;
			};
			if (!m_pa || !m_statsName)
			{
				notifyHost("Nothing to save");
				return;
			};
			dx = m_pa.x - m_baseX;
			dy = m_pa.y - m_baseY;
			m_userScale = m_pa.scaleX / Math.max(0.0001, m_fitScale);
			ok = writeViewLocal(m_statsName, viewKey(), dx, dy, m_userScale);
			gameLog("save view=" + viewKey() + " x=" + dx + " y=" + dy + " scale=" + m_userScale + " ok=" + (ok ? 1 : 0));
			notifyHost(ok
				? ("Saved " + viewKey() + "  x=" + int(dx) + " y=" + int(dy) + " scale=" + m_userScale.toFixed(2))
				: ("Save FAILED for " + m_statsName + " — see log"));
			if (ok && m_previewMode == MODE_SELECT && m_charBd)
			{
				rebakeSelectPng(m_statsName, dx, dy, m_fitScale * m_userScale);
			};
		}

		private function resetCurrent():void
		{
			var dx:Number = 0;
			var dy:Number = 0;
			if (m_pickState != PICK_NONE)
			{
				closeRouteDropdown();
				return;
			};
			if (!m_pa)
			{
				return;
			};
			/* Defaults match ExpansionPortraitLayout readView. */
			m_userScale = 1;
			if (m_previewMode == MODE_MAP || viewKey() == "classicMap")
			{
				dx = 0;
				dy = -138;
			}
			else if (viewKey() == "results")
			{
				dx = 0;
				dy = -83;
				m_userScale = 1.75;
			};
			m_pa.x = m_baseX + dx;
			m_pa.y = m_baseY + dy;
			m_pa.scaleX = m_fitScale * m_userScale;
			m_pa.scaleY = m_fitScale * m_userScale;
			writeViewLocal(m_statsName, viewKey(), dx, dy, m_userScale);
			gameLog("reset view=" + viewKey() + " x=" + dx + " y=" + dy);
			notifyHost("Reset " + viewKey() + (dy != 0 ? " y=" + dy : ""));
			refreshHud();
		}

		/** P — cycle Mario ref: front of PA → behind PA → off. */
		private function toggleMarioRef():void
		{
			if (!m_overlay || !m_paParent)
			{
				return;
			};
			m_marioLayer = (m_marioLayer + 1) % 3;
			if (m_marioLayer == 0)
			{
				clearMarioRef();
				gameLog("mario ref=0");
				notifyHost("Mario reference off");
				return;
			};
			ensureMarioRef();
			placeMarioRef();
			gameLog("mario ref=" + m_marioLayer + " at=" + int(m_baseX) + "," + int(m_baseY));
			notifyHost(m_marioLayer == 1 ? "Mario reference in front" : "Mario reference behind");
		}

		private function clearMarioRef():void
		{
			if (m_marioRef && m_marioRef.parent)
			{
				m_marioRef.parent.removeChild(m_marioRef);
			};
			m_marioRef = null;
		}

		private function ensureMarioRef():void
		{
			var mc:MovieClip;
			if (m_marioRef)
			{
				return;
			};
			mc = getLibraryMc("mario_classic");
			if (!mc)
			{
				mc = getLibraryMc("mario_classic_trophy");
			};
			if (!mc)
			{
				notifyHost("Mario reference: mario_classic not loaded");
				gameLog("mario ref miss");
				m_marioLayer = 0;
				return;
			};
			// Same placement as the game: PA.x/y = placeholder (m_baseX/Y).
			mc.x = m_baseX;
			mc.y = m_baseY;
			mc.scaleX = 1;
			mc.scaleY = 1;
			mc.alpha = 0.55;
			mc.mouseEnabled = false;
			mc.mouseChildren = false;
			applyMarioBaseCostume(mc);
			m_marioRef = mc;
		}

		private function placeMarioRef():void
		{
			var packIdx:int;
			if (!m_marioRef || !m_paParent)
			{
				return;
			};
			if (m_marioRef.parent != m_paParent)
			{
				m_paParent.addChild(m_marioRef);
			};
			if (m_marioLayer == 1)
			{
				// In front of pack PA.
				m_paParent.setChildIndex(m_marioRef, m_paParent.numChildren - 1);
			}
			else
			{
				// Behind pack PA.
				m_paParent.setChildIndex(m_marioRef, 0);
				if (m_pa && m_pa.parent == m_paParent)
				{
					packIdx = m_paParent.getChildIndex(m_pa as DisplayObject);
					if (packIdx < m_paParent.numChildren - 1)
					{
						m_paParent.setChildIndex(m_pa as DisplayObject, m_paParent.numChildren - 1);
					};
				};
			};
		}

		private function applyMarioBaseCostume(mc:MovieClip):void
		{
			var Utils:*;
			var SSF2API:*;
			var costumeData:Object;
			if (!mc)
			{
				return;
			};
			try
			{
				Utils = getDefinitionByName("com.mcleodgaming.ssf2.util.Utils");
				if (Utils && Utils.setColorFilterCharacter)
				{
					// costume -1 = base; team -1 ignored in classic.
					Utils.setColorFilterCharacter(mc, -1, "mario", -1, true, true);
					return;
				};
			}
			catch (err:*)
			{
			};
			try
			{
				SSF2API = getDefinitionByName("com.mcleodgaming.ssf2.api.SSF2API");
				Utils = getDefinitionByName("com.mcleodgaming.ssf2.util.Utils");
				if (SSF2API && SSF2API.getCostumeData)
				{
					costumeData = SSF2API.getCostumeData("mario", -1, -1);
					if (costumeData && Utils)
					{
						if (Utils.setColorFilters)
						{
							Utils.setColorFilters(mc, costumeData);
						};
						if (costumeData.paletteSwapPA && Utils.replacePalette)
						{
							Utils.replacePalette(mc, costumeData.paletteSwapPA);
						};
					};
				};
			}
			catch (err2:*)
			{
			};
		}

		private function readViewLocal(packId:String, view:String):Object
		{
			var info:Object = readInfoLocal(packId);
			var portraits:Object;
			var row:Object;
			var mapDefault:Boolean = view == "classicMap";
			var resultsDefault:Boolean = view == "results";
			var defX:Number = 0;
			var defY:Number = mapDefault ? -138 : (resultsDefault ? -83 : 0);
			var defS:Number = resultsDefault ? 1.75 : 1;
			if (!info)
			{
				return ({x:defX, y:defY, scale:defS});
			};
			portraits = info.portraits as Object;
			if (!portraits)
			{
				return ({x:defX, y:defY, scale:defS});
			};
			row = portraits[view] as Object;
			if (!row)
			{
				return ({x:defX, y:defY, scale:defS});
			};
			return ({
				x: Number(row.x != null ? row.x : defX),
				y: Number(row.y != null ? row.y : defY),
				scale: Number(row.scale != null && row.scale > 0 ? row.scale : defS)
			});
		}

		private function writeViewLocal(packId:String, view:String, x:Number, y:Number, scale:Number):Boolean
		{
			var folder:File;
			var meta:File;
			var stream:FileStream;
			var info:Object;
			var portraits:Object;
			folder = resolveCharacterFolder(packId);
			if (!folder)
			{
				gameLog("save fail: no folder for " + packId);
				return (false);
			};
			info = readInfoLocal(packId);
			if (!info)
			{
				info = {};
			};
			portraits = (info.portraits is Object) ? (info.portraits as Object) : {};
			portraits[view] = {x:x, y:y, scale:scale};
			info.portraits = portraits;
			try
			{
				meta = new File(folder.resolvePath("info.json").nativePath);
				stream = new FileStream();
				stream.open(meta, FileMode.WRITE);
				stream.writeUTFBytes(JSON.stringify(info));
				stream.close();
				return (true);
			}
			catch (err:*)
			{
				gameLog("save fail write: " + err);
			};
			return (false);
		}

		private function readInfoLocal(packId:String):Object
		{
			var folder:File;
			var meta:File;
			var stream:FileStream;
			var data:Object;
			folder = resolveCharacterFolder(packId);
			if (!folder)
			{
				return (null);
			};
			try
			{
				meta = new File(folder.resolvePath("info.json").nativePath);
				if (!meta.exists)
				{
					return ({});
				};
				stream = new FileStream();
				stream.open(meta, FileMode.READ);
				data = JSON.parse(stream.readUTFBytes(stream.bytesAvailable)) as Object;
				stream.close();
				return (data ? data : {});
			}
			catch (err:*)
			{
			};
			return ({});
		}

		private function rebakeSelectPng(statsName:String, ox:Number, oy:Number, absScale:Number):void
		{
			var folder:File;
			var out:File;
			var plateW:int = 74;
			var plateH:int = 62;
			var bd:BitmapData;
			var mat:Matrix;
			var PNGEncoder:*;
			var bytes:ByteArray;
			var stream:FileStream;
			folder = resolveCharacterFolder(statsName);
			if (!folder || !m_charBd)
			{
				return;
			};
			try
			{
				bd = new BitmapData(plateW, plateH, true, 0x00000000);
				mat = new Matrix();
				mat.translate(-m_charBd.width * 0.5, -m_charBd.height * 0.5);
				mat.scale(absScale, absScale);
				mat.translate(plateW * 0.5 + ox, plateH * 0.5 + oy);
				bd.draw(m_charBd, mat, null, null, null, true);
				bytes = null;
				try
				{
					PNGEncoder = getDefinitionByName("com.mcleodgaming.ssf2.util.Utils");
					if (PNGEncoder && PNGEncoder.encodePNG)
					{
						bytes = PNGEncoder.encodePNG(bd) as ByteArray;
					};
				}
				catch (err:*)
				{
				};
				if (!bytes)
				{
					gameLog("rebake select: no PNG encoder");
					return;
				};
				out = new File(folder.resolvePath("assets/select.png").nativePath);
				stream = new FileStream();
				stream.open(out, FileMode.WRITE);
				stream.writeBytes(bytes);
				stream.close();
				gameLog("rebake select.png id=" + statsName + " ok=1");
			}
			catch (err2:*)
			{
				gameLog("rebake select fail: " + err2);
			};
		}

		private function loadPng(statsName:String, fileName:String, done:Function):void
		{
			var folder:File;
			var file:File;
			var stream:FileStream;
			var bytes:ByteArray;
			var loader:Loader;
			folder = resolveCharacterFolder(statsName);
			if (!folder)
			{
				done(null);
				return;
			};
			file = new File(folder.resolvePath("assets/" + fileName).nativePath);
			if (!file.exists)
			{
				done(null);
				return;
			};
			try
			{
				stream = new FileStream();
				stream.open(file, FileMode.READ);
				bytes = new ByteArray();
				stream.readBytes(bytes);
				stream.close();
				loader = new Loader();
				loader.contentLoaderInfo.addEventListener(Event.COMPLETE, function(e:Event):void
				{
					var bmp:Bitmap = loader.content as Bitmap;
					done(bmp ? bmp.bitmapData : null);
				});
				loader.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR, function(e:IOErrorEvent):void
				{
					done(null);
				});
				loader.loadBytes(bytes);
			}
			catch (err:*)
			{
				done(null);
			};
		}

		private function resolveCharacterFolder(statsName:String):File
		{
			var mapped:String;
			var direct:File;
			var RealExp:Class;
			var listing:Array;
			var i:int;
			var kid:File;
			var root:File;
			var sanitized:String;
			try
			{
				RealExp = getDefinitionByName("RealExpansionsMod") as Class;
				if (RealExp && RealExp["packFolderPath"])
				{
					mapped = String(RealExp["packFolderPath"](statsName) || "");
					if (mapped)
					{
						direct = new File(mapped);
						if (direct.exists)
						{
							return (direct);
						};
					};
				};
			}
			catch (err:*)
			{
			};
			try
			{
				direct = new File(File.applicationDirectory.resolvePath("expansions/character/" + statsName).nativePath);
				if (direct.exists)
				{
					return (direct);
				};
				root = new File(File.applicationDirectory.resolvePath("expansions/character").nativePath);
				if (root.exists)
				{
					sanitized = statsName.replace(/[^a-zA-Z0-9_]/g, "_");
					listing = root.getDirectoryListing();
					for (i = 0; i < listing.length; i++)
					{
						kid = listing[i] as File;
						if (kid && kid.isDirectory
							&& (kid.name == statsName
								|| kid.name.replace(/[^a-zA-Z0-9_]/g, "_") == sanitized))
						{
							return (kid);
						};
					};
				};
			}
			catch (err2:*)
			{
			};
			return (null);
		}

		private function getLibraryMc(name:String):MovieClip
		{
			var ResourceManager:*;
			var cls:Class;
			var mc:MovieClip;
			try
			{
				ResourceManager = getDefinitionByName("com.mcleodgaming.ssf2.util.ResourceManager");
				if (ResourceManager && ResourceManager.getLibraryMC)
				{
					mc = ResourceManager.getLibraryMC(name) as MovieClip;
					if (mc)
					{
						return (mc);
					};
				};
				if (ResourceManager && ResourceManager.getLibraryClass)
				{
					cls = ResourceManager.getLibraryClass(name) as Class;
					if (cls)
					{
						return (new cls() as MovieClip);
					};
				};
			}
			catch (err:*)
			{
			};
			return (null);
		}

		private function findNamedDescendant(root:DisplayObjectContainer, name:String, depth:int):DisplayObjectContainer
		{
			var i:int;
			var child:DisplayObject;
			var nested:DisplayObjectContainer;
			if (!root || depth < 0)
			{
				return (null);
			};
			try
			{
				child = root.getChildByName(name);
				if (child is DisplayObjectContainer)
				{
					return (child as DisplayObjectContainer);
				};
			}
			catch (err:*)
			{
			};
			for (i = 0; i < root.numChildren; i++)
			{
				child = root.getChildAt(i);
				if (child is DisplayObjectContainer)
				{
					if (child.name == name)
					{
						return (child as DisplayObjectContainer);
					};
					nested = findNamedDescendant(child as DisplayObjectContainer, name, depth - 1);
					if (nested)
					{
						return (nested);
					};
				};
			};
			return (null);
		}

		private function armDrag(pa:DisplayObject):void
		{
			var st:*;
			if (!pa)
			{
				return;
			};
			pa.addEventListener(MouseEvent.MOUSE_DOWN, onPaDown, false, 0, true);
			st = rootStage();
			if (st)
			{
				st.addEventListener(MouseEvent.MOUSE_UP, onPaUp, false, 0, true);
				st.addEventListener(MouseEvent.MOUSE_MOVE, onPaMove, false, 0, true);
			};
		}

		private function onPaDown(e:MouseEvent):void
		{
			if (!m_pa)
			{
				return;
			};
			m_dragging = true;
			m_dragOffX = m_pa.mouseX;
			m_dragOffY = m_pa.mouseY;
		}

		private function onPaUp(e:MouseEvent):void
		{
			m_dragging = false;
		}

		private function onPaMove(e:MouseEvent):void
		{
			if (!m_dragging || !m_pa || !m_pa.parent)
			{
				return;
			};
			m_pa.x = m_pa.parent.mouseX - m_dragOffX * m_pa.scaleX;
			m_pa.y = m_pa.parent.mouseY - m_dragOffY * m_pa.scaleY;
			refreshHud();
		}

		private function nudgeFromKey(e:KeyboardEvent):Boolean
		{
			var step:Number = e.shiftKey ? 10 : 1;
			if (!m_pa)
			{
				return (false);
			};
			if (e.keyCode == Keyboard.LEFT)
			{
				m_pa.x -= step;
				return (true);
			};
			if (e.keyCode == Keyboard.RIGHT)
			{
				m_pa.x += step;
				return (true);
			};
			if (e.keyCode == Keyboard.UP)
			{
				m_pa.y -= step;
				return (true);
			};
			if (e.keyCode == Keyboard.DOWN)
			{
				m_pa.y += step;
				return (true);
			};
			return (false);
		}

		private function nudgeScale(delta:Number):void
		{
			if (!m_pa)
			{
				return;
			};
			m_userScale = Math.max(0.1, m_userScale + delta);
			m_pa.scaleX = m_fitScale * m_userScale;
			m_pa.scaleY = m_fitScale * m_userScale;
			refreshHud();
		}

		private function refreshHud():void
		{
			var dx:Number;
			var dy:Number;
			if (!m_hud)
			{
				return;
			};
			if (m_dropPanel && m_dropKind)
			{
				m_hud.text = "[Dropdown " + m_dropKind + "] Esc cancels";
				return;
			};
			if (m_previewMode == MODE_MAP && m_poolPanel)
			{
				m_hud.text = "[Pools] universe=" + m_universeTemplate
					+ " partners=" + m_routeTeammates.length
					+ " stages=" + m_routeStages.length;
				return;
			};
			if (!m_pa)
			{
				m_hud.text = "[" + modeLabel() + "] char=" + String(m_statsName || "?") + "  PA missing";
				return;
			};
			dx = m_pa.x - m_baseX;
			dy = m_pa.y - m_baseY;
			m_userScale = m_pa.scaleX / Math.max(0.0001, m_fitScale);
			m_hud.text = "[" + modeLabel() + "] " + String(m_statsName || "?")
				+ "  x=" + int(dx) + " y=" + int(dy)
				+ " scale=" + m_userScale.toFixed(2)
				+ "  fit=" + int(fitSize()[0]) + "x" + int(fitSize()[1]);
		}

		private function makeHud():TextField
		{
			var tf:TextField = new TextField();
			tf.defaultTextFormat = new TextFormat("Consolas", 13, 0xFFFFFF, true);
			tf.background = true;
			tf.backgroundColor = 0x000000;
			tf.border = true;
			tf.borderColor = 0xFFFFFF;
			tf.width = 620;
			tf.height = 22;
			tf.x = 10;
			tf.y = 8;
			tf.mouseEnabled = false;
			return (tf);
		}

		private function makeHint():TextField
		{
			var tf:TextField = new TextField();
			tf.defaultTextFormat = new TextFormat("Arial", 11, 0xDDDDDD);
			tf.background = true;
			tf.backgroundColor = 0x000000;
			tf.width = 620;
			tf.height = 18;
			tf.x = 10;
			tf.y = 32;
			tf.mouseEnabled = false;
			tf.text = "Wheel/+- · Universe (+ New…) / Partners / Stages · Tab · Esc";
			return (tf);
		}

		private function closeOverlay():void
		{
			var st:* = rootStage();
			closeNamePrompt();
			hideStageMenu();
			setCssPortsP1Only(false);
			m_pickState = PICK_NONE;
			if (st)
			{
				st.removeEventListener(MouseEvent.MOUSE_UP, onPaUp);
				st.removeEventListener(MouseEvent.MOUSE_MOVE, onPaMove);
				st.removeEventListener(MouseEvent.MOUSE_WHEEL, onWheel);
			};
			tearDownSoftClassic();
			if (m_overlay && m_overlay.parent)
			{
				m_overlay.parent.removeChild(m_overlay);
			};
			m_overlay = null;
			m_menu = null;
			m_pa = null;
			m_paParent = null;
			m_hud = null;
			m_hint = null;
			m_btnSave = null;
			m_btnReset = null;
			m_poolPanel = null;
			m_btnUniverse = null;
			m_btnRemoveUniverse = null;
			m_partnerRow = null;
			m_stageRow = null;
			m_dropPanel = null;
			m_dropKind = null;
			m_stagePreview = null;
			m_spIcon = null;
			m_spLabel = null;
			m_spHandle = null;
			m_spContentMask = null;
			m_foeSlot = null;
			m_foeTag = null;
			m_foeContainer = null;
			m_matchTf = null;
			m_maskClip = null;
			m_marioRef = null;
			m_marioLayer = 0;
			m_mapMc = null;
			m_pickState = PICK_NONE;
			m_pickSlot = -1;
			m_pickChar = null;
			m_stageMenu = null;
			m_cssHiddenPorts = null;
			m_dragging = false;
			m_frameWait = 0;
			if (m_host && m_host.setInputBlocked)
			{
				m_host.setInputBlocked(false);
			};
		}

		private function notifyHost(msg:String):void
		{
			gameLog(msg);
			if (m_host && m_host.notify)
			{
				try
				{
					m_host.notify(msg);
				}
				catch (err:*)
				{
				};
			};
		}

		private function gameLog(msg:String):void
		{
			var line:String = "[classic_clear_preview] " + msg;
			try
			{
				if (m_host && m_host.appendGameLog)
				{
					m_host.appendGameLog(line);
					return;
				};
			}
			catch (err:*)
			{
			};
			trace(line);
		}

		private function rootStage():*
		{
			if (m_host && m_host.stage)
			{
				return (m_host.stage);
			};
			try
			{
				return (getDefinitionByName("com.mcleodgaming.ssf2.Main")["Root"].stage);
			}
			catch (err:*)
			{
			};
			return (null);
		}

		private function hostRoot():*
		{
			try
			{
				return (getDefinitionByName("com.mcleodgaming.ssf2.Main")["Root"]);
			}
			catch (err:*)
			{
			};
			return (rootStage());
		}
	}
}
