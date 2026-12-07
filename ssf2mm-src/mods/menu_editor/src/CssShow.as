package
{
	/**
	 * Which menus get the saved CSS grid: next-page tiles and hand/chip scale.
	 * Versus is the reference. Solo modes use the same layout.
	 */
	public class CssShow
	{
		public static function accepts(qname:String):Boolean
		{
			if (!qname)
			{
				return (false);
			};
			return (qname.indexOf("CharacterSelect") >= 0
				|| qname.indexOf("VSMenu") >= 0
				|| qname.indexOf("TrainingMenu") >= 0
				|| qname.indexOf("ClassicMode") >= 0
				|| qname.indexOf("Allstar") >= 0
				|| qname.indexOf("AllStar") >= 0
				|| qname.indexOf("EventMatch") >= 0
				|| qname.indexOf("OnlineCharacter") >= 0
				|| qname.indexOf("HomeRunContest") >= 0
				|| qname.indexOf("TargetTest") >= 0
				|| qname.indexOf("CrystalSmash") >= 0
				|| qname.indexOf("RaceToTheFinish") >= 0);
		}
	}
}
