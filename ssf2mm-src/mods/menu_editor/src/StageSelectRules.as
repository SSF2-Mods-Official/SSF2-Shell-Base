package
{
	/**
	 * Stage Select roster rules shared by the editor and the fixture.
	 * Page 1 stays put. From page 2, fill a page before the next. Every expansion id is on the grid.
	 * Extra and special stock stages stay off the grid and out of Add when their toggles are off.
	 */
	public class StageSelectRules
	{
		public static var customSpecialIds:Object = {};

		public static function isSpecialStage(id:String):Boolean
		{
			if (!id)
			{
				return (false);
			};
			if (customSpecialIds && customSpecialIds[id])
			{
				return (true);
			};
			if (id.indexOf("targettest") == 0)
			{
				return (true);
			};
			return (id == "homeruncontest" || id == "homeruncontest2"
				|| id == "crystalsmash" || id == "crystalsmash2"
				|| id == "racetothefinish"
				|| id == "sandbagsoccer" || id == "sandbagbasketball");
		}

		/** Stock stage that is not on the vanilla pages and is not an installed pack. */
		public static function isExtraStage(id:String, onDefault:Boolean, expansion:Boolean):Boolean
		{
			if (!id || id == "random" || id == "xpstage" || onDefault || expansion)
			{
				return (false);
			};
			if (isSpecialStage(id))
			{
				return (false);
			};
			return (true);
		}

		/** A stage already on any page is out of the add list. Pages share one pool. */
		public static function inAddPool(id:String, placed:Array):Boolean
		{
			if (!id)
			{
				return (false);
			};
			return (!placed || placed.indexOf(id) < 0);
		}

		public static function showInAddList(id:String, onDefault:Boolean, expansion:Boolean, showExtra:Boolean, showSpecial:Boolean):Boolean
		{
			if (!id)
			{
				return (false);
			};
			if (isSpecialStage(id) && !showSpecial)
			{
				return (false);
			};
			if (isExtraStage(id, onDefault, expansion) && !showExtra)
			{
				return (false);
			};
			return (true);
		}

		/**
		 * Page 1 keeps its rows (hidden ids dropped in place). Later pages are packed
		 * to capacity, then missing expansion ids are appended on page 2+.
		 * hiddenExtra, hiddenSpecial, and added receive the ids for the log line.
		 */
		public static function layout(pages:Array, expansionIds:Array, defaultIds:Object, expansionSet:Object, hasDefaults:Boolean, showExtra:Boolean, showSpecial:Boolean, maxCols:int, maxRows:int, maxPages:int, hiddenExtra:Array, hiddenSpecial:Array, added:Array):Array
		{
			var page1:Array;
			var keep:Array;
			var seen:Object;
			var tail:Array;
			var i:int;
			var id:String;
			var out:Array;
			keep = [];
			seen = {};
			page1 = filterPage(pages && pages.length > 0 ? pages[0] as Array : null, seen, defaultIds, expansionSet, hasDefaults, showExtra, showSpecial, hiddenExtra, hiddenSpecial);
			collect(pages, 1, pages ? pages.length : 0, keep, seen, defaultIds, expansionSet, hasDefaults, showExtra, showSpecial, hiddenExtra, hiddenSpecial);
			i = 0;
			while (expansionIds && i < expansionIds.length)
			{
				id = expansionIds[i] ? String(expansionIds[i]) : "";
				i++;
				if (!id || seen[id])
				{
					continue;
				};
				seen[id] = true;
				keep.push(id);
				if (added)
				{
					added.push(id);
				};
			};
			if (maxPages < 1)
			{
				maxPages = 1;
			};
			out = [];
			out.push(page1);
			if (keep.length > 0 && maxPages > 1)
			{
				tail = pack(keep, maxCols, maxRows, maxPages - 1);
				i = 0;
				while (i < tail.length)
				{
					out.push(tail[i]);
					i++;
				};
			};
			return (out);
		}

		private static function collect(pages:Array, from:int, to:int, keep:Array, seen:Object, defaultIds:Object, expansionSet:Object, hasDefaults:Boolean, showExtra:Boolean, showSpecial:Boolean, hiddenExtra:Array, hiddenSpecial:Array):void
		{
			var p:int;
			var rows:Array;
			var r:int;
			var line:Array;
			var c:int;
			var id:String;
			p = from;
			while (pages && p < to && p < pages.length)
			{
				rows = pages[p] as Array;
				r = 0;
				while (rows && r < rows.length)
				{
					line = rows[r] as Array;
					c = 0;
					while (line && c < line.length)
					{
						id = line[c] ? String(line[c]) : "";
						c++;
						if (!id || seen[id])
						{
							continue;
						};
						seen[id] = true;
						if (!keepId(id, defaultIds, expansionSet, hasDefaults, showExtra, showSpecial, hiddenExtra, hiddenSpecial))
						{
							continue;
						};
						keep.push(id);
					};
					r++;
				};
				p++;
			};
		}

		/** Drops hidden ids without moving the remaining ones between rows. */
		private static function filterPage(rows:Array, seen:Object, defaultIds:Object, expansionSet:Object, hasDefaults:Boolean, showExtra:Boolean, showSpecial:Boolean, hiddenExtra:Array, hiddenSpecial:Array):Array
		{
			var out:Array;
			var r:int;
			var line:Array;
			var next:Array;
			var c:int;
			var id:String;
			out = [];
			r = 0;
			while (rows && r < rows.length)
			{
				line = rows[r] as Array;
				next = [];
				c = 0;
				while (line && c < line.length)
				{
					id = line[c] ? String(line[c]) : "";
					c++;
					if (!id || seen[id])
					{
						continue;
					};
					seen[id] = true;
					if (!keepId(id, defaultIds, expansionSet, hasDefaults, showExtra, showSpecial, hiddenExtra, hiddenSpecial))
					{
						continue;
					};
					next.push(id);
				};
				out.push(next);
				r++;
			};
			if (out.length < 1)
			{
				out.push([]);
			};
			return (out);
		}

		private static function keepId(id:String, defaultIds:Object, expansionSet:Object, hasDefaults:Boolean, showExtra:Boolean, showSpecial:Boolean, hiddenExtra:Array, hiddenSpecial:Array):Boolean
		{
			var onDefault:Boolean;
			var expansion:Boolean;
			onDefault = hasDefaults && defaultIds && defaultIds[id];
			expansion = expansionSet && expansionSet[id];
			if (isSpecialStage(id) && !showSpecial)
			{
				if (hiddenSpecial)
				{
					hiddenSpecial.push(id);
				};
				return (false);
			};
			if (hasDefaults && isExtraStage(id, onDefault, expansion) && !showExtra)
			{
				if (hiddenExtra)
				{
					hiddenExtra.push(id);
				};
				return (false);
			};
			return (true);
		}

		/** Left to right, top to bottom. A later page starts only after the earlier page is full. */
		public static function pack(ids:Array, maxCols:int, maxRows:int, maxPages:int):Array
		{
			var pages:Array;
			var rows:Array;
			var row:Array;
			var i:int;
			var cap:int;
			if (maxCols < 1)
			{
				maxCols = 1;
			};
			if (maxRows < 1)
			{
				maxRows = 1;
			};
			if (maxPages < 1)
			{
				maxPages = 1;
			};
			cap = maxCols * maxRows;
			pages = [];
			rows = [];
			row = [];
			pages.push(rows);
			rows.push(row);
			i = 0;
			while (ids && i < ids.length)
			{
				if (row.length >= maxCols)
				{
					if (rows.length >= maxRows)
					{
						if (pages.length >= maxPages)
						{
							break;
						};
						rows = [];
						pages.push(rows);
					};
					row = [];
					rows.push(row);
				};
				row.push(String(ids[i]));
				i++;
				if (count(rows) >= cap && i < ids.length && pages.length < maxPages)
				{
					rows = [];
					row = [];
					pages.push(rows);
					rows.push(row);
				};
			};
			return (pages);
		}

		private static function count(rows:Array):int
		{
			var n:int;
			var r:int;
			var line:Array;
			n = 0;
			r = 0;
			while (rows && r < rows.length)
			{
				line = rows[r] as Array;
				n += line ? line.length : 0;
				r++;
			};
			return (n);
		}
	}
}
