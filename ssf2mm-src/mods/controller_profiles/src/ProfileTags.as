package
{
	import ssf2mm.shared.EngineRefs;

	/**
	 * Nametag list operations: select, add, and persist the last-used profile per tag.
	 */
	public class ProfileTags
	{
		internal var mod:ControllerProfilesMod;

		public function ProfileTags(owner:ControllerProfilesMod)
		{
			mod = owner;
		}

		private static function log(msg:String):void
		{
			ControllerProfilesMod.log(msg);
		}

		internal function userTagNames():Array
		{
			var names:Array;
			var out:Array;
			var i:int;
			names = mod.m_data["names"] as Array;
			out = [];
			if (!names)
			{
				return (out);
			};
			i = 0;
			while (i < names.length)
			{
				if (String(names[i]) != ControllerProfilesMod.DEFAULT_TAG)
				{
					out.push(String(names[i]));
				};
				i++;
			};
			return (out);
		}

		/** Stock CSS label for an empty/default slot — not a real profile name. */
		private static function slotLabel(pid:int):String
		{
			if (pid < 1)
			{
				pid = 1;
			};
			return ("P" + pid);
		}

		internal function showNicknamesEnabled():Boolean
		{
			if (!mod || !mod.m_data) return true;
			if (!("showNicknames" in mod.m_data)) return true;
			var v:* = mod.m_data["showNicknames"];
			return (v !== false && v !== "false" && v !== 0);
		}

		internal function toggleShowNicknames():void
		{
			if (!mod || !mod.m_data) return;
			var next:Boolean = !showNicknamesEnabled();
			mod.m_data["showNicknames"] = next;
			mod.saveData();
			// Immediately sync active PlayerSettings & CSS nameTxt so the toggle takes effect right away
			try
			{
				var MC:Class = EngineRefs.ssf2("controllers.MenuController") as Class;
				var cssMenu:* = mod.m_cssMenu || (MC ? MC["CurrentCharacterSelectMenu"] : null);
				var game:* = cssMenu ? cssMenu["GameObj"] : null;
				var settings:* = game ? game["PlayerSettings"] : null;
				var pid:int = 1;
				while (pid <= 4)
				{
					var name:String = String(mod.m_data["last"][String(pid)] || ControllerProfilesMod.DEFAULT_TAG);
					var showName:Boolean = next && name.length > 0 && name != ControllerProfilesMod.DEFAULT_TAG;
					if (settings && (pid - 1) < int(settings["length"]) && settings[pid - 1])
					{
						var isHuman:Boolean = Boolean(settings[pid - 1]["human"]);
						settings[pid - 1]["name"] = (showName && isHuman) ? name : "";
					};
					var disp:* = ProfileCssHooks.findNameDisplay(cssMenu, pid);
					if (disp && disp["nameTxt"])
					{
						disp["nameTxt"].text = showName ? name : slotLabel(pid);
					};
					pid++;
				};
			}
			catch (err:*)
			{
			};
		}

		internal function selectName(pid:int, name:String, showOnCss:Boolean = true):void
		{
			var game:*;
			var settings:*;
			var display:*;
			var displayName:String;
			// Persist current bindings before switching away.
			if (mod.m_controls)
			{
				mod.m_bar.saveActiveProfile();
			};
			name = ProfileNameEdit.clampName(ProfileNameEdit.trimStr(name));
			if (name.length < 1)
			{
				name = ControllerProfilesMod.DEFAULT_TAG;
			};
			if (name == ControllerProfilesMod.DEFAULT_TAG)
			{
				mod.m_data["last"][String(pid)] = ControllerProfilesMod.DEFAULT_TAG;
				// Stored name stays empty; CSS only shows the stock P# label.
				displayName = slotLabel(pid);
			}
			else
			{
				if (!mod.m_data["profiles"][name])
				{
					mod.m_data["profiles"][name] = mod.m_blobs.seedProfileFromLast(pid);
				};
				// Release this named profile from any other port so two players never share controls/nametag.
				var otherPid:int = 1;
				while (otherPid <= 4)
				{
					if (otherPid != pid && String(mod.m_data["last"][String(otherPid)] || "") == name)
					{
						mod.m_data["last"][String(otherPid)] = ControllerProfilesMod.DEFAULT_TAG;
						try
						{
							var oGame:* = mod.m_cssMenu ? mod.m_cssMenu["GameObj"] : null;
							var oSettings:* = oGame ? oGame["PlayerSettings"] : null;
							if (oSettings && (otherPid - 1) >= 0 && (otherPid - 1) < int(oSettings["length"]))
							{
								oSettings[otherPid - 1]["name"] = "";
							};
							var oDisp:* = ProfileCssHooks.findNameDisplay(mod.m_cssMenu, otherPid);
							if (oDisp && oDisp["nameTxt"])
							{
								oDisp["nameTxt"].text = slotLabel(otherPid);
							};
						}
						catch (relErr:*)
						{
						};
						mod.m_bar.applyProfile(otherPid, ControllerProfilesMod.DEFAULT_TAG, false);
					};
					otherPid++;
				};
				mod.m_data["last"][String(pid)] = name;
				displayName = showOnCss ? name : slotLabel(pid);
			};
			try
			{
				game = mod.m_cssMenu ? mod.m_cssMenu["GameObj"] : null;
				settings = game ? game["PlayerSettings"] : null;
				if (settings && (pid - 1) >= 0 && (pid - 1) < int(settings["length"]))
				{
					// Default = no nametag (empty). When Auto-Tag is OFF on CSS entry, keep controls without stamping tag!
					settings[pid - 1]["name"] = (name == ControllerProfilesMod.DEFAULT_TAG || !showOnCss) ? "" : name;
				};
			}
			catch (err:*)
			{
				log("selectName failed: " + err);
			};
			display = ProfileCssHooks.findNameDisplay(mod.m_cssMenu, pid);
			try
			{
				if (display && display["nameTxt"])
				{
					display["nameTxt"].text = displayName;
				};
			}
			catch (nErr:*)
			{
				log("selectName failed: " + nErr);
			};
			mod.m_bar.applyProfile(pid, name, false);
			mod.saveData();
			if (mod.m_controls)
			{
				mod.m_bar.refreshProfileBar();
			};
		}

		internal function addName(name:String, forPid:int = 0):void
		{
			var names:Array;
			var i:int;
			var pid:int;
			name = ProfileNameEdit.clampName(ProfileNameEdit.trimStr(name));
			if (name.length < 1 || name == ControllerProfilesMod.DEFAULT_TAG)
			{
				return;
			};
			names = mod.m_data["names"] as Array;
			if (!names)
			{
				names = [];
				mod.m_data["names"] = names;
			};
			i = 0;
			while (i < names.length)
			{
				if (String(names[i]) == name)
				{
					return;
				};
				i++;
			};
			names.push(name);
			pid = forPid > 0 ? forPid : (mod.m_editPid > 0 ? mod.m_editPid : (mod.m_controls ? int(mod.m_controls["playNum"] || 1) : 1));
			// Flush last profile (keyboard + every active pad) so the clone is current.
			persistLastProfileLive(pid);
			mod.m_data["profiles"][name] = mod.m_blobs.seedProfileFromLast(pid);
			log("new profile \"" + name + "\" seeded from last profile for P" + pid);
		}

		/** Persist the current slot's live bindings into its last-used profile before cloning. */
		private function persistLastProfileLive(pid:int):void
		{
			var lastName:String;
			var profile:Object;
			var key:String;
			var blob:Object;
			var p:int;
			lastName = String(mod.m_data["last"][String(pid)] || ControllerProfilesMod.DEFAULT_TAG);
			if (lastName.length < 1)
			{
				lastName = ControllerProfilesMod.DEFAULT_TAG;
			};
			profile = mod.m_data["profiles"][lastName];
			if (lastName == ControllerProfilesMod.DEFAULT_TAG)
			{
				if (!profile)
				{
					profile = {"pads":{}, "players":{}};
					mod.m_data["profiles"][lastName] = profile;
				};
				if (!profile["players"])
				{
					profile["players"] = {};
				};
				if (!profile["players"][String(pid)])
				{
					profile["players"][String(pid)] = {"keyboard":ProfileBlobs.stockKeyboardBlob(pid), "pads":{}};
				};
				profile = profile["players"][String(pid)];
			}
			else if (!profile)
			{
				profile = {"keyboard":ProfileBlobs.stockKeyboardBlob(pid), "pads":{}};
				mod.m_data["profiles"][lastName] = profile;
			};
			if (!profile["pads"])
			{
				profile["pads"] = {};
			};
			// Named tags can store every live pad. Default stores only this player.
			p = 1;
			while (p <= 4)
			{
				if (lastName == ControllerProfilesMod.DEFAULT_TAG && p != pid)
				{
					p++;
					continue;
				};
				key = ProfileBlobs.deviceKey(p);
				blob = ProfileBlobs.snapshotLiveBlob(p);
				if (!blob)
				{
					p++;
					continue;
				};
				if (key == "keyboard")
				{
					if (p == pid)
					{
						profile["keyboard"] = blob;
					};
				}
				else
				{
					profile["pads"][key] = blob;
				};
				p++;
			};
			if (!profile["keyboard"])
			{
				profile["keyboard"] = ProfileBlobs.stockKeyboardBlob(pid);
			};
			mod.saveData();
		}

		internal function currentProfileName(pid:int):String
		{
			var name:String;
			name = String(mod.m_data["last"][String(pid)] || playerTag(pid) || ControllerProfilesMod.DEFAULT_TAG);
			if (name.length < 1)
			{
				name = ControllerProfilesMod.DEFAULT_TAG;
			};
			return (name);
		}

		internal static function playerTag(pid:int, humanOnly:Boolean = false):String
		{
			var MC:Class;
			var menu:*;
			var game:*;
			var settings:*;
			try
			{
				MC = EngineRefs.ssf2("controllers.MenuController") as Class;
				menu = MC ? MC["CurrentCharacterSelectMenu"] : null;
				game = menu ? menu["GameObj"] : null;
				settings = game ? game["PlayerSettings"] : null;
				if (settings && settings[pid - 1] && (!humanOnly || settings[pid - 1]["human"])
					&& settings[pid - 1]["name"])
				{
					return (String(settings[pid - 1]["name"]));
				};
			}
			catch (err:*)
			{
			};
			return ("");
		}
	}
}
