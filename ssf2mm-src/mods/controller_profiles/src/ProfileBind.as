package
{
	/**
	 * Default is stored per player. A shared keyboard blob is not applied to the other ports.
	 * A named profile still uses its one keyboard.
	 */
	public class ProfileBind
	{
		public static function keyboardBlob(profile:Object, pid:int, isDefault:Boolean):Object
		{
			var players:Object;
			var slot:Object;
			if (!profile || pid < 1)
			{
				return (null);
			};
			if (!isDefault)
			{
				return (profile["keyboard"] as Object);
			};
			players = profile["players"] as Object;
			slot = players ? players[String(pid)] as Object : null;
			return (slot ? slot["keyboard"] as Object : null);
		}

		public static function padBlob(profile:Object, pid:int, isDefault:Boolean, deviceKey:String):Object
		{
			var players:Object;
			var slot:Object;
			var pads:Object;
			if (!profile || pid < 1 || !deviceKey || deviceKey == "keyboard")
			{
				return (null);
			};
			if (isDefault)
			{
				players = profile["players"] as Object;
				slot = players ? players[String(pid)] as Object : null;
				pads = slot ? slot["pads"] as Object : null;
			}
			else
			{
				pads = profile["pads"] as Object;
			};
			return (pads ? pads[deviceKey] as Object : null);
		}
	}
}
