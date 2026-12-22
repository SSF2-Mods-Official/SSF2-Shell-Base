package
{
	import flash.display.Loader;
	import flash.events.Event;
	import flash.events.IOErrorEvent;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.media.Sound;
	import flash.media.SoundTransform;
	import flash.net.URLRequest;
	import flash.system.ApplicationDomain;
	import flash.system.LoaderContext;
	import flash.utils.ByteArray;
	import ssf2mm.shared.EngineRefs;

	/**
	 * Local file playback (uploads / folders) through flash.media.Sound.
	 */
	public class MusicModLocalPlayback
	{
		private var mod:MusicPlayerMod;
		private var m_stageLoader:Loader;
		private var m_stagePath:String;
		private var m_stageDomain:ApplicationDomain;
		private var m_stageToken:int;
		private var m_stageClass:String;
		private var m_stageTrack:String;

		public function MusicModLocalPlayback(owner:MusicPlayerMod)
		{
			mod = owner;
		}

		internal function localFileFor(trackId:String):String
		{
			var meta:Object;
			var file:File;
			var dir:File;
			var list:Array;
			var i:int;
			var name:String;
			if (!trackId)
			{
				return (null);
			};
			meta = mod.m_catalog && mod.m_catalog.songMeta ? mod.m_catalog.songMeta[trackId] : null;
			if (meta && meta.file)
			{
				file = new File(String(meta.file));
				if (file.exists)
				{
					if (MusicCatalog.isRawTrackTitle(String(meta.title || ""), trackId))
					{
						var cachedUpMeta:Object = mod.m_catalog.songMeta["bgm_upload_" + trackId];
						var healedTitle:String = (cachedUpMeta && cachedUpMeta.title && !MusicCatalog.isRawTrackTitle(String(cachedUpMeta.title), trackId))
							? String(cachedUpMeta.title)
							: MusicCatalog.formatTrackTitle(file.name);
						meta.title = healedTitle;
					};
					return (file.nativePath);
				};
			};
			try
			{
				dir = MusicSongLibrary.uploadedDir();
				if (!dir.exists)
				{
					return (null);
				};
				list = dir.getDirectoryListing();
				i = 0;
				while (list && i < list.length)
				{
					file = list[i] as File;
					i++;
					if (!file)
					{
						continue;
					};
					name = file.name ? String(file.name) : "";
					if (name.indexOf(trackId + ".") == 0)
					{
						if (mod.m_catalog && mod.m_catalog.songMeta)
						{
							var cleanTitle:String = "";
							var upMeta:Object = mod.m_catalog.songMeta["bgm_upload_" + trackId];
							if (upMeta && upMeta.title && !MusicCatalog.isRawTrackTitle(String(upMeta.title), trackId))
							{
								cleanTitle = String(upMeta.title);
							};
							if (!cleanTitle)
							{
								cleanTitle = MusicCatalog.formatTrackTitle(name);
							};
							if (!mod.m_catalog.songMeta[trackId])
							{
								mod.m_catalog.songMeta[trackId] = {
									"title": cleanTitle,
									"artist": "",
									"linkage": trackId,
									"hydrated": true,
									"file": file.nativePath
								};
							}
							else
							{
								mod.m_catalog.songMeta[trackId].file = file.nativePath;
								if (MusicCatalog.isRawTrackTitle(String(mod.m_catalog.songMeta[trackId].title || ""), trackId))
								{
									mod.m_catalog.songMeta[trackId].title = cleanTitle;
								};
							};
						};
						return (file.nativePath);
					};
				};
			}
			catch (err:*)
			{
			};
			return (null);
		}

		internal function stopLocalPlayback():void
		{
			m_stageToken++;
			if (mod.m_localChannel)
			{
				try
				{
					mod.m_localChannel.removeEventListener(Event.SOUND_COMPLETE, onLocalSoundDone);
				}
				catch (rmErr:*)
				{
				};
				try
				{
					mod.m_localChannel.stop();
				}
				catch (err:*)
				{
				};
				mod.m_localChannel = null;
			};
			if (mod.m_localSound && mod.m_localSound.hasEventListener(Event.COMPLETE))
			{
				mod.m_localSound.removeEventListener(Event.COMPLETE, onLocalSoundReady);
				mod.m_localSound.removeEventListener(Event.ID3, onLocalId3);
				mod.m_localSound.removeEventListener(IOErrorEvent.IO_ERROR, onLocalSoundError);
				if (mod.m_localSound.bytesTotal <= 0 || mod.m_localSound.bytesLoaded < mod.m_localSound.bytesTotal)
				{
					try
					{
						mod.m_localSound.close();
					}
					catch (closeErr:*)
					{
					};
				};
			};
			mod.m_localSound = null;
		}

		internal function playLocalTrack(trackId:String, path:String, startPos:Number = 0):void
		{
			try
			{
				loadLocalTrack(trackId, path, startPos);
			}
			catch (err:*)
			{
				trace("[music_player] local load failed (" + trackId + "): " + err);
			};
		}

		/** Play one Sound class exported by an expansion stage SWF. */
		internal function playStageSound(trackId:String, meta:Object):void
		{
			var path:String;
			var className:String;
			var title:String;
			var SQ:*;
			path = meta && meta.v09bFile ? String(meta.v09bFile) : "";
			className = meta && meta.v09bClass ? String(meta.v09bClass) : "";
			if (!path || !className)
			{
				mod.notify("Music Player: missing stage song");
				return;
			};
			stopLocalPlayback();
			m_stageToken++;
			mod.m_expectAdvance = false;
			mod.m_nowPlaying.setBgmHold(true);
			try
			{
				SQ = EngineRefs.ssf2("audio.SoundQueue");
				if (SQ && SQ.instance && SQ.instance.stopMusic)
				{
					SQ.instance.stopMusic();
				};
			}
			catch (stopErr:*)
			{
			};
			title = meta.title ? String(meta.title) : MusicStageSounds.titleFor(className);
			mod.m_nowPlaying.announceSongHud(title);
			mod.m_currentMusicId = trackId;
			mod.m_currentTitle = title;
			mod.m_paused = false;
			mod.m_pausePos = 0;
			mod.m_duration = 0;
			mod.m_nowPlaying.publishNowPlaying();
			m_stageClass = className;
			m_stageTrack = trackId;
			if (m_stageDomain && m_stagePath == path)
			{
				startStageClass(m_stageToken);
				return;
			};
			loadStageSwf(path, m_stageToken);
		}

		private function loadStageSwf(path:String, token:int):void
		{
			var file:File;
			var stream:FileStream;
			var bytes:ByteArray;
			var ctx:LoaderContext;
			file = new File(path);
			if (!file.exists)
			{
				mod.notify("Music Player: stage file missing");
				return;
			};
			bytes = new ByteArray();
			stream = new FileStream();
			try
			{
				stream.open(file, FileMode.READ);
				stream.readBytes(bytes);
			}
			catch (err:*)
			{
				trace("[music_player] stage sound read failed (" + path + "): " + err);
				return;
			}
			finally
			{
				try
				{
					stream.close();
				}
				catch (closeErr:*)
				{
				};
			};
			m_stagePath = path;
			m_stageDomain = new ApplicationDomain(null);
			m_stageLoader = new Loader();
			ctx = new LoaderContext(false, m_stageDomain);
			ctx.allowCodeImport = true;
			m_stageLoader.contentLoaderInfo.addEventListener(Event.COMPLETE, function (e:Event):void
			{
				if (token != m_stageToken)
				{
					return;
				};
				startStageClass(token);
			});
			m_stageLoader.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR, function (e:IOErrorEvent):void
			{
				trace("[music_player] stage sound load failed: " + e.text);
			});
			try
			{
				m_stageLoader.loadBytes(bytes, ctx);
			}
			catch (loadErr:*)
			{
				trace("[music_player] stage sound load failed: " + loadErr);
			};
		}

		private function startStageClass(token:int):void
		{
			var cls:Class;
			var snd:Sound;
			var loops:int;
			if (token != m_stageToken || !m_stageDomain || !m_stageClass)
			{
				return;
			};
			try
			{
				if (!m_stageDomain.hasDefinition(m_stageClass))
				{
					trace("[music_player] stage sound missing class=" + m_stageClass);
					return;
				};
				cls = m_stageDomain.getDefinition(m_stageClass) as Class;
				snd = new cls() as Sound;
			}
			catch (err:*)
			{
				trace("[music_player] stage sound play failed: " + err);
				return;
			};
			if (!snd)
			{
				return;
			};
			mod.m_localSound = snd;
			mod.m_duration = snd.length;
			loops = mod.m_repeatOne ? 9999 : 0;
			try
			{
				playLocalSound(snd, 0, loops);
				mod.m_expectAdvance = !mod.m_repeatOne;
			}
			catch (channelErr:*)
			{
				trace("[music_player] stage sound channel failed: " + channelErr);
			};
			mod.m_nowPlaying.publishNowPlaying();
			if (mod.m_announceHud)
			{
				mod.m_announceHud = false;
				mod.m_nowPlaying.announceSongHud(mod.m_currentTitle || m_stageTrack);
			};
			trace("[music_player] stage sound id=" + m_stageTrack + " class=" + m_stageClass);
		}

		private function loadLocalTrack(trackId:String, path:String, startPos:Number):void
		{
			var file:File;
			var title:String;
			var SQ:*;
			var playable:File;
			if (!path)
			{
				mod.notify("Music Player: missing file for " + trackId);
				return;
			};
			file = new File(path);
			if (!file.exists)
			{
				mod.notify("Music Player: missing file for " + trackId);
				return;
			};
			if (!MusicUploadTranscode.isFlashMp3(file))
			{
				playable = new File(file.nativePath.replace(/\.[^.]+$/, "") + ".mp3");
				if (playable.nativePath == file.nativePath)
				{
					playable = new File(file.nativePath + ".flash.mp3");
				};
				mod.notify("Converting to MP3…");
				MusicUploadTranscode.ensureFlashMp3(file, playable, function (out:File):void
				{
					if (mod.m_catalog && mod.m_catalog.songMeta && mod.m_catalog.songMeta[trackId])
					{
						mod.m_catalog.songMeta[trackId].file = out.nativePath;
						mod.m_catalog.songMeta[trackId].durationMs = 0;
					};
					playLocalTrack(trackId, out.nativePath, startPos);
				}, function (msg:String):void
				{
					mod.notify(msg || "Could not convert audio");
				});
				return;
			};
			stopLocalPlayback();
			mod.m_expectAdvance = false;
			mod.m_nowPlaying.setBgmHold(true);
			try
			{
				SQ = EngineRefs.ssf2("audio.SoundQueue");
				if (SQ && SQ.instance && SQ.instance.stopMusic)
				{
					SQ.instance.stopMusic();
				};
			}
			catch (stopErr:*)
			{
			};
			title = mod.m_catalog ? mod.m_catalog.songTitle(trackId) : "";
			if (!title || MusicCatalog.isRawTrackTitle(title, trackId))
			{
				title = MusicCatalog.formatTrackTitle(path.split("\\").pop().split("/").pop());
			};
			mod.m_currentMusicId = trackId;
			mod.m_currentTitle = title;
			mod.m_paused = false;
			mod.m_pausePos = startPos;
			mod.m_duration = 0;
			mod.m_nowPlaying.publishNowPlaying();
			mod.m_localSound = new Sound();
			mod.m_localSound.addEventListener(Event.COMPLETE, onLocalSoundReady);
			mod.m_localSound.addEventListener(Event.ID3, onLocalId3);
			mod.m_localSound.addEventListener(IOErrorEvent.IO_ERROR, onLocalSoundError);
			try
			{
				mod.m_localSound.load(new URLRequest(file.url));
			}
			catch (err:*)
			{
				trace("[music_player] local play failed: " + err);
				mod.notify("Music Player: could not play " + title);
			};
		}

		private function onLocalSoundReady(e:Event):void
		{
			var loops:int;
			if (!mod.m_localSound || e.target != mod.m_localSound)
			{
				return;
			};
			mod.m_duration = mod.m_localSound.length;
			if (mod.m_catalog && mod.m_currentMusicId && mod.m_catalog.songMeta[mod.m_currentMusicId] && mod.m_duration > 0)
			{
				mod.m_catalog.songMeta[mod.m_currentMusicId].durationMs = mod.m_duration;
			};
			loops = mod.m_matchLoopMs >= 0 ? 0 : (mod.m_repeatOne ? 9999 : 0);
			try
			{
				playLocalSound(mod.m_localSound, mod.m_pausePos, loops);
				mod.m_expectAdvance = !mod.m_repeatOne && mod.m_matchLoopMs < 0;
			}
			catch (err:*)
			{
				trace("[music_player] local channel failed: " + err);
			};
			mod.m_expectAdvance = mod.m_matchLoopMs < 0 && !mod.m_repeatOne;
			mod.m_nowPlaying.publishNowPlaying();
			mod.registerMenu();
			if (mod.m_announceHud)
			{
				mod.m_announceHud = false;
				mod.m_nowPlaying.announceSongHud(mod.m_currentTitle || mod.m_currentMusicId);
			}
			else
			{
				EngineRefs.gameLog("[music_player] local ready no-hud id=" + mod.m_currentMusicId);
			};
		}

		private function onLocalId3(e:Event):void
		{
			var info:*;
			var meta:Object;
			if (!mod.m_localSound || !mod.m_currentMusicId || !mod.m_catalog)
			{
				return;
			};
			try
			{
				info = mod.m_localSound.id3;
			}
			catch (err:*)
			{
				return;
			};
			if (!info)
			{
				return;
			};
			meta = mod.m_catalog.songMeta[mod.m_currentMusicId];
			if (!meta)
			{
				return;
			};
			if (!meta.renamed && info.songName && String(info.songName).length > 0)
			{
				meta.title = String(info.songName);
				mod.m_currentTitle = meta.title;
			};
			if (info.artist && String(info.artist).length > 0)
			{
				meta.artist = String(info.artist);
			};
			mod.m_nowPlaying.publishNowPlaying();
		}

		private function onLocalSoundError(e:IOErrorEvent):void
		{
			trace("[music_player] local io error: " + (e ? e.text : ""));
			mod.notify("Music Player: could not read uploaded song");
		}

		private function onLocalSoundDone(e:Event):void
		{
			if (mod.m_paused)
			{
				return;
			};
			// Channel was swapped/stopped for an intentional skip — ignore late complete.
			if (!mod.m_localSound || (e && e.target && e.target != mod.m_localChannel))
			{
				return;
			};
			if (mod.m_matchLoopMs >= 0 && mod.m_localSound)
			{
				try
				{
					if (mod.m_localChannel)
					{
						mod.m_localChannel.removeEventListener(Event.SOUND_COMPLETE, onLocalSoundDone);
					};
					playLocalSound(mod.m_localSound, mod.m_matchLoopMs, 0);
				}
				catch (err:*)
				{
				};
				return;
			};
			if (mod.m_holdAdvance && (mod.m_match.isInMatch() || mod.m_match.isResultsMenuOnscreen()))
			{
				return;
			};
			if (mod.m_repeatOne || menuSongRestarts())
			{
				if (mod.m_localSound)
				{
					try
					{
						if (mod.m_localChannel)
						{
							mod.m_localChannel.removeEventListener(Event.SOUND_COMPLETE, onLocalSoundDone);
						};
						playLocalSound(mod.m_localSound, mod.m_matchLoopMs >= 0 ? mod.m_matchLoopMs : 0, 0);
						return;
					}
					catch (repErr:*)
					{
					};
				};
			};
			if (!mod.m_transport.ensurePlaybackQueue())
			{
				if (mod.m_menuPlayback && mod.m_localSound)
				{
					try
					{
						if (mod.m_localChannel)
						{
							mod.m_localChannel.removeEventListener(Event.SOUND_COMPLETE, onLocalSoundDone);
						};
						playLocalSound(mod.m_localSound, mod.m_matchLoopMs >= 0 ? mod.m_matchLoopMs : 0, 0);
					}
					catch (menuRepErr:*)
					{
					};
					return;
				};
				mod.m_nowPlaying.setBgmHold(false);
				return;
			};
			mod.m_announceHud = true;
			mod.m_transport.playNext();
		}

		/** One Menu Music song restarts. Two or more advance on SOUND_COMPLETE. Match music does not. */
		private function menuSongRestarts():Boolean
		{
			var id:String;
			var songs:Array;
			var next:String;
			var inMenuPlaylist:Boolean;
			id = mod.m_currentMusicId ? String(mod.m_currentMusicId) : "";
			if (!id)
			{
				return (false);
			};
			songs = null;
			if (mod.m_store && mod.m_store.menuMusicEnabled())
			{
				songs = mod.m_store.songsForPlaylist(MusicPlaylistStore.MENU_PLAYLIST_ID);
			};
			inMenuPlaylist = Boolean(songs && songs.length > 0 && songs.indexOf(MusicPacks.canonicalTrackId(id)) >= 0
				&& !mod.m_match.isInMatch() && !mod.m_match.isResultsMenuOnscreen());
			if (!mod.m_menuPlayback && !inMenuPlaylist)
			{
				return (false);
			};
			if (!inMenuPlaylist && !(id == mod.m_pinnedMenuId || MenuReplay.isStockMenu(id)))
			{
				return (false);
			};
			next = MenuReplay.nextId(id, songs);
			if (next && next != id)
			{
				trace("[music_player] menu playlist next id=" + next);
				return (false);
			};
			return (true);
		}

		/** Start a local BGM Sound at startMs on the bgm transform; SOUND_COMPLETE drives playlist advance / loop. */
		internal function playLocalSound(snd:*, startMs:Number, loops:int):void
		{
			var SQ:*;
			try
			{
				SQ = EngineRefs.ssf2("audio.SoundQueue");
				if (SQ && SQ.instance && SQ.instance.stopMusic)
				{
					if (mod.m_transport)
					{
						mod.m_transport.setIgnoringStop(true);
					};
					try
					{
						SQ.instance.stopMusic();
					}
					finally
					{
						if (mod.m_transport)
						{
							mod.m_transport.setIgnoringStop(false);
						};
					};
				};
			}
			catch (sqStopErr:*)
			{
			};
			if (mod.m_localChannel)
			{
				try
				{
					mod.m_localChannel.removeEventListener(Event.SOUND_COMPLETE, onLocalSoundDone);
				}
				catch (rmErr:*)
				{
				};
				try
				{
					mod.m_localChannel.stop();
				}
				catch (stopErr:*)
				{
				};
				mod.m_localChannel = null;
			};
			mod.m_localChannel = snd.play(startMs, loops, bgmTransform());
			if (mod.m_localChannel)
			{
				mod.m_localChannel.addEventListener(Event.SOUND_COMPLETE, onLocalSoundDone);
			};
		}

		/** Match SoundQueue BGM level — bare Sound.play defaults to 1.0 and jumps louder. */
		private function bgmTransform():SoundTransform
		{
			var vol:Number;
			var SD:*;
			vol = 1;
			try
			{
				SD = EngineRefs.ssf2("util.SaveData");
				if (SD && SD["BGVolumeLevel"] != null)
				{
					vol = Number(SD["BGVolumeLevel"]);
				};
			}
			catch (err:*)
			{
			};
			if (!(vol >= 0))
			{
				vol = 1;
			};
			if (vol > 1)
			{
				vol = 1;
			};
			return (new SoundTransform(vol));
		}
	}
}
