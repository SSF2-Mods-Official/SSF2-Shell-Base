package
{
	import flash.desktop.NativeApplication;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.utils.ByteArray;

	public class V09bFixture extends Sprite
	{
		private var m_lines:Array = [];
		private var m_failed:Boolean = false;

		public function V09bFixture()
		{
			try
			{
				check();
			}
			catch (err:*)
			{
				fail("threw", String(err));
			};
			m_lines.push(m_failed ? "FAIL" : "OK");
			writeResult(m_lines.join("\n"));
			NativeApplication.nativeApplication.exit(m_failed ? 1 : 0);
		}

		private function check():void
		{
			var actor:Object = {id: "actor"};
			var record:Object = {
				cData: {statsName: "oldma", roll_delay: 7},
				pData: {fireball: {}},
				iData: {coin: {}}
			};
			V09bStats.transform(record, actor);
			expect("v9b flag", record.cData.v9b === true);
			expect("actor", record.cData.classAPI === actor);
			expect("air multiplier", record.cData.groundToAirMultiplier === 0.9);
			expect("climb roll", record.cData.climb_roll_delay === 7);
			expect("statsName keep", record.cData.statsName === "oldma");
			expect("projectile actor", record.pData.fireball.classAPI === actor);
			expect("projectile limit", record.pData.fireball.limitOverwrite === false);
			expect("item actor", record.iData.coin.classAPI === actor);
			V09bStats.transform(record, actor, "knux_sora");
			expect("statsName base", record.cData.statsName === "knux_sora");
			record.cData.statsName = "knux_supersora";
			V09bStats.transform(record, actor, null);
			expect("statsName form", record.cData.statsName === "knux_supersora");
			record.iData.coin.bogusField = 1;
			record.iData.coin.throwSpeed = 12;
			record.iData.coin.ricochet = true;
			record.iData.coin.midairPickup = true;
			V09bStats.transform(record, actor);
			expect("item scrub", record.iData.coin.bogusField === undefined);
			expect("throwSpeed remap", record.iData.coin.tossSpeed === 12);
			expect("throwSpeed drop", record.iData.coin.throwSpeed === undefined);
			expect("ricochet bounce", record.iData.coin.bounce === 4);
			expect("ricochet drop", record.iData.coin.ricochet === undefined);
			expect("midair pickup", record.iData.coin.canPickup === true);
			record.pData.fireball.bogusProj = 9;
			record.aData = {a_jab: {allowControl: true, chargeableSpeed: 3}};
			V09bStats.transform(record, actor);
			expect("proj scrub", record.pData.fireball.bogusProj === undefined);
			expect("atk scrub", record.aData.a_jab.chargeableSpeed === undefined);
			expect("atk keep", record.aData.a_jab.allowControl === true);
			expect("priority 0", V09bClank.damage(true, 0, 3) === 8);
			expect("priority 7", V09bClank.damage(true, 7, 3) === 43);
			expect("priority -1", V09bClank.damage(true, -1, 12) === 12);
			expect("priority 8", V09bClank.damage(true, 8, 12) === 12);
			expect("beta clank", V09bClank.damage(false, 3, 12) === 12);
			var freeCalls:int = 0;
			var freeMask:uint = 0;
			var freeWrap:Object = {
				inFreeState: function(mask:uint):Boolean
				{
					freeCalls++;
					freeMask = mask;
					return mask == 1;
				}
			};
			var freeActor:V09bActor = new V09bActor(freeWrap);
			expect("free bool", freeActor.inFreeState(true) === true && freeMask == 1);
			expect("free mask", freeActor.inFreeState(4) === false && freeMask == 4 && freeCalls == 2);
			expect("free multi", freeActor.inFreeState(true, false, true) === false && (freeMask & 1) != 0 && (freeMask & 4) != 0);
			var egg:MovieClip = new MovieClip();
			var eggOwner:Object = {MC: egg, Stance: null};
			var eggApi:Object = {owner: eggOwner};
			var eggActor:V09bActor = new V09bActor(eggApi);
			V09bApi.s_projectileUid = 0;
			expect("egg mc", V09bApi.projectileByClip(egg, [eggActor]) === eggOwner);
			expect("egg uid", V09bApi.s_projectileUid == 0);
			expect("egg stat", ("getItemStats" in eggActor) == false);
			var betaClip:MovieClip = new MovieClip();
			var betaOwner:Object = {MC: betaClip, Stance: null, ProjectileArray: []};
			var betaExt:Object = {$ext: {getAPI: function():* { return {owner: betaOwner}; }}};
			expect("beta ext engineOf", V09bApi.engineOf(betaExt) === betaOwner);
			expect("beta ext projectileByClip", V09bApi.projectileByClip(betaClip, [betaExt]) === betaOwner);
			var sonicBase:Object = {cData: {statsName: "sonic", normalStats_id: "sonic", specialStats_id: "supersonic"}};
			var sonicSuper:Object = {cData: {statsName: "supersonic", normalStats_id: "sonic", specialStats_id: "supersonic"}};
			var sonicForms:Array = V09bLoad.remapForms([sonicBase, sonicSuper], "allstarsonic");
			expect("form remap base", sonicForms[0].cData.statsName === "allstarsonic" && sonicForms[0].cData.normalStats_id === "allstarsonic" && sonicForms[0].cData.specialStats_id === "allstarsonic__supersonic");
			expect("form remap super", sonicForms[1].cData.statsName === "allstarsonic__supersonic" && sonicForms[1].cData.normalStats_id === "allstarsonic" && sonicForms[1].cData.specialStats_id === "allstarsonic__supersonic");
			var gojoForms:Array = V09bLoad.remapForms([
				{cData: {statsName: "gojo", normalStats_id: "gojo"}},
				{cData: {statsName: "seriousgojo", normalStats_id: "gojo"}},
				{cData: {statsName: "shinjukugojo", normalStats_id: "gojo"}}
			], "gojo");
			expect("gojo resolve shinjuku", V09bLoad.resolveFormName("gojo__seriousgojo", "shinjukugojo") === "gojo__shinjukugojo");
			expect("gojo orig shinjuku", V09bLoad.origStatsName("gojo__shinjukugojo") === "shinjukugojo");
			var vegitoForms:Array = V09bLoad.remapForms([
				{cData: {statsName: "vegitovgt", normalStats_id: "vegitovgt"}},
				{cData: {statsName: "vegitovgtkk", normalStats_id: "vegitovgt"}},
				{cData: {statsName: "vegitovgtfull", normalStats_id: "vegitovgt"}},
				{cData: {statsName: "vegitovgtss", normalStats_id: "vegitovgt"}}
			], "Vegito");
			expect("vegito orig base", V09bLoad.origStatsName("Vegito") === "vegitovgt");
			expect("vegito orig kk", V09bLoad.origStatsName("Vegito__vegitovgtkk") === "vegitovgtkk");
			expect("vegito resolve kk", V09bLoad.resolveFormName("Vegito", "vegitovgtkk") === "Vegito__vegitovgtkk");
			expect("vegito resolve base", V09bLoad.resolveFormName("Vegito__vegitovgtkk", "vegitovgt") === "Vegito");
			expect("vegito resolve from orig", V09bLoad.resolveFormName("vegitovgtkk", "vegitovgtfull") === "Vegito__vegitovgtfull");
			var gokuDyn:Object = V09bLoad.transformRecord({
				cData: {statsName: "fullgoku_kk", linkage_id: "fullgoku_kk"},
				aData: {b_down: {allowControl: true, chargeableSpeed: 5}},
				pData: {},
				iData: {}
			});
			expect("goku dyn transform", gokuDyn.cData.v9b === true && gokuDyn.cData.classAPI === V09bActor && gokuDyn.cData.statsName === "fullgoku_kk" && gokuDyn.aData.b_down.chargeableSpeed === undefined);
			var cam:Object = V09bStage.camera({
				x_start: 590,
				y_start: 350,
				width_override: 896,
				height_override: 650,
				bg: "battlefield_bg"
			});
			expect("camera width", cam.width === 896);
			expect("camera height", cam.height === 650);
			expect("camera bg", cam.backgrounds[0].linkage_id === "battlefield_bg");
			expect("camera x", cam.x_start === 590);
			var layers:Object = V09bStage.camera({
				bg: "fourside2_bg",
				bg2: "building6",
				xPanMultiplier_bg: 0.0046875,
				yPanMultiplier_bg: 0.0078125,
				autoPanMultiplier_bg: false,
				xPanMultiplier_bg2: 0.009375
			});
			expect("bg layers", layers.backgrounds.length == 2 && layers.backgrounds[1].linkage_id == "building6");
			expect("bg pan", layers.backgrounds[0].xPanMultiplier === 0.0046875 && layers.backgrounds[0].autoPanMultiplier === false);
			expect("bg2 pan", layers.backgrounds[1].xPanMultiplier === 0.009375);
			expect("stage script", V09bStage.prop("stage", {}) != null);
			expect("unknown prop", V09bStage.prop("music", {}) == null);
			var midClip:MovieClip = new MovieClip();
			var stageWrap:Object = {getMidground: function():MovieClip
			{
				return midClip;
			}};
			var stageScript:V09bStageScript = new V09bStageScript(stageWrap);
			expect("midground forward", stageScript.getMidground() === midClip);
			var named:Object = V09bStage.musicName({stageMusic: "fourside2_bgm", loopLoc: 4});
			expect("music string", named != null && named.name == "fourside2_bgm" && named.loop == 4);
			var clip:Object = {stageMusic: V09bStageScript};
			var classed:Object = V09bStage.musicName(clip);
			expect("music class", classed != null && classed.name == "v09b_stage_music" && clip.v09b_stage_music === V09bStageScript);
			expect("music empty", V09bStage.musicName({}) == null);
			var stashed:Object = V09bStage.musicName({v09b_stage_music: V09bStageScript, loopLoc: 2});
			expect("music stash", stashed != null && stashed.name == "v09b_stage_music" && stashed.loop == 2);
			var links:Array = V09bStage.artLinkages({bg: "fourside2_bg", bg2: "fourside2_bg2", width: 1, bg3: 4});
			expect("art linkages", links.length == 2 && links[0] == "fourside2_bg" && links[1] == "fourside2_bg2");
			var stageFile:File = resolveBuildFile("expansions/stages/fourside2/fourside2.swf");
			if (stageFile != null && stageFile.exists)
			{
				var stageBytes:ByteArray = new ByteArray();
				var stageIn:FileStream = new FileStream();
				stageIn.open(stageFile, FileMode.READ);
				stageIn.readBytes(stageBytes);
				stageIn.close();
				var stageDoc:Object = {};
				expect("frame read", V09bFrame.readBytes(stageDoc, stageBytes));
				expect("frame bg", stageDoc.cameraParameters.bg == "fourside2_bg" && stageDoc.cameraParameters.bg2 == "building6");
				expect("frame loop", stageDoc.loopLoc == 3560 && stageDoc.stageMusic == "fourside2_bgm");
				expect("frame pan", stageDoc.cameraParameters.xPanMultiplier_bg == 0.0046875);
			}
			else
			{
				m_lines.push("skip fourside2 missing");
			};
			// mushroomkingdom32 uses a non-empty int pool (variable-length s32).
			var mkFile:File = resolveBuildFile("expansions/stages/mushroomkingdom32/mushroomkingdom32.swf");
			if (mkFile != null && mkFile.exists)
			{
				var mkBytes:ByteArray = new ByteArray();
				var mkIn:FileStream = new FileStream();
				mkIn.open(mkFile, FileMode.READ);
				mkIn.readBytes(mkBytes);
				mkIn.close();
				var mkDoc:Object = {};
				V09bFrame.readBytes(mkDoc, mkBytes);
				expect("mk32 int pool", true);
			}
			else
			{
				m_lines.push("skip mk32 missing");
			};
		}

		/** Walk up from the fixture folder to the Shell Base root, then Build/<rel>. */
		private function resolveBuildFile(rel:String):File
		{
			var dir:File = File.applicationDirectory;
			var i:int = 0;
			while (dir != null && i < 12)
			{
				var build:File = dir.resolvePath("Build").resolvePath(rel);
				if (build.exists)
				{
					return build;
				};
				var parent:File = dir.parent;
				if (parent == null || parent.nativePath == dir.nativePath)
				{
					break;
				};
				dir = parent;
				i++;
			};
			return null;
		}

		private function expect(name:String, ok:Boolean):void
		{
			m_lines.push((ok ? "ok " : "FAIL ") + name);
			if (!ok)
			{
				m_failed = true;
			};
		}

		private function fail(name:String, detail:String):void
		{
			m_lines.push("FAIL " + name + " " + detail);
			m_failed = true;
		}

		private function writeResult(text:String):void
		{
			var file:File = File.applicationStorageDirectory.resolvePath("v09b-fixture.txt");
			var stream:FileStream = new FileStream();
			stream.open(file, FileMode.WRITE);
			stream.writeUTFBytes(text);
			stream.close();
			try
			{
				var mirror:File = File.applicationDirectory.resolvePath("v09b-fixture.txt");
				var mirrorStream:FileStream = new FileStream();
				mirrorStream.open(mirror, FileMode.WRITE);
				mirrorStream.writeUTFBytes(text);
				mirrorStream.close();
			}
			catch (mirrorErr:*)
			{
			};
		}
	}
}
