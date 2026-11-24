package
{
	import flash.display.Sprite;

	/**
	 * Document class for the inject SWF. Default-package SSF2Event + SSF2API
	 * for bare timeline Multinames. Do not write `com.…` here — that throws
	 * #1065 Variable com when Loader instantiates this class.
	 */
	public class StubMain extends Sprite
	{
		private static var s_keepEvent:Class = SSF2Event;
		private static var s_keepApi:Class = SSF2API;

		public function StubMain()
		{
			super();
		}
	}
}
