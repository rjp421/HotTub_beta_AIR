package
{
	import flash.desktop.NativeApplication;
	import flash.events.ErrorEvent;
	import flash.events.Event;
	import flash.events.InvokeEvent;
	import flash.events.MouseEvent;
	import flash.events.TimerEvent;
	import flash.events.UncaughtErrorEvent;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.media.Camera;
	import flash.media.Microphone;
	import flash.media.SoundMixer;
	import flash.media.SoundTransform;
	import flash.system.Capabilities;
	import flash.utils.Timer;
	import flash.utils.setTimeout;
	
	import mx.core.FlexGlobals;
	import mx.events.ListEvent;
	import mx.managers.PopUpManager;
	
	import components.popups.UserListMenu_PopUpTitleWindow;
	
	import me.whohacked.app.AppWideEventDispatcher_Singleton;
	import me.whohacked.app.AppWide_Singleton;
	import me.whohacked.app.ServerSettings;
	
	/**
	 * TEST BUILDS ONLY.
	 * 
	 * Drives the app from outside, using the same buttons a person would click.
	 * Only asconfig.test.json compiles the "test" folder, asconfig.json does not,
	 * so none of this is in the normal app. Start it with test\run-test.ps1
	 * 
	 * Start-up arguments, all optional:
	 *   server=test|production  protocol=rtmpe  room=lobby  user=airtest1
	 *   passfile=<file with user=password lines, kept outside the project>
	 *   cmdfile=<file this reads commands from, one per line>
	 *   logfile=<file the [TEST] lines are also written to>
	 * 
	 * Commands:
	 *   login <user> <protocol> [wrongpass]   (a user not in the passfile is a guest)
	 *   logout | status | users | stats | statsevery <seconds, 0 stops> | quality low|medium|high|hd | silent | quit
	 *   drop (lose the connection without logging out) | cancel (the login button while connecting)
	 *   loginfail <reason>                    (as if the server refused the login)
	 *   logincancel <user> <protocol> <ms>    (log in, then press Cancel after that time)
	 *   say <text> | pm <user> <text>
	 *   devices | camera <name> | microphone <name>
	 *   cam on|off | mic on|off | watch <user> | listen <user>
	 *   gag|ungag|kick|sethost|whois <test user> [reason]
	 *   ban <test user> [reason] | unban <ip>
	 */
	[Mixin]
	public class TestDriver
	{
		
		// admin commands are refused for everyone else, they are real accounts
		private static const TEST_USERS:Array = ["airtest1", "airtest2", "airmod"];
		
		private static var __args:Object = {};
		private static var __passwords:Object = {};
		private static var __nc:TestNetConnection;
		private static var __isInvoked:Boolean;
		private static var __isAppComplete:Boolean;
		private static var __cmdFilePosition:Number = 0;
		private static var __cmdTimer:Timer;
		
		
		// called by Flex before the app is created
		public static function init(root:*):void
		{
			if (!Capabilities.isDebugger) return;
			
			__nc = new TestNetConnection();
			__nc.client = new TestNetConnectionClient();
			AppWide_Singleton.getInstance().localNetConnection = __nc;
			
			root.loaderInfo.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, onUncaughtError);
			
			AppWideEventDispatcher_Singleton.getInstance().addEventListener("onApplicationComplete", onAppComplete);
			NativeApplication.nativeApplication.addEventListener(InvokeEvent.INVOKE, onInvoke);
		}
		
		
		public static function log(what:String, details:String=""):void
		{
			var line:String = "[TEST] " + new Date().toTimeString().split(" ")[0] + " " + what + (details.length ? "  " + details : "");
			
			trace(line);
			
			if (__args.logfile)
			{
				var fs:FileStream = new FileStream();
				fs.open(new File(__args.logfile), FileMode.APPEND);
				fs.writeUTFBytes(line + "\r\n");
				fs.close();
			}
		}
		
		
		private static function get app():Object
		{
			return FlexGlobals.topLevelApplication;
		}
		
		
		private static function onUncaughtError(event:UncaughtErrorEvent):void
		{
			var details:String = String(event.error);
			
			if (event.error is Error)
				details = (event.error as Error).getStackTrace();
			else if (event.error is ErrorEvent)
				details = (event.error as ErrorEvent).text;
			
			log("UNCAUGHT ERROR", details);
		}
		
		
		private static function onInvoke(event:InvokeEvent):void
		{
			if (__isInvoked) return;
			__isInvoked = true;
			
			for each (var arg:String in event.arguments)
			{
				var i:int = arg.indexOf("=");
				if (i > 0) __args[arg.substr(0, i)] = arg.substr(i + 1);
			}
			
			if (__args.server)
				ServerSettings.current = (__args.server == "production" ? ServerSettings.PRODUCTION : ServerSettings.TEST);
			
			if (__args.passfile)
			{
				for each (var line:String in readFile(__args.passfile, 0).split(/\r?\n/))
				{
					i = line.indexOf("=");
					if (i > 0) __passwords[line.substr(0, i)] = line.substr(i + 1);
				}
			}
			
			start();
		}
		
		
		private static function onAppComplete(event:Event):void
		{
			__isAppComplete = true;
			start();
		}
		
		
		private static function start():void
		{
			if (!__isInvoked || !__isAppComplete) return;
			
			log("READY", "server=" + ServerSettings.current.name + "  host=" + ServerSettings.current.host + "  version=" + AppWide_Singleton.getInstance().version + "  runtime=" + NativeApplication.nativeApplication.runtimeVersion);
			
			if (__args.user)
				setTimeout(login, 500, __args.user, __args.protocol ? __args.protocol : "rtmpe", false);
			
			startMonitor();

			if (__args.cmdfile)
			{
				__cmdTimer = new Timer(250);
				__cmdTimer.addEventListener(TimerEvent.TIMER, readCommands);
				__cmdTimer.start();
			}
		}
		
		
		private static function readFile(path:String, position:Number):String
		{
			var fs:FileStream = new FileStream();
			fs.open(new File(path), FileMode.READ);
			fs.position = position;
			var str:String = fs.readUTFBytes(fs.bytesAvailable);
			fs.close();
			return str;
		}
		
		
		// runs the lines added since the last time
		private static function readCommands(event:TimerEvent):void
		{
			var file:File = new File(__args.cmdfile);
			if (!file.exists || file.size <= __cmdFilePosition) return;
			
			var str:String = readFile(__args.cmdfile, __cmdFilePosition);
			__cmdFilePosition = file.size;
			
			for each (var line:String in str.split(/\r?\n/))
			{
				if (!line.length) continue;
				
				log("COMMAND", line);
				
				try {
					run(line);
				} catch (e:Error) {
					log("COMMAND ERROR", e.getStackTrace());
				}
			}
		}
		
		
		private static function run(line:String):void
		{
			var words:Array = line.split(" ");
			var cmd:String = words[0];
			var rest:String = words.slice(1).join(" ");
			var afterUser:String = words.slice(2).join(" ");
			
			switch (cmd)
			{
				case "login":
					login(words[1], words[2], words[3] == "wrongpass");
					break;
				case "logout":
					click(app.applicationBar.logoutBtn);
					break;
				case "drop":
					__nc.close();
					break;
				case "loginfail":
					__nc.client.loginFail(words[1]);
					break;
				case "logincancel":
					login(words[1], words[2], false);
					setTimeout(clickIfLabel, 250 + Number(words[3]), app.loginPanel.loginBtn, "Cancel");
					break;
				case "cancel":
					clickIfLabel(app.loginPanel.loginBtn, "Cancel");
					break;
				case "status":
					log("SCREEN", "state=" + app.currentState + "  connected=" + __nc.connected + "  loginMessage=" + app.loginPanel.loginStatusInfo_T.text + "  popups=" + app.systemManager.popUpChildren.numChildren);
					break;
				case "users":
					logUsers();
					break;
				case "stats":
					logStats();
					break;
				case "silent":
					// sound still arrives and is counted, only the speakers stay quiet (no echo through Stereo Mix)
					SoundMixer.soundTransform = new SoundTransform(0);
					log("SILENT");
					break;
				case "statsevery":
					statsEvery(Number(words[1]));
					break;
				case "quality":
					app.loginPanel[words[1] + "Quality_RB"].selected = true;
					AppWide_Singleton.getInstance().setAppInfo("defaultQuality", words[1]);
					log("QUALITY", words[1]);
					break;
				case "quit":
					NativeApplication.nativeApplication.exit();
					break;
				case "say":
					say(rest);
					break;
				case "pm":
					openUserMenu(words[1], "pm", function(popUp:Object):void {
						popUp.pmText_TI.text = afterUser;
						click(popUp.sendMsgBtn);
					});
					break;
				case "devices":
					log("CAMERAS", Camera.names.join(" | "));
					log("MICROPHONES", Microphone.names.join(" | "));
					break;
				case "camera":
					AppWide_Singleton.getInstance().setAppInfo("selectedCameraName", rest);
					break;
				case "microphone":
					AppWide_Singleton.getInstance().setAppInfo("selectedMicrophoneName", rest);
					break;
				case "cam":
					clickIfLabel(app.lobby.chatPanel.camControlBar.camOnOffBtn, "TURN YOUR CAM " + rest.toUpperCase());
					break;
				case "mic":
					clickIfLabel(app.lobby.chatPanel.camControlBar.audioOnOffBtn, "TURN YOUR AUDIO " + rest.toUpperCase());
					break;
				case "watch":
					selectUser(words[1]);
					app.lobby.userListPanel.userList_DG.dispatchEvent(new ListEvent(ListEvent.ITEM_DOUBLE_CLICK));
					break;
				case "listen":
					click(getCamSpot(words[1]).audioOnOffBtn);
					break;
				case "gag":
				case "ungag":
					selectTestUser(words[1]);
					say("/" + cmd + (afterUser.length ? " " + afterUser : ""));
					break;
				case "sethost":
				case "whois":
					selectTestUser(words[1]);
					openUserMenu(words[1], cmd, null);
					break;
				case "kick":
					selectTestUser(words[1]);
					openUserMenu(words[1], cmd, function(popUp:Object):void {
						popUp.kickReason_TI.text = afterUser;
						click(popUp.kickBtn);
					});
					break;
				case "ban":
					selectTestUser(words[1]);
					openUserMenu(words[1], cmd, function(popUp:Object):void {
						popUp.banReason_TI.text = afterUser;
						click(popUp.banBtn);
					});
					break;
				case "unban":
					say("/unban " + rest);
					break;
				default:
					log("UNKNOWN COMMAND", cmd);
					break;
			}
		}
		
		
		private static function login(userName:String, protocol:String, isWrongPassword:Boolean):void
		{
			// the login screens choices are named RTMP (which is rtmpe), RTMPT (rtmpte), RTMPS and RTMFP
			var choice:String = protocol.replace(/^rtmp(t?)e$/, "rtmp$1").toUpperCase();
			
			__nc.useUnencrypted = (protocol == "rtmp" || protocol == "rtmpt");
			
			app.loginPanel["selectedConnectionProtocol_" + choice + "_RB"].selected = true;
			app.loginPanel.userName_TI.text = userName;
			app.loginPanel.password_TI.text = isWrongPassword ? "not-the-password" : (__passwords[userName] ? __passwords[userName] : "");
			app.loginPanel.roomName_TI.text = __args.room ? __args.room : "lobby";
			app.loginPanel.savePassword_CB.selected = false;
			
			log("LOGIN", "userName=" + userName + "  wanted=" + protocol + "  password=" + (isWrongPassword ? "wrong" : (__passwords[userName] ? "yes" : "none")));
			
			// the app only sees the new choice of protocol a moment later
			setTimeout(click, 250, app.loginPanel.loginBtn);
		}
		
		
		private static function say(text:String):void
		{
			if (/^\/(shutdown|version|setmod|banip)\b/i.test(text))
			{
				log("REFUSED", text);
				return;
			}
			
			app.lobby.chatPanel.chatTextInput.chatTextInput_TI.text = text;
			click(app.lobby.chatPanel.chatTextInput.sendMsgBtn);
		}
		
		
		private static function click(button:Object):void
		{
			button.dispatchEvent(new MouseEvent(MouseEvent.CLICK));
		}
		
		
		private static function clickIfLabel(button:Object, label:String):void
		{
			if (button.label == label)
				click(button);
			else
				log("NOT CLICKED", "the button says: " + button.label);
		}
		
		
		private static function getUser(userName:String):Object
		{
			for each (var user:Object in app.lobby.userListPanel.userList_DP)
			{
				if (user.userName.toLowerCase() == userName.toLowerCase()) return user;
			}
			
			throw new Error("not in the user list: " + userName);
		}
		
		
		private static function selectUser(userName:String):void
		{
			app.lobby.userListPanel.userList_DG.selectedItem = getUser(userName);
		}
		
		
		private static function selectTestUser(userName:String):void
		{
			if (TEST_USERS.indexOf(userName) == -1)
				throw new Error("not a test account: " + userName);
			
			selectUser(userName);
		}
		
		
		// opens the menu of a user, clicks an item, then passes the window it opened to onOpened
		private static function openUserMenu(userName:String, item:String, onOpened:Function):void
		{
			selectUser(userName);
			
			var menu:Object = PopUpManager.createPopUp(app.lobby, UserListMenu_PopUpTitleWindow, false);
			
			setTimeout(function():void {
				for each (var row:Object in menu.userListMenu_DG.dataProvider)
				{
					if (row.cmd != item) continue;
					
					menu.userListMenu_DG.selectedItem = row;
					menu.userListMenu_DG.dispatchEvent(new ListEvent(ListEvent.ITEM_CLICK));
					
					if (onOpened != null)
						setTimeout(function():void { onOpened(app.lobby.openPopUps_AC.getItemAt(app.lobby.openPopUps_AC.length - 1)); }, 500);
					
					return;
				}
				
				log("NOT IN MENU", item);
			}, 500);
		}
		
		
		private static function getCamSpot(userName:String):Object
		{
			var id:String = app.lobby.whichCamSpot(getUser(userName).userID);
			
			if (id == "notDocked") throw new Error("not being watched: " + userName);
			
			return app.lobby[id];
		}
		
		
		private static function logUsers():void
		{
			var names:Array = [];
			
			for each (var user:Object in app.lobby.userListPanel.userList_DP)
				names.push(user.userName + " (userID " + user.userID + (user.isUsersVideoOn ? ", video" : "") + (user.isUsersAudioOn ? ", audio" : "") + (user.isHost ? ", host" : "") + (user.isGagged ? ", gagged" : "") + ")");
			
			log("USERS", names.length + ": " + names.join(", "));
		}
		
		
		private static function round(n:Number, places:int=0):String
		{
			return isNaN(n) ? "-" : n.toFixed(places);
		}


		// the app writes a spot's stats into its info button's tooltip once a second, as "name = value" lines,
		// and empties statsInfoObj again right after
		private static function spotStats(spot:Object):Object
		{
			if (!spot.camSpotInfoBtn.toolTip) return null;
			
			var s:Object = {};
			for each (var line:String in String(spot.camSpotInfoBtn.toolTip).split("\n"))
			{
				var pair:Array = line.split(" = ");
				if (pair.length == 2) s[pair[0]] = pair[1];
			}
			
			return s.videoByteCount == undefined ? null : s;
		}
		
		
		private static function logStats():void
		{
			var media:Object = app.lobby.mediaManager;

			if (media.localNetStream && (media.isMyVideoOn || media.isMyAudioOn))
			{
				var ns:Object = media.localNetStream;
				var info:Object = ns.info;

				// on the sending side, bufferLength is data not yet sent to the server
				log("SENDING", "Bps=" + round(info.currentBytesPerSecond) + "  videoBps=" + round(info.videoBytesPerSecond) + "  audioBps=" + round(info.audioBytesPerSecond) +
					"  videoBytes=" + info.videoByteCount + "  audioBytes=" + info.audioByteCount + "  unsentSec=" + round(ns.bufferLength, 2) +
					"  SRTT=" + round(info.SRTT, 3) + "  videoLoss=" + round(info.videoLossRate, 3) + "  audioLoss=" + round(info.audioLossRate, 3) +
					(media.camera ? "  cameraFPS=" + round(media.camera.currentFPS, 1) + "  size=" + media.camera.width + "x" + media.camera.height : "") +
					(media.mic ? "  micRate=" + media.mic.rate + "  activity=" + round(media.mic.activityLevel) : ""));
			}

			for (var i:int = 1; i <= 18; i++)
			{
				var spot:Object = app.lobby["camSpot" + i];
				if (spot.userInfoObj.userID == 0 || spot.userInfoObj.userID == media.userID) continue;

				var s:Object = spotStats(spot);
				if (!s)
				{
					log("RECEIVING", "from=" + spot.userInfoObj.userName + "  no stats yet");
					continue;
				}

				log("RECEIVING", "from=" + spot.userInfoObj.userName + "  fps=" + s.currentFPS + "  dropped=" + s.droppedFrames +
					"  Bps=" + s.currentBytesPerSecond + "  videoBps=" + s.videoBytesPerSecond + "  audioBps=" + s.audioBytesPerSecond +
					"  videoBytes=" + s.videoByteCount + "  audioBytes=" + s.audioByteCount +
					"  bufferLength=" + round(Number(s.bufferLength), 3) + "  liveDelay=" + round(Number(s.liveDelay), 3) + "  SRTT=" + round(Number(s.SRTT), 3) +
					"  videoLoss=" + round(Number(s.videoLossRate), 3) + "  audioLoss=" + round(Number(s.audioLossRate), 3) +
					"  size=" + spot.camSpot_V.videoWidth + "x" + spot.camSpot_V.videoHeight + "  playingVideo=" + spot.isPlayingVideo + "  playingAudio=" + spot.isPlayingAudio);
			}
		}


		// watches every video spot every 100 ms: turns its stats on, logs when the picture
		// appears, and logs video or sound that stops arriving for more than 1 second
		private static var __monitorTimer:Timer;
		private static var __spots:Object = {};

		private static function startMonitor():void
		{
			if (__monitorTimer) return;

			__monitorTimer = new Timer(100);
			__monitorTimer.addEventListener(TimerEvent.TIMER, checkSpots);
			__monitorTimer.start();
		}


		private static function checkSpots(event:TimerEvent):void
		{
			if (!app.lobby || !app.lobby.mediaManager) return;

			var now:Number = new Date().time;

			for (var i:int = 1; i <= 18; i++)
			{
				var spot:Object = app.lobby["camSpot" + i];
				var id:String = "camSpot" + i;
				var userID:Number = spot.userInfoObj.userID;
				var t:Object = __spots[id];

				if (userID == 0 || userID == app.lobby.mediaManager.userID)
				{
					if (t) log("SPOT EMPTY", "from=" + t.userName + "  " + id);
					delete __spots[id];
					continue;
				}

				if (!t || t.userID != userID)
				{
					t = __spots[id] = {userID:userID, userName:spot.userInfoObj.userName, start:now, picture:false, video:-1, audio:-1, videoAt:now, audioAt:now, videoGap:false, audioGap:false};
					log("SPOT FILLED", "from=" + t.userName + "  " + id);
				}
				
				// the app can switch a spot's stats off again while setting it up, so keep switching them on
				if (!spot.hasStatsTimerListener && now - (t.statsClickAt ? t.statsClickAt : 0) > 2000)
				{
					t.statsClickAt = now;
					click(spot.camSpotInfoBtn);
				}

				if (!t.picture && spot.camSpot_V.videoWidth > 0)
				{
					t.picture = true;
					log("PICTURE", "from=" + t.userName + "  after=" + (now - t.start) + "ms  size=" + spot.camSpot_V.videoWidth + "x" + spot.camSpot_V.videoHeight);
				}

				var s:Object = spotStats(spot);
				if (!s) continue;

				// the counts only change once a second, so a gap shows as more than 1.5 s without change
				checkGap(t, "video", Number(s.videoByteCount), spot.isPlayingVideo, now);
				checkGap(t, "audio", Number(s.audioByteCount), spot.isPlayingAudio, now);
			}
		}


		private static function checkGap(t:Object, kind:String, bytes:Number, isPlaying:Boolean, now:Number):void
		{
			if (bytes != t[kind])
			{
				if (t[kind + "Gap"]) log(kind == "video" ? "VIDEO GAP END" : "AUDIO GAP END", "from=" + t.userName + "  lasted about " + ((now - t[kind + "At"]) / 1000).toFixed(1) + "s");
				t[kind] = bytes;
				t[kind + "At"] = now;
				t[kind + "Gap"] = false;
				return;
			}

			if (!isPlaying || t[kind + "Gap"] || now - t[kind + "At"] < 1500) return;

			t[kind + "Gap"] = true;
			log(kind == "video" ? "VIDEO GAP" : "AUDIO GAP", "from=" + t.userName + "  nothing new for " + ((now - t[kind + "At"]) / 1000).toFixed(1) + "s");
		}


		private static var __statsTimer:Timer;

		private static function statsEvery(seconds:Number):void
		{
			if (__statsTimer) __statsTimer.stop();
			__statsTimer = null;

			if (!(seconds > 0)) return;

			__statsTimer = new Timer(seconds * 1000);
			__statsTimer.addEventListener(TimerEvent.TIMER, function(event:TimerEvent):void { logStats(); });
			__statsTimer.start();
		}
		
	}
}
