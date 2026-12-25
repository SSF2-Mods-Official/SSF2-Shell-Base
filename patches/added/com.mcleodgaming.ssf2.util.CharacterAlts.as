package com.mcleodgaming.ssf2.util
{
   import flash.display.CapsStyle;
   import flash.display.DisplayObject;
   import flash.display.DisplayObjectContainer;
   import flash.display.JointStyle;
   import flash.display.LineScaleMode;
   import flash.display.Loader;
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.events.IOErrorEvent;
   import flash.events.MouseEvent;
   import flash.filesystem.File;
   import flash.filesystem.FileMode;
   import flash.filesystem.FileStream;
   import flash.filters.GlowFilter;
   import flash.media.Sound;
   import flash.net.URLRequest;
   import flash.system.ApplicationDomain;
   import flash.system.LoaderContext;
   import flash.text.TextField;
   import flash.text.TextFieldAutoSize;
   import flash.text.TextFormat;
   import flash.utils.ByteArray;
   import flash.utils.CompressionAlgorithm;

   /**
    * Alternate files for a character the game already has (expansions/alts/alts.json).
    * Jump cycles every alt. Costume-tied picks also set PlayerSetting.costume.
    * mode "sounds": keep stock character SWF; play clips from sounds/ via tryGetAltSound.
    * Otherwise UrlOverride swaps the character SWF (GameBanana sound packs).
    */
   public class CharacterAlts
   {
      private static var m_data:Object = null;
      private static var m_scanned:Boolean = false;
      private static var m_picks:Object = {};
      private static var m_costumes:Object = {};
      private static var m_echoParent:Object = {};
      /** Cap eager Sound decode on apply — remaining clips load on first play. */
      private static const MAX_SOUND_PRELOAD:int = 16;
      /** linkage → relative path under applicationDirectory (sound-only alts). */
      private static var m_soundFiles:Object = {};
      /** folderRel → { linkage: relPath } for per-player sound-only alts. */
      private static var m_soundFilesByFolder:Object = {};
      /** path → Sound cache */
      private static var m_soundCache:Object = {};
      /** Per-player isolated SWF sound domains for clone matches with mixed alts: url → ApplicationDomain */
      private static var m_altSwfDomains:Object = {};
      private static var m_altSwfLoaders:Object = {};
      /** Characters currently in per-player split mode (mixed alts in the same match). */
      private static var m_splitChars:Object = {};
      /** playerId (1..4) → canonical base character for current match. */
      private static var m_matchCharByPlayer:Object = {};
      /** Stack of active (playerId, statsName) sound contexts during Character tick / playSound. */
      private static var m_ctxPlayers:Array = [];
      private static var m_ctxChars:Array = [];

      public function CharacterAlts()
      {
         super();
      }

      public static function load() : void
      {
         if(m_scanned)
         {
            return;
         }
         var file:File = null;
         var stream:FileStream = null;
         var chars:int = 0;
         var alts:int = 0;
         var id:String = null;
         m_data = {};
         m_echoParent = {};
         try
         {
            file = File.applicationDirectory.resolvePath("expansions/alts/alts.json");
            if(file.exists)
            {
               stream = new FileStream();
               stream.open(file,FileMode.READ);
               var parsed:Object = JSON.parse(stream.readUTFBytes(stream.bytesAvailable));
               stream.close();
               if(parsed && parsed.characters)
               {
                  m_data = parsed.characters;
               }
            }
         }
         catch(err:*)
         {
            GameLog.write("[alts] load failed " + err);
            m_data = {};
         m_echoParent = {};
         }
         scanCharacterFolders();
         for(id in m_data)
         {
            if(m_data[id] is Array && m_data[id].length > 0)
            {
               chars++;
               alts += m_data[id].length;
            }
         }
         m_scanned = true;
         GameLog.write("[alts] load characters=" + chars + " alts=" + alts + " via=json+character");
      }

      /** info.json alts=parent. The file in the folder is the whole SWF. */
      private static function scanCharacterFolders() : void
      {
         var root:File = File.applicationDirectory.resolvePath("expansions/character");
         var listing:Array = null;
         var i:int = 0;
         var folder:File = null;
         var infoFile:File = null;
         var stream:FileStream = null;
         var info:Object = null;
         var parent:String = null;
         var swf:File = null;
         var rel:String = null;
         var entry:Object = null;
         var list:Array = null;
         if(!root.exists || !root.isDirectory)
         {
            return;
         }
         listing = root.getDirectoryListing();
         for(i = 0; i < listing.length; i++)
         {
            folder = listing[i] as File;
            if(!folder || !folder.isDirectory)
            {
               continue;
            }
            infoFile = folder.resolvePath("info.json");
            if(!infoFile.exists)
            {
               continue;
            }
            try
            {
               stream = new FileStream();
               stream.open(infoFile,FileMode.READ);
               info = JSON.parse(stream.readUTFBytes(stream.bytesAvailable));
               stream.close();
            }
            catch(err:*)
            {
               continue;
            }
            if(!info || !info.alts || String(info.alts).length == 0)
            {
               continue;
            }
            var isEcho:Boolean = Boolean(info.altKind && String(info.altKind).toLowerCase() == "echo");
            parent = String(info.alts);
            swf = firstSwf(folder);
            if(!swf)
            {
               continue;
            }
            if(isEcho)
            {
               var echoId:String = info.id ? String(info.id) : folder.name;
               entry = {
                  "name":info.name ? String(info.name) : folder.name,
                  "folder":"character/" + folder.name,
                  "scope":"all",
                  "isEcho":true,
                  "echoId":echoId,
                  "parent":parent,
                  "shareCostumes":false,
                  "sharePa":false,
                  "files":{}
               };
               m_echoParent[echoId] = parent;
            }
            else
            {
               rel = "expansions/character/" + folder.name + "/" + swf.name;
               entry = {
                  "name":info.name ? String(info.name) : folder.name,
                  "folder":"character/" + folder.name,
                  "scope":info.scope ? String(info.scope) : "all",
                  "shareCostumes":true,
                  "sharePa":true,
                  "files":{}
               };
               entry.files[parent] = rel;
            }
            if(!(m_data[parent] is Array))
            {
               m_data[parent] = [];
            }
            list = m_data[parent] as Array;
            list.push(entry);
         }
      }

      private static function firstSwf(folder:File) : File
      {
         var listing:Array = folder.getDirectoryListing();
         var i:int = 0;
         var f:File = null;
         var name:String = null;
         for(i = 0; i < listing.length; i++)
         {
            f = listing[i] as File;
            if(!f || f.isDirectory)
            {
               continue;
            }
            name = f.name.toLowerCase();
            if(name.length > 4 && (name.substr(name.length - 4) == ".swf" || name.substr(name.length - 4) == ".ssf"))
            {
               return f;
            }
         }
         return null;
      }

      public static function canonicalParent(character:String) : String
      {
         if(m_data == null)
         {
            load();
         }
         if(character && m_echoParent[character])
         {
            return String(m_echoParent[character]);
         }
         return character;
      }

      public static function isEchoCharacter(character:String) : Boolean
      {
         if(m_data == null)
         {
            load();
         }
         return Boolean(character && m_echoParent[character]);
      }

      public static function resolvedCharacter(player:int, character:String) : String
      {
         var base:String = canonicalParent(character);
         var alt:int = picked(player,base);
         var list:Array = null;
         if(alt <= 0)
         {
            return base;
         }
         list = cycleList(base);
         if(list && alt <= list.length && list[alt - 1] && Boolean(list[alt - 1].isEcho))
         {
            return String(list[alt - 1].echoId);
         }
         return base;
      }

      private static function listFor(character:String) : Array
      {
         var base:String = canonicalParent(character);
         if(!base || !(m_data[base] is Array))
         {
            return null;
         }
         return m_data[base] as Array;
      }

      private static function isAllScope(entry:Object) : Boolean
      {
         if(!entry)
         {
            return true;
         }
         var scope:String = entry.scope ? String(entry.scope) : "all";
         return scope.length == 0 || scope.toLowerCase() == "all";
      }

      /** Local voice alt: mode "sounds" or empty files map — stock SWF + sounds folder. */
      private static function isSoundOnly(entry:Object) : Boolean
      {
         var mode:String = null;
         var n:int = 0;
         var k:String = null;
         if(!entry || Boolean(entry.isEcho))
         {
            return false;
         }
         mode = entry.mode ? String(entry.mode).toLowerCase() : "";
         if(mode == "sounds")
         {
            return true;
         }
         if(!entry.files)
         {
            return true;
         }
         for(k in entry.files)
         {
            n++;
         }
         return n == 0;
      }

      private static function hasFileMap(entry:Object) : Boolean
      {
         var k:String = null;
         if(!entry || !entry.files || isSoundOnly(entry))
         {
            return false;
         }
         for(k in entry.files)
         {
            return true;
         }
         return false;
      }

      /** Every alt for the character (jump list). */
      private static function cycleList(character:String) : Array
      {
         var list:Array = listFor(character);
         return list ? list : [];
      }

      public static function count(character:String) : int
      {
         return cycleList(character).length;
      }

      /** 0 is stock, 1..count is an alt in cycleList order. */
      public static function picked(player:int, character:String) : int
      {
         var base:String = canonicalParent(character);
         var pick:Object = m_picks[player];
         if(!pick || canonicalParent(String(pick.character)) != base)
         {
            return 0;
         }
         return int(pick.alt);
      }

      /**
       * Advance jump pick. When the next entry is costume-tied, sets playerSettings.costume
       * (if provided) and records onCostumeChange so apply() uses that voice.
       */
      public static function cycle(player:int, character:String, playerSettings:Object = null) : int
      {
         var base:String = canonicalParent(character);
         var list:Array = cycleList(base);
         var total:int = list.length;
         var next:int = 0;
         var entry:Object = null;
         var cos:int = 0;
         if(total <= 0)
         {
            return 0;
         }
         next = (picked(player,base) + 1) % (total + 1);
         m_picks[player] = {
            "character":base,
            "alt":next,
            "at":new Date().time
         };
         GameLog.write("[alts] cycle p=" + player + " character=" + base + " alt=" + next + "/" + total);
         if(next > 0 && next <= list.length)
         {
            entry = list[next - 1];
            if(entry && !Boolean(entry.isEcho) && !isAllScope(entry))
            {
               cos = int(entry.costume);
               if(playerSettings)
               {
                  playerSettings.costume = cos;
               }
               onCostumeChange(player,base,cos);
               GameLog.write("[alts] cycle costume=" + cos + " scope=costume p=" + player);
            }
         }
         apply();
         return next;
      }

      /** CSS main HUD keeps the vanilla display name; alt names render beside the mic icon. */
      public static function label(player:int, character:String, stockName:String) : String
      {
         return null;
      }

      public static function altNameFor(player:int, character:String) : String
      {
         var base:String = canonicalParent(character);
         var list:Array = cycleList(base);
         var alt:int = picked(player,base);
         var entry:Object = null;
         if(alt <= 0 || !list || alt > list.length)
         {
            return "";
         }
         entry = list[alt - 1];
         if(entry && entry.name && String(entry.name).length > 0)
         {
            return String(entry.name);
         }
         return "";
      }

      /** Lucide mic-vocal, drawn beside the CSS name when this character has alts. */
      public static function placeVoiceMark(display:DisplayObjectContainer, character:String, player:int = 0) : void
      {
         var mark:Sprite = null;
         if(!display)
         {
            return;
         }
         mark = findMic(display);
         if(!character || character == "random" || character == "xp" || count(character) <= 0)
         {
            if(mark && mark.parent)
            {
               mark.parent.removeChild(mark);
               GameLog.write("[alts] voice mark hide character=" + character);
            }
            placeAltLabel(display,character,player,null);
            return;
         }
         if(!mark)
         {
            mark = new Sprite();
            mark.name = "alt_mic";
            mark.mouseEnabled = false;
            mark.mouseChildren = false;
            drawMicVocal(mark);
            display.addChild(mark);
         }
         mark.x = 128.9;
         mark.y = 51.55;
         mark.name = "alt_mic|" + player + "|" + character;
         display.setChildIndex(mark,display.numChildren - 1);
         placeAltLabel(display,character,player,mark);
         GameLog.write("[alts] voice mark character=" + character);
      }

      private static function placeAltLabel(display:DisplayObjectContainer, character:String, player:int, mark:Sprite) : void
      {
         var tf:TextField = null;
         var altText:String = "";
         var srcTf:TextField = null;
         var srcFmt:TextFormat = null;
         var fontName:String = "_sans";
         var halfSize:int = 9;
         var useEmbed:Boolean = false;
         var fmt:TextFormat = null;
         if(!display)
         {
            return;
         }
         tf = display.getChildByName("alt_voice_label") as TextField;
         altText = (mark && player > 0) ? altNameFor(player,character) : "";
         if(mark && player > 0 && !altText)
         {
            altText = "Default";
         }
         if(!altText)
         {
            if(tf && tf.parent)
            {
               tf.parent.removeChild(tf);
            }
            return;
         }
         if(!tf)
         {
            tf = new TextField();
            tf.name = "alt_voice_label";
            tf.mouseEnabled = false;
            tf.selectable = false;
            tf.autoSize = TextFieldAutoSize.NONE;
            tf.width = 100;
            tf.height = 20;
            tf.filters = [new GlowFilter(0x000000,1,2.5,2.5,4,2)];
            display.addChild(tf);
         }
         try
         {
            srcTf = display["nameTxt"] as TextField;
            if(srcTf)
            {
               srcFmt = srcTf.getTextFormat();
               if(srcFmt && srcFmt.font)
               {
                  fontName = String(srcFmt.font);
               }
               if(srcFmt && Number(srcFmt.size) > 0)
               {
                  halfSize = Math.max(8,Math.round(Number(srcFmt.size) * 0.5));
               }
               useEmbed = Boolean(srcTf.embedFonts);
            }
         }
         catch(fmtErr:*)
         {
         }
         tf.embedFonts = useEmbed;
         fmt = new TextFormat(fontName,halfSize,0xFFFFFF,true,null,null,null,null,"right");
         tf.defaultTextFormat = fmt;
         tf.text = altText;
         tf.setTextFormat(fmt);
         tf.x = mark.x - 104;
         tf.y = mark.y + 4;
         display.setChildIndex(tf,display.numChildren - 1);
      }

      private static function findMic(display:DisplayObjectContainer) : Sprite
      {
         var i:int = 0;
         var child:Sprite = null;
         if(!display)
         {
            return null;
         }
         for(i = 0; i < display.numChildren; i++)
         {
            child = display.getChildAt(i) as Sprite;
            if(child && child.name && child.name.indexOf("alt_mic") == 0)
            {
               return child;
            }
         }
         return null;
      }

      public static function hitVoiceMark(display:DisplayObjectContainer, stageX:Number, stageY:Number) : Boolean
      {
         var mark:Sprite = findMic(display);
         return mark != null && mark.hitTestPoint(stageX,stageY,true);
      }

      public static function handOnVoiceMark(display:DisplayObjectContainer, handBox:DisplayObject) : Boolean
      {
         var mark:Sprite = findMic(display);
         return mark != null && handBox != null && handBox.hitTestObject(mark);
      }

      private static function clickMic(mark:Sprite) : void
      {
         var parts:Array = mark.name.split("|");
         var player:int = parts.length > 1 ? int(parts[1]) : 0;
         var character:String = parts.length > 2 ? String(parts[2]) : "";
         var node:* = mark.parent;
         if(!character || player <= 0)
         {
            return;
         }
         GameLog.write("[alts] mic click p=" + player + " character=" + character);
         while(node)
         {
            try
            {
               node.cycleCharacterAlt(player);
               return;
            }
            catch(ce:*)
            {
               node = node.parent;
            }
         }
         cycle(player,character,null);
         placeAltLabel(mark.parent as DisplayObjectContainer,character,player,mark);
         node = mark.parent;
         while(node)
         {
            try
            {
               node.refreshAltName(player,character);
               break;
            }
            catch(err:*)
            {
               node = node.parent;
            }
         }
      }

      private static function drawMicVocal(mark:Sprite) : void
      {
         var s:Number = 0.9;
         mark.graphics.beginFill(0xFFFFFF,0);
         mark.graphics.drawRect(0,0,24 * s,24 * s);
         mark.graphics.endFill();
         strokeMic(mark,9,0x000000,1);
         strokeMic(mark,3,0xFFFFFF,1);
      }

      private static function strokeMic(mark:Sprite, thick:Number, color:uint, alpha:Number) : void
      {
         var s:Number = 0.9;
         mark.graphics.lineStyle(thick,color,alpha,false,LineScaleMode.NORMAL,CapsStyle.ROUND,JointStyle.ROUND);
         mark.graphics.drawCircle(16 * s,7 * s,5 * s);
         mark.graphics.moveTo(11 * s,7.6 * s);
         mark.graphics.lineTo(5 * s,15.8 * s);
         mark.graphics.lineTo(6.2 * s,17.1 * s);
         mark.graphics.lineTo(7.1 * s,17.9 * s);
         mark.graphics.lineTo(15.1 * s,12 * s);
         mark.graphics.moveTo(16.5 * s,21.2 * s);
         mark.graphics.curveTo(14 * s,20 * s,13 * s,20 * s);
         mark.graphics.curveTo(8 * s,20 * s,7 * s,22 * s);
         mark.graphics.curveTo(6 * s,19 * s,11.5 * s,17.5 * s);
      }

      /** Match HUD keeps the vanilla DisplayName. Alt names stay on the CSS label. Null → stock name. */
      public static function hudName(player:int, character:String, stockName:String) : String
      {
         return null;
      }

      public static function onSetPlayer(player:int, character:String) : void
      {
         var base:String = canonicalParent(character);
         var pick:Object = m_picks[player];
         if(pick && canonicalParent(String(pick.character)) != base && int(pick.alt) > 0)
         {
            delete m_picks[player];
            GameLog.write("[alts] reset p=" + player);
         }
         var cos:Object = m_costumes[player];
         if(cos && canonicalParent(String(cos.character)) != base)
         {
            delete m_costumes[player];
         }
         apply();
      }

      /** Called when CSS changes PlayerSetting.costume. */
      public static function onCostumeChange(player:int, character:String, costume:int) : void
      {
         var base:String = canonicalParent(character);
         var pick:Object = m_picks[player];
         var jumpList:Array = null;
         var entry:Object = null;
         m_costumes[player] = {
            "character":base,
            "costume":costume
         };
         GameLog.write("[alts] costume p=" + player + " character=" + base + " costume=" + costume);
         // Costume-tied jump pick only stays while that costume is selected.
         if(pick && canonicalParent(String(pick.character)) == base && int(pick.alt) > 0)
         {
            jumpList = cycleList(base);
            if(int(pick.alt) <= jumpList.length)
            {
               entry = jumpList[int(pick.alt) - 1];
               if(entry && !Boolean(entry.isEcho) && !isAllScope(entry) && int(entry.costume) != costume)
               {
                  delete m_picks[player];
                  GameLog.write("[alts] clear jump pick costume mismatch p=" + player);
               }
            }
         }
         apply();
      }

      private static function costumeMatch(player:int, character:String) : Object
      {
         var cos:Object = m_costumes[player];
         var list:Array = listFor(character);
         var i:int = 0;
         var entry:Object = null;
         var want:int = 0;
         if(!cos || cos.character != character || !list)
         {
            return null;
         }
         want = int(cos.costume);
         for(i = 0; i < list.length; i++)
         {
            entry = list[i];
            if(!entry || isAllScope(entry))
            {
               continue;
            }
            if(int(entry.costume) == want)
            {
               return entry;
            }
         }
         return null;
      }

      /** Active alt entry for a character (costume-tied wins over jump pick), or null for stock. */
      private static function activeEntry(character:String) : Object
      {
         var list:Array = listFor(character);
         var jumpList:Array = null;
         var latest:Object = null;
         var p:String = null;
         var pick:Object = null;
         var cos:Object = null;
         var entry:Object = null;
         var i:int = 0;
         if(!list)
         {
            return null;
         }
         for(p in m_costumes)
         {
            cos = m_costumes[p];
            if(!cos || cos.character != character)
            {
               continue;
            }
            for(i = 0; i < list.length; i++)
            {
               entry = list[i];
               if(!entry || isAllScope(entry))
               {
                  continue;
               }
               if(int(entry.costume) == int(cos.costume))
               {
                  return entry;
               }
            }
         }
         jumpList = cycleList(character);
         for(p in m_picks)
         {
            pick = m_picks[p];
            if(pick && pick.character == character && int(pick.alt) > 0 && (!latest || Number(pick.at) > Number(latest.at)))
            {
               latest = pick;
            }
         }
         if(latest && int(latest.alt) > 0 && int(latest.alt) <= jumpList.length)
         {
            entry = jumpList[int(latest.alt) - 1];
            // Costume-tied jump picks only apply while a player is on that costume.
            if(entry && !isAllScope(entry))
            {
               for(p in m_costumes)
               {
                  cos = m_costumes[p];
                  if(cos && cos.character == character && int(cos.costume) == int(entry.costume))
                  {
                     return entry;
                  }
               }
               return null;
            }
            return entry;
         }
         return null;
      }

      /**
       * Jump / costume pick: SWF alts set UrlOverride; sound-only alts register disk sounds and clear override.
       */
      public static function apply() : void
      {
         var character:String = null;
         var list:Array = null;
         var active:Object = null;
         var rid:String = null;
         var i:int = 0;
         var wantFiles:Object = null;
         if(m_data == null)
         {
            load();
         }
         m_soundFiles = {};
         for(character in m_data)
         {
            list = m_data[character] as Array;
            if(!list)
            {
               continue;
            }
            active = activeEntry(character);
            if(active && isSoundOnly(active))
            {
               registerSoundFolder(active);
               GameLog.write("[alts] apply mode=sounds character=" + character + " folder=" + (active.folder ? active.folder : ""));
               wantFiles = null;
            }
            else if(active && hasFileMap(active))
            {
               wantFiles = active.files;
               if(!isAllScope(active))
               {
                  GameLog.write("[alts] apply costume=" + int(active.costume) + " scope=costume character=" + character);
               }
            }
            else
            {
               wantFiles = null;
            }
            for(i = 0; i < list.length; i++)
            {
               if(!list[i] || !hasFileMap(list[i]))
               {
                  continue;
               }
               for(rid in list[i].files)
               {
                  setOverride(rid,wantFiles && wantFiles[rid] ? String(wantFiles[rid]) : null);
               }
            }
            if(active && isSoundOnly(active))
            {
               setOverride(character,null);
            }
         }
      }

      /** Push the player currently triggering a sound (Character.playSound / StageData.tickObjects). */
      public static function pushSoundContext(player:int, character:String) : void
      {
         m_ctxPlayers.push(player);
         m_ctxChars.push(character);
      }

      public static function popSoundContext() : void
      {
         if(m_ctxPlayers.length > 0)
         {
            m_ctxPlayers.pop();
            m_ctxChars.pop();
         }
      }

      /** Active non-echo alt entry for a specific player (1..4) on a character, or null for stock. */
      private static function activeEntryForPlayer(player:int, character:String) : Object
      {
         var base:String = canonicalParent(character);
         var cm:Object = null;
         var alt:int = 0;
         var list:Array = null;
         var entry:Object = null;
         if(!base || player <= 0)
         {
            return null;
         }
         cm = costumeMatch(player,base);
         if(cm && !Boolean(cm.isEcho))
         {
            return cm;
         }
         alt = picked(player,base);
         if(alt <= 0)
         {
            return null;
         }
         list = cycleList(base);
         if(list && alt <= list.length)
         {
            entry = list[alt - 1];
            if(entry && !Boolean(entry.isEcho))
            {
               if(!isAllScope(entry))
               {
                  var cos:Object = m_costumes[player];
                  if(!cos || cos.character != base || int(cos.costume) != int(entry.costume))
                  {
                     return null;
                  }
               }
               return entry;
            }
         }
         return null;
      }

      /**
       * Called right before match resources load (QUEUE_MATCH_RESOURCES).
       * Detects clone matches where players on the same character picked different alts
       * (e.g. P1 Purin vs P2 Default Jigglypuff). Keeps the shared character SWF on stock
       * and loads each picked SWF alt into an isolated ApplicationDomain for per-player sound routing.
       */
      public static function prepareMatch(playerSettings:*) : void
      {
         var i:int = 0;
         var ps:Object = null;
         var pid:int = 0;
         var base:String = null;
         var playersByChar:Object = {};
         var ch:String = null;
         var arr:Array = null;
         var firstKey:String = null;
         var mixed:Boolean = false;
         var entry:Object = null;
         var eKey:String = null;
         var url:String = null;
         if(m_data == null)
         {
            load();
         }
         m_splitChars = {};
         m_matchCharByPlayer = {};
         m_ctxPlayers = [];
         m_ctxChars = [];
         if(!playerSettings || !playerSettings.length)
         {
            return;
         }
         for(i = 0; i < playerSettings.length; i++)
         {
            ps = playerSettings[i];
            if(!ps || !ps.character || String(ps.character).length == 0)
            {
               continue;
            }
            pid = i + 1;
            base = canonicalParent(String(ps.character));
            m_matchCharByPlayer[pid] = base;
            if(!listFor(base))
            {
               continue;
            }
            if(!(playersByChar[base] is Array))
            {
               playersByChar[base] = [];
            }
            (playersByChar[base] as Array).push(pid);
         }
         for(ch in playersByChar)
         {
            arr = playersByChar[ch] as Array;
            if(!arr || arr.length < 2)
            {
               continue;
            }
            firstKey = null;
            mixed = false;
            for(i = 0; i < arr.length; i++)
            {
               entry = activeEntryForPlayer(int(arr[i]),ch);
               eKey = entry ? String(entry.folder || entry.name || "alt") : "__stock__";
               if(i == 0)
               {
                  firstKey = eKey;
               }
               else if(eKey != firstKey)
               {
                  mixed = true;
                  break;
               }
            }
            if(mixed)
            {
               m_splitChars[ch] = true;
               // Keep shared character SWF on stock so Default players get vanilla voices/art!
               setOverride(ch,null);
               GameLog.write("[alts] split-match character=" + ch + " players=" + arr.length + " -> stock SWF + per-player sound domains");
               for(i = 0; i < arr.length; i++)
               {
                  entry = activeEntryForPlayer(int(arr[i]),ch);
                  if(!entry)
                  {
                     continue;
                  }
                  if(isSoundOnly(entry))
                  {
                     registerSoundFolder(entry);
                  }
                  else if(hasFileMap(entry) && entry.files && entry.files[ch])
                  {
                     url = existingUrl(String(entry.files[ch]));
                     if(url)
                     {
                        ensureAltSwfDomain(url);
                     }
                  }
               }
            }
         }
      }

      public static function clearMatchSplit() : void
      {
         // Do NOT call apply() here: MATCH_END fires before MatchResultsMenu opens,
         // so unloading the character Resource here would blank out Results sprites!
         // Next match's prepareMatch() or CSS cycle()/onCostumeChange() will re-apply safely.
         m_ctxPlayers = [];
         m_ctxChars = [];
      }

      /** Loads an alt .ssf/.swf into an isolated ApplicationDomain so its Sound classes can be played per-player. */
      private static function ensureAltSwfDomain(url:String) : void
      {
         var f:File = null;
         var fs:FileStream = null;
         var raw:ByteArray = null;
         var swfBytes:ByteArray = null;
         var swfLen:int = 0;
         var skipCount:int = 0;
         var k:int = 0;
         var loader:Loader = null;
         var dom:ApplicationDomain = null;
         var ctx:LoaderContext = null;
         if(!url || m_altSwfDomains[url] || m_altSwfLoaders[url])
         {
            return;
         }
         try
         {
            f = File.applicationDirectory.resolvePath(url);
            if(!f || !f.exists)
            {
               GameLog.write("[alts] split swf missing url=" + url);
               return;
            }
            raw = new ByteArray();
            fs = new FileStream();
            fs.open(f,FileMode.READ);
            fs.readBytes(raw);
            fs.close();
            // Unwrap SSF2 zlib+garbage header if present (exact same format as Resource.as)
            swfBytes = new ByteArray();
            try
            {
               raw.position = 0;
               raw.uncompress(CompressionAlgorithm.ZLIB);
               swfLen = raw.readInt();
               skipCount = raw.readInt();
               for(k = 0; k < skipCount; k++)
               {
                  raw.readInt();
               }
               swfBytes.writeBytes(raw,raw.position,swfLen);
            }
            catch(uErr:*)
            {
               raw.position = 0;
               swfBytes.writeBytes(raw);
            }
            dom = new ApplicationDomain(null);
            ctx = new LoaderContext(false,dom);
            ctx.allowCodeImport = true;
            loader = new Loader();
            m_altSwfLoaders[url] = loader;
            loader.contentLoaderInfo.addEventListener(Event.COMPLETE,function(e:Event):void
            {
               m_altSwfDomains[url] = dom;
               GameLog.write("[alts] split swf domain ready url=" + url);
            });
            loader.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR,function(e:IOErrorEvent):void
            {
               delete m_altSwfLoaders[url];
               GameLog.write("[alts] split swf load error url=" + url + " " + e.text);
            });
            loader.loadBytes(swfBytes,ctx);
         }
         catch(err:*)
         {
            delete m_altSwfLoaders[url];
            GameLog.write("[alts] split swf failed url=" + url + " " + err);
         }
      }

      /** Called from ResourceManager.getLibrarySound before stock library lookup. */
      public static function tryGetAltSound(soundName:String) : Sound
      {
         var path:String = null;
         var key:String = null;
         var ctxPlayer:int = 0;
         var ctxChar:String = null;
         var base:String = null;
         var entry:Object = null;
         var folderMap:Object = null;
         var url:String = null;
         var dom:ApplicationDomain = null;
         var cls:Class = null;
         if(!soundName)
         {
            return null;
         }
         if(m_ctxPlayers.length > 0)
         {
            ctxPlayer = int(m_ctxPlayers[m_ctxPlayers.length - 1]);
            ctxChar = m_ctxChars[m_ctxChars.length - 1] as String;
            base = ctxChar ? canonicalParent(ctxChar) : (m_matchCharByPlayer[ctxPlayer] as String);
            if(ctxPlayer > 0 && base && listFor(base))
            {
               entry = activeEntryForPlayer(ctxPlayer,base);
               if(!entry)
               {
                  // This player explicitly chose Default — never bleed another player's alt voice!
                  return null;
               }
               if(isSoundOnly(entry))
               {
                  folderMap = m_soundFilesByFolder[String(entry.folder || "")] as Object;
                  if(folderMap)
                  {
                     path = folderMap[soundName] as String;
                     if(!path)
                     {
                        for(key in folderMap)
                        {
                           if(key && key.toLowerCase() == soundName.toLowerCase())
                           {
                              path = folderMap[key] as String;
                              break;
                           }
                        }
                     }
                     if(path)
                     {
                        return ensureDiskSound(path);
                     }
                  }
                  return null;
               }
               if(hasFileMap(entry) && Boolean(m_splitChars[base]) && entry.files && entry.files[base])
               {
                  url = existingUrl(String(entry.files[base]));
                  dom = url ? (m_altSwfDomains[url] as ApplicationDomain) : null;
                  if(dom && dom.hasDefinition(soundName))
                  {
                     try
                     {
                        cls = dom.getDefinition(soundName) as Class;
                        if(cls)
                        {
                           return new cls() as Sound;
                        }
                     }
                     catch(sErr:*)
                     {
                     }
                  }
                  return null;
               }
               return null;
            }
         }
         if(!m_soundFiles)
         {
            return null;
         }
         path = m_soundFiles[soundName] as String;
         if(!path)
         {
            for(key in m_soundFiles)
            {
               if(key && key.toLowerCase() == soundName.toLowerCase())
               {
                  path = m_soundFiles[key] as String;
                  break;
               }
            }
         }
         if(!path)
         {
            return null;
         }
         return ensureDiskSound(path);
      }

      /**
       * Only register *replaced* clips (replacements.json). Unreplaced voices stay in the stock SWF
       * so we do not preload dozens of disk Sounds (lag / missing SFX).
       */
      private static function registerSoundFolder(entry:Object) : void
      {
         var folderRel:String = null;
         var soundsDir:File = null;
         var mapFile:File = null;
         var replFile:File = null;
         var stream:FileStream = null;
         var linkages:Object = null;
         var replaced:Object = null;
         var linkage:String = null;
         var fileName:String = null;
         var stem:String = null;
         var n:int = 0;
         var k:String = null;
         if(!entry || !entry.folder)
         {
            return;
         }
         folderRel = String(entry.folder).replace(/\\/g,"/");
         soundsDir = File.applicationDirectory.resolvePath(folderRel.indexOf("alts/") == 0 ? "expansions/" + folderRel + "/sounds" : folderRel + "/sounds");
         if(!soundsDir.exists)
         {
            soundsDir = File.applicationDirectory.resolvePath("expansions/" + folderRel + "/sounds");
         }
         if(!soundsDir.exists)
         {
            GameLog.write("[alts] sounds missing folder=" + soundsDir.nativePath);
            return;
         }
         replFile = soundsDir.resolvePath("replacements.json");
         if(!replFile.exists)
         {
            GameLog.write("[alts] sounds none-replaced character folder=" + folderRel);
            return;
         }
         try
         {
            stream = new FileStream();
            stream.open(replFile,FileMode.READ);
            replaced = JSON.parse(stream.readUTFBytes(stream.bytesAvailable));
            stream.close();
         }
         catch(err:*)
         {
            GameLog.write("[alts] replacements read failed " + err);
            return;
         }
         if(!replaced)
         {
            return;
         }
         mapFile = soundsDir.resolvePath("linkages.json");
         if(mapFile.exists)
         {
            try
            {
               stream = new FileStream();
               stream.open(mapFile,FileMode.READ);
               linkages = JSON.parse(stream.readUTFBytes(stream.bytesAvailable));
               stream.close();
            }
            catch(err2:*)
            {
               linkages = {};
            }
         }
         else
         {
            linkages = {};
         }
         for(linkage in linkages)
         {
            fileName = String(linkages[linkage]);
            if(!fileName || !isReplacedName(replaced,fileName))
            {
               continue;
            }
            if(!soundsDir.resolvePath(fileName).exists)
            {
               continue;
            }
            m_soundFiles[linkage] = relPath(soundsDir,fileName);
            n++;
         }
         // Fallback: replaced filenames whose stem matches a linkage string.
         for(k in replaced)
         {
            fileName = String(k);
            if(!fileName || !/\.(wav|mp3)$/i.test(fileName))
            {
               continue;
            }
            if(!soundsDir.resolvePath(fileName).exists)
            {
               continue;
            }
            stem = fileName.replace(/\.(wav|mp3)$/i,"");
            stem = stem.replace(/^-?\d+_/,"");
            if(stem.length > 0 && !m_soundFiles[stem])
            {
               m_soundFiles[stem] = relPath(soundsDir,fileName);
               n++;
            }
         }
         var fMap:Object = {};
         for(k in m_soundFiles)
         {
            fMap[k] = m_soundFiles[k];
         }
         m_soundFilesByFolder[folderRel] = fMap;
         GameLog.write("[alts] sounds replaced=" + n + " folder=" + folderRel);
         // Start loads now so CSS / first attack do not wait on the first getLibrarySound.
         n = 0;
         for(k in m_soundFiles)
         {
            if(n >= MAX_SOUND_PRELOAD)
            {
               GameLog.write("[alts] sounds preload cap=" + MAX_SOUND_PRELOAD + " folder=" + folderRel);
               break;
            }
            ensureDiskSound(String(m_soundFiles[k]));
            n++;
         }
      }

      private static function isReplacedName(replaced:Object, fileName:String) : Boolean
      {
         var k:String = null;
         var stem:String = null;
         var other:String = null;
         if(!replaced || !fileName)
         {
            return false;
         }
         if(replaced[fileName] != null)
         {
            return true;
         }
         stem = fileName.replace(/\.(wav|mp3|flv|ogg)$/i,"");
         for(k in replaced)
         {
            other = String(k).replace(/\.(wav|mp3|flv|ogg)$/i,"");
            if(other.toLowerCase() == stem.toLowerCase())
            {
               return true;
            }
         }
         return false;
      }

      private static function relPath(soundsDir:File, fileName:String) : String
      {
         var full:File = soundsDir.resolvePath(fileName);
         var app:String = File.applicationDirectory.nativePath.replace(/\\/g,"/").toLowerCase();
         var path:String = full.nativePath.replace(/\\/g,"/");
         if(path.toLowerCase().indexOf(app) == 0)
         {
            path = path.substring(File.applicationDirectory.nativePath.length);
            while(path.charAt(0) == "/" || path.charAt(0) == "\\")
            {
               path = path.substring(1);
            }
         }
         return path.replace(/\\/g,"/");
      }

      /** Lazy-load one disk Sound. Return it even while buffering so stock is not used for the first play. */
      private static function ensureDiskSound(rel:String) : Sound
      {
         var s:Sound = null;
         var f:File = null;
         if(!rel)
         {
            return null;
         }
         s = m_soundCache[rel] as Sound;
         if(s)
         {
            return s;
         }
         try
         {
            f = File.applicationDirectory.resolvePath(rel);
            if(!f.exists)
            {
               GameLog.write("[alts] sound missing path=" + rel);
               return null;
            }
            s = new Sound();
            s.load(new URLRequest(f.url));
            m_soundCache[rel] = s;
            GameLog.write("[alts] sound load path=" + rel);
            return s;
         }
         catch(err:*)
         {
            GameLog.write("[alts] sound load failed " + rel + " " + err);
            return null;
         }
      }

      private static var s_loggedSkips:Object = {};

      private static function setOverride(resourceId:String, url:String) : void
      {
         var res:Resource = ResourceManager.getResourceByID(resourceId,false);
         var unloaded:int = 0;
         if(!res)
         {
            return;
         }
         if(res.Type != Resource.CHARACTER)
         {
            if(!s_loggedSkips[resourceId])
            {
               s_loggedSkips[resourceId] = true;
               GameLog.write("[alts] skip resource=" + resourceId + " type=" + res.Type);
            }
            return;
         }
         url = existingUrl(url);
         if(res.UrlOverride == url)
         {
            return;
         }
         if(res.Loaded)
         {
            ResourceManager.unloadResource(res);
            unloaded = 1;
         }
         res.UrlOverride = url;
         GameLog.write("[alts] apply resource=" + resourceId + " url=" + (url ? url : "stock") + " unloaded=" + unloaded);
      }

      private static function existingUrl(url:String) : String
      {
         var other:String = null;
         if(!url)
         {
            return null;
         }
         try
         {
            if(File.applicationDirectory.resolvePath(url).exists)
            {
               return url;
            }
            other = /\.ssf$/i.test(url) ? url.replace(/\.ssf$/i,".swf") : url.replace(/\.swf$/i,".ssf");
            if(other != url && File.applicationDirectory.resolvePath(other).exists)
            {
               return other;
            }
         }
         catch(err:*)
         {
         }
         GameLog.write("[alts] missing url=" + url);
         return url;
      }
   }
}
