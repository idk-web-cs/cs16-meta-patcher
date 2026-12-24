// ============================================================================
//   ████████╗██╗  ██╗██╗   ██╗███╗   ██╗██████╗ ███████╗██████╗ 
//   ╚══██╔══╝██║  ██║██║   ██║████╗  ██║██╔══██╗██╔════╝██╔══██╗
//      ██║   ███████║██║   ██║██╔██╗ ██║██║  ██║█████╗  ██████╔╝
//      ██║   ██╔══██║██║   ██║██║╚██╗██║██║  ██║██╔══╝  ██╔══██╗
//      ██║   ██║  ██║╚██████╔╝██║ ╚████║██████╔╝███████╗██║  ██║
//      ╚═╝   ╚═╝  ╚═╝ ╚═════╝ ╚═╝  ╚═══╝╚═════╝ ╚══════╝╚═╝  ╚═╝
//          ███████╗██╗      █████╗ ███████╗██╗  ██╗ ██████╗ 
//          ██╔════╝██║     ██╔══██╗██╔════╝██║  ██║██╔════╝ 
//          █████╗  ██║     ███████║███████╗███████║███████╗  
//          ██╔══╝  ██║     ██╔══██║╚════██║██╔══██║██╔═══██╗ 
//          ██║     ███████╗██║  ██║███████║██║  ██║╚██████╔╝ 
//          ╚═╝     ╚══════╝╚═╝  ╚═╝╚══════╝╚═╝  ╚═╝ ╚═════╝  
// ============================================================================
//  Plugin:   [ZP] Extra Item: Thunderflash-VI
//  Version:  1.3
//  Author:   Kolmi ( @divinezavet )
//  Telegram: t.me/amxxplguins
//
//  - Mode A (LMB): Explosive Energy Projectile
//  - Mode B (RMB): Piercing Energy Projectile (requires 100% energy)
//
//  - Wallhack aura highlights zombies through walls while charged RMB
//  - Ammo and energy regenerate passively over time
//
//  Natives:
//    zp_give_user_thunderflash6(id)
//    zp_remove_user_thunderflash6(id)
// ============================================================================

#include <amxmodx>
#include <fakemeta>
#include <hamsandwich>
// Native ZP 4.3 ditulis langsung supaya tidak butuh zombieplague.inc
#define _zombieplague_included
#define ZP_TEAM_HUMAN (1<<1)
#define ZP_PLUGIN_HANDLED 97
native zp_get_user_zombie(id)
native zp_register_extra_item(const name[], cost, teams)
#include <reapi>
#include <xs>

#define PLUGIN "[ZP] Extra: Thunderflash"
#define VERSION "1.3"
#define AUTHOR "Kolmi"

// ==========================================
// [ EXTRA ITEM SETTINGS ]
// ==========================================
#define USE_EXTRA_ITEM                            // <-- Comment out to remove from ZP shop
#if defined USE_EXTRA_ITEM
new const WEP_ITEM_NAME[]   = "Thunderflash-VI";    // Name in Extra Items menu
const WEP_ITEM_COST          = 0;                // Cost in Ammo-Packs
#endif

// ==========================================
// [ WEAPON SETTINGS ]
// ==========================================
#define WEP_BASE          "weapon_smokegrenade"
#define WEP_CSW           CSW_SMOKEGRENADE
#define WEP_MAGIC_IMPULSE 777666

// Ammo & Energy
#define MAX_AMMO          4                       // Max grenade charges
#define MAX_ENERGY        100.0                   // Max energy for RMB mode

// Damage & Radius
#define RAD_EXPLODE       100.0                   // LMB explosion radius (units)
#define DMG_PRIMARY       1000.0                  // LMB damage per hit
#define RAD_WALLHACK      1500.0                  // Wallhack vision range (units)

// Visuals
#define ENABLE_KILLMARK   1                       // 1 = show killmark sprite, 0 = disable

// ==========================================
// [ HUD INTERNALS (don't touch) ]
// ==========================================
#define AMMO_ID_PRIMARY   13                      // Engine ammo type for smokegrenade
#define AMMO_ID_ENERGY    14                      // Next free ammo slot — energy bar
#define HUD_SLOT          3                       // Weapon HUD slot (slot 4, 0-indexed)
#define HUD_POSITION      3                       // Position within slot
#define AMMO_HUD_DUMMY    111                     // Fake ammo count to prevent auto-depletion

// Models and Sprites
new const MDL_V[] = "models/tflash/v_huntgrenade6.mdl";
new const MDL_P[] = "models/tflash/p_huntgrenade6.mdl";
new const MDL_W[] = "models/tflash/w_huntgrenade6.mdl";

new const SPR_MISSILE[] = "sprites/tflash/ef_huntgrenade6_missileA.spr";
new const SPR_EXPLODE[] = "sprites/tflash/ef_huntgrenade6_expA.spr";
new const SPR_EXPLODE_B[] = "sprites/tflash/ef_huntgrenade6_expB.spr";
new const SPR_KILLMARK[] = "sprites/tflash/killmark_25s4TR.spr";

// Sounds
new const SND_EXPLODE[] = "weapons/huntgrenade_shootA_exp.wav";
new const SND_CHARGE_LOOP1[] = "weapons/huntgrenade_charge_loop1.wav";
new const SND_CHARGE_LOOP2[] = "weapons/huntgrenade_charge_loop2.wav";
new const SND_SHOOT_B[] = "weapons/huntgrenade_shootB.wav";
new const SND_FIRE[] = "weapons/huntgrenade-1.wav";
new const SND_DRAW[] = "weapons/huntgrenade_draw.wav";

// Anims
enum {
    SEQ_IDLE = 0,
    SEQ_SHOOT_A = 1,
    SEQ_CHARGE_START = 3,
    SEQ_CHARGE_LOOP1 = 4,
    SEQ_CHARGE_LOOP2 = 6,
    SEQ_CHARGE_SHOT2 = 7,
    SEQ_DRAW = 8
};

// States
enum {
    STATE_NORMAL = 0,
    STATE_CHARGING_1,
    STATE_CHARGING_2,
    STATE_CHARGED
};

new const CLASS_MISSILE[] = "tf6_missile";

// Globals
new bool:g_HasWeapon[MAX_CLIENTS + 1];
new g_iAmmo[MAX_CLIENTS + 1];
new Float:g_flAmmoReload[MAX_CLIENTS + 1];
new Float:g_flEnergy[MAX_CLIENTS + 1];
new g_iState[MAX_CLIENTS + 1];

// HUD delta tracking — only send network messages when values actually change
new g_iLastAmmo[MAX_CLIENTS + 1];
new g_iLastEnergy[MAX_CLIENTS + 1];
new g_iThunderEyeActiveCount;

// Cached positions of charged players for FM_CheckVisibility distance filter
// Rebuilt every 0.1s in GlobalEnergyTick
new Float:g_vChargedPos[MAX_CLIENTS + 1][3];
new g_iChargedCount;

// Wallhack draw throttle: draw every 2nd tick (0.2s) with beam life 0.3s
new g_iTickCounter;

#if defined USE_EXTRA_ITEM
new g_ItemID;
#endif
new g_msgWeaponList, g_msgAmmoX;
new g_iSprExplode, g_iSprExplodeB, g_iSprKillMark, g_iSprLaser;

public plugin_init() {
    register_plugin(PLUGIN, VERSION, AUTHOR);
    
#if defined USE_EXTRA_ITEM
    g_ItemID = zp_register_extra_item(WEP_ITEM_NAME, WEP_ITEM_COST, ZP_TEAM_HUMAN);
#endif
    
    register_clcmd("weapon_huntgrenade6", "cmd_SwitchWeapon");
    
    // Core Engine Hooks
    RegisterHam(Ham_Item_Deploy, WEP_BASE, "fw_Item_Deploy_Post", 1);
    RegisterHam(Ham_Item_Holster, WEP_BASE, "fw_Item_Holster_Post", 1);
    RegisterHam(Ham_Item_PostFrame, WEP_BASE, "fw_Item_PostFrame_Pre", 0);
    RegisterHam(Ham_Weapon_WeaponIdle, WEP_BASE, "fw_Weapon_WeaponIdle_Pre", 0);
    
    // Player Events
    RegisterHam(Ham_Killed, "player", "fw_PlayerKilled_Post", 1);
    
    // Missiles: per-entity SetThink / SetTouch via ReAPI (see FireMissile)
    // No global RegisterHam on "info_target" needed
    
    // Engine / Fakemeta
    register_forward(FM_CheckVisibility, "fw_CheckVisibility_Pre");
    register_forward(FM_AddToFullPack, "fw_AddToFullPack_Post", 1);
    
    // Weapon list message interception
    register_message(get_user_msgid("WeaponList"), "MsgWeaponList");
    register_message(get_user_msgid("AmmoX"), "MsgAmmoX");
    
    // Reset missiles on new round
    register_event("HLTV", "Event_NewRound", "a", "1=0", "2=0");
    
    g_msgWeaponList = get_user_msgid("WeaponList");
    g_msgAmmoX = get_user_msgid("AmmoX");
    
    // HUD, energy recharge, and wallhack tick
    set_task(0.1, "GlobalEnergyTick", _, _, _, "b");
}

public plugin_precache() {
    precache_model(MDL_V);
    precache_model(MDL_P);
    precache_model(MDL_W);
    
    precache_model(SPR_MISSILE);
    g_iSprExplode = precache_model(SPR_EXPLODE);
    g_iSprExplodeB = precache_model(SPR_EXPLODE_B);
    g_iSprKillMark = precache_model(SPR_KILLMARK);
    g_iSprLaser = precache_model("sprites/laserbeam.spr");
    
    precache_sound(SND_EXPLODE);
    precache_sound(SND_CHARGE_LOOP1);
    precache_sound(SND_CHARGE_LOOP2);
    precache_sound(SND_SHOOT_B);
    precache_sound(SND_FIRE);
    precache_sound(SND_DRAW);
    
    precache_generic("sprites/weapon_huntgrenade6.txt");
    precache_generic("sprites/640hud263.spr");
    precache_generic("sprites/640hud246.spr");
    precache_generic("sprites/640hud41.spr");
}

public plugin_natives() {
    register_native("zp_give_user_thunderflash6", "_native_give", 1);
    register_native("zp_remove_user_thunderflash6", "_native_remove", 1);
}

public _native_give(id) {
    if (!is_user_alive(id)) {
        log_error(AMX_ERR_NATIVE, "[Thunderflash] zp_give_user_thunderflash6: player %d is not alive", id);
        return 0;
    }
    GiveWeapon(id);
    return 1;
}

public _native_remove(id) {
    RemoveWeapon(id);
    return 1;
}

public Event_NewRound() {
    // Clean up missile entities
    new iEnt = -1;
    while ((iEnt = engfunc(EngFunc_FindEntityByString, iEnt, "classname", CLASS_MISSILE)) > 0) {
        if (!is_nullent(iEnt)) set_entvar(iEnt, var_flags, FL_KILLME);
    }
    
    // Reset charge state only — don't wipe g_HasWeapon, energy, or ammo.
    // If the weapon was stripped by engine, fw_Item_Deploy_Post will detect
    // wrong impulse and call RemoveWeapon on deploy.
    for (new i = 1; i <= MAX_CLIENTS; i++) {
        if (g_HasWeapon[i]) {
            StopChargeSounds(i);
            g_iState[i] = STATE_NORMAL;
        }
    }
}

#if defined USE_EXTRA_ITEM
public zp_extra_item_selected(id, itemid) {
    if (itemid == g_ItemID) {
        GiveWeapon(id);
    }
}
#endif

public cmd_SwitchWeapon(id) {
    engclient_cmd(id, WEP_BASE);
    return PLUGIN_HANDLED;
}

GiveWeapon(id) {
    rg_remove_item(id, WEP_BASE);
    
    new w = rg_give_custom_item(id, WEP_BASE, GT_APPEND, WEP_MAGIC_IMPULSE);
    if (!is_nullent(w)) {
        set_entvar(w, var_impulse, WEP_MAGIC_IMPULSE);
        
        g_HasWeapon[id] = true;
        g_iAmmo[id] = MAX_AMMO;
        g_flAmmoReload[id] = 0.0;
        g_flEnergy[id] = 0.0;
        g_iState[id] = STATE_NORMAL;
        
        g_iLastAmmo[id] = -1;
        g_iLastEnergy[id] = -1;
        
        new ammoType = get_member(w, m_Weapon_iPrimaryAmmoType);
        set_member(id, m_rgAmmo, ammoType, AMMO_HUD_DUMMY);
        set_member(w, m_Weapon_iClip, -1);
        
        rg_switch_weapon(id, w);
        UpdateWeaponList(id, "weapon_huntgrenade6");
    }
}

RemoveWeapon(id) {
    if (g_HasWeapon[id]) {
        g_HasWeapon[id] = false;
        StopChargeSounds(id);
        g_iState[id] = STATE_NORMAL;
        UpdateWeaponList(id, "weapon_smokegrenade");
    }
}

public client_disconnected(id) { RemoveWeapon(id); }
public fw_PlayerKilled_Post(id) { RemoveWeapon(id); }
public zp_user_infected_post(id) { RemoveWeapon(id); }

public fw_Item_Deploy_Post(w) {
    if (!is_entity(w)) return HAM_IGNORED;
    
    new id = get_member(w, m_pPlayer);
    
    if (get_entvar(w, var_impulse) != WEP_MAGIC_IMPULSE) {
        // Deploying a standard smokegrenade — clean up stale Thunderflash state if any
        if (g_HasWeapon[id]) {
            RemoveWeapon(id);
        }
        return HAM_IGNORED;
    }
    
    set_entvar(id, var_viewmodel, MDL_V);
    set_entvar(id, var_weaponmodel, MDL_P);
    
    PlayAnim(id, SEQ_DRAW);
    emit_sound(id, CHAN_WEAPON, SND_DRAW, 1.0, ATTN_NORM, 0, PITCH_NORM);
    
    set_member(w, m_Weapon_flNextPrimaryAttack, 1.37);
    set_member(w, m_Weapon_flNextSecondaryAttack, 1.37);
    set_member(w, m_Weapon_flTimeWeaponIdle, 1.37);
    
    g_iState[id] = STATE_NORMAL;
    UpdateWeaponList(id, "weapon_huntgrenade6");
    
    g_iLastAmmo[id] = -1;
    g_iLastEnergy[id] = -1;
    UpdateHUD(id);
    
    return HAM_IGNORED;
}

public fw_Item_Holster_Post(w) {
    if (!is_entity(w) || get_entvar(w, var_impulse) != WEP_MAGIC_IMPULSE) return HAM_IGNORED;
    new id = get_member(w, m_pPlayer);
    
    StopChargeSounds(id);
    g_iState[id] = STATE_NORMAL;
    
    return HAM_IGNORED;
}

public fw_Weapon_WeaponIdle_Pre(w) {
    if (!is_entity(w) || get_entvar(w, var_impulse) != WEP_MAGIC_IMPULSE) return HAM_IGNORED;
    // All idle logic is handled in PostFrame_Pre (proactive refresh).
    // Block native WeaponIdle to prevent any stray animation.
    return HAM_SUPERCEDE;
}

public fw_Item_PostFrame_Pre(w) {
    if (!is_entity(w) || get_entvar(w, var_impulse) != WEP_MAGIC_IMPULSE) return HAM_IGNORED;
    
    new id = get_member(w, m_pPlayer);
    new btns = get_entvar(id, var_button);
    
    // Strip attack buttons so native code can't process them
    if (btns & (IN_ATTACK | IN_ATTACK2)) {
        set_entvar(id, var_button, btns & ~(IN_ATTACK | IN_ATTACK2));
    }
    
    new iState = g_iState[id];
    
    // --- PROACTIVE IDLE MANAGEMENT ---
    // We handle idle ourselves because we HAM_SUPERCEDE the native PostFrame.
    // For charge states: refresh timer BEFORE it expires to prevent client-side
    // prediction from reaching 0 and flashing native smokegrenade idle.
    new Float:flIdle = get_member(w, m_Weapon_flTimeWeaponIdle);
    
    if (iState == STATE_CHARGING_1) {
        // CHARGE_START finished → play CHARGE_LOOP1
        if (flIdle <= 0.0) {
            g_iState[id] = STATE_CHARGING_2;
            PlayAnim(id, SEQ_CHARGE_LOOP1);
            set_member(w, m_Weapon_flTimeWeaponIdle, 31.0/30.0);
        }
    }
    else if (iState == STATE_CHARGING_2) {
        // CHARGE_LOOP1 finished → transition to CHARGED + play CHARGE_LOOP2
        if (flIdle <= 0.0) {
            g_iState[id] = STATE_CHARGED;
            PlayAnim(id, SEQ_CHARGE_LOOP2);
            emit_sound(id, CHAN_WEAPON, SND_CHARGE_LOOP2, 1.0, ATTN_NORM, 0, PITCH_NORM);
            set_member(w, m_Weapon_flNextPrimaryAttack, 0.0);
            set_member(w, m_Weapon_flTimeWeaponIdle, 31.0/30.0);
        }
    }
    else if (iState == STATE_CHARGED) {
        // Proactive refresh: replay charge_loop2 when timer drops below 0.2s,
        // well before client prediction reaches 0 and plays native idle
        if (flIdle < 0.2) {
            PlayAnim(id, SEQ_CHARGE_LOOP2);
            emit_sound(id, CHAN_WEAPON, SND_CHARGE_LOOP2, 1.0, ATTN_NORM, 0, PITCH_NORM);
            set_member(w, m_Weapon_flNextPrimaryAttack, 0.0);
            set_member(w, m_Weapon_flTimeWeaponIdle, 31.0/30.0);
        }
    }
    else if (iState == STATE_NORMAL && flIdle <= 0.0) {
        PlayAnim(id, SEQ_IDLE);
        set_member(w, m_Weapon_flTimeWeaponIdle, 5.0);
    }
    
    // Keep primary attack locked when ammo is 0 (anti-prediction for LMB)
    if (g_iAmmo[id] <= 0 && iState == STATE_NORMAL) {
        if (get_member(w, m_Weapon_flNextPrimaryAttack) < 0.1) {
            set_member(w, m_Weapon_flNextPrimaryAttack, 0.5);
        }
    }
    
    // --- ATTACK2: Activate / Deactivate RMB Mode ---
    if ((btns & IN_ATTACK2) && get_member(w, m_Weapon_flNextSecondaryAttack) <= 0.0) {
        if (iState == STATE_NORMAL) {
            if (g_flEnergy[id] >= MAX_ENERGY) {
                g_iState[id] = STATE_CHARGING_1;
                PlayAnim(id, SEQ_CHARGE_START);
                emit_sound(id, CHAN_WEAPON, SND_CHARGE_LOOP1, 1.0, ATTN_NORM, 0, PITCH_NORM);
                
                set_member(w, m_Weapon_flTimeWeaponIdle, 14.0/30.0);
                set_member(w, m_Weapon_flNextPrimaryAttack, 99.0);
                set_member(w, m_Weapon_flNextSecondaryAttack, 0.5);
            }
        } else {
            g_iState[id] = STATE_NORMAL;
            StopChargeSounds(id);
            PlayAnim(id, SEQ_IDLE);
            
            set_member(w, m_Weapon_flTimeWeaponIdle, 1.0);
            set_member(w, m_Weapon_flNextPrimaryAttack, 1.0);
            set_member(w, m_Weapon_flNextSecondaryAttack, 1.0);
        }
    }
    
    // --- ATTACK1: Shoot LMB Mode ---
    if ((btns & IN_ATTACK) && get_member(w, m_Weapon_flNextPrimaryAttack) <= 0.0) {
        if (iState == STATE_NORMAL) {
            if (g_iAmmo[id] > 0) {
                g_iAmmo[id]--;
                
                new ammoType = get_member(w, m_Weapon_iPrimaryAmmoType);
                set_member(id, m_rgAmmo, ammoType, AMMO_HUD_DUMMY);
                UpdateHUD(id);
                
                PlayAnim(id, SEQ_SHOOT_A);
                emit_sound(id, CHAN_WEAPON, SND_FIRE, 1.0, ATTN_NORM, 0, PITCH_NORM);
                FireMissile(id, false);
                
                set_member(w, m_Weapon_flTimeWeaponIdle, 31.0/30.0);
                set_member(w, m_Weapon_flNextPrimaryAttack, 31.0/30.0);
                set_member(w, m_Weapon_flNextSecondaryAttack, 31.0/30.0);
            }
        } else if (iState == STATE_CHARGED) {
            g_flEnergy[id] = 0.0;
            g_iState[id] = STATE_NORMAL;
            UpdateHUD(id, true);
            
            StopChargeSounds(id);
            PlayAnim(id, SEQ_CHARGE_SHOT2);
            emit_sound(id, CHAN_WEAPON, SND_FIRE, 1.0, ATTN_NORM, 0, PITCH_NORM);
            emit_sound(id, CHAN_ITEM, SND_SHOOT_B, 1.0, ATTN_NORM, 0, PITCH_NORM);
            
            FireMissile(id, true);
            
            set_member(w, m_Weapon_flTimeWeaponIdle, 2.0);
            set_member(w, m_Weapon_flNextPrimaryAttack, 2.0);
            set_member(w, m_Weapon_flNextSecondaryAttack, 2.0);
        }
    }
    
    // Block native smokegrenade PostFrame entirely — no native animations
    return HAM_SUPERCEDE;
}

StopChargeSounds(id) {
    emit_sound(id, CHAN_WEAPON, SND_CHARGE_LOOP1, 0.0, 0.0, SND_STOP, PITCH_NORM);
    emit_sound(id, CHAN_WEAPON, SND_CHARGE_LOOP2, 0.0, 0.0, SND_STOP, PITCH_NORM);
}

public GlobalEnergyTick() {
    g_iThunderEyeActiveCount = 0;
    g_iChargedCount = 0;
    g_iTickCounter++;
    
    // Draw wallhack beams every 2nd tick (0.2s) with beam life 0.3s
    // This halves network traffic vs. every tick, with slight overlap preventing flicker
    new bool:bDrawTick = (g_iTickCounter % 2 == 0);
    
    for (new i = 1; i <= MAX_CLIENTS; i++) {
        if (!is_user_alive(i) || !g_HasWeapon[i]) continue;
        
        new iState = g_iState[i];
        
        if (iState == STATE_CHARGED) {
            g_iThunderEyeActiveCount++;
            
            // Cache position for FM_CheckVisibility distance filter
            get_entvar(i, var_origin, g_vChargedPos[g_iChargedCount]);
            g_iChargedCount++;
            
            if (bDrawTick) {
                DrawWallhack(i);
            }
        }
        
        if (iState == STATE_NORMAL) {
            if (g_flEnergy[i] < MAX_ENERGY) {
                g_flEnergy[i] += 1.0;
                if (g_flEnergy[i] > MAX_ENERGY) g_flEnergy[i] = MAX_ENERGY;
            }
            
            if (g_iAmmo[i] < MAX_AMMO) {
                g_flAmmoReload[i] += 1.0;
                if (g_flAmmoReload[i] >= 100.0) {
                    g_iAmmo[i]++;
                    g_flAmmoReload[i] = 0.0;
                    
                    new w = get_member(i, m_pActiveItem);
                    if (!is_nullent(w) && get_entvar(w, var_impulse) == WEP_MAGIC_IMPULSE) {
                        new ammoType = get_member(w, m_Weapon_iPrimaryAmmoType);
                        set_member(i, m_rgAmmo, ammoType, AMMO_HUD_DUMMY);
                    }
                }
            } else {
                g_flAmmoReload[i] = 0.0;
            }
            
            UpdateHUD(i);
        }
    }
}

UpdateHUD(id, bool:force = false) {
    if (!is_user_connected(id)) return;
    
    new curAmmo = g_iAmmo[id];
    new curEnergy = floatround(g_flEnergy[id]);
    
    if (force || g_iLastAmmo[id] != curAmmo) {
        g_iLastAmmo[id] = curAmmo;
        message_begin(MSG_ONE, g_msgAmmoX, _, id);
        write_byte(AMMO_ID_PRIMARY); write_byte(curAmmo);
        message_end();
    }
    
    if (force || g_iLastEnergy[id] != curEnergy) {
        g_iLastEnergy[id] = curEnergy;
        message_begin(MSG_ONE, g_msgAmmoX, _, id);
        write_byte(AMMO_ID_ENERGY); write_byte(curEnergy);
        message_end();
    }
}

DrawWallhack(host) {
    new Float:vHostOrg[3]; get_entvar(host, var_origin, vHostOrg);
    for (new z = 1; z <= MAX_CLIENTS; z++) {
        if (host == z || !is_user_alive(z) || !zp_get_user_zombie(z)) continue;
        
        new Float:vZombOrg[3]; get_entvar(z, var_origin, vZombOrg);
        new Float:dist = vector_distance(vHostOrg, vZombOrg);
        if (dist > RAD_WALLHACK || dist < 1.0) continue;
        
        engfunc(EngFunc_TraceLine, vHostOrg, vZombOrg, IGNORE_MONSTERS, host, 0);
        new Float:vEndPos[3]; get_tr2(0, TR_vecEndPos, vEndPos);
        
        new Float:distToWall = vector_distance(vHostOrg, vEndPos);
        if (floatcmp(dist, distToWall) == 0) continue;
        
        new Float:vDir[3];
        vDir[0] = vZombOrg[0] - vHostOrg[0];
        vDir[1] = vZombOrg[1] - vHostOrg[1];
        vDir[2] = vZombOrg[2] - vHostOrg[2];
        
        new Float:len = vector_length(vDir);
        if (len > 0.0) {
            vDir[0] /= len; vDir[1] /= len; vDir[2] /= len;
        }
        
        new Float:vStart[3], Float:vEnd[3];
        new Float:scaledDist = distToWall - 10.0;
        
        vStart[0] = vHostOrg[0] + (vDir[0] * scaledDist);
        vStart[1] = vHostOrg[1] + (vDir[1] * scaledDist);
        vStart[2] = vHostOrg[2] + (vDir[2] * scaledDist) + 17.5;
        
        new Float:scaledBoneLen = (distToWall / dist) * 50.0;
        
        vEnd[0] = vStart[0];
        vEnd[1] = vStart[1];
        vEnd[2] = vStart[2] - scaledBoneLen;
        
        // Beam lifetime 3 = 0.3s, drawn every 0.2s — slight overlap prevents flicker
        message_begin(MSG_ONE_UNRELIABLE, SVC_TEMPENTITY, _, host);
        write_byte(TE_BEAMPOINTS);
        engfunc(EngFunc_WriteCoord, vStart[0]);
        engfunc(EngFunc_WriteCoord, vStart[1]);
        engfunc(EngFunc_WriteCoord, vStart[2]);
        engfunc(EngFunc_WriteCoord, vEnd[0]);
        engfunc(EngFunc_WriteCoord, vEnd[1]);
        engfunc(EngFunc_WriteCoord, vEnd[2]);
        write_short(g_iSprLaser);
        write_byte(3);  // start frame
        write_byte(0);  // framerate
        write_byte(3);  // lifetime: 0.3 sec (was 1 = 0.1 sec)
        write_byte(floatround(scaledBoneLen * 3.0)); // width
        write_byte(0);  // noise
        write_byte(255); // r
        write_byte(0);   // g
        write_byte(0);   // b
        write_byte(128); // brightness
        write_byte(0);   // scroll speed
        message_end();
    }
}

public fw_AddToFullPack_Post(es, e, ent, host, hostflags, player, pSet) {
    if (g_iThunderEyeActiveCount <= 0 || !player) return FMRES_IGNORED;
    if (!g_HasWeapon[host] || g_iState[host] != STATE_CHARGED) return FMRES_IGNORED;
    if (host == ent || !is_user_alive(ent) || !zp_get_user_zombie(ent)) return FMRES_IGNORED;
    
    new Float:vHost[3], Float:vEnt[3];
    get_entvar(host, var_origin, vHost);
    get_entvar(ent, var_origin, vEnt);
    
    if (vector_distance(vHost, vEnt) > RAD_WALLHACK) return FMRES_IGNORED;
    
    set_es(es, ES_RenderMode, kRenderTransAdd);
    set_es(es, ES_RenderAmt, 150.0);
    set_es(es, ES_RenderColor, {255, 50, 50});
    
    return FMRES_IGNORED;
}

// Only bypass PVS for zombies within RAD_WALLHACK of at least one charged player.
// Without this, AddToFullPack never sees zombies behind walls (server culls them by PVS first).
// Note: FM_CheckVisibility has no 'host' parameter — we can't limit per-client,
// but the distance filter prevents global PVS flood for distant zombies.
public fw_CheckVisibility_Pre(ent, pSet) {
    if (g_iChargedCount <= 0) return FMRES_IGNORED;
    if (ent < 1 || ent > MAX_CLIENTS) return FMRES_IGNORED;
    if (!is_user_alive(ent) || !zp_get_user_zombie(ent)) return FMRES_IGNORED;
    
    // Only force-visible if this zombie is near at least one charged player
    new Float:vEnt[3];
    get_entvar(ent, var_origin, vEnt);
    
    for (new i = 0; i < g_iChargedCount; i++) {
        if (vector_distance(g_vChargedPos[i], vEnt) <= RAD_WALLHACK) {
            forward_return(FMV_CELL, 1);
            return FMRES_SUPERCEDE;
        }
    }
    
    return FMRES_IGNORED;
}

public MsgWeaponList(msg_id, msg_dest, msg_entity) {
    if (get_msg_arg_int(8) != WEP_CSW) return PLUGIN_CONTINUE;
    if (!g_HasWeapon[msg_entity]) return PLUGIN_CONTINUE; // Don't block if player has no Thunderflash
    new name[32]; get_msg_arg_string(1, name, 31);
    if (equal(name, "weapon_smokegrenade")) return PLUGIN_HANDLED;
    return PLUGIN_CONTINUE;
}

public MsgAmmoX(msg_id, msg_dest, msg_entity) {
    if (!is_user_connected(msg_entity)) return PLUGIN_CONTINUE;
    if (!g_HasWeapon[msg_entity]) return PLUGIN_CONTINUE;
    
    // Block native ammo updates for our weapon's ammo slots
    new ammoType = get_msg_arg_int(1);
    if (ammoType == AMMO_ID_PRIMARY || ammoType == AMMO_ID_ENERGY) {
        return PLUGIN_HANDLED;
    }
    
    return PLUGIN_CONTINUE;
}

UpdateWeaponList(id, const name[]) {
    message_begin(MSG_ONE, g_msgWeaponList, _, id);
    write_string(name);
    write_byte(AMMO_ID_PRIMARY); write_byte(MAX_AMMO);
    write_byte(AMMO_ID_ENERGY);  write_byte(floatround(MAX_ENERGY));
    write_byte(HUD_SLOT); write_byte(HUD_POSITION);
    write_byte(WEP_CSW);
    write_byte(24);                   // Flags
    message_end();
}

PlayAnim(id, seq) {
    set_entvar(id, var_weaponanim, seq);
    message_begin(MSG_ONE, SVC_WEAPONANIM, _, id);
    write_byte(seq); write_byte(0);
    message_end();
}

FireMissile(id, bool:bPenetrate) {
    new e = rg_create_entity("info_target");
    if (!e) return;
    
    set_entvar(e, var_classname, CLASS_MISSILE);
    set_entvar(e, var_iuser1, bPenetrate ? 1 : 0);
    
    engfunc(EngFunc_SetModel, e, SPR_MISSILE);
    engfunc(EngFunc_SetSize, e, Float:{-1.0, -1.0, -1.0}, Float:{1.0, 1.0, 1.0});
    
    new Float:vOrg[3], Float:vAim[3];
    get_entvar(id, var_origin, vOrg);
    new Float:vView[3]; get_entvar(id, var_view_ofs, vView);
    vOrg[0] += vView[0]; vOrg[1] += vView[1]; vOrg[2] += vView[2];
    
    get_entvar(id, var_v_angle, vAim);
    
    new Float:vFwd[3], Float:vRight[3], Float:vUp[3];
    engfunc(EngFunc_AngleVectors, vAim, vFwd, vRight, vUp);
    
    // Offset spawn position: 24 forward, 8 right, 8 down (all 3 axes)
    vOrg[0] += vFwd[0] * 24.0 + vRight[0] * 8.0 - vUp[0] * 8.0;
    vOrg[1] += vFwd[1] * 24.0 + vRight[1] * 8.0 - vUp[1] * 8.0;
    vOrg[2] += vFwd[2] * 24.0 + vRight[2] * 8.0 - vUp[2] * 8.0;
    engfunc(EngFunc_SetOrigin, e, vOrg);
    
    if (bPenetrate) {
        set_entvar(e, var_solid, SOLID_NOT);
        set_entvar(e, var_movetype, MOVETYPE_NOCLIP);
        set_entvar(e, var_fuser1, get_gametime() + 3.0); // penetrating missile lifetime
        set_entvar(e, var_iuser2, 0); // hit bitmask: tracks which players were already damaged
    } else {
        set_entvar(e, var_solid, SOLID_BBOX);
        set_entvar(e, var_movetype, MOVETYPE_FLY);
    }
    
    set_entvar(e, var_owner, id);
    set_entvar(e, var_rendermode, kRenderTransAdd);
    set_entvar(e, var_renderamt, 255.0);
    set_entvar(e, var_scale, 0.25);
    
    new Float:vVel[3];
    vVel[0] = vFwd[0] * 1200.0; vVel[1] = vFwd[1] * 1200.0; vVel[2] = vFwd[2] * 1200.0;
    set_entvar(e, var_velocity, vVel);
    
    new Float:vAngles[3];
    engfunc(EngFunc_VecToAngles, vVel, vAngles);
    set_entvar(e, var_angles, vAngles);
    
    // Per-entity callbacks via ReAPI — only OUR missiles trigger these functions
    SetThink(e, "fw_Missile_Think");
    SetTouch(e, "fw_Missile_Touch");
    
    set_entvar(e, var_nextthink, get_gametime() + 0.05);
}

// Think callback — called ONLY for our missiles via ReAPI SetThink
public fw_Missile_Think(e) {
    if (is_nullent(e)) return;
    
    new bool:bPenetrate = (get_entvar(e, var_iuser1) == 1);
    
    if (bPenetrate) {
        if (get_gametime() >= get_entvar(e, var_fuser1)) {
            engfunc(EngFunc_RemoveEntity, e);
            return;
        }
        
        new Float:vOrg[3]; get_entvar(e, var_origin, vOrg);
        new owner = get_entvar(e, var_owner);
        
        // Safety: if owner disconnected, remove the missile
        if (!is_user_connected(owner)) {
            engfunc(EngFunc_RemoveEntity, e);
            return;
        }
        
        // Bitmask tracks which players were already hit by this missile.
        // Bit index = (player_id & 31). Players 1-31 map uniquely;
        // player 32 shares bit 0 with worldspawn (entity 0), but worldspawn
        // never passes the zp_get_user_zombie filter, so no collision occurs.
        new hitMask = get_entvar(e, var_iuser2);
        
        new target = -1;
        while ((target = engfunc(EngFunc_FindEntityInSphere, target, vOrg, 40.0)) != 0) {
            if (target >= 1 && target <= MAX_CLIENTS && is_user_alive(target) && zp_get_user_zombie(target)) {
                new bit = 1 << (target & 31);
                if (!(hitMask & bit)) {
                    ExecuteHamB(Ham_TakeDamage, target, e, owner, DMG_PRIMARY * 2.0, DMG_ENERGYBEAM);
                    hitMask |= bit;
                    
                    new Float:vTarg[3]; get_entvar(target, var_origin, vTarg);
                    
                    // Explosion Effect B
                    message_begin(MSG_BROADCAST, SVC_TEMPENTITY);
                    write_byte(TE_EXPLOSION);
                    engfunc(EngFunc_WriteCoord, vTarg[0]);
                    engfunc(EngFunc_WriteCoord, vTarg[1]);
                    engfunc(EngFunc_WriteCoord, vTarg[2] + 20.0);
                    write_short(g_iSprExplodeB);
                    write_byte(10);
                    write_byte(15);
                    write_byte(TE_EXPLFLAG_NOPARTICLES | TE_EXPLFLAG_NOSOUND);
                    message_end();
                    
                    emit_sound(target, CHAN_BODY, SND_EXPLODE, 1.0, ATTN_NORM, 0, PITCH_NORM);
                    
#if ENABLE_KILLMARK
                    if (!is_user_alive(target)) {
                        message_begin(MSG_BROADCAST, SVC_TEMPENTITY);
                        write_byte(TE_SPRITE);
                        engfunc(EngFunc_WriteCoord, vTarg[0]);
                        engfunc(EngFunc_WriteCoord, vTarg[1]);
                        engfunc(EngFunc_WriteCoord, vTarg[2] + 40.0);
                        write_short(g_iSprKillMark);
                        write_byte(2);
                        write_byte(255);
                        message_end();
                    }
#endif
                }
            }
        }
        set_entvar(e, var_iuser2, hitMask);
    }
    
    new Float:frame = get_entvar(e, var_frame);
    frame += 1.0;
    if (frame > 20.0) frame = 0.0;
    set_entvar(e, var_frame, frame);
    
    set_entvar(e, var_nextthink, get_gametime() + 0.05);
}

// Touch callback — called ONLY for our missiles via ReAPI SetTouch
public fw_Missile_Touch(e, oth) {
    if (is_nullent(e)) return;
    
    new owner = get_entvar(e, var_owner);
    if (oth == owner) return;
    
    new bool:bPenetrate = (get_entvar(e, var_iuser1) == 1);
    if (bPenetrate) return;
    
    new Float:vOrg[3]; get_entvar(e, var_origin, vOrg);
    
    engfunc(EngFunc_MessageBegin, MSG_PVS, SVC_TEMPENTITY, vOrg, 0);
    write_byte(TE_EXPLOSION);
    engfunc(EngFunc_WriteCoord, vOrg[0]);
    engfunc(EngFunc_WriteCoord, vOrg[1]);
    engfunc(EngFunc_WriteCoord, vOrg[2] + 20.0);
    write_short(g_iSprExplode);
    write_byte(10);
    write_byte(15);
    write_byte(TE_EXPLFLAG_NOPARTICLES | TE_EXPLFLAG_NOSOUND);
    message_end();
    
    emit_sound(e, CHAN_WEAPON, SND_EXPLODE, 1.0, ATTN_NORM, 0, PITCH_NORM);
    
    // Safety: if owner disconnected, still show explosion but skip damage
    if (is_user_connected(owner)) {
        new target = -1;
        while ((target = engfunc(EngFunc_FindEntityInSphere, target, vOrg, RAD_EXPLODE)) != 0) {
            if (target >= 1 && target <= MAX_CLIENTS && is_user_alive(target) && zp_get_user_zombie(target)) {
                ExecuteHamB(Ham_TakeDamage, target, e, owner, DMG_PRIMARY, DMG_ENERGYBEAM);
                
#if ENABLE_KILLMARK
                if (!is_user_alive(target)) {
                    new Float:vTarg[3]; get_entvar(target, var_origin, vTarg);
                    message_begin(MSG_BROADCAST, SVC_TEMPENTITY);
                    write_byte(TE_SPRITE);
                    engfunc(EngFunc_WriteCoord, vTarg[0]);
                    engfunc(EngFunc_WriteCoord, vTarg[1]);
                    engfunc(EngFunc_WriteCoord, vTarg[2] + 40.0);
                    write_short(g_iSprKillMark);
                    write_byte(2);
                    write_byte(255);
                    message_end();
                }
#endif
            }
        }
    }
    
    engfunc(EngFunc_RemoveEntity, e);
}
