package
{
	import flash.display.DisplayObjectContainer;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.events.MouseEvent;
	import flash.filesystem.File;
	import flash.net.FileFilter;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;

	import ssf2mm.shared.StageBackgroundCatalog;

	/**
	 * Media picker opened from Stage Select -> SET STAGE BG -> MEDIA.
	 * Lists loose image/video/SWF files in expansions/stage_backgrounds so the user
	 * can pick any media directly as the next match's stage background.
	 */
	public class StageBgMediaPopup
	{
		private static const ROWS_PER_PAGE:int = 7;
		private static const ROW_H:int = 26;

		private var mod:StageEditorMod;
		private var m_popup:Sprite;
		private var m_listHolder:Sprite;
		private var m_items:Array;
		private var m_page:int;
		private var m_pageText:TextField;
		private var m_browseFile:File;

		public function StageBgMediaPopup(owner:StageEditorMod)
		{
			mod = owner;
			m_popup = null;
			m_listHolder = null;
			m_items = [];
			m_page = 0;
			m_pageText = null;
			m_browseFile = null;
		}

		internal function open():void
		{
			var sub:DisplayObjectContainer;
			var size:Object;
			var popW:Number;
			var popH:Number;
			var title:TextField;
			var browseBtn:Sprite;
			var clearBtn:Sprite;
			var closeBtn:Sprite;
			var prevBtn:Sprite;
			var nextBtn:Sprite;
			close();
			sub = mod.m_layout.resolveSubMenu(null) as DisplayObjectContainer;
			if (!sub)
			{
				return;
			};
			size = mod.m_layout.gameSize();
			popW = Math.min(540, Number(size.w) - 64);
			popH = 276;
			m_items = StageBackgroundCatalog.listLooseMedia();
			m_page = 0;

			m_popup = new Sprite();
			m_popup.x = -popW * 0.5;
			m_popup.y = -popH * 0.5 - 8;
			m_popup.graphics.beginFill(0x101018, 0.96);
			m_popup.graphics.lineStyle(1, 0xE8A020, 0.95);
			m_popup.graphics.drawRoundRect(0, 0, popW, popH, 8, 8);
			m_popup.graphics.endFill();

			title = new TextField();
			title.x = 12;
			title.y = 8;
			title.autoSize = TextFieldAutoSize.LEFT;
			title.selectable = false;
			title.mouseEnabled = false;
			title.defaultTextFormat = new TextFormat("_sans", 13, 0xE8A020, true);
			title.text = "Stage Background Media";
			m_popup.addChild(title);

			closeBtn = mod.m_bar.makeBarButton("CLOSE", onCloseClick, 72);
			closeBtn.x = popW - 72 - 10;
			closeBtn.y = 6;
			closeBtn.name = "close";
			m_popup.addChild(closeBtn);
			mod.m_layout.hookSssHandClip(closeBtn);

			clearBtn = mod.m_bar.makeBarButton("CLEAR BG", onClearClick, 86);
			clearBtn.x = closeBtn.x - 86 - 6;
			clearBtn.y = 6;
			clearBtn.name = "clear";
			m_popup.addChild(clearBtn);
			mod.m_layout.hookSssHandClip(clearBtn);

			browseBtn = mod.m_bar.makeBarButton("BROWSE...", onBrowseClick, 86);
			browseBtn.x = clearBtn.x - 86 - 6;
			browseBtn.y = 6;
			browseBtn.name = "browse";
			m_popup.addChild(browseBtn);
			mod.m_layout.hookSssHandClip(browseBtn);

			m_listHolder = new Sprite();
			m_listHolder.x = 12;
			m_listHolder.y = 38;
			m_popup.addChild(m_listHolder);

			prevBtn = mod.m_bar.makeBarButton("PREV", onPrevClick, 74);
			prevBtn.x = 12;
			prevBtn.y = popH - 30;
			prevBtn.name = "prev";
			m_popup.addChild(prevBtn);
			mod.m_layout.hookSssHandClip(prevBtn);

			nextBtn = mod.m_bar.makeBarButton("NEXT", onNextClick, 74);
			nextBtn.x = prevBtn.x + 74 + 8;
			nextBtn.y = popH - 30;
			nextBtn.name = "next";
			m_popup.addChild(nextBtn);
			mod.m_layout.hookSssHandClip(nextBtn);

			m_pageText = new TextField();
			m_pageText.autoSize = TextFieldAutoSize.LEFT;
			m_pageText.selectable = false;
			m_pageText.mouseEnabled = false;
			m_pageText.defaultTextFormat = new TextFormat("_sans", 11, 0xD0D0D8, true);
			m_pageText.x = nextBtn.x + 74 + 12;
			m_pageText.y = popH - 26;
			m_popup.addChild(m_pageText);

			m_popup.addEventListener(MouseEvent.MOUSE_WHEEL, onWheel, true);
			try
			{
				sub.addChild(m_popup);
			}
			catch (err:*)
			{
				m_popup = null;
				return;
			};
			renderList(popW - 24);
		}

		internal function close():void
		{
			if (!m_popup)
			{
				return;
			};
			try
			{
				mod.m_bar.detachBarButton(m_popup.getChildByName("close") as Sprite, onCloseClick);
				mod.m_bar.detachBarButton(m_popup.getChildByName("clear") as Sprite, onClearClick);
				mod.m_bar.detachBarButton(m_popup.getChildByName("browse") as Sprite, onBrowseClick);
				mod.m_bar.detachBarButton(m_popup.getChildByName("prev") as Sprite, onPrevClick);
				mod.m_bar.detachBarButton(m_popup.getChildByName("next") as Sprite, onNextClick);
				m_popup.removeEventListener(MouseEvent.MOUSE_WHEEL, onWheel, true);
				if (m_popup.parent)
				{
					m_popup.parent.removeChild(m_popup);
				};
			}
			catch (err:*)
			{
			};
			m_popup = null;
			m_listHolder = null;
			m_pageText = null;
		}

		private function renderList(rowW:Number):void
		{
			var totalPages:int;
			var start:int;
			var end:int;
			var i:int;
			var row:Sprite;
			var item:Object;
			var active:String;
			var emptyTf:TextField;
			if (!m_listHolder)
			{
				return;
			};
			while (m_listHolder.numChildren > 0)
			{
				m_listHolder.removeChildAt(0);
			};
			if (!m_items || m_items.length == 0)
			{
				emptyTf = new TextField();
				emptyTf.width = rowW;
				emptyTf.wordWrap = true;
				emptyTf.multiline = true;
				emptyTf.selectable = false;
				emptyTf.mouseEnabled = false;
				emptyTf.defaultTextFormat = new TextFormat("_sans", 12, 0xB8B8C4, false);
				emptyTf.text = "No media found in expansions/stage_backgrounds.\nDrop PNG, JPG, GIF, MP4, FLV, or SWF files into that folder, or click BROWSE... to add one.";
				emptyTf.y = 18;
				m_listHolder.addChild(emptyTf);
				if (m_pageText)
				{
					m_pageText.text = "0 files";
				};
				return;
			};
			totalPages = Math.max(1, int(Math.ceil(m_items.length / ROWS_PER_PAGE)));
			if (m_page >= totalPages)
			{
				m_page = totalPages - 1;
			};
			if (m_page < 0)
			{
				m_page = 0;
			};
			active = String(StageBackgroundPlayer.activePath() || "").toLowerCase();
			start = m_page * ROWS_PER_PAGE;
			end = Math.min(m_items.length, start + ROWS_PER_PAGE);
			i = start;
			while (i < end)
			{
				item = m_items[i];
				row = makeMediaRow(item, rowW, String(item.path || "").toLowerCase() == active);
				row.y = (i - start) * (ROW_H + 3);
				m_listHolder.addChild(row);
				i++;
			};
			if (m_pageText)
			{
				m_pageText.text = "Page " + (m_page + 1) + "/" + totalPages + " (" + m_items.length + " files)";
			};
		}

		private function makeMediaRow(item:Object, rowW:Number, isSelected:Boolean):Sprite
		{
			var row:Sprite = new Sprite();
			var nameTf:TextField = new TextField();
			var extTf:TextField = new TextField();
			var baseFill:uint = isSelected ? 0x3D2E10 : 0x1D1D28;
			var borderCol:uint = isSelected ? 0xFFCC00 : 0x353545;
			row.buttonMode = true;
			row.useHandCursor = true;
			row.mouseChildren = false;
			drawRowBg(row, rowW, baseFill, borderCol);

			nameTf.x = 8;
			nameTf.y = 4;
			nameTf.width = rowW - 64;
			nameTf.height = 20;
			nameTf.selectable = false;
			nameTf.defaultTextFormat = new TextFormat("_sans", 12, isSelected ? 0xFFCC00 : 0xF2F2F2, isSelected);
			nameTf.text = String(item.name || "");
			row.addChild(nameTf);

			extTf.x = rowW - 50;
			extTf.y = 5;
			extTf.width = 44;
			extTf.height = 18;
			extTf.selectable = false;
			extTf.defaultTextFormat = new TextFormat("_sans", 10, 0xB8B8C8, true, null, null, null, null, "right");
			extTf.text = String(item.ext || "").toUpperCase();
			row.addChild(extTf);

			row.addEventListener(MouseEvent.MOUSE_OVER, function(e:MouseEvent):void
			{
				drawRowBg(row, rowW, 0xFFCC00, 0xFFCC00);
				nameTf.textColor = 0x000000;
				extTf.textColor = 0x222222;
			});
			row.addEventListener(MouseEvent.MOUSE_OUT, function(e:MouseEvent):void
			{
				drawRowBg(row, rowW, baseFill, borderCol);
				nameTf.textColor = isSelected ? 0xFFCC00 : 0xF2F2F2;
				extTf.textColor = 0xB8B8C8;
			});
			row.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void
			{
				e.stopPropagation();
				pickMedia(String(item.path || ""), String(item.name || ""));
			});
			mod.m_layout.hookSssHandClip(row);
			return (row);
		}

		private function drawRowBg(row:Sprite, w:Number, fill:uint, border:uint):void
		{
			row.graphics.clear();
			row.graphics.beginFill(fill, 1);
			row.graphics.lineStyle(1, border, 1);
			row.graphics.drawRoundRect(0, 0, w, ROW_H, 5, 5);
			row.graphics.endFill();
		}

		private function pickMedia(path:String, displayName:String):void
		{
			if (!path || path.length < 1)
			{
				return;
			};
			StageBackgroundPlayer.remember(path);
			mod.m_bar.cancelBgPick();
			close();
			try
			{
				if (mod.m_host)
				{
					mod.m_host.setSessionFlag("camera_background.stage", null);
					mod.m_host.notify("BG: " + displayName + ". Pick the match stage.");
				};
			}
			catch (err:*)
			{
			};
		}

		private function onBrowseClick(e:MouseEvent):void
		{
			var filter:FileFilter;
			e.stopPropagation();
			try
			{
				m_browseFile = StageBackgroundCatalog.dir();
				filter = new FileFilter("Stage Background Media", "*.png;*.jpg;*.jpeg;*.gif;*.mp4;*.flv;*.swf");
				m_browseFile.addEventListener(Event.SELECT, onBrowseSelected);
				m_browseFile.browseForOpen("Choose Stage Background Media", [filter]);
			}
			catch (err:*)
			{
			};
		}

		private function onBrowseSelected(e:Event):void
		{
			var src:File = e.target as File;
			var dir:File;
			var dest:File;
			if (!src || !src.exists)
			{
				return;
			};
			try
			{
				dir = StageBackgroundCatalog.dir();
				if (!dir.exists)
				{
					dir.createDirectory();
				};
				dest = dir.resolvePath(src.name);
				if (src.nativePath.toLowerCase() != dest.nativePath.toLowerCase())
				{
					src.copyTo(dest, true);
				};
				pickMedia(dest.nativePath, dest.name);
			}
			catch (err:*)
			{
				pickMedia(src.nativePath, src.name);
			};
		}

		private function onClearClick(e:MouseEvent):void
		{
			e.stopPropagation();
			StageBackgroundPlayer.remember("");
			mod.m_bar.cancelBgPick();
			close();
			try
			{
				if (mod.m_host)
				{
					mod.m_host.notify("Stage background media cleared.");
				};
			}
			catch (err:*)
			{
			};
		}

		private function onCloseClick(e:MouseEvent):void
		{
			e.stopPropagation();
			close();
		}

		private function onPrevClick(e:MouseEvent):void
		{
			var popW:Number;
			e.stopPropagation();
			if (m_page > 0)
			{
				m_page--;
				popW = Math.min(540, Number(mod.m_layout.gameSize().w) - 64);
				renderList(popW - 24);
			};
		}

		private function onNextClick(e:MouseEvent):void
		{
			var totalPages:int;
			var popW:Number;
			e.stopPropagation();
			totalPages = Math.max(1, int(Math.ceil((m_items ? m_items.length : 0) / ROWS_PER_PAGE)));
			if (m_page + 1 < totalPages)
			{
				m_page++;
				popW = Math.min(540, Number(mod.m_layout.gameSize().w) - 64);
				renderList(popW - 24);
			};
		}

		private function onWheel(e:MouseEvent):void
		{
			var totalPages:int;
			var popW:Number;
			e.stopPropagation();
			totalPages = Math.max(1, int(Math.ceil((m_items ? m_items.length : 0) / ROWS_PER_PAGE)));
			if (e.delta < 0 && m_page + 1 < totalPages)
			{
				m_page++;
			}
			else if (e.delta > 0 && m_page > 0)
			{
				m_page--;
			}
			else
			{
				return;
			};
			popW = Math.min(540, Number(mod.m_layout.gameSize().w) - 64);
			renderList(popW - 24);
		}
	}
}
