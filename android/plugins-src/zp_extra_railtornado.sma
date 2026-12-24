#include <amxmodx>
#include <fakemeta>
#include <fakemeta_util>
#include <hamsandwich>
#include <cstrike>
#include <fun>

// Native ZP 4.3 ditulis langsung supaya tidak butuh zombieplague.inc
#define ZP_TEAM_HUMAN (1<<1)
native zp_get_user_zombie(id)
native zp_get_user_survivor(id)
native zp_register_extra_item(const name[], cost, teams)

#define RAIL 1
#define TORNADO 2
#define KEY_RAIL 756144
#define KEY_TORNADO 40001

new const V_RAIL[] = "models/v_railcannon.mdl"
new const P_RAIL[] = "models/p_railcannon.mdl"
new const W_RAIL[] = "models/w_railcannon.mdl"
new const V_TOR[] = "models/zmo/v_sflaser.mdl"
new const P_TOR[] = "models/zmo/p_sflaser.mdl"
new const W_TOR[] = "models/zmo/w_sflaser.mdl"

new const PRECACHE_SOUNDS[][] = {
	"weapons/railcanon-1.wav", "weapons/railcanon-2.wav", "weapons/railcanon_chage1_start.wav",
	"weapons/railcanon_chage3_loop.wav", "weapons/railcanon_clipin.wav", "weapons/railcanon_clipout.wav",
	"weapons/railcanon_draw.wav", "weapons/sflaser-3.wav", "weapons/sflaser-shoot_end.wav",
	"weapons/sflaser_clipin.wav", "weapons/sflaser_clipout.wav", "weapons/sflaser_drawc.wav"
}

new g_item_rail, g_item_tor, g_spr_rail, g_spr_tor
new g_type[33], g_charge[33], bool:g_firing[33]
new Float:g_next[33], Float:g_reload[33], Float:g_chargetime[33], Float:g_idle[33], Float:g_loopsnd[33]

public plugin_precache()
{
	precache_model(V_RAIL); precache_model(P_RAIL); precache_model(W_RAIL)
	precache_model(V_TOR); precache_model(P_TOR); precache_model(W_TOR)
	for (new i = 0; i < sizeof PRECACHE_SOUNDS; i++)
		precache_sound(PRECACHE_SOUNDS[i])
	g_spr_rail = precache_model("sprites/laserbeam.spr")
	g_spr_tor = precache_model("sprites/zmo/laser.spr")
}

public plugin_natives()
{
	register_native("ZMO_GiveUserTornado", "native_give_tornado", 1)
}

public plugin_init()
{
	register_plugin("[ZP] Extra: Rail + Tornado", "2.0", "m4m3ts/t3rkecorejz")

	g_item_rail = zp_register_extra_item("Rail Cannon", 35, ZP_TEAM_HUMAN)
	g_item_tor = zp_register_extra_item("Tornado LaserGUN", 55, ZP_TEAM_HUMAN)

	register_forward(FM_CmdStart, "fw_CmdStart")
	register_forward(FM_SetModel, "fw_SetModel")
	register_forward(FM_UpdateClientData, "fw_UpdateClientData_Post", 1)

	new const names[][] = { "weapon_m3", "weapon_aug" }
	for (new i = 0; i < sizeof names; i++)
	{
		RegisterHam(Ham_Item_Deploy, names[i], "fw_Deploy_Post", 1)
		RegisterHam(Ham_Weapon_Reload, names[i], "fw_BlockCustom")
		RegisterHam(Ham_Weapon_WeaponIdle, names[i], "fw_BlockCustom")
	}
}

public native_give_tornado(id) give_gun(id, TORNADO)

public zp_extra_item_selected(id, itemid)
{
	if (itemid == g_item_rail) give_gun(id, RAIL)
	else if (itemid == g_item_tor) give_gun(id, TORNADO)
}

public zp_user_infected_post(id) reset_state(id)
public zp_user_humanized_post(id) reset_state(id)
public client_putinserver(id) reset_state(id)

reset_state(id)
{
	g_type[id] = 0
	g_charge[id] = 0
	g_firing[id] = false
	g_reload[id] = 0.0
	g_next[id] = 0.0
}

gun_of(ent)
{
	if (!pev_valid(ent)) return 0
	new key = pev(ent, pev_impulse)
	if (key == KEY_RAIL) return RAIL
	if (key == KEY_TORNADO) return TORNADO
	return 0
}

holding(id, &ent)
{
	ent = 0
	new weapon = get_user_weapon(id)
	if (weapon == CSW_M3) ent = fm_find_ent_by_owner(-1, "weapon_m3", id)
	else if (weapon == CSW_AUG) ent = fm_find_ent_by_owner(-1, "weapon_aug", id)
	return gun_of(ent)
}

give_gun(id, type)
{
	if (!is_user_alive(id) || zp_get_user_zombie(id) || zp_get_user_survivor(id)) return 0

	drop_primary(id)
	new wname[16]
	if (type == RAIL) copy(wname, charsmax(wname), "weapon_m3")
	else copy(wname, charsmax(wname), "weapon_aug")

	new ent = give_item(id, wname)
	if (!pev_valid(ent)) return 0

	new csw = type == RAIL ? CSW_M3 : CSW_AUG
	set_pev(ent, pev_impulse, type == RAIL ? KEY_RAIL : KEY_TORNADO)
	cs_set_weapon_ammo(ent, type == RAIL ? 24 : 70)
	cs_set_user_bpammo(id, csw, type == RAIL ? 90 : 210)
	engclient_cmd(id, wname)
	if (get_user_weapon(id) == csw) deploy_gun(id, type)
	return 1
}

drop_primary(id)
{
	new weapons[32], num, name[32]
	get_user_weapons(id, weapons, num)
	for (new i = 0; i < num; i++)
	{
		switch (weapons[i])
		{
			case CSW_SCOUT, CSW_XM1014, CSW_MAC10, CSW_AUG, CSW_UMP45, CSW_SG550, CSW_GALIL, CSW_FAMAS, CSW_AWP,
				CSW_MP5NAVY, CSW_M249, CSW_M3, CSW_M4A1, CSW_TMP, CSW_G3SG1, CSW_SG552, CSW_AK47, CSW_P90:
			{
				get_weaponname(weapons[i], name, charsmax(name))
				engclient_cmd(id, "drop", name)
			}
		}
	}
}

deploy_gun(id, type)
{
	if (type == RAIL)
	{
		set_pev(id, pev_viewmodel2, V_RAIL)
		set_pev(id, pev_weaponmodel2, P_RAIL)
		send_anim(id, 7)
		g_next[id] = get_gametime() + 1.0
	}
	else
	{
		set_pev(id, pev_viewmodel2, V_TOR)
		set_pev(id, pev_weaponmodel2, P_TOR)
		send_anim(id, 19)
		g_next[id] = get_gametime() + 1.37
	}
	g_type[id] = type
	g_charge[id] = 0
	g_firing[id] = false
	g_reload[id] = 0.0
	g_idle[id] = g_next[id]
}

public fw_Deploy_Post(ent)
{
	new type = gun_of(ent)
	if (!type) return
	new id = pev(ent, pev_owner)
	if (is_user_alive(id)) deploy_gun(id, type)
}

public fw_BlockCustom(ent)
{
	return gun_of(ent) ? HAM_SUPERCEDE : HAM_IGNORED
}

public fw_CmdStart(id, uc)
{
	if (!is_user_alive(id)) return FMRES_IGNORED

	new ent
	new type = holding(id, ent)
	if (!type)
	{
		if (g_type[id])
		{
			emit_sound(id, CHAN_WEAPON, "common/null.wav", 1.0, ATTN_NORM, 0, PITCH_NORM)
			reset_state(id)
		}
		return FMRES_IGNORED
	}
	if (g_type[id] != type) deploy_gun(id, type)

	new buttons = get_uc(uc, UC_Buttons)
	set_uc(uc, UC_Buttons, buttons & ~(IN_ATTACK | IN_ATTACK2 | IN_RELOAD))

	new Float:now = get_gametime()
	new clip = cs_get_weapon_ammo(ent)
	new csw = type == RAIL ? CSW_M3 : CSW_AUG
	new bpammo = cs_get_user_bpammo(id, csw)
	new maxclip = type == RAIL ? 24 : 70

	if (g_reload[id] > 0.0)
	{
		if (now >= g_reload[id])
		{
			new add = min(maxclip - clip, bpammo)
			cs_set_weapon_ammo(ent, clip + add)
			cs_set_user_bpammo(id, csw, bpammo - add)
			g_reload[id] = 0.0
		}
		return FMRES_HANDLED
	}

	if (type == RAIL && g_charge[id])
	{
		charge_think(id, ent, buttons, now)
		return FMRES_HANDLED
	}

	if (g_firing[id] && (!(buttons & IN_ATTACK) || !clip))
	{
		g_firing[id] = false
		emit_sound(id, CHAN_WEAPON, "weapons/sflaser-shoot_end.wav", VOL_NORM, ATTN_NORM, 0, PITCH_NORM)
		send_anim(id, 11)
		g_idle[id] = now + 0.7
	}

	if (now < g_next[id]) return FMRES_HANDLED

	if ((!clip || (buttons & IN_RELOAD)) && clip < maxclip && bpammo > 0)
	{
		new Float:time = type == RAIL ? 3.0 : 3.54
		send_anim(id, type == RAIL ? 6 : 14)
		g_reload[id] = now + time
		g_next[id] = now + time
		g_idle[id] = now + time
		return FMRES_HANDLED
	}

	if (clip > 0 && (buttons & IN_ATTACK))
	{
		cs_set_weapon_ammo(ent, clip - 1)
		if (type == RAIL)
		{
			fire(id, type, 20.0, 1)
			send_anim(id, random_num(4, 5))
			emit_sound(id, CHAN_WEAPON, "weapons/railcanon-1.wav", VOL_NORM, ATTN_NORM, 0, PITCH_NORM)
			g_next[id] = now + 0.3
		}
		else
		{
			if (!g_firing[id] || now >= g_loopsnd[id])
			{
				emit_sound(id, CHAN_WEAPON, "weapons/sflaser-3.wav", VOL_NORM, ATTN_NORM, 0, PITCH_NORM)
				g_loopsnd[id] = now + 10.0
			}
			if (!g_firing[id]) send_anim(id, 5)
			g_firing[id] = true
			fire(id, type, 35.0, 1)
			g_next[id] = now + 0.09
		}
		g_idle[id] = now + 0.7
		return FMRES_HANDLED
	}

	if (type == RAIL && clip > 0 && (buttons & IN_ATTACK2))
	{
		cs_set_weapon_ammo(ent, clip - 1)
		g_charge[id] = 1
		g_chargetime[id] = now + 0.6
		send_anim(id, 1)
		emit_sound(id, CHAN_WEAPON, "weapons/railcanon_chage1_start.wav", VOL_NORM, ATTN_NORM, 0, PITCH_NORM)
		return FMRES_HANDLED
	}

	if (now >= g_idle[id] && !g_firing[id])
	{
		send_anim(id, type == RAIL ? 0 : 2)
		g_idle[id] = now + 6.0
	}
	return FMRES_HANDLED
}

charge_think(id, ent, buttons, Float:now)
{
	if (buttons & IN_ATTACK2)
	{
		new clip = cs_get_weapon_ammo(ent)
		if (g_charge[id] < 3 && now >= g_chargetime[id] && clip > 0)
		{
			cs_set_weapon_ammo(ent, clip - 1)
			g_charge[id]++
			g_chargetime[id] = now + 0.6
			send_anim(id, g_charge[id])
			if (g_charge[id] == 3)
				emit_sound(id, CHAN_WEAPON, "weapons/railcanon_chage3_loop.wav", VOL_NORM, ATTN_NORM, 0, PITCH_NORM)
		}
		return
	}

	new bool:full = (g_charge[id] == 3)
	fire(id, RAIL, full ? 60.0 : 35.0, full ? 3 : 2)
	send_anim(id, random_num(4, 5))
	if (full)
		emit_sound(id, CHAN_WEAPON, "weapons/railcanon-2.wav", VOL_NORM, ATTN_NORM, 0, PITCH_NORM)
	else
		emit_sound(id, CHAN_WEAPON, "weapons/railcanon-1.wav", VOL_NORM, ATTN_NORM, 0, PITCH_NORM)
	g_charge[id] = 0
	g_next[id] = now + 1.1
	g_idle[id] = now + 1.1
}

fire(id, type, Float:damage, mode)
{
	new Float:start[3], Float:ofs[3], Float:angle[3], Float:punch[3], Float:dir[3], Float:end[3]
	pev(id, pev_origin, start)
	pev(id, pev_view_ofs, ofs)
	pev(id, pev_v_angle, angle)
	pev(id, pev_punchangle, punch)
	for (new i = 0; i < 3; i++)
	{
		start[i] += ofs[i]
		angle[i] += punch[i]
	}
	engfunc(EngFunc_MakeVectors, angle)
	global_get(glb_v_forward, dir)
	for (new i = 0; i < 3; i++)
		end[i] = start[i] + dir[i] * 8192.0

	new tr = create_tr2()
	engfunc(EngFunc_TraceLine, start, end, DONT_IGNORE_MONSTERS, id, tr)
	get_tr2(tr, TR_vecEndPos, end)
	new victim = get_tr2(tr, TR_pHit)
	new hitgroup = get_tr2(tr, TR_iHitgroup)
	free_tr2(tr)

	if (type == TORNADO || mode > 1)
		beam(id, type, end, mode)

	if (victim <= 0 || !pev_valid(victim)) return

	if (victim <= get_maxplayers())
	{
		if (!is_user_alive(victim) || !zp_get_user_zombie(victim)) return
		if (hitgroup == HIT_HEAD) damage *= 2.0
		if (mode == 3)
		{
			new Float:vel[3]
			pev(victim, pev_velocity, vel)
			vel[0] += dir[0] * 500.0
			vel[1] += dir[1] * 500.0
			set_pev(victim, pev_velocity, vel)
		}
	}
	else
	{
		new Float:takedamage
		pev(victim, pev_takedamage, takedamage)
		if (takedamage <= 0.0) return
	}
	ExecuteHamB(Ham_TakeDamage, victim, id, id, damage, DMG_BULLET)
}

beam(id, type, Float:end[3], mode)
{
	message_begin(MSG_BROADCAST, SVC_TEMPENTITY)
	write_byte(TE_BEAMENTPOINT)
	write_short(id | 0x1000)
	engfunc(EngFunc_WriteCoord, end[0])
	engfunc(EngFunc_WriteCoord, end[1])
	engfunc(EngFunc_WriteCoord, end[2])
	write_short(type == RAIL ? g_spr_rail : g_spr_tor)
	write_byte(0)
	write_byte(1)
	write_byte(type == RAIL ? 6 : 2)
	write_byte(type == RAIL ? (mode == 3 ? 12 : 6) : 10)
	write_byte(type == RAIL ? 0 : 3)
	write_byte(type == RAIL ? 220 : 0)
	write_byte(type == RAIL ? 88 : 128)
	write_byte(type == RAIL ? 0 : 255)
	write_byte(200)
	write_byte(10)
	message_end()
}

send_anim(id, anim)
{
	set_pev(id, pev_weaponanim, anim)
	message_begin(MSG_ONE_UNRELIABLE, SVC_WEAPONANIM, _, id)
	write_byte(anim)
	write_byte(0)
	message_end()
}

public fw_UpdateClientData_Post(id, sendweapons, cd)
{
	if (!is_user_alive(id)) return
	new ent
	if (holding(id, ent)) set_cd(cd, CD_flNextAttack, 999999.0)
}

public fw_SetModel(box)
{
	if (!pev_valid(box)) return FMRES_IGNORED
	new class[32]
	pev(box, pev_classname, class, charsmax(class))
	if (!equal(class, "weaponbox")) return FMRES_IGNORED

	new type = gun_of(fm_find_ent_by_owner(-1, "weapon_m3", box))
	if (!type) type = gun_of(fm_find_ent_by_owner(-1, "weapon_aug", box))
	if (!type) return FMRES_IGNORED

	if (type == RAIL) engfunc(EngFunc_SetModel, box, W_RAIL)
	else engfunc(EngFunc_SetModel, box, W_TOR)
	return FMRES_SUPERCEDE
}
