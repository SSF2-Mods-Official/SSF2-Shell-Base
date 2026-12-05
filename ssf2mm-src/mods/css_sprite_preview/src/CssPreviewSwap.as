package
{
	public class CssPreviewSwap
	{
		public static function unheld(order:Array, slots:Object, pending:Object, pendingRes:Object, keepId:String):Array
		{
			var held:Object;
			var port:*;
			var id:String;
			var i:int;
			var drop:Array;
			held = {};
			if (keepId)
			{
				held[keepId] = true;
			};
			if (slots)
			{
				for (port in slots)
				{
					if (slots[port] && slots[port].resourceId)
					{
						held[String(slots[port].resourceId)] = true;
					};
				};
			};
			if (pending && pendingRes)
			{
				for (port in pendingRes)
				{
					if (pending[port] != null && pendingRes[port])
					{
						held[String(pendingRes[port])] = true;
					};
				};
			};
			drop = [];
			if (!order)
			{
				return drop;
			};
			i = 0;
			while (i < order.length)
			{
				id = String(order[i]);
				if (!held[id])
				{
					drop.push(id);
				};
				i++;
			};
			return drop;
		}
	}
}
