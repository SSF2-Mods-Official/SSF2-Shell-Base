package
{
	import flash.desktop.NativeApplication;
	import flash.display.Sprite;
	import flash.events.Event;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;

	public class RosterColsFixture extends Sprite
	{
		public function RosterColsFixture()
		{
			addEventListener(Event.ADDED_TO_STAGE, onStage);
		}

		private function onStage(e:Event):void
		{
			var failure:String;
			var plan:Object;
			var last:int;
			removeEventListener(Event.ADDED_TO_STAGE, onStage);
			failure = "";
			plan = GridRows.rosterCols(150);
			if (int(plan.cols) == 14)
			{
				failure = "150 stayed at 14 columns";
			}
			else if (int(plan.cols) != 20 || int(plan.rows) != 8)
			{
				failure = "150 got cols=" + plan.cols + " rows=" + plan.rows;
			}
			else
			{
				last = 150 - 20 * 7;
				if (last != 10)
				{
					failure = "150 last row " + last;
				}
				else if (int(plan.cell) < 26 || int(plan.cell) > 28)
				{
					failure = "150 cell " + plan.cell;
				};
			};
			if (!failure)
			{
				plan = GridRows.rosterCols(120);
				if (int(plan.cols) <= 14 || int(plan.rows) >= 9)
				{
					failure = "120 cols=" + plan.cols + " rows=" + plan.rows;
				};
			};
			if (!failure)
			{
				plan = GridRows.rosterCols(49);
				if (int(plan.cols) != 14 || Number(plan.cell) > 42)
				{
					failure = "vanilla cols=" + plan.cols + " cell=" + plan.cell;
				};
			};
			try
			{
				var file:File = File.applicationStorageDirectory.resolvePath("roster-cols-fixture.txt");
				var stream:FileStream = new FileStream();
				stream.open(file, FileMode.WRITE);
				stream.writeUTFBytes(failure ? ("FAIL " + failure) : "OK");
				stream.close();
			}
			catch (err:*)
			{
			};
			NativeApplication.nativeApplication.exit(failure ? 1 : 0);
		}
	}
}
