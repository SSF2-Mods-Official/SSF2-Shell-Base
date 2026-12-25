package
{
	import flash.utils.getDefinitionByName;

	/**
	 * Clears StageData's 8-player entrance zoom focus once all active players have entered.
	 *
	 * In 8-player SSF2 Shell, StageData.m_entranceZoomTimer runs for 15 * 8 = 120 ticks and
	 * PLAYERS.length is 8 (with trailing nulls), so when m_entranceZoomMode == 2 (50% coin flip),
	 * Vcam.m_focusMCs stays locked onto the last active player (timer=999) for ~4 seconds until
	 * the 8-slot timer finishes.
	 */
	internal class EntranceZoomFix
	{
		private var m_host:*;
		private var m_armed:Boolean;
		private var m_ticks:int;

		public function EntranceZoomFix()
		{
			m_armed = false;
			m_ticks = 0;
		}

		public function onBoot(host:*):void
		{
			m_host = host;
			if (!host)
			{
				return;
			}
			host.addHook("MATCH_START", onMatchStart);
			host.addHook("CAMERA_UPDATE", onCameraUpdate);
			host.addHook("MATCH_END", onMatchEnd);
		}

		private function onMatchStart(ctx:Object):void
		{
			m_armed = true;
			m_ticks = 0;
		}

		private function onMatchEnd(ctx:Object):void
		{
			m_armed = false;
			m_ticks = 0;
		}

		private function onCameraUpdate(ctx:Object):void
		{
			if (!m_armed)
			{
				return;
			}
			m_ticks++;
			if (m_ticks > 150)
			{
				m_armed = false;
				return;
			}
			try
			{
				var sd:* = (ctx && ctx.stageData) ? ctx.stageData : null;
				if (!sd)
				{
					var GC:Class = getDefinitionByName("com.mcleodgaming.ssf2.controllers.GameController") as Class;
					sd = GC ? GC["stageData"] : null;
				}
				if (!sd || !sd.Players || !sd.CamRef)
				{
					return;
				}
				var players:* = sd.Players;
				var activeCount:int = 0;
				var allEntered:Boolean = true;
				var i:int = 0;
				while (i < players.length)
				{
					var p:* = players[i];
					if (p != null)
					{
						activeCount++;
						if (p.FreezePlayback)
						{
							allEntered = false;
						}
					}
					i++;
				}
				if (activeCount > 0 && allEntered && m_ticks >= (15 * activeCount + 2))
				{
					sd.CamRef.removeAllZoomFocus();
					m_armed = false;
				}
			}
			catch (err:*)
			{
				m_armed = false;
			}
		}
	}
}
