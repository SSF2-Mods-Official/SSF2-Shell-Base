package
{
	/**
	 * A 0.9b getChar record uses the same cData / aData / pData / iData shape as a
	 * beta character. The match loader still needs the 0.9b flag, the actor class,
	 * and two stats beta renamed.
	 */
	public class V09bStats
	{
		public static function transform(record:Object, actor:Object):Object
		{
			var projectile:*;
			var item:*;
			if (!record || !record.cData)
			{
				return record;
			};
			record.cData.v9b = true;
			record.cData.classAPI = actor;
			record.cData.groundToAirMultiplier = 0.9;
			if (record.cData.roll_delay)
			{
				record.cData.climb_roll_delay = record.cData.roll_delay;
			};
			if (record.pData)
			{
				for each (projectile in record.pData)
				{
					if (!projectile)
					{
						continue;
					};
					projectile.classAPI = actor;
					if (projectile.limitOverwrite === undefined)
					{
						projectile.limitOverwrite = false;
					};
				};
			};
			if (record.iData)
			{
				for each (item in record.iData)
				{
					if (!item)
					{
						continue;
					};
					item.classAPI = actor;
				};
			};
			return record;
		}
	}
}
