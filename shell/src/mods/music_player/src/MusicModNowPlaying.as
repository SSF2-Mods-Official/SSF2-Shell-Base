package
{
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.events.TimerEvent;
	import flash.media.Sound;
	import flash.text.TextField;
	import flash.text.TextFormat;
	import flash.utils.Timer;
	import ssf2mm.shared.EngineRefs;

	/**
	 * Now-playing publish, ssf2_stream BGM hold flag, and the in-game song HUD.
	 */
	public class MusicModNowPlaying
	{
		private var mod:MusicPlayerMod;
		/** Tell ssf2_stream menu music to stand down while jukebox owns BGM (incl. local Sound). */
		private static const FLAG_BGM_HOLD:String = "music_player.bgm_hold";

		public function MusicModNowPlaying(owner:MusicPlayerMod)
		{
			mod = owner;
		}

		internal function publishNowPlaying():void
		{
			try
			{
				if (mod.m_host && mod.m_host.setSessionFlag is Function)
				{
					mod.m_host.setSessionFlag("music_player.now_playing", mod.m_currentTitle || "");
					mod.m_host.setSessionFlag("music_player.now_id", mod.m_currentMusicId || "");
				};
			}
			catch (err:*)
			{
			};
			setBgmHold(Boolean(mod.m_currentMusicId) && !mod.m_paused);
		}

		/** Menu BGM (ssf2_stream) must not layer over jukebox local/SoundQueue playback. */
		internal function setBgmHold(on:Boolean):void
		{
			try
			{
				if (mod.m_host && mod.m_host.setSessionFlag is Function)
				{
					mod.m_host.setSessionFlag(FLAG_BGM_HOLD, on ? true : null);
				};
			}
			catch (err:*)
			{
			};
		}

		/** Same music_info clip HudMenu uses in-match (and stream uses for previews). */
		internal function announceSongHud(songName:String):void
		{
			var GC:*;
			var hud:*;
			var MainCls:*;
			var RM:*;
			var root:*;
			var musicInfo:MovieClip;
			var hudMC:MovieClip;
			var wrap:Sprite;
			var t:Timer;
			if (!songName || songName.length < 1)
			{
				EngineRefs.gameLog("[music_player] song hud empty");
				return;
			};
			EngineRefs.gameLog("[music_player] song hud title=" + songName);
			GC = EngineRefs.ssf2("controllers.GameController");
			hud = GC ? GC["hud"] : null;
			if (hud)
			{
				try
				{
					hookSongTitle(hud);
					if (hud["displayMusicInfo"])
					{
						hud["displayMusicInfo"](songName);
					};
					restoreSongTitle(hud, songName);
					playMusicInfoClip(hud["music_info"] as MovieClip);
					EngineRefs.gameLog("[music_player] song hud via=hud field=" + titleText(hud));
					if (titleText(hud).length > 0)
					{
						return;
					};
				}
				catch (hudErr:*)
				{
					EngineRefs.gameLog("[music_player] song hud via=hud-err " + hudErr);
				};
				try
				{
					if (driveHudMusicInfo(hud, songName))
					{
						EngineRefs.gameLog("[music_player] song hud via=hud-clip field=" + titleText(hud));
						return;
					};
				}
				catch (clipErr:*)
				{
					EngineRefs.gameLog("[music_player] song hud via=hud-clip-err " + clipErr);
				};
			}
			else
			{
				EngineRefs.gameLog("[music_player] song hud via=no-hud");
			};
			try
			{
				MainCls = EngineRefs.ssf2("Main");
				RM = EngineRefs.ssf2("util.ResourceManager");
				root = MainCls ? MainCls["Root"] : null;
				if (!root || !RM)
				{
					EngineRefs.gameLog("[music_player] song hud via=no-root");
					return;
				};
				try
				{
					wrap = root.getChildByName("music_player_music_hud") as Sprite;
					if (wrap && wrap.parent)
					{
						wrap.parent.removeChild(wrap);
					};
				}
				catch (rmErr:*)
				{
				};
				hudMC = RM["getLibraryMC"]("menu_hud") as MovieClip;
				if (!hudMC || !hudMC["music_info"])
				{
					EngineRefs.gameLog("[music_player] song hud via=no-music-info");
					return;
				};
				musicInfo = hudMC["music_info"] as MovieClip;
				if (!musicInfo)
				{
					EngineRefs.gameLog("[music_player] song hud via=no-music-info");
					return;
				};
				try
				{
					if (musicInfo.parent)
					{
						musicInfo.parent.removeChild(musicInfo);
					};
				}
				catch (detachErr:*)
				{
				};
				wrap = new Sprite();
				wrap.name = "music_player_music_hud";
				wrap.mouseEnabled = false;
				wrap.mouseChildren = false;
				musicInfo.mouseEnabled = false;
				musicInfo.mouseChildren = false;
				try
				{
					musicInfo["music_info_bar"]["music_info_txt"].text = songName;
					restoreSongTitle(musicInfo, songName);
				}
				catch (txtErr:*)
				{
				};
				playMusicInfoClip(musicInfo);
				wrap.addChild(musicInfo);
				root.addChild(wrap);
				EngineRefs.gameLog("[music_player] song hud via=root field=" + titleText(musicInfo));
				t = new Timer(4000, 1);
				t.addEventListener(TimerEvent.TIMER, function (e:TimerEvent):void
				{
					try
					{
						if (wrap && wrap.parent)
						{
							wrap.parent.removeChild(wrap);
						};
					}
					catch (gone:*)
					{
					};
				});
				t.start();
			}
			catch (menuHudErr:*)
			{
				EngineRefs.gameLog("[music_player] song hud via=root-err " + menuHudErr);
			};
		}

		/** Write the title onto the live HudMenu music_info when displayMusicInfo throws (#1069). */
		private function driveHudMusicInfo(hud:*, songName:String):Boolean
		{
			var musicInfo:MovieClip;
			if (!hud || !songName)
			{
				return (false);
			};
			musicInfo = hud["music_info"] as MovieClip;
			if (!musicInfo)
			{
				return (false);
			};
			try
			{
				musicInfo["music_info_bar"]["music_info_txt"].text = songName;
			}
			catch (txtErr:*)
			{
			};
			restoreSongTitle(hud, songName);
			playMusicInfoClip(musicInfo);
			return (titleText(hud).length > 0);
		}

		private function playMusicInfoClip(musicInfo:MovieClip):void
		{
			if (!musicInfo)
			{
				return;
			};
			try
			{
				musicInfo.visible = true;
				musicInfo.gotoAndPlay(2);
			}
			catch (playErr:*)
			{
			};
		}

		private function titleText(host:*):String
		{
			var tf:TextField;
			tf = titleField(host);
			return tf && tf.text ? String(tf.text) : "";
		}

		/** Later engine calls use the same hud, so the title fix stays on it. */
		private function hookSongTitle(hud:*):void
		{
			var orig:*;
			if (!hud || hud["ssf2mmSongHud"] || !(hud["displayMusicInfo"] is Function))
			{
				return;
			};
			orig = hud["displayMusicInfo"];
			hud["displayMusicInfo"] = function (songName:String):*
			{
				var full:String;
				var result:*;
				full = songName == null ? "" : String(songName);
				try
				{
					result = (orig as Function).apply(hud, [full]);
				}
				catch (origErr:*)
				{
				};
				restoreSongTitle(hud, full);
				playMusicInfoClip(hud["music_info"] as MovieClip);
				return (result);
			};
			hud["ssf2mmSongHud"] = true;
		}

		/** Put a dropped first letter back, and inset the line so the glyph clears the note icon. */
		public static function restoreSongTitle(host:*, songName:String):void
		{
			var tf:TextField;
			var shown:String;
			var fmt:TextFormat;
			var margin:int;
			try
			{
				tf = titleField(host);
				if (!tf || !songName)
				{
					return;
				};
				shown = tf.text ? String(tf.text) : "";
				if (shown != songName)
				{
					tf.text = songName;
				};
				tf.scrollH = 0;
				// TextField is sealed — never set dynamic props (that was Error #1069).
				fmt = tf.defaultTextFormat;
				margin = int(fmt.leftMargin);
				if (margin < 6)
				{
					fmt.leftMargin = margin + 6;
					tf.defaultTextFormat = fmt;
					tf.setTextFormat(fmt);
				};
			}
			catch (err:*)
			{
			};
		}

		private static function titleField(host:*):TextField
		{
			var info:*;
			var bar:*;
			try
			{
				if (!host)
				{
					return (null);
				};
				info = host["music_info"];
				if (info)
				{
					bar = info["music_info_bar"];
					if (bar)
					{
						return (bar["music_info_txt"] as TextField);
					};
				};
				bar = host["music_info_bar"];
				if (bar)
				{
					return (bar["music_info_txt"] as TextField);
				};
			}
			catch (err:*)
			{
			};
			return (null);
		}
	}
}
