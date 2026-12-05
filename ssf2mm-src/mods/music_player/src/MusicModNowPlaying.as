package
{
	import flash.display.DisplayObjectContainer;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.events.TimerEvent;
	import flash.media.Sound;
	import flash.text.TextField;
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
			var host:DisplayObjectContainer;
			var via:String;
			if (!songName || songName.length < 1)
			{
				EngineRefs.gameLog("[music_player] song hud empty");
				return;
			};
			EngineRefs.gameLog("[music_player] song hud title=" + songName);
			GC = EngineRefs.ssf2("controllers.GameController");
			hud = GC ? GC["hud"] : null;
			// Stock path works for library song names; custom 0.9b titles throw #1069.
			if (hud)
			{
				try
				{
					if (hud["displayMusicInfo"])
					{
						hud["displayMusicInfo"](songName);
						EngineRefs.gameLog("[music_player] song hud via=hud");
						return;
					};
				}
				catch (hudErr:*)
				{
					EngineRefs.gameLog("[music_player] song hud via=hud-err " + hudErr);
				};
			}
			else
			{
				EngineRefs.gameLog("[music_player] song hud via=no-hud");
			};
			// Never read hud["music_info"] — sealed HudMenu throws #1069. Parent a
			// library clone onto the hud (above the match) or Main.Root as fallback.
			host = hud as DisplayObjectContainer;
			via = host ? "hud-mount" : "root";
			if (mountLibraryMusicInfo(host, songName))
			{
				EngineRefs.gameLog("[music_player] song hud via=" + via);
				return;
			};
			if (host && mountLibraryMusicInfo(null, songName))
			{
				EngineRefs.gameLog("[music_player] song hud via=root");
			};
		}

		/** Clone menu_hud.music_info onto host (or Main.Root when host is null). */
		private function mountLibraryMusicInfo(host:DisplayObjectContainer, songName:String):Boolean
		{
			var MainCls:*;
			var RM:*;
			var root:*;
			var musicInfo:MovieClip;
			var hudMC:MovieClip;
			var wrap:Sprite;
			var t:Timer;
			var parent:DisplayObjectContainer;
			try
			{
				MainCls = EngineRefs.ssf2("Main");
				RM = EngineRefs.ssf2("util.ResourceManager");
				root = MainCls ? MainCls["Root"] : null;
				parent = host ? host : (root as DisplayObjectContainer);
				if (!parent || !RM)
				{
					return (false);
				};
				try
				{
					wrap = parent.getChildByName("music_player_music_hud") as Sprite;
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
					return (false);
				};
				musicInfo = hudMC["music_info"] as MovieClip;
				if (!musicInfo)
				{
					return (false);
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
				parent.addChild(wrap);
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
				return (titleText(musicInfo).length > 0);
			}
			catch (err:*)
			{
				EngineRefs.gameLog("[music_player] song hud mount-err " + err);
				return (false);
			};
			return (false);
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

		/** Put a dropped first letter back. Do not touch sealed TextField dynamic props. */
		public static function restoreSongTitle(host:*, songName:String):void
		{
			var tf:TextField;
			var shown:String;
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
