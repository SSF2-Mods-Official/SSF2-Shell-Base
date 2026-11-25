package
{
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.DisplayObject;
	import flash.display.Loader;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.events.IOErrorEvent;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.geom.Rectangle;
	import flash.utils.ByteArray;

	/**
	 * Folder PNG overlays for CSS boxes: cssp / classic / allstar at player-box fit.
	 * Jump cycles these so positioning can be checked without Classic/All-Star runs.
	 */
	public class CssAssetSlotPreview
	{
		public static const MARK:String = "__cssAssetSlotPreview";
		public static const MODES:Array = ["fighter", "cssp", "classic", "allstar"];

		public static function nextMode(current:int):int
		{
			return (int(current) + 1) % MODES.length;
		}

		public static function modeName(mode:int):String
		{
			if (mode < 0 || mode >= MODES.length)
			{
				return "fighter";
			};
			return String(MODES[mode]);
		}

		public static function apply(
			pic:MovieClip,
			fighter:DisplayObject,
			statsName:String,
			mode:int,
			fitW:Number,
			fitH:Number,
			log:Function = null):void
		{
			var name:String;
			clear(pic);
			if (!pic)
			{
				return;
			};
			name = modeName(mode);
			if (name == "fighter")
			{
				if (fighter)
				{
					fighter.visible = true;
					fighter.alpha = 1;
				};
				return;
			};
			if (fighter)
			{
				fighter.visible = false;
			};
			loadPng(statsName, name + ".png", function(bd:BitmapData):void
			{
				var wrap:Sprite;
				var bmp:Bitmap;
				var scale:Number;
				if (!pic || !bd)
				{
					if (log != null)
					{
						log("asset overlay miss char=" + statsName + " file=" + name + ".png");
					};
					if (fighter)
					{
						fighter.visible = true;
					};
					return;
				};
				clear(pic);
				if (fighter)
				{
					fighter.visible = false;
				};
				wrap = new Sprite();
				wrap.name = MARK;
				wrap[MARK] = true;
				bmp = new Bitmap(bd);
				scale = Math.min(fitW / Math.max(1, bd.width), fitH / Math.max(1, bd.height));
				bmp.scaleX = scale;
				bmp.scaleY = scale;
				bmp.x = -((bd.width * scale) * 0.5);
				bmp.y = -((bd.height * scale)) + (fitH * 0.15);
				wrap.addChild(bmp);
				// Outline of the fit box (same idea as ExpansionFolderUi 146×140).
				wrap.graphics.lineStyle(1, 0x00ffff, 0.55);
				wrap.graphics.drawRect(-fitW * 0.5, -fitH + fitH * 0.15, fitW, fitH);
				pic.addChild(wrap);
				if (log != null)
				{
					log("asset overlay mode=" + name + " char=" + statsName
						+ " px=" + bd.width + "x" + bd.height + " fit=" + int(fitW) + "x" + int(fitH));
				};
			});
		}

		public static function clear(pic:MovieClip):void
		{
			var i:int;
			var child:DisplayObject;
			var drop:Array;
			if (!pic)
			{
				return;
			};
			drop = [];
			i = 0;
			while (i < pic.numChildren)
			{
				child = pic.getChildAt(i);
				if (child && (child.name == MARK || child[MARK]))
				{
					drop.push(child);
				};
				i++;
			};
			i = 0;
			while (i < drop.length)
			{
				child = drop[i] as DisplayObject;
				if (child && child.parent)
				{
					child.parent.removeChild(child);
				};
				i++;
			};
		}

		private static function loadPng(statsName:String, fileName:String, done:Function):void
		{
			var folder:File;
			var file:File;
			var stream:FileStream;
			var bytes:ByteArray;
			var loader:Loader;
			folder = resolvePackFolder(statsName);
			if (!folder)
			{
				done(null);
				return;
			};
			file = folder.resolvePath("assets/" + fileName);
			if (!file.exists)
			{
				done(null);
				return;
			};
			try
			{
				stream = new FileStream();
				stream.open(file, FileMode.READ);
				bytes = new ByteArray();
				stream.readBytes(bytes);
				stream.close();
				loader = new Loader();
				loader.contentLoaderInfo.addEventListener(Event.COMPLETE, function(e:Event):void
				{
					var bmp:Bitmap;
					try
					{
						bmp = loader.content as Bitmap;
						done(bmp ? bmp.bitmapData : null);
					}
					catch (err:*)
					{
						done(null);
					};
				});
				loader.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR, function(e:IOErrorEvent):void
				{
					done(null);
				});
				loader.loadBytes(bytes);
			}
			catch (err:*)
			{
				done(null);
			};
		}

		/** Match RealExpansionsMod folder resolution: id folder, then sanitized scan. */
		private static function resolvePackFolder(statsName:String):File
		{
			var root:File;
			var direct:File;
			var listing:Array;
			var i:int;
			var kid:File;
			var sanitized:String;
			if (!statsName)
			{
				return null;
			};
			try
			{
				direct = File.applicationDirectory.resolvePath("expansions/character/" + statsName);
				if (direct && direct.exists && direct.resolvePath("assets").exists)
				{
					return direct;
				};
				root = File.applicationDirectory.resolvePath("expansions/character");
				if (!(root && root.exists))
				{
					return null;
				};
				sanitized = statsName.replace(/[^a-zA-Z0-9_]/g, "_");
				listing = root.getDirectoryListing();
				i = 0;
				while (i < listing.length)
				{
					kid = listing[i] as File;
					if (kid && kid.isDirectory)
					{
						if (kid.name == statsName
							|| kid.name.replace(/[^a-zA-Z0-9_]/g, "_") == sanitized)
						{
							return kid;
						};
					};
					i++;
				};
			}
			catch (err:*)
			{
			};
			return null;
		}
	}
}
