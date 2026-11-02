package
{
	import flash.display.DisplayObject;
	import flash.display.MovieClip;
	import flash.geom.Point;

	/**
	 * Stand-in for the beta stage script class. A 0.9b file has no MetaData,
	 * and the match start reads getProp("stage") before it touches MetaData.
	 * SSF2API.getStage() returns this instance (SSF2Stage.instance), so layer
	 * getters used by character Ext scripts must forward to the SSF2Stage wrapper.
	 */
	public class V09bStageScript
	{
		private var _api:*;

		public function V09bStageScript(owner:* = null)
		{
			_api = owner;
		}

		public function initialize():void
		{
		}

		public function update():void
		{
		}

		public function dispose():void
		{
		}

		public function getForeground():MovieClip
		{
			return _api != null ? _api.getForeground() : null;
		}

		public function getMidground():MovieClip
		{
			return _api != null ? _api.getMidground() : null;
		}

		public function getBackground():MovieClip
		{
			return _api != null ? _api.getBackground() : null;
		}

		public function getCameraBackgrounds():Array
		{
			return _api != null ? _api.getCameraBackgrounds() : [];
		}

		public function getWeatherMC():MovieClip
		{
			return _api != null ? _api.getWeatherMC() : null;
		}

		public function getWeatherMaskMC():MovieClip
		{
			return _api != null ? _api.getWeatherMaskMC() : null;
		}

		public function getShadowMC():MovieClip
		{
			return _api != null ? _api.getShadowMC() : null;
		}

		public function getShadowMaskMC():MovieClip
		{
			return _api != null ? _api.getShadowMaskMC() : null;
		}

		public function getHUDBackgroundMC():MovieClip
		{
			return _api != null ? _api.getHUDBackgroundMC() : null;
		}

		public function getHUDForegroundMC():MovieClip
		{
			return _api != null ? _api.getHUDForegroundMC() : null;
		}

		public function enableCeilingDeath(value:Boolean = true):void
		{
			if (_api != null)
			{
				_api.enableCeilingDeath(value);
			}
		}

		public function enableFallDeath(value:Boolean = true):void
		{
			if (_api != null)
			{
				_api.enableFallDeath(value);
			}
		}

		public function isCeilingDeathEnabled():Boolean
		{
			return _api != null ? Boolean(_api.isCeilingDeathEnabled()) : true;
		}

		public function isFallDeathEnabled():Boolean
		{
			return _api != null ? Boolean(_api.isFallDeathEnabled()) : true;
		}

		public function createTimer(interval:int, repeats:int, func:Function, options:Object = null):void
		{
			if (_api != null)
			{
				_api.createTimer(interval, repeats, func, options);
			}
		}

		public function destroyTimer(func:Function):void
		{
			if (_api != null)
			{
				_api.destroyTimer(func);
			}
		}

		public function toLocalPoint(displayObject:DisplayObject):Point
		{
			return _api != null ? _api.toLocalPoint(displayObject) : new Point();
		}

		public function getStartingPositionMCs():Array
		{
			return _api != null ? _api.getStartingPositionMCs() : [];
		}

		public function getSpawnPositionMCs():Array
		{
			return _api != null ? _api.getSpawnPositionMCs() : [];
		}

		public function getLightSourceMC():MovieClip
		{
			return _api != null ? _api.getLightSourceMC() : null;
		}

		public function getLedges():Array
		{
			return _api != null ? _api.getLedges() : [];
		}

		public function getCameraBounds():MovieClip
		{
			return _api != null ? _api.getCameraBounds() : null;
		}

		public function getDeathBounds():MovieClip
		{
			return _api != null ? _api.getDeathBounds() : null;
		}

		public function getSmashBallBounds():MovieClip
		{
			return _api != null ? _api.getSmashBallBounds() : null;
		}

		public function getItemSpawnBoundsList():Array
		{
			return _api != null ? _api.getItemSpawnBoundsList() : [];
		}
	}
}
