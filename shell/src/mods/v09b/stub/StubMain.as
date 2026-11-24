package
{
	import flash.display.Sprite;

	/**
	 * Document class for the inject SWF. Default-package SSF2Event + SSF2API
	 * + InteractiveSprite for bare timeline Multinames. Do not write `com.…`
	 * here — that throws #1065 Variable com when Loader instantiates this class.
	 */
	public class StubMain extends Sprite
	{
		private static var s_keepEvent:Class = SSF2Event;
		private static var s_keepApi:Class = SSF2API;
		private static var s_keepSprite:Class = InteractiveSprite;

		public function StubMain()
		{
			super();
		}
	}
}
