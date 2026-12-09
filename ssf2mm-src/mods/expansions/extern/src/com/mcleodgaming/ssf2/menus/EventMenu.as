package com.mcleodgaming.ssf2.menus {
	import flash.display.BitmapData;
	import flash.display.MovieClip;
	import flash.events.Event;
	import flash.events.MouseEvent;
	import flash.text.TextFormat;
	public dynamic class EventMenu extends Menu {
		public function EventMenu() {}
		public function updateDisplay():void {  }
		public function makeEvents():void {  }
		public function killEvents():void {  }
		public function setExpansionList(list:Array):void {  }
		public function attachExpansionChrome():void {  }
		protected function detachExpansionChrome():void {  }
		protected function expansionChromeWanted():Boolean { return false; }
		public function setListMode(mode:String):void {  }
		protected function requestListMode(mode:String):void {  }
		protected function armFramePump():void {  }
		protected function disarmFramePump():void {  }
		protected function onMenuFrame(e:Event):void {  }
		protected function lockSelectHand(locked:Boolean):void {  }
		protected function selectButtonIsUp():Boolean { return false; }
		protected function requestDownloadList():void {  }
		public function setDownloadList(list:Array, notice:String = null):void {  }
		public function setDownloadStatus(id:String, message:String):void {  }
		protected function buildDownloadRows():Array { return null; }
		protected function dbg(msg:String):void {  }
		public function getListMode():String { return null; }
		protected function buildToggleUI():void {  }
		protected function makeToggleClip(label:String, fmt:TextFormat):MovieClip { return null; }
		protected function refreshToggleLabels():void {  }
		protected function tintToggle(mc:MovieClip, on:Boolean):void {  }
		protected function applyListMode(resetScroll:Boolean):void {  }
		protected function padEventList(source:Array):Array { return null; }
		protected function listToggleHelper():void {  }
		protected function clearPreviewBitmap():void {  }
		protected function attachExpansionPreview(previewer:MovieClip, bd:BitmapData):void {  }
		protected function ensureEventUiAbovePreviewer():void {  }
		protected function getPreviewCharacterHost():MovieClip { return null; }
		protected function clearPreviewCharacter():void {  }
		protected function showPreviewCharacter(charId:String, costumeId:int):void {  }
		protected function paintEventRows():void {  }
		protected function vanillaToggle_CLICK(e:MouseEvent):void {  }
		protected function expansionsToggle_CLICK(e:MouseEvent):void {  }
		protected function startDownload(entry:Object):void {  }
		protected function placeDownloadNotice(slot:int):int { return 0; }
		protected function isChromeRow(ev:Object):Boolean { return false; }
		protected function handleEventClick(e:MouseEvent):void {  }
	}
}
