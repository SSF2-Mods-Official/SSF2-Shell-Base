package
{
	/**
	 * Default-package alias for 0.9b timeline Multinames that use bare SSF2Event
	 * without importing com.mcleodgaming.ssf2api.core.SSF2Event.
	 * Keeps 0.9b names (GROUND_LAND, ATTACK4_*) and aliases for beta renames.
	 */
	public class SSF2Event
	{
		public static const GAME_TICK_START:String = "gameTickStart";
		public static const GAME_TICK_END:String = "gameTickEnd";
		public static const GAME_ITEM_CREATED:String = "gameItemCreated";
		public static const GAME_ITEM_DESTROYED:String = "gameItemDestroyed";
		public static const GAME_PAUSED:String = "gamePaused";
		public static const GAME_UNPAUSED:String = "gameUnpaused";
		public static const GAME_ENDED:String = "gameEnded";
		public static const STATE_CHANGE:String = "stateChange";
		public static const GROUND_LAND:String = "groundLand";
		public static const GROUND_TOUCH:String = "groundTouch";
		public static const GROUND_LEAVE:String = "groundLeave";
		public static const HIT_WALL:String = "hitWall";
		public static const HOMING_TARGET:String = "homingTarget";
		public static const ATTACK_HIT:String = "attackHit";
		public static const ATTACK_CONNECT:String = "attackConnect";
		public static const ATTACK_HIT_SHIELD:String = "attackHitShield";
		public static const ATTACK_HIT_POWER_SHIELD:String = "attackHitPowerShield";
		public static const ATTACK_CONNECT_SHIELD:String = "attackConnectShield";
		public static const ATTACK_ENABLED:String = "attackEnabled";
		public static const ATTACK_CLANK:String = "attackClank";
		public static const ATTACK_COLLIDE:String = "attackCollide";
		public static const ATTACK4_HIT:String = "attackHit";
		public static const ATTACK4_CONNECT:String = "attackConnect";
		public static const ATTACK4_HIT_SHIELD:String = "attackHitShield";
		public static const ATTACK4_HIT_POWER_SHIELD:String = "attackHitPowerShield";
		public static const ATTACK4_CONNECT_SHIELD:String = "attackConnectShield";
		public static const ATTACK4_ENABLED:String = "attackEnabled";
		public static const ATTACK4_CLANK:String = "attackClank";
		public static const CHAR_ATTACK_COMPLETE:String = "charAttackComplete";
		public static const CHAR_ATTACK_CHANGED:String = "charAttackChanged";
		public static const CHAR_ATTACK4_COMPLETE:String = "charAttackComplete";
		public static const CHAR_ATTACK_CANCELLED:String = "charAttackCancelled";
		public static const CHAR_ROCKET_COMPLETE:String = "rocketComplete";
		public static const CHAR_COUNTER:String = "charCounter";
		public static const CHAR_ABSORB:String = "charAbsorb";
		public static const CHAR_GRABBED:String = "charGrabbed";
		public static const CHAR_GRAB:String = "charGrab";
		public static const CHAR_LEDGE_GRAB:String = "charLedgeGrab";
		public static const CHAR_HURT:String = "charHurt";
		public static const CHAR_WIND:String = "charWind";
		public static const CHAR_SELF_DESTRUCT:String = "charSelfDestruct";
		public static const CHAR_TRANSFORM:String = "charTransform";
		public static const CHAR_KO_DEATH:String = "charKODeath";
		public static const CHAR_KO_POINT:String = "charKOPoint";
		public static const CHAR_SHIELD_HIT:String = "charShieldHit";
		public static const CHAR_POWER_SHIELD_HIT:String = "charPowerShieldHit";
		public static const CHAR_LAND:String = "charLand";
		public static const CHAR_SIZE_CHANGE:String = "charSizeChange";
		public static const CHAR_METAL_CHANGE:String = "charMetalChange";
		public static const CHAR_DESTROYED:String = "charDestroyed";
		/** Old 0.9b name; engine dispatches charShieldHit. */
		public static const HIT_SHIELD:String = "charShieldHit";
		public static const DAMAGE_CHANGED:String = "damageChanged";
		public static const PROJ_X_DECAY_COMPLETE:String = "projXDecayComplete";
		public static const PROJ_DESTROYED:String = "projDestroyed";
		public static const PROJ_LATCHED:String = "projLatched";
		public static const PROJ_COLLIDE:String = "projCollide";
		public static const PROJ_COLLIDE_OWNER:String = "projCollideOwner";
		public static const PROJ_HURT:String = "projHurt";
		public static const ITEM_HURT:String = "itemHurt";
		public static const ITEM_TOUCH:String = "itemTouch";
		public static const ITEM_DESTROYED:String = "itemDestroyed";
		public static const ITEM_WIND:String = "itemWind";
		public static const ITEM_REDIRECT:String = "itemRedirect";
		public static const ITEM_PICKUP:String = "itemPickup";
		public static const ITEM_TOSSED:String = "itemTossed";
		public static const ENEMY_DESTROYED:String = "enemyDestroyed";
		public static const ENEMY_HURT:String = "enemyHurt";
		public static const ENEMY_WIND:String = "enemyWind";
		public static const TARGET_DESTROYED:String = "targetDestroyed";
		public static const TARGET_BROKEN:String = "targetBroken";
		public static const REVERSE:String = "reverse";
		public static const REVERSE_HIT:String = "reverseHit";
		/** Old names; engine dispatches reverse. */
		public static const CHAR_REVERSE:String = "reverse";
		public static const CHAR_REFLECT:String = "reverse";

		public function SSF2Event()
		{
			super();
		}
	}
}
