package ssf2mm.shared
{
	/** Pure resolve helper for stage-background catalog rows (fixture-friendly). */
	public class StageBackgroundPick
	{
		public static function resolve(id:String, catalog:Object):Object
		{
			var row:Object;
			if (!id || !catalog)
			{
				return (null);
			};
			row = catalog[id];
			if (!row)
			{
				return (null);
			};
			if (!row.defaultStage && !row.asset)
			{
				return (null);
			};
			return (row);
		}
	}
}
