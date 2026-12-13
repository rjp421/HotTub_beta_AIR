package me.whohacked.app
{
	
	/**
	 * The only place the server name, ports and website address are set.
	 * 
	 * To switch servers, change "current" below to TEST or PRODUCTION.
	 * A release must use PRODUCTION.
	 */
	public class ServerSettings
	{
		
		public static const TEST:Object = {
			name: "test",
			host: "192.168.10.192",
			website: "https://192.168.10.192/tub2010_register/index.php"
		};
		
		public static const PRODUCTION:Object = {
			name: "production",
			host: "whohacked.me",
			website: "https://whohacked.me/tub2010_register/index.php"
		};
		
		
		// >>> the server in use <<<
		public static var current:Object = TEST;
		
		
		// the same on both servers.
		// the port is always sent, or AIR may quietly try other ports and protocols.
		private static const PORTS:Object = {
			rtmp: 1935,
			rtmpe: 1935,
			rtmpt: 80,
			rtmpte: 80,
			rtmps: 8443, // not 443, which is only the website
			rtmfp: 1935 // UDP, then the server moves the client to RTMFP_PORT_RANGE
		};
		
		private static const RTMFP_PORT_RANGE:String = "19350-19360";
		
		private static const APP_NAME:String = "tub2010_server";
		
		
		public static function getPorts(protocol:String):String
		{
			return PORTS[protocol] + (protocol == "rtmfp" ? ", " + RTMFP_PORT_RANGE : "");
		}
		
		
		// i.e. rtmpe://host:1935/tub2010_server/lobby
		public static function getServerURI(protocol:String, roomName:String):String
		{
			return protocol + "://" + current.host + ":" + PORTS[protocol] + "/" + APP_NAME + "/" + roomName.toLowerCase();
		}
		
		
		public static function getRegisterLink():String
		{
			return "<a href='event:" + current.website + "' target='_blank'>CREATE/EDIT YOUR ACCOUNT @ " + current.website + "</a>";
		}
		
	}
}
