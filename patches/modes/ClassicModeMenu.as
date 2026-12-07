package
{
   import flash.display.MovieClip;
   import flash.filesystem.File;
   import flash.filesystem.FileMode;
   import flash.filesystem.FileStream;
   import flash.text.TextField;
   import flash.utils.*;
   
   public class ClassicModeMenu extends SSF2CustomMenu
   {
      
      private static var PAErrorHandling:Boolean = false;
      
      private static var tagErrorHandling:Boolean = false;
      
      private static var seriesIconErrorHandling:Boolean = false;
      
      private static var mapErrorHandling:Boolean = false;
      
      private static var forceEnableDebugText:Boolean = false;
      
      private static const EMPTY_PALETTE_SWAP:Object = {
         "colors":[],
         "replacements":[]
      };
      
      private static var s_packSeries:Object = null;
      
      private static var s_packName:Object = null;
      
      private var menu_mc:MovieClip;
      
      private var player_mc:MovieClip;
      
      private var foe_mc:MovieClip;
      
      private var match_mc:TextField;
      
      private var seriesIcon_mc:MovieClip;
      
      private var map_mc:MovieClip;
      
      private var gameSettings:Object;
      
      private var matchNum:int;
      
      private var maxMatches:int;
      
      private var friendArray:Array = [];
      
      private var foeArray:Array = [];
      
      private var foeCount:int = 0;
      
      private var friendCount:int = 0;
      
      private var curPlayer:Object;
      
      private var matchListData:Vector.<Object>;
      
      private var fakeButton:MovieClip;
      
      private var totalTime:int;
      
      private var targetTime:int;
      
      private var sfxList:Array;
      
      private var sfxIndex:int;
      
      private var lineID:int;
      
      private var characterVoices:Array = [{
         "sound":"bandanadee",
         "start":0,
         "end":41
      },{
         "sound":"blackmage",
         "start":-1,
         "end":41
      },{
         "sound":"bomberman",
         "start":2,
         "end":39
      },{
         "sound":"bowser",
         "start":1,
         "end":36
      },{
         "sound":"captainfalcon",
         "start":1,
         "end":41
      },{
         "sound":"chibirobo",
         "start":0,
         "end":41
      },{
         "sound":"dedede",
         "start":1,
         "end":41
      },{
         "sound":"donkeykong",
         "start":2,
         "end":41
      },{
         "sound":"falco",
         "start":0,
         "end":31
      },{
         "sound":"fox",
         "start":2,
         "end":24
      },{
         "sound":"gameandwatch",
         "start":-2,
         "end":53
      },{
         "sound":"ganondorf",
         "start":1,
         "end":38
      },{
         "sound":"goku",
         "start":0,
         "end":29
      },{
         "sound":"ichigo",
         "start":0,
         "end":37
      },{
         "sound":"isaac",
         "start":0,
         "end":31
      },{
         "sound":"jigglypuff",
         "start":1,
         "end":33
      },{
         "sound":"kirby",
         "start":0,
         "end":31
      },{
         "sound":"krystal",
         "start":1,
         "end":31
      },{
         "sound":"link",
         "start":0,
         "end":26
      },{
         "sound":"lloyd",
         "start":-1,
         "end":35
      },{
         "sound":"lucario",
         "start":0,
         "end":39
      },{
         "sound":"luffy",
         "start":0,
         "end":31
      },{
         "sound":"luigi",
         "start":-1,
         "end":41
      },{
         "sound":"mario",
         "start":0,
         "end":39
      },{
         "sound":"marth",
         "start":-1,
         "end":29
      },{
         "sound":"megaman",
         "start":-1,
         "end":42
      },{
         "sound":"metaknight",
         "start":0,
         "end":35
      },{
         "sound":"naruto",
         "start":-1,
         "end":42
      },{
         "sound":"ness",
         "start":0,
         "end":31
      },{
         "sound":"pacman",
         "start":0,
         "end":35
      },{
         "sound":"peach",
         "start":1,
         "end":31
      },{
         "sound":"pichu",
         "start":1,
         "end":35
      },{
         "sound":"pikachu",
         "start":-1,
         "end":41
      },{
         "sound":"pit",
         "start":2,
         "end":22
      },{
         "sound":"rayman",
         "start":0,
         "end":36
      },{
         "sound":"ryu",
         "start":1,
         "end":29
      },{
         "sound":"samus",
         "start":-1,
         "end":32
      },{
         "sound":"sandbag",
         "start":-1,
         "end":42
      },{
         "sound":"sheik",
         "start":0,
         "end":25
      },{
         "sound":"simon",
         "start":-1,
         "end":35
      },{
         "sound":"sonic",
         "start":0,
         "end":32
      },{
         "sound":"sora",
         "start":-1,
         "end":35
      },{
         "sound":"tails",
         "start":-1,
         "end":38
      },{
         "sound":"waluigi",
         "start":0,
         "end":43
      },{
         "sound":"wario",
         "start":0,
         "end":37
      },{
         "sound":"yoshi",
         "start":-2,
         "end":32
      },{
         "sound":"zamus",
         "start":-1,
         "end":55
      },{
         "sound":"zelda",
         "start":0,
         "end":35
      },{
         "sound":"masterhand",
         "start":0,
         "end":54
      }];
      
      private var m_menu:menu_classic_mode;
      
      public function ClassicModeMenu(param1:*)
      {
         super(param1);
      }
      
      public static function vertAlign(param1:TextField) : void
      {
         if(param1.numLines <= 1)
         {
            param1.text = "\n" + param1.text;
         }
      }
      
      public function setMatchListData(param1:Vector.<Object>) : *
      {
         this.matchListData = param1;
      }
      
      override public function initialize() : void
      {
         this.m_menu = new menu_classic_mode();
         this.m_menu.x = 320;
         this.m_menu.y = 180;
         getMC().addChild(this.m_menu);
         this.fakeButton = new MovieClip();
         setCustomInputMapping({"skip":{
            "button":this.fakeButton,
            "selected":true,
            "onPress":this.onSkipped,
            "onBack":this.onSkipped
         }});
      }
      
      public function setModeInstance(param1:ClassicMode) : void
      {
         this.m_menu.modeInstance = param1;
      }
      
      public function showCountDown(param1:Object) : void
      {
         var _loc2_:* = ClassicMode.getMatchData();
         this.gameSettings = param1.gameSettings;
         this.matchNum = param1.matchNum + 1;
         this.maxMatches = param1.maxMatches + 1;
         this.menu_mc = this.m_menu.menu;
         this.menu_mc.self = this;
         this.totalTime = 0;
         this.targetTime = 55;
         this.sfxList = new Array();
         this.sfxIndex = 0;
         if(_loc2_.type == "multi")
         {
            this.updateMultiman();
         }
         else if(_loc2_.type == "team")
         {
            this.updateCharacterTeam(_loc2_.opponents[0]);
         }
         else if(_loc2_.type == "crystal")
         {
            this.updateCrystalSmash();
         }
         else if(_loc2_.type == "btt")
         {
            this.updateBreakTheTargets();
         }
         else if(_loc2_.type == "race")
         {
            this.updateRaceToTheFinish();
         }
         else if(_loc2_.type == "boss")
         {
            this.updateMasterHand();
         }
         else if(_loc2_.type == "ffa")
         {
            this.updateCharactersFFA();
         }
         else
         {
            this.updateCharactersOther();
         }
      }
      
      internal function onSkipped(param1:* = null) : void
      {
         SSF2API.stopSound(this.lineID);
         SSF2API.playSound("menu_select");
         this.targetTime = -2;
         this.menu_mc.gotoAndPlay(150);
      }
      
      public function updateCharactersFFA() : void
      {
         this.m_menu.gotoAndPlay("ffa");
         this.menu_mc = this.m_menu.menu;
         this.menu_mc.self = this;
         this.menu_mc.gotoAndPlay("countdown");
         this.player_mc = this.menu_mc.renderMovement.playerContainer0;
         var _loc1_:* = this.menu_mc.renderMovement.playerContainer1;
         var _loc2_:* = this.menu_mc.renderMovement.playerContainer2;
         var _loc3_:* = this.menu_mc.renderMovement.playerContainer3;
         this.match_mc = this.menu_mc.match_mc.match;
         this.seriesIcon_mc = this.menu_mc.renderMovement.seriesIcon.icon;
         this.map_mc = this.menu_mc.sidebar.map;
         this.checkRoulette();
         this.updateCharPA(this.gameSettings.playerSettings[0],this.player_mc.pixelArt0);
         this.updateCharTag(new Array(this.gameSettings.playerSettings[0]),this.player_mc.tag);
         this.updateCharPA(this.gameSettings.playerSettings[1],_loc1_.pixelArt0);
         this.updateCharTag(new Array(this.gameSettings.playerSettings[1]),_loc1_.tag);
         this.updateCharPA(this.gameSettings.playerSettings[2],_loc2_.pixelArt0);
         this.updateCharTag(new Array(this.gameSettings.playerSettings[2]),_loc2_.tag);
         this.updateCharPA(this.gameSettings.playerSettings[3],_loc3_.pixelArt0);
         this.updateCharTag(new Array(this.gameSettings.playerSettings[3]),_loc3_.tag);
         this.updateSidebar(this.gameSettings.playerSettings[0]);
         this.updateSeriesIcon(null,this.seriesIcon_mc);
         this.updateDebugText(this.menu_mc.testText);
         this.sfxList.push({
            "sound":"versus",
            "start":0,
            "end":30
         });
         this.pushCharacterName(this.gameSettings.playerSettings[1].character);
         this.pushCharacterName(this.gameSettings.playerSettings[2].character);
         this.sfxList.push({
            "sound":"and",
            "start":0,
            "end":20
         });
         this.pushCharacterName(this.gameSettings.playerSettings[3].character);
      }
      
      public function updateCharacterTeam(param1:Object) : void
      {
         this.m_menu.gotoAndPlay("team");
         this.menu_mc = this.m_menu.menu;
         this.menu_mc.self = this;
         this.menu_mc.gotoAndPlay("countdown");
         this.player_mc = this.menu_mc.renderMovement.playerContainer;
         var _loc2_:* = this.menu_mc.renderMovement.foeContainer;
         this.match_mc = this.menu_mc.match_mc.match;
         this.seriesIcon_mc = this.menu_mc.renderMovement.seriesIcon.icon;
         this.map_mc = this.menu_mc.sidebar.map;
         this.checkRoulette();
         this.updateCharPA(this.gameSettings.playerSettings[0],this.player_mc.pixelArt0);
         this.updateCharTag(new Array(this.gameSettings.playerSettings[0]),this.player_mc.tag);
         this.updateCharPA({
            "character":param1,
            "costume":-1
         },_loc2_.pixelArt0);
         this.updateCharPA({
            "character":param1,
            "costume":-1
         },_loc2_.pixelArt1);
         this.updateCharPA({
            "character":param1,
            "costume":-1
         },_loc2_.pixelArt2);
         this.updateCharPA({
            "character":param1,
            "costume":-1
         },_loc2_.pixelArt3);
         this.updateCharPA({
            "character":param1,
            "costume":-1
         },_loc2_.pixelArt4);
         this.updateCharPA({
            "character":param1,
            "costume":-1
         },_loc2_.pixelArt5);
         this.updateCharPA({
            "character":param1,
            "costume":-1
         },_loc2_.pixelArt6);
         this.updateCharPA({
            "character":param1,
            "costume":-1
         },_loc2_.pixelArt7);
         this.updateCharPA({
            "character":param1,
            "costume":-1
         },_loc2_.pixelArt8);
         this.updateCharPA({
            "character":param1,
            "costume":-1
         },_loc2_.pixelArt9);
         this.updateCharTag(new Array({"character":param1}),_loc2_.tag);
         this.updateSidebar(this.gameSettings.playerSettings[0]);
         this.updateSeriesIcon(param1,this.seriesIcon_mc);
         this.updateDebugText(this.menu_mc.testText);
         this.sfxList.push({
            "sound":"versus",
            "start":0,
            "end":30
         });
         this.sfxList.push({
            "sound":"team",
            "start":0,
            "end":24
         });
         SSF2API.print(param1.toString());
         this.pushCharacterName(param1.toString());
      }
      
      public function updateMultiman() : void
      {
         this.m_menu.gotoAndPlay("multiman");
         this.menu_mc = this.m_menu.menu;
         this.menu_mc.self = this;
         this.menu_mc.gotoAndPlay("countdown");
         this.player_mc = this.menu_mc.renderMovement.playerContainer;
         this.match_mc = this.menu_mc.match_mc.match;
         this.map_mc = this.menu_mc.sidebar.map;
         this.updateSidebar(this.gameSettings.playerSettings[0]);
         this.updateCharPA(this.gameSettings.playerSettings[0],this.player_mc.pixelArt0);
         this.updateCharTag(new Array(this.gameSettings.playerSettings[0]),this.player_mc.tag);
         this.updateDebugText(this.menu_mc.testText);
         this.sfxList.push({
            "sound":"versus",
            "start":0,
            "end":30
         });
         this.sfxList.push({
            "sound":"fightingsilhouetteteam",
            "start":0,
            "end":60
         });
      }
      
      public function updateCrystalSmash() : void
      {
         this.m_menu.gotoAndPlay("crystalsmash");
         this.menu_mc = this.m_menu.menu;
         this.menu_mc.self = this;
         this.menu_mc.gotoAndPlay("countdown");
         this.player_mc = this.menu_mc.renderMovement.playerContainer;
         this.match_mc = this.menu_mc.match_mc.match;
         this.map_mc = this.menu_mc.sidebar.map;
         this.updateSidebar(this.gameSettings.playerSettings[0]);
         this.updateCharPA(this.gameSettings.playerSettings[0],this.player_mc.pixelArt0);
         this.updateCharTag(new Array(this.gameSettings.playerSettings[0]),this.player_mc.tag);
         this.updateDebugText(this.menu_mc.testText);
         this.sfxList.push({
            "sound":"crystalsmash",
            "start":0,
            "end":60
         });
      }
      
      public function updateBreakTheTargets() : void
      {
         this.m_menu.gotoAndPlay("breakthetargets");
         this.menu_mc = this.m_menu.menu;
         this.menu_mc.self = this;
         this.menu_mc.gotoAndPlay("countdown");
         this.player_mc = this.menu_mc.renderMovement.playerContainer;
         this.match_mc = this.menu_mc.match_mc.match;
         this.map_mc = this.menu_mc.sidebar.map;
         this.updateSidebar(this.gameSettings.playerSettings[0]);
         this.updateCharPA(this.gameSettings.playerSettings[0],this.player_mc.pixelArt0);
         this.updateCharTag(new Array(this.gameSettings.playerSettings[0]),this.player_mc.tag);
         this.updateDebugText(this.menu_mc.testText);
         this.sfxList.push({
            "sound":"targets",
            "start":0,
            "end":50
         });
      }
      
      public function updateRaceToTheFinish() : void
      {
         this.m_menu.gotoAndPlay("racetothefinish");
         this.menu_mc = this.m_menu.menu;
         this.menu_mc.self = this;
         this.menu_mc.gotoAndPlay("countdown");
         this.player_mc = this.menu_mc.renderMovement.playerContainer;
         this.match_mc = this.menu_mc.match_mc.match;
         this.map_mc = this.menu_mc.sidebar.map;
         this.updateSidebar(this.gameSettings.playerSettings[0]);
         this.updateCharPA(this.gameSettings.playerSettings[0],this.player_mc.pixelArt0);
         this.updateCharTag(new Array(this.gameSettings.playerSettings[0]),this.player_mc.tag);
         this.updateDebugText(this.menu_mc.testText);
         this.sfxList.push({
            "sound":"racetothefinish",
            "start":0,
            "end":55
         });
      }
      
      public function updateMasterHand() : void
      {
         this.m_menu.gotoAndPlay("masterhand");
         this.menu_mc = this.m_menu.menu;
         this.menu_mc.self = this;
         this.menu_mc.gotoAndPlay("countdown");
         this.player_mc = this.menu_mc.renderMovement.playerContainer;
         this.foe_mc = this.menu_mc.renderMovement.foeContainer;
         this.match_mc = this.menu_mc.match_mc.match;
         this.map_mc = this.menu_mc.sidebar.map;
         this.updateSidebar(this.gameSettings.playerSettings[0]);
         this.updateCharPA(this.gameSettings.playerSettings[0],this.player_mc.pixelArt0);
         this.updateCharTag(new Array(this.gameSettings.playerSettings[0]),this.player_mc.tag);
         this.updateDebugText(this.menu_mc.testText);
         this.sfxList.push({
            "sound":"versus",
            "start":0,
            "end":30
         });
         this.pushCharacterName("masterhand");
      }
      
      public function updateCharactersOther() : void
      {
         var _loc1_:* = undefined;
         var _loc2_:* = undefined;
         var _loc3_:int = 0;
         this.friendArray = [];
         this.foeArray = [];
         this.friendCount = 0;
         this.foeCount = 0;
         this.m_menu.gotoAndPlay("normal");
         this.menu_mc = this.m_menu.menu;
         this.menu_mc.self = this;
         this.menu_mc.gotoAndPlay("countdown");
         this.player_mc = this.menu_mc.renderMovement.playerContainer;
         this.foe_mc = this.menu_mc.renderMovement.foeContainer;
         this.match_mc = this.menu_mc.match_mc.match;
         this.seriesIcon_mc = this.menu_mc.renderMovement.seriesIcon.icon;
         this.map_mc = this.menu_mc.sidebar.map;
         this.checkRoulette();
         this.resetPlayers();
         this.updateSidebar(this.gameSettings.playerSettings[0]);
         this.sfxList.push({
            "sound":"versus",
            "start":0,
            "end":30
         });
         if(this.gameSettings.playerSettings.length == 2)
         {
            this.curPlayer = this.gameSettings.playerSettings[0];
            this.friendArray.push(this.curPlayer);
            this.updateCharPA(this.curPlayer,this.player_mc.pixelArt0);
            this.updateCharTag(this.friendArray,this.player_mc.tag);
            this.foeArray.push(this.gameSettings.playerSettings[1]);
            this.updateCharPA(this.foeArray[0],this.foe_mc.pixelArt0);
            this.updateCharTag(this.foeArray,this.foe_mc.tag,ClassicMode.getCurrentMatchNumber() == 6);
            this.updateSeriesIcon(this.foeArray[0],this.seriesIcon_mc);
            this.updateDebugText(this.menu_mc.testText,"1v1");
            this.pushCharacterName(this.gameSettings.playerSettings[1].character);
         }
         else if(this.gameSettings.playerSettings.length >= 3)
         {
            _loc1_ = this.player_mc.pixelArt0;
            _loc2_ = this.player_mc.tag;
            _loc3_ = 0;
            _loc3_ = 0;
            while(_loc3_ < this.gameSettings.playerSettings.length)
            {
               this.curPlayer = this.gameSettings.playerSettings[_loc3_];
               if(this.curPlayer.team != -1 && this.curPlayer.team === this.gameSettings.playerSettings[0].team)
               {
                  this.friendArray.push(this.curPlayer);
               }
               else if(this.curPlayer.team != -1)
               {
                  this.foeArray.push(this.curPlayer);
               }
               else
               {
                  if(!(_loc3_ === 0 && this.gameSettings.playerSettings[0].team === -1 && this.gameSettings.playerSettings[1].team !== -1))
                  {
                     break;
                  }
                  this.friendArray.push(this.gameSettings.playerSettings[0]);
               }
               _loc3_++;
            }
            this.friendCount = this.friendArray.length;
            this.foeCount = this.foeArray.length;
            if(this.friendCount <= 0 || this.foeCount <= 0)
            {
               if(this.gameSettings.playerSettings[0])
               {
                  this.updateCharPA(this.gameSettings.playerSettings[0],this.player_mc.pixelArt0);
               }
               if(this.gameSettings.playerSettings[1])
               {
                  this.updateCharPA(this.gameSettings.playerSettings[1],this.foe_mc.pixelArt1);
               }
               if(this.gameSettings.playerSettings[2])
               {
                  this.updateCharPA(this.gameSettings.playerSettings[2],this.foe_mc.pixelArt0);
               }
               if(this.gameSettings.playerSettings[3])
               {
                  this.updateCharPA(this.gameSettings.playerSettings[3],this.foe_mc.pixelArt2);
               }
               this.updateCharTag(this.friendArray,this.player_mc.tag);
               this.updateCharTag(this.foeArray,this.foe_mc.tag);
               this.updateDebugText(this.menu_mc.testText);
            }
            else
            {
               SSF2API.print("friend count is " + this.friendCount);
               SSF2API.print("foe count is " + this.foeCount);
               this.player_mc.gotoAndStop(this.friendCount.toString());
               this.foe_mc.gotoAndStop(this.foeCount.toString());
               _loc3_ = 0;
               while(_loc3_ < this.foeCount)
               {
                  _loc1_ = this.foe_mc["pixelArt" + _loc3_.toString()];
                  this.updateCharPA(this.foeArray[_loc3_],_loc1_);
                  this.pushCharacterName(this.foeArray[_loc3_].character);
                  _loc3_++;
               }
               _loc3_ = 0;
               while(_loc3_ < this.friendCount)
               {
                  _loc1_ = this.player_mc["pixelArt" + _loc3_];
                  this.updateCharPA(this.friendArray[_loc3_],_loc1_);
                  _loc3_++;
               }
               this.updateDebugText(this.menu_mc.testText,"" + this.friendCount + "v" + this.foeCount);
               this.updateCharTag(this.friendArray,this.player_mc.tag);
               this.updateCharTag(this.foeArray,this.foe_mc.tag);
               if(this.foeArray.length == 1 && this.friendArray.length == 3)
               {
                  this.updateCharTag(this.foeArray,this.foe_mc.tag,true);
                  this.sfxList.insertAt(1,{
                     "sound":"giant",
                     "start":-3,
                     "end":24
                  });
               }
               if(this.foeArray.length > 1)
               {
                  this.sfxList.insertAt(-1,{
                     "sound":"and",
                     "start":0,
                     "end":20
                  });
               }
            }
            this.updateSeriesIcon(this.foeArray[0],this.seriesIcon_mc);
         }
         if(ClassicMode.getCurrentMatchNumber() == 13)
         {
            this.updateCharPA(this.foeArray[0],this.foe_mc.pixelArt0,true);
            if(this.foeArray[1])
            {
               this.updateCharPA(this.foeArray[1],this.foe_mc.pixelArt1,true);
            }
            this.updateCharTag(this.foeArray,this.foe_mc.tag,true);
            this.sfxList.insertAt(1,{
               "sound":"metal",
               "start":0,
               "end":22
            });
         }
      }
      
      public function updateDebugText(param1:TextField, param2:String = null) : void
      {
         if(!param2)
         {
            param2 = ClassicMode.getMatchData().type;
         }
         param1.text = "";
      }
      
      public function updateCharPA(param1:*, param2:*, param3:* = false) : void
      {
         var PA:* = undefined;
         var costumeData:Object = null;
         var playerSettings:* = param1;
         var charMovieClip:* = param2;
         var metal:* = param3;
         costumeData = null;
         try
         {
            PA = charMovieClip.addChild(SSF2API.getMCByLinkageName(playerSettings.character + "_classic"));
            SSF2API.print(playerSettings.character + "_classic");
            PA.x = charMovieClip.placeholder.x;
            PA.y = charMovieClip.placeholder.y;
            PA.depth = charMovieClip.placeholder.depth;
            if(metal)
            {
               costumeData = SSF2API.getMetalCostume(playerSettings.character);
               SSF2Utils.setColorFilters(PA,costumeData);
               if(costumeData)
               {
                  SSF2Utils.replacePalette(PA,costumeData.paletteSwapPA);
               }
            }
            else
            {
               costumeData = SSF2API.getCostumeData(playerSettings.character,-1,playerSettings.costume);
               SSF2Utils.setColorFilters(PA,costumeData);
               if(costumeData)
               {
                  SSF2Utils.replacePalette(PA,costumeData.paletteSwapPA);
               }
            }
            if(charMovieClip.placeholder.parent)
            {
               charMovieClip.removeChild(charMovieClip.placeholder);
            }
         }
         catch(e:*)
         {
            if(PAErrorHandling)
            {
               SSF2API.print("PA load failed.");
               if(!playerSettings)
               {
                  throw new Error("Couldn\'t load the PA for a character. \n playerSettings returned null.");
               }
               if(!SSF2API.getMCByLinkageName(playerSettings.character + "_classic"))
               {
                  throw new Error("Couldn\'t load the PA for a character. \n They have no pixel art.");
               }
               if(!charMovieClip)
               {
                  throw new Error("Couldn\'t load the PA for a character. \n charMovieClip returned null.");
               }
               throw new Error("Miscellaneous error loading the PA for a character.");
            }
            PA = charMovieClip.addChild(SSF2API.getMCByLinkageName("placeholder_classic"));
            costumeData = SSF2API.getCostumeData(playerSettings.character,playerSettings.team,playerSettings.costume);
            SSF2Utils.setColorFilters(PA,costumeData);
            SSF2Utils.replacePalette(PA,costumeData.paletteSwapPA);
            PA.x = charMovieClip.placeholder.x;
            PA.y = charMovieClip.placeholder.y;
            PA.depth = charMovieClip.placeholder.depth;
            if(charMovieClip.placeholder.parent)
            {
               charMovieClip.removeChild(charMovieClip.placeholder);
            }
         }
      }
      
      public function updateCharTag(param1:Array, param2:*, param3:Boolean = false) : void
      {
         var text:* = undefined;
         var teamArray:Array = param1;
         var textBox:* = param2;
         var giant:Boolean = param3;
         var displayName:* = "RANDOM";
         if(teamArray.length)
         {
            displayName = tagName(teamArray[0]);
         }
         else
         {
            SSF2API.print("Warning!!! Empty teamArray was supplied to updateCharTag. Cannot retrieve displayName");
         }
         try
         {
            if(teamArray.length >= 2)
            {
               text = "TEAM " + displayName;
               if(ClassicMode.getCurrentMatchNumber() == 13)
               {
                  text = "METAL BROS.";
               }
            }
            else if(giant)
            {
               if(ClassicMode.getCurrentMatchNumber() == 13)
               {
                  text = "METAL " + displayName;
               }
               else
               {
                  text = "GIANT " + displayName;
               }
            }
            else if(ClassicMode.getCurrentMatchNumber() == 2)
            {
               text = "TEAM " + displayName;
            }
            else
            {
               text = displayName;
            }
            text = text.replace(new RegExp(/%20/g)," ");
            textBox.text = text;
            vertAlign(textBox);
         }
         catch(e:*)
         {
            if(tagErrorHandling && SSF2API.isDebug())
            {
               SSF2API.print("Character tag load failed.");
               if(!teamArray)
               {
                  throw new Error("Couldn\'t load the tag for a character. \n teamArray returned null.");
               }
               if(!teamArray[0])
               {
                  throw new Error("Couldn\'t load the tag for a character. \n teamArray[0] returned null.");
               }
               if(!SSF2API.getCharacterStats(teamArray[0]).displayName)
               {
                  throw new Error("Couldn\'t load the tag for a character. \n They have no displayName.");
               }
               if(!textBox)
               {
                  throw new Error("Couldn\'t load the tag for a character. \n textBox returned null.");
               }
               throw new Error("Miscellaneous failure when trying to update tag.");
            }
            if(teamArray.length >= 2)
            {
               text = "TEAM OF NAMELESS CHARACTERS";
            }
            else
            {
               text = "NAMELESS CHARACTER";
            }
            textBox.text = text;
            vertAlign(textBox);
         }
      }
      
      public function updateSeriesIcon(param1:*, param2:*) : void
      {
         var icon_mc:* = undefined;
         var playerSettings:* = param1;
         var iconMovieClip:* = param2;
         if(playerSettings != null)
         {
            try
            {
               SSF2API.print(playerSettings.character);
               SSF2API.print(SSF2API.getCharacterStats(playerSettings.character).toString());
               SSF2API.print(SSF2API.getCharacterStats(playerSettings.character).seriesIcon);
               icon_mc = iconMovieClip.addChild(SSF2API.getMCByLinkageName(SSF2API.getCharacterStats(playerSettings.character).seriesIcon));
               icon_mc.x = iconMovieClip.placeholder.x;
               icon_mc.y = iconMovieClip.placeholder.y;
               icon_mc.depth = iconMovieClip.placeholder.depth;
               iconMovieClip.removeChild(iconMovieClip.placeholder);
            }
            catch(e:*)
            {
               if(SSF2API.isDebug() && seriesIconErrorHandling)
               {
                  throw new Error("Series icon load failed - " + SSF2API.getCharacterStats(playerSettings.character).seriesIcon + " is not a valid MC.");
               }
               icon_mc = iconMovieClip.addChild(SSF2API.getMCByLinkageName("smash_symbol"));
               icon_mc.x = iconMovieClip.placeholder.x;
               icon_mc.y = iconMovieClip.placeholder.y;
               icon_mc.depth = iconMovieClip.placeholder.depth;
               iconMovieClip.removeChild(iconMovieClip.placeholder);
            }
         }
         else
         {
            icon_mc = iconMovieClip.addChild(SSF2API.getMCByLinkageName("smash_symbol"));
            icon_mc.x = iconMovieClip.placeholder.x;
            icon_mc.y = iconMovieClip.placeholder.y;
            icon_mc.depth = iconMovieClip.placeholder.depth;
            iconMovieClip.removeChild(iconMovieClip.placeholder);
         }
      }
      
      public function updateSidebar(param1:*) : void
      {
         var _loc3_:* = undefined;
         var _loc4_:Vector.<Object> = null;
         this.match_mc.text = "STAGE " + this.matchNum;
         var _loc2_:* = 1;
         while(this.map_mc["p1_match" + _loc2_])
         {
            _loc3_ = this.map_mc["p1_match" + _loc2_];
            if(_loc2_ != this.matchNum && Boolean(_loc3_.parent))
            {
               _loc3_.parent.removeChild(_loc3_);
            }
            else
            {
               _loc3_.visible = true;
               this.updateSidebarPlayer(param1,_loc3_);
            }
            _loc2_++;
         }
         if(_loc2_ < this.maxMatches + 1 && mapErrorHandling && SSF2API.isDebug())
         {
            throw new Error("WARNING: Number of icons in the sidebar does not match the number of matches.\nClassic menu did not load correctly due to this.");
         }
         _loc2_ = 1;
         while(this.map_mc.stages["stage" + _loc2_])
         {
            _loc4_ = this.matchListData;
            _loc3_ = this.map_mc.stages["stage" + _loc2_];
            this.updateSidebarIcon(_loc4_[_loc2_ - 1].data,_loc3_,_loc2_ < ClassicMode.getCurrentMatchNumber() + 1);
            _loc2_++;
         }
         if(_loc2_ < this.maxMatches + 1 && mapErrorHandling && SSF2API.isDebug())
         {
            throw new Error("WARNING: Number of icons in the sidebar does not match the number of matches.\nClassic menu did not load correctly due to this.");
         }
      }
      
      public function updateSidebarPlayer(param1:*, param2:*) : void
      {
         var icon_mc:* = undefined;
         var costumeData:Object = null;
         var playerSettings:* = param1;
         var iconMovieClip:* = param2;
         iconMovieClip = iconMovieClip.container;
         if(playerSettings != null)
         {
            try
            {
               icon_mc = iconMovieClip.addChild(SSF2API.getMCByLinkageName(stockLinkage(playerSettings.character)));
               costumeData = SSF2API.getCostumeData(playerSettings.character,-1,playerSettings.costume);
               SSF2Utils.setColorFilters(icon_mc,costumeData);
               SSF2Utils.replacePalette(icon_mc,(costumeData || {}).paletteSwap || EMPTY_PALETTE_SWAP,2,false,true);
               icon_mc.x = iconMovieClip.placeholder.x;
               icon_mc.y = iconMovieClip.placeholder.y;
               icon_mc.depth = iconMovieClip.placeholder.depth;
               iconMovieClip.removeChild(iconMovieClip.placeholder);
            }
            catch(e:*)
            {
               if(SSF2API.isDebug() && mapErrorHandling)
               {
                  throw new Error("Stock icon load failed - " + SSF2API.getMCByLinkageName(playerSettings.character + "_stock") + " is not a valid MC.");
               }
               icon_mc = iconMovieClip.addChild(SSF2API.getMCByLinkageName("random_stock"));
               icon_mc.x = iconMovieClip.placeholder.x;
               icon_mc.y = iconMovieClip.placeholder.y;
               icon_mc.depth = iconMovieClip.placeholder.depth;
               iconMovieClip.removeChild(iconMovieClip.placeholder);
            }
            return;
         }
         throw new Error("Player 1 was not found, so we couldn\'t update the sidebar icon.");
      }
      
      public function updateSidebarIcon(param1:*, param2:*, param3:Boolean = false) : void
      {
         var icon_mc:* = undefined;
         var costumeData:Object = null;
         var matchData:* = param1;
         var iconMovieClip:* = param2;
         var greyScale:Boolean = param3;
         iconMovieClip = iconMovieClip.container;
         try
         {
            icon_mc = iconMovieClip.addChild(SSF2API.getMCByLinkageName(stockLinkage(String(matchData.icon).replace("_stock",""))));
            if(matchData.icon.indexOf("_stock") >= 0)
            {
               costumeData = SSF2API.getCostumeData(matchData.icon.split("_")[0],-1,-1);
               SSF2Utils.setColorFilters(icon_mc,costumeData);
               SSF2Utils.replacePalette(icon_mc,(costumeData || {}).paletteSwap || EMPTY_PALETTE_SWAP,2,false,true);
            }
            icon_mc.x = iconMovieClip.placeholder.x;
            icon_mc.y = iconMovieClip.placeholder.y;
            icon_mc.depth = iconMovieClip.placeholder.depth;
            if(greyScale)
            {
               SSF2Utils.setColorFilters(iconMovieClip,{
                  "saturation":-100,
                  "brightness":-20,
                  "contrast":-30
               });
            }
            iconMovieClip.removeChild(iconMovieClip.placeholder);
         }
         catch(e:*)
         {
            if(SSF2API.isDebug() && mapErrorHandling)
            {
               throw new Error("Stock icon load failed - " + SSF2API.getMCByLinkageName(matchData.icon) + " is not a valid MC.");
            }
            icon_mc = iconMovieClip.addChild(SSF2API.getMCByLinkageName(stockLinkage(String(matchData.icon).replace("_stock",""))));
            icon_mc.x = iconMovieClip.placeholder.x;
            icon_mc.y = iconMovieClip.placeholder.y;
            icon_mc.depth = iconMovieClip.placeholder.depth;
            iconMovieClip.removeChild(iconMovieClip.placeholder);
         }
      }
      
      private function tagName(param1:Object) : String
      {
         var _loc2_:String = null;
         var _loc3_:* = undefined;
         var _loc4_:String = null;
         if(!param1)
         {
            return "RANDOM";
         }
         _loc2_ = String(param1.character);
         try
         {
            _loc3_ = SSF2API.getCharacterStats(_loc2_);
         }
         catch(e:*)
         {
            _loc3_ = null;
         }
         if(_loc3_ && _loc3_.displayName && String(_loc3_.displayName).toLowerCase() != "random")
         {
            SSF2API.print("[classic] name id=" + _loc2_ + " via=" + _loc3_.displayName);
            return String(_loc3_.displayName).toUpperCase();
         }
         if(param1.name && String(param1.name).length > 0 && String(param1.name).toLowerCase() != "random")
         {
            SSF2API.print("[classic] name id=" + _loc2_ + " via=" + param1.name);
            return String(param1.name).toUpperCase();
         }
         _loc4_ = packName(_loc2_);
         if(_loc4_)
         {
            SSF2API.print("[classic] name id=" + _loc2_ + " via=" + _loc4_);
            return _loc4_.toUpperCase();
         }
         SSF2API.print("[classic] name id=" + _loc2_ + " via=random");
         return "RANDOM";
      }
      
      private function packName(param1:String) : String
      {
         ensurePacks();
         if(s_packName && s_packName[param1])
         {
            return String(s_packName[param1]);
         }
         return null;
      }
      
      private function stockLinkage(param1:String) : String
      {
         var _loc2_:String = null;
         var _loc3_:String = null;
         var _loc4_:String = null;
         if(linkageOk(param1 + "_stock"))
         {
            SSF2API.print("[classic] stock id=" + param1 + " via=" + param1 + "_stock");
            return param1 + "_stock";
         }
         _loc2_ = seriesKey(param1);
         if(_loc2_ && ClassicModeData.seriesCharList[_loc2_] is String)
         {
            _loc3_ = String(ClassicModeData.seriesCharList[_loc2_]).split(",")[0];
            _loc4_ = _loc3_ + "_stock";
            if(linkageOk(_loc4_))
            {
               SSF2API.print("[classic] stock id=" + param1 + " via=" + _loc4_);
               return _loc4_;
            }
         }
         SSF2API.print("[classic] stock id=" + param1 + " via=random_stock");
         return "random_stock";
      }
      
      private function linkageOk(param1:String) : Boolean
      {
         var _loc2_:* = undefined;
         try
         {
            _loc2_ = SSF2API.getMCByLinkageName(param1);
         }
         catch(e:*)
         {
            return false;
         }
         if(!_loc2_)
         {
            return false;
         }
         return getQualifiedClassName(_loc2_).indexOf("random_stock") < 0;
      }
      
      private function seriesKey(param1:String) : String
      {
         ensurePacks();
         if(ClassicModeData.seriesList[param1] != null)
         {
            return String(ClassicModeData.seriesList[param1]);
         }
         if(s_packSeries[param1])
         {
            return String(s_packSeries[param1]);
         }
         return null;
      }
      
      private function ensurePacks() : void
      {
         var _loc2_:File = null;
         var _loc3_:Array = null;
         var _loc4_:int = 0;
         var _loc5_:File = null;
         var _loc6_:FileStream = null;
         var _loc7_:Object = null;
         if(s_packSeries != null)
         {
            return;
         }
         s_packSeries = {};
         s_packName = {};
            _loc2_ = File.applicationDirectory.resolvePath("expansions/character");
            if(_loc2_.exists)
            {
               _loc3_ = _loc2_.getDirectoryListing();
               _loc4_ = 0;
               while(_loc4_ < _loc3_.length)
               {
                  _loc5_ = _loc3_[_loc4_].resolvePath("info.json");
                  if(_loc5_.exists)
                  {
                     _loc6_ = new FileStream();
                     _loc6_.open(_loc5_,FileMode.READ);
                     try
                     {
                        _loc7_ = JSON.parse(_loc6_.readUTFBytes(_loc6_.bytesAvailable));
                     }
                     catch(e:*)
                     {
                        _loc7_ = null;
                     }
                     _loc6_.close();
                     if(_loc7_ && _loc7_.id)
                     {
                        if(_loc7_.name)
                        {
                           s_packName[String(_loc7_.id)] = String(_loc7_.name);
                        }
                        if(_loc7_.classicMode && _loc7_.classicMode.series)
                        {
                           s_packSeries[String(_loc7_.id)] = String(_loc7_.classicMode.series);
                        }
                     }
                  }
                  _loc4_++;
               }
            }
      }
      
      public function resetPlayers() : void
      {
         this.player_mc.gotoAndStop("1");
         this.foe_mc.gotoAndStop("1");
      }
      
      public function checkRoulette() : void
      {
         var _loc1_:* = this.menu_mc.roulette;
         if(_loc1_.parent)
         {
            _loc1_.parent.removeChild(_loc1_);
         }
      }
      
      private function pushCharacterName(param1:String) : *
      {
         var _loc2_:* = undefined;
         _loc2_ = 0;
         while(_loc2_ < this.characterVoices.length)
         {
            if(this.characterVoices[_loc2_].sound == param1)
            {
               this.sfxList.push(this.characterVoices[_loc2_]);
               return;
            }
            _loc2_++;
         }
         this.sfxList.push({
            "sound":"failure",
            "start":0,
            "end":50
         });
      }
      
      public function tick() : *
      {
         if(this.totalTime == this.targetTime)
         {
            if(this.sfxIndex < this.sfxList.length)
            {
               this.lineID = SSF2API.playSound("narrator_" + this.sfxList[this.sfxIndex].sound,true);
               if(this.sfxIndex + 1 < this.sfxList.length)
               {
                  SSF2API.print("to next sound");
                  this.targetTime += this.sfxList[this.sfxIndex].end + this.sfxList[this.sfxIndex + 1].start;
                  ++this.sfxIndex;
               }
               else
               {
                  SSF2API.print("playing final sound");
                  this.targetTime += this.sfxList[this.sfxIndex].end;
                  ++this.sfxIndex;
               }
            }
            else
            {
               SSF2API.print("all sounds are done");
               this.targetTime = -1;
            }
         }
         ++this.totalTime;
         if(this.targetTime == -1 && this.totalTime > 150)
         {
            this.targetTime = -2;
            this.menu_mc.gotoAndPlay("end");
         }
      }
   }
}

