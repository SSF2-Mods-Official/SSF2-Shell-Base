package com.sbxmod.paletteMaker
{
	import flash.display.MovieClip;
	import flash.utils.setTimeout;

	/**
	 * Thin host shell for Custom Colors (SimplePaletteView).
	 * Legacy Palette Maker UI has been retired; show() always mounts SimplePaletteView directly.
	 */
	public class PaletteMakerMenu extends PaletteMenuBase
	{
		private static var statsName:String = null;
		private static var sessionActive:Boolean = false;

		private var simpleView:SimplePaletteView = null;

		public function PaletteMakerMenu()
		{
			super();
		}

		/** True while Custom Colors is open (show -> exit). Used for Discord presence & Vault redirect. */
		public static function get isSessionActive():Boolean
		{
			return sessionActive;
		}

		public static function setCharacter(name:String):void
		{
			if (name && name.length > 0)
			{
				statsName = name;
			}
		}

		public static function getCharacter():String
		{
			return statsName;
		}

		/** Stage select hook during Training Mode test from Custom Colors. */
		public static function onStudioStageSelect(ctx:Object):void
		{
			SimplePaletteView.handleSimpleStageSelect(ctx);
		}

		/** Shifts camera slightly right on non-restarea preview stages while session is active. */
		public static function nudgeStudioCamera(ctx:Object):void
		{
			if (!sessionActive)
			{
				return;
			}
			try
			{
				var game:* = Ssf2.GameController.currentGame;
				if (!game || !game.LevelData || String(game.LevelData.stage) == "restarea")
				{
					return;
				}
				var stageData:* = Ssf2.GameController.stageData;
				var cam:* = ctx ? ctx.camera : null;
				if (!cam && stageData)
				{
					cam = stageData.CamRef;
				}
				if (!cam)
				{
					return;
				}
				var left:Number = cam.CornerX + 24;
				var actor:* = (stageData && stageData.Players) ? stageData.Players[0] : null;
				var sprite:* = actor ? actor.m_sprite : null;
				if (!sprite && actor)
				{
					sprite = actor.MC;
				}
				if (sprite && sprite.parent)
				{
					var px:Number = sprite.x + sprite.parent.x;
					if (px < left + 40)
					{
						left = px - 40;
					}
				}
				cam.CornerX = left;
				cam.forceInBounds();
			}
			catch (camErr:Error)
			{
			}
		}

		override public function show():void
		{
			if (!statsName || statsName.length == 0)
			{
				statsName = SimplePaletteData.lastCharacter || "mario";
			}
			try
			{
				PaletteMakerUtils.showPaletteMakerLoadingScreen(statsName, false);
			}
			catch (lsErr:*)
			{
			}
			try
			{
				if (Ssf2.MenuController && Ssf2.MenuController.vaultMenu)
				{
					Ssf2.MenuController.vaultMenu.removeSelf();
				}
			}
			catch (vaultErr:Error)
			{
			}
			destroySimpleView();
			simpleView = new SimplePaletteView(statsName, exitSimpleMode);
			super.show();
			if (m_subMenu)
			{
				m_subMenu.visible = false;
			}
			m_container.addChild(simpleView);
			sessionActive = true;
			try
			{
				Ssf2.SoundQueue.instance.playSoundEffect("menu_select");
			}
			catch (sfxErr:*)
			{
			}
		}

		override public function removeSelf():void
		{
			if (simpleView != null)
			{
				if (simpleView.isSuspendedForOverlay())
				{
					super.removeSelf();
					return;
				}
				destroySimpleView();
			}
			sessionActive = false;
			super.removeSelf();
		}

		public function switchSimpleCharacter(newStatsName:String):void
		{
			if (!newStatsName || newStatsName.length == 0)
			{
				return;
			}
			statsName = newStatsName;
			destroySimpleView();
			simpleView = new SimplePaletteView(statsName, exitSimpleMode);
			if (m_subMenu)
			{
				m_subMenu.visible = false;
			}
			m_container.addChild(simpleView);
			sessionActive = true;
		}

		private function destroySimpleView():void
		{
			if (simpleView)
			{
				try
				{
					simpleView.dispose();
				}
				catch (dErr:*)
				{
				}
				if (simpleView.parent)
				{
					simpleView.parent.removeChild(simpleView);
				}
				simpleView = null;
			}
			if (m_subMenu)
			{
				m_subMenu.visible = true;
			}
		}

		private function exitSimpleMode():void
		{
			destroySimpleView();
			sessionActive = false;
			statsName = null;
			Ssf2.MenuController.disposeAllMenus(true);
			Ssf2.MenuController.vaultMenu.show();
			try
			{
				Ssf2.SoundQueue.instance.playSoundEffect("menu_back");
			}
			catch (sfxErr:*)
			{
			}
		}

		// Legacy VaultMenu compatibility no-ops (SimplePaletteView loads live sprites on demand)
		public function warmDiscoverCache(charName:String = null):void {}
		public function warmUniqueSpriteCache(charName:String = null):void {}
		public function warmUniqueSpriteCacheIncrementalStart(charName:String = null):Boolean { return false; }
		public function warmUniqueSpriteCacheIncrementalStep():Boolean { return false; }
		public function batchRegenerateAllColorSheets():void {}
	}
}
