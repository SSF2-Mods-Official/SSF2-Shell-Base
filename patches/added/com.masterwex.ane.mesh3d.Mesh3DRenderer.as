package com.masterwex.ane.mesh3d
{
   import flash.display.BitmapData;
   import flash.external.ExtensionContext;
   import flash.filesystem.File;
   import flash.filesystem.FileMode;
   import flash.filesystem.FileStream;

   public class Mesh3DRenderer
   {
      private static var _ctx:ExtensionContext;
      private static var _initErr:String = "";

      public function Mesh3DRenderer()
      {
         super();
      }

      public static function initialize() : Boolean
      {
         if (_ctx) return true;
         try
         {
            _ctx = ExtensionContext.createExtensionContext("com.masterwex.ane.mesh3d", null);
            if (_ctx)
            {
               _initErr = "";
               return true;
            }
            _initErr = "createExtensionContext returned null";
         }
         catch (e:Error)
         {
            _initErr = String(e);
         }
         return false;
      }

      public static function isSupported() : Boolean
      {
         if (!_ctx && !initialize()) return false;
         return Boolean(_ctx.call("isSupported"));
      }

      public static function resolveNativePath(relPath:String) : String
      {
         if (!relPath) return "";
         try
         {
            var f:File = File.applicationDirectory.resolvePath(relPath);
            if (f && f.exists) return f.nativePath;
         }
         catch (e:Error) {}
         return "";
      }

      public static function resolveFileUrl(relPath:String) : String
      {
         if (!relPath) return "";
         try
         {
            var f:File = File.applicationDirectory.resolvePath(relPath);
            if (f && f.exists) return f.url;
         }
         catch (e:Error) {}
         return "";
      }

      public static function loadGlb(path:String, width:int = 960, height:int = 540) : int
      {
         if (!_ctx && !initialize()) return -1;
         return int(_ctx.call("loadGlb", path, width, height));
      }

      public static function loadGlbRelative(relPath:String, width:int = 960, height:int = 540) : int
      {
         var absPath:String = resolveNativePath(relPath);
         if (!absPath) return -1;
         return loadGlb(absPath, width, height);
      }

      public static function render(
         handle:int, target:BitmapData,
         camX:Number, camY:Number, camZ:Number,
         lookX:Number, lookY:Number, lookZ:Number,
         fovDeg:Number = 45,
         offX:Number = 0, offY:Number = 0, offZ:Number = 0,
         scX:Number = 1, scY:Number = 1, scZ:Number = 1) : Boolean
      {
         if (!_ctx || handle <= 0 || !target) return false;
         return Boolean(_ctx.call("render", handle, target, camX, camY, camZ, lookX, lookY, lookZ, fovDeg, offX, offY, offZ, scX, scY, scZ));
      }

      public static function setOrbit(handle:int, yawDeg:Number, pitchDeg:Number) : void
      {
         if (_ctx && handle > 0) _ctx.call("setOrbit", handle, yawDeg, pitchDeg);
      }

      public static function setSpritePlane(
         handle:int, bmp:BitmapData,
         leftSsf2:Number, topSsf2:Number, rightSsf2:Number, bottomSsf2:Number,
         platCenterX:Number, floorY:Number, platWidth:Number) : Boolean
      {
         if (!_ctx || handle <= 0 || !bmp) return false;
         return Boolean(_ctx.call("setSpritePlane", handle, bmp, leftSsf2, topSsf2, rightSsf2, bottomSsf2, platCenterX, floorY, platWidth));
      }

      public static function clearSpritePlane(handle:int) : void
      {
         if (_ctx && handle > 0) _ctx.call("clearSpritePlane", handle);
      }

      public static function setAnimTime(handle:int, timeSec:Number) : void
      {
         if (_ctx && handle > 0) _ctx.call("setAnimTime", handle, timeSec);
      }

      public static function setNodeOffset(handle:int, nodeIdx:int, dx:Number, dy:Number, dz:Number) : void
      {
         if (_ctx && handle > 0) _ctx.call("setNodeOffset", handle, nodeIdx, dx, dy, dz);
      }

      public static function setTint(handle:int, r:Number, g:Number, b:Number) : void
      {
         if (_ctx && handle > 0) _ctx.call("setTint", handle, r, g, b);
      }

      public static function setCustomBoxes(handle:int, boxesSpec:String, platCenterX:Number, floorY:Number, platWidth:Number) : Boolean
      {
         if (!_ctx || handle <= 0) return false;
         return Boolean(_ctx.call("setCustomBoxes", handle, boxesSpec || "", platCenterX, floorY, platWidth));
      }

      public static function createBlankScene(width:int = 960, height:int = 540) : int
      {
         if (!_ctx && !initialize()) return -1;
         return int(_ctx.call("createBlankScene", width, height));
      }

      public static function setCustomScene(handle:int, sceneSpec:String, platCenterX:Number, floorY:Number, platWidth:Number) : Boolean
      {
         if (!_ctx || handle <= 0) return false;
         return Boolean(_ctx.call("setCustomScene", handle, sceneSpec || "", platCenterX, floorY, platWidth));
      }

      public static function setCustomBatchOffset(handle:int, shapeId:int, dx:Number, dy:Number, dz:Number) : void
      {
         if (_ctx && handle > 0) _ctx.call("setCustomBatchOffset", handle, shapeId, dx, dy, dz);
      }

      public static function readStageFile(relPath:String) : String
      {
         if (!relPath || relPath.indexOf("..") >= 0 || relPath.indexOf("expansions/stages/") != 0) return "";
         try
         {
            var f:File = File.applicationDirectory.resolvePath(relPath);
            if (!f || !f.exists) return "";
            var fs:FileStream = new FileStream();
            fs.open(f, FileMode.READ);
            var s:String = fs.readUTFBytes(fs.bytesAvailable);
            fs.close();
            return s;
         }
         catch (e:Error) {}
         return "";
      }

      public static function writeStageFile(relPath:String, content:String) : Boolean
      {
         if (!relPath || relPath.indexOf("..") >= 0 || relPath.indexOf("expansions/stages/") != 0) return false;
         try
         {
            var f:File = new File(File.applicationDirectory.nativePath).resolvePath(relPath);
            if (f.parent && !f.parent.exists) f.parent.createDirectory();
            var fs:FileStream = new FileStream();
            fs.open(f, FileMode.WRITE);
            fs.writeUTFBytes(content == null ? "" : content);
            fs.close();
            return true;
         }
         catch (e:Error) {}
         return false;
      }

      public static function unload(handle:int) : void
      {
         if (_ctx && handle > 0) _ctx.call("unload", handle);
      }

      public static function getLastError() : String
      {
         if (!_ctx) return _initErr || "no context";
         return String(_ctx.call("getLastError"));
      }
   }
}
