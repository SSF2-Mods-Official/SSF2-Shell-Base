package
{
	import flash.display.MovieClip;
	import flash.system.ApplicationDomain;

	import ssf2mm.shared.EngineRefs;

	/**
	 * Turns a loaded 0.9b SWF into the records and stage props the beta loader already reads.
	 */
	public class V09bLoad
	{
		public static function characters(resource:*):Array
		{
			var mc:*;
			var n:int;
			var row:Object;
			var list:Array;
			var initFn:Function;
			var readFn:Function;
			if (!resource)
			{
				return null;
			};
			mc = resource.MC;
			if (!mc || !("getChar1" in mc))
			{
				return null;
			};
			if ("initAPI" in mc)
			{
				initFn = mc["initAPI"] as Function;
				initFn(V09bApi);
			};
			list = [];
			n = 1;
			while (("getChar" + n) in mc)
			{
				readFn = mc["getChar" + n] as Function;
				row = readFn(null) as Object;
				if (!row)
				{
					break;
				};
				list.push(V09bStats.transform(row, V09bActor));
				n++;
			};
			EngineRefs.gameLog("[v09b] characters id=" + resource.ID + " n=" + list.length);
			return list;
		}

		public static function prepareStage(resource:*):void
		{
			var mc:*;
			if (!resource)
			{
				return;
			};
			mc = resource.MC;
			if (!mc || ("getProp" in mc))
			{
				return;
			};
			if (!("cameraParameters" in mc) && !("stageMusic" in mc))
			{
				return;
			};
			mc["getProp"] = function(name:String):*
			{
				if (name == "camera")
				{
					return V09bStage.camera(mc.cameraParameters);
				};
				if (name == "musicLoop")
				{
					return mc.loopLoc;
				};
				return null;
			};
			EngineRefs.gameLog("[v09b] stage props id=" + resource.ID);
		}

		public static function stageLinkage(resource:*):String
		{
			var mc:*;
			var id:String;
			if (!resource)
			{
				return null;
			};
			mc = resource.MC;
			if (!mc || !("getID" in mc))
			{
				return null;
			};
			id = String((mc["getID"] as Function)());
			if (!id)
			{
				return null;
			};
			return "stage_" + id;
		}

		public static function clipInDomain(resource:*, linkage:String):MovieClip
		{
			var domain:ApplicationDomain;
			var cls:Class;
			if (!resource || !resource.MC || !resource.MC.loaderInfo || !linkage)
			{
				return null;
			};
			domain = resource.MC.loaderInfo.applicationDomain;
			if (!domain || !domain.hasDefinition(linkage))
			{
				return null;
			};
			cls = domain.getDefinition(linkage) as Class;
			return cls ? new cls() as MovieClip : null;
		}
	}
}
