package
{
   public class ClassicMode extends SSF2CustomMode
   {
      
      private var m_currentMatchIndex:int;
      
      private var m_characterExcludeList:Array;
      
      private var m_matches:Vector.<Object>;
      
      private var m_classicMenu:ClassicModeMenu;
      
      private var m_continueMenu:ClassicModeMenuContinue;
      
      private var m_completeMenu:ClassicModeMenuComplete;
      
      private var m_congratulationsMenu:ClassicModeMenuCongratulations;
      
      public var m_modeData:Object;
      
      private var m_currentMatch:SSF2CustomMatch;
      
      private const m_unlockableStages:Array = ["finalvalley","worldtournament","steeldiver","saffroncity","hyrulecastle64","devilsmachine","metalcavern","kingdom1","waitingroom","theworldthatneverwas","krazoapalace","skypillar","urbanchampion"];
      
      public function ClassicMode(param1:*)
      {
         super(param1);
      }
      
      public static function getRandomTeammate(param1:String, param2:Array = null) : String
      {
         var _loc7_:* = ClassicModeData.teammateList[param1];
         if(!(_loc7_ is String) || String(_loc7_).length < 1)
         {
            return "mario";
         }
         var _loc3_:Array = String(_loc7_).split(",");
         var _loc4_:String = "";
         SSF2API.print(_loc3_.toString());
         var _loc5_:* = int(Math.random() * _loc3_.length);
         _loc4_ = _loc3_[_loc5_];
         if(param2 != null)
         {
            while(param2.indexOf(_loc4_) >= 0)
            {
               _loc4_ = _loc3_[int(Math.random() * _loc3_.length)];
            }
         }
         return _loc4_;
      }
      
      public static function getNextOpponent(param1:Array = null) : String
      {
         var _loc6_:int = 0;
         var _loc2_:String = SSF2API.getRandomCharacterID();
         while(_loc6_ < 40 && !opponentCanSpawn(_loc2_,param1))
         {
            _loc2_ = SSF2API.getRandomCharacterID();
            _loc6_++;
         }
         if(!opponentCanSpawn(_loc2_,param1))
         {
            _loc2_ = "mario";
         }
         SSF2API.print("[classic] opponent id=" + _loc2_);
         return _loc2_;
      }
      
      private static function opponentCanSpawn(param1:String, param2:Array) : Boolean
      {
         if(!param1 || param1 == "random")
         {
            return false;
         }
         if(param2 != null && param2.indexOf(param1) >= 0)
         {
            return false;
         }
         return ClassicModeData.seriesList[param1] != null;
      }
      
      public static function getNextStage(param1:String, param2:Array = null) : String
      {
         var _loc3_:String = null;
         var _loc7_:* = null;
         if(param1 == "misc")
         {
            _loc3_ = "misc";
         }
         else if(ClassicModeData.seriesList[param1] != null)
         {
            _loc3_ = String(ClassicModeData.seriesList[param1]);
         }
         if(_loc3_ != null && ClassicModeData.stagesList[_loc3_] is String && String(ClassicModeData.stagesList[_loc3_]).length > 0)
         {
            _loc7_ = ClassicModeData.stagesList[_loc3_];
         }
         if(!(_loc7_ is String) && ClassicModeData.stagesList["misc"] is String && String(ClassicModeData.stagesList["misc"]).length > 0)
         {
            _loc7_ = ClassicModeData.stagesList["misc"];
         }
         if(!(_loc7_ is String))
         {
            return "battlefield";
         }
         var _loc4_:Array = String(_loc7_).split(",");
         var _loc5_:* = int(Math.random() * _loc4_.length);
         var _loc6_:String = _loc4_[_loc5_];
         if(param2 != null)
         {
            while(param2.indexOf(_loc6_) >= 0)
            {
               _loc6_ = _loc4_[int(Math.random() * _loc4_.length)];
            }
         }
         return _loc6_;
      }
      
      public static function getMatchData() : *
      {
         var _loc1_:Object = SSF2API.getGlobalVar("classic_mode_match_list_data");
         var _loc2_:int = SSF2API.getGlobalVar("classic_mode_current_match_count") as int;
         return _loc1_[_loc2_].data;
      }
      
      public static function getCurrentMatchNumber() : int
      {
         return SSF2API.getGlobalVar("classic_mode_current_match_count") as int;
      }
      
      override public function initialize() : void
      {
         this.m_currentMatchIndex = SSF2API.getGlobalVar("classic_start") != null ? int(SSF2API.getGlobalVar("classic_start")) : 0;
         if(SSF2API.getGlobalVar("classic_start") == null)
         {
         }
         this.m_modeData = {};
         this.m_characterExcludeList = new Array();
         this.m_matches = new Vector.<Object>();
         var _loc1_:Object = getInitialGameSettings().levelData;
         var _loc2_:uint = uint(_loc1_.difficulty);
         SSF2API.setGlobalVar("classic_mode_stock_count",_loc1_.lives);
         SSF2API.setGlobalVar("classic_mode_starting_stocks",_loc1_.lives);
         SSF2API.setGlobalVar("classic_mode_current_match_count",this.m_currentMatchIndex);
         SSF2API.setGlobalVar("classic_mode_continues",0);
         SSF2API.setGlobalVar("classic_mode_score",0);
         SSF2API.setGlobalVar("classic_mode_continue",false);
         SSF2API.setGlobalVar("classic_mode_nomiss",1);
         SSF2API.setGlobalVar("classic_mode_nodamage",true);
         this.setMatchListData();
         this.m_classicMenu = SSF2API.createCustomMenu(ClassicModeMenu);
         this.m_classicMenu.setModeInstance(this);
         this.prepareMatch();
      }
      
      public function getCurrentMatch() : SSF2CustomMatch
      {
         return this.m_currentMatch;
      }
      
      public function prepareMatch() : void
      {
         this.m_currentMatch = SSF2API.createCustomMatch(this.m_matches[this.m_currentMatchIndex].classAPI,this,getInitialGameSettings());
         this.m_classicMenu = SSF2API.createCustomMenu(ClassicModeMenu);
         this.m_classicMenu.setModeInstance(this);
         this.m_classicMenu.setMatchListData(this.m_matches);
         this.m_classicMenu.show();
         SSF2API.stopMusic();
         SSF2API.playMusic("classic_maptheme_music",0);
         this.m_classicMenu.showCountDown({
            "maxMatches":this.m_matches.length - 1,
            "matchNum":this.m_currentMatchIndex,
            "gameSettings":this.m_currentMatch.getGameSettings()
         });
      }
      
      private function generateContinueMenu() : void
      {
         this.m_continueMenu = SSF2API.createCustomMenu(ClassicModeMenuContinue);
         this.m_continueMenu.setModeInstance(this);
         this.m_continueMenu.show();
         SSF2API.stopMusic();
         SSF2API.playMusic("classic_continue_music",0);
         this.m_continueMenu.showCountDown({
            "maxMatches":this.m_matches.length - 1,
            "matchNum":this.m_currentMatchIndex,
            "gameSettings":this.m_currentMatch.getGameSettings()
         });
      }
      
      private function generateCompleteMenu() : void
      {
         this.m_completeMenu = SSF2API.createCustomMenu(ClassicModeMenuComplete);
         this.m_completeMenu.setModeInstance(this);
         this.m_completeMenu.show();
         SSF2API.stopMusic();
         if(!this.m_currentMatch.matchData.failedBonus)
         {
            SSF2API.playMusic("classic_success_music",-1);
         }
         this.m_completeMenu.showCountDown({
            "maxMatches":this.m_matches.length - 1,
            "matchNum":this.m_currentMatchIndex,
            "gameSettings":this.m_currentMatch.getGameSettings()
         });
      }
      
      private function generateCongratulationsMenu() : void
      {
         this.m_congratulationsMenu = SSF2API.createCustomMenu(ClassicModeMenuCongratulations);
         this.m_congratulationsMenu.setModeInstance(this);
         this.m_congratulationsMenu.show();
         SSF2API.stopMusic();
         SSF2API.playMusic("classic_complete_music",-1);
         this.m_congratulationsMenu.showCountDown({
            "maxMatches":this.m_matches.length - 1,
            "matchNum":this.m_currentMatchIndex,
            "gameSettings":this.m_currentMatch.getGameSettings()
         });
      }
      
      public function continueMatch() : void
      {
         this.m_currentMatch = SSF2API.createCustomMatch(this.m_matches[this.m_currentMatchIndex].classAPI,this,getInitialGameSettings());
         SSF2API.setGlobalVar("classic_mode_continues",SSF2API.getGlobalVar("classic_mode_continues") + 1);
         this.nextMatch();
      }
      
      public function nextMatch() : void
      {
         if(this.m_classicMenu)
         {
            this.m_classicMenu.remove();
         }
         if(this.m_continueMenu)
         {
            this.m_continueMenu.remove();
         }
         startMatch(this.m_currentMatch);
      }
      
      override public function handleMatchComplete() : void
      {
         if(this.m_currentMatch.matchData.success)
         {
            SSF2API.setGlobalVar("classic_mode_current_match_count",(SSF2API.getGlobalVar("classic_mode_current_match_count") as int) + 1);
            if(this.m_currentMatchIndex < this.m_matches.length - 1)
            {
               this.generateCompleteMenu();
            }
            else
            {
               this.generateCongratulationsMenu();
            }
         }
         else
         {
            this.generateContinueMenu();
         }
      }
      
      public function postCompletedMenu() : void
      {
         if(this.m_completeMenu)
         {
            this.m_completeMenu.remove();
         }
         ++this.m_currentMatchIndex;
         if(this.m_currentMatchIndex < this.m_matches.length)
         {
            this.prepareMatch();
         }
         else
         {
            this.generateCongratulationsMenu();
         }
      }
      
      private function updateExcludeList(param1:String) : String
      {
         this.m_characterExcludeList.push(param1);
         return param1;
      }
      
      private function getRandomTargetsStage() : String
      {
         var _loc1_:String = "targettest";
         var _loc2_:int = Math.floor(Math.random() * 4) + 1;
         if(_loc2_ != 1)
         {
            _loc1_ += _loc2_.toString();
         }
         return _loc1_;
      }
      
      private function getRandomCrystalsStage() : String
      {
         var _loc1_:String = "crystalsmash";
         var _loc2_:int = Math.floor(Math.random() * 2) + 1;
         if(_loc2_ != 1)
         {
            _loc1_ += _loc2_.toString();
         }
         return _loc1_;
      }
      
      private function getLockedStages() : Array
      {
         var _loc1_:Array = [];
         var _loc2_:int = 0;
         while(_loc2_ < this.m_unlockableStages.length)
         {
            if(SSF2API.getUnlockableData()[this.m_unlockableStages[_loc2_]] === false)
            {
               _loc1_.push(this.m_unlockableStages[_loc2_]);
            }
            _loc2_++;
         }
         return _loc1_;
      }
      
      private function setMatchListData() : *
      {
         var _loc1_:Array = null;
         var _loc2_:Array = null;
         this.m_characterExcludeList.push(getInitialGameSettings().playerSettings[0].character);
         if(getInitialGameSettings().levelData.difficulty >= Difficulty.HARD)
         {
            this.m_characterExcludeList.push("mario");
            this.m_characterExcludeList.push("luigi");
         }
         _loc2_ = [];
         _loc2_.push(this.updateExcludeList(ClassicMode.getNextOpponent(this.m_characterExcludeList)));
         _loc1_ = [];
         this.m_matches.push({
            "classAPI":ClassicMode1V1EasyMatch,
            "data":{
               "opponents":_loc2_,
               "allies":_loc1_,
               "stage":getNextStage(_loc2_[0],this.getLockedStages()),
               "type":"1v1",
               "icon":_loc2_[0] + "_stock"
            }
         });
         _loc2_ = [];
         _loc2_.push(this.updateExcludeList(ClassicMode.getNextOpponent(this.m_characterExcludeList)));
         _loc2_.push(ClassicMode.getRandomTeammate(_loc2_[0],[this.m_characterExcludeList[0]]));
         _loc1_ = [];
         _loc1_.push([getNextOpponent([this.m_characterExcludeList[0],_loc2_[0],_loc2_[1]])]);
         this.m_matches.push({
            "classAPI":ClassicMode2V2EasyMatch,
            "data":{
               "opponents":_loc2_,
               "allies":_loc1_,
               "stage":getNextStage(_loc2_[0],this.getLockedStages()),
               "type":"2v2",
               "icon":_loc2_[0] + "_stock"
            }
         });
         _loc2_ = [];
         _loc2_.push(this.updateExcludeList(ClassicMode.getNextOpponent(this.m_characterExcludeList)));
         _loc1_ = [];
         this.m_matches.push({
            "classAPI":ClassicModeCharacterTeamMatch,
            "data":{
               "opponents":_loc2_,
               "allies":_loc1_,
               "stage":getNextStage(_loc2_[0],this.getLockedStages()),
               "type":"team",
               "icon":_loc2_[0] + "_stock"
            }
         });
         _loc2_ = [];
         _loc1_ = [];
         this.m_matches.push({
            "classAPI":ClassicModeTargetTestMatch,
            "data":{
               "opponents":_loc2_,
               "allies":_loc1_,
               "stage":this.getRandomTargetsStage(),
               "type":"btt",
               "icon":"btt_stock"
            }
         });
         _loc2_ = [];
         _loc2_.push(this.updateExcludeList(ClassicMode.getNextOpponent(this.m_characterExcludeList)));
         _loc1_ = [];
         this.m_matches.push({
            "classAPI":ClassicMode1V1MediumMatch,
            "data":{
               "opponents":_loc2_,
               "allies":_loc1_,
               "stage":getNextStage(_loc2_[0],this.getLockedStages()),
               "type":"1v1",
               "icon":_loc2_[0] + "_stock"
            }
         });
         _loc2_ = [];
         _loc2_.push(this.updateExcludeList(ClassicMode.getNextOpponent(this.m_characterExcludeList)));
         _loc2_.push(this.updateExcludeList(ClassicMode.getNextOpponent(this.m_characterExcludeList)));
         _loc1_ = [];
         this.m_matches.push({
            "classAPI":ClassicMode1V2Match,
            "data":{
               "opponents":_loc2_,
               "allies":_loc1_,
               "stage":getNextStage(_loc2_[0],this.getLockedStages()),
               "type":"2v1",
               "icon":_loc2_[0] + "_stock"
            }
         });
         _loc2_ = [];
         _loc2_.push(this.updateExcludeList(ClassicMode.getNextOpponent(this.m_characterExcludeList)));
         _loc1_ = [];
         _loc1_.push(getNextOpponent([this.m_characterExcludeList[0],_loc2_[0]]));
         _loc1_.push(getNextOpponent([this.m_characterExcludeList[0],_loc2_[0],_loc1_[0]]));
         this.m_matches.push({
            "classAPI":ClassicMode3V1GiantMatch,
            "data":{
               "opponents":_loc2_,
               "allies":_loc1_,
               "stage":getNextStage(_loc2_[0],this.getLockedStages()),
               "type":"3v1",
               "icon":_loc2_[0] + "_stock"
            }
         });
         _loc2_ = [];
         _loc1_ = [];
         this.m_matches.push({
            "classAPI":ClassicModeCrystalSmashMatch,
            "data":{
               "opponents":_loc2_,
               "allies":_loc1_,
               "stage":this.getRandomCrystalsStage(),
               "type":"crystal",
               "icon":"crystal_stock"
            }
         });
         _loc2_ = [];
         _loc2_.push(this.updateExcludeList(ClassicMode.getNextOpponent(this.m_characterExcludeList)));
         _loc1_ = [];
         this.m_matches.push({
            "classAPI":ClassicMode1V1HardMatch,
            "data":{
               "opponents":_loc2_,
               "allies":_loc1_,
               "stage":getNextStage(_loc2_[0],this.getLockedStages()),
               "type":"1v1",
               "icon":_loc2_[0] + "_stock"
            }
         });
         _loc2_ = [];
         _loc2_.push(this.updateExcludeList(ClassicMode.getNextOpponent(this.m_characterExcludeList)));
         _loc2_.push(ClassicMode.getRandomTeammate(_loc2_[0],[this.m_characterExcludeList[0]]));
         _loc1_ = [];
         _loc1_.push([getNextOpponent([this.m_characterExcludeList[0],_loc2_[0],_loc2_[1]])]);
         this.m_matches.push({
            "classAPI":ClassicMode2V2EasyMatch,
            "data":{
               "opponents":_loc2_,
               "allies":_loc1_,
               "stage":getNextStage(_loc2_[0],this.getLockedStages()),
               "type":"2v2",
               "icon":_loc2_[0] + "_stock"
            }
         });
         _loc2_ = [];
         _loc2_.push(this.updateExcludeList(ClassicMode.getNextOpponent(this.m_characterExcludeList)));
         _loc2_.push(this.updateExcludeList(ClassicMode.getNextOpponent(this.m_characterExcludeList)));
         _loc2_.push(this.updateExcludeList(ClassicMode.getNextOpponent(this.m_characterExcludeList)));
         _loc1_ = [];
         this.m_matches.push({
            "classAPI":ClassicModeFFAMatch,
            "data":{
               "opponents":_loc2_,
               "allies":_loc1_,
               "stage":getNextStage("misc",this.getLockedStages()),
               "type":"ffa",
               "icon":"ffa_stock"
            }
         });
         _loc2_ = [];
         _loc1_ = [];
         this.m_matches.push({
            "classAPI":ClassicModeRaceToTheFinishMatch,
            "data":{
               "opponents":_loc2_,
               "allies":_loc1_,
               "stage":"racetothefinish",
               "type":"race",
               "icon":"race_stock"
            }
         });
         _loc2_ = [];
         _loc2_.push(this.updateExcludeList(ClassicMode.getNextOpponent(this.m_characterExcludeList)));
         _loc2_.push(_loc2_[0]);
         _loc2_.push(_loc2_[0]);
         _loc1_ = [];
         this.m_matches.push({
            "classAPI":ClassicModeMultiManMatch,
            "data":{
               "opponents":_loc2_,
               "allies":_loc1_,
               "stage":"battlefield2",
               "type":"multi",
               "icon":"multiman_stock"
            }
         });
         if(getInitialGameSettings().levelData.difficulty >= Difficulty.HARD)
         {
            _loc2_ = [];
            _loc2_.push("mario");
            _loc2_.push("luigi");
            _loc1_ = [];
            this.m_matches.push({
               "classAPI":ClassicMode1V1MetalMatch,
               "data":{
                  "opponents":_loc2_,
                  "allies":_loc1_,
                  "stage":"metalcavern",
                  "type":"1v2",
                  "icon":"metal_stock"
               }
            });
         }
         else
         {
            _loc2_ = [];
            _loc2_.push(this.updateExcludeList(ClassicMode.getNextOpponent(this.m_characterExcludeList)));
            _loc1_ = [];
            this.m_matches.push({
               "classAPI":ClassicMode1V1MetalMatch,
               "data":{
                  "opponents":_loc2_,
                  "allies":_loc1_,
                  "stage":"metalcavern",
                  "type":"1v1",
                  "icon":"metal_stock"
               }
            });
         }
         _loc2_ = [];
         _loc2_.push(this.updateExcludeList(ClassicMode.getNextOpponent(this.m_characterExcludeList)));
         _loc2_.push(_loc2_[0]);
         _loc2_.push(_loc2_[0]);
         _loc1_ = [];
         this.m_matches.push({
            "classAPI":ClassicModeMasterHandMatch,
            "data":{
               "opponents":_loc2_,
               "allies":_loc1_,
               "stage":null,
               "type":"boss",
               "icon":"masterhand_stock"
            }
         });
         SSF2API.setGlobalVar("classic_mode_match_list_data",this.m_matches);
      }
      
      public function saveData() : void
      {
         this.saveModeData({
            "type":"classicMode",
            "matchData":{
               "score":SSF2API.getGlobalVar("classic_mode_score"),
               "continues":SSF2API.getGlobalVar("classic_mode_continues")
            }
         });
      }
   }
}

