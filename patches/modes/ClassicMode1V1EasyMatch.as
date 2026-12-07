package
{
   import flash.display.BitmapData;
   import flash.geom.Point;
   
   public class ClassicMode1V1EasyMatch extends SSF2CustomMatch
   {
      
      internal var bonusHandler:BonusHandler;
      
      public function ClassicMode1V1EasyMatch(param1:*)
      {
         super(param1);
      }
      
      override public function initialize() : void
      {
         this.bonusHandler = new BonusHandler("classic_normal");
      }
      
      override public function matchSetup(param1:Object) : Object
      {
         var _loc2_:Object = {
            "playerSettings":[],
            "levelData":param1.levelData,
            "items":param1.items
         };
         _loc2_.playerSettings.push({
            "character":param1.playerSettings[0].character,
            "name":param1.playerSettings[0].name,
            "costume":param1.playerSettings[0].costume,
            "lives":SSF2API.getGlobalVar("classic_mode_stock_count") as int,
            "human":true,
            "team":-1
         });
         var _loc3_:Object = ClassicMode.getMatchData();
         _loc2_.playerSettings.push(null);
         _loc2_.playerSettings[1] = {
            "character":_loc3_.opponents[0],
            "lives":2,
            "human":false,
            "team":-1,
            "level":9
         };
         _loc2_.levelData.usingLives = true;
         _loc2_.levelData.usingTime = true;
         _loc2_.levelData.lives = 1;
         _loc2_.levelData.time = 5;
         _loc2_.levelData.hazards = true;
         _loc2_.levelData.showEntrances = false;
         _loc2_.levelData.showCountdownType = 3;
         _loc2_.levelData.stage = _loc3_.stage;
         _loc2_.items.frequency = ItemSettings.FREQUENCY_MEDIUM;
         var _loc4_:Array = SSF2API.getItemStatsList();
         var _loc5_:int = 0;
         while(_loc5_ < _loc4_.length)
         {
            delete _loc2_.items.items[_loc4_[_loc5_].statsName];
            _loc5_++;
         }
         this.applyDifficulty(_loc2_);
         return _loc2_;
      }
      
      override public function update() : void
      {
         var _loc1_:Array = null;
         var _loc2_:BitmapData = null;
         var _loc3_:* = undefined;
         var _loc4_:Point = null;
         var _loc5_:Point = null;
         if(!SSF2API.isGameEnded())
         {
            this.bonusHandler.tick();
            _loc1_ = SSF2API.getPlayers();
            if(!_loc1_ || !_loc1_[0])
            {
               return;
            }
            if(_loc1_[0].getLives() <= 0)
            {
               matchData.success = false;
               SSF2API.endGame({
                  "slowMo":false,
                  "immediate":false
               });
            }
            else if(_loc1_[1] && _loc1_[1].getLives() <= 0)
            {
               this.bonusHandler.checkBonuses();
               matchData.success = true;
               SSF2API.setGlobalVar("classic_mode_stock_count",_loc1_[0].getLives());
               _loc2_ = SSF2API.getSnapshot();
               _loc3_ = SSF2API.getCamera();
               _loc4_ = _loc3_.getTopLeftPoint();
               _loc5_ = new Point(_loc1_[0].getX() - _loc4_.x,_loc1_[0].getY() - _loc4_.y);
               SSF2API.setGlobalVar("classic_mode_latest_snapshot",_loc2_);
               SSF2API.setGlobalVar("classic_mode_snapshot_zoom_point",_loc5_);
               SSF2API.setGlobalVar("classic_mode_bonuses",this.bonusHandler.getBonuses());
               SSF2API.setGlobalVar("classic_mode_bonustotal",this.bonusHandler.getBonusScore());
               SSF2API.endGame({
                  "slowMo":false,
                  "immediate":false
               });
            }
         }
      }
      
      private function applyDifficulty(param1:Object) : void
      {
         var _loc6_:* = undefined;
         var _loc8_:* = undefined;
         var _loc2_:Object = {};
         _loc2_[Difficulty.VERY_EASY] = {};
         _loc2_[Difficulty.EASY] = {
            "allies":[],
            "foes":[{
               "level":3,
               "lives":1,
               "attackRatio":0.9,
               "damageRatio":1.2
            }]
         };
         _loc2_[Difficulty.NORMAL] = {
            "allies":[],
            "foes":[{
               "level":5,
               "lives":1,
               "attackRatio":1,
               "damageRatio":1.1
            }]
         };
         _loc2_[Difficulty.HARD] = {
            "allies":[],
            "foes":[{
               "level":7,
               "lives":1,
               "attackRatio":1.1,
               "damageRatio":1
            }]
         };
         _loc2_[Difficulty.VERY_HARD] = {};
         _loc2_[Difficulty.INSANE] = {
            "allies":[],
            "foes":[{
               "level":9,
               "lives":1,
               "attackRatio":1.2,
               "damageRatio":0.9
            }]
         };
         var _loc3_:* = _loc2_[param1.levelData.difficulty];
         var _loc4_:int = 0;
         var _loc5_:int = 0;
         var _loc7_:int = 1;
         while(_loc7_ < param1.playerSettings.length && Boolean(_loc2_))
         {
            _loc8_ = param1.playerSettings[_loc7_];
            if(_loc8_.team === 1)
            {
               if(_loc3_.allies[_loc4_])
               {
                  for(_loc6_ in _loc3_.allies[_loc4_])
                  {
                     param1.playerSettings[_loc7_][_loc6_] = _loc3_.allies[_loc4_][_loc6_];
                  }
                  _loc4_++;
               }
            }
            else if(_loc3_.foes[_loc5_])
            {
               for(_loc6_ in _loc3_.foes[_loc5_])
               {
                  param1.playerSettings[_loc7_][_loc6_] = _loc3_.foes[_loc5_][_loc6_];
               }
               _loc5_++;
            }
            _loc7_++;
         }
      }
   }
}

