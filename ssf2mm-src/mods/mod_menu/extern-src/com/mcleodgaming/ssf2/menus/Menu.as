package com.mcleodgaming.ssf2.menus
{
	import flash.display.MovieClip;
	import flash.events.Event;

	public class Menu extends MovieClip
	{
		protected var m_container:MovieClip;
		protected var m_subMenu:MovieClip;
		protected var m_showCount:int;
		protected var m_backgroundID:String;
		protected var m_hasEvents:Boolean;
		protected var m_menuMapper:MenuMapper;

		public function show():void {}
		public function makeEvents():void {}
		public function killEvents():void {}
		public function removeSelf():void {}
		public function findSubMenuButtons():void {}
		public function findSpecificMenuButtons(clip:MovieClip):void {}
		public function resetAllButtons():void {}
		public function manageMenuMappings(e:Event):void {}
		public function setMenuMappingFocus():void {}
	}
}
