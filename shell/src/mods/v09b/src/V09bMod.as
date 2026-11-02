package
{
	import flash.display.Sprite;

	/**
	 * 0.9b characters and stages. The engine asks this mod when an expansion
	 * SWF has no beta characters array, and before a stage clip is built.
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
			host.patch("v09b.characters", V09bLoad.characters);
			host.patch("v09b.prepareStage", V09bLoad.prepareStage);
			host.patch("v09b.dressStage", V09bStage.dress);
			host.patch("v09b.clankDamage", V09bClank.damage);
			host.patch("v09b.stageMusic", V09bStage.currentMusic);
			host.patch("v09b.backgroundClips", V09bStage.backgroundClips);
		}

		public function onBootEnd():void
		{
			if (!m_host)
			{
				return;
			};
			m_host["unpatch"]("v09b.characters");
			m_host["unpatch"]("v09b.prepareStage");
			m_host["unpatch"]("v09b.dressStage");
			m_host["unpatch"]("v09b.clankDamage");
			m_host["unpatch"]("v09b.stageMusic");
			m_host["unpatch"]("v09b.backgroundClips");
		}
	}
}
