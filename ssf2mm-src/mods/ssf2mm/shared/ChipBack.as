package ssf2mm.shared
{
	/**
	 * Chip.checkControls reads menu.GameObj.GameMode with no null test.
	 * A hidden character-select chip still runs that line on Special.
	 * A visible menu with no match yet must keep updating, or Versus CSS stalls.
	 */
	public class ChipBack
	{
		public static function cancelUpdate(gameObj:*, menuOnScreen:Boolean):Boolean
		{
			return (!menuOnScreen);
		}
	}
}
