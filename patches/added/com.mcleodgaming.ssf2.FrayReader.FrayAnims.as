package com.mcleodgaming.ssf2.FrayReader
{
   public class FrayAnims
   {
      
      private static var m_map:Object = null;
      
      public static function resolve(param1:String) : String
      {
         if(!param1)
         {
            return "stand";
         }
         if(!m_map)
         {
            m_map = {
               "stand":"stand",
               "walk":"walk_loop",
               "run":"run",
               "dash":"dash",
               "skid":"skid",
               "jump":"jump_in",
               "jump_midair":"jump_midair",
               "fall":"fall_loop",
               "land":"land_light",
               "heavyland":"land_heavy",
               "crouch":"crouch_loop",
               "a":"jab1",
               "a_forward_tilt":"tilt_forward",
               "a_up_tilt":"tilt_up",
               "a_down":"tilt_down",
               "a_forward":"dash_attack",
               "a_forwardsmash":"strong_forward_attack",
               "a_up":"strong_up_attack",
               "a_downsmash":"strong_down_attack",
               "a_air":"aerial_neutral",
               "a_air_forward":"aerial_forward",
               "a_air_backward":"aerial_back",
               "a_air_up":"aerial_up",
               "a_air_down":"aerial_down",
               "b":"special_neutral",
               "b_air":"special_neutral_air",
               "b_forward":"special_side",
               "b_forward_air":"special_side_air",
               "b_up":"special_up",
               "b_up_air":"special_up_air",
               "b_down":"special_down",
               "b_down_air":"special_down_air",
               "grab":"grab",
               "throw_forward":"throw_forward",
               "throw_back":"throw_back",
               "throw_up":"throw_up",
               "throw_down":"throw_down",
               "taunt":"emote",
               "entrance":"intro",
               "crash":"crash_loop",
               "sidestep":"spot_dodge",
               "dodgeroll":"roll",
               "roll":"roll",
               "airdodge":"airdash_forward",
               "defend":"shield_loop",
               "tech_ground":"tech",
               "tech_roll":"tech_roll",
               "getup_attack":"crash_attack",
               "crouch_attack":"tilt_down",
               "ledge_attack":"ledge_attack"
            };
         }
         return m_map[param1] ? String(m_map[param1]) : param1;
      }
      
      public static function labels() : Object
      {
         resolve("stand");
         return m_map;
      }
   }
}
