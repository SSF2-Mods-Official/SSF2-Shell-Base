package
{
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.events.MouseEvent;
	import flash.text.TextField;
	import flash.text.TextFieldAutoSize;
	import flash.text.TextFormat;

	/** Five numbered sort/remove sliders. Click a track to move that slider. The window stays open. */
	public class ToggleLooksFixture extends Sprite
	{
		public function ToggleLooksFixture()
		{
			addEventListener(Event.ADDED_TO_STAGE, onStage);
		}

		private function onStage(e:Event):void
		{
			var title:TextField;
			var i:int;
			removeEventListener(Event.ADDED_TO_STAGE, onStage);
			stage.color = 0x12121A;
			title = label("Sort / Remove sliders  —  click a track. 1 is the action line.", 16, 0xF2F2F2);
			title.x = 24;
			title.y = 16;
			addChild(title);
			i = 0;
			while (i < 5)
			{
				addChild(new SliderLook(i + 1, 24, 56 + i * 88));
				i++;
			};
		}

		public static function label(text:String, size:int, color:uint):TextField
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
	}
}

import flash.display.Sprite;
import flash.events.MouseEvent;
import flash.text.TextField;

class SliderLook extends Sprite
{
	private var m_n:int;
	private var m_remove:Boolean;
	private var m_track:Sprite;

	public function SliderLook(n:int, x:Number, y:Number)
	{
		m_n = n;
		m_remove = n == 2 || n == 4;
		this.x = x;
		this.y = y;
		addEventListener(MouseEvent.CLICK, onClick);
		buttonMode = true;
		draw();
	}

	private function onClick(e:MouseEvent):void
	{
		m_remove = !m_remove;
		draw();
	}

	private function draw():void
	{
		var cap:TextField;
		var action:TextField;
		var phrase:String;
		while (numChildren)
		{
			removeChildAt(0);
		};
		graphics.clear();
		graphics.beginFill(0x1C1C28, 1);
		graphics.drawRoundRect(0, 0, 760, 78, 8, 8);
		graphics.endFill();
		cap = ToggleLooksFixture.label(String(m_n), 22, 0xE8A020);
		cap.x = 14;
		cap.y = 24;
		addChild(cap);
		m_track = new Sprite();
		m_track.x = 52;
		m_track.y = 28;
		addChild(m_track);
		if (m_n == 1)
		{
			knobTrack(220, 18, true);
			phrase = m_remove ? "Click an icon to remove it" : "Drag an icon to move it";
			action = ToggleLooksFixture.label(phrase, 16, 0xF2F2F2);
			action.x = 300;
			action.y = 26;
			addChild(action);
		}
		else if (m_n == 2)
		{
			knobTrack(420, 22, false);
		}
		else if (m_n == 3)
		{
			fillTrack(420, 16);
		}
		else if (m_n == 4)
		{
			pill(240, 32);
		}
		else
		{
			notches(360, 28);
		};
	}

	private function endName(removeSide:Boolean):String
	{
		return (removeSide ? "REMOVE" : "SORT");
	}

	private function knobTrack(w:Number, h:Number, words:Boolean):void
	{
		var left:TextField;
		var right:TextField;
		var knobX:Number;
		m_track.graphics.beginFill(0x2A2A36, 1);
		m_track.graphics.drawRoundRect(0, 0, w, h, h, h);
		m_track.graphics.endFill();
		knobX = m_remove ? w - h - 2 : 2;
		m_track.graphics.beginFill(m_remove ? 0xC4483A : 0xE8A020, 1);
		m_track.graphics.drawRoundRect(knobX, 2, h - 4, h - 4, h, h);
		m_track.graphics.endFill();
		if (words)
		{
			left = ToggleLooksFixture.label("SORT", 11, m_remove ? 0x8A8A96 : 0x1A1204);
			right = ToggleLooksFixture.label("REMOVE", 11, m_remove ? 0x1A1204 : 0x8A8A96);
			left.x = 8;
			left.y = 1;
			right.x = w - right.width - 8;
			right.y = 1;
			m_track.addChild(left);
			m_track.addChild(right);
		};
	}

	private function fillTrack(w:Number, h:Number):void
	{
		var left:TextField;
		var right:TextField;
		var fillW:Number;
		m_track.graphics.beginFill(0x2A2A36, 1);
		m_track.graphics.drawRoundRect(0, 8, w, h, 6, 6);
		m_track.graphics.endFill();
		fillW = m_remove ? w : 36;
		m_track.graphics.beginFill(m_remove ? 0xC4483A : 0xE8A020, 1);
		m_track.graphics.drawRoundRect(0, 8, fillW, h, 6, 6);
		m_track.graphics.endFill();
		m_track.graphics.beginFill(0xF2F2F2, 1);
		m_track.graphics.drawCircle(m_remove ? w - 8 : 18, 16, 12);
		m_track.graphics.endFill();
		left = ToggleLooksFixture.label("SORT", 13, 0xF2F2F2);
		right = ToggleLooksFixture.label("REMOVE", 13, 0xF2F2F2);
		left.x = 0;
		left.y = -18;
		right.x = w - right.width;
		right.y = -18;
		m_track.addChild(left);
		m_track.addChild(right);
	}

	private function pill(w:Number, h:Number):void
	{
		var word:TextField;
		m_track.graphics.beginFill(m_remove ? 0xC4483A : 0xE8A020, 1);
		m_track.graphics.drawRoundRect(0, 0, w, h, h, h);
		m_track.graphics.endFill();
		m_track.graphics.beginFill(0xF4F1E8, 1);
		m_track.graphics.drawRoundRect(m_remove ? w * 0.5 : 3, 3, w * 0.5 - 3, h - 6, h, h);
		m_track.graphics.endFill();
		word = ToggleLooksFixture.label(m_remove ? "REMOVE" : "SORT", 13, 0x1A1204);
		word.x = (m_remove ? w * 0.5 : 0) + (w * 0.5 - word.width) * 0.5;
		word.y = 6;
		m_track.addChild(word);
	}

	private function notches(w:Number, h:Number):void
	{
		var i:int;
		var word:TextField;
		m_track.graphics.beginFill(0x2A2A36, 1);
		m_track.graphics.drawRoundRect(0, 10, w, 8, 4, 4);
		m_track.graphics.endFill();
		i = 0;
		while (i < 2)
		{
			m_track.graphics.beginFill((i == 1) == m_remove ? 0xE8A020 : 0x3A3A48, 1);
			m_track.graphics.drawCircle(i == 0 ? 12 : w - 12, 14, 12);
			m_track.graphics.endFill();
			word = ToggleLooksFixture.label(i == 0 ? "SORT" : "REMOVE", 12, 0xF2F2F2);
			word.x = (i == 0 ? 12 : w - 12) - word.width * 0.5;
			word.y = -8;
			m_track.addChild(word);
			i++;
		};
		m_track.graphics.beginFill(0xF2F2F2, 1);
		m_track.graphics.drawCircle(m_remove ? w - 12 : 12, 14, 6);
		m_track.graphics.endFill();
	}
}
