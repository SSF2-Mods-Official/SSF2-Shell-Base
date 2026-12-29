package com.masterwex.ane.dxgicomp
{
   import flash.display.BitmapData;
   import flash.external.ExtensionContext;
   import flash.utils.ByteArray;

   public class DxgiCompositor
   {
      private static var _ctx:ExtensionContext;
      private static var _initErr:String = "";

      public function DxgiCompositor()
      {
         super();
      }

      public static function initialize() : Boolean
      {
         if (_ctx) return true;
         try
         {
            _ctx = ExtensionContext.createExtensionContext("com.masterwex.ane.dxgicomp", null);
            if (_ctx) { _initErr = ""; return true; }
            _initErr = "createExtensionContext returned null";
         }
         catch (e:Error)
         {
            _initErr = String(e);
         }
         return false;
      }

      public static function attachWindow(logicalW:int = 960, logicalH:int = 540) : Boolean
      {
         if (!_ctx && !initialize()) return false;
         return Boolean(_ctx.call("attachWindow", logicalW, logicalH));
      }

      public static function syncSize() : Boolean
      {
         if (!_ctx) return false;
         return Boolean(_ctx.call("syncSize"));
      }

      public static function setFullscreen(fs:Boolean) : Boolean
      {
         if (!_ctx) return false;
         return Boolean(_ctx.call("setFullscreen", fs));
      }

      public static function isFullscreen() : Boolean
      {
         if (!_ctx) return false;
         return Boolean(_ctx.call("isFullscreen"));
      }

      public static function isGpuCaptureActive() : Boolean
      {
         if (!_ctx) return false;
         return Boolean(_ctx.call("isGpuCaptureActive"));
      }

      public static function isLowPowerGpu() : Boolean
      {
         if (!_ctx && !initialize()) return false;
         return Boolean(_ctx.call("isLowPowerGpu"));
      }

      public static function presentFrame(bmd:BitmapData, lights:ByteArray = null, shadows:ByteArray = null, matchLightingOn:Boolean = false) : Boolean
      {
         if (!_ctx) return false;
         if (!bmd && !lights && !shadows && !matchLightingOn) return Boolean(_ctx.call("presentFrame"));
         return Boolean(_ctx.call("presentFrame", bmd, lights, shadows, matchLightingOn));
      }

      /** Pillar 1: Submit GPU sprite batch (10 floats/sprite: x,y,rad,rot,r,g,b,a,glow,shape). */
      public static function submitSprites(sprites:ByteArray) : int
      {
         if (!_ctx) return 0;
         if (!sprites) return int(_ctx.call("submitSprites"));
         return int(_ctx.call("submitSprites", sprites));
      }

      /** Pillar 1 Full Offload: Upload cached fighter/sprite BitmapData to VRAM texture. */
      public static function uploadSpriteTex(texId:int, bmd:BitmapData) : Boolean
      {
         if (!_ctx || !bmd) return false;
         return Boolean(_ctx.call("uploadSpriteTex", texId, bmd));
      }

      /** Pillar 1 Full Offload: Submit textured GPU quads (7 floats/quad: texId,x,y,w,h,flipX,alpha). */
      public static function submitTexturedSprites(quads:ByteArray) : int
      {
         if (!_ctx) return 0;
         if (!quads) return int(_ctx.call("submitTexturedSprites"));
         return int(_ctx.call("submitTexturedSprites", quads));
      }

      /** Pillar 2A: Native C++ Hitbox vs Hurtbox solver (6 floats/box -> 4 floats/hit). Zero AS3 GC! */
      public static function solveHitboxes(hitboxes:ByteArray, hurtboxes:ByteArray, outPairs:ByteArray) : int
      {
         if (!_ctx || !hitboxes || !hurtboxes || !outPairs) return 0;
         return int(_ctx.call("solveHitboxes", hitboxes, hurtboxes, outPairs));
      }

      /** Pillar 2B: Native C++ Stage Ground/Platform solver (replaces Flash hitTestPoint). */
      public static function solveStageGround(queries:ByteArray, platforms:ByteArray, outResults:ByteArray) : int
      {
         if (!_ctx || !queries || !platforms || !outResults) return 0;
         return int(_ctx.call("solveStageGround", queries, platforms, outResults));
      }

      /** Pillar 3A: In-place C++ alt-costume palette remap over BitmapData (256 RGBA entries). */
      public static function remapBitmapPalette(bmd:BitmapData, lut:ByteArray) : Boolean
      {
         if (!_ctx || !bmd || !lut) return false;
         return Boolean(_ctx.call("remapBitmapPalette", bmd, lut));
      }

      /** Pillar 3B: Offload file reads to a background C++ thread (zero AIR main-thread hitch). */
      public static function asyncReadFile(reqId:int, path:String) : Boolean
      {
         if (!_ctx || !path) return false;
         return Boolean(_ctx.call("asyncReadFile", reqId, path));
      }

      public static function pollAsyncRead(reqId:int, outBytes:ByteArray) : int
      {
         if (!_ctx || !outBytes) return -1;
         return int(_ctx.call("pollAsyncRead", reqId, outBytes));
      }

      public static function setOverlayVisible(vis:Boolean) : void
      {
         if (_ctx) _ctx.call("setOverlayVisible", vis);
      }

      public static function captureFramePng(path:String) : Boolean
      {
         if (!_ctx) return false;
         return Boolean(_ctx.call("captureFramePng", path));
      }

      public static function getStats() : String
      {
         if (!_ctx) return _initErr || "no context";
         return String(_ctx.call("getStats"));
      }

      public static function getLastError() : String
      {
         if (!_ctx) return _initErr || "no context";
         return String(_ctx.call("getLastError"));
      }

      public static function shutdown() : void
      {
         if (_ctx) { _ctx.call("shutdown"); _ctx.dispose(); _ctx = null; }
      }
   }
}
