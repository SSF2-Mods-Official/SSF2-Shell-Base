package com.mcleodgaming.ssf2.util
{
	import flash.display.Bitmap;
	import flash.display.BitmapData;
	import flash.display.DisplayObject;
	import flash.display.FrameLabel;
	import flash.display.MovieClip;
	import flash.display.Sprite;
	import flash.filesystem.File;
	import flash.filesystem.FileMode;
	import flash.filesystem.FileStream;
	import flash.geom.Matrix;
	import flash.geom.Point;
	import flash.geom.Rectangle;
	import flash.utils.ByteArray;

	import ssf2mm.shared.EngineRefs;

	/**
	 * In-match Trophy Stand pose for expansions: assets/trophy.png, else mid-taunt bake.
	 */
	public class ExpansionTrophyStand
	{
		private static const STAND_TAG:String = "ssf2mm_trophy_stand";
		private static const STAND_SCALE:Number = 1.35;
		private static const STAND_Y_DOWN:Number = 41;

		public static function pose(item:*, frame:String):void
		{
			var packId:String;
			var foe:*;
			var art:Object;
			if (!item || !frame || frame.indexOf("attack_") != 0)
			{
				return;
			};
			if (frame == "attack_idle" || frame == "attack_toss" || frame == "attack_hold")
			{
				return;
			};
			// Caller (Item.forceAttack) already gated on StatsName trophystand.
			foe = captiveOf(item);
			if (!foe)
			{
				return;
			};
			packId = packIdOf(foe);
			if (!packId || !isExpansionPack(packId))
			{
				return;
			};
			art = resolveArt(packId, foe);
			if (!art || !art.bd)
			{
				return;
			};
			// Natural paint first; stock TrophyStand applies palette/filters after forceAttack.
			paintStand(item, art.bd as BitmapData);
			GameLog.write("[real_expansions] trophy stand id=" + packId + " via=" + String(art.via));
			scheduleCostumePaint(item, foe, packId, art.bd as BitmapData);
		}

		private static function isExpansionPack(packId:String):Boolean
		{
			if (ExpansionFolderUi.hasAssetsFolder(packId))
			{
				return true;
			};
			try
			{
				return Boolean(RealExpansionsMod.packFolderPath(packId));
			}
			catch (err:*)
			{
			};
			return false;
		}

		private static function captiveOf(item:*):*
		{
			var ext:*;
			try
			{
				ext = item.APIInstance && item.APIInstance.instance ? item.APIInstance.instance : null;
				if (ext && ("foe" in ext) && ext.foe)
				{
					return ext.foe;
				};
			}
			catch (err:*)
			{
			};
			return null;
		}

		private static function packIdOf(foe:*):String
		{
			try
			{
				if (foe.getCharacterStat)
				{
					return String(foe.getCharacterStat("statsName") || "");
				};
			}
			catch (err:*)
			{
			};
			return "";
		}

		/**
		 * Boot: fill assets/trophy.png for every pack that lacks one.
		 * Loads fighter SWFs, mid-taunt raster; charselect copy if taunt fails.
		 */
		public static function bakeAllMissingFromBoot():void
		{
			// Play: stamp-only — Trophy Stand bakes on demand. Soft extract stamps earlier.
			try
			{
				GameLog.write("[real_expansions] trophy bake boot skip via=play-stamp-only");
			}
			catch (logErr:*)
			{
			};
		}

		/**
		 * While the fighter SWF is still loaded (CSS capture): write trophy.png if missing.
		 * Boot bakeAllMissing alone often never finishes a reload after capture dispose.
		 */
		public static function bakeIfMissing(packId:String):void
		{
			var via:String;
			if (!packId)
			{
				return;
			};
			if (hasTrophyPng(packId))
			{
				return;
			};
			via = bakePackToDisk(packId);
			if (via)
			{
				GameLog.write("[real_expansions] trophy bake write id=" + packId + " via=" + via);
			}
			else
			{
				GameLog.write("[real_expansions] trophy bake fail id=" + packId);
			};
		}

		public static function bakeAllMissing():void
		{
			var need:Array;
			var copied:int;
			need = packsMissingTrophy();
			if (need.length == 0)
			{
				GameLog.write("[real_expansions] trophy bake n=0 skip=all fail=0");
				return;
			};
			// Prefer charselect.png → trophy.png with no SWF load (Check install / Soft extract
			// already left charselect). Mass ensureResourcesLoaded OOMs (~56 fighters).
			copied = stampFromCharselectFiles(need);
			need = packsMissingTrophy();
			if (need.length == 0)
			{
				GameLog.write("[real_expansions] trophy bake n=" + copied + " skip=all fail=0 via=charselect-file");
				return;
			};
			GameLog.write("[real_expansions] trophy bake need n=" + need.length
				+ " copied=" + copied + " ids=" + need.join(","));
			// Do not force-load the rest on Play — pose() bakes on demand when Trophy Stand is used.
			GameLog.write("[real_expansions] trophy bake defer n=" + need.length + " via=on-demand");
		}

		/** Copy assets/charselect.png → assets/trophy.png when trophy is missing. */
		private static function stampFromCharselectFiles(ids:Array):int
		{
			var i:int;
			var id:String;
			var folder:File;
			var src:File;
			var dest:File;
			var assets:File;
			var n:int;
			var mapped:String;
			if (!ids)
			{
				return 0;
			};
			n = 0;
			i = 0;
			while (i < ids.length)
			{
				id = String(ids[i]);
				i++;
				if (!id || hasTrophyPng(id))
				{
					continue;
				};
				folder = null;
				try
				{
					mapped = RealExpansionsMod.packFolderPath(id);
					folder = mapped ? new File(mapped) : null;
				}
				catch (mapErr:*)
				{
					folder = null;
				};
				if (!folder || !folder.exists)
				{
					folder = File.applicationDirectory.resolvePath("expansions/character/" + id);
				};
				if (!folder || !folder.exists)
				{
					continue;
				};
				src = folder.resolvePath("assets/charselect.png");
				if (!src.exists)
				{
					src = folder.resolvePath("charselect.png");
				};
				if (!src.exists || src.size < 500)
				{
					continue;
				};
				assets = ExpansionCssSidecars.writableFile(folder.resolvePath("assets"));
				if (!assets)
				{
					continue;
				};
				try
				{
					if (!assets.exists)
					{
						assets.createDirectory();
					};
					dest = ExpansionCssSidecars.writableFile(assets.resolvePath("trophy.png"))
						|| assets.resolvePath("trophy.png");
					src.copyTo(dest, true);
					n++;
					GameLog.write("[real_expansions] trophy bake write id=" + id + " via=charselect-file");
				}
				catch (copyErr:*)
				{
				};
			};
			return n;
		}

		private static function packsMissingTrophy():Array
		{
			var root:File;
			var listing:Array;
			var out:Array;
			var i:int;
			var folder:File;
			var pid:String;
			var trophy:File;
			out = [];
			try
			{
				root = File.applicationDirectory.resolvePath("expansions/character");
				if (!root.exists || !root.isDirectory)
				{
					return out;
				};
				listing = root.getDirectoryListing();
				i = 0;
				while (i < listing.length)
				{
					folder = listing[i] as File;
					i++;
					if (!folder || !folder.isDirectory || folder.name.charAt(0) == "_")
					{
						continue;
					};
					pid = folder.name.replace(/[^a-zA-Z0-9_]/g, "_");
					if (!pid)
					{
						continue;
					};
					try
					{
						if (!ExpansionSoftExtract.wantsCharacter(pid)
							&& !ExpansionSoftExtract.wantsCharacter(folder.name))
						{
							continue;
						};
					}
					catch (softErr:*)
					{
					};
					trophy = folder.resolvePath("assets/trophy.png");
					if (trophy && trophy.exists)
					{
						continue;
					};
					out.push(pid);
				};
			}
			catch (err:*)
			{
			};
			return out;
		}

		private static function stampLoadedPacks(ids:Array):void
		{
			var i:int;
			var id:String;
			var done:int;
			var skip:int;
			var fail:int;
			var via:String;
			done = 0;
			skip = 0;
			fail = 0;
			i = 0;
			while (i < ids.length)
			{
				id = String(ids[i]);
				i++;
				if (hasTrophyPng(id))
				{
					skip++;
					continue;
				};
				via = bakePackToDisk(id);
				if (via)
				{
					done++;
					GameLog.write("[real_expansions] trophy bake write id=" + id + " via=" + via);
				}
				else
				{
					fail++;
				};
			};
			GameLog.write("[real_expansions] trophy bake n=" + done + " skip=" + skip + " fail=" + fail);
		}

		private static function hasTrophyPng(packId:String):Boolean
		{
			var file:File;
			file = trophyFile(packId);
			return Boolean(file && file.exists);
		}

		/** Returns via string, or null. */
		private static function bakePackToDisk(packId:String):String
		{
			var bd:BitmapData;
			var mc:MovieClip;
			var file:File;
			mc = fighterClip(packId);
			bd = rasterMidTauntFromSource(packId, mc);
			if (!bd)
			{
				bd = ExpansionFolderUi.ensureBd(packId, "charselect");
				if (bd)
				{
					bd = bd.clone();
					ExpansionFolderUi.putBd(packId, "trophy", bd);
					file = trophyFile(packId);
					if (file && writePng(file, bd))
					{
						return "charselect";
					};
				};
				return null;
			};
			return "taunt";
		}

		private static function fighterClip(packId:String):MovieClip
		{
			var RM:*;
			var res:*;
			var names:Array;
			var i:int;
			var mc:MovieClip;
			var pick:MovieClip;
			var link:String;
			var cData:*;
			try
			{
				RM = EngineRefs.ResourceManager;
				if (!RM || !RM.getLibraryMC)
				{
					return null;
				};
				names = [];
				pushNameVariants(names, packId);
				try
				{
					res = RM.getResourceByID ? RM.getResourceByID(packId, false) : null;
					if (!res && packId)
					{
						res = RM.getResourceByID(packId.toLowerCase(), false);
					};
					link = linkageFromResource(res, packId);
					pushNameVariants(names, link);
				}
				catch (linkErr:*)
				{
				};
				pick = null;
				i = 0;
				while (i < names.length)
				{
					mc = RM.getLibraryMC(String(names[i])) as MovieClip;
					i++;
					if (!mc)
					{
						continue;
					};
					if (mc["stance"] != null)
					{
						return mc;
					};
					if (!pick && !isDocTimeline(mc))
					{
						pick = mc;
					}
					else if (!pick)
					{
						pick = mc;
					};
				};
				if (pick)
				{
					return pick;
				};
				pick = fighterFromDomain(res, names);
				if (pick)
				{
					return pick;
				};
				GameLog.write("[real_expansions] trophy taunt miss id=" + packId
					+ " why=no-lib tried=" + names.join(","));
				return null;
			}
			catch (err:*)
			{
				GameLog.write("[real_expansions] trophy taunt miss id=" + packId + " why=err err=" + err);
			};
			return null;
		}

		/** Pack SymbolClass often is not in getLibraryMC — new() from the SWF domain. */
		private static function fighterFromDomain(res:*, names:Array):MovieClip
		{
			var domain:*;
			var i:int;
			var n:String;
			var cls:Class;
			var mc:MovieClip;
			var pick:MovieClip;
			var hit:String;
			try
			{
				domain = domainOf(res);
				if (!domain)
				{
					return null;
				};
				pick = null;
				hit = "";
				i = 0;
				while (i < names.length)
				{
					n = String(names[i]);
					i++;
					if (!n)
					{
						continue;
					};
					try
					{
						if (domain.hasDefinition && !domain.hasDefinition(n))
						{
							continue;
						};
						cls = domain.getDefinition(n) as Class;
					}
					catch (defErr:*)
					{
						continue;
					};
					if (!cls)
					{
						continue;
					};
					mc = null;
					try
					{
						mc = new cls() as MovieClip;
					}
					catch (newErr:*)
					{
						try
						{
							mc = new cls(null) as MovieClip;
						}
						catch (newErr2:*)
						{
							continue;
						};
					};
					if (!mc)
					{
						continue;
					};
					hit = hit ? (hit + "," + n) : n;
					if (mc["stance"] != null)
					{
						GameLog.write("[real_expansions] trophy domain id hit=" + n + " stance=1");
						return mc;
					};
					if (!pick && !isDocTimeline(mc))
					{
						pick = mc;
					}
					else if (!pick)
					{
						pick = mc;
					};
				};
				if (pick)
				{
					GameLog.write("[real_expansions] trophy domain id hit=" + hit + " stance=0");
				};
				return pick;
			}
			catch (err:*)
			{
			};
			return null;
		}

		private static function domainOf(res:*):*
		{
			var mc:*;
			try
			{
				if (!res)
				{
					return null;
				};
				mc = res.MC;
				if (!mc)
				{
					return null;
				};
				if (mc.loaderInfo && mc.loaderInfo.applicationDomain)
				{
					return mc.loaderInfo.applicationDomain;
				};
				if (mc.content && mc.content.loaderInfo && mc.content.loaderInfo.applicationDomain)
				{
					return mc.content.loaderInfo.applicationDomain;
				};
			}
			catch (err:*)
			{
			};
			return null;
		}

		/**
		 * Beta: get{id}() / getProp("characters")[0].cData.linkage_id (e.g. silverth → Silver).
		 * 0.9b: getChar1(null).cData.linkage_id.
		 */
		private static function linkageFromResource(res:*, packId:String):String
		{
			var mc:*;
			var chars:*;
			var row:*;
			var link:String;
			var fn:Function;
			var getter:String;
			if (!res)
			{
				return "";
			};
			link = "";
			try
			{
				if (res.getProp)
				{
					chars = res.getProp("characters");
					if (chars && chars.length > 0 && chars[0])
					{
						row = chars[0];
						link = linkageFromCharRow(row);
						if (link)
						{
							return link;
						};
					};
				};
			}
			catch (propErr:*)
			{
			};
			mc = res.MC;
			if (!mc)
			{
				return "";
			};
			// Beta SSF2Asset: getsilverth / getShadow / …
			if (packId)
			{
				getter = "get" + packId;
				link = callGetterLinkage(mc, getter);
				if (link)
				{
					return link;
				};
				getter = "get" + packId.toLowerCase();
				link = callGetterLinkage(mc, getter);
				if (link)
				{
					return link;
				};
			};
			// 0.9b timeline
			link = callGetterLinkage(mc, "getChar1");
			return link;
		}

		private static function callGetterLinkage(mc:*, getter:String):String
		{
			var fn:Function;
			var row:*;
			if (!mc || !getter || !(getter in mc))
			{
				return "";
			};
			fn = mc[getter] as Function;
			if (fn == null)
			{
				return "";
			};
			row = null;
			try
			{
				row = fn.call(mc, null);
			}
			catch (oneErr:*)
			{
				try
				{
					row = fn.call(mc);
				}
				catch (zeroErr:*)
				{
					return "";
				};
			};
			return linkageFromCharRow(row);
		}

		private static function linkageFromCharRow(row:*):String
		{
			var link:String;
			if (!row)
			{
				return "";
			};
			try
			{
				link = String(row.linkage_id || "");
				if (link)
				{
					return link;
				};
				if (row.cData)
				{
					link = String(row.cData.linkage_id || "");
					if (link)
					{
						return link;
					};
				};
			}
			catch (err:*)
			{
			};
			return "";
		}

		private static function pushNameVariants(names:Array, n:String):void
		{
			var cap:String;
			if (!n)
			{
				return;
			};
			pushName(names, n);
			pushName(names, n.toLowerCase());
			if (n.length > 0)
			{
				cap = n.charAt(0).toUpperCase() + n.substring(1);
				pushName(names, cap);
			};
		}

		private static function pushName(names:Array, n:String):void
		{
			var i:int;
			if (!n)
			{
				return;
			};
			i = 0;
			while (i < names.length)
			{
				if (String(names[i]) == n)
				{
					return;
				};
				i++;
			};
			names.push(n);
		}

		private static function isDocTimeline(mc:MovieClip):Boolean
		{
			try
			{
				return Boolean(mc && ("getChar1" in mc) && mc["stance"] == null);
			}
			catch (err:*)
			{
			};
			return false;
		}

		/** { bd:BitmapData, via:String } */
		private static function resolveArt(packId:String, foe:*):Object
		{
			var bd:BitmapData;
			// Live foe first so a boot charselect trophy.png does not stick as PA forever.
			if (foe)
			{
				bd = bakeMidTaunt(packId, foe);
				if (bd)
				{
					return {bd: bd, via: "taunt"};
				};
			};
			bd = ExpansionFolderUi.ensureBd(packId, "trophy");
			if (bd)
			{
				return {bd: bd, via: "trophy.png"};
			};
			bd = bakeMidTaunt(packId, null);
			if (bd)
			{
				return {bd: bd, via: "taunt"};
			};
			bd = ExpansionFolderUi.ensureBd(packId, "charselect");
			if (bd)
			{
				return {bd: bd, via: "charselect"};
			};
			return null;
		}

		private static function bakeMidTaunt(packId:String, foe:*):BitmapData
		{
			var src:MovieClip;
			src = foe && foe.getMC ? foe.getMC() as MovieClip : null;
			if (!src)
			{
				src = fighterClip(packId);
			};
			if (!src)
			{
				GameLog.write("[real_expansions] trophy taunt miss id=" + packId + " why=no-mc");
				return null;
			};
			return rasterMidTauntFromSource(packId, src);
		}

		private static function rasterMidTauntFromSource(packId:String, src:MovieClip):BitmapData
		{
			var root:MovieClip;
			var stance:MovieClip;
			var bd:BitmapData;
			var file:File;
			var disposeClone:Boolean;
			var b:Rectangle;
			if (!src)
			{
				GameLog.write("[real_expansions] trophy taunt miss id=" + packId + " why=no-src");
				return null;
			};
			root = clonePoseClip(src);
			disposeClone = Boolean(root);
			if (!root)
			{
				root = src;
			};
			try
			{
				gotoLabelOrStay(root, ["taunt", "stand", "idle", "loop"]);
				stance = root["stance"] as MovieClip;
				if (stance)
				{
					gotoMidTaunt(stance);
				}
				else
				{
					gotoMidTaunt(root);
				};
				bd = rasterClip(root);
				if (!bd)
				{
					b = root.getBounds(root);
					GameLog.write("[real_expansions] trophy taunt miss id=" + packId
						+ " why=tiny stance=" + (stance ? "1" : "0")
						+ " doc=" + (isDocTimeline(root) ? "1" : "0")
						+ " w=" + int(b ? b.width : -1)
						+ " h=" + int(b ? b.height : -1));
				};
			}
			catch (err:*)
			{
				GameLog.write("[real_expansions] trophy taunt miss id=" + packId + " why=err err=" + err);
				bd = null;
			};
			if (disposeClone)
			{
				try
				{
					if (root.parent)
					{
						root.parent.removeChild(root);
					};
				}
				catch (rmErr:*)
				{
				};
			};
			if (!bd)
			{
				return null;
			};
			ExpansionFolderUi.putBd(packId, "trophy", bd);
			file = trophyFile(packId);
			if (file && writePng(file, bd))
			{
				/* caller logs batch summary or pose path */
			};
			return bd;
		}

		private static function clonePoseClip(src:MovieClip):MovieClip
		{
			var cls:Class;
			var clone:MovieClip;
			try
			{
				cls = Object(src).constructor as Class;
				if (!cls)
				{
					return null;
				};
				clone = new cls() as MovieClip;
				if (clone)
				{
					clone.visible = false;
					clone.mouseEnabled = false;
					clone.mouseChildren = false;
				};
				return clone;
			}
			catch (err:*)
			{
			};
			return null;
		}

		private static function gotoLabelOrStay(mc:MovieClip, names:Array):void
		{
			var i:int;
			var n:String;
			if (!mc)
			{
				return;
			};
			i = 0;
			while (i < names.length)
			{
				n = String(names[i]);
				if (hasLabel(mc, n))
				{
					try
					{
						mc.gotoAndStop(n);
					}
					catch (err:*)
					{
					};
					return;
				};
				i++;
			};
		}

		private static function gotoMidTaunt(mc:MovieClip):void
		{
			var names:Array;
			var i:int;
			var n:String;
			var mid:int;
			if (!mc)
			{
				return;
			};
			names = ["taunt_neutral", "taunt_side", "taunt_updown", "taunt"];
			i = 0;
			while (i < names.length)
			{
				n = String(names[i]);
				mid = midFrameOfLabel(mc, n);
				if (mid > 0)
				{
					try
					{
						mc.gotoAndStop(mid);
					}
					catch (err:*)
					{
					};
					return;
				};
				i++;
			};
			try
			{
				mid = 1 + int((mc.totalFrames - 1) / 2);
				if (mid < 1)
				{
					mid = 1;
				};
				mc.gotoAndStop(mid);
			}
			catch (err2:*)
			{
			};
		}

		private static function midFrameOfLabel(mc:MovieClip, name:String):int
		{
			var labels:Array;
			var i:int;
			var lab:FrameLabel;
			var start:int;
			var end:int;
			var next:FrameLabel;
			if (!mc || !name)
			{
				return 0;
			};
			labels = mc.currentLabels;
			if (!labels)
			{
				return 0;
			};
			i = 0;
			while (i < labels.length)
			{
				lab = labels[i] as FrameLabel;
				if (lab && lab.name == name)
				{
					start = int(lab.frame);
					end = int(mc.totalFrames);
					if (i + 1 < labels.length)
					{
						next = labels[i + 1] as FrameLabel;
						if (next)
						{
							end = int(next.frame) - 1;
						};
					};
					if (end < start)
					{
						end = start;
					};
					return start + int((end - start) / 2);
				};
				i++;
			};
			return 0;
		}

		private static function hasLabel(mc:MovieClip, name:String):Boolean
		{
			var labels:Array;
			var i:int;
			var lab:FrameLabel;
			if (!mc || !name)
			{
				return false;
			};
			labels = mc.currentLabels;
			if (!labels)
			{
				return false;
			};
			i = 0;
			while (i < labels.length)
			{
				lab = labels[i] as FrameLabel;
				if (lab && lab.name == name)
				{
					return true;
				};
				i++;
			};
			return false;
		}

		private static function rasterClip(mc:MovieClip):BitmapData
		{
			var b:Rectangle;
			var w:int;
			var h:int;
			var bd:BitmapData;
			var m:Matrix;
			if (!mc)
			{
				return null;
			};
			b = mc.getBounds(mc);
			w = Math.ceil(b.width);
			h = Math.ceil(b.height);
			if (w < 2 || h < 2)
			{
				return null;
			};
			if (w > 512)
			{
				w = 512;
			};
			if (h > 512)
			{
				h = 512;
			};
			bd = new BitmapData(w, h, true, 0);
			m = new Matrix();
			m.translate(-b.x, -b.y);
			if (b.width > 512 || b.height > 512)
			{
				m.scale(w / b.width, h / b.height);
			};
			bd.draw(mc, m, null, null, null, true);
			return trimOpaque(bd);
		}

		/** Drop fully transparent padding (getBounds often includes empty hit area). */
		private static function trimOpaque(bd:BitmapData):BitmapData
		{
			var bounds:Rectangle;
			var cropped:BitmapData;
			if (!bd)
			{
				return null;
			};
			bounds = bd.getColorBoundsRect(0xFF000000, 0x00000000, false);
			if (!bounds || bounds.width < 2 || bounds.height < 2)
			{
				return bd;
			};
			if (bounds.x <= 0 && bounds.y <= 0
				&& bounds.width >= bd.width && bounds.height >= bd.height)
			{
				return bd;
			};
			cropped = new BitmapData(int(bounds.width), int(bounds.height), true, 0);
			cropped.copyPixels(bd, bounds, new Point(0, 0));
			bd.dispose();
			return cropped;
		}

		private static function paintStand(item:*, bd:BitmapData):void
		{
			var stance:MovieClip;
			var stand:MovieClip;
			var bmp:Bitmap;
			var i:int;
			var child:DisplayObject;
			stance = stanceOf(item);
			if (!stance)
			{
				return;
			};
			stand = stance["stand"] as MovieClip;
			if (!stand)
			{
				stand = stance;
			};
			i = stand.numChildren - 1;
			while (i >= 0)
			{
				child = stand.getChildAt(i);
				if (child && child.name == STAND_TAG)
				{
					stand.removeChildAt(i);
				}
				else if (child)
				{
					child.visible = false;
				};
				i--;
			};
			bmp = new Bitmap(bd.clone());
			bmp.name = STAND_TAG;
			bmp.smoothing = true;
			bmp.scaleX = STAND_SCALE;
			bmp.scaleY = STAND_SCALE;
			bmp.x = -bd.width * 0.5 * STAND_SCALE;
			bmp.y = -bd.height * STAND_SCALE + STAND_Y_DOWN;
			stand.addChild(bmp);
			stand.filters = [];
		}

		private static function stanceOf(item:*):MovieClip
		{
			try
			{
				if (item.HasStance && item.Stance)
				{
					return item.Stance as MovieClip;
				};
				if (item.MC && item.MC.stance)
				{
					return item.MC.stance as MovieClip;
				};
			}
			catch (err:*)
			{
			};
			return null;
		}

		/**
		 * Stock TrophyStand sets palette + stand.filters after forceAttack.
		 * Re-paint next tick with those applied into the Bitmap pixels.
		 */
		private static function scheduleCostumePaint(item:*, foe:*, packId:String, natural:BitmapData):void
		{
			var api:*;
			try
			{
				api = item.APIInstance;
				if (api && api.createTimer)
				{
					api.createTimer(1, 1, function ():void
					{
						var painted:BitmapData;
						painted = recolorForCaptive(natural, foe, packId);
						paintStand(item, painted ? painted : natural);
						if (painted && painted != natural)
						{
							try
							{
								painted.dispose();
							}
							catch (d0:*)
							{
							};
						};
					});
				};
			}
			catch (err:*)
			{
			};
		}

		/** Clone natural BD; exact-RGB palette then bake foe MC filters (hue). */
		private static function recolorForCaptive(natural:BitmapData, foe:*, packId:String):BitmapData
		{
			var bd:BitmapData;
			var pal:Object;
			var hits:int;
			var filt:Boolean;
			var mc:MovieClip;
			if (!natural)
			{
				return null;
			};
			bd = natural.clone();
			hits = 0;
			filt = false;
			try
			{
				pal = null;
				if (foe && foe.getPaletteSwapData)
				{
					pal = foe.getPaletteSwapData();
				};
				if ((!pal || !(pal.colors is Array)) && foe && foe.PaletteSwapData)
				{
					pal = foe.PaletteSwapData;
				};
				if (pal && pal.colors is Array)
				{
					hits = applyExactRgbMap(bd, pal);
				};
				mc = foe && foe.getMC ? foe.getMC() as MovieClip : null;
				if (mc && mc.filters && mc.filters.length > 0)
				{
					filt = bakeFiltersOntoBd(bd, mc.filters);
				};
				GameLog.write("[real_expansions] trophy costume id=" + packId
					+ " hits=" + hits + " filt=" + (filt ? "1" : "0"));
			}
			catch (err:*)
			{
				GameLog.write("[real_expansions] trophy costume id=" + packId + " err=" + err);
			};
			if (hits < 1 && !filt)
			{
				try
				{
					bd.dispose();
				}
				catch (d1:*)
				{
				};
				return null;
			};
			return bd;
		}

		private static function applyExactRgbMap(bd:BitmapData, pal:Object):int
		{
			var colors:Array;
			var reps:Array;
			var map:Object;
			var i:int;
			var src:uint;
			var dst:uint;
			var srcRgb:uint;
			var x:int;
			var y:int;
			var px:uint;
			var rgb:uint;
			var a:uint;
			var hits:int;
			var w:int;
			var h:int;
			if (!bd || !pal || !(pal.colors is Array) || !(pal.replacements is Array))
			{
				return 0;
			};
			colors = pal.colors as Array;
			reps = pal.replacements as Array;
			map = {};
			i = 0;
			while (i < colors.length && i < reps.length)
			{
				src = uint(colors[i]);
				dst = uint(reps[i]);
				srcRgb = src & 0x00FFFFFF;
				if (srcRgb != (dst & 0x00FFFFFF))
				{
					map[srcRgb] = dst;
				};
				i++;
			};
			hits = 0;
			w = bd.width;
			h = bd.height;
			y = 0;
			while (y < h)
			{
				x = 0;
				while (x < w)
				{
					px = bd.getPixel32(x, y);
					a = (px >> 24) & 0xFF;
					if (a > 0)
					{
						rgb = px & 0x00FFFFFF;
						if (map[rgb] != null)
						{
							dst = uint(map[rgb]);
							if (((dst >> 24) & 0xFF) != 0)
							{
								bd.setPixel32(x, y, dst);
							}
							else
							{
								bd.setPixel32(x, y, (a << 24) | (dst & 0x00FFFFFF));
							};
							hits++;
						};
					};
					x++;
				};
				y++;
			};
			return hits;
		}

		private static function bakeFiltersOntoBd(bd:BitmapData, filters:Array):Boolean
		{
			var bmp:Bitmap;
			var wrap:Sprite;
			var out:BitmapData;
			if (!bd || !filters || filters.length < 1)
			{
				return false;
			};
			bmp = new Bitmap(bd);
			wrap = new Sprite();
			wrap.addChild(bmp);
			wrap.filters = filters;
			out = new BitmapData(bd.width, bd.height, true, 0);
			try
			{
				out.draw(wrap);
				bd.copyPixels(out, out.rect, new Point(0, 0));
			}
			catch (err:*)
			{
				try
				{
					out.dispose();
				}
				catch (d0:*)
				{
				};
				return false;
			};
			try
			{
				out.dispose();
			}
			catch (d1:*)
			{
			};
			return true;
		}

		private static function trophyFile(packId:String):File
		{
			var path:String;
			var folder:File;
			var assets:File;
			try
			{
				path = RealExpansionsMod.packFolderPath(packId);
				if (!path)
				{
					return null;
				};
				folder = new File(path);
				assets = ExpansionCssSidecars.writableFile(folder.resolvePath("assets")) || folder.resolvePath("assets");
				if (!assets.exists)
				{
					assets.createDirectory();
				};
				return ExpansionCssSidecars.writableFile(assets.resolvePath("trophy.png")) || assets.resolvePath("trophy.png");
			}
			catch (err:*)
			{
			};
			return null;
		}

		private static function writePng(file:File, bd:BitmapData):Boolean
		{
			var bytes:ByteArray;
			var stream:FileStream;
			var enc:Class;
			if (!file || !bd)
			{
				return false;
			};
			try
			{
				enc = EngineRefs.cls("com.adobe.images.PNGEncoder") as Class;
				if (!enc)
				{
					return false;
				};
				bytes = enc["encode"](bd) as ByteArray;
				if (!bytes)
				{
					return false;
				};
				stream = new FileStream();
				stream.open(file, FileMode.WRITE);
				stream.writeBytes(bytes);
				stream.close();
				return true;
			}
			catch (err:*)
			{
				GameLog.write("[real_expansions] trophy png fail " + err);
			};
			return false;
		}
	}
}
