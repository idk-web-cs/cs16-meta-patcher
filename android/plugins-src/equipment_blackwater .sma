/*==================================================================================
		----------------------------------------
		[CSO] Weapon: Blackwater T3
		----------------------------------------
		https://cso.fandom.com/wiki/Blackwater_T3

  		- Code Features:

		[1.0] - First release.
		|
		+———[1.1] - Optimized the code.
			|
			+———[1.2] - Improves & Fix.
				|
				+———[2.0] - + ReAPI.
		{CREDITS}

		└─> Batcoh (Phenix) — First base code.
		└─> Na'viK!ler — Weapon logics.
		└─> xUnicorn (YoshiokaHaruki) — I'm taken some functions from this author.
		└─> Sthreexty: ReAPI (Full ReWritten).	

		{SOCIAL}
		~ YOUTUBE: https://youtube.com/sthreexty ~
		~ DISCORD: https://discord.gg/KJnfR3u ~		(Free Plugins)

	        - Latest Update: 05.10.2026

==================================================================================*/

/* ~ [ Plugin Info ] ~ */
new const PluginName[ ] =					"[ZH] Equipment: Blackwater T3";
new const PluginVersion[ ] =					"2.0";
new const PluginAuthor[ ] =					"TRL-Community"; 

/* ~ [ Includes ] ~ */
#include <amxmodx>
#include <fakemeta_util>
#include <hamsandwich>
#include <xs>
#include <reapi>

// If you don't use ZombiePlague, just comment this line
// Native ZP 4.3 ditulis langsung supaya tidak butuh zombieplague.inc
#define _zombieplague_included
#define ZP_TEAM_HUMAN (1<<1)
#define ZP_PLUGIN_HANDLED 97
native zp_get_user_zombie(id)
native zp_register_extra_item(const name[], cost, teams)

/* ~ [ Extra-Items ] ~ */
#if defined _zombieplague_included
	new const ExtraItem_Name[ ] =				"Blackwater T3";
	const ExtraItem_Cost =					30;
#endif

/* ~ [ Weapon Settings ] ~ */
/**
 * The charges are regenerated constantly while the player owns the weapon,
 * even if it is not in his hands (NB! uses Ham_Player_PreThink)
 */
#define ENABLE_CHARGING_ALWAYS

/**
 * Spawn the harpoon projectile (the arrow entity with the trail model).
 * If disabled, the primary attack fires an instant shot,
 * without spawning any entity.
 */
#define ENABLE_ARROW_PROJECTILE

/**
 * Spawn the anchor slam effect entities (the ground fx).
 * If disabled, the slam damage + sound are applied instantly on impact,
 * without spawning any effect entity
 */
#define ENABLE_ANCHOR_EFFECTS

/**
 * Hide moneys hud?
 * If enabled, you'll not see your moneys.
 */
#define HIDE_CLIENT_MONEY

/* ~ [ Weapon Info ] ~ */
new const WeaponName[ ] =					"Blackwater T3";
new const WeaponNative[ ] =					"give_user_blackwater";
new const WeaponAmmoName[ ] =					"ammo_blackwater";

const WeaponSlot =						5;
const WeaponPosition =						5;
const WeaponWeight =						1;
const WeaponAmmoIndexPrimary =					25;
const WeaponAmmoIndexSecondary =				26;

/**
 * The client (Weapon Bar) renders the 5'th slot ONLY for the real C4 identity
 * (CSW_C4 = 6). Any other base id (WeaponReference) falls back to the default slot of
 * the base weapon (KEY 1) no matter what the WeaponList slot byte says.
 * The server keeps the 'WeaponReference' entity, but every message
 * towards the client (WeapPickup, CurWeapon, WeaponList) carries the C4 id.
 */
const WeaponClientId =						6; // CSW_C4

const WeaponUnicalIndex =					512903;
new const WeaponCommand[ ] = 					"say /bwt3";
new const WeaponReference[ ] =					"weapon_ump45";
new const WeaponListDir[ ] =					"zh_blackwater3";
new const WeaponAnimation[ ] =					"grenade";

new const WeaponModelView[ ] =					"models/zHero/Weapons/v_blackwater3.mdl";
new const WeaponModelPlayer[ ] =				"models/zHero/Weapons/p_blackwater3.mdl";
new const WeaponModelTrailA[ ] =				"models/zHero/Others/ef_blackwater_ShtA_Trail.mdl";
new const WeaponModelAnchorFx[ ] =				"models/zHero/Others/ef_blackwater_trail.mdl";
new const WeaponModelRangeB[ ] =				"models/zHero/Others/ef_blackwater_ShtB_Range.mdl";
new const WeaponModelTrailB[ ] =				"models/zHero/Others/ef_blackwater_ShtB_Trail1.mdl";
new const WeaponModelHitB[ ] =					"models/zHero/Others/ef_blackwater_ShtB_Trail1H.mdl";
new const WeaponModelShipC[ ] =					"models/zHero/Others/ef_blackwater_ShtCx43_Trail1.mdl";

new const WeaponSpriteHitA[ ] =					"sprites/zhero/ef_blackwater_ShtA_Hit.spr";
new const WeaponSpriteHitC[ ] =					"sprites/zhero/ef_blackwater_ShtC_Hit1.spr";
new const WeaponSpriteHudFile[ ] =				"sprites/zhero/blackwaterhud.spr";

new const WeaponSounds[ ][ ] = {
	"weapons/blackwater_draw.wav", 				// Sound_Draw
	"weapons/blackwater_idle.wav", 				// Sound_Idle
	"weapons/blackwater-1.wav", 				// Sound_Fire
	"weapons/blackwater-1_exp1.wav", 			// Sound_Exp1
	"weapons/blackwater-1_exp2.wav"				// Sound_Exp2
};

/* ~ [ Entity: Blackwater ] ~ */
new const EntityReference[ ] =					"info_target";
new const EntityArrowClassName[ ] =				"ent_blackwater_arrow";
new const EntityAnchorFxClassName[ ] =				"ent_blackwater_effect";
new const EntityRangeClassName[ ] =				"ent_blackwater_range";
new const EntityBallClassName[ ] =				"ent_blackwater_ball";
new const EntityBallHitClassName[ ] =				"ent_blackwater_ballhit";
new const EntityCtrlClassName[ ] =				"ent_blackwater_ctrl";
new const EntityShipClassName[ ] =				"ent_blackwater_ship";

enum
{
	Tag_None = 0,
	Tag_Arrow,
	Tag_Ship,
	Tag_RangeZone,
	Tag_BarrageBall,
	Tag_BallHit,
	Tag_BarrageCtrl,
	Tag_AnchorFx
};

enum
{
	TaskId_FirePrimary = 1100,
	TaskId_TriggerBarrage = 2200
};

/* ~ [ Timings ] ~ */
const Float: WeaponAnim_Draw_Time =				1.0;
const Float: WeaponAnim_Idle_Time =				5.0;

const Float: DelayBaseFireA =					0.25;
const Float: DelayMinFireA =					0.11;
const Float: TimeAModeTotal =					1.0;

const Float: DelayFireB =					0.35;
const Float: CooldownBMode =					6.0;
const Float: CooldownCMode =					10.0;

/* ~ [ Primary: Harpoon ] ~ */
const Float: SpeedArrow =					2400.0;
const Float: DamageArrow =					420.0;
const Float: KnockBackArrow =					80.0;

/* ~ [ Primary: Anchor Slam ] ~ */
const Float: DamageAnchor =					1650.0;
const Float: RadiusAnchor =					320.0;
const Float: KnockBackAnchor =					260.0;
const Float: KnockBackAnchorUp =				140.0;

const Float: AnchorFxInterval =					0.065;
const AnchorFxMaxSkins =					14;
const AnchorFxSlamSkin =					7;

/* ~ [ Secondary: Barrage ] ~ */
const Float: RadiusBarrage =					340.0;
const Float: RadiusBarrageSafe =				40.0;
const Float: SpeedBarrageBall =					1800.0;
const Float: DamageBarrageBall =				550.0;
const Float: RadiusBarrageBall =				210.0;
const Float: KnockBackBarrage =					220.0;
const Float: TimeBallHoldGround =				1.0;
const MaxBarrageBalls =						30;

/* ~ [ Special: Ghost Galleon ] ~ */
const Float: SpeedShip =					1300.0;
const Float: RadiusShip =					240.0;
const Float: DamageShipTick =					350.0;
const Float: DamageShipExp =					1450.0;
const Float: KnockBackShip =					480.0;
const Float: KnockBackShipUp =					220.0;
const Float: LifeTimeShip =					2.4;

/* ~ [ Ammo ] ~ */
const WeaponMaxAmmoPrimary =					2;
const WeaponMaxAmmoSecondary =					3;

const Float: WeaponRechargePrimary =				4.0;
const Float: WeaponRechargeSecondary =				7.5;
const Float: WeaponHitChargeCut =				0.6;

/* ~ [ Weapon Animations ] ~ */
enum
{
	WeaponAnim_Idle = 0,
	WeaponAnim_Draw,
	WeaponAnim_AModeStart,
	WeaponAnim_AModeLoop,
	WeaponAnim_AModeEnd,
	WeaponAnim_BMode,
	WeaponAnim_CMode
};

enum
{
	RangeAnim_Start = 0,
	RangeAnim_Loop,
	RangeAnim_End
};

enum
{
	Sound_Draw = 0,
	Sound_Idle,
	Sound_Fire,
	Sound_Exp1,
	Sound_Exp2
};

/* ~ [ Weapon State ] ~ */
enum ( <<= 1 )
{
	WeaponState_BarrageActive = 1
};

#define WEAPON_NOCLIP						-1

/* ~ [ Params ] ~ */
#if defined _zombieplague_included && defined ExtraItem_Name
	new gl_iItemId;
#endif
new gl_iMaxPlayers;

enum
{
	ModelIndex_ExpHitA,
	ModelIndex_ExpHitC,

	ModelIndex_List
};
new gl_iszModelIndex[ ModelIndex_List ];

/* ~ [ Macroses ] ~ */
#if AMXX_VERSION_NUM <= 182
	#define write_coord_f(%0)				engfunc( EngFunc_WriteCoord, %0 )
	stock message_begin_f( const iDest, const iMsgType, const Float: vecOrigin[ 3 ] = { 0.0, 0.0, 0.0 }, const pReceiver = 0 )
		engfunc( EngFunc_MessageBegin, iDest, iMsgType, vecOrigin, pReceiver );
#endif

#if defined HIDE_CLIENT_MONEY && !defined HIDEHUD_MONEY
	#define HIDEHUD_MONEY					(1 << 5)
#endif

#if !defined Vector3
	#define Vector3(%0)					Float: %0[ 3 ]
#endif

#define BIT_ADD(%0,%1)						( %0 |= %1 )
#define BIT_SUB(%0,%1)						( %0 &= ~%1 )
#define BIT_VALID(%0,%1)					( %0 & %1 )
#define BIT_CLEAR(%0)						( %0 = 0 )

#define IsCustomWeapon(%0,%1)					bool: ( get_entvar( %0, var_impulse ) == %1 )

#define GetWeaponAmmo(%0,%1)					get_member( %0, m_rgAmmo, %1 )
#define GetWeaponAmmoType(%0)					get_member( %0, m_Weapon_iPrimaryAmmoType )
#define SetWeaponAmmo(%0,%1,%2)					set_member( %0, m_rgAmmo, %1, %2 )
#define GetWeaponState(%0)					get_member( %0, m_Weapon_iWeaponState )
#define SetWeaponState(%0,%1)					set_member( %0, m_Weapon_iWeaponState, %1 )
#define GetWeaponClip(%0)					get_member( %0, m_Weapon_iClip)
#define SetWeaponClip(%0,%1)					set_member( %0, m_Weapon_iClip, %1 )

#define m_Weapon_iComboShots					m_Weapon_iGlock18ShotsFired // Int
#define m_Weapon_flLastShot					m_Weapon_flDecreaseShotsFired // Float
#define m_Weapon_flRampageTime					m_Weapon_flNextReload // Float
#define m_Weapon_iReloadHeld					m_Weapon_iShotsFired // Int: R was held on the previous frame

#define var_next_charge_a					var_fuser1 // pWeapon: Primary recharge time
#define var_next_charge_b					var_fuser2 // pWeapon: Secondary recharge time

/* ~ [ AMX Mod X ] ~ */
public plugin_precache( )
{
	/* -> Precache Models <- */
	engfunc( EngFunc_PrecacheModel, WeaponModelView );
	engfunc( EngFunc_PrecacheModel, WeaponModelPlayer );
	engfunc( EngFunc_PrecacheModel, WeaponModelTrailA );
	engfunc( EngFunc_PrecacheModel, WeaponModelAnchorFx );
	engfunc( EngFunc_PrecacheModel, WeaponModelRangeB );
	engfunc( EngFunc_PrecacheModel, WeaponModelTrailB );
	engfunc( EngFunc_PrecacheModel, WeaponModelHitB );
	engfunc( EngFunc_PrecacheModel, WeaponModelShipC );

	/* -> Precache Sounds <- */
	for ( new i = 0; i < sizeof WeaponSounds; i++ )
		engfunc( EngFunc_PrecacheSound, WeaponSounds[ i ] );

	/* -> Precache Generic <- */
	engfunc( EngFunc_PrecacheGeneric, WeaponSpriteHudFile );
	UTIL_PrecacheWeaponList( WeaponListDir );
	UTIL_PrecacheSoundsFromModel( WeaponModelView );

	/* -> Hook Weapon <- */
	register_clcmd( WeaponListDir, "ClientCommand__HookWeapon" );

	/* -> Model Index <- */
	gl_iszModelIndex[ ModelIndex_ExpHitA ] = engfunc( EngFunc_PrecacheModel, WeaponSpriteHitA );
	gl_iszModelIndex[ ModelIndex_ExpHitC ] = engfunc( EngFunc_PrecacheModel, WeaponSpriteHitC );
}

public plugin_init( )
{
	/* -> Plugin <- */
	register_plugin( PluginName, PluginVersion, PluginAuthor );

	/* -> Fakemeta <- */
	register_forward( FM_UpdateClientData, "FM_Hook_UpdateClientData_Post", true );

	/* -> ReGameDLL <- */
	RegisterHookChain( RG_CSGameRules_CleanUpMap, "RG_CSGameRules_CleanUpMap_Post", true );
	RegisterHookChain( RG_CBasePlayerWeapon_DefaultDeploy, "RG_Weapon_DefaultDeploy_Post", true );

	/* -> HamSandwich: Weapon <- */
	RegisterHam( Ham_Spawn, WeaponReference, "Ham_Weapon_Spawn_Post", true );
	RegisterHam( Ham_Item_ItemSlot, WeaponReference, "Ham_Weapon_ItemSlot_Pre", true );
	RegisterHam( Ham_CS_Item_CanDrop, WeaponReference, "Ham_Weapon_CanDrop_Pre", true );
	RegisterHam( Ham_Weapon_Reload, WeaponReference, "Ham_Weapon_Reload_Pre", false );
	RegisterHam( Ham_Item_Deploy, WeaponReference, "Ham_Weapon_Deploy_Post", true );
	RegisterHam( Ham_Item_Holster, WeaponReference, "Ham_Weapon_Holster_Post", true );
	RegisterHam( Ham_Item_AddToPlayer, WeaponReference, "Ham_Weapon_AddToPlayer_Post", true );
	RegisterHam( Ham_Item_PostFrame, WeaponReference, "Ham_Weapon_PostFrame_Pre", false );
	RegisterHam( Ham_Weapon_WeaponIdle, WeaponReference, "Ham_Weapon_WeaponIdle_Pre", false );
	RegisterHam( Ham_Weapon_PrimaryAttack, WeaponReference, "Ham_Weapon_PrimaryAttack_Pre", false );
	RegisterHam( Ham_Weapon_SecondaryAttack, WeaponReference, "Ham_Weapon_SecondaryAttack_Pre", false );

#if defined ENABLE_CHARGING_ALWAYS
	/* -> HamSandwich: Player (The charges regenerate even when the weapon is not in hands) <- */
	RegisterHam( Ham_Player_PreThink, "player", "Ham_Player_PreThink_Post", true );
#endif
	/* -> Register on Extra-Items <- */
	#if defined _zombieplague_included && defined ExtraItem_Name
		gl_iItemId = zp_register_extra_item( ExtraItem_Name, ExtraItem_Cost, ZP_TEAM_HUMAN );
	#endif

	/* -> Other <- */
	gl_iMaxPlayers = get_member_game( m_nMaxPlayers );

	/* -> Client Command -> */
	register_clcmd( WeaponCommand, "Command_GiveWeapon" );
	register_clcmd( "say /bwammo", "Command_AmmoDebug" );	// Only for check things.
}

#if AMXX_VERSION_NUM < 183
	public client_disconnect( pPlayer )
#else
	public client_disconnected( pPlayer )
#endif
{
	// ~ Remove entities
	CPlayer__DeleteOwnerEntities( pPlayer, true );
}

/* ~ [ Natives ] ~ */
public plugin_natives( ) {
	register_native( WeaponNative, "native_give_user_weapon" );
}

public bool: native_give_user_weapon( const iPlugin, const iParams )
{
	enum { arg_player = 1 };

	new pPlayer = get_param( arg_player );
	if ( !is_user_connected( pPlayer ) )
	{
		log_error( AMX_ERR_NATIVE, "Invalid Player (%i)", pPlayer );
		return false;
	}

	return CPlayer__GiveWeapon( pPlayer, WeaponReference, WeaponUnicalIndex );
}

/* ~ [ Diagnostic ] ~ */
public Command_AmmoDebug( const pPlayer )
{
	if ( !is_user_connected( pPlayer ) )
		return PLUGIN_HANDLED;

	new pItem = UTIL_GetItemByName( pPlayer, WeaponReference );

	server_print( "==== BLACKWATER ITEM DEBUG (player %i) ====", pPlayer );
	server_print( "Item (%s): %i", WeaponReference, pItem );
	server_print( "m_rgAmmo[%i] (Primary):   %i", WeaponAmmoIndexPrimary, GetWeaponAmmo( pPlayer, WeaponAmmoIndexPrimary ) );
	server_print( "m_rgAmmo[%i] (Secondary): %i", WeaponAmmoIndexSecondary, GetWeaponAmmo( pPlayer, WeaponAmmoIndexSecondary ) );

	if ( pItem > 0 )
	{
		new szName[ MAX_NAME_LENGTH ];
		rg_get_iteminfo( pItem, ItemInfo_pszName, szName, charsmax( szName ) );

		server_print( "Item id: %i | Impulse: %i", get_member( pItem, m_iId ), get_entvar( pItem, var_impulse ) );
		server_print( "ItemInfo: Name '%s' | ID %i | Max1 %i | Max2 %i | Slot %i | Pos %i | Flags %i",
			szName,
			rg_get_iteminfo( pItem, ItemInfo_iId ),
			rg_get_iteminfo( pItem, ItemInfo_iMaxAmmo1 ),
			rg_get_iteminfo( pItem, ItemInfo_iMaxAmmo2 ),
			rg_get_iteminfo( pItem, ItemInfo_iSlot ),
			rg_get_iteminfo( pItem, ItemInfo_iPosition ),
			rg_get_iteminfo( pItem, ItemInfo_iFlags ) );
		server_print( "Item ammo types: Primary %i | Secondary %i",
			get_member( pItem, m_Weapon_iPrimaryAmmoType ),
			get_member( pItem, m_Weapon_iSecondaryAmmoType ) );
	}
	else
	{
		server_print( "Blackwater: ITEM is NOT in your inventory!" );
	}

	client_print( pPlayer, print_center, "Check the server console (values are server-side)" );
	return PLUGIN_HANDLED;
}

/* ~ [ Other ] ~ */
public Command_GiveWeapon( const pPlayer )
{
	if ( !is_user_alive( pPlayer ) )
		return PLUGIN_HANDLED;

	#if defined _zombieplague_included
		if ( zp_get_user_zombie( pPlayer ) )
			return PLUGIN_HANDLED;
	#endif

	CPlayer__GiveWeapon( pPlayer, WeaponReference, WeaponUnicalIndex );
	return PLUGIN_HANDLED;
}

public bool: CPlayer__GiveWeapon( const pPlayer, const szWeaponReference[ ], const iWeaponUId )
{
	if ( !is_user_alive( pPlayer ) )
		return false;

	new pItem = UTIL_GetItemByName( pPlayer, szWeaponReference );
	if ( !is_nullent( pItem ) && IsCustomWeapon( pItem, iWeaponUId ) )
	{
		client_print( pPlayer, print_center, "You already have ** %s **", WeaponName );
		return false;
	}

	// The 5'th slot must be free?
	if ( !is_nullent( get_member( pPlayer, m_rgpPlayerItems, C4_SLOT ) ) )
	{
		client_print( pPlayer, print_center, "You already have a weapon in the 5'th slot!" );
		return false;
	}

	// GT_APPEND: adds the weapon without removing others
	// GT_REPLACE: would "steal" the primary slot..

	pItem = rg_give_custom_item( pPlayer, szWeaponReference, GT_APPEND, iWeaponUId );
	if ( is_nullent( pItem ) || !IsCustomWeapon( pItem, iWeaponUId ) )
		return false;

	// ~ Remove entities
	CPlayer__DeleteOwnerEntities( pPlayer, true );

	// ~ Re-assert the charges on the next frame: ReGameDLL adds its own
	// pickup ammo (+1, clamped to 1) for exhaustible items AFTER AddToPlayer.
	RequestFrame( "RequestFrame__InitCharges", pPlayer );

	return true;
}

public RequestFrame__InitCharges( const pPlayer )
{
	if ( !is_user_alive( pPlayer ) )
		return;

	static pItem; pItem = UTIL_GetCustomWeapon( pPlayer );
	if ( is_nullent( pItem ) || !IsCustomWeapon( pItem, WeaponUnicalIndex ) )
		return;

	SetWeaponAmmo( pPlayer, WeaponMaxAmmoPrimary, WeaponAmmoIndexPrimary );
	SetWeaponAmmo( pPlayer, WeaponMaxAmmoSecondary, WeaponAmmoIndexSecondary );

	static Float: flGameTime; flGameTime = get_gametime( );
	set_entvar( pItem, var_next_charge_a, flGameTime + WeaponRechargePrimary );
	set_entvar( pItem, var_next_charge_b, flGameTime + WeaponRechargeSecondary );
}

#if defined WeaponListDir
	public ClientCommand__HookWeapon( const pPlayer )
	{
		engclient_cmd( pPlayer, WeaponReference );
		return PLUGIN_HANDLED;
	}
#endif

#if defined _zombieplague_included
	/* ~ [ Zombie Plague ] ~ */
	#if defined ExtraItem_Name
		public zp_extra_item_selected( pPlayer, iItemId )
		{
			if ( iItemId != gl_iItemId ) 
				return PLUGIN_HANDLED;

			return CPlayer__GiveWeapon( pPlayer, WeaponReference, WeaponUnicalIndex ) ? PLUGIN_CONTINUE : ZP_PLUGIN_HANDLED;
		}
	#endif

	public zp_user_infected_pre( pPlayer )
	{
		if ( !is_user_connected( pPlayer ) )
			return;

		// ~ Remove entities
		CPlayer__DeleteOwnerEntities( pPlayer, true );

		static pItem; pItem = UTIL_GetItemByName( pPlayer, WeaponReference );
		if ( is_nullent( pItem ) || !IsCustomWeapon( pItem, WeaponUnicalIndex ) )
		return;

		// ~ Make it a regular again (the mod will strip it)
		set_entvar( pItem, var_impulse, 0 );

		UTIL_StripWeaponByIndex( pPlayer, pItem );
	}	
#endif

/* ~ [ Fakemeta ] ~ */
public FM_Hook_UpdateClientData_Post( const pPlayer, const iSendWeapons, const CD_Handle )
{
	if ( !is_user_alive( pPlayer ) )
		return;

	static pItem; pItem = get_member( pPlayer, m_pActiveItem );
	if ( is_nullent( pItem ) || !IsCustomWeapon( pItem, WeaponUnicalIndex ) )
		return;

	set_cd( CD_Handle, CD_flNextAttack, get_gametime( ) + 0.001 );
}

/* ~ [ ReGameDLL ] ~ */
public RG_CSGameRules_CleanUpMap_Post( ) CBlackwater__DestroyAllEntities( );

public RG_Weapon_DefaultDeploy_Post( const pItem )
{
	if ( !IsCustomWeapon( pItem, WeaponUnicalIndex ) )
		return;

	static pPlayer; pPlayer = get_member( pItem, m_pPlayer );

	set_entvar( pPlayer, var_viewmodel, WeaponModelView );
	set_entvar( pPlayer, var_weaponmodel, WeaponModelPlayer );

}

/* ~ [ HamSandwich: Weapon ] ~ */
public Ham_Weapon_CanDrop_Pre( const pItem )
{
	if ( !IsCustomWeapon( pItem, WeaponUnicalIndex ) )
	return HAM_IGNORED;

	SetHamReturnInteger( false );
	return HAM_OVERRIDE;
}

public Ham_Weapon_ItemSlot_Pre( const pItem )
{
	if ( !IsCustomWeapon( pItem, WeaponUnicalIndex ) )
		return HAM_IGNORED;

	SetHamReturnInteger( WeaponSlot );
	return HAM_OVERRIDE;
}

/* -> Block the defaut 'WeaponReference' reload  <- */
public Ham_Weapon_Reload_Pre( const pItem ) {
	return IsCustomWeapon( pItem, WeaponUnicalIndex ) ? HAM_SUPERCEDE : HAM_IGNORED;
}

public Ham_Weapon_Spawn_Post( const pItem )
{
	if ( !IsCustomWeapon( pItem, WeaponUnicalIndex ) )
		return;

	SetWeaponState( pItem, 0 );

	// Clip: disable it (the charges are the "ammo")
	SetWeaponClip( pItem, WEAPON_NOCLIP );

	// ~ Secondary attack: enable it for the Barrage (RMB)
	set_member( pItem, m_Weapon_bHasSecondaryAttack, true );

	// ~ Ammo Index
	set_member( pItem, m_Weapon_iPrimaryAmmoType, WeaponAmmoIndexPrimary );
	set_member( pItem, m_Weapon_iSecondaryAmmoType, WeaponAmmoIndexSecondary );

	// ~ Client identity: present the weapon to the CLIENT as the C4 (id 6),
	// so the weapon bar renders it on the 5'th slot (see WeaponClientId)
	set_member( pItem, m_iId, WeaponClientId );
	rg_set_iteminfo( pItem, ItemInfo_iId, WeaponClientId );

	set_member( pItem, m_Weapon_iComboShots, 0 );
	set_member( pItem, m_Weapon_flLastShot, 0.0 );
	set_member( pItem, m_Weapon_flRampageTime, 0.0 );

#if defined WeaponListDir
	rg_set_iteminfo( pItem, ItemInfo_pszName, WeaponListDir );
#endif
	rg_set_iteminfo( pItem, ItemInfo_pszAmmo1, WeaponAmmoName );
	rg_set_iteminfo( pItem, ItemInfo_iMaxAmmo1, WeaponMaxAmmoPrimary );
	rg_set_iteminfo( pItem, ItemInfo_iMaxAmmo2, WeaponMaxAmmoSecondary );
	rg_set_iteminfo( pItem, ItemInfo_iSlot, WeaponSlot - 1 );
	rg_set_iteminfo( pItem, ItemInfo_iPosition, WeaponPosition );
	rg_set_iteminfo( pItem, ItemInfo_iWeight, WeaponWeight );
}

public Ham_Weapon_Deploy_Post( const pItem )
{
	if ( !IsCustomWeapon( pItem, WeaponUnicalIndex ) )
		return;

	static pPlayer; pPlayer = get_member( pItem, m_pPlayer );

	#if defined _zombieplague_included
		if (zp_get_user_zombie( pPlayer ) )
			return;
	#endif

	set_entvar( pPlayer, var_viewmodel, WeaponModelView );
	set_entvar( pPlayer, var_weaponmodel, WeaponModelPlayer );

	// ~ Reset the cyclic fire rate
	set_member( pItem, m_Weapon_iComboShots, 0 );
	set_member( pItem, m_Weapon_flLastShot, 0.0 );

	UTIL_SendWeaponAnim( MSG_ONE, pPlayer, pItem, WeaponAnim_Draw );
	rh_emit_sound2( pPlayer, 0, CHAN_WEAPON, WeaponSounds[ Sound_Draw ], VOL_NORM, ATTN_NORM, 0, PITCH_NORM );

	set_member( pPlayer, m_flNextAttack, WeaponAnim_Draw_Time );
	set_member( pItem, m_Weapon_flTimeWeaponIdle, WeaponAnim_Draw_Time );
	set_member( pPlayer, m_szAnimExtention, WeaponAnimation );

#if defined HIDE_CLIENT_MONEY
		UTIL_SetPlayerHideHUD( pPlayer, HIDEHUD_MONEY );
	#endif

	UTIL_WeaponList( MSG_ONE, pPlayer, pItem );
}

public Ham_Weapon_Holster_Post( const pItem )
{
	if ( !IsCustomWeapon( pItem, WeaponUnicalIndex ) )
		return;

	static pPlayer; pPlayer = get_member( pItem, m_pPlayer );

	SetWeaponState( pItem, 0 );

	#if defined HIDE_CLIENT_MONEY
		UTIL_SetPlayerHideHUD( pPlayer, 0 );
	#endif

	remove_task( pPlayer + TaskId_FirePrimary );
	remove_task( pPlayer + TaskId_TriggerBarrage );
}

public Ham_Weapon_AddToPlayer_Post( const pItem, const pPlayer )
{
	if ( !IsCustomWeapon( pItem, WeaponUnicalIndex ) )
		return;

	if ( !is_user_alive( pPlayer ) )
		return;

	if ( get_entvar( pItem, var_owner ) <= 0 )
	{
		SetWeaponClip( pItem, WEAPON_NOCLIP );
		set_member( pItem, m_Weapon_iPrimaryAmmoType, WeaponAmmoIndexPrimary );
		set_member( pItem, m_Weapon_iSecondaryAmmoType, WeaponAmmoIndexSecondary );

		// ~ Secondary attack: enable it for the Barrage (RMB)
		set_member( pItem, m_Weapon_bHasSecondaryAttack, true );

		SetWeaponAmmo( pPlayer, WeaponMaxAmmoPrimary, WeaponAmmoIndexPrimary );
		SetWeaponAmmo( pPlayer, WeaponMaxAmmoSecondary, WeaponAmmoIndexSecondary );

		static Float: flGameTime; flGameTime = get_gametime( );
		set_entvar( pItem, var_next_charge_a, flGameTime + WeaponRechargePrimary );
		set_entvar( pItem, var_next_charge_b, flGameTime + WeaponRechargeSecondary );
	}

	// ~ All values from ItemInfo (name, ammo, slot 5, id C4)
	UTIL_WeaponList( MSG_ONE, pPlayer, pItem );
}

public Ham_Weapon_PostFrame_Pre( const pItem )
{
	if ( !IsCustomWeapon( pItem, WeaponUnicalIndex ) )
		return HAM_IGNORED;

	static pPlayer; pPlayer = get_member( pItem, m_pPlayer );

	#if defined _zombieplague_included
		if (zp_get_user_zombie( pPlayer ))
			return HAM_IGNORED;
	#endif

	// ~ Special Skill: Ghost Galleon (Reload Key)
	static bool: bReloadHeld;
	bReloadHeld = bool: ( get_entvar( pPlayer, var_button ) & IN_RELOAD );

	if ( bReloadHeld && !bool: get_member( pItem, m_Weapon_iReloadHeld ) )
	{
		static Float: flGameTime; flGameTime = get_gametime( );

		if ( flGameTime >= Float: get_member( pItem, m_Weapon_flRampageTime ) )
		{
			CWeapon__RampageSkill( pPlayer, pItem );
			set_member( pItem, m_Weapon_flRampageTime, flGameTime + CooldownCMode );
		}
	}

	set_member( pItem, m_Weapon_iReloadHeld, bReloadHeld ? 1 : 0 );

	return HAM_IGNORED;
}

public Ham_Weapon_WeaponIdle_Pre( const pItem )
{
	if ( !IsCustomWeapon( pItem, WeaponUnicalIndex ) )
		return HAM_IGNORED;

	if ( Float: get_member( pItem, m_Weapon_flTimeWeaponIdle ) > 0.0 )
		return HAM_IGNORED;

	static pPlayer; pPlayer = get_member( pItem, m_pPlayer );

	#if defined _zombieplague_included
		if (zp_get_user_zombie( pPlayer ) )
			return HAM_IGNORED;
	#endif

	UTIL_SendWeaponAnim( MSG_ONE, pPlayer, pItem, WeaponAnim_Idle );
	rh_emit_sound2( pPlayer, 0, CHAN_STATIC, WeaponSounds[ Sound_Idle ], 0.7, ATTN_NORM, 0, PITCH_NORM );

	set_member( pItem, m_Weapon_flTimeWeaponIdle, WeaponAnim_Idle_Time );
	return HAM_SUPERCEDE;
}

public Ham_Weapon_PrimaryAttack_Pre( const pItem )
{
	if ( !IsCustomWeapon( pItem, WeaponUnicalIndex ) )
		return HAM_IGNORED;

	static pPlayer; pPlayer = get_member( pItem, m_pPlayer );

	#if defined _zombieplague_included
		if (zp_get_user_zombie( pPlayer ) )
			return HAM_IGNORED;
	#endif

	if ( GetWeaponAmmo( pPlayer, WeaponAmmoIndexPrimary ) <= 0 )
		return HAM_SUPERCEDE;

	static Float: flGameTime; flGameTime = get_gametime( );

	// ~ Cyclic fire rate: the faster you shoot, the faster it fires
	new iComboShots;
	if ( flGameTime - Float: get_member( pItem, m_Weapon_flLastShot ) <= 0.45 )
		iComboShots = get_member( pItem, m_Weapon_iComboShots ) + 1;

	set_member( pItem, m_Weapon_iComboShots, iComboShots );
	set_member( pItem, m_Weapon_flLastShot, flGameTime );

	static Float: flDelay;
	if ( BIT_VALID( GetWeaponState( pItem ), WeaponState_BarrageActive ) )
		flDelay = DelayMinFireA;
	else flDelay = floatmax( DelayMinFireA, DelayBaseFireA - ( float( iComboShots ) * 0.035 ) );

	UTIL_SendWeaponAnim( MSG_ONE, pPlayer, pItem, WeaponAnim_AModeStart );

	remove_task( pPlayer + TaskId_FirePrimary );
	set_task( flDelay * 0.5, "Task_FireArrow", pPlayer + TaskId_FirePrimary );

	set_member( pPlayer, m_flNextAttack, flDelay );
	set_member( pItem, m_Weapon_flNextPrimaryAttack, flDelay );
	set_member( pItem, m_Weapon_flNextSecondaryAttack, flDelay );
	set_member( pItem, m_Weapon_flTimeWeaponIdle, TimeAModeTotal );

	return HAM_SUPERCEDE;
}

public Task_FireArrow( const iTask )
{
	new pPlayer = iTask - TaskId_FirePrimary;
	if ( !is_user_alive( pPlayer ) )
		return;

	#if defined _zombieplague_included
		if ( zp_get_user_zombie( pPlayer ) )
			return;
	#endif

	static pItem; pItem = UTIL_GetItemByName( pPlayer, WeaponReference );
	if ( is_nullent( pItem ) || !IsCustomWeapon( pItem, WeaponUnicalIndex ) )
		return;

	static iAmmo; iAmmo = GetWeaponAmmo( pPlayer, WeaponAmmoIndexPrimary );
	if ( iAmmo <= 0 )
		return;

	SetWeaponAmmo( pPlayer, iAmmo - 1, WeaponAmmoIndexPrimary );
	set_entvar( pItem, var_next_charge_a, get_gametime( ) + WeaponRechargePrimary );

	UTIL_SendWeaponAnim( MSG_ONE, pPlayer, pItem, WeaponAnim_AModeEnd );
	rh_emit_sound2( pPlayer, 0, CHAN_WEAPON, WeaponSounds[ Sound_Fire ], VOL_NORM, ATTN_NORM, 0, PITCH_NORM );

#if defined ENABLE_ARROW_PROJECTILE
	CBlackwaterArrow__Spawn( pPlayer, pItem );
#else
	CBlackwaterArrow__InstantShot( pPlayer, pItem );
#endif
}

public Ham_Weapon_SecondaryAttack_Pre( const pItem )
{
	if ( !IsCustomWeapon( pItem, WeaponUnicalIndex ) )
		return HAM_IGNORED;

	static pPlayer; pPlayer = get_member( pItem, m_pPlayer );

	#if defined _zombieplague_included
		if ( zp_get_user_zombie( pPlayer ) )
			return HAM_IGNORED;
	#endif

	if ( GetWeaponAmmo( pPlayer, WeaponAmmoIndexSecondary ) <= 0 )
		return HAM_SUPERCEDE;

	UTIL_SendWeaponAnim( MSG_ONE, pPlayer, pItem, WeaponAnim_BMode );
	rh_emit_sound2( pPlayer, 0, CHAN_WEAPON, WeaponSounds[ Sound_Draw ], VOL_NORM, ATTN_NORM, 0, PITCH_NORM );

	remove_task( pPlayer + TaskId_TriggerBarrage );
	set_task( DelayFireB, "Task_TriggerBarrage", pPlayer + TaskId_TriggerBarrage );

	set_member( pPlayer, m_flNextAttack, CooldownBMode );
	set_member( pItem, m_Weapon_flNextPrimaryAttack, CooldownBMode );
	set_member( pItem, m_Weapon_flNextSecondaryAttack, CooldownBMode );
	set_member( pItem, m_Weapon_flTimeWeaponIdle, CooldownBMode );

	return HAM_SUPERCEDE;
}

public Task_TriggerBarrage( const iTask )
{
	new pPlayer = iTask - TaskId_TriggerBarrage;
	if ( !is_user_alive( pPlayer ) )
		return;

	#if defined _zombieplague_included
		if ( zp_get_user_zombie( pPlayer ) )
			return;
	#endif

	static pItem; pItem = UTIL_GetItemByName( pPlayer, WeaponReference );
	if ( is_nullent( pItem ) || !IsCustomWeapon( pItem, WeaponUnicalIndex ) )
		return;

	if ( GetWeaponAmmo( pPlayer, WeaponAmmoIndexSecondary ) <= 0 )
		return;

	SetWeaponAmmo( pPlayer, GetWeaponAmmo( pPlayer, WeaponAmmoIndexSecondary ) - 1, WeaponAmmoIndexSecondary );
	set_entvar( pItem, var_next_charge_b, get_gametime( ) + WeaponRechargeSecondary );

	UTIL_SendWeaponAnim( MSG_ONE, pPlayer, pItem, WeaponAnim_CMode );
	rh_emit_sound2( pPlayer, 0, CHAN_WEAPON, WeaponSounds[ Sound_Fire ], VOL_NORM, ATTN_NORM, 0, PITCH_NORM );

	CBarrage__SpawnSystem( pPlayer, pItem );
}

/* ~ [ Weapon: Charge / Skill ] ~ */
#if defined ENABLE_CHARGING_ALWAYS
	public Ham_Player_PreThink_Post( const pPlayer )
	{
		if ( !is_user_alive( pPlayer ) )
			return;

		#if defined _zombieplague_included
			if ( zp_get_user_zombie( pPlayer ) )
				return;
		#endif

		static pItem; pItem = UTIL_GetCustomWeapon( pPlayer );
		if ( is_nullent( pItem ) || !IsCustomWeapon( pItem, WeaponUnicalIndex ) )
			return;

		CWeapon__Charge( pPlayer, pItem );
	}
#endif

CWeapon__Charge( const pPlayer, const pItem )
{
	static Float: flGameTime; flGameTime = get_gametime( );
	static Float: flNextCharge;

	// ~ Primary (Harpoon)
	static iAmmoPrimary; iAmmoPrimary = GetWeaponAmmo( pPlayer, WeaponAmmoIndexPrimary );
	if ( iAmmoPrimary >= WeaponMaxAmmoPrimary )
	{
		set_entvar( pItem, var_next_charge_a, flGameTime + WeaponRechargePrimary );
	}
	else
	{
		get_entvar( pItem, var_next_charge_a, flNextCharge );
		if ( flNextCharge < 1.0 ) flNextCharge = flGameTime + WeaponRechargePrimary;

		new bool: bChanged = false;
		while ( iAmmoPrimary < WeaponMaxAmmoPrimary && flGameTime >= flNextCharge )
		{
			iAmmoPrimary++;
			flNextCharge += WeaponRechargePrimary;
			bChanged = true;
		}

		if ( bChanged )
		{
			set_entvar( pItem, var_next_charge_a, flNextCharge );
			SetWeaponAmmo( pPlayer, iAmmoPrimary, WeaponAmmoIndexPrimary );
		}
	}

	// ~ Secondary (Barrage)
	static iAmmoSecondary; iAmmoSecondary = GetWeaponAmmo( pPlayer, WeaponAmmoIndexSecondary );
	if ( iAmmoSecondary >= WeaponMaxAmmoSecondary )
	{
		set_entvar( pItem, var_next_charge_b, flGameTime + WeaponRechargeSecondary );
	}
	else
	{
		get_entvar( pItem, var_next_charge_b, flNextCharge );
		if ( flNextCharge < 1.0 ) flNextCharge = flGameTime + WeaponRechargeSecondary;

		new bool: bChanged = false;
		while ( iAmmoSecondary < WeaponMaxAmmoSecondary && flGameTime >= flNextCharge )
		{
			iAmmoSecondary++;
			flNextCharge += WeaponRechargeSecondary;
			bChanged = true;
		}

		if ( bChanged )
		{
			set_entvar( pItem, var_next_charge_b, flNextCharge );
			SetWeaponAmmo( pPlayer, iAmmoSecondary, WeaponAmmoIndexSecondary );
		}
	}
}

CWeapon__RampageSkill( const pPlayer, const pItem )
{
	UTIL_SendWeaponAnim( MSG_ONE, pPlayer, pItem, WeaponAnim_CMode );
	rh_emit_sound2( pPlayer, 0, CHAN_WEAPON, WeaponSounds[ Sound_Fire ], VOL_NORM, ATTN_NORM, 0, PITCH_NORM );

	set_member( pPlayer, m_flNextAttack, 1.2 );
	set_member( pItem, m_Weapon_flNextPrimaryAttack, 1.2 );
	set_member( pItem, m_Weapon_flNextSecondaryAttack, 1.2 );
	set_member( pItem, m_Weapon_flTimeWeaponIdle, 1.2 );

	CGhostShip__SpawnEntity( pPlayer, pItem );
}

CWeapon__ApplyHitChargeReduction( const pPlayer, const pItem )
{
	static Float: flGameTime; flGameTime = get_gametime( );
	static Float: flNextCharge;

	// ~ Primary
	if ( GetWeaponAmmo( pPlayer, WeaponAmmoIndexPrimary ) < WeaponMaxAmmoPrimary )
	{
		get_entvar( pItem, var_next_charge_a, flNextCharge );
		flNextCharge -= WeaponHitChargeCut;

		if ( flNextCharge <= flGameTime )
		{
			SetWeaponAmmo( pPlayer, GetWeaponAmmo( pPlayer, WeaponAmmoIndexPrimary ) + 1, WeaponAmmoIndexPrimary );
			flNextCharge = flGameTime + WeaponRechargePrimary;
		}

		set_entvar( pItem, var_next_charge_a, flNextCharge );
	}

	// ~ Secondary
	if ( GetWeaponAmmo( pPlayer, WeaponAmmoIndexSecondary ) < WeaponMaxAmmoSecondary )
	{
		get_entvar( pItem, var_next_charge_b, flNextCharge );
		flNextCharge -= WeaponHitChargeCut;

		if ( flNextCharge <= flGameTime )
		{
			SetWeaponAmmo( pPlayer, GetWeaponAmmo( pPlayer, WeaponAmmoIndexSecondary ) + 1, WeaponAmmoIndexSecondary );
			flNextCharge = flGameTime + WeaponRechargeSecondary;
		}

		set_entvar( pItem, var_next_charge_b, flNextCharge );
	}
}

/* ~ [ Other ] ~ */
CBlackwater__DestroyAllEntities( )
{
	UTIL_DestroyEntitiesByClass( EntityArrowClassName );
	UTIL_DestroyEntitiesByClass( EntityAnchorFxClassName );
	UTIL_DestroyEntitiesByClass( EntityRangeClassName );
	UTIL_DestroyEntitiesByClass( EntityBallClassName );
	UTIL_DestroyEntitiesByClass( EntityBallHitClassName );
	UTIL_DestroyEntitiesByClass( EntityCtrlClassName );
	UTIL_DestroyEntitiesByClass( EntityShipClassName );
}

/* ~ [ Entity: Harpoon Arrow ] ~ */
CBlackwaterArrow__Spawn( const pPlayer, const pItem )
{
	// ~ Do not spawn if the entity limit is almost reached
	if ( global_get( glb_maxEntities ) - engfunc( EngFunc_NumberOfEntities ) < 100 )
		return 0;

	new pEntity = rg_create_entity( EntityReference );
	if ( is_nullent( pEntity ) )
		return 0;

	static Vector3( vecEye ), Vector3( vecAngles ), Vector3( vecForward ), Vector3( vecRight ), Vector3( vecUp ), Vector3( vecVelocity ), Vector3( vecSpawn );
	UTIL_GetEyePosition( pPlayer, vecEye );
	get_entvar( pPlayer, var_v_angle, vecAngles );

	angle_vector( vecAngles, ANGLEVECTOR_FORWARD, vecForward );
	angle_vector( vecAngles, ANGLEVECTOR_RIGHT, vecRight );
	angle_vector( vecAngles, ANGLEVECTOR_UP, vecUp );

	xs_vec_copy( vecEye, vecSpawn );
	xs_vec_add_scaled( vecSpawn, vecForward, 35.0, vecSpawn );
	xs_vec_add_scaled( vecSpawn, vecRight, 3.0, vecSpawn );
	xs_vec_add_scaled( vecSpawn, vecUp, -2.0, vecSpawn );

	xs_vec_mul_scalar( vecForward, SpeedArrow, vecVelocity );

	set_entvar( pEntity, var_classname, EntityArrowClassName );
	set_entvar( pEntity, var_impulse, Tag_Arrow );
	set_entvar( pEntity, var_owner, pPlayer );
	set_entvar( pEntity, var_dmg_inflictor, pItem );

	engfunc( EngFunc_SetOrigin, pEntity, vecSpawn );
	engfunc( EngFunc_SetModel, pEntity, WeaponModelTrailA );
	set_entvar( pEntity, var_origin, vecSpawn );

	engfunc( EngFunc_VecToAngles, vecVelocity, vecAngles );
	set_entvar( pEntity, var_angles, vecAngles );

	set_entvar( pEntity, var_movetype, MOVETYPE_FLY );
	set_entvar( pEntity, var_solid, SOLID_BBOX );
	engfunc( EngFunc_SetSize, pEntity, Float: { -3.0, -3.0, -3.0 }, Float: { 3.0, 3.0, 3.0 } );

	set_entvar( pEntity, var_velocity, vecVelocity );

	set_entvar( pEntity, var_sequence, 0 );
	set_entvar( pEntity, var_framerate, 1.0 );
	set_entvar( pEntity, var_animtime, get_gametime( ) );

	set_entvar( pEntity, var_rendermode, kRenderTransAdd );
	set_entvar( pEntity, var_renderamt, 255.0 );

	set_entvar( pEntity, var_nextthink, get_gametime( ) + 3.0 );

	SetThink( pEntity, "CEntity__Think" );
	SetTouch( pEntity, "CEntity__Touch" );

	return pEntity;
}

/* ~ [ Entity: Ghost Galleon ] ~ */
CGhostShip__SpawnEntity( const pPlayer, const pItem )
{
	// ~ Do not spawn if the entity limit is almost reached
	if ( global_get( glb_maxEntities ) - engfunc( EngFunc_NumberOfEntities ) < 100 )
		return 0;

	new pEntity = rg_create_entity( EntityReference );
	if ( is_nullent( pEntity ) )
		return 0;

	static Vector3( vecEye ), Vector3( vecAngles ), Vector3( vecForward ), Vector3( vecVelocity ), Vector3( vecSpawn );
	UTIL_GetEyePosition( pPlayer, vecEye );
	get_entvar( pPlayer, var_v_angle, vecAngles );

	vecAngles[ 0 ] = 0.0;
	vecAngles[ 2 ] = 0.0;
	angle_vector( vecAngles, ANGLEVECTOR_FORWARD, vecForward );

	xs_vec_copy( vecEye, vecSpawn );
	xs_vec_add_scaled( vecSpawn, vecForward, 75.0, vecSpawn );

	static Vector3( vecDown ), Vector3( vecGround );
	vecDown[ 0 ] = vecSpawn[ 0 ];
	vecDown[ 1 ] = vecSpawn[ 1 ];
	vecDown[ 2 ] = vecSpawn[ 2 ] - 1000.0;

	engfunc( EngFunc_TraceLine, vecSpawn, vecDown, IGNORE_MONSTERS, pPlayer, 0 );
	get_tr2( 0, TR_vecEndPos, vecGround );

	vecSpawn[ 2 ] = vecGround[ 2 ] + 16.0;

	engfunc( EngFunc_SetOrigin, pEntity, vecSpawn );
	engfunc( EngFunc_SetModel, pEntity, WeaponModelShipC );
	set_entvar( pEntity, var_origin, vecSpawn );
	set_entvar( pEntity, var_angles, vecAngles );

	set_entvar( pEntity, var_classname, EntityShipClassName );
	set_entvar( pEntity, var_impulse, Tag_Ship );
	set_entvar( pEntity, var_owner, pPlayer );
	set_entvar( pEntity, var_dmg_inflictor, pItem );

	set_entvar( pEntity, var_movetype, MOVETYPE_FLY );
	set_entvar( pEntity, var_solid, SOLID_NOT );

	xs_vec_mul_scalar( vecForward, SpeedShip, vecVelocity );
	vecVelocity[ 2 ] = 0.0;
	set_entvar( pEntity, var_velocity, vecVelocity );

	set_entvar( pEntity, var_sequence, 0 );
	set_entvar( pEntity, var_framerate, 1.0 );
	set_entvar( pEntity, var_animtime, get_gametime( ) );
	set_entvar( pEntity, var_frame, 0.0 );
	set_entvar( pEntity, var_body, 0 );
	set_entvar( pEntity, var_skin, 0 );

	set_entvar( pEntity, var_rendermode, kRenderTransAdd );
	set_entvar( pEntity, var_renderamt, 255.0 );
	set_entvar( pEntity, var_renderfx, kRenderFxNone );

	set_entvar( pEntity, var_fuser1, get_gametime( ) + LifeTimeShip );
	set_entvar( pEntity, var_nextthink, get_gametime( ) + 0.02 );

	SetThink( pEntity, "CEntity__Think" );

	return pEntity;
}

/* ~ [ Entity: Barrage ] ~ */
CBarrage__SpawnSystem( const pPlayer, const pItem )
{
	static Vector3( vecPlayerOrigin ), Vector3( vecTarget ), Vector3( vecDown );
	get_entvar( pPlayer, var_origin, vecPlayerOrigin );

	vecDown[ 0 ] = vecPlayerOrigin[ 0 ];
	vecDown[ 1 ] = vecPlayerOrigin[ 1 ];
	vecDown[ 2 ] = vecPlayerOrigin[ 2 ] - 1000.0;

	engfunc( EngFunc_TraceLine, vecPlayerOrigin, vecDown, IGNORE_MONSTERS, pPlayer, 0 );
	get_tr2( 0, TR_vecEndPos, vecTarget );

	vecTarget[ 2 ] += 2.0;

	// ~ Unlock the max cyclic fire rate
	static bitsWeaponState; bitsWeaponState = GetWeaponState( pItem );
	BIT_ADD( bitsWeaponState, WeaponState_BarrageActive );
	SetWeaponState( pItem, bitsWeaponState );

	// ~ Do not spawn if the entity limit is almost reached
	if ( global_get( glb_maxEntities ) - engfunc( EngFunc_NumberOfEntities ) < 100 )
		return;

	new pRange = rg_create_entity( EntityReference );
	if ( !is_nullent( pRange ) )
	{
		set_entvar( pRange, var_classname, EntityRangeClassName );
		set_entvar( pRange, var_impulse, Tag_RangeZone );
		set_entvar( pRange, var_owner, pPlayer );
		set_entvar( pRange, var_movetype, MOVETYPE_NONE );
		set_entvar( pRange, var_solid, SOLID_NOT );

		set_entvar( pRange, var_rendermode, kRenderTransAdd );
		set_entvar( pRange, var_renderamt, 255.0 );

		set_entvar( pRange, var_sequence, RangeAnim_Start );
		set_entvar( pRange, var_framerate, 1.0 );
		set_entvar( pRange, var_animtime, get_gametime( ) );
		set_entvar( pRange, var_body, 0 );
		set_entvar( pRange, var_skin, 0 );

		engfunc( EngFunc_SetModel, pRange, WeaponModelRangeB );
		engfunc( EngFunc_SetOrigin, pRange, vecTarget );

		set_entvar( pRange, var_iuser1, 0 );
		set_entvar( pRange, var_fuser1, get_gametime( ) + 0.5 );
		set_entvar( pRange, var_fuser2, get_gametime( ) + 4.5 );

		set_entvar( pRange, var_nextthink, get_gametime( ) + 0.05 );

		SetThink( pRange, "CEntity__Think" );
	}

	new pCtrl = rg_create_entity( EntityReference );
	if ( !is_nullent( pCtrl ) )
	{
		set_entvar( pCtrl, var_classname, EntityCtrlClassName );
		set_entvar( pCtrl, var_impulse, Tag_BarrageCtrl );
		set_entvar( pCtrl, var_owner, pPlayer );
		set_entvar( pCtrl, var_dmg_inflictor, pItem );
		set_entvar( pCtrl, var_vuser1, vecTarget );
		set_entvar( pCtrl, var_iuser1, 0 );

		set_entvar( pCtrl, var_nextthink, get_gametime( ) + 0.1 );

		SetThink( pCtrl, "CEntity__Think" );
	}
}

CBarrageBall__Spawn( const pPlayer, const pItem, const Vector3( vecCenter ) )
{
	// ~ Do not spawn if the entity limit is almost reached
	if ( global_get( glb_maxEntities ) - engfunc( EngFunc_NumberOfEntities ) < 100 )
		return 0;

	new pEntity = rg_create_entity( EntityReference );
	if ( is_nullent( pEntity ) )
		return 0;

	static Float: flAngle, Float: flDist;
	static Vector3( vecTargetFloor ), Vector3( vecDown ), Vector3( vecTop ), Vector3( vecSpawn );

	flAngle = random_float( 0.0, 6.283185 );
	flDist  = random_float( RadiusBarrageSafe, RadiusBarrage );

	vecTargetFloor[ 0 ] = vecCenter[ 0 ] + floatcos( flAngle ) * flDist;
	vecTargetFloor[ 1 ] = vecCenter[ 1 ] + floatsin( flAngle ) * flDist;
	vecTargetFloor[ 2 ] = vecCenter[ 2 ];

	vecDown[ 0 ] = vecTargetFloor[ 0 ];
	vecDown[ 1 ] = vecTargetFloor[ 1 ];
	vecDown[ 2 ] = vecCenter[ 2 ] - 1000.0;

	engfunc( EngFunc_TraceLine, vecTargetFloor, vecDown, IGNORE_MONSTERS, pPlayer, 0 );
	get_tr2( 0, TR_vecEndPos, vecTargetFloor );

	vecTop[ 0 ] = vecTargetFloor[ 0 ];
	vecTop[ 1 ] = vecTargetFloor[ 1 ];
	vecTop[ 2 ] = vecTargetFloor[ 2 ] + 650.0;

	engfunc( EngFunc_TraceLine, vecTargetFloor, vecTop, IGNORE_MONSTERS, pPlayer, 0 );
	get_tr2( 0, TR_vecEndPos, vecSpawn );

	vecSpawn[ 2 ] -= 25.0;

	set_entvar( pEntity, var_classname, EntityBallClassName );
	set_entvar( pEntity, var_impulse, Tag_BarrageBall );
	set_entvar( pEntity, var_owner, pPlayer );
	set_entvar( pEntity, var_dmg_inflictor, pItem );

	engfunc( EngFunc_SetModel, pEntity, WeaponModelTrailB );
	engfunc( EngFunc_SetOrigin, pEntity, vecSpawn );

	set_entvar( pEntity, var_angles, Float: { 0.0, 0.0, 0.0 } );

	set_entvar( pEntity, var_movetype, MOVETYPE_NOCLIP );
	set_entvar( pEntity, var_solid, SOLID_NOT );

	set_entvar( pEntity, var_velocity, Float: { 0.0, 0.0, -1800.0 } );
	set_entvar( pEntity, var_vuser1, vecTargetFloor );
	set_entvar( pEntity, var_iuser1, 0 );

	set_entvar( pEntity, var_sequence, 0 );
	set_entvar( pEntity, var_framerate, 1.0 );
	set_entvar( pEntity, var_animtime, get_gametime( ) );

	set_entvar( pEntity, var_rendermode, kRenderTransAdd );
	set_entvar( pEntity, var_renderamt, 255.0 );

	set_entvar( pEntity, var_nextthink, get_gametime( ) + 0.02 );

	SetThink( pEntity, "CEntity__Think" );

	return pEntity;
}

CBarrageBall__Impact( const pBall, const Vector3( vecTargetFloor ) )
{
	static pOwner; pOwner = get_entvar( pBall, var_owner );
	static pItem; pItem = get_entvar( pBall, var_dmg_inflictor );

	static Vector3( vecFloor );
	vecFloor[ 0 ] = vecTargetFloor[ 0 ];
	vecFloor[ 1 ] = vecTargetFloor[ 1 ];
	vecFloor[ 2 ] = vecTargetFloor[ 2 ] + 2.0;

	rh_emit_sound2( pBall, 0, CHAN_AUTO, WeaponSounds[ random_num( Sound_Exp1, Sound_Exp2 ) ], 0.8, ATTN_NORM, 0, PITCH_NORM );

	// ~ Ground hit effect
	if ( global_get( glb_maxEntities ) - engfunc( EngFunc_NumberOfEntities ) >= 100 )
	{
		new pHitMdl = rg_create_entity( EntityReference );
		if ( !is_nullent( pHitMdl ) )
		{
			set_entvar( pHitMdl, var_classname, EntityBallHitClassName );
			set_entvar( pHitMdl, var_impulse, Tag_BallHit );
			set_entvar( pHitMdl, var_owner, pOwner );
			set_entvar( pHitMdl, var_movetype, MOVETYPE_NONE );
			set_entvar( pHitMdl, var_solid, SOLID_NOT );

			set_entvar( pHitMdl, var_rendermode, kRenderTransAdd );
			set_entvar( pHitMdl, var_renderamt, 255.0 );

			set_entvar( pHitMdl, var_sequence, 0 );
			set_entvar( pHitMdl, var_framerate, 1.0 );
			set_entvar( pHitMdl, var_animtime, get_gametime( ) );

			engfunc( EngFunc_SetModel, pHitMdl, WeaponModelHitB );
			engfunc( EngFunc_SetOrigin, pHitMdl, vecFloor );
			set_entvar( pHitMdl, var_angles, Float: { 0.0, 0.0, 0.0 } );

			set_entvar( pHitMdl, var_nextthink, get_gametime( ) + TimeBallHoldGround );

			SetThink( pHitMdl, "CEntity__Think" );
		}
	}

	// ~ Splash damage
	static pVictim, Vector3( vecVictimOrigin ), Float: flDistance, Float: flDamage, Vector3( vecDir ), Vector3( vecVelocity );
	pVictim = NULLENT;

	while ( ( pVictim = engfunc( EngFunc_FindEntityInSphere, pVictim, vecFloor, RadiusBarrageBall ) ) > 0 )
	{
		if ( pVictim > gl_iMaxPlayers || !is_user_alive( pVictim ) )
			continue;

		#if defined _zombieplague_included
			if ( !zp_get_user_zombie( pVictim ) )
				continue;
		#else
			if ( IsSimilarPlayersTeam( pVictim, pOwner ) )
				continue;
		#endif

		get_entvar( pVictim, var_origin, vecVictimOrigin );

		if ( !UTIL_IsPathClear( vecFloor, vecVictimOrigin, pBall ) )
			continue;

		flDistance = get_distance_f( vecFloor, vecVictimOrigin );
		flDamage   = DamageBarrageBall * ( 1.0 - ( flDistance / RadiusBarrageBall ) );
		if ( flDamage < 150.0 )
			flDamage = 150.0;

		set_member( pVictim, m_LastHitGroup, HIT_GENERIC );
		ExecuteHamB( Ham_TakeDamage, pVictim, ( !is_nullent( pItem ) ) ? pItem : pOwner, pOwner, flDamage, DMG_BULLET | DMG_NEVERGIB );

		UTIL_TE_BLOODSPRITE( MSG_PVS, vecVictimOrigin, ExecuteHamB( Ham_BloodColor, pVictim ), 15 );

		if ( !is_nullent( pOwner ) )
			CWeapon__ApplyHitChargeReduction( pOwner, pItem );

		xs_vec_sub( vecVictimOrigin, vecFloor, vecDir );
		vecDir[ 2 ] = 0.0;
		xs_vec_normalize( vecDir, vecDir );

		get_entvar( pVictim, var_velocity, vecVelocity );
		vecVelocity[ 0 ] += vecDir[ 0 ] * KnockBackBarrage;
		vecVelocity[ 1 ] += vecDir[ 1 ] * KnockBackBarrage;
		vecVelocity[ 2 ] = floatmax( vecVelocity[ 2 ], 140.0 );
		set_entvar( pVictim, var_velocity, vecVelocity );
	}
}

CGhostShip__Explode( const pShip, const Vector3( vecOrigin ) )
{
	static pOwner; pOwner = get_entvar( pShip, var_owner );
	static pItem; pItem = get_entvar( pShip, var_dmg_inflictor );

	rh_emit_sound2( pShip, 0, CHAN_AUTO, WeaponSounds[ Sound_Exp1 ], VOL_NORM, ATTN_NORM, 0, PITCH_NORM );

	UTIL_TE_EXPLOSION( MSG_PVS, gl_iszModelIndex[ ModelIndex_ExpHitC ], vecOrigin, 25.0, 20, 25 );

	static pVictim, Vector3( vecVictimOrigin ), Vector3( vecDir ), Vector3( vecVelocity );
	pVictim = NULLENT;

	while ( ( pVictim = engfunc( EngFunc_FindEntityInSphere, pVictim, vecOrigin, RadiusShip * 1.5 ) ) > 0 )
	{
		if ( pVictim > gl_iMaxPlayers || !is_user_alive( pVictim ) || pVictim == pOwner )
			continue;

		#if defined _zombieplague_included
			if ( !zp_get_user_zombie( pVictim ) )
				continue;
		#endif

		get_entvar( pVictim, var_origin, vecVictimOrigin );

		set_member( pVictim, m_LastHitGroup, HIT_GENERIC );
		ExecuteHamB( Ham_TakeDamage, pVictim, ( !is_nullent( pItem ) ) ? pItem : pOwner, pOwner, DamageShipExp, DMG_BULLET | DMG_NEVERGIB );

		UTIL_TE_BLOODSPRITE( MSG_PVS, vecVictimOrigin, ExecuteHamB( Ham_BloodColor, pVictim ), 25 );

		if ( !is_nullent( pOwner ) )
			CWeapon__ApplyHitChargeReduction( pOwner, pItem );

		xs_vec_sub( vecVictimOrigin, vecOrigin, vecDir );
		vecDir[ 2 ] = 0.0;
		xs_vec_normalize( vecDir, vecDir );

		get_entvar( pVictim, var_velocity, vecVelocity );
		vecVelocity[ 0 ] += vecDir[ 0 ] * KnockBackShip;
		vecVelocity[ 1 ] += vecDir[ 1 ] * KnockBackShip;
		vecVelocity[ 2 ] = floatmax( vecVelocity[ 2 ], KnockBackShipUp );
		set_entvar( pVictim, var_velocity, vecVelocity );
	}

	UTIL_KillEntity( pShip );
}

#if !defined ENABLE_ARROW_PROJECTILE
/* -> Instant shot without the projectile entity <- */
CBlackwaterArrow__InstantShot( const pPlayer, const pItem )
{
	static Vector3( vecStart ), Vector3( vecAngles ), Vector3( vecForward ), Vector3( vecEnd );
	UTIL_GetEyePosition( pPlayer, vecStart );
	get_entvar( pPlayer, var_v_angle, vecAngles );

	angle_vector( vecAngles, ANGLEVECTOR_FORWARD, vecForward );
	xs_vec_add_scaled( vecStart, vecForward, 4096.0, vecEnd );

	engfunc( EngFunc_TraceLine, vecStart, vecEnd, DONT_IGNORE_MONSTERS, pPlayer, 0 );
	get_tr2( 0, TR_vecEndPos, vecEnd );

	CBlackwaterArrow__Impact( pPlayer, pItem, vecEnd, get_tr2( 0, TR_pHit ), vecForward );
}
#endif

CBlackwaterArrow__Impact( const pOwner, const pItem, const Vector3( vecImpact ), const pTouched, const Vector3( vecDirection ) )
{
	UTIL_TE_EXPLOSION( MSG_PVS, gl_iszModelIndex[ ModelIndex_ExpHitA ], vecImpact, 5.0, 10, 30 );

	static Vector3( vecTarget ), Vector3( vecDown );

#if defined _zombieplague_included
	if ( pTouched <= gl_iMaxPlayers && is_user_alive( pTouched ) && zp_get_user_zombie( pTouched ) )
#else
	if ( pTouched <= gl_iMaxPlayers && is_user_alive( pTouched ) && !IsSimilarPlayersTeam( pTouched, pOwner ) )
#endif
	{
		set_member( pTouched, m_LastHitGroup, HIT_GENERIC );
		ExecuteHamB( Ham_TakeDamage, pTouched, ( !is_nullent( pItem ) ) ? pItem : pOwner, pOwner, DamageArrow, DMG_BULLET | DMG_NEVERGIB );

		UTIL_TE_BLOODSPRITE( MSG_PVS, vecImpact, ExecuteHamB( Ham_BloodColor, pTouched ), 12 );

		static Vector3( vecVelocity );
		get_entvar( pTouched, var_velocity, vecVelocity );
		vecVelocity[ 0 ] += vecDirection[ 0 ] * KnockBackArrow;
		vecVelocity[ 1 ] += vecDirection[ 1 ] * KnockBackArrow;
		vecVelocity[ 2 ] = floatmax( vecVelocity[ 2 ], 25.0 );
		set_entvar( pTouched, var_velocity, vecVelocity );

		if ( !is_nullent( pOwner ) )
			CWeapon__ApplyHitChargeReduction( pOwner, pItem );

		get_entvar( pTouched, var_origin, vecTarget );
		vecDown[ 0 ] = vecTarget[ 0 ];
		vecDown[ 1 ] = vecTarget[ 1 ];
		vecDown[ 2 ] = vecTarget[ 2 ] - 512.0;

		engfunc( EngFunc_TraceLine, vecTarget, vecDown, IGNORE_MONSTERS, pTouched, 0 );
		get_tr2( 0, TR_vecEndPos, vecTarget );

		CAnchorFx__Spawn( pOwner, pItem, vecTarget );
	}
	else
	{
		static Float: flFraction;
		vecDown[ 0 ] = vecImpact[ 0 ];
		vecDown[ 1 ] = vecImpact[ 1 ];
		vecDown[ 2 ] = vecImpact[ 2 ] - 4096.0;

		engfunc( EngFunc_TraceLine, vecImpact, vecDown, IGNORE_MONSTERS, pOwner, 0 );
		get_tr2( 0, TR_flFraction, flFraction );
		get_tr2( 0, TR_vecEndPos, vecTarget );

		if ( flFraction < 1.0 && engfunc( EngFunc_PointContents, vecTarget ) != CONTENTS_SKY )
			CAnchorFx__Spawn( pOwner, pItem, vecTarget );
	}
}

/* ~ [ Entity: Anchor Slam Effects ] ~ */
CAnchorFx__Spawn( const pPlayer, const pItem, const Vector3( vecTarget ) )
{
#if !defined ENABLE_ANCHOR_EFFECTS
	// Instant slam, without the effect entities
	rh_emit_sound2( pPlayer, 0, CHAN_AUTO, WeaponSounds[ random_num( Sound_Exp1, Sound_Exp2 ) ], VOL_NORM, ATTN_NORM, 0, PITCH_NORM );

	CAnchorFx__ImpactBlast( pPlayer, pItem, vecTarget );
	return;
#endif

	// ~ Do not spawn if the entity limit is almost reached
	if ( global_get( glb_maxEntities ) - engfunc( EngFunc_NumberOfEntities ) < 120 )
		return;

	for ( new iBody = 0; iBody <= 4; iBody++ )
	{
		new pEntity = rg_create_entity( EntityReference );
		if ( is_nullent( pEntity ) )
			continue;

		set_entvar( pEntity, var_classname, EntityAnchorFxClassName );
		set_entvar( pEntity, var_impulse, Tag_AnchorFx );
		set_entvar( pEntity, var_owner, pPlayer );
		set_entvar( pEntity, var_dmg_inflictor, pItem );

		set_entvar( pEntity, var_movetype, MOVETYPE_NONE );
		set_entvar( pEntity, var_solid, SOLID_NOT );

		set_entvar( pEntity, var_rendermode, kRenderTransAdd );
		set_entvar( pEntity, var_renderamt, 255.0 );
		set_entvar( pEntity, var_renderfx, kRenderFxNone );
		set_entvar( pEntity, var_rendercolor, Float: { 255.0, 255.0, 255.0 } );

		set_entvar( pEntity, var_sequence, 0 );
		set_entvar( pEntity, var_body, iBody );
		set_entvar( pEntity, var_skin, 0 );
		set_entvar( pEntity, var_framerate, 1.0 );
		set_entvar( pEntity, var_animtime, get_gametime( ) );

		set_entvar( pEntity, var_vuser1, vecTarget );
		set_entvar( pEntity, var_iuser1, 0 );

		engfunc( EngFunc_SetModel, pEntity, WeaponModelAnchorFx );
		engfunc( EngFunc_SetOrigin, pEntity, vecTarget );

		set_entvar( pEntity, var_nextthink, get_gametime( ) + AnchorFxInterval );

		SetThink( pEntity, "CEntity__Think" );
	}
}

CAnchorFx__ImpactBlast( const pPlayer, const pItem, const Vector3( vecTarget ) )
{
	static pVictim, Vector3( vecVictimOrigin ), Float: flDistance, Float: flDamage, Vector3( vecDir ), Float: flRandAngle, Vector3( vecVelocity );
	pVictim = NULLENT;

	while ( ( pVictim = engfunc( EngFunc_FindEntityInSphere, pVictim, vecTarget, RadiusAnchor ) ) > 0 )
	{
		if ( pVictim > gl_iMaxPlayers || !is_user_alive( pVictim ) )
			continue;

		#if defined _zombieplague_included
			if ( !zp_get_user_zombie( pVictim ) )
				continue;
		#else
			if ( IsSimilarPlayersTeam( pVictim, pPlayer ) )
				continue;
		#endif

		get_entvar( pVictim, var_origin, vecVictimOrigin );

		if ( !UTIL_IsPathClear( vecTarget, vecVictimOrigin, pPlayer ) )
			continue;

		flDistance = get_distance_f( vecTarget, vecVictimOrigin );
		flDamage   = DamageAnchor * ( 1.0 - ( flDistance / ( RadiusAnchor * 1.3 ) ) );
		if ( flDamage < 350.0 )
			flDamage = 350.0;

		set_member( pVictim, m_LastHitGroup, HIT_GENERIC );
		ExecuteHamB( Ham_TakeDamage, pVictim, ( !is_nullent( pItem ) && !is_nullent( pPlayer ) ) ? pItem : pPlayer, pPlayer, flDamage, DMG_BULLET | DMG_NEVERGIB );

		UTIL_TE_BLOODSPRITE( MSG_PVS, vecVictimOrigin, ExecuteHamB( Ham_BloodColor, pVictim ), 25 );

		if ( !is_nullent( pPlayer ) && !is_nullent( pItem ) )
			CWeapon__ApplyHitChargeReduction( pPlayer, pItem );

		xs_vec_sub( vecVictimOrigin, vecTarget, vecDir );
		vecDir[ 2 ] = 0.0;

		if ( xs_vec_len_2d( vecDir ) > 0.001 )
			xs_vec_normalize( vecDir, vecDir );
		else
		{
			flRandAngle = random_float( 0.0, 6.283185 );
			vecDir[ 0 ] = floatcos( flRandAngle );
			vecDir[ 1 ] = floatsin( flRandAngle );
		}

		get_entvar( pVictim, var_velocity, vecVelocity );
		vecVelocity[ 0 ] += vecDir[ 0 ] * KnockBackAnchor;
		vecVelocity[ 1 ] += vecDir[ 1 ] * KnockBackAnchor;
		vecVelocity[ 2 ] = floatmax( vecVelocity[ 2 ], KnockBackAnchorUp );
		set_entvar( pVictim, var_velocity, vecVelocity );
	}
}

/* ~ [ Entity: Think / Touch ] ~ */
public CEntity__Think( const pEntity )
{
	if ( is_nullent( pEntity ) )
		return;

	switch ( get_entvar( pEntity, var_impulse ) )
	{
		case Tag_Arrow:
		{
			// Life time end
			UTIL_KillEntity( pEntity );
		}
		case Tag_Ship:
		{
			static Float: flEndTime, Float: flGameTime;
			flGameTime = get_gametime( );
			get_entvar( pEntity, var_fuser1, flEndTime );

			static Vector3( vecOrigin ), Vector3( vecAngles );
			get_entvar( pEntity, var_origin, vecOrigin );
			get_entvar( pEntity, var_angles, vecAngles );

			if ( flGameTime >= flEndTime )
			{
				CGhostShip__Explode( pEntity, vecOrigin );
				return;
			}

			set_entvar( pEntity, var_framerate, 1.0 );
			set_entvar( pEntity, var_animtime, flGameTime );

			// ~ Water skin animation
			static iSkin; iSkin = get_entvar( pEntity, var_skin );
			set_entvar( pEntity, var_skin, ( ++iSkin >= 32 ) ? 0 : iSkin );

			// ~ Wall check
			static Vector3( vecForward ), Vector3( vecFront ), Float: flFraction;
			angle_vector( vecAngles, ANGLEVECTOR_FORWARD, vecForward );
			xs_vec_add_scaled( vecOrigin, vecForward, 50.0, vecFront );

			engfunc( EngFunc_TraceLine, vecOrigin, vecFront, IGNORE_MONSTERS, pEntity, 0 );
			get_tr2( 0, TR_flFraction, flFraction );

			if ( flFraction < 1.0 )
			{
				CGhostShip__Explode( pEntity, vecOrigin );
				return;
			}

			// ~ Drag + tick damage
			static pOwner, pItem, pVictim, Vector3( vecVelocity ), Vector3( vecVictimOrigin ), Vector3( vecDragVelocity );
			pOwner = get_entvar( pEntity, var_owner );
			pItem = get_entvar( pEntity, var_dmg_inflictor );
			get_entvar( pEntity, var_velocity, vecVelocity );

			pVictim = NULLENT;
			while ( ( pVictim = engfunc( EngFunc_FindEntityInSphere, pVictim, vecOrigin, RadiusShip ) ) > 0 )
			{
				if ( pVictim > gl_iMaxPlayers || !is_user_alive( pVictim ) || pVictim == pOwner )
					continue;

				#if defined _zombieplague_included
					if ( !zp_get_user_zombie( pVictim ) )
						continue;
				#endif

				get_entvar( pVictim, var_origin, vecVictimOrigin );

				set_member( pVictim, m_LastHitGroup, HIT_GENERIC );
				ExecuteHamB( Ham_TakeDamage, pVictim, ( !is_nullent( pItem ) ) ? pItem : pOwner, pOwner, DamageShipTick, DMG_SLASH | DMG_NEVERGIB );

				UTIL_TE_BLOODSPRITE( MSG_PVS, vecVictimOrigin, ExecuteHamB( Ham_BloodColor, pVictim ), 10 );

				if ( !is_nullent( pOwner ) && !is_nullent( pItem ) )
					CWeapon__ApplyHitChargeReduction( pOwner, pItem );

				vecDragVelocity[ 0 ] = vecVelocity[ 0 ];
				vecDragVelocity[ 1 ] = vecVelocity[ 1 ];
				vecDragVelocity[ 2 ] = 80.0;
				set_entvar( pVictim, var_velocity, vecDragVelocity );
			}

			set_entvar( pEntity, var_nextthink, flGameTime + 0.02 );
		}
		case Tag_RangeZone:
		{
			static pOwner; pOwner = get_entvar( pEntity, var_owner );

			static bool: bOwnerInvalid; bOwnerInvalid = bool: !is_user_alive( pOwner );

		#if defined _zombieplague_included
			if ( !bOwnerInvalid && zp_get_user_zombie( pOwner ) )
				bOwnerInvalid = true;
		#endif

			if ( bOwnerInvalid )
			{
				// ~ The barrage state bit is cleared by the "ctrl" entity
				UTIL_KillEntity( pEntity );
				return;
			}

			// ~ Follow the owner
			static Vector3( vecPlayerOrigin ), Vector3( vecGround ), Vector3( vecDown );
			get_entvar( pOwner, var_origin, vecPlayerOrigin );

			vecDown[ 0 ] = vecPlayerOrigin[ 0 ];
			vecDown[ 1 ] = vecPlayerOrigin[ 1 ];
			vecDown[ 2 ] = vecPlayerOrigin[ 2 ] - 1000.0;

			engfunc( EngFunc_TraceLine, vecPlayerOrigin, vecDown, IGNORE_MONSTERS, pOwner, 0 );
			get_tr2( 0, TR_vecEndPos, vecGround );

			vecGround[ 2 ] += 2.0;
			engfunc( EngFunc_SetOrigin, pEntity, vecGround );

			static Float: flGameTime, Float: flStartEnd, Float: flLoopEnd;
			flGameTime = get_gametime( );
			get_entvar( pEntity, var_fuser1, flStartEnd );
			get_entvar( pEntity, var_fuser2, flLoopEnd );

			static iState; iState = get_entvar( pEntity, var_iuser1 );

			if ( iState == 0 && flGameTime >= flStartEnd )
			{
				set_entvar( pEntity, var_sequence, RangeAnim_Loop );
				set_entvar( pEntity, var_framerate, 1.0 );
				set_entvar( pEntity, var_animtime, flGameTime );
				set_entvar( pEntity, var_iuser1, 1 );
			}
			else if ( iState == 1 && flGameTime >= flLoopEnd )
			{
				set_entvar( pEntity, var_sequence, RangeAnim_End );
				set_entvar( pEntity, var_framerate, 1.0 );
				set_entvar( pEntity, var_animtime, flGameTime );
				set_entvar( pEntity, var_iuser1, 2 );
				set_entvar( pEntity, var_fuser1, flGameTime + 0.6 );
			}
			else if ( iState == 2 && flGameTime >= flStartEnd )
			{
				UTIL_KillEntity( pEntity );
				return;
			}

			set_entvar( pEntity, var_nextthink, flGameTime + 0.05 );
		}
		case Tag_BarrageBall:
		{
			static iState; iState = get_entvar( pEntity, var_iuser1 );

			if ( iState != 0 )
			{
				UTIL_KillEntity( pEntity );
				return;
			}

			static Vector3( vecOrigin ), Vector3( vecTargetFloor );
			get_entvar( pEntity, var_origin, vecOrigin );
			get_entvar( pEntity, var_vuser1, vecTargetFloor );

			if ( vecOrigin[ 2 ] <= vecTargetFloor[ 2 ] + 20.0 )
			{
				engfunc( EngFunc_SetOrigin, pEntity, vecTargetFloor );
				set_entvar( pEntity, var_velocity, Float: { 0.0, 0.0, 0.0 } );
				set_entvar( pEntity, var_movetype, MOVETYPE_NONE );

				CBarrageBall__Impact( pEntity, vecTargetFloor );

				set_entvar( pEntity, var_iuser1, 1 );
				set_entvar( pEntity, var_nextthink, get_gametime( ) + TimeBallHoldGround );
				return;
			}

			set_entvar( pEntity, var_nextthink, get_gametime( ) + 0.02 );
		}
		case Tag_BallHit:
		{
			UTIL_KillEntity( pEntity );
		}
		case Tag_BarrageCtrl:
		{
			static iCount; iCount = get_entvar( pEntity, var_iuser1 );
			static pOwner; pOwner = get_entvar( pEntity, var_owner );

			static bool: bStopBarrage; bStopBarrage = bool: ( iCount >= MaxBarrageBalls || !is_user_alive( pOwner ) );

		#if defined _zombieplague_included
			if ( !bStopBarrage && zp_get_user_zombie( pOwner ) )
				bStopBarrage = true;
		#endif

			if ( bStopBarrage )
			{
				// ~ Unlock the owner's fire rate and clean up
				static pItem; pItem = get_entvar( pEntity, var_dmg_inflictor );
				if ( !is_nullent( pItem ) && IsCustomWeapon( pItem, WeaponUnicalIndex ) )
				{
					static bitsWeaponState; bitsWeaponState = GetWeaponState( pItem );
					BIT_SUB( bitsWeaponState, WeaponState_BarrageActive );
					SetWeaponState( pItem, bitsWeaponState );
				}

				UTIL_KillEntity( pEntity );
				return;
			}

			static pItem; pItem = get_entvar( pEntity, var_dmg_inflictor );
			static Vector3( vecCenter ); get_entvar( pEntity, var_vuser1, vecCenter );

			CBarrageBall__Spawn( pOwner, pItem, vecCenter );

			set_entvar( pEntity, var_iuser1, iCount + 1 );
			set_entvar( pEntity, var_nextthink, get_gametime( ) + 0.12 );
		}
		case Tag_AnchorFx:
		{
			static iSkin; iSkin = get_entvar( pEntity, var_iuser1 );
			static iBody; iBody = get_entvar( pEntity, var_body );

			// ~ The slam triggers once, on the first body group
			if ( iSkin == AnchorFxSlamSkin && iBody == 0 )
			{
				static Vector3( vecImpact ); get_entvar( pEntity, var_origin, vecImpact );
				static pOwner; pOwner = get_entvar( pEntity, var_owner );
				static pItem; pItem = get_entvar( pEntity, var_dmg_inflictor );

				if ( !is_nullent( pOwner ) && !is_nullent( pItem ) )
				{
					rh_emit_sound2( pEntity, 0, CHAN_AUTO, WeaponSounds[ random_num( Sound_Exp1, Sound_Exp2 ) ], VOL_NORM, ATTN_NORM, 0, PITCH_NORM );

					CAnchorFx__ImpactBlast( pOwner, pItem, vecImpact );
				}
			}

			if ( iSkin <= AnchorFxMaxSkins )
			{
				set_entvar( pEntity, var_skin, iSkin );
				set_entvar( pEntity, var_iuser1, iSkin + 1 );
				set_entvar( pEntity, var_nextthink, get_gametime( ) + AnchorFxInterval );
				return;
			}

			// ~ Fade out
			static Float: flRender; get_entvar( pEntity, var_renderamt, flRender );
			flRender -= 35.0;

			if ( flRender <= 0.0 )
			{
				UTIL_KillEntity( pEntity );
				return;
			}

			set_entvar( pEntity, var_renderamt, flRender );
			set_entvar( pEntity, var_nextthink, get_gametime( ) + 0.04 );
		}
	}
}

public CEntity__Touch( const pEntity, const pTouched )
{
	if ( is_nullent( pEntity ) || get_entvar( pEntity, var_impulse ) != Tag_Arrow )
		return;

	static pOwner; pOwner = get_entvar( pEntity, var_owner );
	static pItem; pItem = get_entvar( pEntity, var_dmg_inflictor );

	// ~ Do not hit the owner and teammates
	if ( pTouched == pOwner )
		return;

	#if defined _zombieplague_included
		if ( pTouched <= gl_iMaxPlayers && is_user_alive( pTouched ) && !zp_get_user_zombie( pTouched ) )
			return;
	#else
		if ( pTouched <= gl_iMaxPlayers && is_user_alive( pTouched ) && IsSimilarPlayersTeam( pTouched, pOwner ) )
			return;
	#endif

	static Vector3( vecOrigin ), Vector3( vecDirection );
	get_entvar( pEntity, var_origin, vecOrigin );
	get_entvar( pEntity, var_velocity, vecDirection );
	vecDirection[ 2 ] = 0.0;

	if ( xs_vec_len_2d( vecDirection ) > 0.001 )
		xs_vec_normalize( vecDirection, vecDirection );

	if ( engfunc( EngFunc_PointContents, vecOrigin ) == CONTENTS_SKY )
	{
		UTIL_KillEntity( pEntity );
		return;
	}

	CBlackwaterArrow__Impact( pOwner, pItem, vecOrigin, pTouched, vecDirection );
	UTIL_KillEntity( pEntity );
}

/* ~ [ Stocks ] ~ */
stock UTIL_DestroyEntitiesByClass( const szClassName[ ] ) 
{
	static pEntity; pEntity = NULLENT;
	while ( ( pEntity = fm_find_ent_by_class( pEntity, szClassName ) ) > 0 )
		UTIL_KillEntity( pEntity );
}

stock UTIL_KillEntity( const pEntity )
{
	set_entvar( pEntity, var_flags, FL_KILLME );
	set_entvar( pEntity, var_nextthink, get_gametime( ) );
}

/* -> Weapon Animation <- */
stock UTIL_SendWeaponAnim( const iDest, const pReceiver, const pItem, const iAnim ) 
{
	static iBody; iBody = get_entvar( pItem, var_body );
	set_entvar( pReceiver, var_weaponanim, iAnim );

	message_begin( iDest, SVC_WEAPONANIM, .player = pReceiver );
	write_byte( iAnim );
	write_byte( iBody );
	message_end( );

	if ( get_entvar( pReceiver, var_iuser1 ) )
		return;

	static i, iCount, pSpectator, aSpectators[ MAX_PLAYERS ];
	get_players( aSpectators, iCount, "bch" );

	for ( i = 0; i < iCount; i++ )
	{
		pSpectator = aSpectators[ i ];

		if ( get_entvar( pSpectator, var_iuser1 ) != OBS_IN_EYE )
			continue;

		if ( get_entvar( pSpectator, var_iuser2 ) != pReceiver )
			continue;

		set_entvar( pSpectator, var_weaponanim, iAnim );

		message_begin( iDest, SVC_WEAPONANIM, .player = pSpectator );
		write_byte( iAnim );
		write_byte( iBody );
		message_end( );
	}
}

/* -> Get player eye position <- */
stock UTIL_GetEyePosition( const pPlayer, Vector3( vecEyeLevel ) )
{
	static Vector3( vecOrigin ), Vector3( vecViewOfs );
	get_entvar( pPlayer, var_origin, vecOrigin );
	get_entvar( pPlayer, var_view_ofs, vecViewOfs );

	xs_vec_add( vecOrigin, vecViewOfs, vecEyeLevel );
}

/* -> Is the path clear between two points <- */
stock bool: UTIL_IsPathClear( const Vector3( vecStart ), const Vector3( vecEnd ), const iIgnoreEntity = 0 )
{
	static Float: flFraction;
	engfunc( EngFunc_TraceLine, vecStart, vecEnd, IGNORE_MONSTERS, iIgnoreEntity, 0 );
	get_tr2( 0, TR_flFraction, flFraction );

	return bool: ( flFraction >= 1.0 );
}

stock UTIL_GiveCustomWeapon( const pPlayer, const szWeaponReference[ ], const iWeaponUId )
{
	static iszAllocStringCached;
	if ( !iszAllocStringCached )
		iszAllocStringCached = engfunc( EngFunc_AllocString, szWeaponReference );

	new pItem = engfunc( EngFunc_CreateNamedEntity, iszAllocStringCached );
	if ( is_nullent( pItem ) )
		return NULLENT;

	set_entvar( pItem, var_impulse, iWeaponUId );
	ExecuteHam( Ham_Spawn, pItem );

	if ( !ExecuteHamB( Ham_AddPlayerItem, pPlayer, pItem ) )
	{
		UTIL_KillEntity( pItem );
		return false;
	}

	ExecuteHamB( Ham_Item_AttachToPlayer, pItem, pPlayer );
	rg_emit_sound( pPlayer, CHAN_ITEM, "items/gunpickup2.wav" );

	return pItem;
}

stock bool: UTIL_StripWeaponByIndex( const pPlayer, const pItem )
{
	if ( is_nullent( pItem ) )
		return false;

	new iId = get_member( pItem, m_iId );
	if ( get_member( pPlayer, m_pActiveItem ) == pItem )
		ExecuteHamB( Ham_Weapon_RetireWeapon, pItem );

	if ( !ExecuteHamB( Ham_RemovePlayerItem, pPlayer, pItem ) )
		return false;

	ExecuteHamB( Ham_Item_Kill, pItem );
	set_entvar( pPlayer, var_weapons, get_entvar( pPlayer, var_weapons ) & ~( 1 << iId ) );

	return true;
}

stock UTIL_GetItemByName( const pPlayer, const szItemName[ ] )
{
	for ( new i, pItem = NULLENT; i < MAX_ITEM_TYPES; i++ )
	{
		pItem = get_member( pPlayer, m_rgpPlayerItems, i );
		while ( !is_nullent( pItem ) )
		{
			if ( FClassnameIs( pItem, szItemName ) )
				return pItem;

			pItem = get_member( pItem, m_pNext );
		}
	}

	return -1;
}

/* -> Find the weapon in the player's inventory <- */
stock UTIL_GetCustomWeapon( const pPlayer )
{
	for ( new iSlot, pItem; iSlot < MAX_ITEM_TYPES; iSlot++ )
	{
		pItem = get_member( pPlayer, m_rgpPlayerItems, iSlot );
		while ( !is_nullent( pItem ) )
		{
			if ( IsCustomWeapon( pItem, WeaponUnicalIndex ) )
				return pItem;

			pItem = get_member( pItem, m_pNext );
		}
	}

	return 0;
}

stock bool: IsSimilarPlayersTeam( const pPlayer, const pTarget )
{
	if ( get_member( pPlayer, m_iTeam ) == get_member( pTarget, m_iTeam ) )
		return true;

	return false;
}

/* ~ [ Player: Owner Entities ] ~ */
/**
 * Removes the entities owned by the player.
 *
 * @param pPlayer     the player index
 * @param bDeleteAll  false: only the leftover projectiles / effects from the attacks
 *                    true:  also the running skill systems (Ghost Galleon / Barrage)
 */
stock CPlayer__DeleteOwnerEntities( const pPlayer, const bool: bDeleteAll = false )
{
	CPlayer__DeleteOwnerEntitiesByClass( pPlayer, EntityArrowClassName );
	CPlayer__DeleteOwnerEntitiesByClass( pPlayer, EntityAnchorFxClassName );
	CPlayer__DeleteOwnerEntitiesByClass( pPlayer, EntityBallHitClassName );
	if ( bDeleteAll )
	{
		CPlayer__DeleteOwnerEntitiesByClass( pPlayer, EntityShipClassName );
		CPlayer__DeleteOwnerEntitiesByClass( pPlayer, EntityRangeClassName );
		CPlayer__DeleteOwnerEntitiesByClass( pPlayer, EntityBallClassName );
		CPlayer__DeleteOwnerEntitiesByClass( pPlayer, EntityCtrlClassName );
	}
}
stock CPlayer__DeleteOwnerEntitiesByClass( const pPlayer, const szClassName[ ] )
{
	new pEntity = NULLENT;
	while ( rg_find_ent_by_owner( pEntity, szClassName, pPlayer ) )
		UTIL_KillEntity( pEntity );
}

#if defined HIDE_CLIENT_MONEY
/* -> Hide HUD flags <- */
stock UTIL_SetPlayerHideHUD( const pPlayer, const iFlags )
{
	static iMsgId_HideWeapon; if ( !iMsgId_HideWeapon ) iMsgId_HideWeapon = get_user_msgid( "HideWeapon" );

	message_begin( MSG_ONE, iMsgId_HideWeapon, .player = pPlayer );
	write_byte( iFlags );
	message_end( );
}
#endif

/* -> TE_BLOODSPRITE <- */
stock UTIL_TE_BLOODSPRITE( const iDest, const Vector3( vecOrigin ), const iColor, iAmount )
{
	if ( iColor == -1 || !iAmount )
		return;

	iAmount = clamp( iAmount * 2, 1, 255 );

	static _iszModelIndex_BloodSpray;
	if ( !_iszModelIndex_BloodSpray )
		_iszModelIndex_BloodSpray = engfunc( EngFunc_ModelIndex, "sprites/bloodspray.spr" );

	static _iszModelIndex_BloodDrop;
	if ( !_iszModelIndex_BloodDrop )
		_iszModelIndex_BloodDrop = engfunc( EngFunc_ModelIndex, "sprites/blood.spr" );

	message_begin_f( iDest, SVC_TEMPENTITY, vecOrigin );
	write_byte( TE_BLOODSPRITE );
	write_coord_f( vecOrigin[ 0 ] );
	write_coord_f( vecOrigin[ 1 ] );
	write_coord_f( vecOrigin[ 2 ] );
	write_short( _iszModelIndex_BloodSpray );
	write_short( _iszModelIndex_BloodDrop );
	write_byte( iColor );
	write_byte( clamp( iAmount / 10, 3, 16 ) );
	message_end( );
}

/* -> TE_EXPLOSION <- */
stock UTIL_TE_EXPLOSION( const iDest, const iszModelIndex, const Vector3( vecOrigin ), const Float: flUp, const iScale, const iFramerate, const bitsFlags = TE_EXPLFLAG_NODLIGHTS|TE_EXPLFLAG_NOSOUND|TE_EXPLFLAG_NOPARTICLES )
{
	message_begin_f( iDest, SVC_TEMPENTITY, vecOrigin );
	write_byte( TE_EXPLOSION );
	write_coord_f( vecOrigin[ 0 ] );
	write_coord_f( vecOrigin[ 1 ] );
	write_coord_f( vecOrigin[ 2 ] + flUp );
	write_short( iszModelIndex );
	write_byte( iScale ); // Scale
	write_byte( iFramerate ); // Framerate
	write_byte( bitsFlags ); // Flags
	message_end( );
}

#if defined WeaponListDir
	/* -> Automaticly precache WeaponList <- */
	stock UTIL_PrecacheWeaponList( const szWeaponList[ ] )
	{
		new szBuffer[ 128 ], pFile;

		format( szBuffer, charsmax( szBuffer ), "sprites/%s.txt", szWeaponList );
		engfunc( EngFunc_PrecacheGeneric, szBuffer );

		if ( !( pFile = fopen( szBuffer, "rb" ) ) )
			return;

		new szSprName[ 64 ], iPos;
		while ( !feof( pFile ) )
		{
			fgets( pFile, szBuffer, charsmax( szBuffer ) );
			trim( szBuffer );

			if ( !strlen( szBuffer ) )
				continue;

			if ( ( iPos = containi( szBuffer, "640" ) ) == -1 )
				continue;

			format( szBuffer, charsmax( szBuffer ), "%s", szBuffer[ iPos + 3 ] );
			trim( szBuffer );

			strtok( szBuffer, szSprName, charsmax( szSprName ), szBuffer, charsmax( szBuffer ), ' ', 1 );
			trim( szSprName );

		#if AMXX_VERSION_NUM < 190
			formatex( szBuffer, charsmax( szBuffer ), "sprites/%s.spr", szSprName );
			engfunc( EngFunc_PrecacheGeneric, szBuffer );
		#else
			engfunc( EngFunc_PrecacheGeneric, fmt( "sprites/%s.spr", szSprName ) );
		#endif
		}

		fclose( pFile );
	}

	/* -> Weapon List <- */
	stock UTIL_WeaponList( const iDest, const pReceiver, const pItem, szWeaponName[ MAX_NAME_LENGTH ] = "", const iPrimaryAmmoType = -2, iMaxPrimaryAmmo = -2, iSecondaryAmmoType = -2, iMaxSecondaryAmmo = -2, iSlot = -2, iPosition = -2, iWeaponId = -2, iFlags = -2 )
	{
		if ( szWeaponName[ 0 ] == EOS )
			rg_get_iteminfo( pItem, ItemInfo_pszName, szWeaponName, charsmax( szWeaponName ) )

		static iMsgId_Weaponlist; if ( !iMsgId_Weaponlist ) iMsgId_Weaponlist = get_user_msgid( "WeaponList" );

		message_begin( iDest, iMsgId_Weaponlist, .player = pReceiver );
		write_string( szWeaponName );
		write_byte( ( iPrimaryAmmoType <= -2 ) ? GetWeaponAmmoType( pItem ) : iPrimaryAmmoType );
		write_byte( ( iMaxPrimaryAmmo <= -2 ) ? rg_get_iteminfo( pItem, ItemInfo_iMaxAmmo1 ) : iMaxPrimaryAmmo );
		write_byte( ( iSecondaryAmmoType <= -2 ) ? get_member( pItem, m_Weapon_iSecondaryAmmoType ) : iSecondaryAmmoType );
		write_byte( ( iMaxSecondaryAmmo <= -2 ) ? rg_get_iteminfo( pItem, ItemInfo_iMaxAmmo2 ) : iMaxSecondaryAmmo );
		write_byte( ( iSlot <= -2 ) ? rg_get_iteminfo( pItem, ItemInfo_iSlot ) : iSlot );
		write_byte( ( iPosition <= -2 ) ? rg_get_iteminfo( pItem, ItemInfo_iPosition ) : iPosition );
		write_byte( ( iWeaponId <= -2 ) ? rg_get_iteminfo( pItem, ItemInfo_iId ) : iWeaponId );
		write_byte( ( iFlags <= -2 ) ? rg_get_iteminfo( pItem, ItemInfo_iFlags ) : iFlags );
		message_end( );
	}
#endif

/* -> Automaticly precache Sounds from Model <- */
stock UTIL_PrecacheSoundsFromModel( const szModelPath[ ] )
{
	new pFile;
	if ( !( pFile = fopen( szModelPath, "rt" ) ) )
		return;

	new szSoundPath[ 64 ];
	new iNumSeq, iSeqIndex;
	new iEvent, iNumEvents, iEventIndex;

	fseek( pFile, 164, SEEK_SET );
	fread( pFile, iNumSeq, BLOCK_INT );
	fread( pFile, iSeqIndex, BLOCK_INT );

	for ( new i = 0; i < iNumSeq; i++ )
	{
		fseek( pFile, iSeqIndex + 48 + 176 * i, SEEK_SET );
		fread( pFile, iNumEvents, BLOCK_INT );
		fread( pFile, iEventIndex, BLOCK_INT );
		fseek( pFile, iEventIndex + 176 * i, SEEK_SET );

		for ( new k = 0; k < iNumEvents; k++ )
		{
			fseek( pFile, iEventIndex + 4 + 76 * k, SEEK_SET );
			fread( pFile, iEvent, BLOCK_INT );
			fseek( pFile, 4, SEEK_CUR );

			if ( iEvent != 5004 )
				continue;

			fread_blocks( pFile, szSoundPath, 64, BLOCK_CHAR );

			if ( strlen( szSoundPath ) )
			{
				strtolower( szSoundPath );
			#if AMXX_VERSION_NUM < 190
				formatex( szSoundPath, charsmax( szSoundPath ), "sound/%s", szSoundPath );
				engfunc( EngFunc_PrecacheGeneric, szSoundPath );
			#else
				engfunc( EngFunc_PrecacheGeneric, fmt( "sound/%s", szSoundPath ) );
			#endif
			}
		}
	}

	fclose( pFile );
}