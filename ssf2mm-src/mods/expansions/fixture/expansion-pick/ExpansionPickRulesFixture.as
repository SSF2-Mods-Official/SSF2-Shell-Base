package
{
	import flash.desktop.NativeApplication;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;

	import flash.display.BitmapData;
	import com.mcleodgaming.ssf2.util.ExpansionPickReadyRules;

	/**
	 * Regression: stock mario/null must not arm expansion pick-ready (CSS freeze).
	 * Expansion id with pack folder must arm. Result: Local Store expansion-pick-rules.txt
	 */
	public class ExpansionPickRulesFixture extends Sprite
	{
		private var m_lines:Array = [];
		private var m_failed:Boolean = false;

		public function ExpansionPickRulesFixture()
		{
			addEventListener(Event.ADDED_TO_STAGE, onStage);
		}

		private function onStage(e:Event):void
		{
			removeEventListener(Event.ADDED_TO_STAGE, onStage);
			try
			{
				run();
			}
			catch (err:*)
			{
				fail("threw " + err);
			};
			finish();
		}

		private function run():void
		{
			var stock:Array;
			var i:int;
			var id:String;
			line("expansion_pick_rules via=stock-gate+pack-arm");
			stock = ["mario", "null", "undefined", "random", "cxp", "xp", "rand", "blankmc",
				"tails", "pikachu", "sonic", "goku", ""];
			i = 0;
			while (i < stock.length)
			{
				id = String(stock[i]);
				if (!ExpansionPickReadyRules.isStockOrJunkId(id) && id != "")
				{
					fail("stock not junk id=" + id);
				};
				if (ExpansionPickReadyRules.shouldArmPick(id, true))
				{
					fail("stock must not arm even with folder id=" + id);
				};
				if (ExpansionPickReadyRules.shouldArmPick(id, false))
				{
					fail("stock must not arm without folder id=" + id);
				};
				i++;
			};
			line("stock_gate ok n=" + stock.length);

			if (!ExpansionPickReadyRules.isVanillaRosterId("tails"))
			{
				fail("tails must be vanilla");
			};
			if (!ExpansionPickReadyRules.isVanillaRosterId("Tails"))
			{
				fail("Tails casing must be vanilla");
			};
			if (ExpansionPickReadyRules.isVanillaRosterId("silver"))
			{
				fail("silver pack id must not be vanilla");
			};
			if (!ExpansionPickReadyRules.tailsNotSilverOk(true, false, "tails"))
			{
				fail("vanilla tails → tails symbols must pass");
			};
			if (ExpansionPickReadyRules.tailsNotSilverOk(true, true, "tails"))
			{
				fail("vanilla tails with pack folder alias must fail");
			};
			if (ExpansionPickReadyRules.tailsNotSilverOk(true, false, "silver"))
			{
				fail("vanilla tails resolving silver must fail");
			};
			line("tails_not_silver ok");

			if (ExpansionPickReadyRules.firstPackPath(
				"C:/expansions/character/Silver",
				"C:/expansions/character/Tails") != "C:/expansions/character/Silver")
			{
				fail("duplicate silver id must keep the Silver folder");
			};
			if (ExpansionPickReadyRules.firstPackPath("", "C:/expansions/character/Tails")
				!= "C:/expansions/character/Tails")
			{
				fail("empty pack path must take the incoming folder");
			};
			line("first_pack_path ok");

			if (ExpansionPickReadyRules.shouldArmPick("len", false))
			{
				fail("len without folder must not arm");
			};
			if (!ExpansionPickReadyRules.shouldArmPick("len", true))
			{
				fail("len with folder must arm");
			};
			if (!ExpansionPickReadyRules.shouldArmPick("fox4", true))
			{
				fail("fox4 with folder must arm");
			};
			line("pack_arm ok");

			if (!ExpansionPickReadyRules.shouldArmPaWaiter(false, false))
			{
				fail("first cold pa waiter must arm");
			};
			if (!ExpansionPickReadyRules.shouldArmPaWaiter(false, true))
			{
				fail("first warm pa must still refresh once");
			};
			if (ExpansionPickReadyRules.shouldArmPaWaiter(true, false))
			{
				fail("second pa waiter must not re-arm");
			};
			if (ExpansionPickReadyRules.shouldArmPaWaiter(true, true))
			{
				fail("second warm refresh must not re-arm");
			};
			line("pa_waiter_once ok");

			/* changePic mapped-expansion surface: never Mario when pack pick. */
			if (ExpansionPickReadyRules.mappedPickPaSurface(true, false, true) != "folder")
			{
				fail("folder PA must win");
			};
			if (ExpansionPickReadyRules.mappedPickPaSurface(false, true, true) != "library")
			{
				fail("library MC ok when no folder yet");
			};
			if (ExpansionPickReadyRules.mappedPickPaSurface(false, false, true) != "empty")
			{
				fail("expansion pending must be empty not mario");
			};
			if (ExpansionPickReadyRules.mappedPickPaSurface(false, false, false) != "mario")
			{
				fail("stock miss may use mario");
			};
			if (ExpansionPickReadyRules.mappedPickPaSurface(false, false, true) == "mario")
			{
				fail("expansion must never resolve to mario");
			};
			line("mapped_pa_surface ok");

			/* HUD: pack pick must have a real name + non-default series symbol. */
			if (ExpansionPickReadyRules.hudNameOk(""))
			{
				fail("empty HUD name must fail");
			};
			if (ExpansionPickReadyRules.hudNameOk("   "))
			{
				fail("blank HUD name must fail");
			};
			if (!ExpansionPickReadyRules.hudNameOk("Black Len"))
			{
				fail("Black Len HUD name must pass");
			};
			if (ExpansionPickReadyRules.hudSeriesOk("") || ExpansionPickReadyRules.hudSeriesOk("smash_symbol"))
			{
				fail("default/empty series symbol must fail for pack");
			};
			if (!ExpansionPickReadyRules.hudSeriesOk("streetfighter_symbol"))
			{
				fail("pack seriesIcon must pass");
			};
			line("hud_name_series ok");

			/* Costume change: expansion must not land Mario PA; stock may. */
			if (ExpansionPickReadyRules.costumePaOk(true, "mario"))
			{
				fail("costume mario for expansion must fail");
			};
			if (!ExpansionPickReadyRules.costumePaOk(true, "folder"))
			{
				fail("costume folder for expansion must pass");
			};
			if (!ExpansionPickReadyRules.costumePaOk(false, "mario"))
			{
				fail("stock costume may keep mario fallback");
			};
			line("costume_pa ok");

			/* Select/switch: expansion costume>0 must apply; Mario fail; stock may skip. */
			if (ExpansionPickReadyRules.costumeApplyOk(true, "folder", 6, false))
			{
				fail("expansion costume apply must require applied");
			};
			if (!ExpansionPickReadyRules.costumeApplyOk(true, "folder", 6, true))
			{
				fail("expansion costume apply with folder+applied must pass");
			};
			if (ExpansionPickReadyRules.costumeApplyOk(true, "mario", 6, true))
			{
				fail("expansion costume apply must reject mario");
			};
			if (!ExpansionPickReadyRules.costumeApplyOk(true, "folder", 0, false))
			{
				fail("expansion base costume may skip recolor");
			};
			if (!ExpansionPickReadyRules.costumeApplyOk(false, "mario", 6, false))
			{
				fail("stock may mario without apply");
			};
			line("costume_apply ok");
			judgeCostumeBitmapRecolor();
			line("pick_rules stock=0 arm=1 once=1 no-mario=1 hud=1 costume=1 apply=1 bmp=1");
		}

		/**
		 * Folder player-box PA is a Bitmap — costume pick must change pixels
		 * (setColorFilterCharacter alone leaves natural art).
		 */
		private function judgeCostumeBitmapRecolor():void
		{
			var bd:BitmapData;
			var before:uint;
			var after:uint;
			var hits:int;
			bd = new BitmapData(4, 4, true, 0xFFFF0000);
			before = uint(bd.getPixel32(1, 1));
			hits = ExpansionPickReadyRules.remapPaBitmapExact(
				bd, [0xFFFF0000], [0xFF00FF00]);
			after = uint(bd.getPixel32(1, 1));
			if (!ExpansionPickReadyRules.costumeBitmapRecolorOk(before, after, hits))
			{
				fail("costume bitmap PA pixels must change hits=" + hits);
			};
			if ((after & 0xFFFFFF) != 0x00FF00)
			{
				fail("costume bitmap PA pixel should be remapped green");
			};
			bd.dispose();
			line("costume_bitmap_recolor ok hits=" + hits);
		}

		private function line(s:String):void
		{
			m_lines.push(s);
			trace("[pick_rules] " + s);
		}

		private function fail(s:String):void
		{
			m_failed = true;
			m_lines.push("FAIL " + s);
			trace("[pick_rules] FAIL " + s);
		}

		private function finish():void
		{
			var file:File;
			var stream:FileStream;
			m_lines.push(m_failed ? "FAIL" : "OK");
			try
			{
				file = File.applicationStorageDirectory.resolvePath("expansion-pick-rules.txt");
				stream = new FileStream();
				stream.open(file, FileMode.WRITE);
				stream.writeUTFBytes(m_lines.join("\n"));
				stream.close();
			}
			catch (w:*)
			{
			};
			NativeApplication.nativeApplication.exit(m_failed ? 1 : 0);
		}
	}
}
