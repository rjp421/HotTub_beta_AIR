package
{
	import scripts.net.NetConnectionClient;
	
	// TEST BUILDS ONLY, see TestDriver.as.
	// traces what the server calls, then does what the app normally does.
	//
	// this overrides the methods instead of adding event listeners, because the app
	// skips adding its own listeners when it finds that one exists already.
	public class TestNetConnectionClient extends NetConnectionClient
	{
		
		override public function setUserID(clientID:String, acctID:String, userID:String, userName:String, userListObj:Object, blockedUsersObj:Object):void
		{
			TestDriver.log("LOGIN OK", "userName=" + userName + "  userID=" + userID + "  acctID=" + acctID);
			super.setUserID(clientID, acctID, userID, userName, userListObj, blockedUsersObj);
		}
		
		override public function loginFail(reason:String):void
		{
			TestDriver.log("LOGIN FAILED", "reason=" + reason);
			super.loginFail(reason);
		}
		
		override public function receiveMessage(msgObj:Object):void
		{
			TestDriver.log("MESSAGE", "from=" + msgObj.userName + "  msg=" + msgObj.msg);
			super.receiveMessage(msgObj);
		}
		
		override public function showAdminMessage(msgObj:Object):void
		{
			TestDriver.log("ADMIN MESSAGE", msgObj.msg);
			super.showAdminMessage(msgObj);
		}
		
		override public function receivePrivateMessage(msgObj:Object):void
		{
			TestDriver.log("PRIVATE MESSAGE", "from=" + msgObj.fromUserName + "  to=" + msgObj.toUserName + "  msg=" + msgObj.msg);
			super.receivePrivateMessage(msgObj);
		}
		
		override public function kicked(tmpObj:Object):void
		{
			TestDriver.log("KICKED", "by=" + tmpObj.adminname + "  reason=" + tmpObj.reason);
			super.kicked(tmpObj);
		}
		
		override public function banned(tmpObj:Object):void
		{
			TestDriver.log("BANNED", "by=" + tmpObj.adminname + "  date=" + tmpObj.banDate + "  reason=" + tmpObj.reason);
			super.banned(tmpObj);
		}
		
		override public function setHost(userID:Number):void
		{
			TestDriver.log("SET HOST", "userID=" + userID);
			super.setHost(userID);
		}
		
		override public function userList_addUser(tmpObj:Object):void
		{
			TestDriver.log("USER JOINED", "userName=" + tmpObj.userName + "  userID=" + tmpObj.userID);
			super.userList_addUser(tmpObj);
		}
		
		override public function userList_removeUser(tmpObj:Object):void
		{
			TestDriver.log("USER LEFT", "userName=" + tmpObj.userName + "  userID=" + tmpObj.userID);
			super.userList_removeUser(tmpObj);
		}
		
		override public function userVideoOn(_userID:Number):void
		{
			TestDriver.log("VIDEO ON", "userID=" + _userID);
			super.userVideoOn(_userID);
		}
		
		override public function userVideoOff(_userID:Number):void
		{
			TestDriver.log("VIDEO OFF", "userID=" + _userID);
			super.userVideoOff(_userID);
		}
		
		override public function userAudioOn(_userID:Number):void
		{
			TestDriver.log("AUDIO ON", "userID=" + _userID);
			super.userAudioOn(_userID);
		}
		
		override public function userAudioOff(_userID:Number):void
		{
			TestDriver.log("AUDIO OFF", "userID=" + _userID);
			super.userAudioOff(_userID);
		}
		
	}
}
