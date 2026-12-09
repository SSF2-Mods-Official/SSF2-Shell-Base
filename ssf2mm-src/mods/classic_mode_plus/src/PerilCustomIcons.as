package
{
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.DisplayObject;
	import flash.display.GradientType;
	import flash.display.Graphics;
	import flash.display.MovieClip;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.filters.GlowFilter;
	import flash.geom.ColorTransform;
	import flash.geom.Matrix;
	import flash.geom.Rectangle;
	import ssf2mm.shared.EngineRefs;

	/**
	 * Renders Peril Roulette icons on a dark glossy sphere matching classic_mode.swf's
	 * perilRouletteMC_wrapper_30 aesthetic:
	 * - Reuses real Special Smash icons from menu_special where available, recolored to gray
	 *   with a black outline.
	 * - Falls back to clean Lucide-style gray-with-black-outline vector icons.
	 */
	public class PerilCustomIcons
	{
		private static const ICON_COLOR:uint = 0xBEC3CC;
		private static const GRAY_RECOLOR:ColorTransform = new ColorTransform(0, 0, 0, 1, 190, 195, 204, 0);
		private static const GLYPH_OUTLINE:GlowFilter = new GlowFilter(0x000000, 1.0, 3.2, 3.2, 12, 2);

		private static const SPECIAL_ICON_MAP:Object = {
			"titan": "mega_btn",
			"tiny": "mini_btn",
			"metal": "metal_btn",
			"featherweight": "light_btn",
			"turbo": "turbo_btn",
			"slippery": "freeze_btn",
			"glass_cannon": "dramatic_btn",
			"grounded": "heavy_btn"
		};

		private static var s_menuSpecial:MovieClip = null;
		private static var s_specialIconCache:Object = {};

		public static function createWheelSphere(perilId:String, radius:Number):Sprite
		{
			var root:Sprite = new Sprite();
			root.mouseEnabled = false;
			root.mouseChildren = false;

			// Dark glossy sphere matching original perilRouletteMC_wrapper_30 sphere
			var sphere:Shape = new Shape();
			var g:Graphics = sphere.graphics;
			var mat:Matrix = new Matrix();
			mat.createGradientBox(radius * 2, radius * 2, 0, -radius - radius * 0.25, -radius - radius * 0.30);
			g.lineStyle(1.5, 0x050608, 0.95);
			g.beginGradientFill(GradientType.RADIAL, [0x4B505A, 0x23262E, 0x0B0C10], [1, 1, 1], [0, 145, 255], mat);
			g.drawCircle(0, 0, radius);
			g.endFill();

			// Subtle top-left gloss highlight
			g.lineStyle(0, 0, 0);
			g.beginFill(0xFFFFFF, 0.16);
			g.drawEllipse(-radius * 0.45, -radius * 0.65, radius * 0.72, radius * 0.36);
			g.endFill();
			root.addChild(sphere);

			var specialBd:BitmapData = getSpecialSmashIconBitmap(perilId);
			if (specialBd)
			{
				var bmp:Bitmap = new Bitmap(specialBd, "auto", true);
				var targetSize:Number = radius * 1.32;
				bmp.width = targetSize;
				bmp.height = targetSize;
				bmp.x = -targetSize * 0.5;
				bmp.y = -targetSize * 0.5;
				bmp.filters = [GLYPH_OUTLINE];
				root.addChild(bmp);
				return root;
			};

			var glyph:Sprite = createGlyphSprite(perilId, radius * 1.18);
			root.addChild(glyph);
			return root;
		}

		private static function getSpecialSmashIconBitmap(perilId:String):BitmapData
		{
			var btnName:String = SPECIAL_ICON_MAP[perilId] as String;
			if (!btnName) return null;
			if (s_specialIconCache[perilId] !== undefined)
			{
				return s_specialIconCache[perilId] as BitmapData;
			};

			var outBd:BitmapData = null;
			try
			{
				if (!s_menuSpecial)
				{
					var rm:* = EngineRefs.ResourceManager;
					if (rm)
					{
						s_menuSpecial = rm.getLibraryMC("menu_special") as MovieClip;
					};
				};
				if (s_menuSpecial && (btnName in s_menuSpecial))
				{
					var btn:MovieClip = s_menuSpecial[btnName] as MovieClip;
					if (btn)
					{
						btn.gotoAndStop("on");
						btn.stop();
						var btnB:Rectangle = btn.getBounds(btn);
						var target:DisplayObject = null;
						var bestX:Number = 999999;

						for (var i:int = 0; i < btn.numChildren; i++)
						{
							var ch:DisplayObject = btn.getChildAt(i);
							if (!ch || !ch.visible) continue;
							var cb:Rectangle = ch.getBounds(btn);
							if (cb.width < 6 || cb.height < 6) continue;
							if (cb.width >= btnB.width * 0.45) continue;
							var ratio:Number = cb.width / cb.height;
							if (ratio >= 0.5 && ratio <= 1.8 && cb.left < bestX)
							{
								bestX = cb.left;
								target = ch;
							};
						};

						var outSize:int = 48;
						var fitBox:Number = (perilId == "tiny") ? 20 : ((perilId == "titan") ? 44 : 40);
						outBd = new BitmapData(outSize, outSize, true, 0x00000000);
						var mat:Matrix = new Matrix();
						if (target)
						{
							var tb:Rectangle = target.getBounds(target);
							if (tb.width > 1 && tb.height > 1)
							{
								var sc:Number = Math.min(fitBox / tb.width, fitBox / tb.height);
								mat.translate(-(tb.x + tb.width * 0.5), -(tb.y + tb.height * 0.5));
								mat.scale(sc, sc);
								mat.translate(outSize * 0.5, outSize * 0.5);
								outBd.draw(target, mat, GRAY_RECOLOR, null, null, true);
							}
							else
							{
								outBd = null;
							};
						}
						else if (btnB.height > 4)
						{
							var cropSize:Number = btnB.height * 0.9;
							var sc2:Number = fitBox / cropSize;
							mat.translate(-(btnB.left + cropSize * 0.55), -(btnB.top + btnB.height * 0.5));
							mat.scale(sc2, sc2);
							mat.translate(outSize * 0.5, outSize * 0.5);
							outBd.draw(btn, mat, GRAY_RECOLOR, null, new Rectangle(4, 4, 40, 40), true);
						}
						else
						{
							outBd = null;
						};
					};
				};
			}
			catch (err:*)
			{
				outBd = null;
			};

			s_specialIconCache[perilId] = outBd;
			return outBd;
		}

		public static function renderIconBitmapData(perilId:String, outSize:int = 24):BitmapData
		{
			var holder:Sprite = createWheelSphere(perilId, outSize * 0.44);
			var bd:BitmapData = new BitmapData(outSize, outSize, true, 0x00000000);
			var m:Matrix = new Matrix();
			m.translate(outSize * 0.5, outSize * 0.5);
			bd.draw(holder, m, null, null, null, true);
			return bd;
		}

		public static function createGlyphSprite(perilId:String, boxSize:Number):Sprite
		{
			var sp:Sprite = new Sprite();
			var canvas:Shape = new Shape();
			var g:Graphics = canvas.graphics;
			drawLucideGlyph(g, perilId);

			var sc:Number = boxSize / 24.0;
			canvas.scaleX = sc;
			canvas.scaleY = sc;
			canvas.x = -12 * sc;
			canvas.y = -12 * sc;
			canvas.filters = [GLYPH_OUTLINE];
			sp.addChild(canvas);
			return sp;
		}

		/**
		 * Draws clean 24x24 Lucide-style monochrome geometry in ICON_COLOR.
		 */
		private static function drawLucideGlyph(g:Graphics, id:String):void
		{
			switch (id)
			{
				case "titan":
					// Expand / maximize-2 arrows
					stroke(g, 2.4);
					// Top-right arrow
					line(g, 14, 10, 20, 4);
					line(g, 15, 4, 20, 4);
					line(g, 20, 4, 20, 9);
					// Bottom-left arrow
					line(g, 10, 14, 4, 20);
					line(g, 4, 15, 4, 20);
					line(g, 4, 20, 9, 20);
					// Top-left & bottom-right outward ticks
					line(g, 4, 4, 9, 9);
					line(g, 4, 4, 8, 4);
					line(g, 4, 4, 4, 8);
					line(g, 20, 20, 15, 15);
					line(g, 20, 20, 16, 20);
					line(g, 20, 20, 20, 16);
					break;

				case "tiny":
					// Minimize-2 inward arrows
					stroke(g, 2.4);
					line(g, 20, 4, 14, 10);
					line(g, 14, 5, 14, 10);
					line(g, 14, 10, 19, 10);
					line(g, 4, 20, 10, 14);
					line(g, 5, 14, 10, 14);
					line(g, 10, 14, 10, 19);
					break;

				case "metal":
					// Faceted hexagon ingot
					fillPoly(g, [12, 3, 20, 7.5, 20, 16.5, 12, 21, 4, 16.5, 4, 7.5]);
					g.lineStyle(1.6, 0x22262E, 0.9);
					line(g, 12, 12, 12, 21);
					line(g, 12, 12, 20, 7.5);
					line(g, 12, 12, 4, 7.5);
					break;

				case "featherweight":
					// Lucide feather
					g.lineStyle(0, 0, 0);
					g.beginFill(ICON_COLOR, 1);
					g.moveTo(19, 5);
					g.curveTo(14, 4, 9, 9);
					g.lineTo(6, 15);
					g.lineTo(9, 18);
					g.lineTo(15, 15);
					g.curveTo(20, 10, 19, 5);
					g.endFill();
					stroke(g, 2.0);
					line(g, 4, 20, 16, 8);
					break;

				case "regen":
					// Heart with medical plus cutout / pulse
					g.lineStyle(0, 0, 0);
					g.beginFill(ICON_COLOR, 1);
					g.moveTo(12, 20);
					g.curveTo(4, 14.5, 4, 9.2);
					g.curveTo(4, 5, 8, 5);
					g.curveTo(10.5, 5, 12, 7.2);
					g.curveTo(13.5, 5, 16, 5);
					g.curveTo(20, 5, 20, 9.2);
					g.curveTo(20, 14.5, 12, 20);
					g.endFill();
					g.lineStyle(2.0, 0x1A1D22, 1);
					line(g, 12, 9.5, 12, 14.5);
					line(g, 9.5, 12, 14.5, 12);
					break;

				case "armored":
					// Lucide shield
					g.lineStyle(0, 0, 0);
					g.beginFill(ICON_COLOR, 1);
					g.moveTo(12, 3);
					g.lineTo(19.5, 6);
					g.lineTo(19.5, 12);
					g.curveTo(19.5, 17.5, 12, 21);
					g.curveTo(4.5, 17.5, 4.5, 12);
					g.lineTo(4.5, 6);
					g.lineTo(12, 3);
					g.endFill();
					g.lineStyle(1.8, 0x1D2026, 0.9);
					line(g, 8.5, 12, 11, 14.5);
					line(g, 11, 14.5, 15.8, 9.5);
					break;

				case "turbo":
					// Lucide zap (lightning bolt)
					fillPoly(g, [13.5, 3, 5, 13.5, 11.5, 13.5, 10.5, 21, 19, 10.5, 12.5, 10.5]);
					break;

				case "bombardier":
					// Bomb + fuse
					g.lineStyle(0, 0, 0);
					g.beginFill(ICON_COLOR, 1);
					g.drawCircle(10.5, 14, 6.2);
					g.endFill();
					stroke(g, 2.2);
					line(g, 14.5, 9.5, 17.5, 6.5);
					line(g, 17.5, 6.5, 20, 7);
					g.lineStyle(0, 0, 0);
					g.beginFill(ICON_COLOR, 1);
					g.drawCircle(20, 5, 1.5);
					g.endFill();
					break;

				case "second_wind":
					// Lucide refresh-cw circular arrows
					stroke(g, 2.4);
					drawArc(g, 12, 12, 7.2, -145, 25);
					line(g, 16, 4.5, 18.8, 7.8);
					line(g, 18.8, 7.8, 14.5, 8.8);
					drawArc(g, 12, 12, 7.2, 35, 205);
					line(g, 8, 19.5, 5.2, 16.2);
					line(g, 5.2, 16.2, 9.5, 15.2);
					break;

				case "glass_cannon":
					// Alert triangle / shattered hazard
					fillPoly(g, [12, 3.5, 21, 19.5, 3, 19.5]);
					g.lineStyle(2.0, 0x181A1F, 1);
					line(g, 12, 9, 12, 14);
					g.lineStyle(0, 0, 0);
					g.beginFill(0x181A1F, 1);
					g.drawCircle(12, 16.8, 1.2);
					g.endFill();
					break;

				case "reverse":
					// Lucide arrow-left-right
					stroke(g, 2.3);
					line(g, 4, 8, 20, 8);
					line(g, 16, 4.5, 20, 8);
					line(g, 16, 11.5, 20, 8);
					line(g, 20, 16, 4, 16);
					line(g, 8, 12.5, 4, 16);
					line(g, 8, 19.5, 4, 16);
					break;

				case "cursed":
					// Lucide skull
					g.lineStyle(0, 0, 0);
					g.beginFill(ICON_COLOR, 1);
					g.drawCircle(12, 10.2, 6.5);
					g.drawRoundRect(8.2, 14, 7.6, 5.2, 2, 2);
					g.endFill();
					g.beginFill(0x14161B, 1);
					g.drawCircle(9.5, 10.5, 1.5);
					g.drawCircle(14.5, 10.5, 1.5);
					g.drawRect(10.2, 16.5, 1.1, 2.7);
					g.drawRect(12.7, 16.5, 1.1, 2.7);
					g.endFill();
					break;

				case "slippery":
					// Lucide snowflake (3 crossed axes + tips)
					stroke(g, 2.0);
					line(g, 12, 3, 12, 21);
					line(g, 4.2, 7.5, 19.8, 16.5);
					line(g, 19.8, 7.5, 4.2, 16.5);
					line(g, 9.8, 5, 12, 7);
					line(g, 14.2, 5, 12, 7);
					line(g, 9.8, 19, 12, 17);
					line(g, 14.2, 19, 12, 17);
					break;

				case "grounded":
					// Lucide arrow-down-to-line
					stroke(g, 2.5);
					line(g, 12, 4, 12, 15.5);
					line(g, 7, 11, 12, 16);
					line(g, 17, 11, 12, 16);
					line(g, 5, 19.5, 19, 19.5);
					break;

				case "time_bomb":
				default:
					// Lucide alarm-clock
					stroke(g, 2.2);
					g.drawCircle(12, 13, 6.8);
					line(g, 12, 9.2, 12, 13.2);
					line(g, 12, 13.2, 15, 14.8);
					line(g, 5, 5.5, 7.8, 3.5);
					line(g, 19, 5.5, 16.2, 3.5);
					break;
			};
		}

		private static function stroke(g:Graphics, thickness:Number):void
		{
			g.lineStyle(thickness, ICON_COLOR, 1, false, "normal", "round", "round");
		}

		private static function line(g:Graphics, x1:Number, y1:Number, x2:Number, y2:Number):void
		{
			g.moveTo(x1, y1);
			g.lineTo(x2, y2);
		}

		private static function fillPoly(g:Graphics, pts:Array):void
		{
			if (!pts || pts.length < 6) return;
			g.lineStyle(0, 0, 0);
			g.beginFill(ICON_COLOR, 1);
			g.moveTo(pts[0], pts[1]);
			for (var i:int = 2; i < pts.length; i += 2)
			{
				g.lineTo(pts[i], pts[i + 1]);
			};
			g.lineTo(pts[0], pts[1]);
			g.endFill();
		}

		private static function drawArc(g:Graphics, cx:Number, cy:Number, r:Number, degStart:Number, degEnd:Number):void
		{
			var steps:int = 12;
			for (var i:int = 0; i <= steps; i++)
			{
				var rad:Number = (degStart + (degEnd - degStart) * (i / steps)) * Math.PI / 180.0;
				var px:Number = cx + Math.cos(rad) * r;
				var py:Number = cy + Math.sin(rad) * r;
				if (i == 0) g.moveTo(px, py);
				else g.lineTo(px, py);
			};
		}
	}
}
