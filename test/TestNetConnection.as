package
{
	import flash.events.NetStatusEvent;
	
	import scripts.net.NetConnectionManager;
	
	// TEST BUILDS ONLY, see TestDriver.as.
	// the normal connection, plus clear trace output.
	public class TestNetConnection extends NetConnectionManager
	{
		
		// the login screen only offers the encrypted protocols.
		// when true, rtmpe becomes rtmp, and rtmpte becomes rtmpt
		public var useUnencrypted:Boolean = false;
		
		
		override public function createNetConnection(command:String, ... arguments):void
		{
			if (useUnencrypted)
				command = command.replace(/^rtmp(t?)e:/, "rtmp$1:");
			
			TestDriver.log("CONNECTING", "uri=" + command + "  proxyType=" + proxyType);
			
			arguments.unshift(command);
			super.createNetConnection.apply(this, arguments);
		}
		
		
		override protected function onConnectionStatus(event:NetStatusEvent):void
		{
			var app:Object = event.info.application;
			
			TestDriver.log("STATUS", event.info.code +
				(event.info.description ? "  description=" + event.info.description : "") +
				(app ? "  application=" + (app.code ? app.code : app) : ""));
			
			if (event.info.code == "NetConnection.Connect.Success")
				TestDriver.log("CONNECTED", "protocol=" + protocol + "  usingTLS=" + usingTLS + "  connectedProxyType=" + connectedProxyType + "  uri=" + uri);
			
			super.onConnectionStatus(event);
		}
		
	}
}
