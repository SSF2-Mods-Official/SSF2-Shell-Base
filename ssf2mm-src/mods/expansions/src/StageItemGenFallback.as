package
{
	import flash.display.DisplayObject;
	import flash.display.MovieClip;
	import flash.geom.Rectangle;

	/**
	 * Universal runtime itemGen fallback for stages that omit item spawn zones
	 * (already-ported RoA/Crusade stages and custom stages without itemGen clips).
	 *
	 * Arms on MATCH_START and runs once on the first CAMERA_UPDATE (after StageData's
	 * constructor has finished initializing ITEMGENS and ItemGenerator.m_itemGens).
	 */
	public class StageItemGenFallback
	{
		private var m_host:*;
		private var m_stageData:*;
		private var m_checked:Boolean;

		public function StageItemGenFallback()
		{
			m_host = null;
			m_stageData = null;
			m_checked = true;
		}

		public function onBoot(host:*):void
		{
			m_host = host;
			if (!host) return;
			host.addHook("MATCH_START", onMatchStart);
			host.addHook("CAMERA_UPDATE", onCameraUpdate);
			host.addHook("MATCH_END", onMatchEnd);
		}

		public function onBootEnd():void
		{
			m_stageData = null;
			m_checked = true;
			if (m_host)
			{
				try
				{
					m_host["removeHook"]("MATCH_START", onMatchStart);
					m_host["removeHook"]("CAMERA_UPDATE", onCameraUpdate);
					m_host["removeHook"]("MATCH_END", onMatchEnd);
				}
				catch (err:*) {}
			}
			m_host = null;
		}

		private function onMatchStart(args:*):void
		{
			m_stageData = args ? args["stageData"] : null;
			m_checked = false;
		}

		private function onMatchEnd(args:*):void
		{
			m_stageData = null;
			m_checked = true;
		}

		private function onCameraUpdate(args:*):void
		{
			if (m_checked || !m_stageData) return;
			try
			{
				var gens:* = (m_stageData.getItemGens is Function) ? m_stageData.getItemGens() : null;
				if (!gens) return; // Still before StageData finished initializing ITEMGENS
				m_checked = true;
				if (gens.length > 0) return;

				var stageRef:DisplayObject = m_stageData.StageRef as DisplayObject;
				var cb:DisplayObject = m_stageData.CamBounds as DisplayObject;
				if (!stageRef || !cb) return;

				var r:Rectangle = cb.getBounds(stageRef);
				if (!r || r.width < 40 || r.height < 40) return;

				var igX:Number = r.left + r.width * 0.22;
				var igW:Number = Math.max(80, r.width * 0.56);
				var igY:Number = r.top + r.height * 0.22;

				var terrains:* = m_stageData.Terrains;
				if (terrains && terrains.length == 1 && terrains[0] && terrains[0].Container is DisplayObject)
				{
					var tmc:DisplayObject = DisplayObject(terrains[0].Container);
					if (tmc.y < 5000 && tmc.y > -5000)
					{
						var tr:Rectangle = tmc.getBounds(stageRef);
						if (tr && tr.width > 60 && tr.top < r.bottom - 20)
						{
							var pad:Number = Math.min(24, tr.width * 0.1);
							igX = tr.left + pad;
							igW = Math.max(40, tr.width - pad * 2);
						}
					}
				}

				var ig:MovieClip = new MovieClip();
				ig.type = "itemGen";
				ig.x = igX;
				ig.y = igY;
				ig.graphics.beginFill(0x00FF00, 1);
				ig.graphics.drawRect(0, 0, igW, 8);
				ig.graphics.endFill();
				ig.visible = false;
				gens.push(ig);
			}
			catch (err:*)
			{
				m_checked = true;
			}
		}
	}
}
