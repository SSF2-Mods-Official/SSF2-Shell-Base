package
{
	import flash.utils.ByteArray;

	/**
	 * Built-in Stage Builder Presets (4 Classic Starters + 10 Showcase 3D Stages including
	 * Small Town, Big City, Metropolis, and 3D Target Test) + Share Code Codec (SSF2STAGE1:...).
	 */
	public class StageBuilderPresets
	{
		public static const SHARE_PREFIX:String = "SSF2STAGE1:";
		private static const B64:String = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

		public static function getPresetList() : Array
		{
			return [
				{ id: "starter_bf", name: "Starter: Battlefield", tag: "Starter", build: buildStarterBattlefield },
				{ id: "starter_fd", name: "Starter: Final Dest.", tag: "Starter", build: buildStarterFD },
				{ id: "starter_sv", name: "Starter: Smashville", tag: "Starter", build: buildStarterSmashville },
				{ id: "starter_tos", name: "Starter: Tower Salv.", tag: "Starter", build: buildStarterTower },
				{ id: "Prism_Sanctuary_3D", name: "Prism Sanctuary 3D", tag: "3D Glass", build: buildPrismSanctuary },
				{ id: "Orbit_Foundry_3D", name: "Orbit Foundry 3D", tag: "3D Orbit", build: buildOrbitFoundry },
				{ id: "Glacier_Spire_3D", name: "Glacier Spire 3D", tag: "3D Ice", build: buildGlacierSpire },
				{ id: "Skyline_Drift_3D", name: "Skyline Drift 3D", tag: "3D Shuttle", build: buildSkylineDrift },
				{ id: "Clockwork_Observatory_3D", name: "Clockwork Observatory 3D", tag: "3D Gears", build: buildClockworkObservatory },
				{ id: "Emerald_Canopy_3D", name: "Emerald Canopy 3D", tag: "3D Layers", build: buildEmeraldCanopy },
				{ id: "Small_Town_Square_3D", name: "Small Town Square 3D", tag: "Small Town", build: buildSmallTownSquare },
				{ id: "Big_City_Rooftops_3D", name: "Big City Rooftops 3D", tag: "Big City", build: buildBigCityRooftops },
				{ id: "Metropolis_Arena_3D", name: "Metropolis Mega-Arena 3D", tag: "Metropolis", build: buildMetropolisArena },
				{ id: "Neon_Target_Gauntlet_3D", name: "Neon Target Gauntlet 3D", tag: "Target Test", build: buildNeonTargetGauntlet }
			];
		}

		public static function sizeBounds(sz:int) : Object
		{
			switch (sz)
			{
				case 0: return {
					name: "Small",
					camBounds: { x: -340, y: -230, w: 680, h: 410 },
					deathBounds: { x: -500, y: -400, w: 1000, h: 740 },
					smashBallBounds: { x: -200, y: -130, w: 400, h: 170 },
					itemBounds: { x: -160, y: -120, w: 320, h: 18 }
				};
				case 2: return {
					name: "Large",
					camBounds: { x: -600, y: -360, w: 1200, h: 660 },
					deathBounds: { x: -860, y: -640, w: 1720, h: 1160 },
					smashBallBounds: { x: -380, y: -210, w: 760, h: 260 },
					itemBounds: { x: -320, y: -180, w: 640, h: 18 }
				};
				case 3: return {
					name: "Small Town",
					camBounds: { x: -580, y: -340, w: 1160, h: 660 },
					deathBounds: { x: -820, y: -580, w: 1640, h: 1100 },
					smashBallBounds: { x: -420, y: -210, w: 840, h: 260 },
					itemBounds: { x: -380, y: -180, w: 760, h: 18 }
				};
				case 4: return {
					name: "Big City",
					camBounds: { x: -720, y: -420, w: 1440, h: 800 },
					deathBounds: { x: -1010, y: -700, w: 2020, h: 1300 },
					smashBallBounds: { x: -540, y: -260, w: 1080, h: 320 },
					itemBounds: { x: -480, y: -220, w: 960, h: 18 }
				};
				case 5: return {
					name: "Metropolis",
					camBounds: { x: -880, y: -500, w: 1760, h: 960 },
					deathBounds: { x: -1210, y: -820, w: 2420, h: 1520 },
					smashBallBounds: { x: -680, y: -320, w: 1360, h: 380 },
					itemBounds: { x: -620, y: -280, w: 1240, h: 18 }
				};
				default: return {
					name: "Normal",
					camBounds: { x: -450, y: -290, w: 900, h: 510 },
					deathBounds: { x: -660, y: -520, w: 1320, h: 920 },
					smashBallBounds: { x: -260, y: -150, w: 520, h: 190 },
					itemBounds: { x: -210, y: -140, w: 420, h: 18 }
				};
			}
		}

		// =========================================================================
		// Share Code Encoder / Decoder (zlib + Base64 -> SSF2STAGE1:...)
		// =========================================================================
		public static function encodeStageCode(doc:Object) : String
		{
			try
			{
				var slim:Object = JSON.parse(JSON.stringify(doc));
				delete slim.bgImg; delete slim.bgVideoFile; delete slim.mgImg; delete slim.terrainImg; delete slim.fgImg;
				var shs:Array = slim.shapes as Array;
				if (shs)
				{
					for (var i:int = 0; i < shs.length; i++)
					{
						if (shs[i] && shs[i].texFile == "") delete shs[i].texFile;
					}
				}
				var ba:ByteArray = new ByteArray();
				ba.writeUTFBytes(JSON.stringify(slim));
				ba.compress();
				return SHARE_PREFIX + bytesToBase64(ba);
			}
			catch (e:*) {}
			return "";
		}

		public static function decodeStageCode(raw:String) : Object
		{
			try
			{
				var s:String = String(raw || "").replace(/[\r\n\t ]+/g, "");
				if (s.indexOf(SHARE_PREFIX) == 0) s = s.substr(SHARE_PREFIX.length);
				if (s.length < 8) return null;
				var ba:ByteArray = base64ToBytes(s);
				if (!ba || ba.length < 4) return null;
				ba.uncompress();
				ba.position = 0;
				var txt:String = ba.readUTFBytes(ba.length);
				var obj:Object = JSON.parse(txt);
				if (obj && (obj.shapes is Array)) return obj;
			}
			catch (e:*) {}
			return null;
		}

		private static function bytesToBase64(ba:ByteArray) : String
		{
			var out:Array = [];
			var len:int = ba.length;
			for (var i:int = 0; i < len; i += 3)
			{
				var b0:int = ba[i];
				var b1:int = (i + 1 < len) ? ba[i + 1] : 0;
				var b2:int = (i + 2 < len) ? ba[i + 2] : 0;
				var n:int = (b0 << 16) | (b1 << 8) | b2;
				out.push(B64.charAt((n >> 18) & 63));
				out.push(B64.charAt((n >> 12) & 63));
				out.push((i + 1 < len) ? B64.charAt((n >> 6) & 63) : "=");
				out.push((i + 2 < len) ? B64.charAt(n & 63) : "=");
			}
			return out.join("");
		}

		private static function base64ToBytes(s:String) : ByteArray
		{
			var ba:ByteArray = new ByteArray();
			var lut:Object = {};
			for (var k:int = 0; k < 64; k++) lut[B64.charAt(k)] = k;
			for (var i:int = 0; i + 3 < s.length; i += 4)
			{
				var c0:int = lut[s.charAt(i)] || 0;
				var c1:int = lut[s.charAt(i + 1)] || 0;
				var c2s:String = s.charAt(i + 2);
				var c3s:String = s.charAt(i + 3);
				var c2:int = (c2s == "=") ? 0 : (lut[c2s] || 0);
				var c3:int = (c3s == "=") ? 0 : (lut[c3s] || 0);
				var n:int = (c0 << 18) | (c1 << 12) | (c2 << 6) | c3;
				ba.writeByte((n >> 16) & 0xFF);
				if (c2s != "=") ba.writeByte((n >> 8) & 0xFF);
				if (c3s != "=") ba.writeByte(n & 0xFF);
			}
			ba.position = 0;
			return ba;
		}

		// =========================================================================
		// Shape & Doc Builders
		// =========================================================================
		private static function rect(x0:Number, y0:Number, x1:Number, y1:Number, layer:String, kind:String, mat:String, col:uint, outline:Boolean = true, moveMode:String = "off", amp:Number = 80, spd:Number = 0.9) : Object
		{
			return {
				layer: layer, kind: kind, mat: mat, color: col, outline: outline, texFile: "",
				moveMode: moveMode, moveAmp: amp, moveSpeed: spd,
				pts: [{ x: x0, y: y0 }, { x: x1, y: y0 }, { x: x1, y: y1 }, { x: x0, y: y1 }]
			};
		}

		private static function poly(pts:Array, layer:String, kind:String, mat:String, col:uint, outline:Boolean = true, moveMode:String = "off", amp:Number = 80, spd:Number = 0.9) : Object
		{
			return {
				layer: layer, kind: kind, mat: mat, color: col, outline: outline, texFile: "",
				moveMode: moveMode, moveAmp: amp, moveSpeed: spd, pts: pts
			};
		}

		private static function circle(cx:Number, cy:Number, rx:Number, ry:Number, segs:int, layer:String, kind:String, mat:String, col:uint, outline:Boolean = true, moveMode:String = "off", amp:Number = 80, spd:Number = 0.9) : Object
		{
			var pts:Array = [];
			for (var i:int = 0; i < segs; i++)
			{
				var a:Number = (i / Number(segs)) * Math.PI * 2;
				pts.push({ x: Math.round(cx + Math.cos(a) * rx), y: Math.round(cy + Math.sin(a) * ry) });
			}
			return poly(pts, layer, kind, mat, col, outline, moveMode, amp, spd);
		}

		private static function baseDoc(id:String, name:String, sz:int, bgm:String, stockBg:String, bgCol:uint, fx:int, hue:int, shapes:Array, ledges:Array, spawns:Array, beacons:Array, targetTest:Boolean = false, targets:Array = null) : Object
		{
			var b:Object = sizeBounds(sz);
			return {
				id: id, name: name, mode: "3d", size: sz,
				bgColor: bgCol, stockBg: stockBg, bgImg: "", bgVideoFile: "", mgImg: "", terrainImg: "", fgImg: "",
				bgm: bgm, hueMode: hue, fxMode: fx,
				targetTest: targetTest, targets: targets || [],
				camBounds: b.camBounds, deathBounds: b.deathBounds,
				smashBallBounds: b.smashBallBounds, itemBounds: b.itemBounds,
				shapes: shapes, ledges: ledges, spawns: spawns, beacons: beacons
			};
		}

		// --- 4 Classic Starters ---
		private static function buildStarterBattlefield() : Object
		{
			return baseDoc("Custom_Battlefield", "My Battlefield 3D", 1, "bgm_battlefield", "battlefield", 0x55A8DC, 0, 0, [
				rect(-232, 62, 232, 146, "play", "solid", "squiggle", 0x0D1CE0),
				rect(-186, -14, -68, 2, "play", "plat", "squiggle", 0x0D1CE0),
				rect(68, -14, 186, 2, "play", "plat", "squiggle", 0x0D1CE0),
				rect(-58, -104, 58, -88, "play", "plat", "squiggle", 0x0D1CE0)
			], [{ x: -232, y: 62, right: false }, { x: 232, y: 62, right: true }],
			[{ x: -120, y: 58 }, { x: 120, y: 58 }, { x: -48, y: 58 }, { x: 48, y: 58 }],
			[{ x: -180, y: 40 }, { x: 0, y: 40 }, { x: 180, y: 40 }, { x: -127, y: -34 }, { x: 127, y: -34 }, { x: 0, y: -124 }]);
		}

		private static function buildStarterFD() : Object
		{
			return baseDoc("Custom_FD", "My Final Dest 3D", 1, "bgm_finaldestination", "finaldestination", 0x0F172A, 2, 0, [
				poly([{ x: -244, y: 60 }, { x: 244, y: 60 }, { x: 196, y: 128 }, { x: 0, y: 146 }, { x: -196, y: 128 }], "play", "solid", "glass", 0x7C3AED)
			], [{ x: -244, y: 60, right: false }, { x: 244, y: 60, right: true }],
			[{ x: -130, y: 56 }, { x: 130, y: 56 }, { x: -50, y: 56 }, { x: 50, y: 56 }],
			[{ x: -210, y: 38 }, { x: -100, y: 38 }, { x: 0, y: 38 }, { x: 100, y: 38 }, { x: 210, y: 38 }]);
		}

		private static function buildStarterSmashville() : Object
		{
			return baseDoc("Custom_Smashville", "My Smashville 3D", 1, "bgm_kkcruisin", "smashville", 0x55A8DC, 0, 0, [
				rect(-220, 62, 220, 142, "play", "solid", "grass", 0x16A34A),
				rect(-62, -24, 62, -8, "play", "plat", "wood", 0xEAB308, true, "horiz", 130, 0.8)
			], [{ x: -220, y: 62, right: false }, { x: 220, y: 62, right: true }],
			[{ x: -110, y: 58 }, { x: 110, y: 58 }, { x: -45, y: 58 }, { x: 45, y: 58 }],
			[{ x: -180, y: 40 }, { x: 0, y: 40 }, { x: 180, y: 40 }, { x: 0, y: -44 }]);
		}

		private static function buildStarterTower() : Object
		{
			return baseDoc("Custom_Tower", "My Tower 3D", 1, "bgm_tosmedley", "towerofsalvation", 0x334155, 2, 0, [
				rect(-232, 62, 232, 140, "play", "solid", "stone", 0xF1F5F9),
				rect(-200, -20, -76, -4, "play", "plat", "glass", 0x06B6D4),
				rect(76, -20, 200, -4, "play", "plat", "glass", 0x06B6D4)
			], [{ x: -232, y: 62, right: false }, { x: 232, y: 62, right: true }],
			[{ x: -120, y: 58 }, { x: 120, y: 58 }, { x: -48, y: 58 }, { x: 48, y: 58 }],
			[{ x: -180, y: 40 }, { x: 0, y: 40 }, { x: 180, y: 40 }, { x: -138, y: -42 }, { x: 138, y: -42 }]);
		}

		// --- 10 Showcase 3D Stages (Vanilla Music + Vanilla Stage Backgrounds!) ---
		private static function buildPrismSanctuary() : Object
		{
			return baseDoc("Prism_Sanctuary_3D", "Prism Sanctuary 3D", 1, "bgm_palaceinthesky", "palutenasshrine", 0xC4B5FD, 2, 1, [
				// Background cathedral crystal pillars
				poly([{ x: -210, y: 80 }, { x: -176, y: -165 }, { x: -142, y: 80 }], "bg", "solid", "glass", 0x7C3AED),
				poly([{ x: -42, y: 80 }, { x: 0, y: -210 }, { x: 42, y: 80 }], "bg", "solid", "glass", 0x06B6D4),
				poly([{ x: 142, y: 80 }, { x: 176, y: -165 }, { x: 210, y: 80 }], "bg", "solid", "glass", 0x7C3AED),
				// Main sculpted diamond-base glass deck
				poly([{ x: -244, y: 60 }, { x: 244, y: 60 }, { x: 204, y: 118 }, { x: 0, y: 158 }, { x: -204, y: 118 }], "play", "solid", "glass", 0x06B6D4),
				// Floating crystal wing platforms (vertical pulse) + top prism bridge
				rect(-210, -24, -92, -8, "play", "plat", "glass", 0x7C3AED, true, "vert", 36, 0.9),
				rect(92, -24, 210, -8, "play", "plat", "glass", 0x7C3AED, true, "vert", 36, 1.1),
				rect(-72, -108, 72, -92, "play", "plat", "glass", 0xF1F5F9),
				// Distant background floating prism shards (kept in BG so players never mistake them for ledges)
				poly([{ x: -270, y: 120 }, { x: -245, y: 92 }, { x: -225, y: 132 }], "bg", "solid", "glass", 0x06B6D4),
				poly([{ x: 225, y: 132 }, { x: 245, y: 92 }, { x: 270, y: 120 }], "bg", "solid", "glass", 0x06B6D4)
			], [{ x: -244, y: 60, right: false }, { x: 244, y: 60, right: true }],
			[{ x: -130, y: 56 }, { x: 130, y: 56 }, { x: -50, y: 56 }, { x: 50, y: 56 }],
			[{ x: -210, y: 38 }, { x: 0, y: 38 }, { x: 210, y: 38 }, { x: -150, y: -44 }, { x: 150, y: -44 }, { x: 0, y: -128 }]);
		}

		private static function buildOrbitFoundry() : Object
		{
			return baseDoc("Orbit_Foundry_3D", "Orbit Foundry 3D", 1, "bgm_metalcavern", "bowserscastle", 0x0F172A, 0, 0, [
				// Background molten furnace core & steel pillars
				circle(0, -30, 82, 82, 16, "bg", "solid", "lava", 0xD91E36),
				rect(-220, -170, -184, 150, "bg", "solid", "metal", 0x27272A),
				rect(184, -170, 220, 150, "bg", "solid", "metal", 0x27272A),
				// Heavy steel anvil main deck + glowing lava under-belly
				poly([{ x: -236, y: 62 }, { x: 236, y: 62 }, { x: 216, y: 124 }, { x: -216, y: 124 }], "play", "solid", "metal", 0x27272A),
				rect(-150, 118, 150, 148, "play", "solid", "lava", 0xD91E36),
				// Twin orbiting forge platforms!
				rect(-192, -32, -88, -16, "play", "plat", "metal", 0xEAB308, true, "circle", 56, 1.0),
				rect(88, -32, 192, -16, "play", "plat", "metal", 0xEAB308, true, "circle", 56, -1.0),
				rect(-60, -112, 60, -96, "play", "plat", "lava", 0xD91E36)
			], [{ x: -236, y: 62, right: false }, { x: 236, y: 62, right: true }],
			[{ x: -130, y: 58 }, { x: 130, y: 58 }, { x: -48, y: 58 }, { x: 48, y: 58 }],
			[{ x: -200, y: 40 }, { x: 0, y: 40 }, { x: 200, y: 40 }, { x: -140, y: -52 }, { x: 140, y: -52 }, { x: 0, y: -132 }]);
		}

		private static function buildGlacierSpire() : Object
		{
			return baseDoc("Glacier_Spire_3D", "Glacier Spire 3D", 1, "bgm_snowpointtemplemedley", "snowpointtemple", 0x55A8DC, 2, 0, [
				// Background jagged mountain peaks
				poly([{ x: -320, y: 140 }, { x: -190, y: -155 }, { x: -70, y: 140 }], "bg", "solid", "ice", 0x06B6D4),
				poly([{ x: -90, y: 140 }, { x: 30, y: -195 }, { x: 150, y: 140 }], "bg", "solid", "ice", 0xF1F5F9),
				poly([{ x: 90, y: 140 }, { x: 220, y: -145 }, { x: 330, y: 140 }], "bg", "solid", "ice", 0x06B6D4),
				// Main sculpted iceberg floor (glassy reflective top!)
				poly([{ x: -252, y: 62 }, { x: 252, y: 62 }, { x: 210, y: 110 }, { x: 80, y: 154 }, { x: -90, y: 148 }, { x: -220, y: 108 }], "play", "solid", "ice", 0x06B6D4),
				// Stepped glacier ledges + vertical elevator
				rect(-212, -10, -100, 6, "play", "plat", "ice", 0xF1F5F9),
				rect(100, -10, 212, 6, "play", "plat", "ice", 0xF1F5F9),
				rect(-56, -72, 56, -56, "play", "plat", "glass", 0x06B6D4, true, "vert", 48, 0.85)
			], [{ x: -252, y: 62, right: false }, { x: 252, y: 62, right: true }],
			[{ x: -140, y: 58 }, { x: 140, y: 58 }, { x: -54, y: 58 }, { x: 54, y: 58 }],
			[{ x: -215, y: 40 }, { x: 0, y: 40 }, { x: 215, y: 40 }, { x: -156, y: -32 }, { x: 156, y: -32 }, { x: 0, y: -92 }]);
		}

		private static function buildSkylineDrift() : Object
		{
			return baseDoc("Skyline_Drift_3D", "Skyline Drift 3D", 2, "bgm_mutecity", "centralhighway", 0x0F172A, 2, 0, [
				// Background neon highway pylons
				rect(-360, -120, -320, 180, "bg", "solid", "metal", 0x27272A),
				rect(-120, -150, -84, 180, "bg", "solid", "metal", 0x27272A),
				rect(84, -150, 120, 180, "bg", "solid", "metal", 0x27272A),
				rect(320, -120, 360, 180, "bg", "solid", "metal", 0x27272A),
				// Main wide highway deck + raised side ramps
				rect(-310, 64, 310, 126, "play", "solid", "metal", 0x27272A),
				rect(-302, 56, 302, 64, "play", "solid", "glass", 0x06B6D4),
				// Twin opposing high-speed shuttle platforms!
				rect(-160, -18, -36, -2, "play", "plat", "squiggle", 0x06B6D4, true, "horiz", 135, 1.3),
				rect(36, -98, 160, -82, "play", "plat", "squiggle", 0xD91E36, true, "horiz", 145, -1.1)
			], [{ x: -310, y: 56, right: false }, { x: 310, y: 56, right: true }],
			[{ x: -180, y: 52 }, { x: 180, y: 52 }, { x: -64, y: 52 }, { x: 64, y: 52 }],
			[{ x: -270, y: 34 }, { x: -110, y: 34 }, { x: 0, y: 34 }, { x: 110, y: 34 }, { x: 270, y: 34 }]);
		}

		private static function buildClockworkObservatory() : Object
		{
			return baseDoc("Clockwork_Observatory_3D", "Clockwork Observatory 3D", 2, "bgm_gustygarden", "galaxytours", 0x050509, 2, 0, [
				// Background giant golden astrolabe rings
				circle(0, -45, 165, 165, 16, "bg", "solid", "metal", 0xEAB308),
				circle(-220, -90, 64, 64, 16, "bg", "solid", "glass", 0x7C3AED),
				circle(220, -90, 64, 64, 16, "bg", "solid", "glass", 0x06B6D4),
				// Main curved celestial dais
				poly([{ x: -248, y: 66 }, { x: 248, y: 66 }, { x: 210, y: 120 }, { x: 110, y: 146 }, { x: -110, y: 146 }, { x: -210, y: 120 }], "play", "solid", "stone", 0xF1F5F9),
				// Three orbiting planetary platforms!
				rect(-224, -18, -124, -2, "play", "plat", "squiggle", 0xEAB308, true, "circle", 52, 0.85),
				rect(124, -18, 224, -2, "play", "plat", "squiggle", 0x06B6D4, true, "circle", 52, -0.85),
				rect(-64, -112, 64, -96, "play", "plat", "glass", 0x7C3AED, true, "horiz", 95, 0.7)
			], [{ x: -248, y: 66, right: false }, { x: 248, y: 66, right: true }],
			[{ x: -140, y: 62 }, { x: 140, y: 62 }, { x: -52, y: 62 }, { x: 52, y: 62 }],
			[{ x: -210, y: 44 }, { x: 0, y: 44 }, { x: 210, y: 44 }, { x: -170, y: -38 }, { x: 170, y: -38 }, { x: 0, y: -132 }]);
		}

		private static function buildEmeraldCanopy() : Object
		{
			return baseDoc("Emerald_Canopy_3D", "Emerald Canopy 3D", 1, "bgm_thewoodsoflight", "fairyglade", 0x5EEAD4, 0, 0, [
				// Background giant ancient tree trunk + foliage crowns
				rect(-44, -210, 44, 175, "bg", "solid", "wood", 0xEAB308),
				circle(-130, -140, 92, 64, 16, "bg", "solid", "grass", 0x16A34A),
				circle(130, -140, 92, 64, 16, "bg", "solid", "grass", 0x16A34A),
				circle(0, -190, 108, 66, 16, "bg", "solid", "grass", 0x16A34A),
				// Main mossy treehouse root deck
				poly([{ x: -240, y: 62 }, { x: 240, y: 62 }, { x: 210, y: 120 }, { x: -210, y: 120 }], "play", "solid", "grass", 0x16A34A),
				rect(-180, 118, 180, 152, "play", "solid", "wood", 0xEAB308),
				// Cantilevered wooden branches + swaying rope bridge
				rect(-222, -20, -104, -4, "play", "plat", "wood", 0xEAB308),
				rect(104, -20, 222, -4, "play", "plat", "wood", 0xEAB308),
				rect(-62, -96, 62, -80, "play", "plat", "wood", 0xEAB308, true, "horiz", 72, 0.75),
				// Foreground mossy leaf corners
				circle(-270, 118, 42, 28, 12, "fg", "solid", "grass", 0x16A34A),
				circle(270, 118, 42, 28, 12, "fg", "solid", "grass", 0x16A34A)
			], [{ x: -240, y: 62, right: false }, { x: 240, y: 62, right: true }],
			[{ x: -130, y: 58 }, { x: 130, y: 58 }, { x: -48, y: 58 }, { x: 48, y: 58 }],
			[{ x: -200, y: 40 }, { x: 0, y: 40 }, { x: 200, y: 40 }, { x: -162, y: -42 }, { x: 162, y: -42 }, { x: 0, y: -116 }]);
		}

		// --- Extra-Large Presets: Small Town (size 3), Big City (size 4), Metropolis (size 5) ---
		private static function buildSmallTownSquare() : Object
		{
			return baseDoc("Small_Town_Square_3D", "Small Town Square 3D", 3, "bgm_kkcruisin", "smashville", 0x55A8DC, 0, 0, [
				// Background town clocktower & cozy houses
				rect(-420, -90, -250, 88, "bg", "solid", "wood", 0xEAB308),
				poly([{ x: -436, y: -90 }, { x: -335, y: -175 }, { x: -234, y: -90 }], "bg", "solid", "squiggle", 0xD91E36),
				rect(-55, -210, 55, 88, "bg", "solid", "stone", 0xF1F5F9),
				poly([{ x: -70, y: -210 }, { x: 0, y: -275 }, { x: 70, y: -210 }], "bg", "solid", "squiggle", 0x0D1CE0),
				rect(250, -85, 420, 88, "bg", "solid", "wood", 0xEAB308),
				poly([{ x: 234, y: -85 }, { x: 335, y: -165 }, { x: 436, y: -85 }], "bg", "solid", "squiggle", 0x16A34A),
				// Main town cobblestone plaza (extra-wide 920px!)
				rect(-460, 76, 460, 168, "play", "solid", "stone", 0xF1F5F9),
				// Café terrace, rooftop decks & moving town trolley!
				rect(-430, -14, -270, 4, "play", "plat", "wood", 0xEAB308),
				rect(-150, -84, 150, -68, "play", "plat", "glass", 0x06B6D4),
				rect(270, -14, 430, 4, "play", "plat", "wood", 0xEAB308),
				rect(-68, 4, 68, 20, "play", "plat", "squiggle", 0xD91E36, true, "horiz", 170, 0.85)
			], [{ x: -460, y: 76, right: false }, { x: 460, y: 76, right: true }],
			[{ x: -320, y: 72 }, { x: 320, y: 72 }, { x: -110, y: 72 }, { x: 110, y: 72 }],
			[{ x: -420, y: 54 }, { x: -200, y: 54 }, { x: 0, y: 54 }, { x: 200, y: 54 }, { x: 420, y: 54 }, { x: -350, y: -36 }, { x: 0, y: -106 }, { x: 350, y: -36 }]);
		}

		private static function buildBigCityRooftops() : Object
		{
			return baseDoc("Big_City_Rooftops_3D", "Big City Rooftops 3D", 4, "bgm_fourside", "fourside", 0x0F172A, 2, 0, [
				// Background skyline skyscrapers
				rect(-590, -280, -450, 260, "bg", "solid", "metal", 0x27272A),
				rect(-260, -340, -100, 260, "bg", "solid", "glass", 0x0D1CE0),
				rect(100, -360, 270, 260, "bg", "solid", "glass", 0x7C3AED),
				rect(440, -270, 590, 260, "bg", "solid", "metal", 0x27272A),
				// 3 distinct skyscraper rooftop blocks separated by alleys!
				rect(-580, 68, -240, 230, "play", "solid", "stone", 0x27272A),
				rect(-160, 102, 160, 230, "play", "solid", "metal", 0x334155),
				rect(240, 48, 580, 230, "play", "solid", "stone", 0x27272A),
				// Skybridges, penthouse pads & vertical glass elevators!
				rect(-240, 68, -160, 82, "play", "plat", "glass", 0x06B6D4),
				rect(160, 68, 240, 82, "play", "plat", "glass", 0x06B6D4),
				rect(-510, -42, -310, -26, "play", "plat", "metal", 0xEAB308),
				rect(310, -64, 510, -48, "play", "plat", "metal", 0x06B6D4),
				rect(-90, -120, 90, -104, "play", "plat", "glass", 0x7C3AED),
				rect(-236, -60, -164, -44, "play", "plat", "squiggle", 0x06B6D4, true, "vert", 78, 0.9),
				rect(164, -60, 236, -44, "play", "plat", "squiggle", 0xD91E36, true, "vert", 78, 1.05)
			], [
				{ x: -580, y: 68, right: false }, { x: -240, y: 68, right: true },
				{ x: -160, y: 102, right: false }, { x: 160, y: 102, right: true },
				{ x: 240, y: 48, right: false }, { x: 580, y: 48, right: true }
			],
			[{ x: -410, y: 64 }, { x: 410, y: 44 }, { x: -64, y: 98 }, { x: 64, y: 98 }],
			[{ x: -480, y: 46 }, { x: -300, y: 46 }, { x: 0, y: 80 }, { x: 300, y: 26 }, { x: 480, y: 26 }, { x: 0, y: -140 }]);
		}

		private static function buildMetropolisArena() : Object
		{
			return baseDoc("Metropolis_Arena_3D", "Metropolis Mega-Arena 3D", 5, "bgm_bigblue", "saffroncity", 0x0F172A, 2, 0, [
				// Colossal Metropolis skyline spires in BG
				rect(-760, -340, -610, 300, "bg", "solid", "glass", 0x0D1CE0),
				rect(-410, -400, -250, 300, "bg", "solid", "metal", 0x27272A),
				rect(-95, -430, 95, 300, "bg", "solid", "glass", 0x06B6D4),
				rect(250, -390, 410, 300, "bg", "solid", "metal", 0x27272A),
				rect(610, -330, 760, 300, "bg", "solid", "glass", 0x7C3AED),
				// 4 Massive Districts: West Harbor, Central Concourse, East Citadel, Upper Skyway!
				rect(-760, 108, -420, 260, "play", "solid", "stone", 0x27272A),
				rect(-320, 132, 320, 260, "play", "solid", "metal", 0x334155),
				rect(420, 92, 760, 260, "play", "solid", "stone", 0x27272A),
				// Elevated monorail express + upper glass sky-plazas + orbiting blimp pads!
				rect(-680, -24, -480, -8, "play", "plat", "glass", 0x06B6D4),
				rect(480, -40, 680, -24, "play", "plat", "glass", 0x7C3AED),
				rect(-220, -108, 220, -90, "play", "plat", "glass", 0x06B6D4),
				rect(-110, -220, 110, -204, "play", "plat", "squiggle", 0xEAB308),
				rect(-90, 18, 90, 34, "play", "plat", "squiggle", 0xD91E36, true, "horiz", 290, 1.0),
				rect(-410, -128, -320, -112, "play", "plat", "metal", 0x06B6D4, true, "circle", 58, 0.9),
				rect(320, -128, 410, -112, "play", "plat", "metal", 0x7C3AED, true, "circle", 58, -0.9)
			], [
				{ x: -760, y: 108, right: false }, { x: -420, y: 108, right: true },
				{ x: -320, y: 132, right: false }, { x: 320, y: 132, right: true },
				{ x: 420, y: 92, right: false }, { x: 760, y: 92, right: true }
			],
			[{ x: -580, y: 104 }, { x: 580, y: 88 }, { x: -120, y: 128 }, { x: 120, y: 128 }],
			[{ x: -620, y: 86 }, { x: -200, y: 110 }, { x: 0, y: 110 }, { x: 200, y: 110 }, { x: 620, y: 70 }, { x: 0, y: -130 }]);
		}

		// --- 3D Target Test Showcase Stage (Appears in Single Player -> Stadium -> Target Test!) ---
		private static function buildNeonTargetGauntlet() : Object
		{
			return baseDoc("Neon_Target_Gauntlet_3D", "Neon Target Gauntlet 3D", 2, "bgm_breakthetargets", "tinystage", 0x0F172A, 2, 0, [
				// Background neon grid monoliths
				rect(-360, -190, -328, 170, "bg", "solid", "glass", 0x7C3AED),
				rect(328, -190, 360, 170, "bg", "solid", "glass", 0x06B6D4),
				// Main obstacle course islands
				rect(-340, 74, -180, 134, "play", "solid", "metal", 0x27272A),
				rect(-104, 54, 104, 128, "play", "solid", "glass", 0x0D1CE0),
				rect(180, 74, 340, 134, "play", "solid", "metal", 0x27272A),
				// Multi-tier target course platforms (static + moving!)
				rect(-320, -48, -210, -32, "play", "plat", "squiggle", 0x06B6D4),
				rect(210, -48, 320, -32, "play", "plat", "squiggle", 0x06B6D4),
				rect(-90, -96, 90, -80, "play", "plat", "glass", 0xEAB308),
				rect(-210, -156, -110, -140, "play", "plat", "squiggle", 0x7C3AED, true, "horiz", 46, 1.0),
				rect(110, -156, 210, -140, "play", "plat", "squiggle", 0x7C3AED, true, "horiz", 46, -1.0)
			], [
				{ x: -340, y: 74, right: false }, { x: -180, y: 74, right: true },
				{ x: -104, y: 54, right: false }, { x: 104, y: 54, right: true },
				{ x: 180, y: 74, right: false }, { x: 340, y: 74, right: true }
			],
			[{ x: 0, y: 50 }, { x: -60, y: 50 }, { x: 60, y: 50 }, { x: 0, y: -100 }],
			[{ x: -260, y: 52 }, { x: 0, y: 32 }, { x: 260, y: 52 }],
			true,
			[
				{ x: -265, y: 34, r: 18, moveMode: "off", moveAmp: 50, moveSpeed: 1.0 },
				{ x: 265, y: 34, r: 18, moveMode: "off", moveAmp: 50, moveSpeed: 1.0 },
				{ x: -265, y: -92, r: 18, moveMode: "off", moveAmp: 50, moveSpeed: 1.0 },
				{ x: 265, y: -92, r: 18, moveMode: "off", moveAmp: 50, moveSpeed: 1.0 },
				{ x: 0, y: -146, r: 18, moveMode: "horiz", moveAmp: 75, moveSpeed: 1.4 },
				{ x: -142, y: 12, r: 18, moveMode: "vert", moveAmp: 52, moveSpeed: 1.3 },
				{ x: 142, y: 12, r: 18, moveMode: "vert", moveAmp: 52, moveSpeed: 1.3 },
				{ x: -348, y: -136, r: 18, moveMode: "off", moveAmp: 40, moveSpeed: 1.0 },
				{ x: 348, y: -136, r: 18, moveMode: "off", moveAmp: 40, moveSpeed: 1.0 },
				{ x: 0, y: -222, r: 18, moveMode: "circle", moveAmp: 42, moveSpeed: 1.6 }
			]);
		}
	}
}
