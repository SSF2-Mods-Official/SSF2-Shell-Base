package
{
	/**
	 * A 0.9b timeline stores the camera on the document.
	 * Beta reads width, height, and a backgrounds list.
	 */
	public class V09bStage
	{
		/** The class GameController.actuallyStartMatch stores as the stage script. */
		public static function script():Class
		{
			return V09bStageScript;
		}

		public static function prop(name:String, mc:Object):*
		{
			if (!mc)
			{
				return null;
			};
			if (name == "camera")
			{
				return camera(mc.cameraParameters);
			};
			if (name == "musicLoop")
			{
				return mc.loopLoc;
			};
			if (name == "stage")
			{
				return script();
			};
			return null;
		}

		public static function camera(raw:Object):Object
		{
			var key:String;
			var out:Object;
			if (!raw)
			{
				return null;
			};
			out = {};
			for (key in raw)
			{
				out[key] = raw[key];
			};
			if (raw.width_override !== undefined)
			{
				out.width = raw.width_override;
			};
			if (raw.height_override !== undefined)
			{
				out.height = raw.height_override;
			};
			if (raw.bg is String)
			{
				out.backgrounds = [{"linkage_id": String(raw.bg)}];
			};
			return out;
		}
	}
}
