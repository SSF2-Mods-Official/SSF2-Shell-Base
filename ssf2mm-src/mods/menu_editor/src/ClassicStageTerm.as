package
{
	/**
	 * Stage csv that ClassicMode.getNextStage may split.
	 * A missing series or a non-string pool is not a stage term.
	 */
	public class ClassicStageTerm
	{
		public static function csv(seriesList:Object, stagesList:Object, id:String):String
		{
			var universe:String;
			var term:*;
			universe = null;
			if (id == "misc")
			{
				universe = "misc";
			}
			else if (seriesList && seriesList[id] != null)
			{
				universe = String(seriesList[id]);
			};
			term = null;
			if (universe && stagesList && stagesList[universe] is String && String(stagesList[universe]).length > 0)
			{
				term = stagesList[universe];
			};
			if (!(term is String) && stagesList && stagesList["misc"] is String && String(stagesList["misc"]).length > 0)
			{
				term = stagesList["misc"];
			};
			if (!(term is String))
			{
				return ("battlefield");
			};
			return (String(term));
		}
	}
}
