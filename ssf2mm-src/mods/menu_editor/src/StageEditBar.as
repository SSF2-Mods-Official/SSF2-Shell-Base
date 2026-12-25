package
{
	import flash.display.DisplayObject;
	import flash.display.DisplayObjectContainer;
	import flash.display.Sprite;
	import flash.events.MouseEvent;
	import flash.filters.GlowFilter;
	import flash.utils.Dictionary;

	import ssf2mm.shared.LucideIcons;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;

	/**
	 * The Stage Select edit bar: the Edit and BG buttons on the menu, the bottom Sort / Remove /
	 * Add / Page / Restore / Confirm row, and the edit mode those buttons switch.
	 */
	public class StageEditBar
	{
		private static const BAR_W:int = 94;
		private static const BAR_H:int = 22;
		private static const ARROW_W:int = 29;
		private static const LEFT_X:int = 12;
		private static const FILL:uint = 0x000000;
		private static const LINE:uint = 0x000000;
		private static const TEXT:uint = 0xB0B0B0;
		private static const HOVER_FILL:uint = 0xFFCC00;
		private static const HOVER_TEXT:uint = 0x000000;

		private var mod:StageEditorMod;
		private var m_box:Dictionary;
		private var m_nudgeX:Number;
		private var m_nudgeY:Number;
		private var m_sure:Sprite;

		public function StageEditBar(owner:StageEditorMod)
		{
			mod = owner;
			m_box = new Dictionary(true);
			m_nudgeX = -292;
			m_nudgeY = 2;
		}

		internal function attachEditButton(menu:*):void
		{
			var sub:*;
			detachEditButton();
			sub = mod.m_layout.resolveSubMenu(menu);
			if (!sub)
			{
				return;
			};
			mod.m_pageBtn = makeBarButton("NEXT PAGE", onPageButtonClick);
			mod.m_addBtn = makeBarButton("ADD", onAddButtonClick);
			mod.m_restoreBtn = makeBarButton("RESTORE", onRestoreClick);
			mod.m_sortBtn = makeBarButton("SORT", onSortButtonClick);
			mod.m_removeBtn = makeBarButton("REMOVE", onRemoveButtonClick);
			mod.m_confirmBtn = makeBarButton("CONFIRM", onConfirmClick);
			mod.m_removeAllBtn = makeBarButton("REMOVE ALL", onRemoveAllClick);
			mod.m_editBtn = makeBarButton("EDIT STAGES", onEditButtonClick);
			mod.m_backBtn = makeBarButton("BACK", onBackClick);
			mod.m_pagePrev = makeMiniButton("", ARROW_W, onPagePrev);
			mod.m_pagePrev.name = "pagePrev";
			mod.m_pageNext = makeMiniButton("", ARROW_W, onPageNext);
			mod.m_pageNext.name = "pageNext";
			mod.m_pageLabel = pageLabel();
			mod.m_bgBtn = makeBarButton("SET STAGE BG", onBgButtonClick, 108);
			mod.m_spaceBtn = makeBarButton("SPACE BG", onSpaceButtonClick);
			mod.m_mediaBtn = makeBarButton("MEDIA", onMediaButtonClick, 76);
			mod.m_bgModePill = makeBarButton("CAM BG", onBgModePillClick, BAR_W * 2 + 6);
			mod.m_bgModePill.name = "bgModePill";
			try
			{
				sub.addChild(mod.m_pageBtn);
				sub.addChild(mod.m_addBtn);
				sub.addChild(mod.m_restoreBtn);
				sub.addChild(mod.m_sortBtn);
				sub.addChild(mod.m_removeBtn);
				sub.addChild(mod.m_confirmBtn);
				sub.addChild(mod.m_removeAllBtn);
				sub.addChild(mod.m_editBtn);
				sub.addChild(mod.m_backBtn);
				sub.addChild(mod.m_pagePrev);
				sub.addChild(mod.m_pageLabel);
				sub.addChild(mod.m_pageNext);
				sub.addChild(mod.m_bgBtn);
				sub.addChild(mod.m_spaceBtn);
				sub.addChild(mod.m_mediaBtn);
				sub.addChild(mod.m_bgModePill);
			}
			catch (addErr:*)
			{
				detachEditButton();
				return;
			};
			layoutBottomButtons();
			mod.m_layout.hookSssHandClip(mod.m_pageBtn);
			mod.m_layout.hookSssHandClip(mod.m_addBtn);
			mod.m_layout.hookSssHandClip(mod.m_restoreBtn);
			mod.m_layout.hookSssHandClip(mod.m_sortBtn);
			mod.m_layout.hookSssHandClip(mod.m_removeBtn);
			mod.m_layout.hookSssHandClip(mod.m_confirmBtn);
			mod.m_layout.hookSssHandClip(mod.m_removeAllBtn);
			mod.m_layout.hookSssHandClip(mod.m_editBtn);
			mod.m_layout.hookSssHandClip(mod.m_backBtn);
			mod.m_layout.hookSssHandClip(mod.m_pagePrev);
			mod.m_layout.hookSssHandClip(mod.m_pageNext);
			mod.m_layout.hookSssHandClip(mod.m_bgBtn);
			mod.m_layout.hookSssHandClip(mod.m_spaceBtn);
			mod.m_layout.hookSssHandClip(mod.m_mediaBtn);
			mod.m_layout.hookSssHandClip(mod.m_bgModePill);
		}

		internal function makeBarButton(label:String, click:Function, w:int = 0):Sprite
		{
			if (w <= 0)
			{
				w = BAR_W;
			};
			return (hoverable(paint(EditBar.button(label, click, w, BAR_H, FILL, LINE, 1, 1, 12, 5), false, w, BAR_H)));
		}

		internal function makeMiniButton(label:String, w:int, click:Function):Sprite
		{
			return (hoverable(paint(EditBar.button(label, click, w, BAR_H, FILL, LINE, 1, 1, 14, 3), false, w, BAR_H)));
		}

		private function paint(btn:Sprite, hot:Boolean, boxW:Number = NaN, boxH:Number = NaN):Sprite
		{
			var tf:TextField;
			var w:Number;
			var h:Number;
			var color:uint;
			if (!btn || btn.name == "modePill" || btn.name == "bgModePill")
			{
				return (btn);
			};
			if (!isNaN(boxW))
			{
				m_box[btn] = {"w": boxW, "h": boxH};
			};
			w = m_box[btn] ? Number(m_box[btn].w) : BAR_W;
			h = m_box[btn] ? Number(m_box[btn].h) : BAR_H;
			color = hot ? HOVER_TEXT : TEXT;
			btn.graphics.clear();
			btn.graphics.beginFill(hot ? HOVER_FILL : FILL, 1);
			btn.graphics.lineStyle(1, LINE, 1);
			btn.graphics.drawRoundRect(0, 0, w, h, 6, 6);
			btn.graphics.endFill();
			tf = btn.getChildByName("label") as TextField;
			if (tf)
			{
				tf.defaultTextFormat = new TextFormat("_sans", tf.defaultTextFormat.size, color, true);
				tf.setTextFormat(tf.defaultTextFormat);
				tf.x = int((w - tf.width) * 0.5);
				tf.y = int((h - tf.height) * 0.5);
			};
			if (btn.name == "pagePrev" || btn.name == "pageNext")
			{
				drawArrow(btn, btn.name == "pageNext", color);
			};
			return (btn);
		}

		private function hoverable(btn:Sprite):Sprite
		{
			btn.addEventListener(MouseEvent.MOUSE_OVER, onBarButtonOver);
			btn.addEventListener(MouseEvent.MOUSE_OUT, onBarButtonOut);
			return (btn);
		}

		private function bottomSlotX(fromRight:int):Number
		{
			var size:Object;
			size = mod.m_layout.gameSize();
			return (size.w * 0.5 - 18 - (fromRight + 1) * BAR_W - fromRight * 6);
		}

		internal function layoutBottomButtons():void
		{
			var y:Number;
			var clusterY:Number;
			y = mod.m_layout.gameSize().h * 0.5 - 36;
			clusterY = y + m_nudgeY;
			if (mod.m_editBtn)
			{
				mod.m_editBtn.visible = false;
			};
			if (mod.m_backBtn && !mod.m_menuBg)
			{
				mod.m_backBtn.x = bottomSlotX(1);
				mod.m_backBtn.y = y;
				mod.m_backBtn.visible = mod.m_editing;
				mod.m_layout.hookSssHandClip(mod.m_backBtn);
			};
			if (mod.m_bgBtn)
			{
				mod.m_bgBtn.x = leftClusterX();
				mod.m_bgBtn.y = clusterY;
				mod.m_bgBtn.visible = !mod.m_editing && !mod.m_menuBg;
				mod.m_bgBtn.alpha = 1;
				EditBar.setLabel(mod.m_bgBtn, mod.m_bgPicking ? "CANCEL BG" : "SET STAGE BG");
				paint(mod.m_bgBtn, false);
			};
			if (mod.m_spaceBtn)
			{
				mod.m_spaceBtn.x = leftClusterX() + 108 + 8;
				mod.m_spaceBtn.y = clusterY;
				mod.m_spaceBtn.visible = !mod.m_editing && mod.m_bgPicking;
				mod.m_spaceBtn.alpha = 1;
				paint(mod.m_spaceBtn, false);
			};
			if (mod.m_mediaBtn)
			{
				mod.m_mediaBtn.x = (mod.m_spaceBtn ? mod.m_spaceBtn.x + BAR_W + 8 : leftClusterX() + 108 + 8);
				mod.m_mediaBtn.y = clusterY;
				mod.m_mediaBtn.visible = !mod.m_editing && mod.m_bgPicking;
				mod.m_mediaBtn.alpha = 1;
				paint(mod.m_mediaBtn, false);
			};
			placeMenuBgButtons(clusterY);
			if (mod.m_bgModePill)
			{
				var showPill:Boolean = !mod.m_editing && (mod.m_bgPicking || mod.m_menuBg);
				mod.m_bgModePill.visible = showPill;
				if (showPill)
				{
					mod.m_bgModePill.y = clusterY;
					mod.m_bgModePill.x = mod.m_menuBg
						? (mod.m_defaultBtn ? mod.m_defaultBtn.x + BAR_W + 8 : leftClusterX() + 260)
						: (mod.m_mediaBtn ? mod.m_mediaBtn.x + 76 + 8 : leftClusterX() + 260);
					EditBar.paintPillCustom(mod.m_bgModePill, isFullStageBgMode(), BAR_W * 2 + 6, BAR_H, "CAM BG", "FULL STAGE");
				};
			};
			layoutPageArrows(clusterY);
			if (mod.m_sortBtn)
			{
				mod.m_sortBtn.name = "modePill";
				mod.m_sortBtn.x = bottomSlotX(3);
				mod.m_sortBtn.y = y;
				mod.m_sortBtn.visible = mod.m_editing;
				EditBar.paintPill(mod.m_sortBtn, mod.m_mode == StageEditorMod.MODE_REMOVE, BAR_W * 2 + 6, BAR_H);
			};
			if (mod.m_removeBtn)
			{
				mod.m_removeBtn.visible = false;
			};
			if (mod.m_restoreBtn)
			{
				mod.m_restoreBtn.x = bottomSlotX(4);
				mod.m_restoreBtn.y = y;
				mod.m_restoreBtn.visible = mod.m_editing && mod.m_mode != StageEditorMod.MODE_REMOVE;
				mod.m_restoreBtn.alpha = 1;
			};
			if (mod.m_removeAllBtn)
			{
				mod.m_removeAllBtn.x = bottomSlotX(4);
				mod.m_removeAllBtn.y = y;
				mod.m_removeAllBtn.visible = mod.m_editing && mod.m_mode == StageEditorMod.MODE_REMOVE;
				mod.m_removeAllBtn.alpha = 1;
			};
			if (mod.m_addBtn)
			{
				mod.m_addBtn.x = bottomSlotX(0);
				mod.m_addBtn.y = y;
				mod.m_addBtn.visible = mod.m_editing && mod.m_mode != StageEditorMod.MODE_REMOVE;
				mod.m_addBtn.alpha = mod.m_mode == StageEditorMod.MODE_ADD ? 1 : 0.85;
			};
			if (mod.m_pageBtn)
			{
				mod.m_pageBtn.x = bottomSlotX(5);
				mod.m_pageBtn.y = y;
				mod.m_pageBtn.visible = mod.m_editing;
			};
			if (mod.m_confirmBtn)
			{
				mod.m_confirmBtn.x = bottomSlotX(0);
				mod.m_confirmBtn.y = y;
				mod.m_confirmBtn.visible = mod.m_editing && mod.m_mode == StageEditorMod.MODE_REMOVE;
				mod.m_confirmBtn.alpha = mod.m_book.hasRemoveSelection() ? 1 : 0.4;
			};
			syncJukeboxVisible();
			scaleHubBack();
		}

		private function scaleHubBack():void
		{
			var sub:DisplayObjectContainer;
			var top:DisplayObject;
			sub = mod.m_layout.resolveSubMenu(mod.m_cachedSss) as DisplayObjectContainer;
			top = null;
			try
			{
				top = sub ? sub["bg_top"] : null;
			}
			catch (err:*)
			{
				top = null;
			};
			if (top)
			{
				top.visible = !mod.m_returnHub;
				top.scaleX = 1;
				top.scaleY = 1;
			};
			if (!mod.m_returnHub || mod.m_editing || mod.m_menuBg)
			{
				if (mod.m_hubBack && mod.m_hubBack.parent)
				{
					mod.m_hubBack.parent.removeChild(mod.m_hubBack);
				};
				return;
			};
			if (!mod.m_hubBack)
			{
				mod.m_hubBack = makeBarButton("BACK", onBackClick, int(BAR_W * 1.5));
				mod.m_hubBack.scaleY = 1.5;
			};
			if (sub && mod.m_hubBack.parent != sub)
			{
				sub.addChild(mod.m_hubBack);
			};
			mod.m_hubBack.x = -mod.m_layout.gameSize().w * 0.5 + 12;
			mod.m_hubBack.y = -mod.m_layout.gameSize().h * 0.5 + 56;
			mod.m_hubBack.visible = true;
		}

		private function syncJukeboxVisible():void
		{
			var sub:DisplayObjectContainer;
			var i:int;
			var child:DisplayObject;
			sub = mod.m_layout.resolveSubMenu(mod.m_cachedSss) as DisplayObjectContainer;
			if (!sub)
			{
				return;
			};
			i = 0;
			while (i < sub.numChildren)
			{
				child = sub.getChildAt(i);
				if (isJukeboxButton(child))
				{
					child.visible = !(mod.m_editing || mod.m_returnHub || mod.m_menuBg);
					try
					{
						child["mouseEnabled"] = !mod.m_editing;
						child["mouseChildren"] = !mod.m_editing;
					}
					catch (mouseErr:*)
					{
					};
				};
				i++;
			};
		}

		private function isJukeboxButton(mc:DisplayObject):Boolean
		{
			var host:DisplayObjectContainer;
			var i:int;
			var ch:DisplayObject;
			var tf:TextField;
			if (!mc || mc == mod.m_editBtn || mc == mod.m_backBtn || mc == mod.m_pagePrev || mc == mod.m_pageNext || mc == mod.m_pageLabel || mc == mod.m_bgBtn || mc == mod.m_spaceBtn || mc == mod.m_mediaBtn || mc == mod.m_bgModePill || mc == mod.m_sortBtn || mc == mod.m_removeBtn || mc == mod.m_restoreBtn || mc == mod.m_addBtn || mc == mod.m_pageBtn || mc == mod.m_confirmBtn || mc == mod.m_removeAllBtn)
			{
				return (false);
			};
			host = mc as DisplayObjectContainer;
			if (!host)
			{
				return (false);
			};
			i = 0;
			while (i < host.numChildren)
			{
				ch = host.getChildAt(i);
				tf = ch as TextField;
				if (tf && String(tf.text).toUpperCase() == "MY JUKEBOX")
				{
					return (true);
				};
				i++;
			};
			return (false);
		}

		internal function detachBarButton(btn:Sprite, click:Function):void
		{
			if (!btn)
			{
				return;
			};
			try
			{
				mod.m_layout.unhookSssHandClip(btn);
				btn.removeEventListener(MouseEvent.CLICK, click);
				btn.removeEventListener(MouseEvent.MOUSE_OVER, onBarButtonOver);
				btn.removeEventListener(MouseEvent.MOUSE_OUT, onBarButtonOut);
				if (btn.parent)
				{
					btn.parent.removeChild(btn);
				};
			}
			catch (err:*)
			{
			};
		}

		internal function detachEditButton():void
		{
			closeSure();
			mod.m_addUi.closeAddPopup();
			mod.m_bgMediaUi.close();
			detachBarButton(mod.m_editBtn, onEditButtonClick);
			detachBarButton(mod.m_backBtn, onBackClick);
			detachBarButton(mod.m_pagePrev, onPagePrev);
			detachBarButton(mod.m_pageNext, onPageNext);
			if (mod.m_pageLabel && mod.m_pageLabel.parent)
			{
				mod.m_pageLabel.parent.removeChild(mod.m_pageLabel);
			};
			detachBarButton(mod.m_bgBtn, onBgButtonClick);
			detachBarButton(mod.m_spaceBtn, onSpaceButtonClick);
			detachBarButton(mod.m_mediaBtn, onMediaButtonClick);
			detachBarButton(mod.m_bgModePill, onBgModePillClick);
			detachBarButton(mod.m_sortBtn, onSortButtonClick);
			detachBarButton(mod.m_removeBtn, onRemoveButtonClick);
			detachBarButton(mod.m_restoreBtn, onRestoreClick);
			detachBarButton(mod.m_addBtn, onAddButtonClick);
			detachBarButton(mod.m_pageBtn, onPageButtonClick);
			detachBarButton(mod.m_confirmBtn, onConfirmClick);
			detachBarButton(mod.m_removeAllBtn, onRemoveAllClick);
			mod.m_editBtn = null;
			mod.m_backBtn = null;
			mod.m_pagePrev = null;
			mod.m_pageNext = null;
			mod.m_pageLabel = null;
			mod.m_bgBtn = null;
			mod.m_spaceBtn = null;
			mod.m_mediaBtn = null;
			mod.m_bgModePill = null;
			mod.m_sortBtn = null;
			mod.m_removeBtn = null;
			mod.m_restoreBtn = null;
			mod.m_addBtn = null;
			mod.m_pageBtn = null;
			mod.m_confirmBtn = null;
			mod.m_removeAllBtn = null;
		}

		private function onEditButtonClick(e:MouseEvent):void
		{
			e.stopPropagation();
			if (mod.m_editing)
			{
				mod.exitLiveEdit(false);
			}
			else
			{
				cancelBgPick();
				mod.enterLiveEdit();
			};
		}

		private function onSpaceButtonClick(e:MouseEvent):void
		{
			e.stopPropagation();
			if (mod.m_editing)
			{
				return;
			};
			mod.m_bgMediaUi.close();
			StageBackgroundPlayer.remember("");
			cancelBgPick();
			try
			{
				if (mod.m_host)
				{
					mod.m_host.emit("camera_background.useSpace");
					mod.m_host.notify("BG: Space. Pick the match stage.");
				};
			}
			catch (emitErr:*)
			{
			};
		}

		private function onMediaButtonClick(e:MouseEvent):void
		{
			e.stopPropagation();
			if (mod.m_editing)
			{
				return;
			};
			mod.m_bgMediaUi.open();
		}

		private function onBgButtonClick(e:MouseEvent):void
		{
			e.stopPropagation();
			if (mod.m_editing)
			{
				return;
			};
			if (mod.m_bgPicking)
			{
				cancelBgPick();
				try
				{
					if (mod.m_host)
					{
						mod.m_host.notify("Stage background pick cancelled.");
					};
				}
				catch (noteErr:*)
				{
				};
				return;
			};
			mod.m_bgPicking = true;
			layoutBottomButtons();
			try
			{
				if (mod.m_host)
				{
					mod.m_host.emit("camera_background.beginPick");
				};
			}
			catch (emitErr:*)
			{
			};
		}

		internal function cancelBgPick():void
		{
			if (!mod.m_bgPicking)
			{
				return;
			};
			mod.m_bgPicking = false;
			try
			{
				if (mod.m_host)
				{
					mod.m_host.emit("camera_background.cancelPick");
				};
			}
			catch (err:*)
			{
			};
			layoutBottomButtons();
		}

		internal function onBarButtonOver(e:MouseEvent):void
		{
			var btn:Sprite;
			btn = e.currentTarget as Sprite;
			if (!btn || btn.alpha < 0.6)
			{
				return;
			};
			paint(btn, true);
		}

		internal function onBarButtonOut(e:MouseEvent):void
		{
			paint(e.currentTarget as Sprite, false);
			layoutBottomButtons();
			mod.m_addUi.syncAddPageControls();
		}

		private function onSortButtonClick(e:MouseEvent):void
		{
			e.stopPropagation();
			if (!mod.m_editing)
			{
				return;
			};
			setEditMode(mod.m_mode == StageEditorMod.MODE_REMOVE ? StageEditorMod.MODE_SORT : StageEditorMod.MODE_REMOVE);
			mod.log("mode pill remove=" + (mod.m_mode == StageEditorMod.MODE_REMOVE ? 1 : 0));
		}

		private function onRemoveButtonClick(e:MouseEvent):void
		{
			e.stopPropagation();
			if (!mod.m_editing)
			{
				return;
			};
			setEditMode(StageEditorMod.MODE_REMOVE);
		}

		private function onAddButtonClick(e:MouseEvent):void
		{
			e.stopPropagation();
			if (!mod.m_editing)
			{
				return;
			};
			setEditMode(mod.m_mode == StageEditorMod.MODE_ADD ? StageEditorMod.MODE_SORT : StageEditorMod.MODE_ADD);
		}

		private function onPageButtonClick(e:MouseEvent):void
		{
			e.stopPropagation();
			if (!mod.m_editing)
			{
				return;
			};
			mod.m_book.stepLivePage(1);
			mod.m_editPage = mod.m_livePage;
		}

		private function onConfirmClick(e:MouseEvent):void
		{
			e.stopPropagation();
			mod.m_book.confirmRemove();
		}

		internal function setEditMode(mode:int):void
		{
			if (mode < StageEditorMod.MODE_SORT || mode > StageEditorMod.MODE_REMOVE)
			{
				mode = StageEditorMod.MODE_SORT;
			};
			if (mod.m_mode == StageEditorMod.MODE_ADD && mode != StageEditorMod.MODE_ADD)
			{
				mod.m_addUi.closeAddPopup();
			};
			if (mode != StageEditorMod.MODE_REMOVE)
			{
				mod.m_removeIds = {};
			};
			if (mode != StageEditorMod.MODE_SORT)
			{
				mod.m_sortPickId = "";
				mod.m_input.endDrag(true);
			};
			mod.m_mode = mode;
			updateModeLabel();
			layoutBottomButtons();
			if (mode == StageEditorMod.MODE_ADD)
			{
				mod.m_addUi.openAddPopup();
			};
			try
			{
				if (mod.m_host)
				{
					if (mode == StageEditorMod.MODE_ADD)
					{
						mod.m_host.notify("Add: pick unused stages.");
					}
					else if (mode == StageEditorMod.MODE_REMOVE)
					{
						mod.m_host.notify("Remove: select one or more stages, then Confirm.");
					}
					else
					{
						mod.m_host.notify("Sort: pick a stage, then pick its new slot.");
					};
				};
			}
			catch (err:*)
			{
			};
		}

		internal function updateModeLabel():void
		{
		}

		private function onRemoveAllClick(e:MouseEvent):void
		{
			e.stopPropagation();
			if (!mod.m_editing || mod.m_mode != StageEditorMod.MODE_REMOVE)
			{
				return;
			};
			mod.m_book.removeAllOnPage();
		}

		internal function updateEditButtonLabel():void
		{
			layoutBottomButtons();
		}

		private function onBackClick(e:MouseEvent):void
		{
			e.stopPropagation();
			mod.leaveLikeMouse();
		}

		private function onPagePrev(e:MouseEvent):void
		{
			e.stopPropagation();
			if (!mod.m_editing)
			{
				mod.m_book.stepLivePage(-1);
			};
		}

		private function onPageNext(e:MouseEvent):void
		{
			e.stopPropagation();
			if (!mod.m_editing)
			{
				mod.m_book.stepLivePage(1);
			};
		}

		private function pageLabel():TextField
		{
			var tf:TextField;
			tf = new TextField();
			tf.defaultTextFormat = new TextFormat("_sans", 16, 0xFFFFFF, true);
			tf.autoSize = TextFieldAutoSize.LEFT;
			tf.mouseEnabled = false;
			tf.filters = [new GlowFilter(0x000000, 1, 2, 2, 8, 2)];
			tf.text = "PAGE 1";
			return (tf);
		}

		/** Left of My Jukebox. Page arrows stay beside Set Stage BG, not under that button. */
		private function leftClusterX():Number
		{
			var size:Object;
			var jukeX:Number;
			var labelW:Number;
			var groupW:Number;
			var x:Number;
			size = mod.m_layout.gameSize();
			jukeX = size.w * 0.5 - 118 - 18;
			labelW = mod.m_pageLabel ? mod.m_pageLabel.width : 72;
			groupW = 108 + 8 + ARROW_W + 8 + labelW + 8 + ARROW_W;
			if (mod.m_bgPicking)
			{
				groupW = groupW + BAR_W + 8 + 76 + 8;
			};
			x = jukeX - 12 - groupW;
			if (x < LEFT_X)
			{
				x = LEFT_X;
			};
			return (x + m_nudgeX);
		}

		private function pageRowX():Number
		{
			var x:Number;
			x = leftClusterX() + 108 + 8;
			if (mod.m_menuBg && mod.m_defaultBtn)
			{
				x = mod.m_defaultBtn.x + BAR_W + 8;
			};
			if (mod.m_spaceBtn && mod.m_spaceBtn.visible)
			{
				x = mod.m_spaceBtn.x + BAR_W + 8;
			};
			if (mod.m_mediaBtn && mod.m_mediaBtn.visible)
			{
				x = mod.m_mediaBtn.x + 76 + 8;
			};
			return (x);
		}

		private function drawArrow(btn:Sprite, right:Boolean, color:uint):void
		{
			var icon:Sprite;
			var tf:TextField;
			var box:Number;
			tf = btn.getChildByName("label") as TextField;
			if (tf)
			{
				tf.visible = false;
			};
			icon = btn.getChildByName("arrow") as Sprite;
			if (!icon)
			{
				icon = new Sprite();
				icon.name = "arrow";
				icon.mouseEnabled = false;
				btn.addChild(icon);
			};
			box = 16;
			LucideIcons.draw(icon.graphics, LucideIcons.ARROW_LEFT, box, color, 0, 3);
			icon.scaleX = right ? -1 : 1;
			icon.x = right ? (ARROW_W + box) * 0.5 : (ARROW_W - box) * 0.5;
			icon.y = (BAR_H - box) * 0.5;
		}

		private function placeMenuBgButtons(y:Number):void
		{
			if (!mod.m_uploadBtn)
			{
				mod.m_uploadBtn = makeBarButton("UPLOAD", onUploadClick, 120);
			};
			if (!mod.m_defaultBtn)
			{
				mod.m_defaultBtn = makeBarButton("DEFAULT", onDefaultClick);
			};
			if (mod.m_uploadBtn)
			{
				mod.m_uploadBtn.x = leftClusterX() + (mod.m_menuBg ? (BAR_W + 8) : 0);
				mod.m_uploadBtn.y = y;
				mod.m_uploadBtn.visible = mod.m_menuBg;
			};
			if (mod.m_defaultBtn)
			{
				mod.m_defaultBtn.x = leftClusterX() + (mod.m_menuBg ? (BAR_W + 8 + 120 + 8) : 128);
				mod.m_defaultBtn.y = y;
				mod.m_defaultBtn.visible = mod.m_menuBg;
			};
			if (mod.m_backBtn && mod.m_menuBg)
			{
				mod.m_backBtn.x = leftClusterX();
				mod.m_backBtn.y = y;
				mod.m_backBtn.visible = true;
				mod.m_layout.hookSssHandClip(mod.m_backBtn);
			};
			var sub:DisplayObjectContainer;
			sub = mod.m_layout.resolveSubMenu(mod.m_cachedSss) as DisplayObjectContainer;
			if (sub && mod.m_uploadBtn && mod.m_uploadBtn.parent != sub)
			{
				sub.addChild(mod.m_uploadBtn);
			};
			if (sub && mod.m_defaultBtn && mod.m_defaultBtn.parent != sub)
			{
				sub.addChild(mod.m_defaultBtn);
			};
			if (sub && mod.m_backBtn && mod.m_menuBg && mod.m_backBtn.parent != sub)
			{
				sub.addChild(mod.m_backBtn);
			};
		}

		private function isFullStageBgMode():Boolean
		{
			try
			{
				if (mod.m_host && mod.m_host.getSessionFlag is Function)
				{
					var key:String = mod.m_menuBg ? "menu_background.fullStage" : "camera_background.fullStage";
					return Boolean(mod.m_host.getSessionFlag(key, false));
				};
			}
			catch (err:*)
			{
			};
			return false;
		}

		private function onBgModePillClick(e:MouseEvent):void
		{
			e.stopPropagation();
			var next:Boolean = !isFullStageBgMode();
			try
			{
				if (mod.m_host)
				{
					if (mod.m_menuBg)
					{
						if (mod.m_host.setSessionFlag is Function)
							mod.m_host.setSessionFlag("menu_background.fullStage", next);
						mod.m_host.emit("menu_background.setFullStage", {"full": next});
					}
					else
					{
						if (mod.m_host.setSessionFlag is Function)
							mod.m_host.setSessionFlag("camera_background.fullStage", next);
						mod.m_host.emit("camera_background.setFullStage", {"full": next});
					};
				};
			}
			catch (err:*)
			{
			};
			if (mod.m_bgModePill)
			{
				EditBar.paintPillCustom(mod.m_bgModePill, next, BAR_W * 2 + 6, BAR_H, "CAM BG", "FULL STAGE");
			};
		}

		private function onUploadClick(e:MouseEvent):void
		{
			e.stopPropagation();
			if (mod.m_host)
			{
				mod.m_host.emit("menu_background.upload", {});
			};
		}

		private function onDefaultClick(e:MouseEvent):void
		{
			e.stopPropagation();
			if (mod.m_host)
			{
				mod.m_host.emit("menu_background.useDefault", {});
			};
		}

		private function layoutPageArrows(y:Number):void
		{
			var show:Boolean;
			show = !mod.m_editing && !mod.m_bgPicking;
			if (mod.m_pagePrev)
			{
				mod.m_pagePrev.x = pageRowX();
				mod.m_pagePrev.y = y;
				mod.m_pagePrev.visible = show;
				paint(mod.m_pagePrev, false);
			};
			if (mod.m_pageLabel)
			{
				mod.m_pageLabel.text = "PAGE " + (mod.m_livePage + 1);
				mod.m_pageLabel.x = pageRowX() + ARROW_W + 8;
				mod.m_pageLabel.textColor = 0xFFFFFF;
				mod.m_pageLabel.y = y + 2;
				mod.m_pageLabel.visible = show;
			};
			if (mod.m_pageNext)
			{
				mod.m_pageNext.x = mod.m_pageLabel ? (mod.m_pageLabel.x + mod.m_pageLabel.width + 8) : (LEFT_X + 80);
				mod.m_pageNext.y = y;
				mod.m_pageNext.visible = show;
				paint(mod.m_pageNext, false);
			};
		}

		private function onRestoreClick(e:MouseEvent):void
		{
			e.stopPropagation();
			if (!mod.m_editing)
			{
				return;
			};
			openSure();
		}

		private function openSure():void
		{
			var parent:DisplayObjectContainer;
			var yes:Sprite;
			var no:Sprite;
			var tf:TextField;
			if (m_sure)
			{
				return;
			};
			parent = mod.m_restoreBtn ? (mod.m_restoreBtn.parent as DisplayObjectContainer) : null;
			if (!parent)
			{
				return;
			};
			m_sure = new Sprite();
			m_sure.graphics.beginFill(0x000000, 1);
			m_sure.graphics.lineStyle(1, 0x000000, 1);
			m_sure.graphics.drawRoundRect(0, 0, 280, 36, 6, 6);
			m_sure.graphics.endFill();
			m_sure.x = mod.m_restoreBtn.x - 150;
			m_sure.y = mod.m_restoreBtn.y - 44;
			tf = new TextField();
			tf.defaultTextFormat = new TextFormat("_sans", 12, 0xB0B0B0, true);
			tf.autoSize = TextFieldAutoSize.LEFT;
			tf.mouseEnabled = false;
			tf.text = "ARE YOU SURE?";
			tf.x = 8;
			tf.y = 8;
			m_sure.addChild(tf);
			yes = makeMiniButton("YES", 52, onSureYes);
			no = makeMiniButton("NO", 52, onSureNo);
			yes.x = 150;
			yes.y = 6;
			no.x = 210;
			no.y = 6;
			m_sure.addChild(yes);
			m_sure.addChild(no);
			parent.addChild(m_sure);
		}

		private function closeSure():void
		{
			if (m_sure && m_sure.parent)
			{
				m_sure.parent.removeChild(m_sure);
			};
			m_sure = null;
		}

		private function onSureYes(e:MouseEvent):void
		{
			e.stopPropagation();
			closeSure();
			mod.m_store.onRestore();
		}

		private function onSureNo(e:MouseEvent):void
		{
			e.stopPropagation();
			closeSure();
		}
	}
}
