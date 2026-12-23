package
{
	
	import me.whohacked.app.ServerSettings;
	
	/**
	 * DEBUG BUILDS ONLY.
	 * 
	 * Connects to the production server without changing ServerSettings.as.
	 * It is only in the build made with asconfig.production.json,
	 * "Launch SWF - PRODUCTION server" in VS Code.
	 */
	[Mixin]
	public class UseProductionServer
	{
		
		// runs before anything else in the app
		public static function init(root:*):void
		{
			ServerSettings.current = ServerSettings.PRODUCTION;
			
			trace("UseProductionServer: server=" + ServerSettings.current.name + "  host=" + ServerSettings.current.host);
		}
		
	}
	
}
