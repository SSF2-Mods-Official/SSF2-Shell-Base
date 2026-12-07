package
{
	import flash.desktop.NativeApplication;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.events.MouseEvent;
	import flash.events.UncaughtErrorEvent;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;

	/** Five numbered sort/remove sliders. Click a row to flip that slider. The window stays open.
	 *  Compile with -swf-version=41. AIR 30 closes a version 43 SWF as soon as it opens. */
	public class ToggleLooksFixture extends Sprite
	{
		private var m_remove:Array;

		public function ToggleLooksFixture()
		{
			disk("ctor");
			m_remove = [false, false, true, false, true];
			NativeApplication.nativeApplication.addEventListener(Event.EXITING, onExiting);
			addEventListener(Event.ADDED_TO_STAGE, onStage);
		}

		private function disk(text:String):void
		{
			var stream:FileStream;
			stream = new FileStream();
			stream.open(new File("C:/Users/glwex/Documents/GitHub/SSF2 Shell Base/ssf2mm-src/mods/menu_editor/fixture/toggle-looks-log.txt"), FileMode.APPEND);
			stream.writeUTFBytes(text + "\n");
			stream.close();
		}

		private function onStage(e:Event):void
		{
			var title:TextField;
			var i:int;
			var row:Sprite;
			removeEventListener(Event.ADDED_TO_STAGE, onStage);
			disk("stage");
			try
			{
				NativeApplication.nativeApplication.autoExit = false;
				disk("stay");
				stage.color = 0x12121A;
				title = makeLabel("Sort / Remove sliders. Click a row. 1 is the action line.", 16, 0xF2F2F2);
				title.x = 24;
				title.y = 16;
				addChild(title);
				i = 0;
				while (i < 5)
				{
					row = new Sprite();
					row.name = "row" + (i + 1);
					row.x = 24;
					row.y = 56 + i * 88;
					row.buttonMode = true;
					row.addEventListener(MouseEvent.CLICK, onRow);
					addChild(row);
					paint(row, i);
					i++;
				};
				disk("painted");
				note("open");
			}
			catch (err:*)
			{
				disk("fail " + err);
				note("fail " + err);
			};
		}

		private function onExiting(e:Event):void
		{
			e.preventDefault();
			disk("exiting");
		}

		private function onClosing(e:Event):void
		{
			e.preventDefault();
			disk("closing");
		}

		private function onUncaught(e:UncaughtErrorEvent):void
		{
			e.preventDefault();
			note("uncaught " + e.error);
		}

		private function onRow(e:MouseEvent):void
		{
			var row:Sprite;
			var n:int;
			row = e.currentTarget as Sprite;
			n = int(row.name.substr(3)) - 1;
			m_remove[n] = !m_remove[n];
			paint(row, n);
			note("look=" + (n + 1) + " remove=" + (m_remove[n] ? 1 : 0));
		}

		private function paint(row:Sprite, index:int):void
		{
			var cap:TextField;
			var action:TextField;
			var remove:Boolean;
			while (row.numChildren)
			{
				row.removeChildAt(0);
			};
			row.graphics.clear();
			remove = Boolean(m_remove[index]);
			row.graphics.beginFill(0x1C1C28, 1);
			row.graphics.drawRoundRect(0, 0, 760, 78, 8, 8);
			row.graphics.endFill();
			cap = makeLabel(String(index + 1), 22, 0xE8A020);
			cap.x = 14;
			cap.y = 24;
			row.addChild(cap);
			if (index == 0)
			{
				knob(row, 56, 30, 220, 18, remove, true);
				action = makeLabel(remove ? "Click an icon to remove it" : "Drag an icon to move it", 16, 0xF2F2F2);
				action.x = 300;
				action.y = 28;
				row.addChild(action);
			}
			else if (index == 1)
			{
				knob(row, 56, 28, 460, 24, remove, false);
			}
			else if (index == 2)
			{
				fillBar(row, 56, 22, 460, remove);
			}
			else if (index == 3)
			{
				pill(row, 56, 22, 260, 34, remove);
			}
			else
			{
				notches(row, 56, 18, 400, remove);
			};
		}

		private function knob(row:Sprite, x:Number, y:Number, w:Number, h:Number, remove:Boolean, words:Boolean):void
		{
			var box:Sprite;
			var left:TextField;
			var right:TextField;
			box = new Sprite();
			box.x = x;
			box.y = y;
			box.graphics.beginFill(0x2A2A36, 1);
			box.graphics.drawRoundRect(0, 0, w, h, h, h);
			box.graphics.endFill();
			box.graphics.beginFill(remove ? 0xC4483A : 0xE8A020, 1);
			box.graphics.drawRoundRect(remove ? w - h + 2 : 2, 2, h - 4, h - 4, h, h);
			box.graphics.endFill();
			if (words)
			{
				left = makeLabel("SORT", 11, remove ? 0x9A9AA6 : 0xF2F2F2);
				right = makeLabel("REMOVE", 11, remove ? 0xF2F2F2 : 0x9A9AA6);
				left.x = 28;
				left.y = 2;
				right.x = w - right.width - 28;
				right.y = 2;
				box.addChild(left);
				box.addChild(right);
			};
			row.addChild(box);
		}

		private function fillBar(row:Sprite, x:Number, y:Number, w:Number, remove:Boolean):void
		{
			var box:Sprite;
			var left:TextField;
			var right:TextField;
			box = new Sprite();
			box.x = x;
			box.y = y;
			left = makeLabel("SORT", 13, 0xF2F2F2);
			right = makeLabel("REMOVE", 13, 0xF2F2F2);
			left.y = 0;
			right.x = w - right.width;
			right.y = 0;
			box.addChild(left);
			box.addChild(right);
			box.graphics.beginFill(0x2A2A36, 1);
			box.graphics.drawRoundRect(0, 22, w, 14, 6, 6);
			box.graphics.endFill();
			box.graphics.beginFill(remove ? 0xC4483A : 0xE8A020, 1);
			box.graphics.drawRoundRect(0, 22, remove ? w : 28, 14, 6, 6);
			box.graphics.endFill();
			box.graphics.beginFill(0xF2F2F2, 1);
			box.graphics.drawCircle(remove ? w - 8 : 14, 29, 11);
			box.graphics.endFill();
			row.addChild(box);
		}

		private function pill(row:Sprite, x:Number, y:Number, w:Number, h:Number, remove:Boolean):void
		{
			var box:Sprite;
			var word:TextField;
			box = new Sprite();
			box.x = x;
			box.y = y;
			box.graphics.beginFill(remove ? 0xC4483A : 0xE8A020, 1);
			box.graphics.drawRoundRect(0, 0, w, h, h, h);
			box.graphics.endFill();
			box.graphics.beginFill(0xF4F1E8, 1);
			box.graphics.drawRoundRect(remove ? w * 0.5 : 3, 3, w * 0.5 - 3, h - 6, h, h);
			box.graphics.endFill();
			word = makeLabel(remove ? "REMOVE" : "SORT", 14, 0x1A1204);
			word.x = (remove ? w * 0.5 : 0) + (w * 0.5 - word.width) * 0.5;
			word.y = 7;
			box.addChild(word);
			row.addChild(box);
		}

		private function notches(row:Sprite, x:Number, y:Number, w:Number, remove:Boolean):void
		{
			var box:Sprite;
			var left:TextField;
			var right:TextField;
			box = new Sprite();
			box.x = x;
			box.y = y;
			left = makeLabel("SORT", 13, remove ? 0x9A9AA6 : 0xE8A020);
			right = makeLabel("REMOVE", 13, remove ? 0xE8A020 : 0x9A9AA6);
			left.x = 0;
			right.x = w - right.width;
			box.addChild(left);
			box.addChild(right);
			box.graphics.beginFill(0x2A2A36, 1);
			box.graphics.drawRoundRect(8, 28, w - 16, 8, 4, 4);
			box.graphics.endFill();
			box.graphics.beginFill(remove ? 0x3A3A48 : 0xE8A020, 1);
			box.graphics.drawCircle(16, 32, 12);
			box.graphics.endFill();
			box.graphics.beginFill(remove ? 0xE8A020 : 0x3A3A48, 1);
			box.graphics.drawCircle(w - 16, 32, 12);
			box.graphics.endFill();
			box.graphics.beginFill(0xF2F2F2, 1);
			box.graphics.drawCircle(remove ? w - 16 : 16, 32, 5);
			box.graphics.endFill();
			row.addChild(box);
		}

		private function makeLabel(text:String, size:int, color:uint):TextField
		{
			var tf:TextField;
			tf = new TextField();
			tf.autoSize = TextFieldAutoSize.LEFT;
			tf.selectable = false;
			tf.mouseEnabled = false;
			tf.defaultTextFormat = new TextFormat("_sans", size, color, true);
			tf.text = text;
			return (tf);
		}

		private function note(text:String):void
		{
			var stream:FileStream;
			try
			{
				stream = new FileStream();
				stream.open(File.applicationStorageDirectory.resolvePath("toggle-looks.txt"), FileMode.APPEND);
				stream.writeUTFBytes(text + "\n");
				stream.close();
			}
			catch (err:*)
			{
			};
		}
	}
}
