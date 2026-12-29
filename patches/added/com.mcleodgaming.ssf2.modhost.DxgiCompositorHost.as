package com.mcleodgaming.ssf2.modhost
{
   import com.masterwex.ane.dxgicomp.*;
   import com.mcleodgaming.ssf2.*;
   import com.mcleodgaming.ssf2.api.*;
   import com.mcleodgaming.ssf2.controllers.*;
   import com.mcleodgaming.ssf2.engine.*;
   import com.mcleodgaming.ssf2.util.*;
   import flash.display.MovieClip;
   import flash.desktop.NativeApplication;
   import flash.display.BitmapData;
   import flash.display.DisplayObject;
   import flash.display.DisplayObjectContainer;
   import flash.display.Graphics;
   import flash.display.Shape;
   import flash.display.Sprite;
   import flash.display.Stage;
   import flash.display.StageDisplayState;
   import flash.display.StageQuality;
   import flash.geom.Rectangle;
   import flash.events.Event;
   import flash.events.FullScreenEvent;
   import flash.events.KeyboardEvent;
   import flash.events.MouseEvent;
   import flash.events.TimerEvent;
   import flash.filesystem.File;
   import flash.filesystem.FileMode;
   import flash.filesystem.FileStream;
   import flash.filters.BlurFilter;
   import flash.filters.GlowFilter;
   import flash.geom.Matrix;
   import flash.geom.Point;
   import flash.system.System;
   import flash.text.TextField;
   import flash.text.TextFormat;
   import flash.ui.Keyboard;
   import flash.utils.ByteArray;
   import flash.utils.Dictionary;
   import flash.utils.Endian;
   import flash.utils.Timer;
   import flash.utils.getTimer;

   /**
    * Phase 1 (Matches) + Phase 2 (Menus / CSS / SSS / Pause / Results)
    * DXGI Hardware VSync Compositor Host + Full 3-Pillar In-Game Benchmark GUI.
    *
    * Pillars accelerated natively in DxgiCompositorANE (x86 & x64):
    *   1. Rendering: DXGI 1.2 Flip-Model VSync, GPU Sprite Batcher (submitSprites),
    *      Sea of Stars Dynamic Lighting, Soft Fighter Shadows, 4-Pass HDR Gaussian Bloom.
    *   2. Collision & Hot Math: Native C++ Hitbox/Hurtbox Solver (solveHitboxes) &
    *      Stage Ground Raycast Solver (solveStageGround) via packed ByteArrays (zero AS3 GC).
    *   3. Pixel & Asset Work: Native C++ In-Place Palette Remap (remapBitmapPalette) &
    *      Background C++ Thread Async File I/O (asyncReadFile / pollAsyncRead).
    *
    * Hotkeys:
    *   F8  - Toggle DXGI ANE ON / OFF (instant side-by-side vs Adobe AIR!)
    *   F9  - Toggle Sea of Stars Dynamic Lighting + HDR Bloom ON / OFF
    *   F10 - Toggle In-Game DXGI Benchmark & AIR-Killer Stress Test Panel
    *   F11 - Toggle Fullscreen (FULL_SCREEN_INTERACTIVE) / Windowed (NORMAL)
    */
   public class DxgiCompositorHost
   {
      private static const STAGE_W:int = 640;
      private static const STAGE_H:int = 360;
      private static const LOGICAL_W:int = 1280;
      private static const LOGICAL_H:int = 720;
      private static const SCALE_X:Number = 2.0; // 1280 / 640 (exact 2x HD!)
      private static const SCALE_Y:Number = 2.0; // 720 / 360

      private static var s_booted:Boolean = false;
      private static var s_initOk:Boolean = false;
      private static var s_attached:Boolean = false;
      private static var s_enabled:Boolean = true; // Always ON: unified DXGI native window in Windowed & Fullscreen!
      private static var s_fsAutoWoke:Boolean = false;
      private static var s_lastFsToggleMs:int = 0;
      private static var s_lightingOn:Boolean = false; // Default OFF for razor-sharp pixel art; F9 toggles Bloom+Lighting!
      private static var s_panelOpen:Boolean = false;
      private static var s_stage:Stage = null;

      private static var s_activeStageData:StageData = null;
      private static var s_prevDamages:Array = [];
      private static var s_hitFlashes:Array = [];

      private static var s_frameBmd:BitmapData = null;      // 960x540 HD for normal menus & 1-4P matches
      private static var s_matchBmd:BitmapData = null;      // 960x540 (1.5x HD) for 1-4P gameplay
      private static var s_fastBmd:BitmapData = null;       // 640x360 (1.0x native) for heavy 77-icon CSS & 8P Smash!
      private static var s_lightsBa:ByteArray = null;
      private static var s_shadowsBa:ByteArray = null;
      private static var s_spritesBa:ByteArray = null;
      private static var s_texSpritesBa:ByteArray = null;
      private static var s_ptZero:Point = new Point(0, 0);
      private static var s_drawMat:Matrix = new Matrix(SCALE_X, 0, 0, SCALE_Y, 0, 0);
      private static var s_matchMat:Matrix = new Matrix(SCALE_X, 0, 0, SCALE_Y, 0, 0);
      private static var s_fastMat:Matrix = new Matrix(1.0, 0, 0, 1.0, 0, 0);

      // Pillar 1 Full Offload: Optional Fighter Frame -> D3D11 VRAM Texture Cache
      // Default OFF so Palette Maker costume recolors & dynamic shaders never flash!
      private static var s_gpuFighterOffload:Boolean = false;
      private static var s_texIdMap:Object = {};     // frameKey -> {id, ox, oy, w, h}
      private static var s_nextTexId:int = 1;
      private static var s_cachedTexCount:int = 0;
      private static var s_offloadedFighters:int = 0;

      // Pillar 2 & 3 benchmark buffers
      private static var s_hitBa:ByteArray = null;
      private static var s_hurtBa:ByteArray = null;
      private static var s_pairOutBa:ByteArray = null;
      private static var s_palBmd:BitmapData = null;
      private static var s_palLutBa:ByteArray = null;
      private static var s_lastCollMs:Number = 0;
      private static var s_lastPalMs:Number = 0;
      private static var s_lastHitCount:int = 0;

      // Frame pacing telemetry
      private static var s_lastTickMs:int = 0;
      private static var s_fpsEma:Number = 30.0;
      private static var s_dtEma:Number = 33.3;
      private static var s_dtMaxWindow:Number = 33.3;
      private static var s_drawMsEma:Number = 0.0;
      private static var s_presentMsEma:Number = 0.0;
      private static var s_outsideMsEma:Number = 0.0;
      private static var s_lastFrameEndMs:int = 0;
      private static var s_tickCount:int = 0;
      private static var s_attachRetries:int = 0;
      private static var s_stagePollTimer:Timer = null;

      // Stress Test ("AIR Killer" recreated inside real SSF2)
      // 0 = Normal SSF2
      // 1 = FX Storm (80 glowing orbs: GPU Sprite Batcher vs Flash GlowFilter)
      // 2 = FULL 3-PILLAR AIR KILLER (160 glowing orbs + 6,400 hitbox checks + 256x256 palette remap)
      private static var s_stressMode:int = 0;
      private static var s_stressLayer:Sprite = null;
      private static var s_orbs:Array = [];
      private static var s_filtersApplied:Boolean = false;

      // 20-Different-Fighter Live Test inside real SSF2 (REAL Character instances!)
      private static var s_fighters20Layer:Sprite = null;
      private static var s_fighters20:Array = []; // Array of spawned real Character instances
      private static var s_fighters20Loading:Boolean = false;
      private static var s_fighters20Loaded:Boolean = false;

      // In-game Benchmark GUI Overlay (attached to s_stage, NEVER touching Main.Root!)
      private static var s_uiRoot:Sprite = null;
      private static var s_panel:Sprite = null;
      private static var s_pillBtn:Sprite = null;
      private static var s_pillLabel:TextField = null;
      private static var s_statsTf:TextField = null;
      private static var s_btnDxgi:Sprite = null;
      private static var s_btnDxgiTf:TextField = null;
      private static var s_btnLight:Sprite = null;
      private static var s_btnLightTf:TextField = null;
      private static var s_btnFs:Sprite = null;
      private static var s_btnFsTf:TextField = null;
      private static var s_btnStress0:Sprite = null;
      private static var s_btnStress1:Sprite = null;
      private static var s_btnStress2:Sprite = null;

      // Automated verification script (expansions/state/dxgi_test.json)
      private static var s_testCfg:Object = null;
      private static var s_testLoaded:Boolean = false;
      private static var s_testPhase:int = 0;
      private static var s_testTimer:int = 0;
      private static var s_testMatchFrames:int = 0;
      private static var s_testAirFpsSum:Number = 0;
      private static var s_testAirFpsN:int = 0;
      private static var s_testDxgiFpsSum:Number = 0;
      private static var s_testDxgiFpsN:int = 0;
      private static var s_testMenuCaptured:Boolean = false;
      private static var s_burstWinIdx:int = 0;
      private static var s_burstFsIdx:int = 0;

      // 20-Test Windowed Visual Benchmark Suite
      private static var s_suiteActive:Boolean = false;
      private static var s_suiteQueue:Array = [];
      private static var s_suiteIdx:int = 0;
      private static var s_suitePhase:int = 0; // 0=waitReady, 1=running, 2=holdingResult
      private static var s_suiteCurId:int = 0;
      private static var s_suiteFrame:int = 0;
      private static var s_suiteDur:int = 60;
      private static var s_suiteHold:int = 0;
      private static var s_suiteDts:Array = [];
      private static var s_suiteDrawSum:Number = 0;
      private static var s_suitePresSum:Number = 0;
      private static var s_suiteSampleN:int = 0;
      private static var s_suiteAirFpsSum:Number = 0;
      private static var s_suiteAirN:int = 0;
      private static var s_suiteDxgiFpsSum:Number = 0;
      private static var s_suiteDxgiN:int = 0;
      private static var s_suiteMemStart:Number = 0;
      private static var s_suiteAsyncDone:Boolean = false;
      private static var s_suiteAsyncBytes:int = 0;
      private static var s_suiteRayMs:Number = 0;
      private static var s_suiteRayBaQ:ByteArray = null;
      private static var s_suiteRayBaP:ByteArray = null;
      private static var s_suiteRayBaO:ByteArray = null;
      private static var s_suiteAsyncBa:ByteArray = null;
      private static var s_suiteFxLayer:Sprite = null;
      private static var s_suiteHud:Sprite = null;
      private static var s_suiteTopBg:Shape = null;
      private static var s_suiteTopTitle:TextField = null;
      private static var s_suiteTopInfo:TextField = null;
      private static var s_suiteProgBar:Shape = null;
      private static var s_suiteResBox:Shape = null;
      private static var s_suiteResLabel:TextField = null;
      private static var s_suiteResDetail:TextField = null;
      private static var s_suitePassCount:int = 0;
      private static var s_suiteFailCount:int = 0;
      private static var s_suiteSavedRootSx:Number = 1.0;
      private static var s_suiteSavedRootSy:Number = 1.0;
      private static var s_suiteSavedRootX:Number = 0.0;
      private static var s_suiteSavedRootY:Number = 0.0;
      private static var s_suiteCssPicks:int = 0;
      private static var s_cachedCssObj:Object = null;
      private static var s_suite30Ready:Boolean = true;
      private static var s_suiteStartMs:int = 0;
      private static var s_tickStartMs:int = 0;
      private static var s_engineMsEma:Number = 0.0;
      private static var s_prof31Hooked:Boolean = false;
      private static var s_prof31Sums:Array = [0, 0, 0, 0];
      private static var s_prof31EngSums:Array = [0, 0, 0, 0];
      private static var s_prof31Counts:Array = [0, 0, 0, 0];

      // Level 1 (StageData.PERFORMALL) + Level 2 (Character.PERFORMALL) exact ms accumulators
      public static var PROF_ACTIVE:Boolean = false;
      public static var PROF_FRAMES:int = 0;
      public static var PROF_TOTAL:int = 0;
      public static var PROF_CHAR:int = 0;
      public static var PROF_COLL:int = 0;
      public static var PROF_FX:int = 0;
      public static var PROF_HUDCAM:int = 0;
      public static var PROF_C_PRE:int = 0;
      public static var PROF_C_AI:int = 0;
      public static var PROF_C_GROUND:int = 0;
      public static var PROF_C_ACT:int = 0;
      public static var PROF_C_POST:int = 0;

      // C++ ANE Broadphase Pair Solver for StageData.runAttackCollisionTests (#1 optimization!)
      private static var s_cppNearMap:flash.utils.Dictionary = new flash.utils.Dictionary(true);
      private static var s_cppNearReady:Boolean = false;
      public static var CPP_BROADPHASE_ENABLED:Boolean = true;
      public static var CPP_PAIRS_TOTAL:int = 0;
      public static var CPP_PAIRS_KEPT:int = 0;

      public static function buildCppBroadphase(chars:*) : void
      {
         s_cppNearReady = false;
         // Gate to >= 6 fighters: for 2P-4P (2-12 pairs), pure AS3 is faster than ByteArray+ANE marshaling!
         if (!CPP_BROADPHASE_ENABLED || !s_attached || !chars || chars.length < 6) return;
         var n:int = chars.length;
         s_hitBa.position = 0; s_hitBa.length = 0;
         s_hurtBa.position = 0; s_hurtBa.length = 0;
         if (!s_cppNearMap) s_cppNearMap = new flash.utils.Dictionary(true);
         for (var i:int = 0; i < n; i++)
         {
            var ch:* = chars[i];
            if (!ch || !ch.MC) continue;
            var cx:Number = Number(ch.MC.x);
            var cy:Number = Number(ch.MC.y);
            // Tight 85px half-extent covers melee/grab/shield reach while culling ~50-65% of distant pairs!
            s_hitBa.writeFloat(i); s_hitBa.writeFloat(i); s_hitBa.writeFloat(cx); s_hitBa.writeFloat(cy); s_hitBa.writeFloat(85.0); s_hitBa.writeFloat(85.0);
            s_hurtBa.writeFloat(i); s_hurtBa.writeFloat(i); s_hurtBa.writeFloat(cx); s_hurtBa.writeFloat(cy); s_hurtBa.writeFloat(85.0); s_hurtBa.writeFloat(85.0);
            var existingArr:Array = s_cppNearMap[ch] as Array;
            if (existingArr != null) { existingArr.length = 0; }
            else { s_cppNearMap[ch] = []; }
         }
         var pairs:int = DxgiCompositor.solveHitboxes(s_hitBa, s_hurtBa, s_pairOutBa);
         CPP_PAIRS_TOTAL += n * (n - 1);
         CPP_PAIRS_KEPT += pairs;
         s_pairOutBa.position = 0;
         for (var p:int = 0; p < pairs; p++)
         {
            var aIdx:int = int(s_pairOutBa.readFloat());
            var bIdx:int = int(s_pairOutBa.readFloat());
            s_pairOutBa.readFloat(); // cx
            s_pairOutBa.readFloat(); // cy
            if (aIdx >= 0 && aIdx < n && bIdx >= 0 && bIdx < n && aIdx != bIdx)
            {
               var arr:Array = s_cppNearMap[chars[aIdx]] as Array;
               if (arr != null) arr.push(chars[bIdx]);
            }
         }
         s_cppNearReady = true;
      }

      public static function getCppNearChars(selfCh:*, fallbackAll:*) : *
      {
         if (!s_cppNearReady) return fallbackAll;
         var arr:Array = s_cppNearMap[selfCh] as Array;
         return (arr != null) ? arr : fallbackAll;
      }

      public static function resetProfAcc() : void
      {
         PROF_FRAMES = 0; PROF_TOTAL = 0; PROF_CHAR = 0; PROF_COLL = 0; PROF_FX = 0; PROF_HUDCAM = 0;
         PROF_C_PRE = 0; PROF_C_AI = 0; PROF_C_GROUND = 0; PROF_C_ACT = 0; PROF_C_POST = 0;
      }

      public static function dumpProfAcc() : void
      {
         var n:Number = Math.max(1, PROF_FRAMES);
         var tot:Number = PROF_TOTAL / n;
         var ch:Number  = PROF_CHAR / n;
         var co:Number  = PROF_COLL / n;
         var fx:Number  = PROF_FX / n;
         var hc:Number  = PROF_HUDCAM / n;
         var oth:Number = Math.max(0, tot - (ch + co + fx + hc));
         var cPre:Number = PROF_C_PRE / n;
         var cAi:Number  = PROF_C_AI / n;
         var cGnd:Number = PROF_C_GROUND / n;
         var cAct:Number = PROF_C_ACT / n;
         var cPst:Number = PROF_C_POST / n;
         var cOth:Number = Math.max(0, ch - (cPre + cAi + cGnd + cAct + cPst));
         GameLogCtl.write("[DXGI-PIE] FRAMES=" + PROF_FRAMES + " | TOTAL_PERFORMALL=" + tot.toFixed(1) + "ms | dtEma=" + s_dtEma.toFixed(1) + "ms");
         GameLogCtl.write("[DXGI-PIE]   1_CHARACTERS_30x=" + ch.toFixed(1) + "ms | 2_ATTACK_COLLISIONS=" + co.toFixed(1) + "ms | 3_FX_STAGE_PRJ_ITEMS=" + fx.toFixed(1) + "ms | 4_HUD_CAM=" + hc.toFixed(1) + "ms | 5_OTHER=" + oth.toFixed(1) + "ms");
         GameLogCtl.write("[DXGI-PIE]   CHAR_SPLIT -> PRE_ANIM=" + cPre.toFixed(1) + "ms | AI_GETKEY=" + cAi.toFixed(1) + "ms | GROUND_COLL=" + cGnd.toFixed(1) + "ms | ACTIONS_PUSH_WALLS=" + cAct.toFixed(1) + "ms | POST_SCRIPTS=" + cPst.toFixed(1) + "ms | CHAR_OTHER=" + cOth.toFixed(1) + "ms");
      }

      public static function boot() : void
      {
         if (s_booted) return;
         s_booted = true;
         try
         {
            var ok:Boolean = DxgiCompositor.initialize();
            s_initOk = ok;
            GameLogCtl.write("[DXGI] init ok=" + ok + (ok ? "" : (" err=" + DxgiCompositor.getLastError())));
            if (!ok) return;

            s_frameBmd = new BitmapData(LOGICAL_W, LOGICAL_H, false, 0x000000);
            s_matchBmd = new BitmapData(LOGICAL_W, LOGICAL_H, false, 0x000000);
            s_fastBmd = new BitmapData(STAGE_W, STAGE_H, false, 0x000000);
            s_lightsBa = new ByteArray(); s_lightsBa.endian = Endian.LITTLE_ENDIAN;
            s_shadowsBa = new ByteArray(); s_shadowsBa.endian = Endian.LITTLE_ENDIAN;
            s_spritesBa = new ByteArray(); s_spritesBa.endian = Endian.LITTLE_ENDIAN;
            s_texSpritesBa = new ByteArray(); s_texSpritesBa.endian = Endian.LITTLE_ENDIAN;

            // Pre-allocate Pillar 2 & 3 native buffers (zero GC per frame!)
            s_hitBa = new ByteArray(); s_hitBa.endian = Endian.LITTLE_ENDIAN;
            s_hurtBa = new ByteArray(); s_hurtBa.endian = Endian.LITTLE_ENDIAN;
            s_pairOutBa = new ByteArray(); s_pairOutBa.endian = Endian.LITTLE_ENDIAN;
            s_pairOutBa.length = 4096 * 4 * 4;

            s_palBmd = new BitmapData(256, 256, true, 0xFF804020);
            s_palLutBa = new ByteArray(); s_palLutBa.endian = Endian.LITTLE_ENDIAN;
            for (var i:int = 0; i < 256; i++)
            {
               // Warm gold/blue alt-costume gradient LUT
               var r:uint = uint(Math.min(255, i * 1.1));
               var g:uint = uint(Math.min(255, (255 - i) * 0.7 + 40));
               var b:uint = uint(Math.min(255, i * 0.6 + 80));
               s_palLutBa.writeUnsignedInt(0xFF000000 | (r << 16) | (g << 8) | b);
            }

            loadTestConfig();
            if (s_testCfg != null && s_testCfg.load30Roster)
            {
               try
               {
                  ModHost.addHook(ModHooks.QUEUE_MATCH_RESOURCES, function(ev:Object):void {
                     if (!ev || !ev.queue) return;
                     var r30:Array = [
                        "mario", "sonic", "link", "goku", "pikachu", "fox", "samus", "kirby",
                        "marth", "ichigo", "naruto", "megaman", "peach", "donkeykong", "luigi",
                        "captainfalcon", "ness", "jigglypuff", "zelda", "bowser",
                        "falco", "ganondorf", "dedede", "lucario", "luffy",
                        "metaknight", "pacman", "blackmage", "bomberman", "bandanadee"
                     ];
                     for (var ri:int = 0; ri < r30.length; ri++) ev.queue(r30[ri]);
                     GameLogCtl.write("[DXGI-30P] Queued all 30 distinct characters in QUEUE_MATCH_RESOURCES!");
                  });
               }
               catch (eHk:*) { GameLogCtl.write("[DXGI-30P] hook err: " + eHk); }
            }
            tryHookStage();
         }
         catch (e:Error)
         {
            GameLogCtl.write("[DXGI] boot ERR: " + e + " " + e.getStackTrace());
         }
      }

      public static function onMatchInit(sd:StageData) : void
      {
         try
         {
            s_activeStageData = sd;
            s_prevDamages = [];
            s_hitFlashes = [];
            s_testMatchFrames = 0;
            GameLogCtl.write("[DXGI] Phase 1 active (matchInit) sd=" + (sd != null));
         }
         catch (e:Error)
         {
            GameLogCtl.write("[DXGI] onMatchInit ERR: " + e);
         }
      }

      public static function onMatchDeinit() : void
      {
         s_activeStageData = null;
         s_prevDamages = [];
         s_hitFlashes = [];
         GameLogCtl.write("[DXGI] Phase 2 active (matchDeinit)");
      }

      private static function loadTestConfig() : void
      {
         if (s_testLoaded) return;
         s_testLoaded = true;
         try
         {
            var f:File = File.applicationDirectory.resolvePath("expansions/state/dxgi_test.json");
            if (f && f.exists)
            {
               var fs:FileStream = new FileStream();
               fs.open(f, FileMode.READ);
               var txt:String = fs.readUTFBytes(fs.bytesAvailable);
               fs.close();
               s_testCfg = JSON.parse(txt);
               GameLogCtl.write("[DXGI-TEST] loaded dxgi_test.json");
            }
         }
         catch (e:Error)
         {
            GameLogCtl.write("[DXGI-TEST] config parse err: " + e);
         }
      }

      private static function tryHookStage() : void
      {
         try
         {
            if (s_stage != null) return;
            if (Main.Root != null && Main.Root.stage != null)
            {
               if (s_stagePollTimer != null)
               {
                  s_stagePollTimer.stop();
                  s_stagePollTimer = null;
               }
               s_stage = Main.Root.stage;
               s_stage.addEventListener(Event.ENTER_FRAME, onEnterFrame, false, -100);
               s_stage.addEventListener(Event.RESIZE, onStageResize);
               s_stage.addEventListener(FullScreenEvent.FULL_SCREEN, onAirFullScreen, false, 99999);
               // Capture-phase max priority so Ctrl+F & ESC are always intercepted before SSF2's Main.as!
               s_stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyDown, true, 99999);
               s_stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyDown, false, 99999);
               s_lastTickMs = getTimer();
               // Floating DXGI menu pill intentionally disabled for clean always-on presentation
               GameLogCtl.write("[DXGI] Stage hooked (" + s_stage.stageWidth + "x" + s_stage.stageHeight + ")");
               tryAttach();
            }
            else if (s_stagePollTimer == null)
            {
               s_stagePollTimer = new Timer(100);
               s_stagePollTimer.addEventListener(TimerEvent.TIMER, function(te:TimerEvent):void
               {
                  tryHookStage();
               });
               s_stagePollTimer.start();
            }
         }
         catch (e:Error)
         {
            GameLogCtl.write("[DXGI] tryHookStage ERR: " + e + " " + e.getStackTrace());
         }
      }

      private static function tryAttach() : void
      {
         if (s_attached || !s_initOk) return;
         // Auto-bypass DXGI Compositor on low-power integrated GPUs (e.g. Intel UHD 128MB, WARP, <=512MB VRAM)
         // so 15W ultrabook CPUs don't get power-throttled or starved of RAM bandwidth; native AIR + perf_boost + Mesh3D 3D stages all run natively!
         var forceLow:Boolean = Boolean(s_testCfg != null && s_testCfg.forceDxgiOnLowGpu);
         if (!forceLow && DxgiCompositor.isLowPowerGpu())
         {
            s_initOk = false;
            s_enabled = false;
            ModHost.dxgiCompositorActive = false;
            GameLogCtl.write("[DXGI] Low-power iGPU detected — auto-bypassing DXGI compositor (native AIR + perf_boost active; 3D stages still enabled)");
            return;
         }
         s_attachRetries++;
         var ok:Boolean = DxgiCompositor.attachWindow(LOGICAL_W, LOGICAL_H);
         if (ok)
         {
            s_attached = true;
            ModHost.dxgiCompositorActive = true;
            GameLogCtl.write("[DXGI] attached Hidden NativeWindow (0% idle in Windowed) on attempt " + s_attachRetries);
            // If SSF2 launched directly into AIR Fullscreen (saved Options setting), hand off seamlessly to DXGI Fullscreen!
            if (s_stage != null && s_stage.displayState != StageDisplayState.NORMAL)
            {
               GameLogCtl.write("[DXGI] Detected AIR Fullscreen on launch — handing off to DXGI GPU Fullscreen");
               try { s_stage.displayState = StageDisplayState.NORMAL; } catch (eFs0:*) {}
               enterDxgiFullscreen();
            }
         }
      }

      private static function onAirFullScreen(ev:FullScreenEvent) : void
      {
         if (!ev || !ev.fullScreen || !s_attached) return;
         if (s_testCfg != null && s_testCfg.suiteAneOff) return;
         if (DxgiCompositor.isFullscreen()) return;
         // Intercept AIR entering fullscreen (e.g. SSF2 Options menu or startup) -> hand off to DXGI GPU Fullscreen!
         GameLogCtl.write("[DXGI] Intercepted AIR FullScreenEvent — handing off to DXGI GPU Fullscreen");
         try { if (s_stage != null) s_stage.displayState = StageDisplayState.NORMAL; } catch (eFs1:*) {}
         enterDxgiFullscreen();
      }

      private static function enterDxgiFullscreen() : void
      {
         if (!s_attached) return;
         s_fsAutoWoke = true;
         s_enabled = true;
         DxgiCompositor.setFullscreen(true);
         updateButtonStyles();
      }

      private static function exitDxgiFullscreen() : void
      {
         if (s_stage != null && s_stage.displayState != StageDisplayState.NORMAL)
         {
            try { s_stage.displayState = StageDisplayState.NORMAL; } catch (eFs2:*) {}
         }
         if (s_attached && DxgiCompositor.isFullscreen())
         {
            DxgiCompositor.setFullscreen(false);
         }
         s_fsAutoWoke = false;
         s_enabled = true; // Keep unified DXGI compositor always ON in windowed mode!
         if (Main.Root != null)
         {
            Main.Root.alpha = 1.0;
            Main.Root.visible = true;
         }
         updateButtonStyles();
      }

      private static function onStageResize(ev:Event) : void
      {
         if (s_attached) DxgiCompositor.syncSize();
         updateButtonStyles();
      }

      private static function onKeyDown(ev:KeyboardEvent) : void
      {
         if (ev.keyCode == Keyboard.ESCAPE)
         {
            var isFsNow:Boolean = (s_attached && DxgiCompositor.isFullscreen())
               || (s_stage != null && s_stage.displayState != StageDisplayState.NORMAL);
            if (isFsNow)
            {
               ev.stopImmediatePropagation();
               ev.preventDefault();
               toggleFullscreen();
               return;
            }
         }
         if (ev.ctrlKey && (ev.keyCode == 70 || ev.keyCode == Keyboard.F))
         {
            // Intercept SSF2's Ctrl+F before Main.as calls AIR fullscreen on the off-screen HWND!
            ev.stopImmediatePropagation();
            ev.preventDefault();
            toggleFullscreen();
            return;
         }
         if (ev.keyCode == Keyboard.F11) { ev.stopImmediatePropagation(); ev.preventDefault(); toggleFullscreen(); }
      }

      public static function setDxgiEnabled(val:Boolean) : void
      {
         s_enabled = val;
         if (!s_enabled && Main.Root != null)
         {
            Main.Root.alpha = 1.0; // Restore Adobe AIR software rendering immediately when DXGI is OFF!
            Main.Root.visible = true;
         }
         if (s_attached)
         {
            try { DxgiCompositor.setOverlayVisible(s_enabled); } catch (e0:*) { GameLogCtl.write("[DXGI] visErr=" + e0); }
            if (!s_enabled)
            {
               try { DxgiCompositor.submitSprites(null); } catch (e1:*) { GameLogCtl.write("[DXGI] subErr=" + e1); }
               try { DxgiCompositor.submitTexturedSprites(null); } catch (e1b:*) {}
            }
         }
         try { syncStressLayerMode(); } catch (e2:*) { GameLogCtl.write("[DXGI] syncErr=" + e2); }
         try { updateButtonStyles(); } catch (e3:*) {}
         GameLogCtl.write("[DXGI] Compositor enabled=" + s_enabled);
      }

      public static function toggleFullscreen() : void
      {
         try
         {
            var nowMs:int = getTimer();
            if (nowMs - s_lastFsToggleMs < 200) return;
            s_lastFsToggleMs = nowMs;
            var isCurrentlyFs:Boolean = (s_attached && DxgiCompositor.isFullscreen())
               || (s_stage != null && s_stage.displayState != StageDisplayState.NORMAL);
            if (s_attached)
            {
               if (isCurrentlyFs)
               {
                  exitDxgiFullscreen();
               }
               else
               {
                  enterDxgiFullscreen();
               }
               GameLogCtl.write("[DXGI] Native Fullscreen=" + (!isCurrentlyFs) + " enabled=" + s_enabled);
               return;
            }
            if (!s_stage) return;
            s_stage.displayState = isCurrentlyFs
               ? StageDisplayState.NORMAL
               : StageDisplayState.FULL_SCREEN_INTERACTIVE;
            updateButtonStyles();
         }
         catch (e:Error)
         {
            GameLogCtl.write("[DXGI] toggleFullscreen err: " + e);
         }
      }

      public static function setPanelOpen(open:Boolean) : void
      {
         s_panelOpen = open;
         if (s_panel) s_panel.visible = s_panelOpen;
         updateButtonStyles();
      }

      public static function setStressMode(mode:int) : void
      {
         if (mode < 0) mode = 0;
         if (mode > 2) mode = 2;
         s_stressMode = mode;
         if (mode == 0) clear20Fighters();
         else if (mode == 1) spawn20DifferentFighters();
         try { rebuildStressOrbs(); } catch (e1:*) { GameLogCtl.write("[DXGI] orbErr=" + e1); }
         if (s_stressMode == 0 && s_attached) { try { DxgiCompositor.submitSprites(null); } catch (e2:*) {} }
         try { updateButtonStyles(); } catch (e3:*) {}
         GameLogCtl.write("[DXGI] StressMode=" + s_stressMode + " orbs=" + s_orbs.length);
      }

      public static function spawn20DifferentFighters() : void
      {
         if (s_fighters20Loading || s_fighters20Loaded || !s_activeStageData) return;
         s_fighters20Loading = true;
         var roster:Array = [
            "mario", "sonic", "link", "goku", "pikachu",
            "fox", "samus", "kirby", "marth", "ichigo",
            "naruto", "megaman", "peach", "dk", "luigi",
            "captainfalcon", "ness", "jigglypuff", "zelda", "bowser",
            "yoshi", "wario", "meta_knight", "tails", "knuckles"
         ];
         try
         {
            // Skip characters already present in the match so all 20 are distinct!
            var existingMap:Object = {};
            var existingCount:int = 0;
            try
            {
               var curChars:* = s_activeStageData.Characters;
               if (curChars)
               {
                  existingCount = curChars.length;
                  for (var ei:int = 0; ei < curChars.length; ei++)
                  {
                     var ec:* = curChars[ei];
                     if (ec && ec.StatsName) existingMap[String(ec.StatsName).toLowerCase()] = true;
                  }
               }
            }
            catch (eEx:*) {}

            var needed:int = Math.max(0, 20 - existingCount);
            var pickList:Array = [];
            var queuedCount:int = 0;
            for (var i:int = 0; i < roster.length && pickList.length < needed; i++)
            {
               var cid:String = roster[i];
               if (existingMap[cid]) continue;
               var r:* = ResourceManager.getResourceByID(cid, false);
               if (r == null) continue;
               pickList.push(cid);
               if (!r.Loaded)
               {
                  var tmpPs:PlayerSetting = new PlayerSetting();
                  tmpPs.character = cid;
                  tmpPs.human = false;
                  tmpPs.exist = true;
                  ResourceManager.queuePlayerCharacterResource(tmpPs, existingCount + pickList.length - 1);
                  queuedCount++;
               }
            }
            GameLogCtl.write("[DXGI-20F] Existing real chars=" + existingCount + ", queued " + queuedCount + " additional Character SWFs (spawning " + pickList.length + " real AI Characters)...");
            if (queuedCount > 0)
            {
               ResourceManager.load({
                  flushUnused: false,
                  oncomplete: function():void { attach20RealCharacters(pickList); }
               });
            }
            else
            {
               attach20RealCharacters(pickList);
            }
         }
         catch (e:*)
         {
            s_fighters20Loading = false;
            GameLogCtl.write("[DXGI-20F] load ERR: " + e);
         }
      }

      private static function attach20RealCharacters(pickList:Array) : void
      {
         s_fighters20Loading = false;
         var sd:StageData = s_activeStageData;
         if (!sd) return;
         s_fighters20 = [];

         // Anchor spawn coordinates to the real stage center (using P1's position as reference)
         var centerX:Number = 0;
         var baseY:Number = -60;
         try
         {
            if (sd.Characters && sd.Characters.length > 0 && sd.Characters[0].MC)
            {
               centerX = Number(sd.Characters[0].MC.x);
               baseY = Number(sd.Characters[0].MC.y) - 20;
            }
         }
         catch (ePos:*) {}

         var nextSlot:int = 5;
         try
         {
            if (sd.Players && sd.Players.length >= nextSlot) nextSlot = sd.Players.length + 1;
         }
         catch (ePl:*) {}

         var charCls:Class = ModHost.resolveClass(Character);
         var spawned:int = 0;
         var loggedStack:Boolean = false;
         for (var i:int = 0; i < pickList.length; i++)
         {
            var cid:String = pickList[i];
            try
            {
               var st:* = Stats.getStats(cid);
               if (!st) continue;
               var slotNum:int = nextSlot++;
               st.importData({
                  "player_id": slotNum,
                  "shieldType": "shieldcpu",
                  "stamina": 0
               });
               var ps:PlayerSetting = new PlayerSetting();
               ps.character = cid;
               ps.human = false;
               ps.exist = true;
               ps.level = 7;
               ps.team = -1;
               ps.lives = 99;
               ps.costume = -1;
               var offsetIdx:int = i - int(pickList.length / 2);
               var sx:Number = centerX + offsetIdx * 18.0;
               var sy:Number = baseY - (i % 3) * 35.0;
               ps.x_start = sx;
               ps.y_start = sy;
               ps.x_respawn = centerX;
               ps.y_respawn = baseY - 60;
               ps.facingRight = (i % 2 == 0);

               try { sd.deactivateCharacters(); } catch (eDe:*) {}
               var ch:Character = new charCls(st, ps, sd);
               try { sd.activateCharacters(); } catch (eAc:*) {}
               s_fighters20.push(ch);
               spawned++;
            }
            catch (eSpawn:*)
            {
               try { sd.activateCharacters(); } catch (eAc2:*) {}
               if (!loggedStack && eSpawn is Error)
               {
                  loggedStack = true;
                  GameLogCtl.write("[DXGI-20F] spawn ERR cid=" + cid + ": " + Error(eSpawn).getStackTrace());
               }
               else
               {
                  GameLogCtl.write("[DXGI-20F] spawn ERR cid=" + cid + ": " + eSpawn);
               }
            }
         }
         s_fighters20Loaded = true;
         var totalChars:int = (sd.Characters != null) ? sd.Characters.length : spawned;
         GameLogCtl.write("[DXGI-20F] Spawned " + spawned + " REAL AI Character instances! Total sd.Characters.length=" + totalChars);
      }

      public static function clear20Fighters() : void
      {
         s_fighters20 = [];
         s_fighters20Loaded = false;
      }

      private static function step20Fighters() : void
      {
         // Real Character instances are stepped directly by SSF2's StageData engine loop!
         // (Also feed their real positions into native C++ solveHitboxes when stressMode==1 for telemetry.)
         if (s_fighters20.length == 0 || !s_activeStageData) return;
         try
         {
            var chars:* = s_activeStageData.Characters;
            if (!chars || chars.length == 0) return;
            s_hitBa.position = 0; s_hitBa.length = 0;
            s_hurtBa.position = 0; s_hurtBa.length = 0;
            for (var i:int = 0; i < chars.length; i++)
            {
               var ch:* = chars[i];
               if (!ch || !ch.MC) continue;
               var cx:Number = Number(ch.MC.x);
               var cy:Number = Number(ch.MC.y);
               s_hitBa.writeFloat(i); s_hitBa.writeFloat(i); s_hitBa.writeFloat(cx); s_hitBa.writeFloat(cy - 20); s_hitBa.writeFloat(20); s_hitBa.writeFloat(22);
               s_hurtBa.writeFloat(i); s_hurtBa.writeFloat(i); s_hurtBa.writeFloat(cx); s_hurtBa.writeFloat(cy - 20); s_hurtBa.writeFloat(18); s_hurtBa.writeFloat(24);
            }
            if (s_attached && s_enabled)
            {
               s_lastHitCount = DxgiCompositor.solveHitboxes(s_hitBa, s_hurtBa, s_pairOutBa);
            }
         }
         catch (e20:*) {}
      }

      private static function rebuildStressOrbs() : void
      {
         if (!s_stressLayer) return;
         while (s_stressLayer.numChildren > 0) s_stressLayer.removeChildAt(0);
         s_orbs = [];
         s_filtersApplied = false;

         var count:int = (s_stressMode == 1) ? 80 : ((s_stressMode == 2) ? 160 : 0);
         var palette:Array = [
            [1.0, 0.35, 0.12, 0xFF591F],
            [0.18, 0.72, 1.0, 0x2EB8FF],
            [1.0, 0.85, 0.22, 0xFFD938],
            [0.85, 0.25, 1.0, 0xD940FF],
            [0.22, 1.0, 0.55, 0x38FF8C]
         ];

         for (var i:int = 0; i < count; i++)
         {
            var c:Array = palette[i % palette.length];
            var rad:Number = (s_stressMode == 2) ? (11 + (i % 5) * 3) : (8 + (i % 4) * 2.5);
            var sp:Sprite = new Sprite();
            sp.mouseEnabled = false;
            sp.mouseChildren = false;
            var g:Graphics = sp.graphics;
            g.beginFill(uint(c[3]), 0.32); g.drawCircle(0, 0, rad * 1.45); g.endFill();
            g.beginFill(uint(c[3]), 0.85); g.drawCircle(0, 0, rad * 0.78); g.endFill();
            g.beginFill(0xFFFFFF, 0.96);   g.drawCircle(0, 0, rad * 0.36); g.endFill();
            if (s_stressMode == 2)
            {
               g.lineStyle(1.8, uint(c[3]), 0.8);
               g.drawCircle(0, 0, rad * 1.2);
            }
            var ox:Number = 30 + ((i * 97) % (STAGE_W - 60));
            var oy:Number = 30 + ((i * 61) % (STAGE_H - 60));
            sp.x = ox; sp.y = oy;
            s_stressLayer.addChild(sp);

            var ang:Number = (i * 0.6180339) * Math.PI * 2.0;
            var spd:Number = 2.6 + (i % 6) * 0.8;
            s_orbs.push({
               sp: sp, x: ox, y: oy,
               vx: Math.cos(ang) * spd, vy: Math.sin(ang) * spd,
               r: Number(c[0]), g: Number(c[1]), b: Number(c[2]),
               hex: uint(c[3]), rad: rad, phase: i * 0.45, rot: 0
            });
         }
         syncStressLayerMode();
      }

      /**
       * Pillar 1 contrast:
       * - DXGI ON: Flash stress layer is HIDDEN (0 Flash CPU cost!); orbs are rendered in 1 D3D11 GPU instanced draw call + HDR Bloom!
       * - DXGI OFF: Flash stress layer is VISIBLE with GlowFilter + BlurFilter on Adobe AIR's software renderer!
       */
      private static function syncStressLayerMode() : void
      {
         if (!s_stressLayer) return;
         var useFlashSoftware:Boolean = (!s_enabled && s_stressMode > 0);
         s_stressLayer.visible = useFlashSoftware;
         if (useFlashSoftware == s_filtersApplied && s_orbs.length > 0) return;
         s_filtersApplied = useFlashSoftware;
         for (var i:int = 0; i < s_orbs.length; i++)
         {
            var o:Object = s_orbs[i];
            var sp:Sprite = o.sp as Sprite;
            if (!sp) continue;
            if (useFlashSoftware)
            {
               sp.filters = (s_stressMode == 2)
                  ? [new GlowFilter(uint(o.hex), 0.95, 20, 20, 2.2, 2), new BlurFilter(4, 4, 1)]
                  : [new GlowFilter(uint(o.hex), 0.85, 14, 14, 1.8, 2)];
            }
            else
            {
               sp.filters = [];
            }
         }
      }

      private static function stepStressAndBenchmarks() : void
      {
         if (s_orbs.length > 0)
         {
            var useGpuBatch:Boolean = (s_enabled && s_attached);
            if (useGpuBatch)
            {
               s_spritesBa.position = 0;
               s_spritesBa.length = 0;
            }
            for (var i:int = 0; i < s_orbs.length; i++)
            {
               var o:Object = s_orbs[i];
               o.x += o.vx; o.y += o.vy;
               if (o.x < 16 || o.x > STAGE_W - 16) { o.vx = -o.vx; o.x = Math.max(16, Math.min(STAGE_W - 16, o.x)); }
               if (o.y < 16 || o.y > STAGE_H - 16) { o.vy = -o.vy; o.y = Math.max(16, Math.min(STAGE_H - 16, o.y)); }
               o.phase += 0.14;
               o.rot += (i % 2 == 0) ? 0.08 : -0.08;
               var sc:Number = 0.88 + Math.sin(o.phase) * 0.20;
               if (useGpuBatch)
               {
                  // 10 floats: x, y, rad, rot, r, g, b, a, glow, shape (in 960x540 logical space)
                  s_spritesBa.writeFloat(o.x * SCALE_X);
                  s_spritesBa.writeFloat(o.y * SCALE_Y);
                  s_spritesBa.writeFloat(o.rad * sc * 1.9);
                  s_spritesBa.writeFloat(o.rot);
                  s_spritesBa.writeFloat(o.r);
                  s_spritesBa.writeFloat(o.g);
                  s_spritesBa.writeFloat(o.b);
                  s_spritesBa.writeFloat(0.92);
                  s_spritesBa.writeFloat(s_lightingOn ? 1.45 : 0.45);
                  s_spritesBa.writeFloat(s_stressMode == 2 ? 1.0 : 0.0);
               }
               else
               {
                  var sp:Sprite = o.sp as Sprite;
                  if (sp) { sp.x = o.x; sp.y = o.y; sp.rotation = o.rot * 57.3; sp.scaleX = sc; sp.scaleY = sc; }
               }
            }
            if (useGpuBatch) DxgiCompositor.submitSprites(s_spritesBa);
         }

         // Pillar 2 (Collision) + Pillar 3 (Palette Remap) live stress workload in Mode 2!
         if (s_stressMode == 2)
         {
            runCollisionWorkload();
            runPaletteWorkload();
         }
         else
         {
            s_lastCollMs = 0; s_lastPalMs = 0; s_lastHitCount = 0;
         }
      }

      private static function runCollisionWorkload() : void
      {
         const N:int = 80; // 80 x 80 = 6,400 hitbox-vs-hurtbox checks per frame
         var t0:int = getTimer();
         if (s_enabled && s_attached)
         {
            // Native C++ ByteArray solver (zero AS3 object allocations!)
            s_hitBa.position = 0; s_hitBa.length = 0;
            s_hurtBa.position = 0; s_hurtBa.length = 0;
            for (var i:int = 0; i < N; i++)
            {
               var o:Object = s_orbs[i % s_orbs.length];
               s_hitBa.writeFloat(i % 4); s_hitBa.writeFloat(i);
               s_hitBa.writeFloat(o.x); s_hitBa.writeFloat(o.y);
               s_hitBa.writeFloat(18.0); s_hitBa.writeFloat(18.0);
               var o2:Object = s_orbs[(i + 40) % s_orbs.length];
               s_hurtBa.writeFloat((i + 1) % 4); s_hurtBa.writeFloat(i);
               s_hurtBa.writeFloat(o2.x); s_hurtBa.writeFloat(o2.y);
               s_hurtBa.writeFloat(18.0); s_hurtBa.writeFloat(18.0);
            }
            s_lastHitCount = DxgiCompositor.solveHitboxes(s_hitBa, s_hurtBa, s_pairOutBa);
         }
         else
         {
            // Equivalent AS3 nested loop (slow + GC pressure)
            var hits:int = 0;
            for (var a:int = 0; a < N; a++)
            {
               var oa:Object = s_orbs[a % s_orbs.length];
               var ownerA:int = a % 4;
               for (var b:int = 0; b < N; b++)
               {
                  if (ownerA == ((b + 1) % 4)) continue;
                  var ob:Object = s_orbs[(b + 40) % s_orbs.length];
                  if (Math.abs(oa.x - ob.x) <= 36.0 && Math.abs(oa.y - ob.y) <= 36.0) hits++;
               }
            }
            s_lastHitCount = hits;
         }
         s_lastCollMs = getTimer() - t0;
      }

      private static function runPaletteWorkload() : void
      {
         var t0:int = getTimer();
         if (s_enabled && s_attached)
         {
            // Native C++ in-place FREBitmapData2 palette remap (microseconds!)
            DxgiCompositor.remapBitmapPalette(s_palBmd, s_palLutBa);
         }
         else
         {
            // Equivalent AS3 pixel loop (slow CPU work!)
            s_palBmd.lock();
            for (var y:int = 0; y < 128; y++)
            {
               for (var x:int = 0; x < 128; x++)
               {
                  var px:uint = s_palBmd.getPixel32(x, y);
                  var r:uint = (px >> 16) & 0xFF;
                  var g:uint = (px >> 8) & 0xFF;
                  var b:uint = px & 0xFF;
                  var lum:uint = (r * 77 + g * 150 + b * 29) >> 8;
                  s_palBmd.setPixel32(x, y, 0xFF000000 | (lum << 16) | ((255 - lum) << 8) | 0x80);
               }
            }
            s_palBmd.unlock();
         }
         s_lastPalMs = getTimer() - t0;
      }

      private static function onEnterFrame(ev:Event) : void
      {
         if (!s_attached) tryAttach();
         // If native DisplayWndProc exited fullscreen (e.g. ESC/F11/Ctrl+F) and hid the DXGI overlay, sync AS3 state!
         if (s_attached && s_enabled && s_fsAutoWoke && !DxgiCompositor.isFullscreen())
         {
            s_fsAutoWoke = false;
            s_enabled = false;
            if (Main.Root != null) { Main.Root.alpha = 1.0; Main.Root.visible = true; }
            updateButtonStyles();
         }

         var now:int = getTimer();
         if (s_lastFrameEndMs > 0)
         {
            var outMs:Number = now - s_lastFrameEndMs;
            if (outMs >= 0 && outMs < 500) s_outsideMsEma = s_outsideMsEma * 0.85 + outMs * 0.15;
         }
         var dt:Number = now - s_lastTickMs;
         s_lastTickMs = now;
         if (dt < 1) dt = 1;
         if (dt > 500) dt = 500;
         s_dtEma = s_dtEma * 0.85 + dt * 0.15;
         var instFps:Number = Math.min(60.0, 1000.0 / dt);
         s_fpsEma = s_fpsEma * 0.85 + instFps * 0.15;
         if (dt > s_dtMaxWindow) s_dtMaxWindow = dt;
         s_tickCount++;
         if (s_tickCount % 30 == 0) s_dtMaxWindow = dt;

         // Keep our overlays on top of s_stage (NEVER touching Main.Root's children!)
         if (s_stage != null)
         {
            if (s_stressLayer && s_stressLayer.parent == s_stage)
            {
               var sIdx:int = s_stage.numChildren - 1;
               if (s_uiRoot && s_uiRoot.parent == s_stage) sIdx--;
               if (sIdx >= 0 && s_stage.getChildIndex(s_stressLayer) != sIdx) s_stage.setChildIndex(s_stressLayer, sIdx);
            }
            if (s_uiRoot && s_uiRoot.parent == s_stage)
            {
               var topIdx:int = s_stage.numChildren - 1;
               if (s_stage.getChildIndex(s_uiRoot) != topIdx) s_stage.setChildIndex(s_uiRoot, topIdx);
            }
         }

         // Sync active StageData cleanly via GameController.stageData (never interferes with StageData constructor!)
         try
         {
            var curSd:StageData = GameController.stageData;
            if (curSd != s_activeStageData)
            {
               s_activeStageData = curSd;
               s_prevDamages = [];
               s_hitFlashes = [];
               s_testMatchFrames = 0;
               GameLogCtl.write("[DXGI] " + (curSd != null ? "Phase 1 active (match)" : "Phase 2 active (menu)"));
            }
         }
         catch (eSd:*) {}

         step20Fighters();
         try { stepStressAndBenchmarks(); }
         catch (eSt:*) { if (s_tickCount % 60 == 1) GameLogCtl.write("[DXGI] stress ERR: " + eSt + (eSt is Error ? (" " + Error(eSt).getStackTrace()) : "")); }
         if (s_panelOpen || (s_tickCount % 10 == 0)) refreshTelemetryText();

         // Present via DXGI Hardware Compositor when attached & enabled
         if (s_attached && s_enabled && s_stage != null && s_frameBmd != null)
         {
            try
            {
               var inActiveMatch:Boolean = (s_activeStageData != null && !s_activeStageData.Paused);
               var charCountNow:int = (inActiveMatch && s_activeStageData.Characters) ? s_activeStageData.Characters.length : 0;
               var csmNow:* = !inActiveMatch ? MenuController.CurrentCharacterSelectMenu : null;
               var isCssMenu:Boolean = (csmNow != null);
               if (isCssMenu && s_cachedCssObj != csmNow)
               {
                  // Cache all 77 static character portrait icons as bitmaps ONCE (cuts CSS draw from 20ms -> ~3ms!)
                  s_cachedCssObj = csmNow;
                  try
                  {
                     var csGrid:DisplayObjectContainer = csmNow.CharSelect as DisplayObjectContainer;
                     if (csGrid)
                     {
                        for (var gi:int = 0; gi < csGrid.numChildren; gi++)
                        {
                           var gChild:DisplayObject = csGrid.getChildAt(gi);
                           if (!gChild) continue;
                           var gn:String = gChild.name ? String(gChild.name).toLowerCase() : "";
                           if (gn.indexOf("chip") >= 0 || gn.indexOf("hand") >= 0) continue;
                           gChild.cacheAsBitmap = true;
                        }
                     }
                  }
                  catch (eCache:*) {}
               }
               else if (!isCssMenu)
               {
                  s_cachedCssObj = null;
               }
               // NEVER force StageQuality upward above user's chosen SSF2 Quality or perf_boost's in-match LOW!
               // Only cap downward to LOW for massive 7+ player matches.
               if (inActiveMatch && charCountNow >= 7 && s_stage.quality != StageQuality.LOW)
               {
                  s_stage.quality = StageQuality.LOW;
               }

               var gpuCap:Boolean = DxgiCompositor.isGpuCaptureActive();
               if (gpuCap)
               {
                  // ZERO-BitmapData.draw PATH!
                  // Adobe AIR renders Main.Root + s_uiRoot + s_suiteHud ONCE natively at 1280x720 HIGH,
                  // and Windows Graphics Capture copies the finished GPU texture straight to our 240Hz DXGI window!
                  if (Main.Root != null && !Main.Root.visible) Main.Root.visible = true;
                  s_drawMsEma = 0.0;
                  var tPresGpu0:int = getTimer();
                  var useLightGpu:Boolean = s_lightingOn && (inActiveMatch || s_stressMode > 0);
                  if (useLightGpu)
                  {
                     populateLightsAndShadows(inActiveMatch);
                     DxgiCompositor.presentFrame(null, s_lightsBa, s_shadowsBa, true);
                  }
                  else
                  {
                     DxgiCompositor.presentFrame(null, null, null, false);
                  }
                  var presGpuMs:int = getTimer() - tPresGpu0;
                  s_presentMsEma = s_presentMsEma * 0.85 + presGpuMs * 0.15;
               }
               else
               {
                  // Fallback BitmapData.draw path (only if WGC is unavailable on older Windows)
                  var hiddenFighters:Array = null;
                  s_offloadedFighters = 0;
                  if (inActiveMatch && s_gpuFighterOffload)
                  {
                     hiddenFighters = offloadFightersToGpu();
                  }
                  else
                  {
                     DxgiCompositor.submitTexturedSprites(null);
                  }

                  var curBmd:BitmapData = (inActiveMatch && s_matchBmd != null) ? s_matchBmd : s_frameBmd;
                  var curMat:Matrix = (inActiveMatch && s_matchBmd != null) ? s_matchMat : s_drawMat;

                  var tDraw0:int = getTimer();
                  curBmd.fillRect(curBmd.rect, 0xFF000000);
                  if (Main.Root != null)
                  {
                     Main.Root.visible = true;
                     curBmd.draw(Main.Root, curMat, null, null, null, false);
                     if (inActiveMatch) Main.Root.visible = false;
                  }
                  else
                  {
                     curBmd.draw(s_stage, curMat, null, null, null, false);
                  }
                  if (s_stressLayer && s_stressLayer.visible) curBmd.draw(s_stressLayer, curMat, null, null, null, false);
                  if (s_suiteFxLayer && s_suiteFxLayer.visible) curBmd.draw(s_suiteFxLayer, curMat, null, null, null, false);
                  if (s_uiRoot && s_uiRoot.visible) curBmd.draw(s_uiRoot, curMat, null, null, null, false);
                  if (s_suiteHud && s_suiteHud.visible) curBmd.draw(s_suiteHud, curMat, null, null, null, false);
                  var drawMs:int = getTimer() - tDraw0;
                  s_drawMsEma = s_drawMsEma * 0.85 + drawMs * 0.15;

                  if (hiddenFighters != null)
                  {
                     for (var hfIdx:int = 0; hfIdx < hiddenFighters.length; hfIdx++)
                     {
                        DisplayObject(hiddenFighters[hfIdx]).visible = true;
                     }
                  }

                  var tPres0:int = getTimer();
                  var useLighting:Boolean = s_lightingOn && (inActiveMatch || s_stressMode > 0);
                  if (useLighting)
                  {
                     populateLightsAndShadows(inActiveMatch);
                     DxgiCompositor.presentFrame(curBmd, s_lightsBa, s_shadowsBa, true);
                  }
                  else
                  {
                     DxgiCompositor.presentFrame(curBmd, null, null, false);
                  }
                  var presMs:int = getTimer() - tPres0;
                  s_presentMsEma = s_presentMsEma * 0.85 + presMs * 0.15;
               }
            }
            catch (e:Error)
            {
               if (Main.Root != null) { Main.Root.alpha = 1.0; Main.Root.visible = true; }
               if (s_tickCount % 60 == 0) GameLogCtl.write("[DXGI] presentFrame err: " + e);
            }
         }

         if (s_testCfg != null)
         {
            try
            {
               if (s_testCfg.suiteTests != null)
               {
                  step20TestSuite();
               }
               else
               {
                  stepAutomatedTest();
               }
            }
            catch (eT:*) { if (s_tickCount % 60 == 1) GameLogCtl.write("[DXGI] test ERR: " + eT + (eT is Error ? (" " + Error(eT).getStackTrace()) : "")); }
         }
         s_lastFrameEndMs = getTimer();
      }

      /**
       * Pillar 1 Full Offload: Cache fighter MovieClip frames to D3D11 VRAM on first sight,
       * hide them from Flash's CPU renderer during BitmapData.draw, and draw them natively on GPU!
       */
      private static function offloadFightersToGpu() : Array
      {
         var hidden:Array = [];
         s_texSpritesBa.position = 0;
         s_texSpritesBa.length = 0;
         if (!s_activeStageData || !s_stage) { DxgiCompositor.submitTexturedSprites(null); return hidden; }

         try
         {
            var chars:* = s_activeStageData.Characters;
            if (!chars) { DxgiCompositor.submitTexturedSprites(null); return hidden; }
            for (var i:int = 0; i < chars.length; i++)
            {
               var ch:* = chars[i];
               if (!ch) continue;
               var mc:* = ch.MC;
               if (!mc || !mc.visible || !mc.stage) continue;

               var cid:String = "";
               try { cid = String(ch.StatsName || i); } catch (e1:*) { cid = String(i); }
               var f1:int = 0;
               var f2:int = 0;
               try { f1 = int(mc.currentFrame); } catch (e2:*) {}
               try { if (mc.stance) f2 = int(mc.stance.currentFrame); } catch (e3:*) {}
               var key:String = cid + ":" + f1 + ":" + f2;

               var entry:Object = s_texIdMap[key];
               var bStage:Rectangle = mc.getBounds(s_stage);
               if (!bStage || bStage.width < 2 || bStage.height < 2 || bStage.width > 420 || bStage.height > 420) continue;

               var facingLeft:Boolean = (mc.scaleX < 0);
               if (entry == null)
               {
                  // Cache unflipped frame once into VRAM at 2x resolution!
                  var savedSx:Number = mc.scaleX;
                  var savedVis:Boolean = mc.visible;
                  mc.visible = true;
                  if (savedSx < 0) mc.scaleX = -savedSx;
                  var localB:Rectangle = mc.getBounds(mc);
                  if (localB && localB.width >= 2 && localB.height >= 2)
                  {
                     var bw:int = Math.min(384, Math.max(8, int(Math.ceil(localB.width * Math.abs(savedSx) * SCALE_X)) + 4));
                     var bh:int = Math.min(384, Math.max(8, int(Math.ceil(localB.height * Math.abs(mc.scaleY) * SCALE_Y)) + 4));
                     var tmp:BitmapData = new BitmapData(bw, bh, true, 0x00000000);
                     var m:Matrix = new Matrix();
                     m.translate(-localB.x, -localB.y);
                     m.scale(Math.abs(savedSx) * SCALE_X, Math.abs(mc.scaleY) * SCALE_Y);
                     m.translate(2, 2);
                     tmp.draw(mc, m, null, null, null, false);
                     var tid:int = s_nextTexId++;
                     if (DxgiCompositor.uploadSpriteTex(tid, tmp))
                     {
                        entry = { id: tid, bw: bw, bh: bh };
                        s_texIdMap[key] = entry;
                        s_cachedTexCount++;
                     }
                     tmp.dispose();
                  }
                  mc.scaleX = savedSx;
                  mc.visible = savedVis;
               }

               if (entry != null)
               {
                  // Submit 7 floats: texId, left, top, width, height, flipX, alpha (in 1280x720 logical pixels!)
                  s_texSpritesBa.writeFloat(Number(entry.id));
                  s_texSpritesBa.writeFloat(bStage.x * SCALE_X - 2.0);
                  s_texSpritesBa.writeFloat(bStage.y * SCALE_Y - 2.0);
                  s_texSpritesBa.writeFloat(bStage.width * SCALE_X + 4.0);
                  s_texSpritesBa.writeFloat(bStage.height * SCALE_Y + 4.0);
                  s_texSpritesBa.writeFloat(facingLeft ? -1.0 : 1.0);
                  s_texSpritesBa.writeFloat(Number(mc.alpha));
                  mc.visible = false;
                  hidden.push(mc);
                  s_offloadedFighters++;
               }
            }
         }
         catch (eOff:*) {}

         DxgiCompositor.submitTexturedSprites(s_texSpritesBa.length > 0 ? s_texSpritesBa : null);
         return hidden;
      }

      private static function populateLightsAndShadows(inActiveMatch:Boolean) : void
      {
         s_lightsBa.position = 0; s_lightsBa.length = 0;
         s_shadowsBa.position = 0; s_shadowsBa.length = 0;

         var lightCount:int = 0;
         var shadowCount:int = 0;
         const MAX_LIGHTS:int = 8;
         const MAX_SHADOWS:int = 4;

         if (inActiveMatch && s_activeStageData != null)
         {
            try
            {
               var chars:* = s_activeStageData.Characters;
               if (chars != null)
               {
                  for (var ci:int = 0; ci < chars.length; ci++)
                  {
                     var ch:* = chars[ci];
                     if (!ch) continue;
                     var mc:DisplayObject = ch.MC as DisplayObject;
                     if (!mc || !mc.stage) continue;
                     var gp:Point = mc.localToGlobal(s_ptZero);
                     var lx:Number = gp.x * SCALE_X;
                     var ly:Number = gp.y * SCALE_Y;

                     if (shadowCount < MAX_SHADOWS && lx >= -40 && lx <= LOGICAL_W + 40 && ly >= -40 && ly <= LOGICAL_H + 40)
                     {
                        s_shadowsBa.writeFloat(lx);
                        s_shadowsBa.writeFloat(ly + 8.0);
                        s_shadowsBa.writeFloat(30.0);
                        s_shadowsBa.writeFloat(0.42);
                        shadowCount++;
                     }

                     var dmg:Number = 0;
                     try { dmg = Number(ch.Damage); } catch (ed:Error) {}
                     if (ci < s_prevDamages.length && dmg > s_prevDamages[ci] + 0.5)
                     {
                        s_hitFlashes.push({ x: lx, y: ly - 24.0, r: 1.0, g: 0.72, b: 0.25, life: 10 });
                     }
                     s_prevDamages[ci] = dmg;
                  }
               }

               var projs:* = s_activeStageData.Projectiles;
               if (projs != null)
               {
                  for (var pi:int = 0; pi < projs.length && lightCount < MAX_LIGHTS; pi++)
                  {
                     var pr:* = projs[pi];
                     if (!pr) continue;
                     var pmc:DisplayObject = pr.MC as DisplayObject;
                     if (!pmc || !pmc.stage) continue;
                     var pgp:Point = pmc.localToGlobal(s_ptZero);
                     s_lightsBa.writeFloat(pgp.x * SCALE_X);
                     s_lightsBa.writeFloat(pgp.y * SCALE_Y);
                     s_lightsBa.writeFloat(155.0);
                     s_lightsBa.writeFloat(1.25);
                     s_lightsBa.writeFloat(1.0);
                     s_lightsBa.writeFloat(0.55);
                     s_lightsBa.writeFloat(0.18);
                     lightCount++;
                  }
               }
            }
            catch (eMatch:Error) {}
         }

         for (var hi:int = s_hitFlashes.length - 1; hi >= 0; hi--)
         {
            var hf:Object = s_hitFlashes[hi];
            if (lightCount < MAX_LIGHTS)
            {
               s_lightsBa.writeFloat(hf.x);
               s_lightsBa.writeFloat(hf.y);
               s_lightsBa.writeFloat(170.0);
               s_lightsBa.writeFloat((hf.life / 10.0) * 1.45);
               s_lightsBa.writeFloat(hf.r);
               s_lightsBa.writeFloat(hf.g);
               s_lightsBa.writeFloat(hf.b);
               lightCount++;
            }
            hf.life--;
            if (hf.life <= 0) s_hitFlashes.splice(hi, 1);
         }

         if (s_orbs.length > 0 && lightCount < MAX_LIGHTS)
         {
            var step:int = Math.max(1, int(s_orbs.length / (MAX_LIGHTS - lightCount)));
            for (var oi:int = 0; oi < s_orbs.length && lightCount < MAX_LIGHTS; oi += step)
            {
               var o:Object = s_orbs[oi];
               s_lightsBa.writeFloat(o.x * SCALE_X);
               s_lightsBa.writeFloat(o.y * SCALE_Y);
               s_lightsBa.writeFloat(140.0);
               s_lightsBa.writeFloat(1.0);
               s_lightsBa.writeFloat(o.r);
               s_lightsBa.writeFloat(o.g);
               s_lightsBa.writeFloat(o.b);
               lightCount++;
            }
         }
      }

      // =========================================================================
      // In-Game 3-Pillar Benchmark & Stress Test GUI (attached to s_stage!)
      // =========================================================================
      private static function buildUiOverlay() : void
      {
         if (!s_stage || s_uiRoot != null) return;

         s_stressLayer = new Sprite();
         s_stressLayer.mouseEnabled = false;
         s_stressLayer.mouseChildren = false;
         s_stage.addChild(s_stressLayer);

         s_uiRoot = new Sprite();
         s_stage.addChild(s_uiRoot);

         // Compact bottom-right toggle pill ("DXGI ON [F10]") â€” never overlaps match timer or HUD!
         s_pillBtn = new Sprite();
         s_pillBtn.x = STAGE_W - 102;
         s_pillBtn.y = STAGE_H - 24;
         s_pillBtn.buttonMode = true;
         s_pillBtn.graphics.beginFill(0x0D1522, 0.84);
         s_pillBtn.graphics.lineStyle(1, 0x38D996, 0.9);
         s_pillBtn.graphics.drawRoundRect(0, 0, 98, 20, 7, 7);
         s_pillBtn.graphics.endFill();
         s_pillLabel = makeLabel("DXGI ON [F10]", 9, 0x38D996, true);
         s_pillLabel.x = 5; s_pillLabel.y = 2; s_pillLabel.width = 90;
         s_pillBtn.addChild(s_pillLabel);
         s_pillBtn.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { setPanelOpen(!s_panelOpen); });
         s_uiRoot.addChild(s_pillBtn);

         // Expandable Benchmark & Stress Test Panel
         s_panel = new Sprite();
         s_panel.x = STAGE_W - 332;
         s_panel.y = 48;
         s_panel.visible = s_panelOpen;
         s_panel.graphics.beginFill(0x0B1220, 0.93);
         s_panel.graphics.lineStyle(1.5, 0x3B82F6, 0.9);
         s_panel.graphics.drawRoundRect(0, 0, 326, 282, 10, 10);
         s_panel.graphics.endFill();

         var title:TextField = makeLabel("DXGI 3-PILLAR BENCHMARK & STRESS TEST", 11, 0x60A5FA, true);
         title.x = 12; title.y = 8; title.width = 304;
         s_panel.addChild(title);

         var sub:TextField = makeLabel("F8: ANE On/Off  |  F9: Bloom  |  F10: Panel  |  F11: Fullscreen", 9, 0x94A3B8, false);
         sub.x = 12; sub.y = 24; sub.width = 304;
         s_panel.addChild(sub);

         var statBox:Shape = new Shape();
         statBox.graphics.beginFill(0x060A13, 0.92);
         statBox.graphics.lineStyle(1, 0x1E293B, 1.0);
         statBox.graphics.drawRoundRect(10, 42, 306, 84, 6, 6);
         statBox.graphics.endFill();
         s_panel.addChild(statBox);

         s_statsTf = makeLabel("Initializing DXGI...", 9, 0xE2E8F0, false);
         s_statsTf.x = 15; s_statsTf.y = 46; s_statsTf.width = 296; s_statsTf.height = 78;
         s_statsTf.multiline = true;
         s_panel.addChild(s_statsTf);

         s_btnDxgi = makeButton(10, 134, 148, 28, "DXGI ANE: ON", 0x15803D);
         s_btnDxgiTf = s_btnDxgi.getChildAt(0) as TextField;
         s_btnDxgi.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { setDxgiEnabled(!s_enabled); });
         s_panel.addChild(s_btnDxgi);

         s_btnLight = makeButton(168, 134, 148, 28, "BLOOM + LIGHT: ON", 0x1D4ED8);
         s_btnLightTf = s_btnLight.getChildAt(0) as TextField;
         s_btnLight.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { s_lightingOn = !s_lightingOn; updateButtonStyles(); });
         s_panel.addChild(s_btnLight);

         s_btnFs = makeButton(10, 168, 306, 26, "DISPLAY: WINDOWED (Click for Fullscreen)", 0x334155);
         s_btnFsTf = s_btnFs.getChildAt(0) as TextField;
         s_btnFs.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { toggleFullscreen(); });
         s_panel.addChild(s_btnFs);

         var stressHdr:TextField = makeLabel("LIVE 3-PILLAR STRESS TEST (Toggle F8 to compare!):", 9, 0xFBBF24, true);
         stressHdr.x = 12; stressHdr.y = 202; stressHdr.width = 304;
         s_panel.addChild(stressHdr);

         s_btnStress0 = makeButton(10, 220, 96, 48, "0: NORMAL\nSSF2\n(Baseline)", 0x334155);
         s_btnStress0.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { setStressMode(0); });
         s_panel.addChild(s_btnStress0);

         s_btnStress1 = makeButton(115, 220, 96, 48, "1: 20 FIGHTERS\n+ FX Storm\n(Live Roster!)", 0x334155);
         s_btnStress1.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { setStressMode(1); });
         s_panel.addChild(s_btnStress1);

         s_btnStress2 = makeButton(220, 220, 96, 48, "2: AIR KILLER\n160 Orbs + Hitbox\n+ Palette C++", 0x991B1B);
         s_btnStress2.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { setStressMode(2); });
         s_panel.addChild(s_btnStress2);

         s_uiRoot.addChild(s_panel);
         updateButtonStyles();
      }

      private static function makeLabel(text:String, size:int, color:uint, bold:Boolean) : TextField
      {
         var tf:TextField = new TextField();
         tf.defaultTextFormat = new TextFormat("_sans", size, color, bold);
         tf.text = text;
         tf.selectable = false;
         tf.mouseEnabled = false;
         tf.height = size + 8;
         return tf;
      }

      private static function makeButton(x:Number, y:Number, w:Number, h:Number, label:String, bg:uint) : Sprite
      {
         var btn:Sprite = new Sprite();
         btn.x = x; btn.y = y; btn.buttonMode = true;
         btn.graphics.beginFill(bg, 0.92);
         btn.graphics.lineStyle(1, 0x94A3B8, 0.65);
         btn.graphics.drawRoundRect(0, 0, w, h, 6, 6);
         btn.graphics.endFill();

         var tf:TextField = new TextField();
         var fmt:TextFormat = new TextFormat("_sans", 9, 0xFFFFFF, true);
         fmt.align = "center";
         tf.defaultTextFormat = fmt;
         tf.text = label;
         tf.selectable = false; tf.mouseEnabled = false; tf.multiline = true;
         tf.width = w; tf.height = h - 4;
         tf.y = (label.indexOf("\n") >= 0) ? 4 : int((h - 14) / 2);
         btn.addChild(tf);
         return btn;
      }

      private static function repaintBtn(btn:Sprite, w:Number, h:Number, bg:uint, border:uint) : void
      {
         if (!btn) return;
         btn.graphics.clear();
         btn.graphics.beginFill(bg, 0.94);
         btn.graphics.lineStyle(1.5, border, 0.9);
         btn.graphics.drawRoundRect(0, 0, w, h, 6, 6);
         btn.graphics.endFill();
      }

      private static function updateButtonStyles() : void
      {
         if (s_pillLabel)
         {
            s_pillLabel.text = s_enabled ? "DXGI ON [F10]" : "AIR OFF [F10]";
            s_pillLabel.textColor = s_enabled ? 0x38D996 : 0xF87171;
         }
         if (s_btnDxgi && s_btnDxgiTf)
         {
            repaintBtn(s_btnDxgi, 148, 28, s_enabled ? 0x15803D : 0xB91C1C, s_enabled ? 0x4ADE80 : 0xFCA5A5);
            s_btnDxgiTf.text = s_enabled ? "DXGI ANE: ON" : "DXGI ANE: OFF (AIR)";
         }
         if (s_btnLight && s_btnLightTf)
         {
            repaintBtn(s_btnLight, 148, 28, s_lightingOn ? 0x1D4ED8 : 0x334155, s_lightingOn ? 0x60A5FA : 0x64748B);
            s_btnLightTf.text = s_lightingOn ? "BLOOM + LIGHT: ON" : "BLOOM + LIGHT: OFF";
         }
         if (s_btnFs && s_btnFsTf)
         {
            var isFs:Boolean = (s_attached && s_enabled) ? DxgiCompositor.isFullscreen() : (s_stage != null && s_stage.displayState != StageDisplayState.NORMAL);
            repaintBtn(s_btnFs, 306, 26, isFs ? 0x6D28D9 : 0x334155, isFs ? 0xC4B5FD : 0x64748B);
            s_btnFsTf.text = isFs
               ? "DISPLAY: NATIVE DXGI FULLSCREEN (F11)"
               : "DISPLAY: NATIVE DXGI WINDOWED (F11)";
         }
         repaintBtn(s_btnStress0, 96, 48, s_stressMode == 0 ? 0x0369A1 : 0x1E293B, s_stressMode == 0 ? 0x38BDF8 : 0x475569);
         repaintBtn(s_btnStress1, 96, 48, s_stressMode == 1 ? 0xB45309 : 0x1E293B, s_stressMode == 1 ? 0xFBBF24 : 0x475569);
         repaintBtn(s_btnStress2, 96, 48, s_stressMode == 2 ? 0xB91C1C : 0x1E293B, s_stressMode == 2 ? 0xF87171 : 0x475569);
      }

      private static function refreshTelemetryText() : void
      {
         if (!s_statsTf) return;
         try
         {
            var modeStr:String = s_enabled ? "DXGI FLIP-MODEL + C++ ANE" : "ADOBE AIR SOFTWARE (OFF)";
            var phaseStr:String = (s_activeStageData != null && !s_activeStageData.Paused) ? "Phase 1: Match" : "Phase 2: Menu";
            var aneStats:String = s_attached ? DxgiCompositor.getStats() : "not attached";
            var p23:String = (s_stressMode == 2)
               ? ("Pillar2 Hitbox(6400): " + s_lastCollMs + "ms (hits=" + s_lastHitCount + ") | Pillar3 Palette: " + s_lastPalMs + "ms")
               : ("Draw: " + s_drawMsEma.toFixed(1) + "ms | Present: " + s_presentMsEma.toFixed(1) + "ms | RealChars: " + ((s_activeStageData && s_activeStageData.Characters) ? s_activeStageData.Characters.length : 0));
            s_statsTf.text =
               "Mode: " + modeStr + "  [" + phaseStr + "]\n" +
               "SSF2 Game FPS: " + s_fpsEma.toFixed(1) + " / 30.0  (dt=" + s_dtEma.toFixed(1) + "ms, max=" + s_dtMaxWindow.toFixed(0) + "ms)\n" +
               p23 + "\n" +
               "DXGI: " + aneStats;
         }
         catch (e:Error) {}
      }

      private static function dumpStageTree(tag:String) : void
      {
         if (!s_stage) return;
         try
         {
            var msg:String = "[DXGI-TREE] " + tag + " stg=" + s_stage.stageWidth + "x" + s_stage.stageHeight + " n=" + s_stage.numChildren;
            for (var i:int = 0; i < s_stage.numChildren; i++)
            {
               var c:DisplayObject = s_stage.getChildAt(i);
               msg += " | [" + i + "]" + c + " vis=" + c.visible + " a=" + c.alpha + " xy=(" + int(c.x) + "," + int(c.y) + ") wh=(" + int(c.width) + "," + int(c.height) + ")";
            }
            GameLogCtl.write(msg);
         }
         catch (e:Error) {}
      }

      // =========================================================================
      // Automated Verification Fixture Runner (expansions/state/dxgi_test.json)
      // =========================================================================
      private static function stepAutomatedTest() : void
      {
         if (!s_attached && !(s_testCfg && s_testCfg.allowBypassTest)) return;

         var menuWaitFrames:int = (s_testCfg.menuWaitFrames != null) ? int(s_testCfg.menuWaitFrames) : 420;
         if (s_testCfg.captureMenuPng && !s_testMenuCaptured && s_activeStageData == null && s_tickCount >= menuWaitFrames)
         {
            s_testMenuCaptured = true;
            dumpStageTree("MENU");
            var okM:Boolean = DxgiCompositor.captureFramePng(String(s_testCfg.captureMenuPng));
            var rootInfo:String = Main.Root ? ("rootVis=" + Main.Root.visible + " a=" + Main.Root.alpha + " ch=" + Main.Root.numChildren + " bnd=" + Main.Root.getBounds(s_stage)) : "noRoot";
            GameLogCtl.write("[DXGI-TEST] MENU_CAPTURE ok=" + okM + " " + rootInfo + " stgCh=" + s_stage.numChildren + " path=" + s_testCfg.captureMenuPng + " stats=" + DxgiCompositor.getStats());
            if (s_testCfg.menuOnly)
            {
               if (s_testCfg.captureMenuFullscreenPng)
               {
                  toggleFullscreen();
                  s_testPhase = 100;
                  s_testTimer = 0;
                  return;
               }
               finishTest();
            }
         }

         if (s_testPhase == 100)
         {
            s_testTimer++;
            if (s_testTimer == 20)
            {
               var okMfs:Boolean = DxgiCompositor.captureFramePng(String(s_testCfg.captureMenuFullscreenPng));
               GameLogCtl.write("[DXGI-TEST] MENU_FS_CAPTURE ok=" + okMfs + " path=" + s_testCfg.captureMenuFullscreenPng + " stats=" + DxgiCompositor.getStats());
               toggleFullscreen();
               finishTest();
            }
            return;
         }

         var forceStart:Boolean = (s_testCfg.captureAfterFrames != null && s_tickCount >= int(s_testCfg.captureAfterFrames));
         if (forceStart || (s_activeStageData != null && !s_activeStageData.Paused))
         {
            if (!forceStart)
            {
               var isReady:Boolean = false;
               try { isReady = Boolean(s_activeStageData.Ready); } catch (eR:Error) { isReady = (s_activeStageData.StageRef != null); }
               if (!isReady) return;
            }

            s_testMatchFrames++;
            var waitN:int = forceStart ? 1 : 60;
            if (s_testPhase == 0 && s_testMatchFrames >= waitN)
            {
               // Optional: spawn 20 distinct real SSF2 fighters right on Battlefield!
               if (s_testCfg.spawn20Fighters)
               {
                  spawn20DifferentFighters();
               }
               // Optional: turn on 3-pillar chaos stress mode before recording GIF bursts
               if (s_testCfg.stressModeDuringCapture != null)
               {
                  setPanelOpen(true);
                  setStressMode(int(s_testCfg.stressModeDuringCapture));
               }
               s_testPhase = 10; // Windowed capture (+ optional GIF burst)
               s_testTimer = 0;
               s_burstWinIdx = 0;
            }
            else if (s_testPhase == 10)
            {
               if (s_testCfg.spawn20Fighters && !s_fighters20Loaded) return; // Wait until all 20 fighters finish loading!
               s_testTimer++;
               if (s_testTimer == 15)
               {
                  var pxCenter:uint = s_frameBmd ? s_frameBmd.getPixel(480, 270) : 0;
                  var pxTopLeft:uint = s_frameBmd ? s_frameBmd.getPixel(120, 120) : 0;
                  GameLogCtl.write("[DXGI-DIAG] center=0x" + pxCenter.toString(16) + " tl=0x" + pxTopLeft.toString(16) + " rootCh=" + (Main.Root ? Main.Root.numChildren : -1));
                  if (s_testCfg.captureMatchWindowedPng)
                  {
                     var okW:Boolean = s_attached ? DxgiCompositor.captureFramePng(String(s_testCfg.captureMatchWindowedPng)) : true;
                     var realN:int = (s_activeStageData && s_activeStageData.Characters) ? s_activeStageData.Characters.length : 0;
                     GameLogCtl.write("[DXGI-TEST] MATCH_WINDOWED ok=" + okW + " path=" + s_testCfg.captureMatchWindowedPng + " fps=" + s_fpsEma.toFixed(1) + " dt=" + s_dtEma.toFixed(1) + "ms max=" + s_dtMaxWindow.toFixed(0) + "ms draw=" + s_drawMsEma.toFixed(1) + "ms pres=" + s_presentMsEma.toFixed(1) + "ms realChars=" + realN + " stats=" + (s_attached ? DxgiCompositor.getStats() : "BYPASSED_NATIVE_AIR"));
                  }
               }
               var winBurstN:int = (s_testCfg.burstWinFrames != null) ? int(s_testCfg.burstWinFrames) : 0;
               if (s_testTimer > 15 && winBurstN > 0 && s_testCfg.burstWinDir)
               {
                  if ((s_testTimer % 2) == 0 && s_burstWinIdx < winBurstN)
                  {
                     var wf:String = String(s_testCfg.burstWinDir) + "\\f_" + (s_burstWinIdx < 10 ? "00" : (s_burstWinIdx < 100 ? "0" : "")) + s_burstWinIdx + ".png";
                     DxgiCompositor.captureFramePng(wf);
                     s_burstWinIdx++;
                  }
               }
               if (s_testTimer >= 16 && (winBurstN == 0 || s_burstWinIdx >= winBurstN))
               {
                   if (s_testCfg.captureMatchFullscreenPng || (s_testCfg.burstFsFrames != null && int(s_testCfg.burstFsFrames) > 0))
                  {
                     s_testPhase = 1;
                     s_testTimer = 0;
                     s_burstFsIdx = 0;
                     if (s_attached) toggleFullscreen();
                     else if (s_stage)
                     {
                        try
                        {
                           if (s_testCfg.useHardwareFsRect)
                           {
                              s_stage.fullScreenSourceRect = new Rectangle(0, 0, Main.Width, Main.Height);
                           }
                           s_stage.displayState = StageDisplayState.FULL_SCREEN_INTERACTIVE;
                        }
                        catch (eFsBy:*) {}
                     }
                  }
                  else
                  {
                     s_testPhase = 2;
                     s_testTimer = 0;
                  }
               }
            }
            else if (s_testPhase == 1)
            {
               s_testTimer++;
               if (s_testTimer == 60 && s_testCfg.captureMatchFullscreenPng)
               {
                  var okFs:Boolean = s_attached ? DxgiCompositor.captureFramePng(String(s_testCfg.captureMatchFullscreenPng)) : true;
                  var realNfs:int = (s_activeStageData && s_activeStageData.Characters) ? s_activeStageData.Characters.length : 0;
                  GameLogCtl.write("[DXGI-TEST] MATCH_FULLSCREEN ok=" + okFs + " path=" + s_testCfg.captureMatchFullscreenPng + " fps=" + s_fpsEma.toFixed(1) + " dt=" + s_dtEma.toFixed(1) + "ms max=" + s_dtMaxWindow.toFixed(0) + "ms draw=" + s_drawMsEma.toFixed(1) + "ms pres=" + s_presentMsEma.toFixed(1) + "ms realChars=" + realNfs + " hits=" + s_lastHitCount + " stats=" + (s_attached ? DxgiCompositor.getStats() : "BYPASSED_NATIVE_AIR"));
               }
               var fsBurstN:int = (s_testCfg.burstFsFrames != null) ? int(s_testCfg.burstFsFrames) : 0;
               if (s_testTimer > 60 && fsBurstN > 0 && s_testCfg.burstFsDir)
               {
                  if ((s_testTimer % 2) == 0 && s_burstFsIdx < fsBurstN)
                  {
                     var ff:String = String(s_testCfg.burstFsDir) + "\\f_" + (s_burstFsIdx < 10 ? "00" : (s_burstFsIdx < 100 ? "0" : "")) + s_burstFsIdx + ".png";
                     if (s_attached) DxgiCompositor.captureFramePng(ff);
                     s_burstFsIdx++;
                  }
               }
               if (s_testTimer >= 62 && (fsBurstN == 0 || s_burstFsIdx >= fsBurstN))
               {
                  s_testPhase = 2;
                  s_testTimer = 0;
                  if (s_attached) toggleFullscreen();
                  else if (s_stage) { try { s_stage.displayState = StageDisplayState.NORMAL; } catch (eFsEx:*) {} }
               }
            }
            else if (s_testPhase == 2)
            {
               s_testTimer++;
               if (s_testTimer == 15)
               {
                  if (s_testCfg.runStressBenchmark)
                  {
                     s_testAirFpsSum = 0; s_testAirFpsN = 0;
                     s_testPhase = 3;
                     s_testTimer = 0;
                     try { setPanelOpen(true); } catch (e1:*) { GameLogCtl.write("[DXGI] e1=" + e1); }
                     try { setStressMode(2); } catch (e2:*) { GameLogCtl.write("[DXGI] e2=" + e2); }
                     try { setDxgiEnabled(false); } catch (e3:*) { GameLogCtl.write("[DXGI] e3=" + e3); }
                  }
                  else
                  {
                     finishTest();
                  }
               }
            }
            else if (s_testPhase == 3)
            {
               s_testTimer++;
               if (s_testTimer > 12 && s_testTimer <= 42)
               {
                  s_testAirFpsSum += s_fpsEma;
                  s_testAirFpsN++;
               }
               if (s_testTimer == 43)
               {
                  var airAvg:Number = (s_testAirFpsN > 0) ? (s_testAirFpsSum / s_testAirFpsN) : 0;
                  GameLogCtl.write("[DXGI-TEST] STRESS_AIR_OFF avgFps=" + airAvg.toFixed(1) + " dtEma=" + s_dtEma.toFixed(1) + "ms collMs=" + s_lastCollMs + " palMs=" + s_lastPalMs);
                  s_testDxgiFpsSum = 0; s_testDxgiFpsN = 0;
                  s_testPhase = 4;
                  s_testTimer = 0;
                  setDxgiEnabled(true);
               }
            }
            else if (s_testPhase == 4)
            {
               s_testTimer++;
               if (s_testTimer > 12 && s_testTimer <= 42)
               {
                  s_testDxgiFpsSum += s_fpsEma;
                  s_testDxgiFpsN++;
               }
               if (s_testTimer == 43)
               {
                  var dxgiAvg:Number = (s_testDxgiFpsN > 0) ? (s_testDxgiFpsSum / s_testDxgiFpsN) : 0;
                  if (s_testCfg.captureStressDxgiPng)
                  {
                     DxgiCompositor.captureFramePng(String(s_testCfg.captureStressDxgiPng));
                  }
                  GameLogCtl.write("[DXGI-TEST] STRESS_DXGI_ON avgFps=" + dxgiAvg.toFixed(1) + " dtEma=" + s_dtEma.toFixed(1) + "ms collMs=" + s_lastCollMs + " palMs=" + s_lastPalMs + " stats=" + DxgiCompositor.getStats());
                  setStressMode(0);
                  setPanelOpen(false);
                  finishTest();
               }
            }
         }
      }

      private static function finishTest() : void
      {
         var autoExit:Boolean = Boolean(s_testCfg && s_testCfg.autoExit);
         s_testCfg = null;
         s_suiteActive = false;
         GameLogCtl.write("[DXGI-TEST] COMPLETE");
         if (autoExit)
         {
            try { DxgiCompositor.shutdown(); } catch (e:Error) {}
            try { NativeApplication.nativeApplication.exit(0); } catch (e2:Error) {}
         }
      }

      // =========================================================================
      // 20-TEST WINDOWED VISUAL BENCHMARK SUITE (Top-left "TEST X" + Bottom-left "Test results: PASS/FAIL")
      // =========================================================================
      private static function ensureSuiteHud() : void
      {
         if (!s_stage || s_suiteHud != null) return;

         s_suiteFxLayer = new Sprite();
         s_suiteFxLayer.mouseEnabled = false;
         s_suiteFxLayer.mouseChildren = false;
         s_suiteFxLayer.visible = false;
         s_stage.addChild(s_suiteFxLayer);

         s_suiteHud = new Sprite();
         s_suiteHud.mouseEnabled = false;
         s_suiteHud.mouseChildren = false;

         // Top-left "TEST X" banner
         s_suiteTopBg = new Shape();
         s_suiteTopBg.graphics.beginFill(0x090F1C, 0.88);
         s_suiteTopBg.graphics.lineStyle(1.5, 0x38BDF8, 0.95);
         s_suiteTopBg.graphics.drawRoundRect(8, 8, 340, 50, 7, 7);
         s_suiteTopBg.graphics.endFill();
         s_suiteHud.addChild(s_suiteTopBg);

         s_suiteTopTitle = makeLabel("TEST 1 / 20", 13, 0x38BDF8, true);
         s_suiteTopTitle.x = 16; s_suiteTopTitle.y = 11; s_suiteTopTitle.width = 324;
         s_suiteHud.addChild(s_suiteTopTitle);

         s_suiteTopInfo = makeLabel("Preparing...", 9, 0xE2E8F0, false);
         s_suiteTopInfo.x = 16; s_suiteTopInfo.y = 31; s_suiteTopInfo.width = 324;
         s_suiteHud.addChild(s_suiteTopInfo);

         s_suiteProgBar = new Shape();
         s_suiteHud.addChild(s_suiteProgBar);

         // Bottom-left "Test results: PASS / FAIL" badge
         s_suiteResBox = new Shape();
         s_suiteHud.addChild(s_suiteResBox);

         s_suiteResLabel = makeLabel("Test results: RUNNING...", 12, 0xFBBF24, true);
         s_suiteResLabel.x = 16; s_suiteResLabel.y = STAGE_H - 46; s_suiteResLabel.width = 290;
         s_suiteHud.addChild(s_suiteResLabel);

         s_suiteResDetail = makeLabel("", 9, 0xCBD5E1, false);
         s_suiteResDetail.x = 16; s_suiteResDetail.y = STAGE_H - 27; s_suiteResDetail.width = 290;
         s_suiteHud.addChild(s_suiteResDetail);

         paintSuiteResultBox(0xF59E0B, "Test results: RUNNING...", "Measuring live windowed performance...");
         s_stage.addChild(s_suiteHud);
      }

      private static function paintSuiteResultBox(borderColor:uint, titleStr:String, detailStr:String) : void
      {
         if (!s_suiteResBox) return;
         s_suiteResBox.graphics.clear();
         s_suiteResBox.graphics.beginFill(0x090F1C, 0.92);
         s_suiteResBox.graphics.lineStyle(2, borderColor, 0.98);
         s_suiteResBox.graphics.drawRoundRect(8, STAGE_H - 52, 306, 44, 7, 7);
         s_suiteResBox.graphics.endFill();
         if (s_suiteResLabel) { s_suiteResLabel.text = titleStr; s_suiteResLabel.textColor = borderColor; }
         if (s_suiteResDetail) { s_suiteResDetail.text = detailStr; }
      }

      private static function suiteTestName(id:int) : String
      {
         switch (id)
         {
            case 1:  return "Menu & CSS Idle/Hover";
            case 2:  return "2-Player Standard Match";
            case 3:  return "4-Player Free-For-All";
            case 4:  return "8-Player Smash";
            case 5:  return "Frame Pacing / Micro-Stutter (p99)";
            case 6:  return "Heavy Vector Stage Parallax";
            case 7:  return "Rapid Camera Zoom & Pan";
            case 8:  return "Projectile Storm (120 GPU Sprites)";
            case 9:  return "Particle & Smoke Overload (200 GPU FX)";
            case 10: return "Glow/Blur Filter (ANE OFF vs ANE ON)";
            case 11: return "Alpha Transparency Overdraw (32 Layers)";
            case 12: return "Dynamic Lighting + HDR Bloom (F9)";
            case 13: return "DXGI Present & VSync Stability";
            case 14: return "Visual Sharpness & Color Check";
            case 15: return "Hitbox/Hurtbox Chaos (6400 C++ Checks)";
            case 16: return "Stage Ground Raycast (500 C++ Rays)";
            case 17: return "Alt-Costume Palette Remap (C++ LUT)";
            case 18: return "Async File Streaming (C++ Thread)";
            case 19: return "Rapid ANE Toggle (F8 OFF/ON/OFF/ON)";
            case 20: return "Sustained Memory & GC Stability";
            case 30: return "30-Player Smash Baseline (All CPUs)";
            case 31: return "30-Player Millisecond Breakdown";
         }
         return "Test " + id;
      }

      private static function cleanupSuiteTestEffects() : void
      {
         if (s_suiteFxLayer)
         {
            while (s_suiteFxLayer.numChildren > 0) s_suiteFxLayer.removeChildAt(0);
            s_suiteFxLayer.graphics.clear();
            s_suiteFxLayer.visible = false;
         }
         if (Main.Root != null)
         {
            Main.Root.scaleX = s_suiteSavedRootSx;
            Main.Root.scaleY = s_suiteSavedRootSy;
            Main.Root.x = s_suiteSavedRootX;
            Main.Root.y = s_suiteSavedRootY;
         }
         s_lightingOn = false;
         if (s_stressMode != 0) setStressMode(0);
         if (!s_enabled && (s_testCfg && s_testCfg.suiteFullscreen && !s_testCfg.suiteAneOff)) setDxgiEnabled(true);
         if (s_attached) { try { DxgiCompositor.submitSprites(null); } catch (e:*) {} }
      }

      private static var s_30PreloadDone:Boolean = false;
      public static function expandGameTo30Players(game:*) : Boolean
      {
         if (!s_testCfg || !s_testCfg.spawn30FromStart || !game || !game.PlayerSettings) return false;
         var roster30:Array = [
            "mario", "sonic", "link", "goku", "pikachu", "fox", "samus", "kirby",
            "marth", "ichigo", "naruto", "megaman", "peach", "donkeykong", "luigi",
            "captainfalcon", "ness", "jigglypuff", "zelda", "bowser",
            "falco", "ganondorf", "dedede", "lucario", "luffy",
            "metaknight", "pacman", "blackmage", "bomberman", "bandanadee"
         ];
         if (!s_30PreloadDone)
         {
            var toLoad:Array = [];
            for (var li:int = 0; li < roster30.length; li++)
            {
               var res:* = ResourceManager.getResourceByID(roster30[li], false);
               if (res != null && !res.Loaded) toLoad.push(roster30[li]);
            }
            if (toLoad.length > 0)
            {
               s_30PreloadDone = true;
               GameLogCtl.write("[DXGI-30P] Loading " + toLoad.length + " extra character SWFs before StageData starts...");
               ResourceManager.queueResources(toLoad);
               ResourceManager.load({
                  flushUnused: false,
                  oncomplete: function():void {
                     GameLogCtl.write("[DXGI-30P] All 30 character SWFs loaded! Starting 30-player match from Frame 1...");
                     GameController.startMatch(game);
                  }
               });
               return true; // Defer startMatch until all 30 SWFs finish loading!
            }
            s_30PreloadDone = true;
         }
         var existing:Object = {};
         for (var i:int = 0; i < game.PlayerSettings.length; i++)
         {
            var eps:* = game.PlayerSettings[i];
            if (eps && eps.character) existing[String(eps.character).toLowerCase()] = true;
         }
         var added:int = 0;
         for (var r:int = 0; r < roster30.length && game.PlayerSettings.length < 30; r++)
         {
            var cid:String = String(roster30[r]);
            if (existing[cid]) continue;
            var ps:PlayerSetting = new PlayerSetting();
            ps.character = cid;
            ps.human = false;
            ps.exist = true;
            ps.level = 7;
            ps.team = -1;
            ps.lives = 99;
            ps.costume = -1;
            game.PlayerSettings.push(ps);
            existing[cid] = true;
            added++;
         }
         GameLogCtl.write("[DXGI-30P] Expanded Game.PlayerSettings from frame 1! added=" + added + " total=" + game.PlayerSettings.length);
         return false;
      }

      private static function spawnRealCharactersToCount(targetCount:int) : void
      {
         var sd:StageData = s_activeStageData;
         if (!sd || !sd.Characters) return;
         var existing:int = sd.Characters.length;
         if (existing >= targetCount) return;

         var roster30:Array = [
            "mario", "sonic", "link", "goku", "pikachu", "fox", "samus", "kirby",
            "marth", "ichigo", "naruto", "megaman", "peach", "donkeykong", "luigi",
            "captainfalcon", "ness", "jigglypuff", "zelda", "bowser",
            "falco", "ganondorf", "dedede", "lucario", "luffy",
            "metaknight", "pacman", "blackmage", "bomberman", "bandanadee"
         ];

         var existingMap:Object = {};
         var centerX:Number = 0;
         var baseY:Number = -40;
         try
         {
            for (var ei:int = 0; ei < sd.Characters.length; ei++)
            {
               var ec:* = sd.Characters[ei];
               if (ec && ec.StatsName) existingMap[String(ec.StatsName).toLowerCase()] = true;
               if (ei == 0 && ec && ec.MC) { centerX = Number(ec.MC.x); baseY = Number(ec.MC.y) - 25; }
            }
         }
         catch (eEx:*) {}

         var nextSlot:int = (sd.Players != null) ? (sd.Players.length + 1) : (existing + 1);
         var charCls:Class = ModHost.resolveClass(Character);
         var spawned:int = 0;
         var errCount:int = 0;
         for (var i:int = 0; i < roster30.length && sd.Characters.length < targetCount; i++)
         {
            var cid:String = String(roster30[i]);
            if (existingMap[cid]) continue;
            var stageStep:String = "getStats";
            try
            {
               var st:* = Stats.getStats(cid);
               if (!st) continue;
               stageStep = "importData";
               // Use player_id = 0 so Character skips fixed-size PLAYERS Vector (len 8) and still adds itself to sd.Characters!
               st.importData({
                  "player_id": 0,
                  "shieldType": "shieldcpu",
                  "stamina": 0
               });
               stageStep = "ps";
               var ps:PlayerSetting = new PlayerSetting();
               ps.character = cid;
               ps.human = false;
               ps.exist = true;
               ps.level = 7;
               ps.team = -1;
               ps.lives = 99;
               ps.costume = -1;
               var col:int = (spawned % 11) - 5;
               ps.x_start = centerX + col * 24.0;
               ps.y_start = baseY - (spawned % 3) * 32.0;
               ps.x_respawn = centerX;
               ps.y_respawn = baseY - 60;
               ps.facingRight = (spawned % 2 == 0);

               stageStep = "newChar";
               try { sd.deactivateCharacters(); } catch (eDe:*) {}
               var ch:Character = new charCls(st, ps, sd);
               try { sd.activateCharacters(); } catch (eAc:*) {}
               existingMap[cid] = true;
               spawned++;
            }
            catch (eSp:*)
            {
               try { sd.activateCharacters(); } catch (eAc2:*) {}
               errCount++;
               if (errCount <= 3)
               {
                  var resChk:* = ResourceManager.getResourceByID(cid, false);
                  GameLogCtl.write("[DXGI-30P] spawn ERR cid=" + cid + " step=" + stageStep + " loaded=" + (resChk ? resChk.Loaded : "null") + " err=" + eSp + (eSp is Error ? (" msg=" + Error(eSp).message) : ""));
               }
            }
         }
         GameLogCtl.write("[DXGI-30P] Spawned " + spawned + " extra REAL distinct AI Characters (errs=" + errCount + ")! Total sd.Characters.length=" + sd.Characters.length);
      }

      private static function startSuiteTest(id:int) : void
      {
         cleanupSuiteTestEffects();
         s_suiteCurId = id;
         s_suiteFrame = 0;
         s_suiteDts = [];
         s_suiteDrawSum = 0;
         s_suitePresSum = 0;
         s_suiteSampleN = 0;
         s_suiteAirFpsSum = 0; s_suiteAirN = 0;
         s_suiteDxgiFpsSum = 0; s_suiteDxgiN = 0;
         s_suiteAsyncDone = false; s_suiteAsyncBytes = 0;
         s_suiteRayMs = 0;
         s_suiteMemStart = Number(System.totalMemory) / (1024.0 * 1024.0);

         if (Main.Root != null)
         {
            s_suiteSavedRootSx = Main.Root.scaleX;
            s_suiteSavedRootSy = Main.Root.scaleY;
            s_suiteSavedRootX  = Main.Root.x;
            s_suiteSavedRootY  = Main.Root.y;
         }

         // Duration per test (in frames at 30 FPS)
         if (id == 1) { s_suiteDur = 150; s_suiteCssPicks = 0; }
         else if (id == 4) s_suiteDur = 180;
         else if (id == 30) s_suiteDur = 150; // 30 real SSF2 Character instances baseline!
         else if (id == 31) s_suiteDur = 180; // 4 x 45-frame A/B breakdown windows!
         else if (id == 5) s_suiteDur = 120;
         else if (id == 30 && s_activeStageData != null)
         {
            // Spawn additional REAL AI Character instances so sd.Characters.length == 30!
            spawnRealCharactersToCount(30);
         }
         else if (id == 10) s_suiteDur = 96; // 48 frames ANE OFF + 48 frames ANE ON
         else if (id == 19) s_suiteDur = 84;
         else if (id == 20) s_suiteDur = 150;
         else s_suiteDur = 65;

         // Per-test setup
         if (id == 6 && s_suiteFxLayer)
         {
            s_suiteFxLayer.visible = true;
            for (var v:int = 0; v < 55; v++)
            {
               var vs:Sprite = new Sprite();
               vs.graphics.beginFill((v % 2 == 0) ? 0x60A5FA : 0x34D399, 0.35);
               vs.graphics.lineStyle(1.5, 0xFFFFFF, 0.45);
               vs.graphics.drawRoundRect(-18, -10, 36, 20, 8, 8);
               vs.graphics.endFill();
               vs.x = (v * 53) % STAGE_W;
               vs.y = (v * 37) % STAGE_H;
               s_suiteFxLayer.addChild(vs);
            }
         }
         else if ((id == 30 || id == 31) && s_activeStageData != null)
         {
            // Load all 22 additional distinct character SWFs first, then spawn all 30 real AI Characters!
            s_suite30Ready = false;
            if (id == 31)
            {
               s_prof31Sums = [0, 0, 0, 0];
               s_prof31EngSums = [0, 0, 0, 0];
               s_prof31Counts = [0, 0, 0, 0];
               if (!s_prof31Hooked)
               {
                  s_prof31Hooked = true;
                  try
                  {
                     s_activeStageData.addEventListener(SSF2Event.GAME_TICK_START, function(e:*):void { s_tickStartMs = getTimer(); });
                     s_activeStageData.addEventListener(SSF2Event.GAME_TICK_END, function(e:*):void {
                        if (s_tickStartMs > 0)
                        {
                           var em:int = getTimer() - s_tickStartMs;
                           if (em >= 0 && em < 500) s_engineMsEma = s_engineMsEma * 0.8 + em * 0.2;
                        }
                     });
                  }
                  catch (eEv:*) { GameLogCtl.write("[DXGI-PROF31] hook err: " + eEv); }
               }
            }
            var r30:Array = [
               "mario", "sonic", "link", "goku", "pikachu", "fox", "samus", "kirby",
               "marth", "ichigo", "naruto", "megaman", "peach", "donkeykong", "luigi",
               "captainfalcon", "ness", "jigglypuff", "zelda", "bowser",
               "falco", "ganondorf", "dedede", "lucario", "luffy",
               "metaknight", "pacman", "blackmage", "bomberman", "bandanadee"
            ];
            var toLoad:Array = [];
            for (var li:int = 0; li < r30.length; li++)
            {
               var res:* = ResourceManager.getResourceByID(r30[li], false);
               if (res != null && !res.Loaded) toLoad.push(r30[li]);
            }
            GameLogCtl.write("[DXGI-30P] Loading " + toLoad.length + " additional distinct character SWFs...");
            if (toLoad.length > 0)
            {
               ResourceManager.queueResources(toLoad);
               ResourceManager.load({
                  flushUnused: false,
                  oncomplete: function():void {
                     spawnRealCharactersToCount(30);
                     s_suiteStartMs = getTimer();
                     s_suite30Ready = true;
                  }
               });
            }
            else
            {
               spawnRealCharactersToCount(30);
               s_suiteStartMs = getTimer();
               s_suite30Ready = true;
            }
         }
         else if (id == 10)
         {
            setStressMode(2);
            setDxgiEnabled(false); // First half: Adobe AIR software
         }
         else if (id == 11 && s_suiteFxLayer)
         {
            s_suiteFxLayer.visible = true;
            for (var al:int = 0; al < 32; al++)
            {
               var sh:Shape = new Shape();
               sh.graphics.beginFill((al % 3 == 0) ? 0x38BDF8 : ((al % 3 == 1) ? 0xF472B6 : 0xFBBF24), 0.035);
               sh.graphics.drawRect(0, 0, STAGE_W, STAGE_H);
               sh.graphics.endFill();
               s_suiteFxLayer.addChild(sh);
            }
         }
         else if (id == 12)
         {
            s_lightingOn = true;
         }
         else if (id == 16)
         {
            if (!s_suiteRayBaQ) { s_suiteRayBaQ = new ByteArray(); s_suiteRayBaQ.endian = Endian.LITTLE_ENDIAN; }
            if (!s_suiteRayBaP) { s_suiteRayBaP = new ByteArray(); s_suiteRayBaP.endian = Endian.LITTLE_ENDIAN; }
            if (!s_suiteRayBaO) { s_suiteRayBaO = new ByteArray(); s_suiteRayBaO.endian = Endian.LITTLE_ENDIAN; s_suiteRayBaO.length = 512 * 16; }
            s_suiteRayBaP.position = 0; s_suiteRayBaP.length = 0;
            // 4 Battlefield platforms: x1, y1, x2, y2, oneWay
            s_suiteRayBaP.writeFloat(80);  s_suiteRayBaP.writeFloat(290); s_suiteRayBaP.writeFloat(560); s_suiteRayBaP.writeFloat(290); s_suiteRayBaP.writeFloat(0);
            s_suiteRayBaP.writeFloat(130); s_suiteRayBaP.writeFloat(220); s_suiteRayBaP.writeFloat(250); s_suiteRayBaP.writeFloat(220); s_suiteRayBaP.writeFloat(1);
            s_suiteRayBaP.writeFloat(390); s_suiteRayBaP.writeFloat(220); s_suiteRayBaP.writeFloat(510); s_suiteRayBaP.writeFloat(220); s_suiteRayBaP.writeFloat(1);
            s_suiteRayBaP.writeFloat(260); s_suiteRayBaP.writeFloat(155); s_suiteRayBaP.writeFloat(380); s_suiteRayBaP.writeFloat(155); s_suiteRayBaP.writeFloat(1);
         }
         else if (id == 18)
         {
            if (!s_suiteAsyncBa) { s_suiteAsyncBa = new ByteArray(); s_suiteAsyncBa.endian = Endian.LITTLE_ENDIAN; }
            try
            {
               var targetFile:File = File.applicationDirectory.resolvePath("data/engine/engine2.swf");
               DxgiCompositor.asyncReadFile(1018, targetFile.nativePath);
            }
            catch (eAs:*) {}
         }

         if (s_suiteTopTitle) s_suiteTopTitle.text = "TEST " + id + "  —  " + suiteTestName(id);
         paintSuiteResultBox(0xFBBF24, "Test results: RUNNING...", "Collecting windowed metrics...");
         GameLogCtl.write("[DXGI-SUITE] START TEST " + id + " (" + suiteTestName(id) + ")");
      }

      private static function profileDisplayTree(tag:String) : void
      {
         if (!Main.Root || !s_frameBmd) return;
         try
         {
            var wasVis:Boolean = Main.Root.visible;
            Main.Root.visible = true;
            var entries:Array = [];
            var topSlow:DisplayObjectContainer = null;
            var topSlowMs:int = -1;
            for (var i:int = 0; i < Main.Root.numChildren; i++)
            {
               var ch:DisplayObject = Main.Root.getChildAt(i);
               if (!ch || !ch.visible) continue;
               var t0:int = getTimer();
               s_frameBmd.draw(ch, s_drawMat, null, null, null, false);
               var ms:int = getTimer() - t0;
               var nc:int = (ch is DisplayObjectContainer) ? DisplayObjectContainer(ch).numChildren : 0;
               var nf:int = (ch.filters != null) ? ch.filters.length : 0;
               entries.push({ ms: ms, name: ch.name, cls: String(ch), nf: nf, nc: nc, cab: ch.cacheAsBitmap });
               if (ms > topSlowMs && (ch is DisplayObjectContainer) && nc > 0)
               {
                  topSlowMs = ms;
                  topSlow = DisplayObjectContainer(ch);
               }
            }
            entries.sortOn("ms", Array.NUMERIC | Array.DESCENDING);
            GameLogCtl.write("[DXGI-PROF] === " + tag + " | dt=" + s_dtEma.toFixed(1) + "ms outside=" + s_outsideMsEma.toFixed(1) + "ms draw=" + s_drawMsEma.toFixed(1) + "ms pres=" + s_presentMsEma.toFixed(1) + "ms ===");
            for (var k:int = 0; k < Math.min(8, entries.length); k++)
            {
               var e:Object = entries[k];
               GameLogCtl.write("[DXGI-PROF]   ROOT #" + (k + 1) + " " + e.ms + "ms | name=" + e.name + " " + e.cls + " | filters=" + e.nf + " children=" + e.nc + " cache=" + e.cab);
            }
            if (topSlow != null)
            {
               var sub:Array = [];
               for (var j:int = 0; j < topSlow.numChildren; j++)
               {
                  var sc:DisplayObject = topSlow.getChildAt(j);
                  if (!sc || !sc.visible) continue;
                  var st0:int = getTimer();
                  s_frameBmd.draw(sc, s_drawMat, null, null, null, false);
                  var sms:int = getTimer() - st0;
                  var snc:int = (sc is DisplayObjectContainer) ? DisplayObjectContainer(sc).numChildren : 0;
                  var snf:int = (sc.filters != null) ? sc.filters.length : 0;
                  sub.push({ ms: sms, name: sc.name, cls: String(sc), nf: snf, nc: snc, cab: sc.cacheAsBitmap });
               }
               sub.sortOn("ms", Array.NUMERIC | Array.DESCENDING);
               GameLogCtl.write("[DXGI-PROF]   --- Drill into " + topSlow.name + " (" + topSlow + ", " + topSlow.numChildren + " children) ---");
               for (var m:int = 0; m < Math.min(10, sub.length); m++)
               {
                  var se:Object = sub[m];
                  GameLogCtl.write("[DXGI-PROF]     SUB #" + (m + 1) + " " + se.ms + "ms | name=" + se.name + " " + se.cls + " | filters=" + se.nf + " children=" + se.nc + " cache=" + se.cab);
               }
            }
            Main.Root.visible = wasVis;
         }
         catch (eP:*)
         {
            GameLogCtl.write("[DXGI-PROF] err: " + eP);
         }
      }

      private static function stepSuiteWorkload(id:int) : void
      {
         if (id == 1)
         {
            // Actively move P1 hand & chip across the 77-character CSS grid and select multiple characters!
            try
            {
               var csm:* = MenuController.CurrentCharacterSelectMenu;
               if (csm && csm.PlayerChips && csm.PlayerChips.length > 0)
               {
                  var chip:Chip = csm.PlayerChips[0] as Chip;
                  if (chip && chip.HandMC)
                  {
                     chip.HandMC.visible = true;
                     // 5 target spots across the CSS roster grid
                     var targets:Array = [
                        [120, 75], [260, 75], [400, 110], [200, 145], [340, 145]
                     ];
                     var seg:int = int((s_suiteFrame - 1) / 30) % targets.length;
                     var subF:int = (s_suiteFrame - 1) % 30;
                     var tx:Number = Number(targets[seg][0]);
                     var ty:Number = Number(targets[seg][1]);
                     if (subF < 22)
                     {
                        chip.Held = true;
                        chip.X += (tx - chip.X) * 0.28;
                        chip.Y += (ty - chip.Y) * 0.28;
                        chip.HandMC.x = chip.X;
                        chip.HandMC.y = chip.Y;
                        chip.checkCollision();
                     }
                     else if (subF == 22)
                     {
                        chip.X = tx; chip.Y = ty;
                        chip.HandMC.x = tx; chip.HandMC.y = ty;
                        chip.checkCollision();
                        chip.Held = false; // Drop chip to select character!
                        s_suiteCssPicks++;
                     }
                  }
               }
            }
            catch (eCss:*) {}
         }
         if (id == 31 && s_activeStageData != null)
         {
            if (s_suiteFrame == 15) { resetProfAcc(); PROF_ACTIVE = true; }
            if (s_suiteFrame == 105) { PROF_ACTIVE = false; dumpProfAcc(); }
            if (s_suiteFrame >= 110) s_suiteFrame = s_suiteDur;
         }
         if (id == 4)
         {
            // Keep 8P Smash pure WGC GPU capture test (no mid-test ANE toggle)
         }
         else if (id == 6 && s_suiteFxLayer)
         {
            for (var v:int = 0; v < s_suiteFxLayer.numChildren; v++)
            {
               var c:DisplayObject = s_suiteFxLayer.getChildAt(v);
               c.x = (c.x + 2.5 + (v % 4)) % STAGE_W;
               c.y += Math.sin((s_suiteFrame + v) * 0.12) * 1.4;
               c.rotation += 2.0;
            }
         }
         else if (id == 7 && Main.Root != null)
         {
            var z:Number = 1.0 + 0.25 * (0.5 + 0.5 * Math.sin(s_suiteFrame * 0.18));
            Main.Root.scaleX = s_suiteSavedRootSx * z;
            Main.Root.scaleY = s_suiteSavedRootSy * z;
            Main.Root.x = s_suiteSavedRootX - (STAGE_W * (z - 1.0)) * 0.5;
            Main.Root.y = s_suiteSavedRootY - (STAGE_H * (z - 1.0)) * 0.5;
         }
         else if ((id == 8 || id == 9 || id == 20) && s_attached && s_enabled)
         {
            var cnt:int = (id == 8) ? 120 : ((id == 9) ? 200 : 80);
            s_spritesBa.position = 0; s_spritesBa.length = 0;
            for (var sp:int = 0; sp < cnt; sp++)
            {
               var px:Number = ((sp * 73 + s_suiteFrame * (6 + (sp % 5))) % LOGICAL_W);
               var py:Number = 60 + ((sp * 47 + int(Math.sin((s_suiteFrame + sp) * 0.1) * 40)) % (LOGICAL_H - 120));
               var rad:Number = (id == 9) ? (18 + (sp % 5) * 6) : (10 + (sp % 4) * 3);
               s_spritesBa.writeFloat(px);
               s_spritesBa.writeFloat(py);
               s_spritesBa.writeFloat(rad);
               s_spritesBa.writeFloat(s_suiteFrame * 0.1 + sp);
               s_spritesBa.writeFloat((sp % 3 == 0) ? 1.0 : 0.25);
               s_spritesBa.writeFloat((sp % 3 == 1) ? 0.85 : 0.45);
               s_spritesBa.writeFloat((sp % 3 == 2) ? 1.0 : 0.25);
               s_spritesBa.writeFloat(id == 9 ? 0.55 : 0.92);
               s_spritesBa.writeFloat(id == 8 ? 1.3 : 0.6);
               s_spritesBa.writeFloat(id == 8 ? 1.0 : 0.0);
            }
            DxgiCompositor.submitSprites(s_spritesBa);
         }
         else if (id == 10)
         {
            if (s_suiteFrame == 48)
            {
               setDxgiEnabled(true); // Switch to DXGI ANE ON for second half!
            }
            if (s_suiteFrame >= 12 && s_suiteFrame < 48)
            {
               s_suiteAirFpsSum += s_fpsEma; s_suiteAirN++;
            }
            else if (s_suiteFrame >= 60 && s_suiteFrame < 96)
            {
               s_suiteDxgiFpsSum += s_fpsEma; s_suiteDxgiN++;
            }
         }
         else if (id == 15 || id == 20)
         {
            var t0:int = getTimer();
            s_hitBa.position = 0; s_hitBa.length = 0;
            s_hurtBa.position = 0; s_hurtBa.length = 0;
            for (var h:int = 0; h < 80; h++)
            {
               var hx:Number = 80 + ((h * 19 + s_suiteFrame * 5) % 480);
               var hy:Number = 120 + ((h * 29) % 180);
               s_hitBa.writeFloat(h % 4); s_hitBa.writeFloat(h); s_hitBa.writeFloat(hx); s_hitBa.writeFloat(hy); s_hitBa.writeFloat(18); s_hitBa.writeFloat(18);
               s_hurtBa.writeFloat((h + 1) % 4); s_hurtBa.writeFloat(h); s_hurtBa.writeFloat(hx + 8); s_hurtBa.writeFloat(hy); s_hurtBa.writeFloat(18); s_hurtBa.writeFloat(18);
            }
            if (s_attached) s_lastHitCount = DxgiCompositor.solveHitboxes(s_hitBa, s_hurtBa, s_pairOutBa);
            s_lastCollMs = getTimer() - t0;
         }
         else if (id == 16 && s_attached)
         {
            s_suiteRayBaQ.position = 0; s_suiteRayBaQ.length = 0;
            for (var r:int = 0; r < 500; r++)
            {
               var rx:Number = 90 + ((r * 13 + s_suiteFrame * 3) % 460);
               var ry:Number = 100 + ((r * 7) % 180);
               s_suiteRayBaQ.writeFloat(rx); s_suiteRayBaQ.writeFloat(ry); s_suiteRayBaQ.writeFloat(rx); s_suiteRayBaQ.writeFloat(ry + 35);
            }
            var tr0:int = getTimer();
            DxgiCompositor.solveStageGround(s_suiteRayBaQ, s_suiteRayBaP, s_suiteRayBaO);
            s_suiteRayMs = getTimer() - tr0;
         }
         else if (id == 17 && s_attached)
         {
            var tp0:int = getTimer();
            DxgiCompositor.remapBitmapPalette(s_palBmd, s_palLutBa);
            s_lastPalMs = getTimer() - tp0;
         }
         else if (id == 18 && !s_suiteAsyncDone && s_attached)
         {
            if (s_suiteAsyncBa.length < 1048576) s_suiteAsyncBa.length = 1048576;
            s_suiteAsyncBa.position = 0;
            var st:int = DxgiCompositor.pollAsyncRead(1018, s_suiteAsyncBa);
            if (st > 0)
            {
               s_suiteAsyncDone = true;
               s_suiteAsyncBytes = st;
            }
         }
         else if (id == 19)
         {
            if (s_suiteFrame == 10 || s_suiteFrame == 42) setDxgiEnabled(false);
            else if (s_suiteFrame == 26 || s_suiteFrame == 58) setDxgiEnabled(true);
         }
         if (id == 20 && s_attached)
         {
            DxgiCompositor.remapBitmapPalette(s_palBmd, s_palLutBa);
         }
      }

      private static function evaluateSuiteTest() : void
      {
         var id:int = s_suiteCurId;
         var avgDt:Number = 33.3;
         var p95:Number = 33.3;
         var p99:Number = 33.3;
         var maxDt:Number = 33.3;
         if (s_suiteDts.length > 0)
         {
            var sumDt:Number = 0;
            for (var i:int = 0; i < s_suiteDts.length; i++) sumDt += Number(s_suiteDts[i]);
            avgDt = sumDt / s_suiteDts.length;
            s_suiteDts.sort(Array.NUMERIC);
            p95 = Number(s_suiteDts[Math.min(s_suiteDts.length - 1, int(s_suiteDts.length * 0.95))]);
            p99 = Number(s_suiteDts[Math.min(s_suiteDts.length - 1, int(s_suiteDts.length * 0.99))]);
            maxDt = Number(s_suiteDts[s_suiteDts.length - 1]);
         }
         var avgFps:Number = (avgDt > 0.1) ? Math.min(35.0, 1000.0 / avgDt) : 30.0;
         var avgDraw:Number = (s_suiteSampleN > 0) ? (s_suiteDrawSum / s_suiteSampleN) : s_drawMsEma;
         var avgPres:Number = (s_suiteSampleN > 0) ? (s_suitePresSum / s_suiteSampleN) : s_presentMsEma;
         var realChars:int = (s_activeStageData && s_activeStageData.Characters) ? s_activeStageData.Characters.length : 0;

         var passed:Boolean = false;
         var detail:String = "";

         switch (id)
         {
            case 1:
               passed = (avgFps >= 28.5 && avgPres <= 2.5);
               detail = avgFps.toFixed(1) + " FPS | picks=" + s_suiteCssPicks + " | draw " + avgDraw.toFixed(1) + "ms | pres " + avgPres.toFixed(1) + "ms";
               break;
            case 2:
               passed = (avgFps >= 29.0 && p95 <= 46 && avgPres <= 2.0);
               detail = avgFps.toFixed(1) + " FPS | p95 " + p95.toFixed(0) + "ms | draw " + avgDraw.toFixed(1) + "ms | pres " + avgPres.toFixed(1) + "ms";
               break;
            case 3:
               passed = (avgFps >= 28.5 && realChars >= 4 && avgPres <= 2.0);
               detail = avgFps.toFixed(1) + " FPS | chars=" + realChars + " | draw " + avgDraw.toFixed(1) + "ms | pres " + avgPres.toFixed(1) + "ms";
               break;
            case 4:
               passed = (avgFps >= 28.0 && realChars >= 8 && avgPres <= 2.0);
               detail = avgFps.toFixed(1) + " FPS | chars=" + realChars + " | draw " + avgDraw.toFixed(1) + "ms | pres " + avgPres.toFixed(1) + "ms";
               break;
            case 5:
               passed = (avgFps >= 29.0 && p99 <= 50);
               detail = avgFps.toFixed(1) + " FPS | p95 " + p95.toFixed(0) + "ms | p99 " + p99.toFixed(0) + "ms";
               break;
            case 6:
            case 7:
            case 8:
            case 9:
            case 11:
            case 12:
            case 13:
               passed = (avgFps >= 28.5 && avgPres <= 2.5);
               detail = avgFps.toFixed(1) + " FPS | draw " + avgDraw.toFixed(1) + "ms | pres " + avgPres.toFixed(1) + "ms";
               break;
            case 10:
               var airF:Number = (s_suiteAirN > 0) ? (s_suiteAirFpsSum / s_suiteAirN) : 0;
               var dxgiF:Number = (s_suiteDxgiN > 0) ? (s_suiteDxgiFpsSum / s_suiteDxgiN) : 0;
               passed = (dxgiF >= 28.0 && dxgiF > airF + 5.0);
               detail = "AIR OFF " + airF.toFixed(1) + " FPS -> DXGI ON " + dxgiF.toFixed(1) + " FPS";
               break;
            case 14:
               var nonBlk:int = 0;
               var bChk:BitmapData = s_matchBmd ? s_matchBmd : s_frameBmd;
               if (bChk)
               {
                  for (var sy:int = 1; sy <= 4; sy++)
                  {
                     for (var sx:int = 1; sx <= 4; sx++)
                     {
                        if ((bChk.getPixel(int(bChk.width * sx / 5), int(bChk.height * sy / 5)) & 0xFFFFFF) != 0) nonBlk++;
                     }
                  }
               }
               passed = (nonBlk >= 8 && avgFps >= 29.0);
               detail = "nonBlack=" + nonBlk + "/16 | " + avgFps.toFixed(1) + " FPS";
               break;
            case 15:
               passed = (s_lastCollMs <= 2 && avgFps >= 29.0);
               detail = "6400 checks: " + s_lastCollMs + "ms (hits=" + s_lastHitCount + ") | " + avgFps.toFixed(1) + " FPS";
               break;
            case 16:
               passed = (s_suiteRayMs <= 2 && avgFps >= 29.0);
               detail = "500 rays: " + s_suiteRayMs + "ms | " + avgFps.toFixed(1) + " FPS";
               break;
            case 17:
               passed = (s_lastPalMs <= 2 && avgFps >= 29.0);
               detail = "256x256 LUT: " + s_lastPalMs + "ms | " + avgFps.toFixed(1) + " FPS";
               break;
            case 18:
               passed = (s_suiteAsyncDone && s_suiteAsyncBytes > 100000 && avgFps >= 28.5);
               detail = "async=" + int(s_suiteAsyncBytes / 1024) + "KB | " + avgFps.toFixed(1) + " FPS | maxDt=" + maxDt.toFixed(0) + "ms";
               break;
            case 19:
               passed = (s_enabled && s_fpsEma >= 28.0);
               detail = "Recovered " + s_fpsEma.toFixed(1) + " FPS after 2x OFF/ON toggles";
               break;
            case 20:
               var memNow:Number = Number(System.totalMemory) / (1024.0 * 1024.0);
               var memDelta:Number = memNow - s_suiteMemStart;
               passed = (avgFps >= 28.5 && memDelta < 25.0);
               detail = avgFps.toFixed(1) + " FPS | memDelta=" + (memDelta >= 0 ? "+" : "") + memDelta.toFixed(1) + "MB";
               break;
            case 30:
            case 31:
               passed = (avgFps >= 28.0 && realChars >= 30);
               var cullPct:Number = (CPP_PAIRS_TOTAL > 0) ? (100.0 * (1.0 - Number(CPP_PAIRS_KEPT) / Number(CPP_PAIRS_TOTAL))) : 0;
               detail = avgFps.toFixed(1) + " FPS | dt " + avgDt.toFixed(1) + "ms | chars=" + realChars + " | cppCull=" + cullPct.toFixed(0) + "%";
               break;
         }

         if (passed) s_suitePassCount++; else s_suiteFailCount++;
         cleanupSuiteTestEffects();

         var resStr:String = passed ? "PASS" : "FAIL";
         paintSuiteResultBox(passed ? 0x22C55E : 0xEF4444, "Test results: " + resStr, detail);
         GameLogCtl.write("[DXGI-SUITE] TEST " + id + " " + resStr + " | " + suiteTestName(id) + " | " + detail + " | " + (s_attached ? DxgiCompositor.getStats() : ""));
      }

      private static function step20TestSuite() : void
      {
         if (!s_attached) return;
         ensureSuiteHud();
         if (!s_suiteActive)
         {
            s_suiteActive = true;
            s_suiteQueue = s_testCfg.suiteTests as Array;
            s_suiteIdx = 0;
            s_suitePhase = 0;
            s_suitePassCount = 0;
            s_suiteFailCount = 0;
            if (s_suiteHud) s_suiteHud.visible = true;
            if (s_pillBtn) s_pillBtn.visible = false;
         }

         if (s_suitePhase == 0)
         {
            var isMenu:Boolean = Boolean(s_testCfg.suiteIsMenu);
            if (isMenu)
            {
               if (s_tickCount < 210) return;
            }
            else
            {
               if (!s_activeStageData || s_activeStageData.Paused) return;
               var rdy:Boolean = false;
               try { rdy = Boolean(s_activeStageData.Ready); } catch (eR:*) { rdy = (s_activeStageData.StageRef != null); }
               if (!rdy) return;
               s_testMatchFrames++;
               var waitMatchF:int = (int(s_suiteQueue[s_suiteIdx]) == 30 || int(s_suiteQueue[s_suiteIdx]) == 31) ? 165 : 75;
               if (s_testMatchFrames < waitMatchF) return;
            }
            if (s_testCfg.suiteAneOff)
            {
               CPP_BROADPHASE_ENABLED = false;
               setDxgiEnabled(false);
               if (s_testCfg.suiteFullscreen && s_stage)
               {
                  try { s_stage.displayState = StageDisplayState.FULL_SCREEN_INTERACTIVE; } catch (eFsOff:*) {}
               }
            }
            else if (s_testCfg.suiteFullscreen && s_attached)
            {
               if (!s_enabled) setDxgiEnabled(true);
               if (!DxgiCompositor.isFullscreen()) DxgiCompositor.setFullscreen(true);
            }
            else if (!s_testCfg.suiteFullscreen && s_attached)
            {
               // Smart Hybrid: Windowed sleeps DXGI (0% background CPU!) while keeping Pass 1-6 AS3 + >=6P C++ broadphase!
               if (s_enabled) setDxgiEnabled(false);
            }
            s_suitePhase = 1;
            startSuiteTest(int(s_suiteQueue[s_suiteIdx]));
            return;
         }

         if (s_suitePhase == 1)
         {
            if ((s_suiteCurId == 30 || s_suiteCurId == 31) && !s_suite30Ready) return;
            s_suiteFrame++;
            stepSuiteWorkload(s_suiteCurId);

            // Sample after 10 warmup frames
            if (s_suiteFrame > 10)
            {
               s_suiteDts.push(s_dtEma);
               s_suiteDrawSum += s_drawMsEma;
               s_suitePresSum += s_presentMsEma;
               s_suiteSampleN++;
            }

            // Update top-left live telemetry & progress bar
            var isTimed30:Boolean = (s_suiteCurId == 30 && s_suiteStartMs > 0);
            var elapsedMs30:int = isTimed30 ? (getTimer() - s_suiteStartMs) : 0;
            if (s_suiteTopInfo)
            {
               if (isTimed30)
               {
                  s_suiteTopInfo.text = "FPS: " + s_fpsEma.toFixed(1) + " | draw: " + s_drawMsEma.toFixed(1) + "ms | pres: " + s_presentMsEma.toFixed(1) + "ms | " + int(elapsedMs30 / 1000) + "s / 60s";
               }
               else
               {
                  s_suiteTopInfo.text = "FPS: " + s_fpsEma.toFixed(1) + " | draw: " + s_drawMsEma.toFixed(1) + "ms | pres: " + s_presentMsEma.toFixed(1) + "ms | " + s_suiteFrame + "/" + s_suiteDur;
               }
            }
            if (s_suiteProgBar)
            {
               var frac:Number = isTimed30 ? Math.min(1.0, Number(elapsedMs30) / 60000.0) : Math.min(1.0, Number(s_suiteFrame) / Number(Math.max(1, s_suiteDur)));
               s_suiteProgBar.graphics.clear();
               s_suiteProgBar.graphics.beginFill(0x1E293B, 0.9);
               s_suiteProgBar.graphics.drawRect(16, 48, 320, 4);
               s_suiteProgBar.graphics.endFill();
               s_suiteProgBar.graphics.beginFill(0x38BDF8, 1.0);
               s_suiteProgBar.graphics.drawRect(16, 48, 320 * frac, 4);
               s_suiteProgBar.graphics.endFill();
            }

            var doneNow:Boolean = isTimed30 ? (elapsedMs30 >= 60000) : (s_suiteFrame >= s_suiteDur);
            if (doneNow)
            {
               evaluateSuiteTest();
               s_suitePhase = 2;
               s_suiteHold = 0;
            }
            return;
         }

         if (s_suitePhase == 2)
         {
            s_suiteHold++;
            if (s_suiteHold == 3 && s_testCfg.suiteOutDir)
            {
               var numPad:String = (s_suiteCurId < 10 ? "0" : "") + s_suiteCurId;
               var pngPath:String = String(s_testCfg.suiteOutDir) + "\\test_" + numPad + ".png";
               DxgiCompositor.captureFramePng(pngPath);
            }
            if (s_suiteHold >= 18)
            {
               s_suiteIdx++;
               if (s_suiteIdx < s_suiteQueue.length)
               {
                  s_suitePhase = 1;
                  startSuiteTest(int(s_suiteQueue[s_suiteIdx]));
               }
               else
               {
                  GameLogCtl.write("[DXGI-SUITE] RUN_DONE passed=" + s_suitePassCount + " failed=" + s_suiteFailCount);
                  finishTest();
               }
            }
         }
      }
   }
}
