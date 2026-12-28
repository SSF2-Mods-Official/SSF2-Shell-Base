package
{
	import flash.display.Sprite;

	import ssf2mm.shared.EngineRefs;

	/**
	 * 0.9b characters and stages. Character Ext/API live in this mod. Engine
	 * V9B gameplay uses existing ModHost hooks first; Character.as patches stay
	 * limited to doors that hooks cannot reach (clank today).
	 */
	public class V09bMod extends Sprite
	{
		private var m_host:*;

		public function onBoot(host:*):void
		{
			m_host = host;
			if (!host)
			{
				return;
			};
			try
			{
				if ("appendGameLog" in host)
				{
					host.appendGameLog("[v09b] boot tip=ssf2event");
				};
			}
			catch (_:*)
			{
			};
			V09bSsf2EventInject.install(host);
			host.patch("v09b.characters", V09bLoad.characters);
			host.patch("v09b.rebind", V09bLoad.rebind);
			host.patch("v09b.prepareStage", V09bLoad.prepareStage);
			host.patch("v09b.dressStage", V09bStage.dress);
			host.patch("v09b.clankDamage", V09bClank.damage);
			host.patch("v09b.fsHud", V09bLoad.fsHud);
			host.patch("v09b.stageMusic", V09bStage.currentMusic);
			host.patch("v09b.backgroundClips", V09bStage.backgroundClips);
			host.patch("v09b.resolveFormName", V09bLoad.resolveFormName);
			host.patch("v09b.origStatsName", V09bLoad.origStatsName);
			host.patch("v09b.transformRecord", V09bLoad.transformRecord);
			host.addHook("RESOURCE_LOADED", V09bHooks.onResourceLoaded);
			host.addHook("AFTER_CHARACTER_SPAWN", V09bHooks.onCharacterSpawn);
			host.addHook("BEFORE_HEALTHBOX_PAINT", V09bHooks.onHealthBoxPaint);
		}

		public function onBootEnd():void
		{
			if (!m_host)
			{
				return;
			};
			m_host["unpatch"]("v09b.characters");
			m_host["unpatch"]("v09b.rebind");
			m_host["unpatch"]("v09b.prepareStage");
			m_host["unpatch"]("v09b.dressStage");
			m_host["unpatch"]("v09b.clankDamage");
			m_host["unpatch"]("v09b.fsHud");
			m_host["unpatch"]("v09b.stageMusic");
			m_host["unpatch"]("v09b.backgroundClips");
			m_host["unpatch"]("v09b.resolveFormName");
			m_host["unpatch"]("v09b.origStatsName");
			m_host["unpatch"]("v09b.transformRecord");
			m_host["removeHook"]("RESOURCE_LOADED", V09bHooks.onResourceLoaded);
			m_host["removeHook"]("AFTER_CHARACTER_SPAWN", V09bHooks.onCharacterSpawn);
			m_host["removeHook"]("BEFORE_HEALTHBOX_PAINT", V09bHooks.onHealthBoxPaint);
		}
	}
}
