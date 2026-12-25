package
{
	import com.mcleodgaming.ssf2.util.PaletteDeep;
	import com.mcleodgaming.ssf2.util.TextureMaskRuntime;
	import flash.desktop.NativeApplication;
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.MovieClip;
	import flash.display.Shape;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.geom.Rectangle;

	/**
	 * Verifies TextureMaskRuntime.applyToTree, applyToCharacter, and PaletteDeep.replacePaletteDeepStock
	 * on real MovieClip + Bitmap + Shape trees (catching runtime ReferenceErrors like missing imports
	 * and verifying outline preservation, shaded texture replacement, and restore on costume switch).
	 */
	public class TextureMaskFixture extends Sprite
	{
		public function TextureMaskFixture()
		{
			addEventListener(Event.ADDED_TO_STAGE, onStage);
		}

		private function onStage(e:Event):void
		{
			var failure:String = null;
			removeEventListener(Event.ADDED_TO_STAGE, onStage);
			var step:String = "0";
			try
			{
				failure = check(function(s:String):void { step = s; });
			}
			catch (err:*)
			{
				failure = "step=" + step + " threw " + String(err);
			}
			trace(failure ? ("FIXTURE FAIL " + failure) : "FIXTURE OK");
			try
			{
				writeResult(failure);
			}
			catch (writeErr:*)
			{
				trace("FIXTURE write " + writeErr);
			}
			NativeApplication.nativeApplication.exit(failure ? 1 : 0);
		}

		private function check(mark:Function):String
		{
			mark("1-register");
			// 1. Register a bright cyan/orange test texture (16x16)
			var tex:BitmapData = new BitmapData(16, 16, false, 0xFF22CCFF);
			TextureMaskRuntime.registerTexture("fixture_tex.png", tex);
			if (!TextureMaskRuntime.getTextureEntry("fixture_tex.png"))
			{
				return "texture not registered";
			}

			mark("2-sprite");
			//    outline #262626 at x=0, body shadow #515151 at x=4, body highlight #FFFFFF at x=10
			var spriteBd:BitmapData = new BitmapData(20, 20, true, 0x00000000);
			spriteBd.fillRect(new Rectangle(0, 0, 20, 20), 0xFF262626);
			spriteBd.fillRect(new Rectangle(2, 2, 8, 16), 0xFF515151);
			spriteBd.fillRect(new Rectangle(10, 2, 8, 16), 0xFFFFFFFF);

			// 3. Wrap inside MovieClip -> stance MovieClip -> Bitmap (exact in-game hierarchy!)
			var stanceMc:MovieClip = new MovieClip();
			var bmp:Bitmap = new Bitmap(spriteBd);
			stanceMc.addChild(bmp);
			var outerMc:MovieClip = new MovieClip();
			outerMc["stance"] = stanceMc;
			outerMc.addChild(stanceMc);
			var fakeChar:Object = { "MC": outerMc };

			var pal:Object = {
				"colors": [0xFF262626],
				"replacements": [0xFFEBEFF7],
				"textureMasks": [{
					"image": "fixture_tex.png",
					"colors": ["0xFFFFFFFF", "0xFF515151"],
					"mode": "shaded",
					"fit": "cover"
				}]
			};

			mark("3-applyToCharacter");
			// Test applyToCharacter (this failed before due to missing Sprite import & protected m_sprite!)
			TextureMaskRuntime.applyToCharacter(fakeChar, pal, pal);

			mark("4-checkPixels");

			var outlinePx:uint = bmp.bitmapData.getPixel32(0, 10);
			var shadowPx:uint = bmp.bitmapData.getPixel32(4, 10);
			var brightPx:uint = bmp.bitmapData.getPixel32(12, 10);

			if (outlinePx != 0xFF262626)
			{
				return "applyToCharacter modified outline pixel: 0x" + outlinePx.toString(16);
			}
			if (shadowPx == 0xFF515151 || brightPx == 0xFFFFFFFF)
			{
				return "applyToCharacter did not mask body pixels: shadow=0x" + shadowPx.toString(16) + " bright=0x" + brightPx.toString(16);
			}
			// Verify shaded mode: bright pixel must be brighter than shadow pixel
			var shadowB:int = shadowPx & 0xFF;
			var brightB:int = brightPx & 0xFF;
			if (!(brightB > shadowB + 20))
			{
				return "shaded mode did not preserve luminance difference: shadowB=" + shadowB + " brightB=" + brightB;
			}

			mark("5-restore");
			// 4. Test restore when switching to a non-textured palette
			TextureMaskRuntime.applyToCharacter(fakeChar, { "colors": [], "replacements": [] }, null);
			var restoredShadow:uint = bmp.bitmapData.getPixel32(4, 10);
			if (restoredShadow != 0xFF515151)
			{
				return "restore failed: got 0x" + restoredShadow.toString(16);
			}

			mark("6-replacePaletteDeep");
			var cssMc:MovieClip = new MovieClip();
			var cssBd:BitmapData = spriteBd.clone();
			var cssBmp:Bitmap = new Bitmap(cssBd);
			cssMc.addChild(cssBmp);
			PaletteDeep.replacePaletteDeepStock(cssMc, pal, 12, true, false, false);

			var cssOutline:uint = cssBmp.bitmapData.getPixel32(0, 10);
			var cssBody:uint = cssBmp.bitmapData.getPixel32(12, 10);
			if (cssOutline != 0xFFEBEFF7)
			{
				return "replacePaletteDeepStock failed flat outline swap: 0x" + cssOutline.toString(16);
			}
			if (cssBody == 0xFFFFFFFF || (cssBody & 0xFF) < 180)
			{
				return "replacePaletteDeepStock failed texture mask on body: 0x" + cssBody.toString(16);
			}

			// 6. Test combinePaletteBlocksStock preserves textureMasks
			var merged:Object = PaletteDeep.combinePaletteBlocksStock(pal, { "colors": [0xFF000000], "replacements": [0xFF111111] });
			if (!TextureMaskRuntime.hasMasks(merged))
			{
				return "combinePaletteBlocksStock dropped textureMasks";
			}

			// 7. Verify PaletteMakerUtils.coercePaletteColors preserves textureMasks in source
			var pmFile:File = new File(File.applicationDirectory.nativePath + "/../src/com/sbxmod/paletteMaker/PaletteMakerUtils.as");
			if (!pmFile.exists) return "missing PaletteMakerUtils.as";
			var fs:FileStream = new FileStream();
			fs.open(pmFile, FileMode.READ);
			var pmSrc:String = fs.readUTFBytes(fs.bytesAvailable);
			fs.close();
			if (pmSrc.indexOf("out.textureMasks = TextureMaskRuntime.cloneMasks") < 0)
			{
				return "coercePaletteColors missing textureMasks preservation";
			}

			// 8. Test timeline-safe HD (3x) overlay + never mutating bmp.scaleX + restore
			mark("8-hd");
			var hdMc:MovieClip = new MovieClip();
			var hdBd:BitmapData = spriteBd.clone();
			var hdBmp:Bitmap = new Bitmap(hdBd);
			hdMc.addChild(hdBmp);
			var hdPal:Object = {
				"colors": [],
				"replacements": [],
				"textureMasks": [{
					"image": "fixture_tex.png",
					"colors": ["0xFFFFFFFF", "0xFF515151"],
					"mode": "shaded",
					"detail": "hd",
					"fit": "cover"
				}]
			};
			TextureMaskRuntime.applyToTree(hdMc, hdPal, 12);
			// Timeline source Bitmap MUST keep scaleX == 1.0 (never detached from Flash timeline!)
			if (Math.abs(hdBmp.scaleX - 1.0) > 0.001)
			{
				return "HD mutated timeline bmp.scaleX: " + hdBmp.scaleX;
			}
			var hdOv:Bitmap = hdMc.getChildByName("__tmHdOverlay") as Bitmap;
			if (!hdOv || !hdOv.bitmapData)
			{
				return "HD overlay Bitmap not created";
			}
			if (hdOv.bitmapData.width != 60 || hdOv.bitmapData.height != 60)
			{
				return "HD overlay did not upscale 3x: " + hdOv.bitmapData.width + "x" + hdOv.bitmapData.height;
			}
			if (Math.abs(hdOv.scaleX - (1.0 / 3.0)) > 0.01)
			{
				return "HD overlay did not compensate scaleX: " + hdOv.scaleX;
			}
			// Restore HD back to 1x: overlay removed & source BitmapData pixels restored
			TextureMaskRuntime.applyToTree(hdMc, null, 12);
			if (hdMc.getChildByName("__tmHdOverlay") != null)
			{
				return "HD overlay not removed on restore";
			}
			if (hdBmp.bitmapData.getPixel32(4, 10) != 0xFF515151)
			{
				return "HD restore did not restore 1x pixels: 0x" + hdBmp.bitmapData.getPixel32(4, 10).toString(16);
			}

			// 9. Test Chowder (screen-locked scrolling) shifts sampled pixels when sprite moves
			mark("9-chowder");
			var gradTex:BitmapData = new BitmapData(32, 32, false, 0xFF000000);
			for (var gx:int = 0; gx < 32; gx++)
			{
				gradTex.fillRect(new Rectangle(gx, 0, 1, 32), 0xFF000000 | ((gx * 8) << 16) | (gx * 8));
			}
			TextureMaskRuntime.registerTexture("grad_chowder.png", gradTex);
			var chMc:MovieClip = new MovieClip();
			var chBmp:Bitmap = new Bitmap(spriteBd.clone());
			chMc.addChild(chBmp);
			stage.addChild(chMc);
			var chPal:Object = {
				"colors": [],
				"replacements": [],
				"textureMasks": [{
					"image": "grad_chowder.png",
					"colors": ["0xFFFFFFFF", "0xFF515151"],
					"mode": "flat",
					"motion": "chowder",
					"fit": "cover"
				}]
			};
			chMc.x = 0;
			TextureMaskRuntime.applyToTree(chMc, chPal, 12);
			var pxAt0:uint = chBmp.bitmapData.getPixel32(12, 10);
			chMc.x = 10;
			TextureMaskRuntime.applyToTree(chMc, chPal, 12);
			var pxAt10:uint = chBmp.bitmapData.getPixel32(12, 10);
			stage.removeChild(chMc);
			if (pxAt0 == pxAt10)
			{
				return "Chowder did not shift pixels on move: pxAt0=0x" + pxAt0.toString(16) + " pxAt10=0x" + pxAt10.toString(16);
			}

			return null;
		}

		private function writeResult(failure:String):void
		{
			var file:File = File.applicationStorageDirectory.resolvePath("texture-mask-fixture.txt");
			var stream:FileStream = new FileStream();
			stream.open(file, FileMode.WRITE);
			stream.writeUTFBytes(failure ? ("FAIL " + failure) : "OK");
			stream.close();
		}
	}
}
