package
{
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.DisplayObject;
	import flash.display.DisplayObjectContainer;
	import flash.display.Loader;
	import flash.display.MovieClip;
	import flash.display.PixelSnapping;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.events.MouseEvent;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.geom.Point;
	import flash.geom.Rectangle;
	import flash.media.Sound;
	import flash.net.URLRequest;
	import flash.text.Font;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;
	import flash.utils.ByteArray;
	import flash.utils.Dictionary;
	import flash.utils.getQualifiedClassName;
	import flash.utils.setTimeout;

	import ssf2mm.shared.EngineRefs;
	import ssf2mm.shared.JsonFile;

	public class RoaBuddiesMod extends Sprite
	{
		private static const GRID_COLS:int = 3;
		private static const GRID_ROWS:int = 2;
		private static const GRID_PER_PAGE:int = 6;
		private static const BTN_OFF_X:Number = 131;
		private static const BTN_OFF_Y:Number = -166;
		private static const PICKER_OFF_X:Number = 5;
		private static const PICKER_OFF_Y:Number = 5;
		private static const PLAYER_COLORS:Array = [0xD92B2B, 0x2B6FD9, 0xD9A82B, 0x2BA84A];

		private var m_host:*;
		private var m_inMatch:Boolean;
		private var m_buddies:Array;
		private var m_selectedByPid:Object;
		private var m_hitboxesPrepped:Boolean = false;

		private var m_cssMenu:*;
		private var m_hudBtns:Object;
		private var m_hudBtnPid:Dictionary;
		private var m_hudLastId:Object;
		private var m_hudBasePos:Object;
		private var m_hudBoxOrigin:Object;
		private var m_hudMouseHover:Object;
		private var m_hudHandHover:Object;

		private var m_pickerOverlay:Sprite;
		private var m_pickerTiles:Array;
		private var m_pickerDots:Sprite;
		private var m_pickerPreviewBmp:Bitmap;
		private var m_pickerNameTf:TextField;
		private var m_pickerNameMaxW:Number = 76;
		private var m_pickerNameBarY:Number = 112;
		private var m_pickerItems:Array;
		private var m_pickerSel:int = 0;
		private var m_pickerPage:int = 0;
		private var m_pickerPid:int = 0;
		private var m_pickerAccent:uint = 0xD92B2B;
		private var m_pickerTileW:Number = 36;
		private var m_pickerTileH:Number = 32;
		private var m_prevLeft:Boolean;
		private var m_prevRight:Boolean;
		private var m_prevUp:Boolean;
		private var m_prevDown:Boolean;
		private var m_prevOk:Boolean;
		private var m_prevCancel:Boolean;
		private var m_holdoffPid:int = 0;
		private var m_iconCache:Object;
		private var m_uiFontName:String = "_sans";
		private var m_uiFontEmbed:Boolean = false;
		private var m_uiFontProbed:Boolean = false;

		public function RoaBuddiesMod()
		{
			super();
			m_buddies = [];
			m_selectedByPid = {"1": "none", "2": "none", "3": "none", "4": "none"};
			m_hudBtns = {};
			m_hudBtnPid = new Dictionary(true);
			m_hudLastId = {};
			m_hudBasePos = {};
			m_hudBoxOrigin = {};
			m_hudMouseHover = {};
			m_hudHandHover = {};
			m_iconCache = {};
		}

		public function onBoot(host:*):void
		{
			m_host = host;
			m_selectedByPid = {"1": "none", "2": "none", "3": "none", "4": "none"};
			if (!host)
			{
				return;
			};
			host.addHook("MATCH_START", onMatchStart);
			host.addHook("CAMERA_UPDATE", onCameraUpdate);
			host.addHook("MATCH_END", onMatchEnd);
			host.addHook("MODE_END", onMatchEnd);
			host.addHook("MENU_SHOW", onMenuShow);
			host.addHook("MENU_HIDE", onMenuHide);
			host.addHook("BEFORE_CHIP_UPDATE", onBeforeChipUpdate);
			host.addEventListener("mod_menu.ready", onMenuReady);
			registerMenu();
			trace("[roa_buddies] boot");
		}

		public function onBootEnd():void
		{
			cleanupBuddies();
			clearCssHudButtons();
			closePicker();
			if (m_host)
			{
				try
				{
					m_host["removeHook"]("MATCH_START", onMatchStart);
					m_host["removeHook"]("CAMERA_UPDATE", onCameraUpdate);
					m_host["removeHook"]("MATCH_END", onMatchEnd);
					m_host["removeHook"]("MODE_END", onMatchEnd);
					m_host["removeHook"]("MENU_SHOW", onMenuShow);
					m_host["removeHook"]("MENU_HIDE", onMenuHide);
					m_host["removeHook"]("BEFORE_CHIP_UPDATE", onBeforeChipUpdate);
					m_host["removeEventListener"]("mod_menu.ready", onMenuReady);
					m_host.emit("mod_menu.unregister", {"id": "roa_buddies"});
				}
				catch (err:*)
				{
				};
			};
			m_host = null;
		}

		private function probeUiFont():void
		{
			if (m_uiFontProbed)
			{
				return;
			};
			m_uiFontProbed = true;
			try
			{
				var fonts:Array = Font.enumerateFonts(false);
				var i:int = 0;
				while (fonts && i < fonts.length)
				{
					var f:Font = fonts[i] as Font;
					i++;
					if (f && f.fontName)
					{
						var lower:String = f.fontName.toLowerCase();
						if (lower.indexOf("nimbus") >= 0)
						{
							m_uiFontName = f.fontName;
							m_uiFontEmbed = true;
							if (lower.indexOf("bold") >= 0)
							{
								break;
							};
						};
					};
				};
			}
			catch (err:*)
			{
			};
		}

		private function onMenuReady(e:Object = null):void
		{
			registerMenu();
		}

		private function registerMenu():void
		{
			if (!m_host)
			{
				return;
			};
			try
			{
				var active:String = readBuddyForPlayer(1);
				var activeName:String = (active && active != "none") ? readBuddyDisplayName(active) : "Off";
				m_host.emit("mod_menu.register", {
					"id": "roa_buddies",
					"label": "RoA Buddy (P1): " + activeName,
					"section": "Essentials",
					"notes": "Opens the Gamepad-controlled RoA Buddy selector (also available from the + icon on each Human CSS HUD).",
					"onSelect": function():void { openPicker(1); }
				});
			}
			catch (err:*)
			{
				trace("[roa_buddies] registerMenu err: " + err);
			};
		}

		private function listInstalledBuddies():Array
		{
			var out:Array = [];
			try
			{
				var dir:File = File.applicationDirectory.resolvePath("expansions/buddies");
				if (!dir.exists)
				{
					return out;
				};
				var list:Array = dir.getDirectoryListing();
				var i:int = 0;
				while (list && i < list.length)
				{
					var f:File = list[i] as File;
					i++;
					if (f && f.isDirectory && f.resolvePath("buddy.json").exists)
					{
						var bj:Object = null;
						try { bj = JsonFile.read(f.resolvePath("buddy.json")); } catch (jErr:*) { bj = null; };
						if (bj && bj.enabled === false)
						{
							continue;
						};
						out.push(f.name);
					};
				};
				out.sort();
			}
			catch (err:*)
			{
			};
			return out;
		}

		private function readBuddyForPlayer(pid:int):String
		{
			return String(m_selectedByPid[String(pid)] || "none");
		}

		private function writeBuddyForPlayer(pid:int, id:String):void
		{
			m_selectedByPid[String(pid)] = id || "none";
		}

		private function buddyOwnerPid(id:String, excludePid:int):int
		{
			if (!id || id == "none")
			{
				return 0;
			};
			var p:int = 1;
			while (p <= 4)
			{
				if (p != excludePid && readBuddyForPlayer(p) == id)
				{
					if (!m_cssMenu || isCssSlotHuman(m_cssMenu, p))
					{
						return p;
					};
				};
				p++;
			};
			return 0;
		}

		private function onMenuShow(ctx:Object):void
		{
			var menu:* = ctx ? ctx["menu"] : null;
			if (!menu)
			{
				return;
			};
			var hasBoxes:Boolean = false;
			try
			{
				hasBoxes = (menu["CharSelectionBoxes"] != null);
			}
			catch (err:*)
			{
			};
			var q:String = "";
			try
			{
				q = getQualifiedClassName(menu);
			}
			catch (qErr:*)
			{
			};
			if (hasBoxes || q.indexOf("CharacterSelect") >= 0 || q.indexOf("VSMenu") >= 0 || q.indexOf("TrainingMenu") >= 0)
			{
				m_cssMenu = menu;
				refreshCssHudButtons();
				if (!m_hitboxesPrepped)
				{
					m_hitboxesPrepped = true;
					setTimeout(function():void
					{
						try
						{
							var gc:* = EngineRefs.GameController;
							if (gc && ("prepOtherHitBoxStuff" in gc))
							{
								gc.prepOtherHitBoxStuff();
							};
						}
						catch (prepErr:*)
						{
						};
					}, 400);
				};
			}
			else
			{
				m_cssMenu = null;
				clearCssHudButtons();
			};
		}

		private function onMenuHide(ctx:Object):void
		{
			m_cssMenu = null;
			clearCssHudButtons();
			closePicker();
		}

		private function isCssSlotHuman(menu:*, pid:int):Boolean
		{
			try
			{
				var go:* = menu ? menu["GameObj"] : null;
				var settings:* = go ? go["PlayerSettings"] : null;
				if (settings && int(settings["length"]) >= pid)
				{
					var ps:* = settings[pid - 1];
					return Boolean(ps && ps["exist"] && ps["human"]);
				};
			}
			catch (err:*)
			{
			};
			return false;
		}

		private function refreshCssHudButtons():void
		{
			if (!m_cssMenu)
			{
				return;
			};
			var avail:Array = listInstalledBuddies();
			if (!avail || avail.length == 0)
			{
				clearCssHudButtons();
				return;
			};
			var boxes:* = null;
			try
			{
				boxes = m_cssMenu["CharSelectionBoxes"];
			}
			catch (err:*)
			{
				boxes = null;
			};
			if (!boxes)
			{
				return;
			};
			var pid:int = 1;
			while (pid <= 4 && pid <= int(boxes["length"]))
			{
				var box:DisplayObjectContainer = boxes[pid - 1] as DisplayObjectContainer;
				var human:Boolean = isCssSlotHuman(m_cssMenu, pid);
				var btn:Sprite = m_hudBtns[pid] as Sprite;
				if (box && human)
				{
					if (!btn)
					{
						btn = new Sprite();
						btn.buttonMode = true;
						btn.useHandCursor = true;
						btn.mouseChildren = false;
						btn.addEventListener(MouseEvent.MOUSE_DOWN, onHudBtnMouseDown);
						btn.addEventListener(MouseEvent.MOUSE_OVER, onHudBtnMouseOver);
						btn.addEventListener(MouseEvent.MOUSE_OUT, onHudBtnMouseOut);
						m_hudBtns[pid] = btn;
						m_hudBtnPid[btn] = pid;
					};
					if (btn.parent != box)
					{
						box.addChild(btn);
					};
					if (!m_hudBasePos[pid])
					{
						var b:Rectangle = box.getBounds(box);
						m_hudBasePos[pid] = {"x": b.left + BTN_OFF_X + 13, "y": b.bottom + BTN_OFF_Y + 13};
						m_hudBoxOrigin[pid] = {"x": b.left, "y": b.top, "w": b.width};
					};
					btn.x = m_hudBasePos[pid].x;
					btn.y = m_hudBasePos[pid].y;
					btn.visible = true;
					paintHudButton(pid, btn);
					updateHudBtnHoverScale(pid, btn);
				}
				else if (btn)
				{
					btn.visible = false;
				};
				pid++;
			};
		}

		private function paintHudButton(pid:int, btn:Sprite):void
		{
			var bid:String = readBuddyForPlayer(pid);
			if (m_hudLastId[pid] == bid && btn.numChildren > 0)
			{
				return;
			};
			m_hudLastId[pid] = bid;
			while (btn.numChildren > 0)
			{
				btn.removeChildAt(0);
			};
			btn.graphics.clear();

			if (!bid || bid == "none")
			{
				// 25% smaller grey circle + white +
				btn.graphics.lineStyle(1.25, 0x9FA5B5, 0.95);
				btn.graphics.beginFill(0x6C707D, 0.92);
				btn.graphics.drawCircle(0, 0, 9);
				btn.graphics.endFill();
				btn.graphics.lineStyle(2.0, 0xFFFFFF, 1.0);
				btn.graphics.moveTo(0, -4.5);
				btn.graphics.lineTo(0, 4.5);
				btn.graphics.moveTo(-4.5, 0);
				btn.graphics.lineTo(4.5, 0);
			}
			else
			{
				btn.graphics.beginFill(0x000000, 0.0);
				btn.graphics.drawRect(-14, -14, 28, 28);
				btn.graphics.endFill();
				var bmp:Bitmap = new Bitmap(null, PixelSnapping.AUTO, false);
				btn.addChild(bmp);
				loadBuddyIconScaled(bid, bmp, 26, -13, -13);
			};
		}

		private function updateHudBtnHoverScale(pid:int, btn:Sprite):void
		{
			var bid:String = readBuddyForPlayer(pid);
			var hovered:Boolean = (bid != "none") && (Boolean(m_hudMouseHover[pid]) || Boolean(m_hudHandHover[pid]));
			var targetScale:Number = hovered ? 1.24 : 1.0;
			if (btn.scaleX != targetScale)
			{
				btn.scaleX = targetScale;
				btn.scaleY = targetScale;
			};
		}

		private function onHudBtnMouseOver(e:MouseEvent):void
		{
			var btn:Sprite = e.currentTarget as Sprite;
			var pid:int = (btn && m_hudBtnPid[btn] != null) ? int(m_hudBtnPid[btn]) : 0;
			if (pid >= 1)
			{
				m_hudMouseHover[pid] = true;
				updateHudBtnHoverScale(pid, btn);
			};
		}

		private function onHudBtnMouseOut(e:MouseEvent):void
		{
			var btn:Sprite = e.currentTarget as Sprite;
			var pid:int = (btn && m_hudBtnPid[btn] != null) ? int(m_hudBtnPid[btn]) : 0;
			if (pid >= 1)
			{
				m_hudMouseHover[pid] = false;
				updateHudBtnHoverScale(pid, btn);
			};
		}

		private function clearCssHudButtons():void
		{
			var pid:int = 1;
			while (pid <= 4)
			{
				var btn:Sprite = m_hudBtns[pid] as Sprite;
				if (btn && btn.parent)
				{
					btn.parent.removeChild(btn);
				};
				m_hudLastId[pid] = null;
				m_hudMouseHover[pid] = false;
				m_hudHandHover[pid] = false;
				pid++;
			};
		}

		private function onHudBtnMouseDown(e:MouseEvent):void
		{
			e.stopImmediatePropagation();
			var btn:Sprite = e.currentTarget as Sprite;
			var pid:int = (btn && m_hudBtnPid[btn] != null) ? int(m_hudBtnPid[btn]) : 1;
			openPicker(pid);
		}

		private function onBeforeChipUpdate(ctx:Object):void
		{
			if (!ctx)
			{
				return;
			};
			var menu:* = ctx["menu"];
			if (menu && menu != m_cssMenu)
			{
				m_cssMenu = menu;
			};
			refreshCssHudButtons();

			var pid:int = int(ctx["playerId"] || 0);
			var chip:* = ctx["chip"];
			if (pid < 1 && chip)
			{
				try { pid = int(chip["PlayerID"] || 0); } catch (idErr:*) { pid = 0; };
			};

			if (m_pickerOverlay && m_pickerPid > 0)
			{
				if (pid == m_pickerPid || pid < 1)
				{
					ctx["cancel"] = true;
				};
				if (pid == m_pickerPid)
				{
					pollPickerGamepad(m_pickerPid);
				};
				return;
			};

			if (m_holdoffPid > 0 && (pid == m_holdoffPid || pid < 1))
			{
				if (ctrlDown(m_holdoffPid, "_BUTTON2") || ctrlDown(m_holdoffPid, "_BUTTON1"))
				{
					ctx["cancel"] = true;
					return;
				}
				else
				{
					m_holdoffPid = 0;
				};
			};

			if (pid >= 1 && pid <= 4 && chip && isCssSlotHuman(m_cssMenu, pid))
			{
				var btn:Sprite = m_hudBtns[pid] as Sprite;
				var hand:* = chip["HandMC"];
				var hitBox:* = hand ? hand["hitBox"] : null;
				var over:Boolean = false;
				if (btn && btn.visible && hitBox)
				{
					try { over = hitBox.hitTestObject(btn); } catch (hitErr:*) { over = false; };
					m_hudHandHover[pid] = over;
					updateHudBtnHoverScale(pid, btn);
					if (over && ctrlDown(pid, "_BUTTON2"))
					{
						ctx["cancel"] = true;
						m_holdoffPid = pid;
						openPicker(pid);
					};
				}
				else if (btn)
				{
					m_hudHandHover[pid] = false;
					updateHudBtnHoverScale(pid, btn);
				};
			};
		}

		private function ctrlDown(pid:int, prop:String):Boolean
		{
			try
			{
				var SD:Class = EngineRefs.SaveData as Class;
				var ctrl:* = (SD && SD["Controllers"]) ? SD["Controllers"][pid - 1] : null;
				if (!ctrl)
				{
					return false;
				};
				return Boolean(ctrl["IsDown"](ctrl[prop]));
			}
			catch (err:*)
			{
			};
			return false;
		}

		private function pollPickerGamepad(pid:int):void
		{
			if (!m_pickerOverlay || !m_pickerItems)
			{
				return;
			};
			var left:Boolean = ctrlDown(pid, "_LEFT");
			var right:Boolean = ctrlDown(pid, "_RIGHT");
			var up:Boolean = ctrlDown(pid, "_UP");
			var down:Boolean = ctrlDown(pid, "_DOWN");
			var ok:Boolean = ctrlDown(pid, "_BUTTON2");
			var cancel:Boolean = ctrlDown(pid, "_BUTTON1");

			if (cancel && !m_prevCancel)
			{
				m_holdoffPid = pid;
				closePicker();
				return;
			};
			if (ok && !m_prevOk)
			{
				m_holdoffPid = pid;
				selectPickerIndex(m_pickerSel);
				return;
			};

			var total:int = m_pickerItems.length;
			var moved:Boolean = false;
			if (left && !m_prevLeft)
			{
				m_pickerSel = (m_pickerSel - 1 + total) % total;
				moved = true;
			}
			else if (right && !m_prevRight)
			{
				m_pickerSel = (m_pickerSel + 1) % total;
				moved = true;
			}
			else if (up && !m_prevUp)
			{
				m_pickerSel = (m_pickerSel - GRID_COLS + total) % total;
				moved = true;
			}
			else if (down && !m_prevDown)
			{
				m_pickerSel = (m_pickerSel + GRID_COLS) % total;
				moved = true;
			};

			if (moved)
			{
				renderPickerGrid();
			};
			m_prevLeft = left;
			m_prevRight = right;
			m_prevUp = up;
			m_prevDown = down;
			m_prevOk = ok;
			m_prevCancel = cancel;
		}

		private function onMatchStart(ctx:* = null):void
		{
			closePicker();
			clearCssHudButtons();
			cleanupBuddies();
			m_inMatch = true;

			var pid:int = 1;
			while (pid <= 4)
			{
				var bid:String = readBuddyForPlayer(pid);
				if (bid && bid != "none")
				{
					var bDir:File = File.applicationDirectory.resolvePath("expansions/buddies/" + bid);
					var cfgFile:File = bDir ? bDir.resolvePath("buddy.json") : null;
					if (cfgFile && cfgFile.exists)
					{
						var data:Object = JsonFile.read(cfgFile);
						if (data && data.animations)
						{
							var holder:MovieClip = new MovieClip();
							holder.mouseEnabled = false;
							holder.mouseChildren = false;
							var bmp:Bitmap = new Bitmap(null, PixelSnapping.AUTO, false);
							holder.addChild(bmp);

							var b:Object = {
								"pid": pid,
								"id": bid,
								"dir": bDir,
								"data": data,
								"scale": (data.scale && Number(data.scale) > 0.1) ? Number(data.scale) : 1.0,
								"mode": data.mode ? String(data.mode) : "ground",
								"holder": holder,
								"bitmap": bmp,
								"frames": {},
								"sounds": {},
								"tick": 0,
								"state": "idle",
								"stateTimer": 0,
								"facing": 1,
								"posX": 0,
								"posY": 0,
								"posInit": false,
								"safeX": 0,
								"safeY": 0,
								"stageFloorY": NaN,
								"minStageX": NaN,
								"maxStageX": NaN,
								"groundedFrames": 0,
								"deathStayX": 0,
								"deathStayY": 0,
								"revivalPlatX": NaN,
								"revivalPlatY": NaN,
								"chasing": false,
								"followDelay": 0,
								"waitingRevival": false,
								"revivalTicks": 0,
								"lastDmg": 0,
								"lastLives": -1,
								"lastOppLives": -1,
								"lastOwnerDead": false,
								"lastOppDeadCount": 0,
								"lastOwnerX": NaN,
								"lastOwnerY": NaN,
								"idleTicks": 0,
								"wasTaunt": false,
								"warpPhase": 0,
								"warpTicks": 0,
								"warpCooldown": 0,
								"vy": 0,
								"blockedTicks": 0,
								"fallTicks": 0
							};
							loadAnimationsFor(b);
							loadSoundsFor(b);
							playSoundRoleFor(b, "intro");
							m_buddies.push(b);
							trace("[roa_buddies] spawned p" + pid + " buddy=" + bid + " mode=" + b.mode + " scale=" + b.scale);
						};
					};
				};
				pid++;
			};
		}

		private function loadAnimationsFor(b:Object):void
		{
			var anims:Object = b.data.animations;
			var sheetCache:Object = {};
			var key:String;
			for (key in anims)
			{
				var anim:Object = anims[key];
				if (!anim || !anim.file)
				{
					continue;
				};
				var rel:String = String(anim.file);
				if (!sheetCache[rel])
				{
					sheetCache[rel] = [];
					loadStripFileFor(b, rel, sheetCache[rel]);
				};
				sheetCache[rel].push({"key": key, "anim": anim});
			};
		}

		private function loadStripFileFor(b:Object, relPath:String, consumers:Array):void
		{
			try
			{
				var f:File = (b.dir as File).resolvePath(relPath);
				if (!f.exists)
				{
					return;
				};
				var bytes:ByteArray = new ByteArray();
				var fs:FileStream = new FileStream();
				fs.open(f, FileMode.READ);
				fs.readBytes(bytes);
				fs.close();

				var loader:Loader = new Loader();
				loader.contentLoaderInfo.addEventListener(Event.COMPLETE, function(ev:Event):void
				{
					try
					{
						var bmp:Bitmap = loader.content as Bitmap;
						if (bmp && bmp.bitmapData)
						{
							var src:BitmapData = bmp.bitmapData;
							var i:int = 0;
							while (i < consumers.length)
							{
								var c:Object = consumers[i];
								i++;
								sliceAnimFramesFor(b, String(c.key), c.anim, src);
							};
						};
					}
					catch (sliceErr:*)
					{
					};
				});
				loader.loadBytes(bytes);
			}
			catch (err:*)
			{
			};
		}

		private function sliceAnimFramesFor(b:Object, key:String, anim:Object, src:BitmapData):void
		{
			var totalFrames:int = Math.max(1, int(anim.frames || 1));
			var fw:int = Math.max(1, int(anim.fw || (src.width / totalFrames)));
			var fh:int = Math.max(1, int(anim.fh || src.height));
			var startIdx:int = Math.max(0, int(anim.start || 0));
			var endIdx:int = Math.min(totalFrames, int(anim.end || totalFrames));
			if (endIdx <= startIdx)
			{
				endIdx = startIdx + 1;
			};
			var list:Array = [];
			var f:int = startIdx;
			while (f < endIdx)
			{
				var frameBd:BitmapData = new BitmapData(fw, fh, true, 0);
				frameBd.copyPixels(src, new Rectangle(f * fw, 0, fw, fh), new Point(0, 0));
				list.push(frameBd);
				f++;
			};
			b.frames[key] = list;
		}

		private function loadSoundsFor(b:Object):void
		{
			if (!b.data.sounds)
			{
				return;
			};
			var role:String;
			for (role in b.data.sounds)
			{
				try
				{
					var f:File = (b.dir as File).resolvePath(String(b.data.sounds[role]));
					if (f.exists)
					{
						var snd:Sound = new Sound();
						snd.load(new URLRequest(f.url));
						b.sounds[role] = snd;
					};
				}
				catch (err:*)
				{
				};
			};
		}

		private function hasGroundAt(sd:*, x:Number, y:Number):Boolean
		{
			try
			{
				if (!sd)
				{
					return false;
				};
				var list:*;
				var i:int;
				var p:*;
				if ("Terrains" in sd && sd.Terrains)
				{
					list = sd.Terrains;
					i = 0;
					while (i < list.length)
					{
						p = list[i++];
						if (!p)
						{
							continue;
						};
						if ("fallthrough" in p && p.fallthrough)
						{
							continue;
						};
						if (p.hitTestPoint(x, y, true))
						{
							return true;
						};
					};
				};
				if ("Platforms" in sd && sd.Platforms)
				{
					list = sd.Platforms;
					i = 0;
					while (i < list.length)
					{
						p = list[i++];
						if (!p)
						{
							continue;
						};
						if ("fallthrough" in p && p.fallthrough)
						{
							continue;
						};
						if (p.hitTestPoint(x, y, true))
						{
							return true;
						};
					};
				};
			}
			catch (gErr:*)
			{
			};
			return false;
		}

		private function findGroundY(sd:*, x:Number, refY:Number, maxUp:Number = 20, maxDown:Number = 28):Number
		{
			var probe:Number;
			if (hasGroundAt(sd, x, refY))
			{
				probe = refY - 2;
				while (probe >= refY - maxUp)
				{
					if (!hasGroundAt(sd, x, probe))
					{
						return hasGroundAt(sd, x, probe + 1) ? probe + 1 : probe + 2;
					};
					probe -= 2;
				};
				return NaN;
			};
			probe = refY + 2;
			while (probe <= refY + maxDown)
			{
				if (hasGroundAt(sd, x, probe))
				{
					return hasGroundAt(sd, x, probe - 1) ? probe - 1 : probe;
				};
				probe += 2;
			};
			return NaN;
		}

		private function pickSafeGroundTarget(sd:*, ownerMc:DisplayObject, facing:int, followDist:Number):Object
		{
			var candidates:Array = [
				ownerMc.x - facing * followDist,
				ownerMc.x + facing * followDist,
				ownerMc.x
			];
			var i:int = 0;
			while (i < candidates.length)
			{
				var cx:Number = Number(candidates[i++]);
				var gy:Number = findGroundY(sd, cx, ownerMc.y, 24, 36);
				if (!isNaN(gy))
				{
					return { "x": cx, "y": gy };
				};
			};
			return { "x": ownerMc.x, "y": ownerMc.y };
		}

		private function playSoundRoleFor(b:Object, role:String):void
		{
			try
			{
				var snd:Sound = b.sounds ? b.sounds[role] as Sound : null;
				if (snd)
				{
					snd.play();
				};
			}
			catch (err:*)
			{
			};
		}

		private function onCameraUpdate(ctx:* = null):void
		{
			if (!m_inMatch || !m_buddies || m_buddies.length == 0)
			{
				return;
			};
			var gc:* = EngineRefs.GameController;
			var sd:* = gc ? gc.stageData : null;
			if (!sd)
			{
				return;
			};
			var i:int = 0;
			while (i < m_buddies.length)
			{
				updateSingleBuddy(m_buddies[i], sd);
				i++;
			};
		}

		private function updateSingleBuddy(b:Object, sd:*):void
		{
			var owner:* = sd.getPlayerByID(int(b.pid));
			if (!owner || !("IsHuman" in owner) || !owner.IsHuman)
			{
				return;
			};
			var ownerMc:DisplayObject = ("getMC" in owner) ? owner.getMC() as DisplayObject : null;
			if (!ownerMc || !ownerMc.parent)
			{
				return;
			};
			var holder:MovieClip = b.holder as MovieClip;
			var bitmap:Bitmap = b.bitmap as Bitmap;
			if (holder.parent != ownerMc.parent)
			{
				var container:DisplayObjectContainer = ownerMc.parent as DisplayObjectContainer;
				if (container)
				{
					container.addChildAt(holder, 0);
				};
			};

			b.tick++;
			var ownerFacing:int = ownerMc.scaleX < 0 ? -1 : 1;
			if (ownerFacing != b.facing)
			{
				b.facing = ownerFacing;
				if (b.state == "idle" && b.mode != "background" && !b.waitingRevival)
				{
					b.state = "turn";
					b.stateTimer = 12;
				};
			};

			var clip:MovieClip = ownerMc as MovieClip;
			var label:String = (clip && clip.currentLabel) ? String(clip.currentLabel).toLowerCase() : "";
			var onGround:Boolean = true;
			try
			{
				if ("inAir" in owner)
				{
					onGround = !Boolean(owner.inAir());
				};
			}
			catch (airErr:*)
			{
			};
			if (!isNaN(b.lastOwnerY) && Math.abs(ownerMc.y - b.lastOwnerY) > 0.25)
			{
				onGround = false;
			};
			if (label.indexOf("jump") >= 0 || label.indexOf("fall") >= 0 || label.indexOf("air") >= 0 ||
				label.indexOf("hurt") >= 0 || label.indexOf("tumble") >= 0 || label.indexOf("knock") >= 0 ||
				label.indexOf("hit") >= 0 || label.indexOf("ledge") >= 0 || label.indexOf("hang") >= 0 ||
				label.indexOf("revive") >= 0 || label.indexOf("respawn") >= 0)
			{
				onGround = false;
			};

			if (onGround)
			{
				b.groundedFrames++;
			}
			else
			{
				b.groundedFrames = 0;
			};

			var curDmg:Number = ("getDamage" in owner) ? Number(owner.getDamage()) : 0;
			var curLives:int = ("getLives" in owner) ? int(owner.getLives()) : 1;
			var ownerDead:Boolean = false;
			var ownerRevival:Boolean = false;
			try
			{
				if ("Dead" in owner)
				{
					ownerDead = Boolean(owner["Dead"]);
				};
				if ("Revival" in owner)
				{
					ownerRevival = Boolean(owner["Revival"]);
				};
			}
			catch (revErr:*)
			{
			};
			var ownerJustDied:Boolean = (b.lastLives >= 0 && curLives < b.lastLives) || (ownerDead && !b.lastOwnerDead);
			if (ownerJustDied)
			{
				b.waitingRevival = true;
				b.revivalTicks = 0;
				b.chasing = false;
				b.followDelay = 0;
				b.warpPhase = 0;
				b.warpTicks = 0;
				b.holder.visible = true;
				b.holder.alpha = 1.0;
				b.deathStayX = b.posInit ? b.posX : b.safeX;
				b.deathStayY = b.posInit ? b.posY : b.safeY;
				b.revivalPlatX = NaN;
				b.revivalPlatY = NaN;
				b.state = "sad";
				b.stateTimer = 50;
				playSoundRoleFor(b, "sad");
			}
			else if (ownerRevival && !b.waitingRevival)
			{
				// Catch instant-respawn / Training mode revival platform immediately.
				b.waitingRevival = true;
				b.revivalTicks = 0;
				b.chasing = false;
				b.followDelay = 0;
				b.warpPhase = 0;
				b.warpTicks = 0;
				b.deathStayX = b.posInit ? b.posX : b.safeX;
				b.deathStayY = b.posInit ? b.posY : b.safeY;
			}
			else if (b.lastLives >= 0 && !ownerDead && !ownerRevival && curDmg - b.lastDmg >= 10)
			{
				b.state = "sad";
				b.stateTimer = 45;
				playSoundRoleFor(b, "sad");
			};
			b.lastDmg = curDmg;
			b.lastLives = curLives;
			b.lastOwnerDead = ownerDead;

			if (b.waitingRevival)
			{
				b.revivalTicks++;
				if (ownerRevival)
				{
					if (isNaN(b.revivalPlatX))
					{
						b.revivalPlatX = ownerMc.x;
						b.revivalPlatY = ownerMc.y;
					}
					else
					{
						b.revivalPlatY = Math.max(b.revivalPlatY, ownerMc.y);
					};
				};
				// Stay put on stage for the entire time the owner is dead or on the revival platform.
				if (!ownerDead && !ownerRevival && b.revivalTicks > 8)
				{
					b.waitingRevival = false;
					b.followDelay = 4;
				}
				else if (b.revivalTicks > 300)
				{
					b.waitingRevival = false;
					b.followDelay = 4;
				};
			};

			if (!b.waitingRevival && b.groundedFrames >= 2 && isNaN(b.stageFloorY))
			{
				b.stageFloorY = ownerMc.y;
			};

			if (!b.waitingRevival && b.groundedFrames >= 4 &&
				(isNaN(b.revivalPlatY) || Math.abs(ownerMc.y - b.revivalPlatY) > 25))
			{
				b.safeX = ownerMc.x;
				if (isNaN(b.minStageX))
				{
					b.minStageX = ownerMc.x - 140;
					b.maxStageX = ownerMc.x + 140;
				}
				else
				{
					b.minStageX = Math.min(b.minStageX, ownerMc.x);
					b.maxStageX = Math.max(b.maxStageX, ownerMc.x);
				};
				if (b.mode == "ground")
				{
					if (isNaN(b.stageFloorY) || Math.abs(ownerMc.y - b.stageFloorY) <= 120)
					{
						b.safeY = ownerMc.y;
					};
				}
				else
				{
					b.safeY = ownerMc.y;
				};
			}
			else if (!b.posInit)
			{
				b.safeX = ownerMc.x;
				b.safeY = ownerMc.y;
				b.minStageX = ownerMc.x - 140;
				b.maxStageX = ownerMc.x + 140;
			};

			if (label.indexOf("taunt") >= 0)
			{
				if (!b.wasTaunt)
				{
					b.state = "taunt";
					b.stateTimer = 60;
					playSoundRoleFor(b, "happy");
				};
				b.wasTaunt = true;
			}
			else
			{
				b.wasTaunt = false;
				if (label.indexOf("ledge") >= 0 || label.indexOf("hang") >= 0)
				{
					if (b.state == "idle" || b.state == "wait" || b.state == "ledge")
					{
						b.state = "ledge";
						b.stateTimer = 2;
					};
				};
			};

			var oppLives:int = 0;
			var oppDeadCount:int = 0;
			var chars:Array = sd.Characters as Array;
			if (chars)
			{
				var ci:int = 0;
				while (ci < chars.length)
				{
					var ch:* = chars[ci];
					ci++;
					if (ch && ch != owner)
					{
						if ("getLives" in ch)
						{
							oppLives += Math.max(0, int(ch.getLives()));
						};
						try
						{
							if (("Dead" in ch) && Boolean(ch["Dead"]))
							{
								oppDeadCount++;
							};
						}
						catch (odErr:*)
						{
						};
					};
				};
				var oppJustDied:Boolean = (b.lastOppLives >= 0 && oppLives < b.lastOppLives)
					|| (b.lastOppLives >= 0 && oppDeadCount > b.lastOppDeadCount);
				if (oppJustDied)
				{
					b.state = "happy";
					b.stateTimer = 60;
					playSoundRoleFor(b, "happy");
				};
				b.lastOppLives = oppLives;
				b.lastOppDeadCount = oppDeadCount;
			};

			if (isNaN(b.lastOwnerX) || Math.abs(ownerMc.x - b.lastOwnerX) > 1 || Math.abs(ownerMc.y - b.lastOwnerY) > 1)
			{
				b.idleTicks = 0;
			}
			else
			{
				b.idleTicks++;
			};
			b.lastOwnerX = ownerMc.x;
			b.lastOwnerY = ownerMc.y;

			var followDist:Number = Math.max(58, Math.min(90, ownerMc.width * 0.65));
			var targetX:Number;
			var targetY:Number;
			if (b.waitingRevival)
			{
				targetX = b.deathStayX;
				targetY = b.deathStayY;
			}
			else if (b.mode == "background")
			{
				targetX = ownerMc.x * 0.25;
				targetY = b.safeY - 115 + Math.sin(b.tick * 0.05) * 8;
				holder.alpha = 0.88;
			}
			else if (b.mode == "float")
			{
				var refY:Number = Math.min(b.safeY + 12, ownerMc.y);
				targetX = ownerMc.x - b.facing * followDist;
				targetY = refY - 34 + Math.sin(b.tick * 0.12) * 5;
				if (b.warpPhase == 0)
				{
					holder.alpha = 1.0;
				};
			}
			else
			{
				var desiredX:Number = ownerMc.x - b.facing * followDist;
				if (!isNaN(b.minStageX) && !isNaN(b.maxStageX))
				{
					desiredX = Math.max(b.minStageX, Math.min(b.maxStageX, desiredX));
				};
				targetX = desiredX;
				targetY = b.safeY;
				if (b.warpPhase == 0)
				{
					holder.alpha = 1.0;
				};
			};

			if (b.warpCooldown > 0)
			{
				b.warpCooldown--;
			};

			var movingStep:Boolean = false;
			if (!b.posInit)
			{
				if (b.mode == "ground")
				{
					var initSpot:Object = pickSafeGroundTarget(sd, ownerMc, b.facing, followDist);
					b.posX = Number(initSpot.x);
					b.posY = Number(initSpot.y);
				}
				else
				{
					b.posX = targetX;
					b.posY = targetY;
				};
				b.posInit = true;
			}
			else if (b.waitingRevival)
			{
				b.posX = b.deathStayX;
				b.posY = b.deathStayY;
				b.warpPhase = 0;
				b.warpTicks = 0;
				b.vy = 0;
				b.blockedTicks = 0;
				b.fallTicks = 0;
				holder.visible = true;
				holder.alpha = 1.0;
			}
			else if (b.warpPhase == 1)
			{
				b.warpTicks++;
				holder.alpha = Math.max(0, 1 - b.warpTicks * 0.35);
				if (b.warpTicks >= 3)
				{
					holder.visible = false;
				};
				if (b.warpTicks >= 10)
				{
					if (b.mode == "ground")
					{
						var warpSpot:Object = pickSafeGroundTarget(sd, ownerMc, b.facing, followDist);
						b.posX = Number(warpSpot.x);
						b.posY = Number(warpSpot.y);
					}
					else
					{
						b.posX = targetX;
						b.posY = targetY;
					};
					b.chasing = false;
					b.followDelay = 0;
					b.vy = 0;
					b.blockedTicks = 0;
					b.fallTicks = 0;
					b.warpPhase = 2;
					b.warpTicks = 0;
					holder.visible = true;
					holder.alpha = 0;
				};
			}
			else if (b.warpPhase == 2)
			{
				b.warpTicks++;
				holder.visible = true;
				holder.alpha = Math.min(1, b.warpTicks / 8);
				if (b.warpTicks >= 8)
				{
					holder.alpha = 1.0;
					b.warpPhase = 0;
					b.warpTicks = 0;
					b.warpCooldown = 45;
				};
			}
			else if (b.mode == "ground")
			{
				holder.visible = true;
				var curGy:Number = findGroundY(sd, b.posX, b.posY, 16, 20);
				if (isNaN(curGy))
				{
					b.vy = Math.min(10, Number(b.vy) + 0.9);
					b.posY += Number(b.vy);
					b.fallTicks++;
					var landGy:Number = findGroundY(sd, b.posX, b.posY, 4, Math.ceil(Number(b.vy)) + 6);
					if (!isNaN(landGy))
					{
						b.posY = landGy;
						b.vy = 0;
						b.fallTicks = 0;
					}
					else if (b.fallTicks >= 22 && onGround && b.groundedFrames >= 4 && b.warpCooldown <= 0)
					{
						b.warpPhase = 1;
						b.warpTicks = 0;
						b.chasing = false;
						b.followDelay = 0;
						b.vy = 0;
						b.fallTicks = 0;
					};
				}
				else
				{
					b.posY = curGy;
					b.vy = 0;
					b.fallTicks = 0;
					var gdx:Number = targetX - b.posX;
					var gdy:Number = targetY - b.posY;
					var gdist:Number = Math.sqrt(gdx * gdx + gdy * gdy);
					if (onGround && b.groundedFrames >= 4 && b.warpCooldown <= 0 &&
						(gdist > 280 || (b.blockedTicks >= 20 && gdist > 90)))
					{
						b.warpPhase = 1;
						b.warpTicks = 0;
						b.chasing = false;
						b.followDelay = 0;
						b.blockedTicks = 0;
					}
					else
					{
						if (!b.chasing)
						{
							if (Math.abs(gdx) > 42 || Math.abs(gdy) > 42)
							{
								b.followDelay++;
								if (b.followDelay >= 7)
								{
									b.chasing = true;
								};
							}
							else
							{
								b.followDelay = 0;
							};
						};
						if (b.chasing)
						{
							var gMaxSpeed:Number = 3.8;
							var stepX:Number = Math.abs(gdx) <= gMaxSpeed ? gdx : (gdx > 0 ? gMaxSpeed : -gMaxSpeed);
							if (Math.abs(stepX) < 0.25)
							{
								b.chasing = false;
								b.followDelay = 0;
								b.blockedTicks = 0;
							}
							else
							{
								var nextX:Number = b.posX + stepX;
								var nextGy:Number = findGroundY(sd, nextX, b.posY, 20, 28);
								if (!isNaN(nextGy))
								{
									b.posX = nextX;
									b.posY = nextGy;
									b.blockedTicks = 0;
									movingStep = Math.abs(stepX) > 0.5;
									if (Math.abs(targetX - b.posX) <= gMaxSpeed)
									{
										b.chasing = false;
										b.followDelay = 0;
									};
								}
								else
								{
									b.blockedTicks++;
									movingStep = false;
								};
							};
						}
						else
						{
							b.blockedTicks = 0;
						};
					};
				};
			}
			else
			{
				holder.visible = true;
				var dx:Number = targetX - b.posX;
				var dy:Number = targetY - b.posY;
				var dist:Number = Math.sqrt(dx * dx + dy * dy);
				if (b.mode != "background" && onGround && b.groundedFrames >= 4 && b.warpCooldown <= 0 && dist > 280)
				{
					b.warpPhase = 1;
					b.warpTicks = 0;
					b.chasing = false;
					b.followDelay = 0;
				}
				else
				{
					if (!b.chasing)
					{
						if (Math.abs(dx) > 42 || Math.abs(dy) > 42)
						{
							b.followDelay++;
							if (b.followDelay >= 7)
							{
								b.chasing = true;
							};
						}
						else
						{
							b.followDelay = 0;
						};
					};
					if (b.chasing)
					{
						var maxSpeed:Number = 4.2;
						if (dist <= maxSpeed)
						{
							b.posX = targetX;
							b.posY = targetY;
							b.chasing = false;
							b.followDelay = 0;
						}
						else
						{
							b.posX += (dx / dist) * maxSpeed;
							b.posY += (dy / dist) * maxSpeed;
							movingStep = Math.abs(dx) > 1.0;
						};
					}
					else
					{
						b.posY += (targetY - b.posY) * 0.10;
					};
				};
			};

			holder.x = b.posX;
			holder.y = b.posY;
			holder.scaleX = (b.mode == "background" ? 1 : b.facing) * Number(b.scale);
			holder.scaleY = Number(b.scale);

			if (b.stateTimer > 0)
			{
				b.stateTimer--;
				if (b.stateTimer <= 0)
				{
					b.state = "idle";
				};
			};

			var animKey:String = String(b.state);
			if (animKey == "idle")
			{
				if ((b.chasing || movingStep) && b.frames["run"] && (b.frames["run"] as Array).length > 0)
				{
					animKey = "run";
				}
				else if (b.idleTicks >= 180 && b.frames["wait"] && (b.frames["wait"] as Array).length > 0)
				{
					animKey = "wait";
				};
			};

			var frames:Array = b.frames[animKey] as Array;
			if (!frames || frames.length == 0)
			{
				frames = b.frames["idle"] as Array;
			};
			if (frames && frames.length > 0)
			{
				var animCfg:Object = b.data.animations[animKey] || b.data.animations["idle"];
				var ticksPerFrame:int = (animCfg && animCfg.ticks) ? Math.max(1, int(animCfg.ticks)) : 5;
				var frameIdx:int = int(b.tick / ticksPerFrame) % frames.length;
				var bd:BitmapData = frames[frameIdx] as BitmapData;
				if (bd && bitmap.bitmapData != bd)
				{
					var ox:Number = (animCfg && animCfg.hasOwnProperty("ox")) ? Number(animCfg.ox) : (bd.width * 0.5);
					var oy:Number = (animCfg && animCfg.hasOwnProperty("oy")) ? Number(animCfg.oy) : bd.height;
					bitmap.bitmapData = bd;
					bitmap.x = -ox;
					bitmap.y = -oy;
				};
			};
		}

		private function onMatchEnd(ctx:* = null):void
		{
			cleanupBuddies();
		}

		private function readBuddyDisplayName(id:String):String
		{
			if (!id || id == "none")
			{
				return "None";
			};
			try
			{
				var f:File = File.applicationDirectory.resolvePath("expansions/buddies/" + id + "/buddy.json");
				if (f.exists)
				{
					var obj:Object = JsonFile.read(f);
					if (obj && obj.name)
					{
						return String(obj.name);
					};
				};
			}
			catch (err:*)
			{
			};
			return id;
		}

		private function openPicker(pid:int):void
		{
			probeUiFont();
			var hostParent:DisplayObjectContainer = null;
			var panelW:Number = 148;
			var panelH:Number = 148;
			var px:Number = 0;
			var py:Number = 0;

			if (m_cssMenu)
			{
				try
				{
					var boxes:* = m_cssMenu["CharSelectionBoxes"];
					if (boxes && int(boxes["length"]) >= pid)
					{
						var box:DisplayObjectContainer = boxes[pid - 1] as DisplayObjectContainer;
						if (box)
						{
							hostParent = box;
							var ox:Number = m_hudBoxOrigin[pid] ? Number(m_hudBoxOrigin[pid].x) : box.getBounds(box).left;
							var oy:Number = m_hudBoxOrigin[pid] ? Number(m_hudBoxOrigin[pid].y) : box.getBounds(box).top;
							var ow:Number = m_hudBoxOrigin[pid] ? Number(m_hudBoxOrigin[pid].w) : box.getBounds(box).width;
							px = ox + PICKER_OFF_X;
							py = oy + PICKER_OFF_Y;
							panelW = Math.min(152, Math.max(138, ow - 4));
							panelH = 148;
						};
					};
				}
				catch (boxErr:*)
				{
				};
			};

			if (!hostParent)
			{
				var st:* = m_host ? m_host.stage : null;
				if (!st)
				{
					return;
				};
				hostParent = st as DisplayObjectContainer;
				panelW = 160;
				panelH = 152;
				px = Math.round((st.stageWidth - panelW) * 0.5);
				py = Math.round((st.stageHeight - panelH) * 0.5);
			};

			closePicker();
			m_pickerPid = pid;
			m_pickerAccent = uint(PLAYER_COLORS[(pid - 1) % PLAYER_COLORS.length]);
			m_prevLeft = true;
			m_prevRight = true;
			m_prevUp = true;
			m_prevDown = true;
			m_prevOk = true;
			m_prevCancel = true;

			var installed:Array = listInstalledBuddies();
			m_pickerItems = [{"id": "none", "name": "None"}];
			var cur:String = readBuddyForPlayer(pid);
			m_pickerSel = 0;
			var i:int = 0;
			while (i < installed.length)
			{
				var bid:String = String(installed[i]);
				i++;
				if (bid == cur)
				{
					m_pickerSel = m_pickerItems.length;
				};
				m_pickerItems.push({"id": bid, "name": readBuddyDisplayName(bid)});
			};
			m_pickerPage = int(m_pickerSel / GRID_PER_PAGE);

			m_pickerOverlay = new Sprite();
			m_pickerOverlay.x = px;
			m_pickerOverlay.y = py;

			m_pickerOverlay.graphics.lineStyle(2, m_pickerAccent, 1.0);
			m_pickerOverlay.graphics.beginFill(0x0D1018, 0.96);
			m_pickerOverlay.graphics.drawRoundRect(0, 0, panelW, panelH, 8, 8);
			m_pickerOverlay.graphics.endFill();

			var padX:Number = 8;
			var padTop:Number = 6;
			var gap:Number = 5;
			var footerH:Number = 34;
			var dotsH:Number = 10;
			var gridW:Number = panelW - padX * 2;
			var gridH:Number = panelH - padTop - footerH - dotsH - 4;
			m_pickerTileW = Math.floor((gridW - gap * (GRID_COLS - 1)) / GRID_COLS);
			m_pickerTileH = Math.floor((gridH - gap * (GRID_ROWS - 1)) / GRID_ROWS);
			var startX:Number = Math.round((panelW - (m_pickerTileW * GRID_COLS + gap * (GRID_COLS - 1))) * 0.5);

			m_pickerTiles = [];
			var ti:int = 0;
			while (ti < GRID_PER_PAGE)
			{
				var col:int = ti % GRID_COLS;
				var row:int = int(ti / GRID_COLS);
				var tile:Sprite = new Sprite();
				tile.x = startX + col * (m_pickerTileW + gap);
				tile.y = padTop + row * (m_pickerTileH + gap);
				tile.mouseEnabled = true;
				tile.mouseChildren = false;
				tile.buttonMode = true;
				tile.useHandCursor = true;
				(function(slotIndex:int):void
				{
					tile.addEventListener(MouseEvent.MOUSE_OVER, function(ev:MouseEvent):void
					{
						var idx:int = m_pickerPage * GRID_PER_PAGE + slotIndex;
						if (m_pickerItems && idx >= 0 && idx < m_pickerItems.length && m_pickerSel != idx)
						{
							m_pickerSel = idx;
							renderPickerGrid();
						};
					});
					tile.addEventListener(MouseEvent.CLICK, function(ev:MouseEvent):void
					{
						ev.stopImmediatePropagation();
						var idx:int = m_pickerPage * GRID_PER_PAGE + slotIndex;
						if (m_pickerItems && idx >= 0 && idx < m_pickerItems.length)
						{
							m_pickerSel = idx;
							selectPickerIndex(idx);
						};
					});
				})(ti);

				var iconBmp:Bitmap = new Bitmap(null, PixelSnapping.AUTO, false);
				tile.addChild(iconBmp);

				var ownerTf:TextField = new TextField();
				ownerTf.defaultTextFormat = new TextFormat(m_uiFontName, 8, 0xFFFFFF, true);
				ownerTf.embedFonts = m_uiFontEmbed;
				ownerTf.autoSize = TextFieldAutoSize.LEFT;
				ownerTf.background = true;
				ownerTf.backgroundColor = 0x111111;
				ownerTf.selectable = false;
				ownerTf.visible = false;
				ownerTf.x = 2;
				ownerTf.y = 2;
				tile.addChild(ownerTf);

				m_pickerOverlay.addChild(tile);
				m_pickerTiles.push({"sp": tile, "icon": iconBmp, "owner": ownerTf});
				ti++;
			};

			m_pickerDots = new Sprite();
			m_pickerDots.y = padTop + GRID_ROWS * (m_pickerTileH + gap) + 3;
			m_pickerOverlay.addChild(m_pickerDots);

			m_pickerNameBarY = panelH - footerH + 2;
			m_pickerOverlay.graphics.lineStyle(0);
			m_pickerOverlay.graphics.beginFill(m_pickerAccent, 0.92);
			m_pickerOverlay.graphics.drawRoundRect(2, m_pickerNameBarY - 2, panelW - 4, footerH - 2, 6, 6);
			m_pickerOverlay.graphics.endFill();

			m_pickerNameMaxW = panelW - 68;
			m_pickerOverlay.graphics.beginFill(0x0B0D14, 0.95);
			m_pickerOverlay.graphics.drawRoundRect(5, m_pickerNameBarY + 1, 26, 26, 4, 4);
			m_pickerOverlay.graphics.drawRoundRect(34, m_pickerNameBarY + 1, m_pickerNameMaxW, 26, 4, 4);
			m_pickerOverlay.graphics.endFill();

			m_pickerPreviewBmp = new Bitmap(null, PixelSnapping.AUTO, false);
			m_pickerOverlay.addChild(m_pickerPreviewBmp);

			m_pickerNameTf = new TextField();
			m_pickerNameTf.embedFonts = m_uiFontEmbed;
			m_pickerNameTf.width = m_pickerNameMaxW - 4;
			m_pickerNameTf.height = 20;
			m_pickerNameTf.x = 36;
			m_pickerNameTf.y = m_pickerNameBarY + 6;
			m_pickerNameTf.selectable = false;
			m_pickerOverlay.addChild(m_pickerNameTf);

			var backBtn:Sprite = new Sprite();
			backBtn.buttonMode = true;
			backBtn.useHandCursor = true;
			backBtn.mouseChildren = false;
			backBtn.x = panelW - 28;
			backBtn.y = m_pickerNameBarY + 2;
			backBtn.graphics.lineStyle(1.5, 0xFFFFFF, 0.9);
			backBtn.graphics.beginFill(0x9E1E28, 0.95);
			backBtn.graphics.drawRoundRect(0, 0, 23, 23, 4, 4);
			backBtn.graphics.endFill();
			backBtn.graphics.lineStyle(2.0, 0xFFFFFF, 1.0);
			backBtn.graphics.moveTo(6, 6);
			backBtn.graphics.lineTo(17, 17);
			backBtn.graphics.moveTo(17, 6);
			backBtn.graphics.lineTo(6, 17);
			backBtn.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { closePicker(); });
			m_pickerOverlay.addChild(backBtn);

			m_pickerOverlay.addEventListener(MouseEvent.MOUSE_WHEEL, function(ev:MouseEvent):void
			{
				if (!m_pickerItems || m_pickerItems.length <= GRID_PER_PAGE)
				{
					return;
				};
				var totalPages:int = Math.ceil(m_pickerItems.length / GRID_PER_PAGE);
				var nextPage:int = m_pickerPage + (ev.delta < 0 ? 1 : -1);
				if (nextPage < 0) nextPage = totalPages - 1;
				if (nextPage >= totalPages) nextPage = 0;
				m_pickerSel = Math.min(nextPage * GRID_PER_PAGE, m_pickerItems.length - 1);
				renderPickerGrid();
			});
			hostParent.addChild(m_pickerOverlay);
			renderPickerGrid();
		}

		private function loadBuddyIconScaled(id:String, targetBmp:Bitmap, boxSize:Number, padX:Number, padY:Number):void
		{
			if (!id || id == "none")
			{
				targetBmp.bitmapData = null;
				return;
			};
			if (m_iconCache[id] is BitmapData)
			{
				applyIconBitmap(targetBmp, m_iconCache[id] as BitmapData, boxSize, padX, padY);
				return;
			};
			targetBmp.bitmapData = null;
			try
			{
				var bDir:File = File.applicationDirectory.resolvePath("expansions/buddies/" + id);
				var f:File = bDir.resolvePath("icon.png");
				if (!f.exists)
				{
					f = bDir.resolvePath("preview.png");
				};
				if (!f.exists)
				{
					return;
				};
				var bytes:ByteArray = new ByteArray();
				var fs:FileStream = new FileStream();
				fs.open(f, FileMode.READ);
				fs.readBytes(bytes);
				fs.close();

				var loader:Loader = new Loader();
				loader.contentLoaderInfo.addEventListener(Event.COMPLETE, function(ev:Event):void
				{
					try
					{
						var bmp:Bitmap = loader.content as Bitmap;
						if (bmp && bmp.bitmapData)
						{
							m_iconCache[id] = bmp.bitmapData;
							applyIconBitmap(targetBmp, bmp.bitmapData, boxSize, padX, padY);
						};
					}
					catch (err:*)
					{
					};
				});
				loader.loadBytes(bytes);
			}
			catch (err:*)
			{
			};
		}

		private function applyIconBitmap(targetBmp:Bitmap, bd:BitmapData, boxSize:Number, padX:Number, padY:Number):void
		{
			if (!targetBmp || !bd)
			{
				return;
			};
			targetBmp.bitmapData = bd;
			var s:Number = Math.min(boxSize / Math.max(1, bd.width), boxSize / Math.max(1, bd.height));
			targetBmp.scaleX = s;
			targetBmp.scaleY = s;
			targetBmp.x = padX + (boxSize - bd.width * s) * 0.5;
			targetBmp.y = padY + (boxSize - bd.height * s) * 0.5;
		}

		private function fitPickerName(textVal:String):void
		{
			if (!m_pickerNameTf)
			{
				return;
			};
			m_pickerNameTf.width = m_pickerNameMaxW - 2;
			var maxW:Number = m_pickerNameTf.width;
			var sz:int = 11;
			while (sz >= 7)
			{
				var fmt:TextFormat = new TextFormat(m_uiFontName, sz, 0xFFFFFF, true);
				m_pickerNameTf.defaultTextFormat = fmt;
				m_pickerNameTf.setTextFormat(fmt);
				m_pickerNameTf.text = textVal;
				if (m_pickerNameTf.textWidth + 8 <= maxW)
				{
					break;
				};
				sz--;
			};
			m_pickerNameTf.y = m_pickerNameBarY + Math.max(2, (26 - (m_pickerNameTf.textHeight + 4)) * 0.5);
		}

		private function renderPickerGrid():void
		{
			if (!m_pickerTiles || !m_pickerItems)
			{
				return;
			};
			m_pickerPage = int(m_pickerSel / GRID_PER_PAGE);
			var totalPages:int = Math.max(1, Math.ceil(m_pickerItems.length / GRID_PER_PAGE));
			var start:int = m_pickerPage * GRID_PER_PAGE;
			var active:String = readBuddyForPlayer(m_pickerPid);
			var iconFit:Number = Math.min(m_pickerTileW, m_pickerTileH) - 6;

			var ti:int = 0;
			while (ti < m_pickerTiles.length)
			{
				var cell:Object = m_pickerTiles[ti];
				var sp:Sprite = cell.sp as Sprite;
				var iconBmp:Bitmap = cell.icon as Bitmap;
				var ownerTf:TextField = cell.owner as TextField;
				var idx:int = start + ti;
				if (idx < m_pickerItems.length)
				{
					var item:Object = m_pickerItems[idx];
					var id:String = String(item.id);
					var isSel:Boolean = (idx == m_pickerSel);
					var isCur:Boolean = (id == active);
					var takenBy:int = buddyOwnerPid(id, m_pickerPid);
					sp.visible = true;
					sp.alpha = takenBy > 0 ? 0.35 : 1.0;
					sp.graphics.clear();

					if (isSel)
					{
						sp.graphics.lineStyle(2, 0xFFFFFF, 1.0);
						sp.graphics.beginFill(m_pickerAccent, 0.45);
					}
					else if (isCur)
					{
						sp.graphics.lineStyle(1.5, m_pickerAccent, 0.95);
						sp.graphics.beginFill(0x282E42, 0.92);
					}
					else
					{
						sp.graphics.lineStyle(1, 0x3C4257, 0.7);
						sp.graphics.beginFill(0x1E2230, 0.9);
					};
					sp.graphics.drawRoundRect(0, 0, m_pickerTileW, m_pickerTileH, 5, 5);
					sp.graphics.endFill();

					if (id == "none")
					{
						iconBmp.bitmapData = null;
						var cx:Number = m_pickerTileW * 0.5;
						var cy:Number = m_pickerTileH * 0.5;
						sp.graphics.lineStyle(1.5, 0x9FA5B5, 0.9);
						sp.graphics.beginFill(0x6C707D, 0.9);
						sp.graphics.drawCircle(cx, cy, Math.min(10, iconFit * 0.35));
						sp.graphics.endFill();
						sp.graphics.lineStyle(2, 0xFFFFFF, 1.0);
						sp.graphics.moveTo(cx, cy - 5);
						sp.graphics.lineTo(cx, cy + 5);
						sp.graphics.moveTo(cx - 5, cy);
						sp.graphics.lineTo(cx + 5, cy);
					}
					else
					{
						loadBuddyIconScaled(id, iconBmp, iconFit, (m_pickerTileW - iconFit) * 0.5, (m_pickerTileH - iconFit) * 0.5);
					};

					if (takenBy > 0)
					{
						ownerTf.text = "P" + takenBy;
						ownerTf.visible = true;
					}
					else
					{
						ownerTf.visible = false;
					};
				}
				else
				{
					sp.visible = false;
				};
				ti++;
			};

			if (m_pickerDots)
			{
				m_pickerDots.graphics.clear();
				var dotGap:Number = 8;
				var dotsW:Number = totalPages * dotGap - 4;
				var dx0:Number = (m_pickerOverlay.width - dotsW) * 0.5;
				var p:int = 0;
				while (p < totalPages)
				{
					m_pickerDots.graphics.beginFill(p == m_pickerPage ? 0xFFFFFF : 0x555B70, 1.0);
					m_pickerDots.graphics.drawRect(dx0 + p * dotGap, 0, 4, 4);
					m_pickerDots.graphics.endFill();
					p++;
				};
			};

			var selItem:Object = m_pickerItems[m_pickerSel];
			var selId:String = String(selItem.id);
			var selName:String = String(selItem.name).toUpperCase();
			var takenPid:int = buddyOwnerPid(selId, m_pickerPid);
			if (takenPid > 0)
			{
				selName = selName + " (P" + takenPid + ")";
			};
			fitPickerName(selName);
			if (m_pickerPreviewBmp)
			{
				loadBuddyIconScaled(selId, m_pickerPreviewBmp, 22, 7, m_pickerNameBarY + 3);
			};
		}

		private function selectPickerIndex(idx:int):void
		{
			if (!m_pickerItems || idx < 0 || idx >= m_pickerItems.length)
			{
				return;
			};
			var id:String = String(m_pickerItems[idx].id);
			if (id != "none" && buddyOwnerPid(id, m_pickerPid) > 0)
			{
				return;
			};
			writeBuddyForPlayer(m_pickerPid, id);
			m_hudLastId[m_pickerPid] = null;
			refreshCssHudButtons();
			registerMenu();
			closePicker();
		}

		private function closePicker():void
		{
			if (m_pickerOverlay && m_pickerOverlay.parent)
			{
				m_pickerOverlay.parent.removeChild(m_pickerOverlay);
			};
			m_pickerOverlay = null;
			m_pickerTiles = null;
			m_pickerDots = null;
			m_pickerPreviewBmp = null;
			m_pickerNameTf = null;
			m_pickerPid = 0;
		}

		private function cleanupBuddies():void
		{
			m_inMatch = false;
			var i:int = 0;
			while (m_buddies && i < m_buddies.length)
			{
				var b:Object = m_buddies[i];
				i++;
				if (b.holder && b.holder.parent)
				{
					try { b.holder.parent.removeChild(b.holder); } catch (err:*) {};
				};
				if (b.frames)
				{
					var k:String;
					for (k in b.frames)
					{
						var arr:Array = b.frames[k] as Array;
						var fi:int = 0;
						while (arr && fi < arr.length)
						{
							var bd:BitmapData = arr[fi] as BitmapData;
							fi++;
							if (bd)
							{
								try { bd.dispose(); } catch (dErr:*) {};
							};
						};
					};
				};
			};
			m_buddies = [];
		}
	}
}
