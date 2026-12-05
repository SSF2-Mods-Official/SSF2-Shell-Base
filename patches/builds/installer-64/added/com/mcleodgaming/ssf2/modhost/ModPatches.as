package com.mcleodgaming.ssf2.modhost
{
   public class ModPatches
   {
      
      public static const CALC_KNOCKBACK:String = "calcKnockback";
      
      public static const CALC_HIT_STUN:String = "calcHitStun";
      
      public static const CALC_SELF_HIT_STUN:String = "calcSelfHitStun";
      
      public static const CALC_GRAB_LENGTH:String = "calcGrabLength";
      
      public static const CALC_PUMMEL_TIME:String = "calcPummelTime";
      
      public static const CALC_DAMAGE_RATIO:String = "calcDamageRatio";
      
      public static const REPLACE_PALETTE_DEEP:String = "replacePaletteDeep";
      
      public static const COMBINE_PALETTE_BLOCKS:String = "combinePaletteBlocks";
      
      public static const RESOLVE_COSTUME_INDEX:String = "resolveCostumeIndex";
      
      public static const GET_TRANSFORM_COSTUME_PALETTE:String = "getTransformCostumePalette";
      
      public static const MERGE_COSTUME_LIST:String = "mergeCostumeList";
      
      public static const CSS_PREVIEW_PAINT:String = "cssPreviewPaint";
      
      public static const PLAY_EFFECT:String = "playEffect";
      
      public static const PLAY_MUSIC:String = "playMusic";
      
      public static const PLAY_SPECIFIC_SOUND:String = "playSpecificSound";
      
      public static const PLAY_PITCH_SHIFTED_EFFECT:String = "playPitchShiftedEffect";
      
      public static const UPDATE_PITCH_SHIFT:String = "updatePitchShift";
      
      public static const UPDATE_PITCH_SHIFT_VOLUME:String = "updatePitchShiftVolume";
      
      public static const STOP_PITCH_SHIFTED_EFFECT:String = "stopPitchShiftedEffect";
      
      public static const IS_PITCH_SHIFTED_EFFECT_PLAYING:String = "isPitchShiftedEffectPlaying";
      
      public static const PLAY_MUSIC_WITH_FADE_OUT:String = "playMusicWithFadeOut";
      
      public static const START_IMMEDIATE_FADE_OUT:String = "startImmediateFadeOut";
      
      public static const IS_MUSIC_FADING_OUT:String = "isMusicFadingOut";
      
      public static const RUMBLE_CONTROLLER:String = "rumbleController";
      
      public static const STOP_RUMBLE:String = "stopRumble";
      
      public static const SUPPORTS_RUMBLE:String = "supportsRumble";
      
      public static const IS_RUMBLE_ENABLED:String = "isRumbleEnabled";
      
      public static const STOP_TIME:String = "stopTime";
      
      public static const RESUME_TIME:String = "resumeTime";
      
      public static const APPLY_TIME_FREEZE:String = "applyTimeFreeze";
      
      public static const REMOVE_TIME_FREEZE:String = "removeTimeFreeze";
      
      public static const TRIGGER_MENU_RUMBLE:String = "triggerMenuRumble";
      
      public static const STOP_MENU_RUMBLE:String = "stopMenuRumble";
      
      public static const PALETTE_INIT:String = "palette.init";
      
      public static const PALETTE_GET_COSTUME:String = "palette.getCostume";
      
      public static const LEFTOVER_BASE_RECOLOR:String = "leftoverBaseRecolor";
      
      public static const PALETTE_IS_LINKED_FORM_PAIR:String = "palette.isLinkedFormPair";
      
      public static const PALETTE_IS_FORM_LINKED:String = "palette.isFormLinked";
      
      public static const PALETTE_SHOULD_COMBINE_FORM_PALETTE:String = "palette.shouldCombineFormPalette";
      
      public static const PALETTE_SHOULD_CARRY_COSTUME_ON_TRANSFORM:String = "palette.shouldCarryCostumeOnTransform";
      
      public static const PALETTE_IS_CUSTOM_COSTUME:String = "palette.isCustomCostume";
      
      public static const PALETTE_GET_FORM_PALETTE_TEMPLATE:String = "palette.getFormPaletteTemplate";
      
      public static const PALETTE_REMAP_COSTUME_ONTO_FORM_TEMPLATE:String = "palette.remapCostumeOntoFormTemplate";
      
      public static const PALETTE_GET_TRANSFORM_COSTUME_PALETTE:String = "palette.getTransformCostumePalette";
      
      public static const PALETTE_GET_MERGED_COSTUME_INDEX_BY_COLOR_VAULT_ID:String = "palette.getMergedCostumeIndexByColorVaultId";
      
      public static const PALETTE_FIND_MERGED_COSTUME_INDEX_BY_IDENTITY:String = "palette.findMergedCostumeIndexByIdentity";
      
      public static const PALETTE_IS_COSTUME_SLOT_IN_CYCLE:String = "palette.isCostumeSlotInCycle";
      
      public static const PALETTE_STEP_COSTUME_CYCLE:String = "palette.stepCostumeCycle";
      
      /** Random-character costume pool: stock + favorited catalog only. */
      public static const PALETTE_RANDOM_COSTUME_POOL:String = "palette.randomCostumePool";
      
      public static const PALETTE_SYNC_DURING_LOAD:String = "palette.syncDuringLoad";
      
      /** Hold preloader ~99 until roster select warm + CSS_LOAD_BAKE finish. */
      public static const CSS_LOAD_FINISH:String = "css.loadFinish";
      
      public static const PALETTE_GET_COLOR_VAULT_ID_FROM_COSTUME:String = "palette.getColorVaultIdFromCostume";
      
      public static const PALETTE_GET_SHARED_LINKED_FORM_BOTH_COSTUMES:String = "palette.getSharedLinkedFormBothCostumes";
      
      public static const PALETTE_GET_PRIVATE_LINKED_FORM_COSTUMES:String = "palette.getPrivateLinkedFormCostumes";
      
      public static const PALETTE_ENSURE_AUTO_FORM_LINKS:String = "palette.ensureAutoFormLinks";
      
      public static const PALETTE_ENSURE_CSS_NO_RECOLOR_SETTING_LOADED:String = "palette.ensureCssNoRecolorSettingLoaded";
      
      public static const PALETTE_CSS_SHOW_NO_RECOLOR_WHEN_NO_BASE:String = "palette.cssShowNoRecolorWhenNoBase";
      
      public static const PALETTE_HAS_CODED_BASE_COSTUME:String = "palette.hasCodedBaseCostume";
      
      public static const PALETTE_APPLY_RESOLVED_COSTUME_TO_SETTING:String = "palette.applyResolvedCostumeToSetting";
      
      public static const PALETTE_RESOLVE_PLAYER_SETTINGS_COSTUMES:String = "palette.resolvePlayerSettingsCostumes";
      
      public static const PALETTE_PRELOAD_ALL_COLOR_VAULT_COSTUMES:String = "palette.preloadAllColorVaultCostumes";
      
      public static const PALETTE_GET_CHARS_COMPATIBLE_WITH_COSTUMES:String = "palette.getCharsCompatibleWithCostumes";
      
      public static const PALETTE_GET_STOCK_ICON:String = "palette.getStockIcon";
      
      public static const PALETTE_SHOW_LOADING_SCREEN:String = "palette.showPaletteMakerLoadingScreen";
      
      public static const PALETTE_LOAD_COSTUME_FILE:String = "palette.loadCostumeFile";
      
      public static const PALETTE_CANCEL_FRESHNESS_CHECK:String = "palette.cancelPaletteMakerFreshnessCheck";
      
      public static const PALETTE_START_FRESHNESS_CHECK:String = "palette.startPaletteMakerFreshnessCheck";
      
      public static const PALETTE_START_PRELOAD:String = "palette.startPaletteMakerPreload";
      
      public static const PALETTE_INVALIDATE_CACHES_BATCH:String = "palette.invalidateCharacterCachesBatch";
      
      public static const PALETTE_CACHE_DEBUG_LOG:String = "palette.cacheDebugLog";
      
      public static const PALETTE_GET_BATCH_CACHE_PROMPT_ANSWERED:String = "palette.get_batchCachePromptAnswered";
      
      public static const PALETTE_SET_BATCH_CACHE_PROMPT_ANSWERED:String = "palette.set_batchCachePromptAnswered";
      
      public static const PALETTE_GET_USER_DECLINED_BATCH_CACHE:String = "palette.get_userDeclinedBatchCache";
      
      public static const PALETTE_SET_USER_DECLINED_BATCH_CACHE:String = "palette.set_userDeclinedBatchCache";
      
      public static const PALETTE_SET_WARM_DISCOVER_HANDLER:String = "palette.set_warmDiscoverHandler";
      
      public static const PALETTE_SET_WARM_UNIQUE_HANDLER:String = "palette.set_warmUniqueHandler";
      
      public static const PALETTE_SET_WARM_UNIQUE_INCREMENTAL_START_HANDLER:String = "palette.set_warmUniqueIncrementalStartHandler";
      
      public static const PALETTE_SET_WARM_UNIQUE_INCREMENTAL_STEP_HANDLER:String = "palette.set_warmUniqueIncrementalStepHandler";
      
      public static const PALETTE_MENU_CLASS:String = "palette.menuClass";
      
      public static const PALETTE_MENU_SET_CHARACTER:String = "palette.menu.setCharacter";
      
      public static const PALETTE_MENU_IS_SESSION_ACTIVE:String = "palette.menu.isSessionActive";
      
      public static const PALETTE_COSTUME_SELECTOR_CLASS:String = "palette.costumeSelectorClass";
      
      public static const PALETTE_DISCORD_RESOLVE_LARGE_IMAGE:String = "palette.discord.resolveLargeImage";
      
      public static const PALETTE_DISCORD_CLASS:String = "palette.discordClass";
      
      public static const API_SPAWN_ASSIST:String = "api.spawnAssist";
      
      public static const API_SPAWN_CHARACTER:String = "api.spawnCharacter";
      
      public static const API_SPAWN_ENEMY:String = "api.spawnEnemy";
      
      public static const APPLY_MENU_BACKGROUND:String = "applyMenuBackground";
      
      public static const APPLY_STAGE_TINT:String = "applyStageTint";
      
      public static const APPLY_STAGE_BG_TINT:String = "applyStageBgTint";
      
      public static const APPLY_BACKGROUND_STAGE:String = "applyBackgroundStage";
      
      public static const PERFORM_CHARACTER_SWAP:String = "performCharacterSwap";
      
      public static const RESERVE_JUMP2_AS_SWITCH:String = "reserveJump2AsSwitch";
      
      public static const PLAYER_SETTINGS_GET_EXT:String = "playerSettings.getExt";
      
      public static const PLAYER_SETTINGS_SET_EXT:String = "playerSettings.setExt";
      
      public static const SAVE_EXT_GET:String = "save.extGet";
      
      public static const SAVE_EXT_SET:String = "save.extSet";
      
      public static const CREATE_CHARACTER:String = "createCharacter";
      
      public static const ACCEPT_CHARACTER_GUID:String = "acceptCharacterGuid";
      
      public static const GET_LIBRARY_MC:String = "getLibraryMC";
      
      public static const LOAD_REAL_EXPANSION_UI:String = "loadRealExpansionUi";
      
      public static const EVENT_RESOLVE_ID:String = "event_expansions.resolveId";
      
      public static const EVENT_MODE_CLASS:String = "event_expansions.modeClass";
      
      public static const VECTOR_ICON:String = "expansion_loader.vectorIcon";
      
      public static const EXPANSION_RM:String = "expansion_loader.rm";
      
      public static const HITBOX_TEST_MENU:String = "debug_hitbox.menu";
      
      public function ModPatches()
      {
         super();
      }
   }
}
