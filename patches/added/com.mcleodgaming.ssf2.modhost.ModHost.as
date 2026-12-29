package com.mcleodgaming.ssf2.modhost
{
   import com.masterwex.ane.upscaler.Upscaler;
   import com.masterwex.ane.mesh3d.Mesh3DRenderer;
   import com.mcleodgaming.ssf2.*;
   import com.mcleodgaming.ssf2.controllers.*;
   import com.mcleodgaming.ssf2.engine.*;
   import com.mcleodgaming.ssf2.enums.*;
   import com.mcleodgaming.ssf2.modes.*;
   import com.mcleodgaming.ssf2.platforms.*;
   import com.mcleodgaming.ssf2.modapi.*;
   import com.mcleodgaming.ssf2.net.*;
   import com.mcleodgaming.ssf2.util.*;
   import flash.display.*;
   import flash.events.*;
   import flash.filesystem.*;
   import flash.net.URLRequest;
   import flash.system.*;
   import flash.utils.ByteArray;
   import flash.utils.Timer;
   import flash.utils.getDefinitionByName;
   import flash.utils.getQualifiedClassName;

   public class ModHost
   {
      
      public static const VERSION_MAJOR:int = 1;
      
      public static const VERSION_MINOR:int = 1;
      
      public static const VERSION_REVISION:int = 0;
      
      public static const HOST_ABI:String = "1.1";
      
      /** Palette Maker sets this to player 1 so another fighter reads that pad. Menus still use IsDown. */
      public static var mirrorInput:* = null;
      
      private static var m_booted:Boolean = false;
      
      private static var m_mods:Object = {};
      
      private static var m_modOrder:Array = [];
      
      private static var m_bootInstances:Object = {};
      
      private static var m_matchInstances:Object = {};
      
      private static var m_classReplacements:Object = {};
      
      private static var m_patches:Object = {};
      
      private static var m_hookListeners:Object = {};
      
      private static var m_eventBridge:EventDispatcher = new EventDispatcher();
      
      private static var m_keyListeners:Array = [];
      
      private static var m_pendingSwfLoads:int = 0;
      
      private static var m_bootModsReady:Boolean = false;
      
      private static var m_gameLogAbs:String = "";
      
      public static var pendingStageOverride:String = "";
      
      private static var m_activateJobsStarted:Boolean = false;
      
      private static var m_bootReadyCallbacks:Array = null;
      
      private static var m_loaders:Object = {};
      
      /** loadBytes does not keep the buffer. Dropping it stalls that mod forever. */
      private static var m_loadBytes:Object = {};
      
      private static var m_modSwfQueue:Array = [];
      
      private static var m_modSwfActiveCount:int = 0;
      
      private static const MAX_CONCURRENT_SWF:int = 4;
      
      private static var m_swfWatch:Timer = null;
      
      private static var m_swfWatchId:String = "";
      
      private static var m_swfWatchTicks:int = 0;
      
      private static var m_domains:Array = [];
      
      private static var s_defCache:Object = {};
      
      private static var s_defCacheDomainCount:int = -1;
      
      private static const DEF_MISS:Object = {};
      
      private static var m_matchModOrder:Array = [];
      
      private static var m_rulesets:Object = {};
      
      private static var m_sessionFlags:Object = {};
      
      private static var m_inputBlocked:Boolean = false;
      
      private static var m_saveExt:Object = {};
      
      private static var m_playerExt:Object = {};
      
      private static const UI_INST_DEBUG:Boolean = false;

      /** folderPath -> enabled (from info.json). Avoids re-reading JSON for every pack on boot/CSS. */
      private static var s_folderInfoEnabledCache:Object = {};

      /** Memoized String->Boolean results for hot per-frame palette.shouldCombineFormPalette door calls. */
      private static var s_combineFormPaletteCache:Object = {};
      
      public function ModHost()
      {
         super();
      }

      public static function clearFolderInfoEnabledCache() : void
      {
         s_folderInfoEnabledCache = {};
      }
      
      public static function getAPIVersion() : String
      {
         return VERSION_MAJOR + "." + VERSION_MINOR + "." + VERSION_REVISION;
      }
      
      public static function getHostABI() : String
      {
         return HOST_ABI;
      }
      
      public static function isBooted() : Boolean
      {
         return m_booted;
      }
      
      public static function areBootModsReady() : Boolean
      {
         return m_bootModsReady;
      }
      
      public static function whenBootModsReady(param1:Function) : void
      {
         if(m_bootModsReady)
         {
            if(param1 != null)
            {
               param1();
            }
            return;
         }
         if(m_bootReadyCallbacks == null)
         {
            m_bootReadyCallbacks = [];
         }
         if(param1 != null)
         {
            m_bootReadyCallbacks.push(param1);
         }
      }
      
      private static function maybeFireBootModsReady() : void
      {
         var detail:String = null;
         detail = null;
         detail = null;
         var cbs:Array = null;
         var i:int = 0;
         if(m_bootModsReady)
         {
            return;
         }
         if(!m_activateJobsStarted)
         {
            return;
         }
         if(m_pendingSwfLoads > 0)
         {
            return;
         }
         m_bootModsReady = true;
         cbs = m_bootReadyCallbacks;
         m_bootReadyCallbacks = null;
         GameLog.write("[ModHost] boot mods ready");
         if(!cbs)
         {
            return;
         }
         i = 0;
         while(i < cbs.length)
         {
            try
            {
               if(cbs[i] != null)
               {
                  cbs[i]();
               }
            }
            catch(cbErr:*)
            {
               detail = "";
               try
               {
                  detail = cbErr.message;
               }
               catch(msgErr:*)
               {
               }
               try
               {
                  if(cbErr.getStackTrace != null)
                  {
                     detail += " " + cbErr.getStackTrace();
                  }
               }
               catch(stackErr:*)
               {
               }
               GameLog.write("[ModHost] boot ready callback: " + cbErr + " " + detail);
            }
            i++;
         }
      }
      
      public static function getDefinition(param1:String) : *
      {
         if(!param1 || param1.indexOf("com.mcleodgaming.ssf2.") != 0)
         {
            return null;
         }
         if(s_defCacheDomainCount != m_domains.length)
         {
            s_defCache = {};
            s_defCacheDomainCount = m_domains.length;
         }
         var cached:* = s_defCache[param1];
         if(cached === DEF_MISS)
         {
            return null;
         }
         if(cached !== undefined)
         {
            return cached;
         }
         var _loc2_:int = 0;
         var _loc3_:ApplicationDomain = null;
         var _loc4_:* = undefined;
         var cur:ApplicationDomain = ApplicationDomain.currentDomain;
         if(Boolean(cur) && cur.hasDefinition(param1))
         {
            _loc4_ = cur.getDefinition(param1);
            if(Boolean(_loc4_))
            {
               s_defCache[param1] = _loc4_;
               return _loc4_;
            }
         }
         _loc2_ = 0;
         while(_loc2_ < m_domains.length)
         {
            _loc3_ = m_domains[_loc2_] as ApplicationDomain;
            if(Boolean(_loc3_) && _loc3_.hasDefinition(param1))
            {
               _loc4_ = _loc3_.getDefinition(param1);
               s_defCache[param1] = _loc4_;
               return _loc4_;
            }
            _loc2_++;
         }
         s_defCache[param1] = DEF_MISS;
         return null;
      }

      public static function readText(modId:String, relative:String) : String
      {
         var file:File = fileInMod(modId, relative);
         var stream:FileStream;
         var text:String;
         if(!file || !file.exists)
         {
            return null;
         }
         stream = new FileStream();
         try
         {
            stream.open(file, FileMode.READ);
            text = stream.readUTFBytes(stream.bytesAvailable);
            stream.close();
            return text;
         }
         catch(err:*)
         {
            return null;
         }
      }

      public static function writeText(modId:String, relative:String, text:String) : Boolean
      {
         var file:File = fileInMod(modId, relative);
         var stream:FileStream;
         if(!file)
         {
            return false;
         }
         stream = new FileStream();
         try
         {
            if(file.parent && !file.parent.exists)
            {
               file.parent.createDirectory();
            }
            stream.open(file, FileMode.WRITE);
            stream.writeUTFBytes(text == null ? "" : text);
            stream.close();
            return true;
         }
         catch(err:*)
         {
            return false;
         }
      }

      private static function swfRefused(bytes:ByteArray) : Boolean
      {
         var text:String;
         var names:Array = ["URLLoader","URLRequest","URLStream","navigateToURL","Socket","ExternalInterface","FileReference","getDefinitionByName","ApplicationDomain","loadBytes","FileStream","FileMode","flash.filesystem","fromCharCode"];
         var i:int = 0;
         var kind:String;
         if(!bytes || bytes.length < 3)
         {
            return true;
         }
         bytes.position = 0;
         kind = bytes.readUTFBytes(3);
         if(kind != "FWS" && kind != "CWS")
         {
            return true;
         }
         if(kind == "CWS")
         {
            var body:ByteArray = new ByteArray();
            bytes.position = 8;
            bytes.readBytes(body);
            try
            {
               body.uncompress();
            }
            catch(zipErr:*)
            {
               return true;
            }
            text = body.readUTFBytes(body.length);
         }
         else
         {
            bytes.position = 0;
            text = bytes.readUTFBytes(bytes.length);
         }
         bytes.position = 0;
         while(i < names.length)
         {
            if(text.indexOf(String(names[i])) >= 0)
            {
               return true;
            }
            i++;
         }
         return false;
      }

      private static function fileInMod(modId:String, relative:String) : File
      {
         var info:ModInfo = getModInfo(modId);
         var root:File;
         var file:File;
         var rel:String;
         if(!info || !info.folderPath || !relative)
         {
            return null;
         }
         rel = relative.split("\\").join("/");
         if(rel.indexOf("..") >= 0 || rel.indexOf(":") >= 0 || rel.charAt(0) == "/")
         {
            return null;
         }
         root = new File(info.folderPath);
         file = root.resolvePath(rel);
         if(file.nativePath.indexOf(root.nativePath) != 0)
         {
            return null;
         }
         return file;
      }
      
      public static function boot() : void
      {
         if(m_booted)
         {
            return;
         }
         GameLog.write("[ModHost] boot() ABI " + getAPIVersion());
         Upscaler.initialize();
         var m3dOk:Boolean = Mesh3DRenderer.initialize();
         GameLog.write("[Mesh3D] init ok=" + m3dOk + (m3dOk ? "" : (" err=" + Mesh3DRenderer.getLastError())));
         try { (getDefinitionByName("com.mcleodgaming.ssf2.modhost.DxgiCompositorHost") as Class)["boot"](); } catch (eDx:*) {}
         ensureModsOption();
         hydrateSaveExtFromDisk();
         discoverMods();
         activateEnabledMods();
         m_booted = true;
         GameLog.write("[ModHost] boot complete — mods=" + m_modOrder.length);
      }
      
      public static function matchInit(param1:StageData) : void
      {
         var _loc2_:int = 0;
         var _loc3_:String = null;
         var _loc4_:ModInfo = null;
         var _loc5_:* = undefined;
         try
         {
            if(Boolean(Main.Root))
            {
               var s3dTries:int = 0;
               var s3dSd:StageData = param1;
               var s3dOnTick:Function = function(ev:Event):void
               {
                  s3dTries++;
                  var arr:Array = [s3dSd.StageParentRef, s3dSd.StageRef, s3dSd.StageBG];
                  var found:Boolean = false;
                  var k:int = 0;
                  for(k = 0; k < arr.length; k++)
                  {
                     var sr:* = arr[k];
                     if(!sr) continue;
                     var cands:Array = [sr, sr.parent];
                     var ci:int = 0;
                     for(ci = 0; ci < cands.length; ci++)
                     {
                        var cand:* = cands[ci];
                        if(Boolean(cand) && (cand.hasOwnProperty("onMesh3DReady") || cand.hasOwnProperty("onStage3DReady")))
                        {
                           var cbName:String = cand.hasOwnProperty("onMesh3DReady") ? "onMesh3DReady" : "onStage3DReady";
                           if(cand[cbName] is Function)
                           {
                              cand["__mesh3d"] = Mesh3DRenderer;
                              cand["__mesh3dLog"] = GameLog.write;
                              cand["__mesh3dStageData"] = s3dSd;
                              cand["__mesh3dOverlayRoot"] = Main.Root;
                              cand["__mesh3dHudRoot"] = s3dSd.HudForegroundRef;
                              m_activeMesh3dCand = cand;
                              cand["__mesh3dSetStudioCollision"] = function(customActive:Boolean, solids:Array, plats:Array, ledges:Array, activeBuiltIn:Array):void
                              {
                                 try
                                 {
                                    if(!s3dSd || !s3dSd.StageRef) return;
                                    var i:int = 0;
                                    var mc:MovieClip = null;
                                    // 1. Terrains (solid blocks)
                                    var ts:Vector.<Platform> = s3dSd.Terrains;
                                    for(i = ts.length - 1; i >= 0; i--)
                                    {
                                       mc = ts[i].Container;
                                       if(mc && mc.hasOwnProperty("__studioCustom") && mc.__studioCustom)
                                       {
                                          if(mc.parent) mc.parent.removeChild(mc);
                                          ts.splice(i, 1);
                                       }
                                       else if(mc)
                                       {
                                          if(!mc.hasOwnProperty("__studioOrigY")) mc.__studioOrigY = mc.y;
                                          mc.y = customActive ? 30000 : Number(mc.__studioOrigY);
                                       }
                                    }
                                    if(customActive && solids)
                                    {
                                       for(i = 0; i < solids.length; i++)
                                       {
                                          var sb:Object = solids[i];
                                          var sx0:Number = Math.min(Number(sb.x0), Number(sb.x1));
                                          var sy0:Number = Math.min(Number(sb.y0), Number(sb.y1));
                                          var sw:Number = Math.max(16, Math.abs(Number(sb.x1) - Number(sb.x0)));
                                          var sh:Number = Math.max(16, Math.abs(Number(sb.y1) - Number(sb.y0)));
                                          var smc:MovieClip = new MovieClip();
                                          smc.__studioCustom = true;
                                          smc.type = "terrain";
                                          smc.x = sx0;
                                          smc.y = sy0;
                                          smc.graphics.beginFill(0xFFFFFF, 1);
                                          smc.graphics.drawRect(0, 0, sw, sh);
                                          smc.graphics.endFill();
                                          smc.visible = false;
                                          s3dSd.StageRef.addChild(smc);
                                          ts.push(new Platform(smc, s3dSd, "ground", true));
                                       }
                                    }
                                    // 2. Soft Platforms
                                    var ps:Vector.<Platform> = s3dSd.Platforms;
                                    for(i = ps.length - 1; i >= 0; i--)
                                    {
                                       mc = ps[i].Container;
                                       if(mc && mc.hasOwnProperty("__studioCustom") && mc.__studioCustom)
                                       {
                                          if(mc.parent) mc.parent.removeChild(mc);
                                          ps.splice(i, 1);
                                       }
                                       else if(mc)
                                       {
                                          if(!mc.hasOwnProperty("__studioOrigX")) mc.__studioOrigX = mc.x;
                                          if(!mc.hasOwnProperty("__studioOrigY")) mc.__studioOrigY = mc.y;
                                          if(customActive)
                                          {
                                             mc.y = 30000;
                                          }
                                          else
                                          {
                                             var gIdx:int = mc.hasOwnProperty("glbPlatIdx") ? int(mc.glbPlatIdx) : -1;
                                             var isOn:Boolean = false;
                                             if(activeBuiltIn)
                                             {
                                                for(var ai:int = 0; ai < activeBuiltIn.length; ai++)
                                                {
                                                   if(int(activeBuiltIn[ai]) == gIdx) { isOn = true; break; }
                                                }
                                             }
                                             mc.x = Number(mc.__studioOrigX);
                                             mc.y = isOn ? Number(mc.__studioOrigY) : 30000;
                                          }
                                       }
                                    }
                                    if(customActive && plats)
                                    {
                                       for(i = 0; i < plats.length; i++)
                                       {
                                          var pb:Object = plats[i];
                                          var px0:Number = Math.min(Number(pb.x0), Number(pb.x1));
                                          var py0:Number = Math.min(Number(pb.y0), Number(pb.y1));
                                          var pw:Number = Math.max(16, Math.abs(Number(pb.x1) - Number(pb.x0)));
                                          var pmc:MovieClip = new MovieClip();
                                          pmc.__studioCustom = true;
                                          pmc.type = "platform";
                                          pmc.x = px0;
                                          pmc.y = py0;
                                          pmc.graphics.beginFill(0xFFFFFF, 1);
                                          pmc.graphics.drawRect(0, 0, pw, 12);
                                          pmc.graphics.endFill();
                                          pmc.visible = false;
                                          s3dSd.StageRef.addChild(pmc);
                                          ps.push(new Platform(pmc, s3dSd, "ground", true));
                                       }
                                    }
                                    // 3. Ledges
                                    var lsL:Vector.<MovieClip> = s3dSd.getLedges_L();
                                    var lsR:Vector.<MovieClip> = s3dSd.getLedges_R();
                                    var lVecs:Array = [lsL, lsR];
                                    for(var vi:int = 0; vi < 2; vi++)
                                    {
                                       var lv:Vector.<MovieClip> = lVecs[vi];
                                       if(!lv) continue;
                                       for(i = lv.length - 1; i >= 0; i--)
                                       {
                                          mc = lv[i];
                                          if(mc && mc.hasOwnProperty("__studioCustom") && mc.__studioCustom)
                                          {
                                             if(mc.parent) mc.parent.removeChild(mc);
                                             lv.splice(i, 1);
                                          }
                                          else if(mc)
                                          {
                                             if(!mc.hasOwnProperty("__studioOrigY")) mc.__studioOrigY = mc.y;
                                             mc.y = customActive ? 30000 : Number(mc.__studioOrigY);
                                          }
                                       }
                                    }
                                    if(customActive && ledges)
                                    {
                                       var tplHitBoxAnimL:* = (lsL && lsL.length > 0 && lsL[0] && lsL[0].hasOwnProperty("hitBoxAnim")) ? lsL[0].hitBoxAnim : null;
                                       var tplHitBoxAnimR:* = (lsR && lsR.length > 0 && lsR[0] && lsR[0].hasOwnProperty("hitBoxAnim")) ? lsR[0].hitBoxAnim : null;
                                       for(i = 0; i < ledges.length; i++)
                                       {
                                          var lg:Object = ledges[i];
                                          var hba:* = lg.right ? (tplHitBoxAnimR ? tplHitBoxAnimR : tplHitBoxAnimL) : (tplHitBoxAnimL ? tplHitBoxAnimL : tplHitBoxAnimR);
                                          if(!hba) continue;
                                          var lmc:MovieClip = new MovieClip();
                                          lmc.__studioCustom = true;
                                          lmc.type = lg.right ? "r_ledge" : "l_ledge";
                                          lmc.hitBoxAnim = hba;
                                          lmc.x = Number(lg.x);
                                          lmc.y = Number(lg.y) + 4;
                                          lmc.graphics.beginFill(0xFFFFFF, 1);
                                          lmc.graphics.drawRect(-6, -4, 12, 12);
                                          lmc.graphics.endFill();
                                          lmc.visible = false;
                                          s3dSd.StageRef.addChild(lmc);
                                          if(lg.right && lsR) lsR.push(lmc);
                                          else if(!lg.right && lsL) lsL.push(lmc);
                                       }
                                    }
                                 }
                                 catch(eCol:*)
                                 {
                                    GameLog.write("[Mesh3D] setStudioCollision err: " + eCol);
                                 }
                              };
                              cand["__mesh3dSetPolyCollision"] = function(solids:Array, plats:Array, ledges:Array, terrainBmp:BitmapData = null, terrainX:Number = -320, terrainY:Number = -220, boundsObj:Object = null):void
                              {
                                 try
                                 {
                                    if(!s3dSd || !s3dSd.StageRef) return;
                                    var i:int = 0;
                                    var mc:MovieClip = null;
                                    var ts:Vector.<Platform> = s3dSd.Terrains;
                                    for(i = ts.length - 1; i >= 0; i--)
                                    {
                                       mc = ts[i].Container;
                                       if(mc && mc.hasOwnProperty("__studioCustom") && mc.__studioCustom)
                                       {
                                          if(mc.parent) mc.parent.removeChild(mc);
                                          ts.splice(i, 1);
                                       }
                                       else if(mc)
                                       {
                                          if(!mc.hasOwnProperty("__studioOrigY")) mc.__studioOrigY = mc.y;
                                          mc.y = 30000;
                                       }
                                    }
                                    var ps:Vector.<Platform> = s3dSd.Platforms;
                                    for(i = ps.length - 1; i >= 0; i--)
                                    {
                                       mc = ps[i].Container;
                                       if(mc && mc.hasOwnProperty("__studioCustom") && mc.__studioCustom)
                                       {
                                          if(mc.parent) mc.parent.removeChild(mc);
                                          ps.splice(i, 1);
                                       }
                                       else if(mc)
                                       {
                                          if(!mc.hasOwnProperty("__studioOrigY")) mc.__studioOrigY = mc.y;
                                          mc.y = 30000;
                                       }
                                    }
                                    var drawPolyShape:Function = function(g:Graphics, pts:Array):void
                                    {
                                       if(!pts || pts.length < 3) return;
                                       g.beginFill(0xFFFFFF, 1);
                                       g.moveTo(Number(pts[0].x), Number(pts[0].y));
                                       for(var pi:int = 1; pi < pts.length; pi++)
                                       {
                                          g.lineTo(Number(pts[pi].x), Number(pts[pi].y));
                                       }
                                       g.lineTo(Number(pts[0].x), Number(pts[0].y));
                                       g.endFill();
                                    };
                                    // Each solid gets its own Platform so moving solid blocks work live too!
                                    if(terrainBmp != null)
                                    {
                                       var bmc:MovieClip = new MovieClip();
                                       bmc.__studioCustom = true;
                                       bmc.type = "terrain";
                                       var bgnd:MovieClip = new MovieClip();
                                       var tb:Bitmap = new Bitmap(terrainBmp);
                                       tb.x = terrainX; tb.y = terrainY;
                                       bgnd.addChild(tb);
                                       bmc.ground = bgnd; bmc.addChild(bgnd); bmc.visible = false;
                                       s3dSd.StageRef.addChild(bmc);
                                       ts.push(new Platform(bmc, s3dSd, "ground", false));
                                    }
                                    if(solids)
                                    {
                                       for(i = 0; i < solids.length; i++)
                                       {
                                          var ptsS:Array = solids[i].pts as Array;
                                          if(!ptsS || ptsS.length < 3) continue;
                                          var smc:MovieClip = new MovieClip();
                                          smc.__studioCustom = true;
                                          smc.__sbShapeId = (solids[i].shapeId !== undefined) ? int(solids[i].shapeId) : -1;
                                          smc.type = "terrain";
                                          var gnd:MovieClip = new MovieClip();
                                          drawPolyShape(gnd.graphics, ptsS);
                                          smc.ground = gnd; smc.addChild(gnd); smc.visible = false;
                                          s3dSd.StageRef.addChild(smc);
                                          if(Boolean(solids[i].moving))
                                          {
                                             var smp:MovingPlatform = new MovingPlatform(smc, s3dSd, "ground");
                                             smp.conserve_horizontal_momentum = true;
                                             smp.conserve_upward_momentum = true;
                                             s3dSd.MovingPlatforms.push(smp);
                                             ts.push(smp);
                                          }
                                          else
                                          {
                                             ts.push(new Platform(smc, s3dSd, "ground", false));
                                          }
                                       }
                                    }
                                    if(plats)
                                    {
                                       for(i = 0; i < plats.length; i++)
                                       {
                                          var ptsP:Array = plats[i].pts as Array;
                                          if(!ptsP || ptsP.length < 3) continue;
                                          var pmc:MovieClip = new MovieClip();
                                          pmc.__studioCustom = true;
                                          pmc.__sbShapeId = (plats[i].shapeId !== undefined) ? int(plats[i].shapeId) : -1;
                                          pmc.type = "platform";
                                          var pgnd:MovieClip = new MovieClip();
                                          drawPolyShape(pgnd.graphics, ptsP);
                                          pmc.ground = pgnd; pmc.addChild(pgnd); pmc.visible = false;
                                          s3dSd.StageRef.addChild(pmc);
                                          if(Boolean(plats[i].moving))
                                          {
                                             var pmp:MovingPlatform = new MovingPlatform(pmc, s3dSd, "ground");
                                             pmp.conserve_horizontal_momentum = true;
                                             pmp.conserve_upward_momentum = true;
                                             s3dSd.MovingPlatforms.push(pmp);
                                             ps.push(pmp);
                                          }
                                          else
                                          {
                                             ps.push(new Platform(pmc, s3dSd, "ground", false));
                                          }
                                       }
                                    }
                                    // Apply custom Camera / Death / SmashBall / Item bounds
                                    if(boundsObj)
                                    {
                                       var applyRect:Function = function(clipName:String, r:Object):void
                                       {
                                          if(!r || !s3dSd.StageRef || !s3dSd.StageRef[clipName]) return;
                                          var bmc2:MovieClip = s3dSd.StageRef[clipName] as MovieClip;
                                          if(!bmc2) return;
                                          bmc2.graphics.clear();
                                          bmc2.graphics.beginFill(0xFFFFFF, 0);
                                          bmc2.graphics.drawRect(0, 0, Math.max(64, Number(r.w)), Math.max(16, Number(r.h)));
                                          bmc2.graphics.endFill();
                                          bmc2.x = Number(r.x);
                                          bmc2.y = Number(r.y);
                                       };
                                       applyRect("camBoundary", boundsObj.camBounds);
                                       applyRect("deathBoundary", boundsObj.deathBounds);
                                       applyRect("smashBallBoundary", boundsObj.smashBallBounds);
                                    }
                                    // Ledges with inherited hitBoxAnim
                                    var lsL:Vector.<MovieClip> = s3dSd.getLedges_L();
                                    var lsR:Vector.<MovieClip> = s3dSd.getLedges_R();
                                    var lVecs:Array = [lsL, lsR];
                                    for(var vi:int = 0; vi < 2; vi++)
                                    {
                                       var lv:Vector.<MovieClip> = lVecs[vi];
                                       if(!lv) continue;
                                       for(i = lv.length - 1; i >= 0; i--)
                                       {
                                          mc = lv[i];
                                          if(mc && mc.hasOwnProperty("__studioCustom") && mc.__studioCustom)
                                          {
                                             if(mc.parent) mc.parent.removeChild(mc);
                                             lv.splice(i, 1);
                                          }
                                          else if(mc)
                                          {
                                             if(!mc.hasOwnProperty("__studioOrigY")) mc.__studioOrigY = mc.y;
                                             mc.y = 30000;
                                          }
                                       }
                                    }
                                    if(ledges)
                                    {
                                       var tplL:* = (lsL && lsL.length > 0 && lsL[0] && lsL[0].hasOwnProperty("hitBoxAnim")) ? lsL[0].hitBoxAnim : null;
                                       var tplR:* = (lsR && lsR.length > 0 && lsR[0] && lsR[0].hasOwnProperty("hitBoxAnim")) ? lsR[0].hitBoxAnim : null;
                                       for(i = 0; i < ledges.length; i++)
                                       {
                                          var lg:Object = ledges[i];
                                          var hba:* = lg.right ? (tplR ? tplR : tplL) : (tplL ? tplL : tplR);
                                          if(!hba) continue;
                                          var lmc:MovieClip = new MovieClip();
                                          lmc.__studioCustom = true;
                                          lmc.type = lg.right ? "r_ledge" : "l_ledge";
                                          lmc.hitBoxAnim = hba;
                                          lmc.x = Number(lg.x);
                                          lmc.y = Number(lg.y) + 4;
                                          lmc.graphics.beginFill(0xFFFFFF, 1);
                                          lmc.graphics.drawRect(-6, -4, 12, 12);
                                          lmc.graphics.endFill();
                                          lmc.visible = false;
                                          s3dSd.StageRef.addChild(lmc);
                                          if(lg.right && lsR) lsR.push(lmc);
                                          else if(!lg.right && lsL) lsL.push(lmc);
                                       }
                                    }
                                    // Rebuild WarningBounds dynamically so CPUs recover cleanly on ALL Stage Builder sizes!
                                    try
                                    {
                                       var sL:Number = 1e9; var sR:Number = -1e9; var fY:Number = 62;
                                       if(ledges && ledges.length >= 2)
                                       {
                                          for(var liW:int = 0; liW < ledges.length; liW++)
                                          {
                                             var lwx:Number = Number(ledges[liW].x);
                                             var lwy:Number = Number(ledges[liW].y);
                                             if(lwx < sL) sL = lwx; if(lwx > sR) sR = lwx;
                                             if(lwy > fY) fY = lwy;
                                          }
                                       }
                                       else if(solids && solids.length > 0)
                                       {
                                          for(var siW:int = 0; siW < solids.length; siW++)
                                          {
                                             var ptsW:Array = solids[siW].pts as Array;
                                             for(var piW:int = 0; ptsW && piW < ptsW.length; piW++)
                                             {
                                                var pwx:Number = Number(ptsW[piW].x);
                                                var pwy:Number = Number(ptsW[piW].y);
                                                if(pwx < sL) sL = pwx; if(pwx > sR) sR = pwx;
                                                if(pwy < fY) fY = pwy;
                                             }
                                          }
                                       }
                                       if(sL < sR && sR - sL >= 40)
                                       {
                                          var wbUL:Vector.<BitmapCollisionBoundary> = s3dSd.getWarningBounds_UL();
                                          var wbUR:Vector.<BitmapCollisionBoundary> = s3dSd.getWarningBounds_UR();
                                          var wbLL:Vector.<BitmapCollisionBoundary> = s3dSd.getWarningBounds_LL();
                                          var wbLR:Vector.<BitmapCollisionBoundary> = s3dSd.getWarningBounds_LR();
                                          var clearWb:Function = function(vec:Vector.<BitmapCollisionBoundary>):void {
                                             if(!vec) return;
                                             while(vec.length > 0) {
                                                var b0:BitmapCollisionBoundary = vec.pop();
                                                if(b0 && b0.Container && b0.Container.parent) b0.Container.parent.removeChild(b0.Container);
                                             }
                                          };
                                          clearWb(wbUL); clearWb(wbUR); clearWb(wbLL); clearWb(wbLR);
                                          var dbW:Object = (boundsObj && boundsObj.deathBounds) ? boundsObj.deathBounds : {x: sL - 500, y: fY - 500, w: (sR - sL) + 1000, h: 900};
                                          var dL:Number = Math.min(Number(dbW.x) - 500, sL - 800);
                                          var dR:Number = Math.max(Number(dbW.x) + Number(dbW.w) + 500, sR + 800);
                                          var dT:Number = Math.min(Number(dbW.y) - 500, fY - 800);
                                          var dB:Number = Math.max(Number(dbW.y) + Number(dbW.h) + 500, fY + 800);
                                          var addWb:Function = function(vec:Vector.<BitmapCollisionBoundary>, t:String, x0:Number, y0:Number, x1:Number, y1:Number):void {
                                             if(!vec) return;
                                             var wm:MovieClip = new MovieClip();
                                             wm.__studioCustom = true; wm.type = t; wm.x = x0; wm.y = y0; wm.visible = false;
                                             wm.graphics.beginFill(0xFF8800, 1);
                                             wm.graphics.drawRect(0, 0, Math.max(32, x1 - x0), Math.max(32, y1 - y0));
                                             wm.graphics.endFill();
                                             s3dSd.StageRef.addChild(wm);
                                             vec.push(new BitmapCollisionBoundary(wm, s3dSd, "ground", true));
                                          };
                                          var midW:Number = (sL + sR) * 0.5;
                                          var splitW:Number = fY - 10;
                                          var underW:Number = fY + 52;
                                          addWb(wbUL, "l_bound_upper", dL, dT, sL - 2, splitW);
                                          addWb(wbUR, "r_bound_upper", sR + 2, dT, dR, splitW);
                                          addWb(wbLL, "l_bound_lower", dL, splitW, sL - 2, dB);
                                          addWb(wbLR, "r_bound_lower", sR + 2, splitW, dR, dB);
                                          addWb(wbLR, "r_bound_lower", sL - 2, underW, midW, dB);
                                          addWb(wbLL, "l_bound_lower", midW, underW, sR + 2, dB);
                                       }
                                    }
                                    catch(eWb:*) {}
                                 }
                                 catch(ePoly:*)
                                 {
                                    GameLog.write("[Mesh3D] setPolyCollision err: " + ePoly);
                                 }
                              };
                              cand["__mesh3dSaveTargetRecord"] = function(stageId:String, frames:int):Boolean
                              {
                                 try
                                 {
                                    if(!stageId || frames <= 0) return false;
                                    var key:String = "sbtt_" + stageId;
                                    var charId:String = "mario";
                                    if(s3dSd && s3dSd.GameRef && s3dSd.GameRef.PlayerSettings && s3dSd.GameRef.PlayerSettings.length > 0 && s3dSd.GameRef.PlayerSettings[0])
                                    {
                                       charId = String(s3dSd.GameRef.PlayerSettings[0].character || "mario");
                                    }
                                    var oldRec:Object = SaveData.getTargetTestData(key, charId);
                                    if(!oldRec || oldRec.score <= 0 || frames < int(oldRec.score))
                                    {
                                       SaveData.setTargetTestData(key, charId, { "score": frames, "score_fps": 30 });
                                       SaveData.saveGame();
                                       return true;
                                    }
                                 }
                                 catch(eRec:*) {}
                                 return false;
                              };
                              cand["__mesh3dFinishTargetTest"] = function(success:Boolean, stageId:String, frames:int):void
                              {
                                 try
                                 {
                                    if(!s3dSd) return;
                                    var isRec:Boolean = false;
                                    if(success)
                                    {
                                       var scoreFrames:int = (s3dSd.ElapsedPlayableFrames > 0) ? int(s3dSd.ElapsedPlayableFrames) : int(frames);
                                       if(scoreFrames <= 0) scoreFrames = 1;
                                       try
                                       {
                                          if(cand.hasOwnProperty("__mesh3dSaveTargetRecord") && cand["__mesh3dSaveTargetRecord"] is Function)
                                          {
                                             isRec = Boolean(cand["__mesh3dSaveTargetRecord"](stageId, scoreFrames));
                                          }
                                       }
                                       catch(eRec2:*) {}
                                    }
                                    s3dSd.prepareEndGameCustom({ "success": success, "record": isRec, "exit": true, "immediate": false, "slowMo": false, "silent": false });
                                 }
                                 catch(eFin:*) { GameLog.write("[TargetTest] finish err: " + eFin); }
                              };
                              cand["__mesh3dEndTargetTest"] = function():void
                              {
                                 try
                                 {
                                    var retMenu:* = m_sbTargetReturnMenu;
                                    m_sbTargetReturnMenu = null;
                                    if(GameController.endMatch is Function) GameController.endMatch();
                                    if(retMenu)
                                    {
                                       try { MenuController.disposeAllMenus(); } catch(eD:*) {}
                                       try { retMenu.show(); } catch(eS:*) {}
                                    }
                                 }
                                 catch(eEnd:*) {}
                              };
                              cand["__mesh3dSpawnVanillaTargets"] = function(tList:Array, targetStyle:String = "targettest", stageIdForFinish:String = ""):Object
                              {
                                 var out:Array = [];
                                 var hud:MovieClip = null;
                                 var vanillaTargetsOk:Boolean = false;
                                 var vanillaHudOk:Boolean = false;
                                 try
                                 {
                                    if(!s3dSd || !tList || tList.length == 0) return { targets: out, hud: null, vanillaTargets: false, vanillaHud: false };
                                    var styleLinkMap:Object = {
                                       "targettest": "targettest_fla.Target5MC_17",
                                       "targettest2": "targettest2_fla.Target5MC_15",
                                       "targettest3": "targettest3_fla.Target_5_19",
                                       "targettest_mario": "targettest_mario_fla.TargetMC_15",
                                       "targettest_luigi": "targettest_luigi_fla.TargetMC_17",
                                       "targettest_link": "targettest_link_fla.TargetMC_13",
                                       "targettest_zelda": "targettest_zelda_fla.TargetMC_20",
                                       "targettest_sheik": "targettest_sheik_fla.TargetMC_18",
                                       "targettest_pikachu": "targettest_pikachu_fla.TargetMC_15",
                                       "targettest_jigglypuff": "targettest_jigglypuff_fla.TargetMC_17",
                                       "targettest_donkeykong": "targettest_donkeykong_fla.TargetMC_14",
                                       "targettest_bowser": "targettest_bowser_fla.TargetMC_17",
                                       "targettest_yoshi": "targettest_yoshi_fla.TargetMC_14",
                                       "targettest_wario": "targettest_wario_fla.TargetMC_28",
                                       "targettest_waluigi": "targettest_waluigi_fla.TargetMC_23",
                                       "targettest_captainfalcon": "targettest_captainfalcon_fla.TargetMC_21",
                                       "targettest_marth": "targettest_marth_fla.TargetMC_12",
                                       "targettest_metaknight": "targettest_metaknight_fla.TargetMC_17",
                                       "targettest_bandanadee": "targettest_bandanadee_fla.TargetMC_15",
                                       "targettest_zamus": "targettest_zamus_fla.TargetMC_12",
                                       "targettest_lucario": "targettest_lucario_fla.TargetMC_16",
                                       "targettest_megaman": "targettest_megaman_fla.TargetMC_15",
                                       "targettest_bomberman": "targettest_bomberman_fla.TargetMC_14",
                                       "targettest_blackmage": "targettest_blackmage_fla.TargetMC_18",
                                       "targettest_simon": "targettest_simon_fla.TargetMC_16",
                                       "targettest_sora": "targettest_sora_fla.TargetMC_18"
                                    };
                                    var prefSym:String = (targetStyle && styleLinkMap.hasOwnProperty(targetStyle)) ? String(styleLinkMap[targetStyle]) : "targettest_fla.Target5MC_17";
                                    while(s3dSd.Targets && s3dSd.Targets.length > 0)
                                    {
                                       var oldT:TargetTestTarget = s3dSd.Targets.pop();
                                       if(oldT && oldT.MC && oldT.MC.parent) oldT.MC.parent.removeChild(oldT.MC);
                                    }
                                    var remCounter:int = 0;
                                    var finishedSent:Boolean = false;
                                    var onOneBroken:Function = function(ev:* = null):void
                                    {
                                       try
                                       {
                                          var aliveN:int = 0;
                                          for(var ai:int = 0; ai < out.length; ai++)
                                          {
                                             if(out[ai] && out[ai].tgt && out[ai].tgt.inState(TState.IDLE)) aliveN++;
                                          }
                                          remCounter = aliveN;
                                          if(hud && hud.hasOwnProperty("target_txt") && hud.target_txt) hud.target_txt.text = String(aliveN);
                                          if(aliveN <= 0 && !finishedSent && out.length > 0)
                                          {
                                             finishedSent = true;
                                             if(cand.hasOwnProperty("__mesh3dFinishTargetTest") && cand["__mesh3dFinishTargetTest"] is Function)
                                             {
                                                cand["__mesh3dFinishTargetTest"](true, stageIdForFinish, int(s3dSd.ElapsedPlayableFrames));
                                             }
                                          }
                                       }
                                       catch(eBk:*) {}
                                    };
                                    for(var ti:int = 0; ti < tList.length; ti++)
                                    {
                                       var td:Object = tList[ti];
                                       var tx:Number = Number(td.x || 0);
                                       var ty:Number = Number(td.y || 0);
                                       var r:Number = Math.max(12, Number(td.r || 18));
                                       var tgt:TargetTestTarget = null;
                                       try
                                       {
                                          var tmc:MovieClip = ResourceManager.getLibraryMC(prefSym);
                                          if(!tmc) tmc = ResourceManager.getLibraryMC("targettest_fla.Target5MC_17");
                                          if(!tmc) tmc = ResourceManager.getLibraryMC("targettest2_fla.Target5MC_15");
                                          if(!tmc) tmc = ResourceManager.getLibraryMC("targettest3_fla.Target_5_19");
                                          if(tmc)
                                          {
                                             tmc.x = tx;
                                             tmc.y = ty;
                                             var sc:Number = r / 18.0;
                                             if(Math.abs(sc - 1.0) > 0.05) { tmc.scaleX = sc; tmc.scaleY = sc; }
                                             s3dSd.StageRef.addChild(tmc);
                                             tgt = new TargetTestTarget(tmc, s3dSd);
                                             if(tgt && tgt.MC)
                                             {
                                                try { tgt.addEventListener(SSF2Event.TARGET_BROKEN, onOneBroken); } catch(eL:*) {}
                                                s3dSd.Targets.push(tgt);
                                                vanillaTargetsOk = true;
                                                out.push({
                                                   tgt: tgt, mc: tgt.MC,
                                                   bx: tx, by: ty, x: tx, y: ty, r: r,
                                                   mode: String(td.moveMode || "off"),
                                                   amp: Number(td.moveAmp || 65),
                                                   speed: Number(td.moveSpeed || 1.2),
                                                   phase: Number(td.phase || (ti * 0.8))
                                                });
                                             }
                                          }
                                       }
                                       catch(eT1:*)
                                       {
                                          GameLog.write("[TargetTest] spawn vanilla target err: " + eT1);
                                       }
                                    }
                                    // Attach real vanilla SSF2 target_hud_display to StageData.HudForegroundRef (auto-disposed on match end!)
                                    if(s3dSd.HudForegroundRef)
                                    {
                                       try
                                       {
                                          hud = ResourceManager.getLibraryMC("target_hud_display");
                                          if(hud)
                                          {
                                             s3dSd.HudForegroundRef.addChild(hud);
                                             hud.x = -315.15;
                                             hud.y = -168.6;
                                             hud.scaleX = 1;
                                             hud.scaleY = 1;
                                             try
                                             {
                                                var iconMc:MovieClip = ResourceManager.getLibraryMC("target_hud_stage1");
                                                if(!iconMc) iconMc = ResourceManager.getLibraryMC("characterbtt_targeticon");
                                                if(iconMc) hud.addChild(iconMc);
                                             }
                                             catch(eIco:*) {}
                                             if(hud.hasOwnProperty("target_txt") && hud.target_txt) hud.target_txt.text = String(out.length > 0 ? out.length : tList.length);
                                             vanillaHudOk = true;
                                          }
                                       }
                                       catch(eHud:*) { GameLog.write("[TargetTest] vanilla HUD err: " + eHud); }
                                    }
                                    GameLog.write("[TargetTest] spawned count=" + out.length + " style=" + targetStyle + " vanillaTargets=" + vanillaTargetsOk + " vanillaHud=" + vanillaHudOk);
                                 }
                                 catch(eSp:*) { GameLog.write("[TargetTest] spawn err: " + eSp); }
                                 return { targets: out, hud: hud, vanillaTargets: vanillaTargetsOk, vanillaHud: vanillaHudOk };
                              };
                              cand["__mesh3dMoveCustomShape"] = function(shapeId:int, dx:Number, dy:Number):void
                              {
                                 try
                                 {
                                    if(!s3dSd) return;
                                    var i:int = 0;
                                    var plat:Platform = null;
                                    var mc:MovieClip = null;
                                    var moveOne:Function = function(p:Platform):void
                                    {
                                       if(!p) return;
                                       mc = p.Container;
                                       if(!mc || !mc.hasOwnProperty("__sbShapeId") || int(mc.__sbShapeId) != shapeId) return;
                                       var oldX:Number = mc.x;
                                       var oldY:Number = mc.y;
                                       var ddx:Number = dx - oldX;
                                       var ddy:Number = dy - oldY;
                                       p.storeOldLocation();
                                       mc.x = dx;
                                       mc.y = dy;
                                       if(p is MovingPlatform)
                                       {
                                          MovingPlatform(p).syncPlayers();
                                       }
                                       else if(Math.abs(ddx) > 0.0001 || Math.abs(ddy) > 0.0001)
                                       {
                                          var ci2:int = 0;
                                          for(ci2 = 0; ci2 < s3dSd.Characters.length; ci2++)
                                          {
                                             var ch2:Character = s3dSd.Characters[ci2];
                                             if(ch2 && ch2.CurrentPlatform == p && ch2.MC)
                                             {
                                                ch2.MC.x += ddx;
                                                ch2.MC.y += ddy;
                                             }
                                          }
                                       }
                                    };
                                    for(i = 0; i < s3dSd.Terrains.length; i++) moveOne(s3dSd.Terrains[i]);
                                    for(i = 0; i < s3dSd.Platforms.length; i++) moveOne(s3dSd.Platforms[i]);
                                 }
                                 catch(eMv:*) {}
                              };
                              cand["__mesh3dPauseInput"] = function():Object
                              {
                                 var isP:Boolean = false;
                                 try { isP = Boolean(s3dSd && s3dSd.Paused); } catch(ep0:*) {}
                                 if(!isP) return {paused:false, cx:0, cy:0, dx:0, dy:0, ok:false, toggle:false};
                                 try
                                 {
                                    var pid:int = (s3dSd.PausedID > 0) ? int(s3dSd.PausedID) : 1;
                                    var ctrl:* = s3dSd.getControllerNum(pid);
                                    if(!ctrl) return {paused:true, cx:0, cy:0, dx:0, dy:0, ok:false, toggle:false};
                                    var cx:Number = (ctrl.IsDown(ctrl._C_RIGHT) ? 1 : 0) - (ctrl.IsDown(ctrl._C_LEFT) ? 1 : 0);
                                    var cy:Number = (ctrl.IsDown(ctrl._C_UP) ? 1 : 0) - (ctrl.IsDown(ctrl._C_DOWN) ? 1 : 0);
                                    var dx:Number = (ctrl.IsDown(ctrl._RIGHT) ? 1 : 0) - (ctrl.IsDown(ctrl._LEFT) ? 1 : 0);
                                    var dy:Number = (ctrl.IsDown(ctrl._DOWN) ? 1 : 0) - (ctrl.IsDown(ctrl._UP) ? 1 : 0);
                                    var ok:Boolean = Boolean(ctrl.IsDown(ctrl._BUTTON1) || ctrl.IsDown(ctrl._BUTTON2));
                                    var toggle:Boolean = Boolean(ctrl.IsDown(ctrl._TAUNT));
                                    return {paused:true, cx:cx, cy:cy, dx:dx, dy:dy, ok:ok, toggle:toggle};
                                 }
                                 catch(ep:*) {}
                                 return {paused:true, cx:0, cy:0, dx:0, dy:0, ok:false, toggle:false};
                              };
                              cand["__stage3d"] = Mesh3DRenderer;
                              cand["__stage3dLog"] = GameLog.write;
                              cand[cbName](Mesh3DRenderer);
                              GameLog.write("[Mesh3D] attached on frame " + s3dTries + " to " + cand);
                              found = true;
                              break;
                           }
                        }
                     }
                     if(found) break;
                  }
                  if(found || s3dTries >= 20)
                  {
                     if(!found) GameLog.write("[Mesh3D] no onMesh3DReady found after " + s3dTries + " frames (StageRef=" + s3dSd.StageRef + " StageParentRef=" + s3dSd.StageParentRef + ")");
                     Main.Root.removeEventListener(Event.ENTER_FRAME, s3dOnTick);
                  }
               };
               Main.Root.addEventListener(Event.ENTER_FRAME, s3dOnTick);
            }
         }
         catch(e3d2:*)
         {
            GameLog.write("[Mesh3D] matchInit err: " + e3d2);
         }
         _loc2_ = 0;
         while(_loc2_ < m_matchModOrder.length)
         {
            _loc3_ = String(m_matchModOrder[_loc2_]);
            _loc4_ = m_mods[_loc3_] as ModInfo;
            if(Boolean(_loc4_) && isModEnabled(_loc3_))
            {
               _loc5_ = createInstanceFromInfo(_loc4_);
               if(Boolean(_loc5_))
               {
                  m_matchInstances[_loc3_] = _loc5_;
                  tryCall(_loc5_,"onMatchInit",[param1]);
                  tryCall(_loc5_,"onMatchStart",[param1]);
               }
            }
            _loc2_++;
         }
      }
      
      private static var m_sbTargetReturnMenu:* = null;
      private static var m_activeMesh3dCand:* = null;

      public static function startStageBuilderTargetTest(game:Game, entry:Object, prevMenu:*, onEndCb:Function = null) : Boolean
      {
         try
         {
            if(!game || !entry || !entry.stageBuilderId) return false;
            var stageId:String = String(entry.stageBuilderId);
            var bgmId:String = String(entry.bgm || "bgm_breakthetargets");
            var stockBg:String = String(entry.stockBg || "");
            var relSwf:String = "expansions/stages/" + stageId + "/" + stageId + ".swf";
            if(!ResourceManager.getResourceByID(stageId))
            {
               var res:Resource = new Resource(stageId, relSwf, relSwf, "", Resource.STAGE_EXPANSION);
               res.SoftFail = true;
               res.UrlOverride = relSwf;
               ResourceManager.addResource(res);
               if(ResourceManager.manifestJSONData)
               {
                  if(!ResourceManager.manifestJSONData.stage) ResourceManager.manifestJSONData.stage = {};
                  ResourceManager.manifestJSONData.stage[stageId] = { "id": stageId, "name": stageId, "file": relSwf, "file_pub": relSwf };
               }
            }
            if(stockBg && stockBg != "None") setSessionFlag("backgroundStage", stockBg);
            else setSessionFlag("backgroundStage", null);

            // Real vanilla Mode.TARGET_TEST: READY? GO! countdown (type 3), Target Test HUD/stopwatch, COMPLETE!/NEW RECORD!/FAILURE! + Retry/Back!
            game.GameMode = Mode.TARGET_TEST;
            game.UsingLives = true;
            game.UsingTime = true;
            game.CountDown = false;
            game.UsingStamina = false;
            game.StartDamage = 0;
            game.DamageRatio = 1;
            game.FinalSmashMeter = false;
            game.ScoreDisplay = false;
            game.HudDisplay = true;
            game.PauseEnabled = true;
            game.LevelData.stage = stageId;
            game.LevelData.customModeID = String(entry.id || ("sbtt_" + stageId));
            game.LevelData.musicOverride = (bgmId && ResourceManager.getResourceByID(bgmId)) ? bgmId : "bgm_breakthetargets";
            game.LevelData.pauseEnabled = true;
            game.LevelData.showEntrances = false;
            game.LevelData.showCountdown = true;
            game.LevelData.showCountdownType = 3;
            game.LevelData.hazards = true;
            game.ItemFrequency = 0;

            var ttMode:TargetTestMode = new TargetTestMode(game, {
               "targetMatchID": game.LevelData.customModeID,
               "isStageBuilderTargetTest": true,
               "sbEntry": entry,
               "onEndCallback": onEndCb
            }, null, true);
            ttMode.PreviousMenu = prevMenu;
            game.CustomModeObj = ttMode;

            if(game.PlayerSettings && game.PlayerSettings.length > 0 && game.PlayerSettings[0])
            {
               game.PlayerSettings[0].exist = true;
               game.PlayerSettings[0].human = true;
               game.PlayerSettings[0].lives = 1;
               game.PlayerSettings[0].team = 1;
               ResourceManager.queuePlayerCharacterResource(game.PlayerSettings[0], 0);
            }
            for(var pi:int = 1; game.PlayerSettings && pi < game.PlayerSettings.length; pi++)
            {
               if(game.PlayerSettings[pi]) game.PlayerSettings[pi].exist = false;
            }
            var toLoad:Array = [stageId];
            var ttStyleRes:String = String(entry.targetStyle || "targettest");
            if(ResourceManager.getResourceByID(ttStyleRes)) toLoad.push(ttStyleRes);
            if(ttStyleRes != "targettest" && ResourceManager.getResourceByID("targettest")) toLoad.push("targettest");
            if(game.LevelData.musicOverride && ResourceManager.getResourceByID(game.LevelData.musicOverride)) toLoad.push(game.LevelData.musicOverride);
            if(stockBg && stockBg != "None" && ResourceManager.getResourceByID(stockBg)) toLoad.push(stockBg);
            ResourceManager.queueResources(toLoad);

            m_sbTargetReturnMenu = null;
            GameController.isStarted = true;
            ResourceManager.load({
               "oncomplete": function(e:* = null):void
               {
                  try
                  {
                     MenuController.disposeAllMenus();
                     GameController.startMatch(game);
                  }
                  catch(eGo:*)
                  {
                     GameController.isStarted = false;
                     GameLog.write("[TargetTest] start SB stage err: " + eGo);
                     if(prevMenu && prevMenu.show is Function) prevMenu.show();
                  }
               }
            });
            return true;
         }
         catch(eTt:*)
         {
            GameLog.write("[TargetTest] startStageBuilderTargetTest err: " + eTt);
         }
         return false;
      }

      public static function matchDeinit() : void
      {
         var _loc1_:String = null;
         var _loc2_:* = undefined;
         if(m_activeMesh3dCand != null)
         {
            try
            {
               if(m_activeMesh3dCand.hasOwnProperty("__mesh3dDispose") && m_activeMesh3dCand["__mesh3dDispose"] is Function)
               {
                  m_activeMesh3dCand["__mesh3dDispose"]();
               }
            }
            catch(eM3d:*) {}
            m_activeMesh3dCand = null;
         }
         for(_loc1_ in m_matchInstances)
         {
            _loc2_ = m_matchInstances[_loc1_];
            tryCall(_loc2_,"onMatchEnd",null);
            tryCall(_loc2_,"onMatchDeinit",null);
         }
         m_matchInstances = {};
         if(m_sbTargetReturnMenu != null)
         {
            var rm:* = m_sbTargetReturnMenu;
            m_sbTargetReturnMenu = null;
            var t:Timer = new Timer(120, 1);
            t.addEventListener(TimerEvent.TIMER_COMPLETE, function(ev:TimerEvent):void {
               try
               {
                  if(!GameController.stageData && rm && rm.show is Function)
                  {
                     MenuController.disposeAllMenus();
                     rm.show();
                  }
               }
               catch(eRet:*) {}
            });
            t.start();
         }
      }
      
      public static function getModList() : Array
      {
         var _loc1_:int = 0;
         var _loc2_:String = null;
         var _loc3_:Array = [];
         _loc1_ = 0;
         while(_loc1_ < m_modOrder.length)
         {
            _loc2_ = String(m_modOrder[_loc1_]);
            _loc3_.push(m_mods[_loc2_]);
            _loc1_++;
         }
         return _loc3_;
      }
      
      public static function getModInfo(param1:String) : ModInfo
      {
         return m_mods[param1] as ModInfo;
      }
      
      public static function isModEnabled(param1:String) : Boolean
      {
         var _loc2_:Object = null;
         var _loc3_:ModInfo = null;
         _loc3_ = m_mods[param1] as ModInfo;
         if(!_loc3_)
         {
            return false;
         }
         // info.json "enabled" wins for essential too (e.g. css_sprite_preview off by default).
         if(folderInfoHasEnabled(_loc3_.folderPath))
         {
            return folderInfoEnabled(_loc3_.folderPath);
         }
         if(param1 == "mod_menu")
         {
            return true;
         }
         ensureModsOption();
         _loc2_ = SaveData.ModEnabled;
         if(Boolean(_loc2_) && _loc2_[param1] !== undefined)
         {
            return Boolean(_loc2_[param1]);
         }
         if(_loc3_.essential)
         {
            return true;
         }
         if(Boolean(_loc3_))
         {
            return _loc3_.enabledByDefault;
         }
         return true;
      }
      
      public static function folderInfoEnabled(param1:String) : Boolean
      {
         var stream:FileStream = null;
         var folderPath:String = param1;
         var file:File = null;
         var data:Object = null;
         var enabled:Boolean = true;
         if(!folderPath)
         {
            return true;
         }
         if(s_folderInfoEnabledCache[folderPath] !== undefined)
         {
            return Boolean(s_folderInfoEnabledCache[folderPath]);
         }
         try
         {
            file = new File(folderPath).resolvePath("info.json");
            if(!file.exists)
            {
               s_folderInfoEnabledCache[folderPath] = true;
               return true;
            }
            stream = new FileStream();
            stream.open(file,FileMode.READ);
            data = JSON.parse(stream.readUTFBytes(stream.bytesAvailable));
            stream.close();
            if(Boolean(data) && data.enabled === false)
            {
               enabled = false;
            }
         }
         catch(err:*)
         {
            try
            {
               if(Boolean(stream))
               {
                  stream.close();
               }
            }
            catch(closeErr:*)
            {
            }
            enabled = true;
         }
         s_folderInfoEnabledCache[folderPath] = enabled;
         return enabled;
      }
      
      public static function folderInfoHasEnabled(param1:String) : Boolean
      {
         var folderPath:String = param1;
         var file:File = null;
         var stream:FileStream = null;
         var data:Object = null;
         if(!folderPath)
         {
            return false;
         }
         try
         {
            file = new File(folderPath).resolvePath("info.json");
            if(!file.exists)
            {
               return false;
            }
            stream = new FileStream();
            stream.open(file,FileMode.READ);
            data = JSON.parse(stream.readUTFBytes(stream.bytesAvailable));
            stream.close();
            return Boolean(data) && data.enabled !== undefined;
         }
         catch(err:*)
         {
            return false;
         }
      }
      
      public static function setModEnabled(param1:String, param2:Boolean) : void
      {
         var _loc3_:Object = null;
         var _loc4_:Boolean = false;
         ensureModsOption();
         _loc4_ = isModEnabled(param1);
         _loc3_ = SaveData.ModEnabled;
         _loc3_[param1] = param2;
         SaveData.ModEnabled = _loc3_;
         SaveData.saveGame();
         if(_loc4_ == param2)
         {
            return;
         }
         GameLog.write("[ModHost] setModEnabled " + param1 + "=" + param2 + " — applying live");
         if(m_booted)
         {
            applyOneLive(param1);
         }
         emit("modEnabledChanged",{
            "id":param1,
            "enabled":param2
         });
      }
      
      public static function reloadBootMods() : void
      {
         applyLiveEnableState();
      }
      
      private static function applyOneLive(id:String) : void
      {
         var info:ModInfo = null;
         var enabled:Boolean = false;
         var ids:Array = null;
         var inst:* = undefined;
         info = m_mods[id] as ModInfo;
         enabled = isModEnabled(id);
         ids = ModLiveToggle.reloadIds(id,enabled);
         inst = m_bootInstances[id];
         if(Boolean(inst))
         {
            tryCall(inst,"onBootEnd",null);
         }
         delete m_bootInstances[id];
         if(Boolean(m_matchInstances[id]))
         {
            tryCall(m_matchInstances[id],"onMatchEnd",null);
            tryCall(m_matchInstances[id],"onMatchDeinit",null);
            delete m_matchInstances[id];
         }
         unloadModSwf(id);
         if(!enabled || !info)
         {
            GameLog.write("[ModHost] reloaded id=" + id + " n=0");
            return;
         }
         info.runtimeClass = null;
         loadModSwf(info,info.lifetime == "boot" || info.lifetime == "both");
         GameLog.write("[ModHost] reloaded id=" + id + " n=" + ids.length);
      }
      
      private static function unloadModSwf(id:String) : void
      {
         var loader:Loader = null;
         var bytes:ByteArray = null;
         loader = m_loaders[id] as Loader;
         if(Boolean(loader))
         {
            try
            {
               loader.unloadAndStop(true);
            }
            catch(err:*)
            {
               try
               {
                  loader.unload();
               }
               catch(err2:*)
               {
               }
            }
         }
         delete m_loaders[id];
         bytes = m_loadBytes[id] as ByteArray;
         if(Boolean(bytes))
         {
            try
            {
               bytes.clear();
            }
            catch(clearErr:*)
            {
            }
         }
         delete m_loadBytes[id];
         if(Boolean(m_mods[id]))
         {
            (m_mods[id] as ModInfo).runtimeClass = null;
         }
      }
      
      private static function applyLiveEnableState() : void
      {
         var id:String = null;
         var inst:* = undefined;
         var stageData:StageData = null;
         for(id in m_matchInstances)
         {
            inst = m_matchInstances[id];
            tryCall(inst,"onMatchEnd",null);
            tryCall(inst,"onMatchDeinit",null);
         }
         m_matchInstances = {};
         for(id in m_bootInstances)
         {
            inst = m_bootInstances[id];
            tryCall(inst,"onBootEnd",null);
         }
         m_bootInstances = {};
         m_keyListeners = [];
         m_patches = {};
         m_hookListeners = {};
         m_classReplacements = {};
         m_rulesets = {};
         m_sessionFlags = {};
         m_inputBlocked = false;
         m_playerExt = {};
         unloadAllModSwfs();
         activateEnabledMods();
         stageData = null;
         try
         {
            if(ModAPI.isReady())
            {
               stageData = ModAPI.getEngineAPI();
            }
         }
         catch(err:*)
         {
            stageData = null;
         }
         if(Boolean(stageData))
         {
            matchInit(stageData);
         }
         GameLog.write("[ModHost] live enable state applied");
      }
      
      public static function replaceClass(param1:Object, param2:Class) : void
      {
         var _loc3_:String = null;
         if(!param1 || !param2)
         {
            return;
         }
         _loc3_ = classKey(param1);
         if(!_loc3_)
         {
            return;
         }
         m_classReplacements[_loc3_] = param2;
         GameLog.write("[ModHost] replaceClass " + _loc3_ + " → " + getQualifiedClassName(param2));
      }
      
      public static function clearClassReplacement(param1:Object) : void
      {
         var _loc2_:String = classKey(param1);
         if(Boolean(_loc2_))
         {
            delete m_classReplacements[_loc2_];
         }
      }
      
      public static function resolveClass(param1:Class) : Class
      {
         var _loc2_:String = null;
         var _loc3_:Class = null;
         if(!param1)
         {
            return null;
         }
         _loc2_ = classKey(param1);
         _loc3_ = m_classReplacements[_loc2_] as Class;
         return _loc3_ || param1;
      }
      
      public static function create(param1:Class, param2:Array = null) : *
      {
         var _loc3_:Class = resolveClass(param1);
         var _loc4_:Array = param2 || [];
         if(!_loc3_)
         {
            return null;
         }
         switch(_loc4_.length)
         {
            case 0:
               return new _loc3_();
            case 1:
               return new _loc3_(_loc4_[0]);
            case 2:
               return new _loc3_(_loc4_[0],_loc4_[1]);
            case 3:
               return new _loc3_(_loc4_[0],_loc4_[1],_loc4_[2]);
            case 4:
               return new _loc3_(_loc4_[0],_loc4_[1],_loc4_[2],_loc4_[3]);
            case 5:
               return new _loc3_(_loc4_[0],_loc4_[1],_loc4_[2],_loc4_[3],_loc4_[4]);
            default:
               GameLog.write("[ModHost] create: max 5 args; use resolveClass + new");
               return new _loc3_(_loc4_[0],_loc4_[1],_loc4_[2],_loc4_[3],_loc4_[4]);
         }
      }
      
      public static function registerRuleset(param1:String, param2:Object) : void
      {
         var _loc3_:Object = null;
         var _loc4_:String = null;
         if(!param1 || !param2)
         {
            return;
         }
         _loc3_ = {};
         for(_loc4_ in param2)
         {
            _loc3_[_loc4_] = param2[_loc4_];
         }
         _loc3_.id = param1;
         m_rulesets[param1] = _loc3_;
      }
      
      public static function unregisterRuleset(param1:String) : void
      {
         if(Boolean(param1))
         {
            delete m_rulesets[param1];
         }
      }
      
      public static function getRuleset(param1:String) : Object
      {
         return Boolean(param1) ? m_rulesets[param1] as Object : null;
      }
      
      public static function listRulesets() : Array
      {
         var _loc1_:String = null;
         var _loc2_:Array = [];
         for(_loc1_ in m_rulesets)
         {
            _loc2_.push(m_rulesets[_loc1_]);
         }
         return _loc2_;
      }
      
      public static function setSessionFlag(param1:String, param2:*) : void
      {
         var _loc3_:* = undefined;
         if(!param1)
         {
            return;
         }
         _loc3_ = m_sessionFlags[param1];
         m_sessionFlags[param1] = param2;
         runHook(ModHooks.RULESET_CHANGE,{
            "id":param1,
            "value":param2,
            "previous":_loc3_,
            "cancel":false
         });
      }
      
      public static function getSessionFlag(param1:String, param2:* = undefined) : *
      {
         if(!param1 || !m_sessionFlags.hasOwnProperty(param1))
         {
            return param2;
         }
         return m_sessionFlags[param1];
      }
      
      public static function setInputBlocked(param1:Boolean) : void
      {
         m_inputBlocked = param1;
      }
      
      public static function isInputBlocked() : Boolean
      {
         return m_inputBlocked;
      }
      
      public static function ensureResourcesLoaded(param1:Array, param2:Function, param3:Function = null) : void
      {
         var res:Resource = null;
         var remaining:int = 0;
         var failed:Boolean = false;
         var onComplete:Function = null;
         var onError:Function = null;
         res = null;
         remaining = 0;
         failed = false;
         onComplete = null;
         onError = null;
         res = null;
         remaining = 0;
         failed = false;
         var ids:Array = param1;
         onComplete = param2;
         onError = param3;
         res = null;
         remaining = 0;
         failed = false;
         var need:Array = null;
         var i:int = 0;
         var id:String = null;
         var doneOne:Function = null;
         need = [];
         if(!ids)
         {
            if(onComplete != null)
            {
               onComplete();
            }
            return;
         }
         i = 0;
         while(i < ids.length)
         {
            id = String(ids[i]);
            if(Boolean(id))
            {
               if(!Boolean(ResourceManager.getResourceByID(id,true)))
               {
                  res = ResourceManager.getResourceByID(id,false) as Resource;
                  if(!res)
                  {
                     GameLog.write("[ModHost] ensureResourcesLoaded: unknown id " + id);
                  }
                  else
                  {
                     need.push(res);
                  }
               }
            }
            i++;
         }
         if(need.length == 0)
         {
            GameLog.write("[boot] ensureResourcesLoaded already loaded");
            if(onComplete != null)
            {
               onComplete();
            }
            return;
         }
         remaining = int(need.length);
         failed = false;
         GameLog.write("[boot] ensureResourcesLoaded start n=" + need.length + " ids=" + ids.join(","));
         doneOne = function(param1:Resource, param2:Boolean):void
         {
            if(param2 && Boolean(param1))
            {
               ResourceManager.registerLoadedResource(param1);
            }
            else
            {
               failed = true;
            }
            --remaining;
            GameLog.write("[boot] ensureResourcesLoaded one id=" + (Boolean(param1) ? param1.ID : "?") + " ok=" + param2 + " left=" + remaining);
            if(remaining <= 0)
            {
               GameLog.write("[boot] ensureResourcesLoaded done failed=" + failed);
               if(failed && onError != null)
               {
                  onError();
               }
               else if(onComplete != null)
               {
                  onComplete();
               }
            }
         };
         i = 0;
         while(i < need.length)
         {
            res = need[i] as Resource;
            try
            {
               res.load(function(param1:Resource):void
               {
                  doneOne(param1,true);
               },function(param1:Resource):void
               {
                  GameLog.write("[ModHost] ensureResourcesLoaded failed: " + (Boolean(param1) ? param1.ID : "?"));
                  doneOne(param1,false);
               });
            }
            catch(err:*)
            {
               GameLog.write("[ModHost] ensureResourcesLoaded exception: " + err);
               doneOne(res,false);
            }
            i++;
         }
      }
      
      public static function saveExtGet(param1:String, param2:* = null) : *
      {
         var key:String = param1;
         var defaultValue:* = param2;
         return applyPatch(ModPatches.SAVE_EXT_GET,[key,defaultValue],function(param1:String, param2:*):*
         {
            hydrateSaveExtFromDisk();
            if(!param1 || !m_saveExt.hasOwnProperty(param1))
            {
               return param2;
            }
            return m_saveExt[param1];
         });
      }
      
      public static function saveExtSet(param1:String, param2:*) : void
      {
         var key:String = param1;
         var value:* = param2;
         applyPatch(ModPatches.SAVE_EXT_SET,[key,value],function(param1:String, param2:*):void
         {
            var k:String = param1;
            var v:* = param2;
            var opts:Object = null;
            if(!k)
            {
               return;
            }
            m_saveExt[k] = v;
            try
            {
               opts = SaveData.getSavedVSOptions();
               if(Boolean(opts))
               {
                  if(!opts.modExt)
                  {
                     opts.modExt = {};
                  }
                  opts.modExt[k] = v;
                  SaveData.saveGame();
               }
            }
            catch(err:*)
            {
               GameLog.write("[ModHost] saveExtSet persist failed: " + err);
            }
         });
      }
      
      private static function hydrateSaveExtFromDisk() : void
      {
         var _loc1_:Object = null;
         var _loc2_:Object = null;
         var _loc3_:String = null;
         try
         {
            _loc1_ = SaveData.getSavedVSOptions();
            if(!_loc1_ || !_loc1_.modExt)
            {
               return;
            }
            _loc2_ = _loc1_.modExt as Object;
            for(_loc3_ in _loc2_)
            {
               m_saveExt[_loc3_] = _loc2_[_loc3_];
            }
         }
         catch(err:*)
         {
         }
      }
      
      public static function playerSettingsGetExt(param1:*, param2:String, param3:* = null) : *
      {
         var playerKey:* = param1;
         var key:String = param2;
         var defaultValue:* = param3;
         return applyPatch(ModPatches.PLAYER_SETTINGS_GET_EXT,[playerKey,key,defaultValue],function(param1:*, param2:String, param3:*):*
         {
            var _loc4_:* = undefined;
            var _loc5_:* = String(param1);
            _loc4_ = m_playerExt[_loc5_] as Object;
            if(!_loc4_ || !param2 || !_loc4_.hasOwnProperty(param2))
            {
               return param3;
            }
            return _loc4_[param2];
         });
      }
      
      public static function playerSettingsSetExt(param1:*, param2:String, param3:*) : void
      {
         var playerKey:* = param1;
         var key:String = param2;
         var value:* = param3;
         applyPatch(ModPatches.PLAYER_SETTINGS_SET_EXT,[playerKey,key,value],function(param1:*, param2:String, param3:*):void
         {
            var _loc4_:String = String(param1);
            var _loc5_:Object = m_playerExt[_loc4_] as Object;
            if(!_loc5_)
            {
               _loc5_ = {};
               m_playerExt[_loc4_] = _loc5_;
            }
            if(Boolean(param2))
            {
               _loc5_[param2] = param3;
            }
         });
      }
      
      public static function emitMenuGesture(param1:*, param2:Array, param3:Object = null) : Boolean
      {
         var _loc4_:String = null;
         var _loc5_:Object = {
            "cancel":false,
            "menu":param1,
            "chords":param2 || [],
            "consume":false
         };
         if(Boolean(param3))
         {
            for(_loc4_ in param3)
            {
               _loc5_[_loc4_] = param3[_loc4_];
            }
         }
         return runHook(ModHooks.MENU_GESTURE,_loc5_) || Boolean(_loc5_.consume);
      }
      
      public static function emitStageSelectGesture(param1:*, param2:*, param3:Array, param4:Object = null) : Boolean
      {
         var _loc5_:String = null;
         var _loc6_:Object = null;
         var _loc7_:* = null;
         if(Boolean(param4))
         {
            _loc7_ = param4.stageId;
         }
         if(_loc7_ == null)
         {
            _loc7_ = safeReadProp(param2,["StageID","stageID","m_stageID","id"]);
         }
         _loc6_ = {
            "cancel":false,
            "menu":param1,
            "hoverTarget":param2,
            "stageId":_loc7_,
            "chords":param3 || [],
            "consume":false
         };
         if(Boolean(param4))
         {
            for(_loc5_ in param4)
            {
               if(_loc5_ != "stageId" || _loc6_.stageId == null)
               {
                  _loc6_[_loc5_] = param4[_loc5_];
               }
            }
         }
         return runHook(ModHooks.STAGE_SELECT_GESTURE,_loc6_) || Boolean(_loc6_.consume);
      }
      
      /** One Quality-menu pass: hide the upper half of the clips and log their names. */
      public static function traceMenuKids(param1:*) : void
      {
         var box:DisplayObjectContainer = null;
         var n:int = 0;
         var half:int = 0;
         var i:int = 0;
         var child:DisplayObject = null;
         var line:String = "";
         try
         {
            box = param1.SubMenu as DisplayObjectContainer;
            if(!box)
            {
               box = param1.Container as DisplayObjectContainer;
            }
            if(!box)
            {
               GameLog.write("[qprobe] half not-display");
               return;
            }
            n = box.numChildren;
            half = n >> 1;
            i = 0;
            while(i < n)
            {
               child = box.getChildAt(i);
               if(i < half)
               {
                  child.visible = false;
               }
               line += i + "=" + child.name + (i < half ? "*" : "") + ";";
               i++;
            }
            GameLog.write("[qprobe] half n=" + n + " " + line);
         }
         catch(err:*)
         {
            GameLog.write("[qprobe] half err=" + err);
         }
      }
      
      public static function safeReadProp(param1:*, param2:Array) : *
      {
         var _loc3_:int = 0;
         var _loc4_:String = null;
         var _loc5_:* = undefined;
         if(!param1 || !param2)
         {
            return null;
         }
         _loc3_ = 0;
         while(_loc3_ < param2.length)
         {
            _loc4_ = String(param2[_loc3_]);
            try
            {
               _loc5_ = param1[_loc4_];
               if(_loc5_ != null)
               {
                  return _loc5_;
               }
            }
            catch(err:*)
            {
            }
            _loc3_++;
         }
         return null;
      }
      
      private static function classKey(param1:Object) : String
      {
         if(!param1)
         {
            return null;
         }
         if(param1 is String)
         {
            return String(param1);
         }
         try
         {
            return getQualifiedClassName(param1);
         }
         catch(err:*)
         {
         }
         return null;
      }
      
      public static function discoverAndLoadExpansions(param1:Function = null) : void
      {
         var onDone:Function = null;
         onDone = null;
         onDone = param1;
         try
         {
            ResourceManager.discoverDroppedExpansions();
            ResourceManager.loadPendingExpansions(function():void
            {
               try
               {
                  ResourceManager.appendExpansionCostumes();
               }
               catch(appendErr:*)
               {
               }
               if(onDone != null)
               {
                  onDone();
               }
            });
         }
         catch(err:Error)
         {
            GameLog.write("[ModHost] discoverAndLoadExpansions: " + err.message);
            if(onDone != null)
            {
               onDone();
            }
         }
      }
      
      public static function loadRealExpansionUiTemplates(param1:Function = null) : void
      {
         var onDone:Function = null;
         onDone = null;
         onDone = param1;
         try
         {
            ResourceManager.loadRealExpansionUiTemplates(onDone);
         }
         catch(err:Error)
         {
            GameLog.write("[ModHost] loadRealExpansionUiTemplates: " + err.message);
            if(onDone != null)
            {
               onDone();
            }
         }
      }
      
      public static function addExtraResource(param1:String, param2:String) : Boolean
      {
         var id:String = param1;
         var urlOverride:String = param2;
         var res:Resource = null;
         if(!id || !urlOverride)
         {
            return false;
         }
         try
         {
            if(Boolean(ResourceManager.getResourceByID(id,false)))
            {
               return false;
            }
            res = new Resource(id,"assets.swf","assets.swf","",Resource.EXTRA);
            res.SoftFail = true;
            res.UrlOverride = urlOverride;
            ResourceManager.addResource(res);
            return true;
         }
         catch(err:Error)
         {
            GameLog.write("[ModHost] addExtraResource: " + err.message);
         }
         return false;
      }
      
      public static function instantiateFromResource(param1:String, param2:String) : MovieClip
      {
         var debugUi:Boolean = false;
         var resourceId:String = null;
         var className:String = null;
         debugUi = false;
         resourceId = null;
         className = null;
         debugUi = false;
         resourceId = param1;
         className = param2;
         debugUi = false;
         var res:Resource = null;
         var loader:Loader = null;
         var domain:ApplicationDomain = null;
         var cls:Class = null;
         var obj:* = undefined;
         if(!resourceId || !className || resourceId == "undefined")
         {
            return null;
         }
         debugUi = Boolean(UI_INST_DEBUG) && (resourceId.indexOf("ui_tpl_") == 0 || className == "stock" || className == "icon" || className.indexOf("_stock") > 0 || className.indexOf("_icon") > 0);
         try
         {
            res = ResourceManager.getResourceByID(resourceId,true) as Resource;
            if(!res)
            {
               if(debugUi)
               {
                  GameLog.write("[ModHost] instantiateFromResource NO_RES " + resourceId + "." + className + " loaded=false");
               }
               return null;
            }
            loader = res.getLoader();
            if(!loader || !loader.contentLoaderInfo)
            {
               if(debugUi)
               {
                  GameLog.write("[ModHost] instantiateFromResource NO_LOADER " + resourceId + "." + className);
               }
               return null;
            }
            domain = loader.contentLoaderInfo.applicationDomain;
            cls = resolveUiTemplateClass(domain,res,className);
            if(!cls)
            {
               if(debugUi)
               {
                  GameLog.write("[ModHost] instantiateFromResource NO_DEF " + resourceId + "." + className);
               }
               return null;
            }
            obj = new cls();
            return wrapUiTemplateInstance(obj,resourceId,className,debugUi);
         }
         catch(err:Error)
         {
            if(debugUi)
            {
               GameLog.write("[ModHost] instantiateFromResource INST_ERR " + resourceId + "." + className + ": " + err.message);
            }
         }
         return null;
      }
      
      private static function wrapUiTemplateInstance(param1:*, param2:String, param3:String, param4:Boolean) : MovieClip
      {
         var _loc5_:MovieClip = null;
         var _loc6_:BitmapData = null;
         var _loc7_:Boolean = false;
         if(param1 == null || param1 == undefined)
         {
            if(param4)
            {
               GameLog.write("[ModHost] instantiateFromResource INST_NULL " + param2 + "." + param3);
            }
            return null;
         }
         if(param1 is MovieClip)
         {
            return param1 as MovieClip;
         }
         if(param1 is DisplayObject)
         {
            _loc5_ = new MovieClip();
            _loc5_.addChild(param1 as DisplayObject);
            return _loc5_;
         }
         if(param1 is BitmapData)
         {
            _loc6_ = param1 as BitmapData;
            _loc7_ = param3 == "stock" || param3.indexOf("_stock") >= 0 || param3.indexOf("Stock") >= 0;
            if(_loc7_)
            {
               return ResourceManager.wrapStockBitmapData(_loc6_);
            }
            _loc5_ = new MovieClip();
            _loc5_.addChild(new Bitmap(_loc6_,"auto",true));
            return _loc5_;
         }
         if(param4)
         {
            GameLog.write("[ModHost] instantiateFromResource BAD_TYPE " + param2 + "." + param3 + " qn=" + getQualifiedClassName(param1));
         }
         return null;
      }
      
      private static function resolveUiTemplateClass(param1:ApplicationDomain, param2:Resource, param3:String) : Class
      {
         if(Boolean(param1) && param1.hasDefinition(param3))
         {
            return param1.getDefinition(param3) as Class;
         }
         return null;
      }
      
      public static function traceResourceDefinitions(param1:String, param2:String = "") : void
      {
         var resourceId:String = param1;
         var context:String = param2;
         var res:Resource = null;
         var domain:ApplicationDomain = null;
         var probes:Array = null;
         var i:int = 0;
         var name:String = null;
         var hits:Array = null;
         if(!resourceId || resourceId == "undefined")
         {
            return;
         }
         try
         {
            res = ResourceManager.getResourceByID(resourceId,true) as Resource;
            if(!res || !res.MC || !res.MC.loaderInfo)
            {
               GameLog.write("[ModHost] ui defs " + resourceId + " not loaded" + (Boolean(context) ? " ctx=" + context : ""));
               return;
            }
            domain = res.MC.loaderInfo.applicationDomain;
            probes = ["stock","Stock","select","charselect","icon","classic","classic_trophy","cssp","event","allstar","congrats","allstar_congrats","buu_stock","hero_stock","buu_select","hero_select","buu_icon","hero_icon"];
            hits = [];
            i = 0;
            while(i < probes.length)
            {
               name = String(probes[i]);
               if(Boolean(domain) && domain.hasDefinition(name))
               {
                  hits.push(name);
               }
               i++;
            }
            GameLog.write("[ModHost] ui defs " + resourceId + (Boolean(context) ? " (" + context + ")" : "") + ": [" + hits.join(", ") + "]");
         }
         catch(err:*)
         {
            GameLog.write("[ModHost] traceResourceDefinitions: " + err);
         }
      }
      
      public static function registerMappedCharacter(param1:String, param2:Object) : Boolean
      {
         var id:String = param1;
         var entry:Object = param2;
         var res:Resource = null;
         var file:String = null;
         var filePub:String = null;
         var guid:String = null;
         var cssCache:Object = null;
         if(!id || !entry)
         {
            return false;
         }
         try
         {
            if(Boolean(ResourceManager.getResourceByID(id)))
            {
               return false;
            }
            file = String(entry["file"] || "");
            if(!file)
            {
               return false;
            }
            filePub = String(entry["file_pub"] || file);
            guid = entry["guid"] != null ? String(entry["guid"]) : "";
            cssCache = ResourceManager.readExpansionCssCache(file);
            Stats.writeStats({"cData":{
               "statsName":id,
               "displayName":(Boolean(cssCache) && Boolean(cssCache.displayName) ? cssCache.displayName : (entry["name"] != null ? entry["name"] : id)),
               "seriesIcon":(Boolean(cssCache) && Boolean(cssCache.seriesIcon) ? cssCache.seriesIcon : entry["seriesIcon"] || null)
            }});
            // Real expansions under expansions/character/ are CHARACTER_EXPANSION so
            // validateResource runs v09b.characters for 0.9b SWFs (getChar1).
            res = new Resource(id,file,filePub,guid,entry["expansion"] ? Resource.CHARACTER_EXPANSION : Resource.CHARACTER);
            res.SoftFail = true;
            ResourceManager.addResource(res);
            if(Boolean(ResourceManager.manifestJSONData))
            {
               if(!ResourceManager.manifestJSONData.character)
               {
                  ResourceManager.manifestJSONData.character = {};
               }
               ResourceManager.manifestJSONData.character[id] = entry;
            }
            GameLog.write("[ModHost] registerMappedCharacter: " + id + " -> " + file);
            return true;
         }
         catch(err:Error)
         {
            GameLog.write("[ModHost] registerMappedCharacter: " + err.message);
         }
         return false;
      }
      
      public static function fitCharacterSelectLayout(param1:Object) : void
      {
         var mappings:Object = param1;
         var screen:Object = null;
         var rows:Array = null;
         var r:int = 0;
         var maxCols:int = 0;
         var rowLen:int = 0;
         var cell:Number = Number(NaN);
         var bounds:Object = null;
         var pitchW:Number = Number(NaN);
         var pitchH:Number = Number(NaN);
         if(!mappings || !mappings.character_select_screen)
         {
            return;
         }
         try
         {
            screen = mappings.character_select_screen;
            rows = screen.rows as Array;
            if(!rows || rows.length <= 0)
            {
               return;
            }
            maxCols = 1;
            r = 0;
            while(r < rows.length)
            {
               rowLen = rows[r] is Array ? int((rows[r] as Array).length) : 0;
               if(rowLen > maxCols)
               {
                  maxCols = rowLen;
               }
               r++;
            }
            bounds = screen.chip_bounds;
            pitchW = Boolean(bounds) && Boolean(bounds.width) ? Number(bounds.width) : 610;
            pitchH = 200;
            cell = Math.min(Math.floor(pitchW / maxCols),Math.floor(pitchH / rows.length));
            if(cell > 42)
            {
               cell = 42;
            }
            if(cell < 8)
            {
               cell = 8;
            }
            if(!screen.icon_size)
            {
               screen.icon_size = {};
            }
            screen.icon_size.width = cell;
            screen.icon_size.height = cell;
            if(!screen.position)
            {
               screen.position = {};
            }
            if(Boolean(bounds))
            {
               screen.position.x = Number(bounds.x) + (pitchW - maxCols * cell) / 2;
            }
         }
         catch(err:Error)
         {
            GameLog.write("[ModHost] fitCharacterSelectLayout: " + err.message);
         }
      }
      
      public static function applyClassicJsonPacks() : void
      {
         try
         {
            ResourceManager.applyClassicJsonPacks();
         }
         catch(err:Error)
         {
            GameLog.write("[ModHost] applyClassicJsonPacks: " + err.message);
         }
      }
      
      public static function registerExpansionCostumes(param1:String, param2:Array) : void
      {
         var statsName:String = param1;
         var costumes:Array = param2;
         try
         {
            ResourceManager.registerExpansionCostumeData(statsName,costumes);
         }
         catch(err:Error)
         {
            GameLog.write("[ModHost] registerExpansionCostumes: " + err.message);
         }
      }
      
      public static function appendExpansionCostumes() : void
      {
         try
         {
            ResourceManager.appendExpansionCostumes();
         }
         catch(err:Error)
         {
            GameLog.write("[ModHost] appendExpansionCostumes: " + err.message);
         }
      }
      
      public static function get stage() : *
      {
         return Boolean(Main.Root) ? Main.Root.stage : null;
      }
      
      public static function get root() : *
      {
         return Main.Root;
      }
      
      public static function notify(param1:String) : void
      {
         var text:String = null;
         text = null;
         text = param1;
         try
         {
            MultiplayerManager.notify(text);
         }
         catch(err:*)
         {
            GameLog.write("[ModHost] notify: " + text);
         }
      }
      
      public static function addKeyListener(param1:Function) : void
      {
         if(param1 == null)
         {
            return;
         }
         m_keyListeners.push(param1);
      }
      
      public static function removeKeyListener(param1:Function) : void
      {
         var _loc2_:int = int(m_keyListeners.indexOf(param1));
         if(_loc2_ >= 0)
         {
            m_keyListeners.splice(_loc2_,1);
         }
      }
      
      public static function emit(param1:String, param2:Object = null) : void
      {
         m_eventBridge.dispatchEvent(new ModHostEvent(param1,param2));
         runHook(ModHooks.CUSTOM_EVENT,{
            "topic":param1,
            "data":param2,
            "cancel":false
         });
      }
      
      public static function addEventListener(param1:String, param2:Function, param3:Boolean = false, param4:int = 0, param5:Boolean = false) : void
      {
         m_eventBridge.addEventListener(param1,param2,param3,param4,param5);
      }
      
      public static function removeEventListener(param1:String, param2:Function, param3:Boolean = false) : void
      {
         m_eventBridge.removeEventListener(param1,param2,param3);
      }
      
      public static function dispatchKey(param1:*) : Boolean
      {
         var e:* = param1;
         var i:int = 0;
         var fn:Function = null;
         var handled:Boolean = false;
         var hookCtx:Object = {
            "cancel":false,
            "event":e
         };
         if(m_inputBlocked)
         {
            handled = true;
         }
         if(runHook(ModHooks.KEY_EVENT,hookCtx))
         {
            return true;
         }
         i = 0;
         while(i < m_keyListeners.length)
         {
            fn = m_keyListeners[i] as Function;
            try
            {
               if(Boolean(fn(e)))
               {
                  handled = true;
               }
            }
            catch(err:Error)
            {
               GameLog.write("[ModHost] key listener error: " + err.message);
            }
            i++;
         }
         return handled;
      }
      
      public static function addHook(param1:String, param2:Function) : void
      {
         if(!m_hookListeners[param1])
         {
            m_hookListeners[param1] = [];
         }
         (m_hookListeners[param1] as Array).push(param2);
      }
      
      public static function removeHook(param1:String, param2:Function) : void
      {
         var _loc3_:int = 0;
         var _loc4_:Array = m_hookListeners[param1] as Array;
         if(!_loc4_)
         {
            return;
         }
         _loc3_ = _loc4_.indexOf(param2);
         if(_loc3_ >= 0)
         {
            _loc4_.splice(_loc3_,1);
         }
      }
      
      public static function hasHook(param1:String) : Boolean
      {
         return HookGate.listening(m_hookListeners[param1] as Array);
      }
      
      public static function runHook(param1:String, param2:Object) : Boolean
      {
         var i:int = 0;
         var hookId:String = null;
         i = 0;
         hookId = null;
         i = 0;
         hookId = param1;
         var ctx:Object = param2;
         i = 0;
         var fn:Function = null;
         var list:Array = m_hookListeners[hookId] as Array;
         if(hookId == "QUEUE_MATCH_RESOURCES" && ctx && ctx.game && ctx.game.PlayerSettings)
         {
            CharacterAlts.prepareMatch(ctx.game.PlayerSettings);
         }
         else if(hookId == "MATCH_END" || hookId == "MODE_END")
         {
            CharacterAlts.clearMatchSplit();
            GameLogCtl.flush();
         }
         else if(hookId == "STATS_SYNC")
         {
            s_combineFormPaletteCache = {};
         }
         if(!list || list.length == 0)
         {
            return Boolean(ctx && ctx.cancel);
         }
         if(!ctx)
         {
            ctx = {};
         }
         i = 0;
         while(i < list.length)
         {
            fn = list[i] as Function;
            try
            {
               fn(ctx);
            }
            catch(err:*)
            {
               GameLog.write("[ModHost] hook " + hookId + " #" + i + " error: " + err + (err is Error ? formatFlashError(err as Error) : ""));
            }
            if(Boolean(ctx.cancel))
            {
               return true;
            }
            i++;
         }
         return Boolean(ctx.cancel);
      }
      
      private static function formatFlashError(param1:Error) : String
      {
         var _loc2_:int = 0;
         var _loc3_:String = null;
         var _loc4_:String = null;
         var _loc5_:Object = null;
         if(!param1)
         {
            return "";
         }
         _loc2_ = int(param1.errorID);
         if(_loc2_ <= 0)
         {
            _loc2_ = int(extractErrorId(param1.message));
         }
         if(_loc2_ <= 0)
         {
            return Boolean(param1.name) && param1.name != "Error" ? " [" + param1.name + "]" : "";
         }
         _loc5_ = {
            1009:{
               "t":"Null object reference",
               "h":"Accessed a property/method on null"
            },
            1010:{
               "t":"Undefined has no properties",
               "h":"Accessed a property on undefined"
            },
            1056:{
               "t":"Cannot create property",
               "h":"Wrote a dynamic property on a sealed object"
            },
            1065:{
               "t":"Variable is not defined",
               "h":"getDefinitionByName path wrong, class not linked, or missing timeline instance name"
            },
            1069:{
               "t":"Property not found",
               "h":"Property missing on sealed class and no default"
            },
            1070:{
               "t":"Method not found",
               "h":"Method missing on that type"
            },
            2007:{
               "t":"Parameter must be non-null",
               "h":""
            },
            2025:{
               "t":"Not a child of the caller",
               "h":"removeChild/addChild on the wrong parent"
            }
         };
         if(_loc5_[_loc2_])
         {
            _loc3_ = String(_loc5_[_loc2_].t || "");
            _loc4_ = String(_loc5_[_loc2_].h || "");
            if(_loc4_.length > 0)
            {
               return " — #" + _loc2_ + " " + _loc3_ + ". " + _loc4_;
            }
            return " — #" + _loc2_ + " " + _loc3_;
         }
         return " — Flash/AS3 error #" + _loc2_;
      }
      
      private static function extractErrorId(param1:String) : int
      {
         var _loc2_:Array = null;
         if(!param1)
         {
            return 0;
         }
         _loc2_ = param1.match(/Error\s*#(\d+)/i);
         if(Boolean(_loc2_) && _loc2_.length > 1)
         {
            return int(_loc2_[1]);
         }
         _loc2_ = param1.match(/#(\d{3,4})\b/);
         if(Boolean(_loc2_) && _loc2_.length > 1)
         {
            return int(_loc2_[1]);
         }
         return 0;
      }
      
      public static function patch(param1:String, param2:Function) : void
      {
         m_patches[param1] = param2;
         if(param1 == "palette.shouldCombineFormPalette")
         {
            s_combineFormPaletteCache = {};
         }
      }
      
      public static function unpatch(param1:String) : void
      {
         delete m_patches[param1];
         if(param1 == "palette.shouldCombineFormPalette")
         {
            s_combineFormPaletteCache = {};
         }
      }
      
      public static function hasPatch(param1:String) : Boolean
      {
         return m_patches[param1] != null;
      }

      private static function callFnFast(fn:Function, args:Array) : *
      {
         return fn.apply(null,args);
      }
      
      public static function applyPatch(param1:String, param2:Array, param3:Function) : *
      {
         var op:String = null;
         var stack:String = null;
         var id:String = param1;
         var args:Array = param2;
         var defaultFn:Function = param3;
         var fn:Function = m_patches[id] as Function;
         if(fn != null)
         {
            try
            {
               return callFnFast(fn,args);
            }
            catch(err:Error)
            {
               op = args != null && args.length > 0 ? String(args[0]) : "";
               stack = "";
               try
               {
                  stack = err.getStackTrace();
               }
               catch(stackErr:*)
               {
               }
               GameLog.write("[ModHost] patch " + id + (op ? " " + op : "") + " error: " + err.message + formatFlashError(err) + (stack ? " " + stack : ""));
            }
         }
         if(defaultFn != null)
         {
            return callFnFast(defaultFn,args);
         }
         return null;
      }
      
      public static function door(param1:String, param2:Array = null, param3:* = undefined) : *
      {
         var fn:Function = m_patches[param1] as Function;
         if(fn == null)
         {
            return param3;
         }
         return callDoorSafe(param1,fn,param2,param3);
      }

      private static function callDoorSafe(id:String, fn:Function, args:Array, defaultVal:*) : *
      {
         var op:String = null;
         var stack:String = null;
         try
         {
            return callFnFast(fn,args);
         }
         catch(err:Error)
         {
            op = args != null && args.length > 0 ? String(args[0]) : "";
            stack = "";
            try
            {
               stack = err.getStackTrace();
            }
            catch(stackErr:*)
            {
            }
            GameLog.write("[ModHost] patch " + id + (op ? " " + op : "") + " error: " + err.message + formatFlashError(err) + (stack ? " " + stack : ""));
         }
         return defaultVal;
      }
      
      public static function isReady() : Boolean
      {
         return ModAPI.isReady();
      }
      
      public static function setGameLogPath(param1:String) : void
      {
         m_gameLogAbs = param1 ? param1 : "";
         GameLog.setPath(m_gameLogAbs);
      }
      
      public static function appendGameLog(param1:String) : void
      {
         GameLogCtl.write(param1 == null ? "" : String(param1));
      }
      
      public static function print(param1:String) : void
      {
         ModAPI.print(param1);
      }
      
      public static function getEngineAPI() : StageData
      {
         return ModAPI.getEngineAPI();
      }
      
      public static function getSSF2API() : Class
      {
         return ModAPI.getSSF2API();
      }
      
      public static function getModAPI() : Class
      {
         return ModAPI;
      }
      
      public static function playMusicWithFadeOut(param1:String, param2:Number, param3:Number = 2000) : void
      {
         applyPatch(ModPatches.PLAY_MUSIC_WITH_FADE_OUT,[param1,param2,param3],ModAPI.playMusicWithFadeOut);
      }
      
      public static function startImmediateFadeOut(param1:Number = 2000) : void
      {
         applyPatch(ModPatches.START_IMMEDIATE_FADE_OUT,[param1],ModAPI.startImmediateFadeOut);
      }
      
      public static function isMusicFadingOut() : Boolean
      {
         return Boolean(applyPatch(ModPatches.IS_MUSIC_FADING_OUT,[],ModAPI.isMusicFadingOut));
      }
      
      public static function playPitchShiftedEffect(param1:String, param2:Number = 1, param3:Number = 1) : Boolean
      {
         return Boolean(applyPatch(ModPatches.PLAY_PITCH_SHIFTED_EFFECT,[param1,param2,param3],ModAPI.playPitchShiftedEffect));
      }
      
      public static function updatePitchShift(param1:Number) : void
      {
         applyPatch(ModPatches.UPDATE_PITCH_SHIFT,[param1],ModAPI.updatePitchShift);
      }
      
      public static function updatePitchShiftVolume(param1:Number) : void
      {
         applyPatch(ModPatches.UPDATE_PITCH_SHIFT_VOLUME,[param1],ModAPI.updatePitchShiftVolume);
      }
      
      public static function stopPitchShiftedEffect() : void
      {
         applyPatch(ModPatches.STOP_PITCH_SHIFTED_EFFECT,[],ModAPI.stopPitchShiftedEffect);
      }
      
      public static function isPitchShiftedEffectPlaying() : Boolean
      {
         return Boolean(applyPatch(ModPatches.IS_PITCH_SHIFTED_EFFECT_PLAYING,[],ModAPI.isPitchShiftedEffectPlaying));
      }
      
      public static function rumbleController(param1:*, param2:Number, param3:Number, param4:int) : void
      {
         applyPatch(ModPatches.RUMBLE_CONTROLLER,[param1,param2,param3,param4],ModAPI.rumbleController);
      }
      
      public static function stopRumble(param1:*) : void
      {
         applyPatch(ModPatches.STOP_RUMBLE,[param1],ModAPI.stopRumble);
      }
      
      public static function supportsRumble(param1:*) : Boolean
      {
         return Boolean(applyPatch(ModPatches.SUPPORTS_RUMBLE,[param1],ModAPI.supportsRumble));
      }
      
      public static function isRumbleEnabled() : Boolean
      {
         return Boolean(applyPatch(ModPatches.IS_RUMBLE_ENABLED,[],ModAPI.isRumbleEnabled));
      }
      
      public static function stopTime(param1:*, param2:int = -1, param3:int = 0, param4:int = 2147483646, param5:Object = null) : void
      {
         applyPatch(ModPatches.STOP_TIME,[param1,param2,param3,param4,param5],ModAPI.stopTime);
      }
      
      public static function resumeTime(param1:*) : void
      {
         applyPatch(ModPatches.RESUME_TIME,[param1],ModAPI.resumeTime);
      }
      
      public static function applyTimeFreeze(param1:*, param2:int = -1) : void
      {
         applyPatch(ModPatches.APPLY_TIME_FREEZE,[param1,param2],ModAPI.applyTimeFreeze);
      }
      
      public static function removeTimeFreeze(param1:*) : void
      {
         applyPatch(ModPatches.REMOVE_TIME_FREEZE,[param1],ModAPI.removeTimeFreeze);
      }
      
      public static function triggerMenuRumble(param1:int) : void
      {
         applyPatch(ModPatches.TRIGGER_MENU_RUMBLE,[param1],ModAPI.triggerMenuRumble);
      }
      
      public static function stopMenuRumble() : void
      {
         applyPatch(ModPatches.STOP_MENU_RUMBLE,[],ModAPI.stopMenuRumble);
      }
      
      private static function ensureModsOption() : void
      {
         if(Boolean(SaveData.RawLocalObject) && Boolean(SaveData.RawLocalObject.game) && Boolean(SaveData.RawLocalObject.game.options))
         {
            if(SaveData.RawLocalObject.game.options.modEnabled == null)
            {
               SaveData.RawLocalObject.game.options.modEnabled = {};
            }
         }
      }
      
      private static function discoverMods() : void
      {
         m_mods = {};
         m_modOrder = [];
         m_matchModOrder = [];
         discoverFlatMods("data/ssf2mm",true);
         if(m_modOrder.length == 0)
         {
            discoverModsIn("data/ssf2mm",true);
         }
         discoverModsIn("expansions/mods",false);
         m_modOrder.sort(Array.CASEINSENSITIVE);
         var i:int = 0;
         while(i < m_modOrder.length)
         {
            var id:String = String(m_modOrder[i]);
            var info:ModInfo = m_mods[id] as ModInfo;
            if(Boolean(info) && (info.lifetime == "match" || info.lifetime == "both"))
            {
               m_matchModOrder.push(id);
            }
            i++;
         }
      }
      
      private static function discoverModsIn(param1:String, param2:Boolean) : void
      {
         var relativeBase:String = null;
         relativeBase = null;
         relativeBase = param1;
         var essential:Boolean = param2;
         var dir:File = null;
         var list:Array = null;
         var i:int = 0;
         var child:File = null;
         var info:ModInfo = null;
         try
         {
            dir = File.applicationDirectory.resolvePath(relativeBase);
            if(!dir.exists || !dir.isDirectory)
            {
               if(!essential)
               {
                  GameLog.write("[ModHost] " + relativeBase + " missing");
               }
               return;
            }
            list = dir.getDirectoryListing();
            i = 0;
            while(i < list.length)
            {
               child = list[i] as File;
               if(!(!child || !child.isDirectory))
               {
                  if(child.name.charAt(0) != "_" && child.name.charAt(0) != ".")
                  {
                     if(child.resolvePath("mod.json").exists)
                     {
                        info = ModInfo.fromFolder(child,relativeBase,essential);
                        if(Boolean(info))
                        {
                           if(Boolean(m_mods[info.id]))
                           {
                              GameLog.write("[ModHost] duplicate mod id " + info.id + " in " + relativeBase + " — keeping first");
                           }
                           else
                           {
                              m_mods[info.id] = info;
                              m_modOrder.push(info.id);
                              if(!essential)
                              {
                                 GameLog.write("[ModHost] found mod " + info.id + " swf=" + (info.swfPath != null));
                              }
                           }
                        }
                     }
                  }
               }
               i++;
            }
         }
         catch(err:Error)
         {
            GameLog.write("[ModHost] discoverModsIn " + relativeBase + ": " + err.message);
         }
      }
      
      private static function readFlatModsArray(param1:File) : Array
      {
         var stream:FileStream = null;
         var data:Object = null;
         if(!param1 || !param1.exists)
         {
            return null;
         }
         try
         {
            stream = new FileStream();
            stream.open(param1,FileMode.READ);
            data = JSON.parse(stream.readUTFBytes(stream.bytesAvailable));
            stream.close();
         }
         catch(err:Error)
         {
            try
            {
               if(Boolean(stream))
               {
                  stream.close();
               }
            }
            catch(closeErr:*)
            {
            }
            GameLog.write("[ModHost] " + param1.name + " " + err.message);
            return null;
         }
         if(data is Array && (data as Array).length > 0)
         {
            return data as Array;
         }
         if(Boolean(data) && data.Mods is Array && (data.Mods as Array).length > 0)
         {
            return data.Mods as Array;
         }
         return null;
      }
      
      private static function discoverFlatMods(param1:String, param2:Boolean) : void
      {
         var dir:File = null;
         var mods:Array = null;
         var i:int = 0;
         var row:Object = null;
         var info:ModInfo = null;
         dir = File.applicationDirectory.resolvePath(param1);
         mods = readFlatModsArray(dir.resolvePath("index.json"));
         if(mods == null || mods.length == 0)
         {
            GameLog.write("[ModHost] " + param1 + "/index.json missing Mods — trying mods-manifest.json");
            mods = readFlatModsArray(dir.resolvePath("mods-manifest.json"));
         }
         if(mods == null || mods.length == 0)
         {
            return;
         }
         i = 0;
         while(i < mods.length)
         {
            row = mods[i];
            info = ModInfo.fromRecord(row,dir,param1,param2);
            if(Boolean(info) && !m_mods[info.id])
            {
               m_mods[info.id] = info;
               m_modOrder.push(info.id);
               if(!param2)
               {
                  GameLog.write("[ModHost] found mod " + info.id + " swf=" + info.swfPath);
               }
            }
            i++;
         }
      }
      
      private static function activateEnabledMods() : void
      {
         var jobs:Array = null;
         jobs = null;
         jobs = null;
         jobs = null;
         jobs = null;
         jobs = null;
         jobs = null;
         var i:int = 0;
         var id:String = null;
         var info:ModInfo = null;
         var bootAfter:Boolean = false;
         jobs = null;
         var needLoad:Array = null;
         jobs = [];
         needLoad = [];
         i = 0;
         while(i < m_modOrder.length)
         {
            id = String(m_modOrder[i]);
            info = m_mods[id] as ModInfo;
            if(!info || !isModEnabled(id))
            {
               GameLog.write("[ModHost] skip disabled " + id);
            }
            else if(id == "perf_boost")
            {
               GameLog.write("[ModHost] skip perf_boost (replaced by DXGI Compositor ANE)");
            }
            else if(!info.swfPath)
            {
               GameLog.write("[ModHost] WARNING: mod " + id + " has no mod.swf — skipped");
            }
            else
            {
               bootAfter = info.lifetime == "boot" || info.lifetime == "both";
               appendResourceIds(registerModResources(info),needLoad);
               jobs.push({
                  "info":info,
                  "bootAfter":bootAfter
               });
            }
            i++;
         }
         if(needLoad.length > 0)
         {
            GameLog.write("[ModHost] loading pack resources: " + needLoad.join(", "));
            ResourceManager.queueResources(needLoad);
            ResourceManager.load({
               "oncomplete":function():void
               {
                  activateModJobs(jobs);
               },
               "onerror":function():void
               {
                  GameLog.write("[ModHost] pack resource load error — continuing SWF activate");
                  activateModJobs(jobs);
               }
            });
         }
         else
         {
            activateModJobs(jobs);
         }
      }
      
      private static function activateModJobs(param1:Array) : void
      {
         var _loc2_:int = 0;
         var _loc3_:Object = null;
         var _loc4_:ModInfo = null;
         var _loc5_:Boolean = false;
         m_activateJobsStarted = true;
         if(!param1)
         {
            maybeFireBootModsReady();
            return;
         }
         _loc2_ = 0;
         while(_loc2_ < param1.length)
         {
            _loc3_ = param1[_loc2_];
            _loc4_ = _loc3_.info as ModInfo;
            _loc5_ = Boolean(_loc3_.bootAfter);
            if(Boolean(_loc4_))
            {
               if(Boolean(_loc4_.runtimeClass))
               {
                  if(_loc5_)
                  {
                     bootInstance(_loc4_);
                  }
               }
               else
               {
                  loadModSwf(_loc4_,_loc5_);
               }
            }
            _loc2_++;
         }
         maybeFireBootModsReady();
      }
      
      public static function registerModResources(param1:ModInfo) : Array
      {
         var _loc2_:int = 0;
         var _loc3_:Object = null;
         var _loc4_:Array = null;
         var _loc5_:String = null;
         _loc4_ = [];
         if(!param1 || !param1.resources)
         {
            return _loc4_;
         }
         _loc2_ = 0;
         while(_loc2_ < param1.resources.length)
         {
            _loc3_ = param1.resources[_loc2_];
            _loc5_ = registerPackResource(param1,_loc3_);
            if(Boolean(_loc5_))
            {
               _loc4_.push(_loc5_);
            }
            _loc2_++;
         }
         return _loc4_;
      }
      
      public static function registerPackResource(param1:ModInfo, param2:Object) : String
      {
         var _loc3_:Resource = null;
         var _loc4_:Resource = null;
         var _loc5_:String = null;
         var _loc6_:File = null;
         var _loc7_:File = null;
         var _loc8_:int = 0;
         var _loc9_:String = null;
         var _loc10_:String = null;
         if(!param1 || !param2 || !param2.id || !param2.file)
         {
            return null;
         }
         _loc3_ = ResourceManager.getResourceByID(String(param2.id),false);
         if(Boolean(_loc3_))
         {
            if(_loc3_.Loaded)
            {
               return null;
            }
            return String(param2.id);
         }
         _loc5_ = String(param2.file);
         _loc6_ = new File(param1.folderPath);
         _loc7_ = _loc6_.resolvePath(_loc5_);
         if(!_loc7_.exists && _loc5_.length >= 4 && _loc5_.substr(_loc5_.length - 4).toLowerCase() == ".ssf")
         {
            _loc5_ = _loc5_.substr(0,_loc5_.length - 4) + ".swf";
            _loc7_ = _loc6_.resolvePath(_loc5_);
         }
         if(!_loc7_.exists)
         {
            GameLog.write("[ModHost] pack resource missing " + param1.id + ": " + _loc7_.nativePath);
            if(param2.softFail === false)
            {
               return null;
            }
         }
         _loc8_ = int(resourceTypeFromName(Boolean(param2.type) ? String(param2.type) : "menu"));
         _loc9_ = Boolean(param2.guid) ? String(param2.guid) : "";
         _loc4_ = new Resource(String(param2.id),_loc5_,_loc5_,_loc9_,_loc8_);
         _loc4_.SoftFail = param2.softFail !== false;
         if(!param1.folderName || param1.folderName.length == 0 || _loc5_.indexOf("..") >= 0)
         {
            _loc10_ = (Boolean(param1.relativeBase) ? param1.relativeBase : "data/ssf2mm") + "/" + (_loc5_.indexOf("..") >= 0 ? _loc7_.name : _loc5_);
         }
         else
         {
            _loc10_ = (Boolean(param1.relativeBase) ? param1.relativeBase : "expansions/mods") + "/" + param1.folderName + "/" + _loc5_;
         }
         _loc4_.UrlOverride = _loc10_;
         ResourceManager.addResource(_loc4_);
         GameLog.write("[ModHost] registered pack resource " + _loc4_.ID + " → " + _loc10_);
         return String(param2.id);
      }
      
      public static function addAndLoadPackResource(param1:String, param2:Object, param3:Function = null) : void
      {
         var onDone:Function = null;
         onDone = null;
         var modId:String = param1;
         var spec:Object = param2;
         onDone = param3;
         var info:ModInfo = null;
         var rid:String = null;
         info = m_mods[modId] as ModInfo;
         if(!info)
         {
            GameLog.write("[ModHost] addAndLoadPackResource: unknown mod " + modId);
            if(onDone != null)
            {
               onDone(false);
            }
            return;
         }
         rid = registerPackResource(info,spec);
         if(!rid)
         {
            if(onDone != null)
            {
               onDone(true);
            }
            return;
         }
         ResourceManager.queueResources([rid]);
         ResourceManager.load({
            "oncomplete":function():void
            {
               if(onDone != null)
               {
                  onDone(true);
               }
            },
            "onerror":function():void
            {
               if(onDone != null)
               {
                  onDone(false);
               }
            }
         });
      }
      
      private static function appendResourceIds(param1:Array, param2:Array) : void
      {
         var _loc3_:int = 0;
         var _loc4_:String = null;
         if(!param1 || !param2)
         {
            return;
         }
         _loc3_ = 0;
         while(_loc3_ < param1.length)
         {
            _loc4_ = String(param1[_loc3_]);
            if(Boolean(_loc4_) && param2.indexOf(_loc4_) < 0)
            {
               param2.push(_loc4_);
            }
            _loc3_++;
         }
      }
      
      private static function resourceTypeFromName(param1:String) : int
      {
         switch(String(param1).toLowerCase())
         {
            case "misc":
               return Resource.MISC;
            case "extra":
               return Resource.EXTRA;
            case "audio":
               return Resource.AUDIO;
            case "mode":
               return Resource.MODE;
            case "character":
               return Resource.CHARACTER;
            case "stage":
               return Resource.STAGE;
            case "menu":
         }
         return Resource.MENU;
      }
      
      private static function bootInstance(param1:ModInfo) : void
      {
         var info:ModInfo = null;
         info = null;
         info = param1;
         var inst:* = undefined;
         if(!info || !info.runtimeClass)
         {
            return;
         }
         try
         {
            inst = new info.runtimeClass();
            m_bootInstances[info.id] = inst;
            tryCall(inst,"onBoot",[ModHost]);
            tryCall(inst,"onBootStart",[ModHost]);
         }
         catch(err:Error)
         {
            GameLog.write("[ModHost] bootInstance " + info.id + ": " + err.message);
         }
      }
      
      private static function createInstanceFromInfo(param1:ModInfo) : *
      {
         var info:ModInfo = null;
         info = null;
         info = param1;
         var cls:Class = null;
         if(!info)
         {
            return null;
         }
         if(Boolean(info.runtimeClass))
         {
            try
            {
               return new info.runtimeClass();
            }
            catch(err:Error)
            {
               GameLog.write("[ModHost] runtimeClass new " + info.id + ": " + err.message);
            }
         }
         if(Boolean(info.entryClass))
         {
            cls = getDefinition(info.entryClass) as Class;
            if(Boolean(cls))
            {
               try
               {
                  return new cls();
               }
               catch(err2:Error)
               {
                  GameLog.write("[ModHost] entryClass new " + info.id + ": " + err2.message);
               }
            }
         }
         return null;
      }
      
      private static function unloadAllModSwfs() : void
      {
         var loader:Loader = null;
         loader = null;
         loader = null;
         loader = null;
         loader = null;
         loader = null;
         loader = null;
         var id:String = null;
         loader = null;
         for(id in m_loaders)
         {
            loader = m_loaders[id] as Loader;
            if(Boolean(loader))
            {
               try
               {
                  loader.unloadAndStop(true);
               }
               catch(err:*)
               {
                  try
                  {
                     loader.unload();
                  }
                  catch(err2:*)
                  {
                  }
               }
            }
         }
         m_loaders = {};
         m_loadBytes = {};
         m_modSwfQueue = [];
         m_modSwfActiveCount = 0;
         m_domains = [];
         for(id in m_mods)
         {
            if(Boolean(m_mods[id]))
            {
               (m_mods[id] as ModInfo).runtimeClass = null;
            }
         }
      }
      
      private static function finishOneModSwf() : void
      {
         if(m_pendingSwfLoads > 0)
         {
            --m_pendingSwfLoads;
         }
      }
      
      private static function armSwfWatch(id:String) : void
      {
         m_swfWatchId = id;
         m_swfWatchTicks = 0;
         if(m_swfWatch == null)
         {
            m_swfWatch = new Timer(1000);
            m_swfWatch.addEventListener(TimerEvent.TIMER,onSwfWatch);
         }
         m_swfWatch.reset();
         m_swfWatch.start();
      }
      
      private static function onSwfWatch(param1:TimerEvent) : void
      {
         var loader:Loader = null;
         var loaded:int = -1;
         var total:int = -1;
         ++m_swfWatchTicks;
         loader = m_loaders[m_swfWatchId] as Loader;
         if(Boolean(loader) && Boolean(loader.contentLoaderInfo))
         {
            loaded = loader.contentLoaderInfo.bytesLoaded;
            total = loader.contentLoaderInfo.bytesTotal;
         }
         GameLog.write("[ModHost] swf " + m_swfWatchId + " step=wait ticks=" + m_swfWatchTicks + " loaded=" + loaded + " total=" + total + " pending=" + m_pendingSwfLoads);
         if(m_swfWatchTicks >= 8)
         {
            m_swfWatch.stop();
         }
      }
      
      private static function stopSwfWatch() : void
      {
         if(Boolean(m_swfWatch))
         {
            m_swfWatch.stop();
         }
      }
      
      private static function loadModSwf(param1:ModInfo, param2:Boolean) : void
      {
         if(m_modSwfQueue == null)
         {
            m_modSwfQueue = [];
         }
         m_modSwfQueue.push({
            "info":param1,
            "boot":param2
         });
         ++m_pendingSwfLoads;
         pumpModSwfQueue();
      }
      
      private static function pumpModSwfQueue() : void
      {
         var job:Object = null;
         while(m_modSwfActiveCount < MAX_CONCURRENT_SWF && m_modSwfQueue && m_modSwfQueue.length > 0)
         {
            m_modSwfActiveCount++;
            job = m_modSwfQueue.shift();
            loadOneModSwf(job.info as ModInfo,Boolean(job.boot));
         }
      }
      
      private static function modSwfFinished() : void
      {
         if(m_modSwfActiveCount > 0)
         {
            m_modSwfActiveCount--;
         }
         if(m_modSwfActiveCount == 0)
         {
            stopSwfWatch();
         }
         pumpModSwfQueue();
      }
      
      private static function loadOneModSwf(param1:ModInfo, param2:Boolean) : void
      {
         var info:ModInfo = null;
         var bootAfter:Boolean = false;
         info = null;
         bootAfter = false;
         info = param1;
         bootAfter = param2;
         var loader:Loader = null;
         var ctx:LoaderContext = null;
         var file:File = null;
         var stream:FileStream = null;
         var bytes:ByteArray = null;
         var parentDomain:ApplicationDomain = null;
         loader = new Loader();
         parentDomain = ApplicationDomain.currentDomain;
         ctx = new LoaderContext(false,new ApplicationDomain(parentDomain));
         try
         {
            ctx.allowCodeImport = true;
         }
         catch(allowErr:*)
         {
         }
         m_loaders[info.id] = loader;
         try
         {
            loader.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR,function(param1:UncaughtErrorEvent):void
            {
               GameLog.write("[ModHost] swf " + info.id + " step=uncaught " + param1.error);
            });
         }
         catch(watchErr:*)
         {
         }
         loader.contentLoaderInfo.addEventListener(Event.COMPLETE,function(param1:Event):void
         {
            var e:Event = param1;
            var entry:* = undefined;
            var li:LoaderInfo = e.target as LoaderInfo;
            if(m_loadBytes[info.id])
            {
               try
               {
                  (m_loadBytes[info.id] as ByteArray).clear();
               }
               catch(clearErr:*)
               {
               }
            }
            delete m_loadBytes[info.id];
            if(info.id == m_swfWatchId)
            {
               stopSwfWatch();
            }
            finishOneModSwf();
            try
            {
               if(Boolean(li.applicationDomain) && m_domains.indexOf(li.applicationDomain) < 0)
               {
                  m_domains.push(li.applicationDomain);
               }
               if(Boolean(info.entryClass) && li.applicationDomain.hasDefinition(info.entryClass))
               {
                  entry = li.applicationDomain.getDefinition(info.entryClass);
                  info.runtimeClass = entry as Class;
                  if(bootAfter)
                  {
                     bootInstance(info);
                  }
               }
               else if(Boolean(li.content) && "onBoot" in li.content)
               {
                  if(bootAfter)
                  {
                     m_bootInstances[info.id] = li.content;
                     tryCall(li.content,"onBoot",[ModHost]);
                  }
               }
               else
               {
                  GameLog.write("[ModHost] SWF loaded but no entryClass " + info.entryClass + " in " + info.id);
               }
               GameLog.write("[ModHost] SWF ready " + info.id);
            }
            catch(err:Error)
            {
               GameLog.write("[ModHost] SWF init " + info.id + ": " + err.message);
            }
            maybeFireBootModsReady();
            modSwfFinished();
         });
         loader.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR,function(param1:IOErrorEvent):void
         {
            delete m_loadBytes[info.id];
            if(info.id == m_swfWatchId)
            {
               stopSwfWatch();
            }
            finishOneModSwf();
            GameLog.write("[ModHost] SWF load failed " + info.id + ": " + param1.text);
            maybeFireBootModsReady();
            modSwfFinished();
         });
         loader.contentLoaderInfo.addEventListener(SecurityErrorEvent.SECURITY_ERROR,function(param1:SecurityErrorEvent):void
         {
            delete m_loadBytes[info.id];
            if(info.id == m_swfWatchId)
            {
               stopSwfWatch();
            }
            finishOneModSwf();
            GameLog.write("[ModHost] SWF security " + info.id + ": " + param1.text);
            maybeFireBootModsReady();
            modSwfFinished();
         });
         try
         {
            file = new File(info.swfPath);
            if(!file.exists)
            {
               finishOneModSwf();
               GameLog.write("[ModHost] missing mod.swf " + info.swfPath);
               maybeFireBootModsReady();
               modSwfFinished();
               return;
            }
            stream = new FileStream();
            stream.open(file,FileMode.READ);
            bytes = new ByteArray();
            stream.readBytes(bytes);
            stream.close();
            if(!info.essential && swfRefused(bytes))
            {
               finishOneModSwf();
               GameLog.write("[ModHost] refused " + info.id + " unsafe swf");
               maybeFireBootModsReady();
               modSwfFinished();
               return;
            }
            if(m_loadBytes[info.id])
            {
               try
               {
                  (m_loadBytes[info.id] as ByteArray).clear();
               }
               catch(oldBytes:*)
               {
               }
               delete m_loadBytes[info.id];
            }
            m_loadBytes[info.id] = bytes;
            if(info.id == "expansions")
            {
               armSwfWatch(info.id);
            }
            GameLog.write("[ModHost] swf " + info.id + " step=call api=loadBytes n=" + bytes.length);
            loader.loadBytes(bytes,ctx);
         }
         catch(err:Error)
         {
            finishOneModSwf();
            GameLog.write("[ModHost] loadModSwf " + info.id + ": " + err.message + "\n" + err.getStackTrace());
            maybeFireBootModsReady();
            modSwfFinished();
         }
      }
      
      private static function tryCall(param1:*, param2:String, param3:Array) : void
      {
         var method:String = null;
         method = null;
         var inst:* = param1;
         method = param2;
         var args:Array = param3;
         var fn:Function = null;
         var listed:Boolean = false;
         if(!inst)
         {
            return;
         }
         try
         {
            listed = method in inst;
         }
         catch(inErr:*)
         {
            listed = false;
         }
         try
         {
            fn = inst[method] as Function;
         }
         catch(lookupErr:*)
         {
            fn = null;
         }
         if(fn == null)
         {
            if(method == "onBoot")
            {
               GameLog.write("[ModHost] onBoot missing");
            }
            return;
         }
         if(!listed && method == "onBoot")
         {
            GameLog.write("[ModHost] onBoot via direct call");
         }
         try
         {
            if(Boolean(args))
            {
               fn.apply(inst,args);
            }
            else
            {
               fn.apply(inst);
            }
         }
         catch(err:Error)
         {
            GameLog.write("[ModHost] " + method + " error: " + err.message);
         }
      }
   }
}
