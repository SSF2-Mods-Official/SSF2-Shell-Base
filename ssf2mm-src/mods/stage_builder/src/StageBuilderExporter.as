package
{
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.utils.ByteArray;
	import flash.utils.CompressionAlgorithm;
	import flash.utils.Endian;

	/**
	 * Exports a Stage Builder project to expansions/stages/<StageId>/:
	 *   - <StageId>.swf   (instant binary-stamped universal Stage Builder runtime SWF)
	 *   - stage.json      (full editable 2D/3D Stage Builder project)
	 *   - info.json       (SSF2 expansion Stage manifest -> appears on SSS!)
	 *   - assets/         (uploaded textures, 2D layers, BG image/video)
	 *   - src/StageScript.as + src/build.ps1 (for modders who want to code custom hazards!)
	 */
	public class StageBuilderExporter
	{
		private static const TPL_PLACEHOLDER:String = "__SB_STAGE_TPL__";
		private static const TPL_REL_PATH:String = "data/ssf2mm/templates/stage_builder_tpl.swf";

		public static function sanitizeId(raw:String) : String
		{
			var s:String = String(raw || "").replace(/[^A-Za-z0-9_]/g, "_");
			s = s.replace(/^_+|_+$/g, "");
			if (!s || s.length == 0) s = "Custom_Stage";
			if (s.charAt(0) >= "0" && s.charAt(0) <= "9") s = "Stage_" + s;
			if (s.length > 36) s = s.substr(0, 36);
			return s;
		}

		public static function appDir() : File
		{
			return new File(File.applicationDirectory.nativePath);
		}

		public static function listSavedStages() : Array
		{
			var out:Array = [];
			try
			{
				var root:File = appDir().resolvePath("expansions/stages");
				if (!root.exists || !root.isDirectory) return out;
				var dirs:Array = root.getDirectoryListing();
				for (var i:int = 0; i < dirs.length; i++)
				{
					var d:File = dirs[i] as File;
					if (!d || !d.isDirectory) continue;
					var sj:File = d.resolvePath("stage.json");
					if (!sj.exists) continue;
					var raw:String = readUtf(sj);
					if (!raw) continue;
					try
					{
						var doc:Object = JSON.parse(raw);
						if (doc)
						{
							out.push({
								id: d.name,
								name: String(doc.name || d.name),
								mode: String(doc.mode || "3d"),
								doc: doc
							});
						}
					}
					catch (ep:*) {}
				}
			}
			catch (e:*) {}
			return out;
		}

		public static function deleteStage(stageId:String) : Boolean
		{
			try
			{
				var dir:File = appDir().resolvePath("expansions/stages/" + sanitizeId(stageId));
				if (dir.exists && dir.isDirectory)
				{
					dir.deleteDirectory(true);
					return true;
				}
			}
			catch (e:*) {}
			return false;
		}

		public static function copyAssetIntoStage(stageId:String, srcFile:File, prefix:String) : String
		{
			if (!srcFile || !srcFile.exists) return "";
			try
			{
				var safeId:String = sanitizeId(stageId);
				var ext:String = srcFile.extension ? ("." + srcFile.extension.toLowerCase()) : ".png";
				var fname:String = prefix + "_" + int(Math.random() * 90000 + 10000) + ext;
				var dstDir:File = appDir().resolvePath("expansions/stages/" + safeId + "/assets");
				if (!dstDir.exists) dstDir.createDirectory();
				var dst:File = dstDir.resolvePath(fname);
				srcFile.copyTo(dst, true);
				return fname;
			}
			catch (e:*) {}
			return "";
		}

		public static function exportStage(doc:Object) : Object
		{
			var stageId:String = sanitizeId(String(doc.id || doc.name || "Custom_Stage"));
			var displayName:String = String(doc.name || stageId);
			doc.id = stageId;
			doc.name = displayName;

			var stageDir:File = appDir().resolvePath("expansions/stages/" + stageId);
			if (!stageDir.exists) stageDir.createDirectory();
			var assetsDir:File = stageDir.resolvePath("assets");
			if (!assetsDir.exists) assetsDir.createDirectory();
			var srcDir:File = stageDir.resolvePath("src");
			if (!srcDir.exists) srcDir.createDirectory();

			// 1. Write stage.json (full editable builder project)
			writeUtf(stageDir.resolvePath("stage.json"), JSON.stringify(doc, null, 2));

			// 2. Stamp universal stage_builder_tpl.swf -> <stageId>.swf
			var tplFile:File = appDir().resolvePath(TPL_REL_PATH);
			var swfOk:Boolean = false;
			if (tplFile.exists)
			{
				var tplBytes:ByteArray = readBytes(tplFile);
				var stamped:ByteArray = stampSwf(tplBytes, stageId, String(doc.bgm || "bgm_battlefield"));
				if (stamped && stamped.length > 100)
				{
					writeBytes(stageDir.resolvePath(stageId + ".swf"), stamped);
					swfOk = true;
				}
			}

			// 3. Write info.json (real SSF2 expansion stage manifest; Target Test stages use type "TargetTest" so they appear in Target Test mode!)
			var isTt:Boolean = Boolean(doc.targetTest);
			var info:Object = {
				name: displayName,
				id: stageId,
				type: isTt ? "TargetTest" : "Stage",
				targetTest: isTt,
				enabled: true,
				portedFrom: "StageBuilder",
				creator: String(doc.author || "Stage Builder"),
				classicUniverse: "misc",
				stageBuilderMode: String(doc.mode || "3d")
			};
			writeUtf(stageDir.resolvePath("info.json"), JSON.stringify(info, null, 2));

			// 4. Generate clean src/StageScript.as + src/build.ps1 for custom AS3 hazards!
			writeUtf(srcDir.resolvePath("StageScript.as"), buildStarterStageScript(stageId, displayName, String(doc.mode || "3d")));
			writeUtf(srcDir.resolvePath("build.ps1"), buildStarterBuildScript(stageId));

			return { ok: swfOk, id: stageId, path: stageDir.nativePath };
		}

		private static function buildStarterStageScript(stageId:String, displayName:String, mode:String) : String
		{
			return "package\n{\n"
				+ "   import flash.geom.Point;\n\n"
				+ "   /**\n"
				+ "    * Custom StageScript for " + displayName + " (" + mode.toUpperCase() + ")\n"
				+ "    * Edit onUpdate() to add custom hazards, moving platforms, wind, or stage gimmicks!\n"
				+ "    * Run src/build.ps1 (with Next2Flash) to recompile into " + stageId + ".swf.\n"
				+ "    */\n"
				+ "   public class " + stageId + "_CustomHazards\n"
				+ "   {\n"
				+ "      private var m_tick:int = 0;\n\n"
				+ "      public function onInit(stageApi:*) : void\n"
				+ "      {\n"
				+ "         m_tick = 0;\n"
				+ "      }\n\n"
				+ "      public function onUpdate(stageApi:*) : void\n"
				+ "      {\n"
				+ "         m_tick++;\n"
				+ "         // Example: apply gentle upward wind when hazards are ON:\n"
				+ "         // if (!SSF2API.isHazardsOn()) return;\n"
				+ "         // var chars:Array = SSF2API.getCharacters();\n"
				+ "         // for each (var ch:* in chars) { /* custom hazard logic */ }\n"
				+ "      }\n"
				+ "   }\n"
				+ "}\n";
		}

		private static function buildStarterBuildScript(stageId:String) : String
		{
			return "# Rebuild " + stageId + ".swf after editing src/StageScript.as\n"
				+ "Write-Host 'Stage Builder project: " + stageId + "'\n"
				+ "Write-Host 'Edit stage.json in SSF2 -> Options -> Stage Builder, or compile src/StageScript.as via Next2Flash.'\n";
		}

		// =========================================================================
		// Pure-AS3 SWF Stamper: CWS -> FWS, rewrites SymbolClass + DoABC + PackJSON
		// =========================================================================
		private static function stampSwf(src:ByteArray, stageId:String, bgmId:String) : ByteArray
		{
			try
			{
				src.endian = Endian.LITTLE_ENDIAN;
				src.position = 0;
				var sig:String = src.readUTFBytes(3);
				var ver:int = src.readUnsignedByte();
				var uncompLen:uint = src.readUnsignedInt();

				var body:ByteArray = new ByteArray();
				body.endian = Endian.LITTLE_ENDIAN;
				src.readBytes(body, 0, src.bytesAvailable);
				if (sig == "CWS") body.uncompress();
				else if (sig == "ZWS") return null;

				var fws:ByteArray = new ByteArray();
				fws.endian = Endian.LITTLE_ENDIAN;
				fws.writeUTFBytes("FWS");
				fws.writeByte(ver);
				fws.writeUnsignedInt(0);
				fws.writeBytes(body);

				var nbits:int = (fws[8] >> 3) & 0x1F;
				var rectLen:int = int((5 + nbits * 4 + 7) / 8);
				var pos:int = 8 + rectLen + 4;

				var renames:Object = {};
				renames[TPL_PLACEHOLDER] = stageId;
				renames["stage_" + TPL_PLACEHOLDER] = "stage_" + stageId;
				renames[TPL_PLACEHOLDER + "_StageScript"] = stageId + "_StageScript";
				renames["StagePackRuntime"] = stageId + "_PackRuntime";
				renames[TPL_PLACEHOLDER + "_PackRuntime"] = stageId + "_PackRuntime";
				renames["StageCameraBgBase"] = stageId + "_CamBgBase";
				renames[TPL_PLACEHOLDER + "_CamBgBase"] = stageId + "_CamBgBase";
				renames["RoaGmlVm"] = stageId + "_RoaGmlVm";
				renames[TPL_PLACEHOLDER + "_RoaGmlVm"] = stageId + "_RoaGmlVm";
				for (var bi:int = 0; bi < 8; bi++)
				{
					renames[TPL_PLACEHOLDER + "_bg" + bi] = stageId + "_bg" + bi;
				}

				var outFws:ByteArray = new ByteArray();
				outFws.endian = Endian.LITTLE_ENDIAN;
				outFws.writeBytes(fws, 0, pos);

				while (pos + 2 <= fws.length)
				{
					var code:int = fws[pos] | (fws[pos + 1] << 8);
					pos += 2;
					var type:int = code >> 6;
					var len:int = code & 0x3F;
					if (len == 0x3F)
					{
						len = fws[pos] | (fws[pos + 1] << 8) | (fws[pos + 2] << 16) | (fws[pos + 3] << 24);
						pos += 4;
					}
					if (type == 0)
					{
						writeTag(outFws, 0, new ByteArray());
						break;
					}
					var payload:ByteArray = new ByteArray();
					payload.endian = Endian.LITTLE_ENDIAN;
					if (len > 0) payload.writeBytes(fws, pos, len);
					pos += len;

					if (type == 76) payload = rewriteSymbolClass(payload, renames);
					else if (type == 82) payload = rewriteDoAbc(payload, true, renames);
					else if (type == 72) payload = rewriteDoAbc(payload, false, renames);
					else if (type == 87) payload = rewritePackBinary(payload, stageId, bgmId);

					writeTag(outFws, type, payload);
				}

				var totalLen:uint = outFws.length;
				outFws.position = 4;
				outFws.writeUnsignedInt(totalLen);

				var compBody:ByteArray = new ByteArray();
				compBody.writeBytes(outFws, 8, outFws.length - 8);
				compBody.compress();

				var cws:ByteArray = new ByteArray();
				cws.endian = Endian.LITTLE_ENDIAN;
				cws.writeUTFBytes("CWS");
				cws.writeByte(ver);
				cws.writeUnsignedInt(totalLen);
				cws.writeBytes(compBody);
				return cws;
			}
			catch (e:*) {}
			return null;
		}

		private static function rewritePackBinary(payload:ByteArray, stageId:String, bgmId:String) : ByteArray
		{
			try
			{
				if (payload.length < 28) return payload;
				payload.position = 6;
				var magic:String = payload.readUTFBytes(15);
				if (magic != "SSF2STAGEPACK11") return payload;

				var p:int = 6 + 16;
				if (payload[p] == 0)
				{
					p++;
					while (p < payload.length && payload[p] != 0) p++;
					p++;
				}
				payload.endian = Endian.BIG_ENDIAN;
				payload.position = p;
				var jLen:uint = payload.readUnsignedInt();
				var jStr:String = payload.readUTFBytes(jLen);
				var tailPos:int = payload.position;

				var cfg:Object = JSON.parse(jStr);
				cfg.id = stageId;
				cfg.guid = "sb_" + stageId;
				cfg.movieclips = ["stage_" + stageId];
				if (bgmId) cfg.music = [{ id: bgmId }];
				var newJBytes:ByteArray = new ByteArray();
				newJBytes.writeUTFBytes(JSON.stringify(cfg));

				var markerBytes:ByteArray = new ByteArray();
				markerBytes.writeUTFBytes("stage_" + stageId);

				var out:ByteArray = new ByteArray();
				out.endian = Endian.BIG_ENDIAN;
				out.writeBytes(payload, 0, 22);
				out.writeByte(0);
				out.writeBytes(markerBytes);
				out.writeByte(0);
				out.writeUnsignedInt(newJBytes.length);
				out.writeBytes(newJBytes);
				out.writeBytes(payload, tailPos, payload.length - tailPos);
				return out;
			}
			catch (e:*) {}
			return payload;
		}

		private static function rewriteSymbolClass(payload:ByteArray, renames:Object) : ByteArray
		{
			payload.endian = Endian.LITTLE_ENDIAN;
			payload.position = 0;
			var count:int = payload.readUnsignedShort();
			var out:ByteArray = new ByteArray();
			out.endian = Endian.LITTLE_ENDIAN;
			out.writeShort(count);
			for (var i:int = 0; i < count && payload.bytesAvailable >= 2; i++)
			{
				var id:int = payload.readUnsignedShort();
				var start:int = payload.position;
				while (payload.position < payload.length && payload[payload.position] != 0) payload.position++;
				var name:String = "";
				var slen:int = payload.position - start;
				if (slen > 0)
				{
					payload.position = start;
					name = payload.readUTFBytes(slen);
				}
				payload.position++; // skip nul
				var mapped:String = renames.hasOwnProperty(name) ? String(renames[name]) : name;
				out.writeShort(id);
				out.writeUTFBytes(mapped);
				out.writeByte(0);
			}
			return out;
		}

		private static function rewriteDoAbc(payload:ByteArray, hasHeader:Boolean, renames:Object) : ByteArray
		{
			try
			{
				var abcOff:int = 0;
				if (hasHeader)
				{
					abcOff = 4;
					while (abcOff < payload.length && payload[abcOff] != 0) abcOff++;
					abcOff++;
				}
				if (abcOff + 4 > payload.length) return payload;
				var p:Array = [abcOff + 4];
				var ic:int = readU30(payload, p);
				for (var i:int = 1; i < ic; i++) readS32(payload, p);
				var uc:int = readU30(payload, p);
				for (i = 1; i < uc; i++) readU30(payload, p);
				var dc:int = readU30(payload, p);
				if (dc > 1) p[0] += (dc - 1) * 8;

				var poolStart:int = p[0];
				var sc:int = readU30(payload, p);
				if (sc <= 1) return payload;
				var strs:Array = [];
				var changed:Boolean = false;
				for (i = 1; i < sc; i++)
				{
					var sl:int = readU30(payload, p);
					payload.position = p[0];
					var s:String = sl > 0 ? payload.readUTFBytes(sl) : "";
					p[0] += sl;
					if (renames.hasOwnProperty(s)) { s = String(renames[s]); changed = true; }
					strs.push(s);
				}
				if (!changed) return payload;
				var poolEnd:int = p[0];
				var out:ByteArray = new ByteArray();
				out.writeBytes(payload, 0, poolStart);
				writeU30(out, sc);
				for (i = 0; i < strs.length; i++)
				{
					var sb:ByteArray = new ByteArray();
					sb.writeUTFBytes(String(strs[i]));
					writeU30(out, sb.length);
					out.writeBytes(sb);
				}
				out.writeBytes(payload, poolEnd, payload.length - poolEnd);
				return out;
			}
			catch (e:*) {}
			return payload;
		}

		private static function readU30(b:ByteArray, p:Array) : int
		{
			var r:int = 0;
			for (var sh:int = 0; sh < 35; sh += 7)
			{
				var v:int = b[p[0]++];
				r |= (v & 0x7F) << sh;
				if ((v & 0x80) == 0) return r;
			}
			return r;
		}

		private static function readS32(b:ByteArray, p:Array) : void
		{
			for (var i:int = 0; i < 5; i++)
			{
				if ((b[p[0]++] & 0x80) == 0) return;
			}
		}

		private static function writeU30(out:ByteArray, val:uint) : void
		{
			while (val >= 0x80) { out.writeByte((val & 0x7F) | 0x80); val >>= 7; }
			out.writeByte(val);
		}

		private static function writeTag(out:ByteArray, type:int, payload:ByteArray) : void
		{
			if (payload.length < 0x3F)
			{
				out.writeShort((type << 6) | payload.length);
			}
			else
			{
				out.writeShort((type << 6) | 0x3F);
				out.writeUnsignedInt(payload.length);
			}
			if (payload.length > 0) out.writeBytes(payload);
		}

		public static function readUtf(f:File) : String
		{
			try
			{
				if (!f || !f.exists) return "";
				var fs:FileStream = new FileStream();
				fs.open(f, FileMode.READ);
				var s:String = fs.readUTFBytes(fs.bytesAvailable);
				fs.close();
				return s;
			}
			catch (e:*) {}
			return "";
		}

		public static function writeUtf(f:File, s:String) : void
		{
			var fs:FileStream = new FileStream();
			fs.open(f, FileMode.WRITE);
			fs.writeUTFBytes(s || "");
			fs.close();
		}

		private static function readBytes(f:File) : ByteArray
		{
			var ba:ByteArray = new ByteArray();
			var fs:FileStream = new FileStream();
			fs.open(f, FileMode.READ);
			fs.readBytes(ba);
			fs.close();
			return ba;
		}

		private static function writeBytes(f:File, ba:ByteArray) : void
		{
			var fs:FileStream = new FileStream();
			fs.open(f, FileMode.WRITE);
			fs.writeBytes(ba);
			fs.close();
		}
	}
}
