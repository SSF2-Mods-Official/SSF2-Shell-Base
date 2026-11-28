package
{
	import flash.display.Loader;
	import flash.events.Event;
	import flash.events.IOErrorEvent;
	import flash.events.SecurityErrorEvent;
	import flash.system.ApplicationDomain;
	import flash.system.LoaderContext;
	import flash.utils.ByteArray;
	import flash.utils.Dictionary;
	import flash.utils.setTimeout;

	/**
	 * Puts default-package SSF2Event + SSF2API + InteractiveSprite on a target
	 * ApplicationDomain so timeline Multinames resolve. Engine inject alone
	 * does not stop #1065; character-domain ensure covers merges that never
	 * registered. See Dev Wiki v09b-compat (SSF2Event, bare SSF2API, InteractiveSprite).
	 */
	public class V09bSsf2EventInject
	{
		[Embed(source="../assets/ssf2event_stub.swf", mimeType="application/octet-stream")]
		private static var StubSwf:Class;

		private static var s_started:Boolean = false;
		private static var s_loader:Loader = null;
		private static var s_host:* = null;
		private static var s_pending:Dictionary = new Dictionary();

		public static function install(host:* = null):void
		{
			if (s_started)
			{
				return;
			};
			s_started = true;
			s_host = host;
			// Boot loadBytes(allowCodeImport) into the engine ApplicationDomain freezes
			// AIR for tens of seconds (window Not Responding). Wiki: engine inject does
			// not stop timeline #1065 — ensureInDomain on the character domain does.
			log("[v09b] SSF2Event inject arm=1 via=skip-boot");
			log("[v09b] SSF2Event inject ok=1 via=skip-boot");
		}

		/**
		 * If the character SWF domain lacks default-package SSF2Event, SSF2API,
		 * or InteractiveSprite, load the stub into that domain. Call from
		 * V09bLoad.characters before timelines run.
		 */
		public static function ensureInDomain(domain:ApplicationDomain, id:String = ""):void
		{
			var bareEvent:int;
			var bareApi:int;
			var bareSprite:int;
			var pkg:int;
			var stub:int;
			if (!domain)
			{
				log("[v09b] SSF2Event char id=" + id + " bare=-1 via=no-domain");
				return;
			};
			try
			{
				bareEvent = domain.hasDefinition("SSF2Event") ? 1 : 0;
				bareApi = domain.hasDefinition("SSF2API") ? 1 : 0;
				bareSprite = domain.hasDefinition("InteractiveSprite") ? 1 : 0;
				pkg = domain.hasDefinition("com.mcleodgaming.ssf2api.core.SSF2Event") ? 1 : 0;
				stub = domain.hasDefinition("StubMain") ? 1 : 0;
			}
			catch (err:*)
			{
				log("[v09b] SSF2Event char id=" + id + " err=" + err);
				return;
			};
			if (bareEvent == 1 && bareApi == 1 && bareSprite == 1)
			{
				log("[v09b] SSF2Event char id=" + id + " bare=1 api=1 sprite=1 pkg=" + pkg + " stub=" + stub + " via=have");
				return;
			};
			log("[v09b] SSF2Event char id=" + id + " bare=" + bareEvent + " api=" + bareApi + " sprite=" + bareSprite + " pkg=" + pkg + " stub=" + stub + " via=need");
			loadInto(domain, "char:" + id);
		}

		private static function runLoad():void
		{
			var engineDomain:ApplicationDomain;
			engineDomain = ApplicationDomain.currentDomain;
			if (engineDomain && engineDomain.parentDomain)
			{
				engineDomain = engineDomain.parentDomain;
			};
			if (!engineDomain)
			{
				log("[v09b] SSF2Event inject ok=0 via=no-domain");
				return;
			};
			if (engineDomain.hasDefinition("SSF2Event") && engineDomain.hasDefinition("SSF2API")
				&& engineDomain.hasDefinition("InteractiveSprite"))
			{
				log("[v09b] SSF2Event inject ok=1 via=already");
				return;
			};
			loadInto(engineDomain, "engine");
		}

		private static function loadInto(domain:ApplicationDomain, tag:String):void
		{
			var ctx:LoaderContext;
			var bytes:ByteArray;
			var loader:Loader;
			try
			{
				bytes = new StubSwf() as ByteArray;
				if (!bytes || bytes.length < 1)
				{
					log("[v09b] SSF2Event inject ok=0 via=empty tag=" + tag);
					return;
				};
				loader = new Loader();
				s_pending[loader.contentLoaderInfo] = tag;
				loader.contentLoaderInfo.addEventListener(Event.COMPLETE, onComplete);
				loader.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR, onError);
				loader.contentLoaderInfo.addEventListener(SecurityErrorEvent.SECURITY_ERROR, onSecurity);
				ctx = new LoaderContext(false, domain);
				ctx.allowCodeImport = true;
				if (tag == "engine")
				{
					s_loader = loader;
				};
				log("[v09b] SSF2Event inject start bytes=" + bytes.length + " tag=" + tag);
				loader.loadBytes(bytes, ctx);
			}
			catch (err:*)
			{
				log("[v09b] SSF2Event inject ok=0 via=throw tag=" + tag + " err=" + err);
			};
		}

		private static function log(line:String):void
		{
			try
			{
				if (s_host && ("appendGameLog" in s_host))
				{
					s_host.appendGameLog(line);
					return;
				};
			}
			catch (_:*)
			{
			};
			try
			{
				ssf2mm.shared.EngineRefs.gameLog(line);
			}
			catch (_2:*)
			{
			};
		}

		private static function onComplete(e:Event):void
		{
			var ok:int;
			var dom:ApplicationDomain;
			var tag:String;
			ok = 0;
			tag = "domain";
			try
			{
				if (e && e.target && s_pending[e.target] != null)
				{
					tag = String(s_pending[e.target]);
					delete s_pending[e.target];
				};
				dom = e && e.target ? e.target.applicationDomain as ApplicationDomain : null;
				if (dom && dom.hasDefinition("SSF2Event") && dom.hasDefinition("SSF2API")
					&& dom.hasDefinition("InteractiveSprite"))
				{
					ok = 1;
				}
				else if (dom)
				{
					log("[v09b] SSF2Event inject partial event=" + (dom.hasDefinition("SSF2Event") ? 1 : 0)
						+ " api=" + (dom.hasDefinition("SSF2API") ? 1 : 0)
						+ " sprite=" + (dom.hasDefinition("InteractiveSprite") ? 1 : 0) + " via=" + tag);
				};
			}
			catch (_:*)
			{
			};
			log("[v09b] SSF2Event inject ok=" + ok + " via=" + tag);
		}

		private static function onError(e:IOErrorEvent):void
		{
			var tag:String;
			tag = "io";
			try
			{
				if (e && e.target && s_pending[e.target] != null)
				{
					tag = "io:" + String(s_pending[e.target]);
					delete s_pending[e.target];
				};
			}
			catch (_:*)
			{
			};
			log("[v09b] SSF2Event inject ok=0 via=" + tag);
		}

		private static function onSecurity(e:SecurityErrorEvent):void
		{
			var tag:String;
			tag = "security";
			try
			{
				if (e && e.target && s_pending[e.target] != null)
				{
					tag = "security:" + String(s_pending[e.target]);
					delete s_pending[e.target];
				};
			}
			catch (_:*)
			{
			};
			log("[v09b] SSF2Event inject ok=0 via=" + tag);
		}
	}
}
