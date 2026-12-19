class_name SpdSfxEngine
extends Node
## Authentic Tokusou Sentai Dekaranger Film-Extracted Audio & Mecha Physics Sound Engine.
## 100% real TV/movie audio (91 OGG clips via local UVR MDX-Net stem separation + EBU R128 mastering).
## ZERO procedural/synthesized oscillators or stock sounds!

const SFX_POOL_SIZE := 16
const MECHA_POOL_SIZE := 10
const AUDIO_ROOT := "res://assets/audio/"

# Multi-variation film SFX banks (key -> Array of relative paths under res://assets/audio/)
const SFX_BANKS: Dictionary = {
	# Master License, Henshin & Judgement Time
	"henshin": ["sfx/henshin.ogg"],
	"judge_open": ["sfx/judge_open.ogg"],
	"judge_start": ["sfx/judge_start.ogg"],
	"judge_tick_o": ["sfx/judge_tick_o.ogg"],
	"judge_tick_x": ["sfx/judge_tick_x.ogg"],
	"judge_guilty": ["sfx/judge_guilty.ogg"],
	"judge_innocent": ["sfx/judge_innocent.ogg"],
	"judge_contain": ["sfx/judge_contain.ogg"],

	# DekaMaster D-Sword Vega, Footsteps & Martial Arts Combat
	"dm_step": ["sfx/dm_step_01.ogg", "sfx/dm_step_02.ogg", "sfx/dm_step_03.ogg"],
	"dm_land": ["sfx/dm_land.ogg"],
	"sword_draw": ["sfx/sword_draw.ogg"],
	"sword_sheath": ["sfx/sword_sheath.ogg"],
	"sword_slash": ["sfx/sword_slash_01.ogg", "sfx/sword_slash_02.ogg", "sfx/sword_slash_03.ogg"],
	"sword_slash_heavy": ["sfx/sword_slash_heavy_01.ogg", "sfx/sword_slash_heavy_02.ogg"],
	"melee_strike": ["sfx/melee_strike_01.ogg", "sfx/melee_strike_02.ogg", "sfx/melee_strike_03.ogg"],
	"hit_spark": ["sfx/hit_spark_01.ogg", "sfx/hit_spark_02.ogg", "sfx/hit_spark_03.ogg"],
	"hit_heavy": ["sfx/hit_heavy_01.ogg", "sfx/hit_heavy_02.ogg"],
	"deflect": ["sfx/deflect_01.ogg", "sfx/deflect_02.ogg", "sfx/deflect_03.ogg"],
	"phantom_dash": ["sfx/phantom_dash_01.ogg", "sfx/phantom_dash_02.ogg"],
	"vega_impulse": ["sfx/vega_impulse.ogg"],
	"vega_wave_rip": ["sfx/vega_wave_rip.ogg"],

	# DekaRed (#01 — Banban Akaza) Authentic Film SFX + Real Studio Physical Foley (27 OGGs!)
	"dr_henshin": ["sfx/dr_henshin.ogg"],
	"dr_license_flip": ["sfx/dr_license_flip.ogg"],
	"dr_magnum_poweron": ["sfx/dr_magnum_poweron.ogg"],
	"dr_magnum_01": ["sfx/dr_magnum_01_01.ogg", "sfx/dr_magnum_01_02.ogg", "sfx/dr_magnum_01_03.ogg"],
	"dr_magnum_02": ["sfx/dr_magnum_02_01.ogg", "sfx/dr_magnum_02_02.ogg"],
	"dr_magnum_rapid": ["sfx/dr_magnum_rapid.ogg"],
	"dr_hybrid_combine": ["sfx/dr_hybrid_combine.ogg"],
	"dr_hybrid_charge": ["sfx/dr_hybrid_charge.ogg"],
	"dr_hybrid_fire": ["sfx/dr_hybrid_fire.ogg"],
	"dr_holster_draw": ["sfx/dr_holster_draw.ogg"],
	"dr_holster_sheath": ["sfx/dr_holster_sheath.ogg"],
	"dr_gun_spin": ["sfx/dr_gun_spin.ogg"],
	"dr_slide_click": ["sfx/dr_slide_click_01.ogg", "sfx/dr_slide_click_02.ogg", "sfx/dr_slide_click_03.ogg"],
	"dr_step_asphalt": ["sfx/dr_step_asphalt_01.ogg", "sfx/dr_step_asphalt_02.ogg", "sfx/dr_step_asphalt_03.ogg", "sfx/dr_step_asphalt_04.ogg"],
	"dr_step_metal": ["sfx/dr_step_metal_01.ogg", "sfx/dr_step_metal_02.ogg", "sfx/dr_step_metal_03.ogg"],
	"dr_land": ["sfx/dr_land.ogg"],
	"dr_boot_skid": ["sfx/dr_boot_skid.ogg"],

	# Alienizer Lasers & Tokusatsu Explosions
	"laser_shot": ["sfx/laser_shot_01.ogg", "sfx/laser_shot_02.ogg"],
	"explosion": ["sfx/explosion_01.ogg", "sfx/explosion_02.ogg", "sfx/explosion_03.ogg"],
	"explosion_giant": ["sfx/explosion_giant_01.ogg", "sfx/explosion_giant_02.ogg"],

	# DekaBase HQ / Crawler / Robo Physical & Mechanical Audio
	"spd_siren": ["sfx/spd_siren.ogg"],
	"transform_servo": ["sfx/transform_base_crawler.ogg"],
	"transform_base_crawler": ["sfx/transform_base_crawler.ogg"],
	"transform_crawler_robo": ["sfx/transform_crawler_robo.ogg"],
	"transform_lock_clank": ["sfx/transform_lock_clank.ogg"],
	# Pass 8 Forensic 2004 Toei Broadcast 3-Form Transformation Precision SFX (0% synthetic!)
	"tf_license_latch": ["sfx/tf_license_latch.ogg"],
	"tf_swp34_switches": ["sfx/tf_swp34_switches.ogg"],
	"tf_pa_chime": ["sfx/tf_pa_chime.ogg"],
	"tf_ignition_boom": ["sfx/tf_ignition_boom.ogg"],
	"tf_hq_klaxon_loop": ["sfx/tf_hq_klaxon_loop.ogg"],
	"tf_hq_steam_vent": ["sfx/tf_hq_steam_vent.ogg"],
	"tf_hq_crane_descent": ["sfx/tf_hq_crane_descent.ogg"],
	"tf_crawler_wing_slam": ["sfx/tf_crawler_wing_slam.ogg"],
	"tf_crawler_turret_lock": ["sfx/tf_crawler_turret_lock.ogg"],
	"tf_crawler_engine_surge": ["sfx/tf_crawler_engine_surge.ogg"],
	"tf_robo_arm_swing": ["sfx/tf_robo_arm_swing.ogg"],
	"tf_robo_blackout_drop": ["sfx/tf_robo_blackout_drop.ogg"],
	"tf_robo_chest_triple_lock": ["sfx/tf_robo_chest_triple_lock.ogg"],
	"tf_robo_bridge_surge": ["sfx/tf_robo_bridge_surge.ogg"],
	"tf_robo_head_spin_lock": ["sfx/tf_robo_head_spin_lock.ogg"],
	"tf_robo_visor_eye_glint": ["sfx/tf_robo_visor_eye_glint.ogg"],
	"tf_robo_fanfare_complete": ["sfx/tf_robo_fanfare_complete.ogg"],
	"tf_reverse_powerdown": ["sfx/tf_reverse_powerdown.ogg"],
	"mecha_step": ["sfx/mecha_step_01.ogg", "sfx/mecha_step_02.ogg", "sfx/mecha_step_03.ogg", "sfx/mecha_step_04.ogg"],
	"mecha_hydraulic": ["sfx/mecha_hydraulic.ogg"],
	"mecha_turbine_shift": ["sfx/mecha_turbine_shift.ogg"],
	"mecha_steam_vent": ["sfx/mecha_steam_vent.ogg"],
	"hq_door_servo": ["sfx/hq_door_servo.ogg"],
	"hq_shutter_roll": ["sfx/hq_shutter_roll.ogg"],
	"hq_airdrop_chute": ["sfx/hq_airdrop_chute.ogg"],
	"hq_console_beep": ["sfx/hq_console_beep.ogg"],
	"hq_cockpit_chime": ["sfx/hq_cockpit_chime.ogg"],
	"hq_radar_ping": ["sfx/hq_radar_ping.ogg"],
	"boss_charge": ["sfx/boss_charge.ogg"],

	# DekaBase Heavy Weapons & Armor Physics
	"mecha_cannon": ["sfx/mecha_cannon_01.ogg", "sfx/mecha_cannon_02.ogg"],
	"mecha_punch": ["sfx/mecha_punch.ogg"],
	"mecha_knee_laser": ["sfx/mecha_knee_laser.ogg"],
	"mecha_missile": ["sfx/mecha_missile.ogg"],
	"mecha_shield": ["sfx/mecha_shield.ogg"],
	"mecha_armor_hit": ["sfx/mecha_armor_hit.ogg"],
	"volcanic_buster": ["sfx/volcanic_buster_fire.ogg"],
	"volcanic_buster_charge": ["sfx/volcanic_buster_charge.ogg"],
	"volcanic_buster_fire": ["sfx/volcanic_buster_fire.ogg"],
}

# Authentic Japanese Tokusou Sentai Dekaranger Voice Callout Banks
const VOICE_BANKS: Dictionary = {
	"vo_emergency_henshin": ["voice/vo_emergency_henshin.ogg"],
	"vo_rollcall": ["voice/vo_rollcall.ogg"],
	"vo_dsword_vega": ["voice/vo_dsword_vega.ogg"],
	"vo_judgement": ["voice/vo_judgement.ogg"],
	"vo_delete_approved": ["voice/vo_delete_approved.ogg"],
	"vo_vega_slash": ["voice/vo_vega_slash.ogg"],
	"vo_victory_complete": ["voice/vo_victory_complete.ogg"],
	"vo_command": ["voice/vo_command_01.ogg", "voice/vo_command_02.ogg"],
	"vo_dekabase_launch": ["voice/vo_dekabase_launch.ogg"],
	"vo_knee_beam": ["voice/vo_knee_beam.ogg"],
	"vo_finger_missile": ["voice/vo_finger_missile.ogg"],
	"vo_volcanic_buster": ["voice/vo_volcanic_buster.ogg"],
	"vo_gotchu": ["voice/vo_gotchu.ogg"],
	"vo_hq_evac_jp": ["voice/vo_hq_evac_jp.ogg"],
	"vo_hq_evac_en": ["voice/vo_hq_evac_en.ogg"],
	"vo_dm_effort": ["voice/vo_dm_effort_01.ogg", "voice/vo_dm_effort_02.ogg"],
	# Pass 8 Authentic 2004 Toei Broadcast 3-Form Transformation Voices & Robotic Computer PA!
	"vo_crawler_launch": ["voice/vo_crawler_launch.ogg"],
	"vo_hq_crawler_pa": ["voice/vo_hq_crawler_pa.ogg"],
	"vo_pa_standby_robot": ["voice/vo_pa_standby_robot.ogg"],
	"vo_pa_arms_united": ["voice/vo_pa_arms_united.ogg"],
	"vo_pa_all_set_up": ["voice/vo_pa_all_set_up.ogg"],
	"vo_pa_stand_up": ["voice/vo_pa_stand_up.ogg"],
	"vo_pa_blast_off": ["voice/vo_pa_blast_off.ogg"],
	# Authentic Japanese Banban Akaza (DekaRed #01) Voice Banks (Kim_Vocal_2 MDX-Net isolated!)
	"vo_dr_emergency": ["voice/vo_dr_emergency.ogg"],
	"vo_dr_rollcall": ["voice/vo_dr_rollcall.ogg"],
	"vo_dr_judgement": ["voice/vo_dr_judgement.ogg"],
	"vo_dr_delete_approved": ["voice/vo_dr_delete_approved.ogg"],
	"vo_dr_magnum_draw": ["voice/vo_dr_magnum_draw.ogg"],
	"vo_dr_hybrid": ["voice/vo_dr_hybrid_01.ogg", "voice/vo_dr_hybrid_02.ogg"],
	"vo_dr_command": ["voice/vo_dr_command_01.ogg", "voice/vo_dr_command_02.ogg", "voice/vo_dr_command_03.ogg"],
	"vo_dr_victory": ["voice/vo_dr_victory_01.ogg", "voice/vo_dr_victory_02.ogg"],
	"vo_dr_effort": ["voice/vo_dr_effort_01.ogg", "voice/vo_dr_effort_02.ogg", "voice/vo_dr_effort_03.ogg"],
}

# Seamless Beat-Matched Official Dekaranger TV Show OST Loops
const BGM_TRACKS: Dictionary = {
	"patrol_hq": "bgm/bgm_patrol_hq.ogg",
	"foot_battle": "bgm/bgm_foot_battle.ogg",
	"mecha_boss": "bgm/bgm_mecha_boss.ogg",
}

const MECHA_ROUTED_KEYS := {
	"transform_servo": true,
	"transform_base_crawler": true,
	"transform_crawler_robo": true,
	"transform_lock_clank": true,
	"tf_ignition_boom": true,
	"tf_hq_steam_vent": true,
	"tf_hq_crane_descent": true,
	"tf_crawler_wing_slam": true,
	"tf_crawler_turret_lock": true,
	"tf_crawler_engine_surge": true,
	"tf_robo_arm_swing": true,
	"tf_robo_blackout_drop": true,
	"tf_robo_chest_triple_lock": true,
	"tf_robo_bridge_surge": true,
	"tf_robo_visor_eye_glint": true,
	"tf_reverse_powerdown": true,
	"mecha_step": true,
	"mecha_hydraulic": true,
	"mecha_turbine_shift": true,
	"mecha_steam_vent": true,
	"mecha_cannon": true,
	"mecha_punch": true,
	"mecha_knee_laser": true,
	"mecha_missile": true,
	"mecha_shield": true,
	"mecha_armor_hit": true,
	"volcanic_buster": true,
	"volcanic_buster_charge": true,
	"volcanic_buster_fire": true,
	"explosion_giant": true,
	"boss_charge": true,
	"dr_hybrid_fire": true,
	"sword_slash_heavy": true,
}

# Minimum retrigger interval per key (seconds) to avoid sample stacking in 1v100 / salvos
const MIN_RETRIGGER_S: Dictionary = {
	"hit_spark": 0.055,
	"hit_heavy": 0.075,
	"laser_shot": 0.070,
	"explosion": 0.090,
	"mecha_cannon": 0.110,
	"mecha_step": 0.250,
	"mecha_hydraulic": 0.450,
	"mecha_steam_vent": 0.400,
	"hq_door_servo": 0.550,
	"hq_shutter_roll": 0.650,
	"dm_step": 0.160,
	"dr_step_asphalt": 0.140,
	"dr_step_metal": 0.140,
	"dr_boot_skid": 0.280,
	"dr_magnum_01": 0.055,
	"dr_magnum_02": 0.055,
	"dr_slide_click": 0.065,
	"boss_charge": 1.200,
	"spd_siren": 1.200,
}

var _sfx_streams: Dictionary = {}   # key -> Array[AudioStream]
var _voice_streams: Dictionary = {} # key -> Array[AudioStream]
var _bgm_streams: Dictionary = {}   # key -> AudioStream
var _last_variant: Dictionary = {}  # key -> int
var _last_play_ms: Dictionary = {}  # key -> int

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_idx := 0
var _mecha_pool: Array[AudioStreamPlayer] = []
var _mecha_idx := 0
var _voice_player: AudioStreamPlayer

# Dual-deck BGM crossfader
var _bgm_a: AudioStreamPlayer
var _bgm_b: AudioStreamPlayer
var _bgm_active_a := true
var _bgm_state := ""
var _bgm_fade_t := 1.0
var _bgm_fade_dur := 1.25
var _bgm_base_db := -9.5
var _bgm_duck_db := 0.0
var _bgm_duck_target := 0.0
var _bgm_duck_hold := 0.0
var bgm_enabled := true

# Continuous Physical Robot, HQ & Glass Turbolift Ambience Loops (ALL 3 FORMS!)
var _amb_hq_player: AudioStreamPlayer
var _amb_treads_player: AudioStreamPlayer
var _amb_robo_player: AudioStreamPlayer
var _amb_elev_player: AudioStreamPlayer
var _amb_hq_vol := -48.0
var _amb_treads_vol := -48.0
var _amb_treads_pitch := 0.85
var _amb_robo_vol := -48.0
var _amb_robo_pitch := 0.96
var _amb_elev_vol := -48.0
var _amb_elev_pitch := 0.82

# Pass 8 Dedicated Synchronized Transformation Audio Channels (Pause/Resume/Skip/Speed-Safe!)
var _tf_sfx_pool: Array[AudioStreamPlayer] = []
var _tf_sfx_idx := 0
var _tf_voice_player: AudioStreamPlayer
var _tf_klaxon_player: AudioStreamPlayer
var _tf_klaxon_stream: AudioStream
var _tf_paused := false
var _sfx_reverb: AudioEffectReverb = null
var _acoustic_zone: int = 0

var _muted := false
var _loaded_count := 0
var _missing_paths: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_muted = DisplayServer.get_name() == "headless"
	_setup_audio_buses()
	_create_players()
	_load_all_film_audio()
	if not _muted:
		set_bgm_state("patrol_hq", true)


func _setup_audio_buses() -> void:
	# Ensure Master has a clean brickwall limiter so giant fights never clip!
	var master_idx := AudioServer.get_bus_index("Master")
	var has_lim := false
	for i in AudioServer.get_bus_effect_count(master_idx):
		if AudioServer.get_bus_effect(master_idx, i) is AudioEffectLimiter:
			has_lim = true
			break
	if not has_lim:
		var lim := AudioEffectLimiter.new()
		lim.ceiling_db = -0.8
		lim.threshold_db = -2.0
		AudioServer.add_bus_effect(master_idx, lim)

	var sfx_idx := _ensure_bus("SFX", "Master", -0.5)
	if AudioServer.get_bus_effect_count(sfx_idx) == 0:
		# Pass 9 Live Acoustic Space Engine: smoothly morphs between Open City (dry), 68m Steel HQ Hall, Glass Turbolift & 48m Stairwell!
		_sfx_reverb = AudioEffectReverb.new()
		_sfx_reverb.room_size = 0.20
		_sfx_reverb.damping = 0.65
		_sfx_reverb.spread = 0.65
		_sfx_reverb.wet = 0.02
		_sfx_reverb.dry = 0.99
		AudioServer.add_bus_effect(sfx_idx, _sfx_reverb)
	else:
		var fx0 := AudioServer.get_bus_effect(sfx_idx, 0)
		if fx0 is AudioEffectReverb:
			_sfx_reverb = fx0 as AudioEffectReverb
	var mecha_idx := _ensure_bus("Mecha", "Master", +0.5)
	if AudioServer.get_bus_effect_count(mecha_idx) == 0:
		# Subtle sub-weight boost + stadium-scale ambient reverb for 86m 12,600-ton mecha!
		var eq := AudioEffectEQ6.new()
		eq.set_band_gain_db(0, 2.2)  # 32 Hz sub-quake
		eq.set_band_gain_db(1, 1.8)  # 100 Hz heavy steel thump
		eq.set_band_gain_db(2, -0.5) # 320 Hz keep mid clean
		AudioServer.add_bus_effect(mecha_idx, eq)
		var rev := AudioEffectReverb.new()
		rev.room_size = 0.62
		rev.damping = 0.55
		rev.wet = 0.13
		rev.dry = 0.94
		AudioServer.add_bus_effect(mecha_idx, rev)

	var voice_idx := _ensure_bus("Voice", "Master", +1.5)
	if AudioServer.get_bus_effect_count(voice_idx) == 0:
		var comp := AudioEffectCompressor.new()
		comp.threshold = -14.0
		comp.ratio = 2.8
		comp.attack_us = 2500.0
		comp.release_ms = 120.0
		comp.gain = 1.2
		AudioServer.add_bus_effect(voice_idx, comp)

	_ensure_bus("Ambience", "Master", -2.5)
	_ensure_bus("BGM", "Master", -1.5)


func _ensure_bus(bus_name: String, send_to: String, vol_db: float) -> int:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, send_to)
	AudioServer.set_bus_volume_db(idx, vol_db)
	return idx


func apply_audio_settings(vol_master: float, vol_bgm: float, vol_sfx: float, vol_mecha: float, vol_voice: float, vol_ambience: float, mute_all: bool) -> void:
	## Live 6-Bus Audio Mixer from Settings Menu (`0.0..1.0` linear -> calibrated dB with bus headroom trims!)
	var buses := [
		["Master", vol_master, 0.0],
		["BGM", vol_bgm, -1.5],
		["SFX", vol_sfx, -0.5],
		["Mecha", vol_mecha, +0.5],
		["Voice", vol_voice, +1.5],
		["Ambience", vol_ambience, -2.5],
	]
	for b in buses:
		var bname: String = str(b[0])
		var lin: float = clampf(float(b[1]), 0.0, 1.0)
		var trim_db: float = float(b[2])
		var idx := AudioServer.get_bus_index(bname)
		if idx < 0:
			continue
		var is_muted := mute_all or lin <= 0.005
		AudioServer.set_bus_mute(idx, is_muted)
		if not is_muted:
			AudioServer.set_bus_volume_db(idx, linear_to_db(lin) + trim_db)


func _create_players() -> void:
	for i in SFX_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.name = "SfxVoice_%d" % i
		p.bus = "SFX"
		add_child(p)
		_sfx_pool.append(p)

	for i in MECHA_POOL_SIZE:
		var m := AudioStreamPlayer.new()
		m.name = "MechaVoice_%d" % i
		m.bus = "Mecha"
		add_child(m)
		_mecha_pool.append(m)

	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "JapaneseVoicePlayer"
	_voice_player.bus = "Voice"
	add_child(_voice_player)

	_bgm_a = AudioStreamPlayer.new()
	_bgm_a.name = "BgmDeckA"
	_bgm_a.bus = "BGM"
	_bgm_a.volume_db = -60.0
	add_child(_bgm_a)

	_bgm_b = AudioStreamPlayer.new()
	_bgm_b.name = "BgmDeckB"
	_bgm_b.bus = "BGM"
	_bgm_b.volume_db = -60.0
	add_child(_bgm_b)

	_amb_hq_player = AudioStreamPlayer.new()
	_amb_hq_player.name = "AmbHqReactor"
	_amb_hq_player.bus = "Ambience"
	_amb_hq_player.volume_db = -48.0
	add_child(_amb_hq_player)

	_amb_treads_player = AudioStreamPlayer.new()
	_amb_treads_player.name = "AmbCrawlerTreads"
	_amb_treads_player.bus = "Mecha"
	_amb_treads_player.volume_db = -48.0
	add_child(_amb_treads_player)

	_amb_robo_player = AudioStreamPlayer.new()
	_amb_robo_player.name = "AmbRoboGyroLoop"
	_amb_robo_player.bus = "Mecha"
	_amb_robo_player.volume_db = -48.0
	add_child(_amb_robo_player)

	_amb_elev_player = AudioStreamPlayer.new()
	_amb_elev_player.name = "AmbGlassTurbolift"
	_amb_elev_player.bus = "SFX"
	_amb_elev_player.volume_db = -48.0
	add_child(_amb_elev_player)

	# Dedicated Pause/Skip-Synchronized 3-Form Transformation Audio Channels!
	for ti in 6:
		var tp := AudioStreamPlayer.new()
		tp.name = "TransformSfx_%d" % ti
		tp.bus = "Mecha"
		add_child(tp)
		_tf_sfx_pool.append(tp)
	_tf_voice_player = AudioStreamPlayer.new()
	_tf_voice_player.name = "TransformVoicePA"
	_tf_voice_player.bus = "Voice"
	add_child(_tf_voice_player)
	_tf_klaxon_player = AudioStreamPlayer.new()
	_tf_klaxon_player.name = "TransformKlaxonLoop"
	_tf_klaxon_player.bus = "SFX"
	_tf_klaxon_player.volume_db = -10.0
	add_child(_tf_klaxon_player)


func _load_ogg(rel_path: String, loop: bool = false) -> AudioStream:
	var res_path := AUDIO_ROOT + rel_path
	var stream: AudioStream = null
	if ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path)
		if loaded is AudioStream:
			stream = loaded
	if stream == null:
		var abs_path := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			stream = AudioStreamOggVorbis.load_from_file(abs_path)
		elif FileAccess.file_exists(res_path):
			var obuf := FileAccess.get_file_as_bytes(res_path)
			if not obuf.is_empty():
				stream = AudioStreamOggVorbis.load_from_buffer(obuf)
	if stream == null:
		_missing_paths.append(res_path)
		push_warning("SpdSfxEngine: Missing film audio asset: %s" % res_path)
		return null
	if loop and stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_loaded_count += 1
	return stream


func _load_all_film_audio() -> void:
	_loaded_count = 0
	_missing_paths.clear()

	for key in SFX_BANKS:
		var arr: Array[AudioStream] = []
		for rel in SFX_BANKS[key]:
			var st := _load_ogg(str(rel), false)
			if st != null:
				arr.append(st)
		if not arr.is_empty():
			_sfx_streams[key] = arr

	for key in VOICE_BANKS:
		var arr: Array[AudioStream] = []
		for rel in VOICE_BANKS[key]:
			var st := _load_ogg(str(rel), false)
			if st != null:
				arr.append(st)
		if not arr.is_empty():
			_voice_streams[key] = arr

	for key in BGM_TRACKS:
		var st := _load_ogg(str(BGM_TRACKS[key]), true)
		if st != null:
			_bgm_streams[key] = st

	var hq_amb := _load_ogg("ambience/hq_reactor_loop.ogg", true)
	if hq_amb != null:
		_amb_hq_player.stream = hq_amb
		if _amb_elev_player != null:
			_amb_elev_player.stream = hq_amb
	var treads_amb := _load_ogg("ambience/crawler_treads_loop.ogg", true)
	if treads_amb != null:
		_amb_treads_player.stream = treads_amb
	var robo_amb := _load_ogg("ambience/robo_gyro_loop.ogg", true)
	if robo_amb != null:
		_amb_robo_player.stream = robo_amb
	var klax_base := _load_ogg("sfx/tf_hq_klaxon_loop.ogg", false)
	if klax_base != null:
		_tf_klaxon_stream = klax_base.duplicate() as AudioStream
		if _tf_klaxon_stream is AudioStreamOggVorbis:
			(_tf_klaxon_stream as AudioStreamOggVorbis).loop = true
	if _tf_klaxon_stream != null and _tf_klaxon_player != null:
		_tf_klaxon_player.stream = _tf_klaxon_stream


func _pick_variant(bank: Dictionary, key: String) -> AudioStream:
	if not bank.has(key):
		return null
	var arr: Array = bank[key]
	if arr.is_empty():
		return null
	if arr.size() == 1:
		return arr[0] as AudioStream
	var prev: int = int(_last_variant.get(key, -1))
	var idx := randi() % arr.size()
	if idx == prev:
		idx = (idx + 1 + (randi() % (arr.size() - 1))) % arr.size()
	_last_variant[key] = idx
	return arr[idx] as AudioStream


func play_sfx(key: String, volume_db: float = -3.0, pitch_jitter: float = 0.04, base_pitch: float = 1.0, force_mecha_bus: bool = false) -> void:
	if _muted:
		return
	var stream := _pick_variant(_sfx_streams, key)
	if stream == null:
		return

	var now_ms := Time.get_ticks_msec()
	var min_gap := float(MIN_RETRIGGER_S.get(key, 0.025))
	var prev_ms := int(_last_play_ms.get(key, -99999))
	if float(now_ms - prev_ms) * 0.001 < min_gap:
		return
	_last_play_ms[key] = now_ms

	var use_mecha: bool = force_mecha_bus or MECHA_ROUTED_KEYS.has(key)
	var p: AudioStreamPlayer
	if use_mecha and not _mecha_pool.is_empty():
		p = _mecha_pool[_mecha_idx]
		_mecha_idx = (_mecha_idx + 1) % _mecha_pool.size()
	elif not _sfx_pool.is_empty():
		p = _sfx_pool[_sfx_idx]
		_sfx_idx = (_sfx_idx + 1) % _sfx_pool.size()
	else:
		return

	p.stream = stream
	p.volume_db = volume_db
	var jit := randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 0.0
	p.pitch_scale = clampf(base_pitch + jit, 0.55, 1.65)
	p.play()

	# Cinematic auto-duck BGM during iconic show moments
	if key in ["henshin", "dr_henshin", "dr_hybrid_fire", "volcanic_buster_fire", "volcanic_buster", "transform_crawler_robo", "transform_base_crawler"]:
		duck_bgm(-6.5, 2.2)
	elif key in ["judge_guilty", "judge_innocent", "judge_start"]:
		duck_bgm(-8.5, 1.8)


func play_mecha_sfx(key: String, volume_db: float = -1.5, pitch_jitter: float = 0.035, base_pitch: float = 1.0) -> void:
	play_sfx(key, volume_db, pitch_jitter, base_pitch, true)


func play_transform_sfx(key: String, volume_db: float = -1.0, base_pitch: float = 1.0, use_sfx_bus: bool = false) -> void:
	## Synchronized 3-Form Transformation SFX channel (automatically pauses on [P] & kills cleanly on [Space] Skip / [R] Replay!).
	if _muted or _tf_sfx_pool.is_empty():
		return
	var stream := _pick_variant(_sfx_streams, key)
	if stream == null:
		return
	var p := _tf_sfx_pool[_tf_sfx_idx]
	_tf_sfx_idx = (_tf_sfx_idx + 1) % _tf_sfx_pool.size()
	p.bus = "SFX" if use_sfx_bus else ("BGM" if key == "tf_robo_fanfare_complete" else "Mecha")
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = clampf(base_pitch, 0.55, 1.65)
	p.stream_paused = false
	p.play()
	if key in ["tf_robo_fanfare_complete", "tf_robo_visor_eye_glint", "tf_ignition_boom", "tf_robo_blackout_drop"]:
		duck_bgm(-12.0 if key == "tf_robo_blackout_drop" else -8.5, 3.2 if key == "tf_robo_fanfare_complete" else 1.8)


func play_transform_voice(key: String, volume_db: float = 0.5, interrupt: bool = true) -> void:
	## Synchronized 2004 Toei Broadcast Command / Computer PA channel (cleanly respects Pause / Skip / Replay!).
	if _muted or _tf_voice_player == null:
		return
	if not interrupt and _tf_voice_player.playing:
		return
	var stream := _pick_variant(_voice_streams, key)
	if stream == null:
		return
	_tf_voice_player.stream = stream
	_tf_voice_player.volume_db = volume_db
	_tf_voice_player.pitch_scale = 1.0
	_tf_voice_player.stream_paused = false
	_tf_voice_player.play()
	duck_bgm(-8.0, maxf(1.5, stream.get_length() + 0.3))


func set_transform_klaxon(on: bool, volume_db: float = -8.5, pitch_scale: float = 1.0) -> void:
	if _muted or _tf_klaxon_player == null or _tf_klaxon_stream == null:
		return
	if on:
		_tf_klaxon_player.volume_db = volume_db
		_tf_klaxon_player.pitch_scale = pitch_scale
		_tf_klaxon_player.stream_paused = _tf_paused
		if not _tf_klaxon_player.playing:
			_tf_klaxon_player.play()
	else:
		if _tf_klaxon_player.playing:
			_tf_klaxon_player.stop()


func set_transform_audio_paused(p: bool) -> void:
	_tf_paused = p
	for pl in _tf_sfx_pool:
		if pl.playing or pl.stream_paused:
			pl.stream_paused = p
	if _tf_voice_player != null and (_tf_voice_player.playing or _tf_voice_player.stream_paused):
		_tf_voice_player.stream_paused = p
	if _tf_klaxon_player != null and (_tf_klaxon_player.playing or _tf_klaxon_player.stream_paused):
		_tf_klaxon_player.stream_paused = p


func stop_transform_audio(keep_fanfare: bool = false) -> void:
	_tf_paused = false
	for pl in _tf_sfx_pool:
		if keep_fanfare and pl.bus == "BGM" and pl.playing:
			continue
		pl.stream_paused = false
		if pl.playing:
			pl.stop()
	if _tf_voice_player != null and not keep_fanfare:
		_tf_voice_player.stream_paused = false
		if _tf_voice_player.playing:
			_tf_voice_player.stop()
	if _tf_klaxon_player != null:
		_tf_klaxon_player.stream_paused = false
		if _tf_klaxon_player.playing:
			_tf_klaxon_player.stop()


func set_acoustic_zone(zone: int, dt: float) -> void:
	"""Pass 9 Real-Time Acoustic Reverb Engine:
	0 = Outdoor Open City (dry) | 1 = Cavernous HQ Atrium/DekaRoom | 2 = Glass Elevator/Cockpit | 3 = 48m Steel Stairwell Shaft
	"""
	_acoustic_zone = zone
	if _muted or _sfx_reverb == null:
		return
	var tgt_room := 0.18; var tgt_damp := 0.65; var tgt_wet := 0.02; var tgt_dry := 0.99
	match zone:
		1:
			tgt_room = 0.56; tgt_damp = 0.44; tgt_wet = 0.17; tgt_dry = 0.93
		2:
			tgt_room = 0.24; tgt_damp = 0.30; tgt_wet = 0.10; tgt_dry = 0.96
		3:
			tgt_room = 0.72; tgt_damp = 0.34; tgt_wet = 0.23; tgt_dry = 0.90
	if absf(_sfx_reverb.room_size - tgt_room) < 0.002 and absf(_sfx_reverb.wet - tgt_wet) < 0.002 and absf(_sfx_reverb.damping - tgt_damp) < 0.002:
		return
	var k := clampf(dt * 4.5, 0.0, 1.0)
	_sfx_reverb.room_size = lerpf(_sfx_reverb.room_size, tgt_room, k)
	_sfx_reverb.damping = lerpf(_sfx_reverb.damping, tgt_damp, k)
	_sfx_reverb.wet = lerpf(_sfx_reverb.wet, tgt_wet, k)
	_sfx_reverb.dry = lerpf(_sfx_reverb.dry, tgt_dry, k)


func update_elevator_audio(dt: float, vel_mps: float, is_moving: bool, near_cabin: bool) -> void:
	"""Continuous velocity-coupled Glass Turbolift Maglev motor hum (film-extracted OGG pitch-ramped by live kinematic speed)."""
	if _muted or _amb_elev_player == null or _amb_elev_player.stream == null:
		return
	var speed_01 := clampf(absf(vel_mps) / 11.5, 0.0, 1.0)
	var want_db := lerpf(-22.0, -11.5, speed_01) if (is_moving and near_cabin) else -48.0
	var want_p := lerpf(0.84, 1.42, speed_01)
	_amb_elev_vol = lerpf(_amb_elev_vol, want_db, clampf(dt * 7.5, 0.0, 1.0))
	_amb_elev_pitch = lerpf(_amb_elev_pitch, want_p, clampf(dt * 6.0, 0.0, 1.0))
	if _amb_elev_vol > -42.0:
		if not _amb_elev_player.playing:
			_amb_elev_player.play()
		_amb_elev_player.volume_db = _amb_elev_vol
		_amb_elev_player.pitch_scale = _amb_elev_pitch
	elif _amb_elev_player.playing:
		_amb_elev_player.stop()


func play_footstep_surface(surface: String, is_sprinting: bool, is_right_foot: bool = true, is_dekared: bool = false) -> void:
	"""Pass 9/15 Frame-Synced 4-Surface Hero Boot Acoustics (DekaMaster heavy armor vs DekaRed agile combat boots)."""
	if is_dekared:
		var use_metal := (surface == "hq_metal" or surface == "stair_grate" or surface == "glass_elev")
		var dr_key := "dr_step_metal" if use_metal else "dr_step_asphalt"
		var dr_p := 1.00
		var dr_vol := -13.8
		match surface:
			"hq_metal":
				dr_p = 1.02; dr_vol = -12.6
			"stair_grate":
				dr_p = 1.18; dr_vol = -11.8
			"glass_elev":
				dr_p = 1.28; dr_vol = -14.6
			_:
				dr_p = 0.99; dr_vol = -13.6
		if is_sprinting:
			dr_p += 0.07
			dr_vol += 3.2
		dr_p += 0.028 if is_right_foot else -0.028
		play_sfx(dr_key, dr_vol, 0.045, dr_p)
		return
	var base_p := 0.94
	var vol := -14.5
	match surface:
		"hq_metal":
			base_p = 1.16; vol = -13.2
		"stair_grate":
			base_p = 1.30; vol = -12.4
		"glass_elev":
			base_p = 1.38; vol = -15.4
		_:
			base_p = 0.93; vol = -14.5
	if is_sprinting:
		base_p += 0.06
		vol += 3.2
	base_p += 0.025 if is_right_foot else -0.025
	play_sfx("dm_step", vol, 0.045, base_p)


func play_footstep(on_hq_metal: bool, is_sprinting: bool) -> void:
	play_footstep_surface("hq_metal" if on_hq_metal else "asphalt", is_sprinting, true)


func play_voice(key: String, volume_db: float = 0.0, interrupt: bool = true) -> void:
	if _muted or _voice_player == null:
		return
	if not interrupt and _voice_player.playing:
		return
	var stream := _pick_variant(_voice_streams, key)
	if stream == null:
		return
	_voice_player.stream = stream
	_voice_player.volume_db = volume_db
	_voice_player.pitch_scale = 1.0
	_voice_player.play()
	duck_bgm(-7.5, maxf(1.4, stream.get_length() + 0.25))


func duck_bgm(amount_db: float, hold_s: float) -> void:
	_bgm_duck_target = minf(_bgm_duck_target, amount_db)
	_bgm_duck_hold = maxf(_bgm_duck_hold, hold_s)


func set_bgm_state(state_name: String, instant: bool = false) -> void:
	if _muted or state_name == _bgm_state:
		return
	_bgm_state = state_name
	var next_stream: AudioStream = _bgm_streams.get(state_name, null)
	if next_stream == null:
		return

	var old_deck := _bgm_a if _bgm_active_a else _bgm_b
	var new_deck := _bgm_b if _bgm_active_a else _bgm_a
	_bgm_active_a = not _bgm_active_a

	new_deck.stream = next_stream
	new_deck.volume_db = (_bgm_base_db + _bgm_duck_db) if (instant and bgm_enabled) else -60.0
	if bgm_enabled:
		new_deck.play()
	if instant:
		old_deck.stop()
		old_deck.volume_db = -60.0
		_bgm_fade_t = 1.0
	else:
		_bgm_fade_t = 0.0


func toggle_bgm_enabled() -> bool:
	bgm_enabled = not bgm_enabled
	if not bgm_enabled:
		_bgm_a.stop()
		_bgm_b.stop()
	else:
		var cur_deck := _bgm_a if _bgm_active_a else _bgm_b
		var old_deck := _bgm_b if _bgm_active_a else _bgm_a
		old_deck.stop()
		_bgm_fade_t = 1.0
		if cur_deck.stream != null:
			cur_deck.volume_db = _bgm_base_db + _bgm_duck_db
			cur_deck.play()
	return bgm_enabled


func update_mecha_physics(
	dt: float,
	form: int,
	is_piloted: bool,
	speed_kmh: float,
	turbo_active: bool,
	inside_hq_or_bridge: bool,
	reactor_proximity: float = 0.0,
	patgyror_flight_spd: float = -1.0,
) -> void:
	if _muted:
		return

	# 1. Subtle continuous DekaBase HQ / Walkable Bridge Reactor Hum (swells closer to F2 Anubicium Core!)
	var want_hq_db := -48.0
	if inside_hq_or_bridge or (is_piloted and form == 0):
		want_hq_db = lerpf(-17.5, -8.5, clampf(reactor_proximity, 0.0, 1.0))
	_amb_hq_vol = lerpf(_amb_hq_vol, want_hq_db, clampf(dt * 3.0, 0.0, 1.0))
	if _amb_hq_player != null and _amb_hq_player.stream != null:
		if _amb_hq_vol > -42.0:
			if not _amb_hq_player.playing:
				_amb_hq_player.play()
			_amb_hq_player.volume_db = _amb_hq_vol
			_amb_hq_player.pitch_scale = lerpf(0.96, 1.12, clampf(reactor_proximity, 0.0, 1.0))
		elif _amb_hq_player.playing:
			_amb_hq_player.stop()

	# 2. Dynamic Armored DekaBase Crawler Treads & Turbine Loop (speed & Turbo Ram physics!)
	var crawler_active := (form == 1 and (is_piloted or speed_kmh > 2.0))
	var spd_ratio := clampf(speed_kmh / 120.0, 0.0, 1.35)
	var want_treads_db := -48.0
	var want_pitch := 0.80
	if crawler_active:
		if speed_kmh > 3.0:
			want_treads_db = lerpf(-16.0, -4.5 if turbo_active else -7.5, clampf(spd_ratio, 0.0, 1.0))
			want_pitch = lerpf(0.84, 1.34 if turbo_active else 1.15, clampf(spd_ratio, 0.0, 1.0))
		else:
			# Idle fortress turbine rumble while seated in Crawler
			want_treads_db = -21.0
			want_pitch = 0.76
	_amb_treads_vol = lerpf(_amb_treads_vol, want_treads_db, clampf(dt * 5.0, 0.0, 1.0))
	_amb_treads_pitch = lerpf(_amb_treads_pitch, want_pitch, clampf(dt * 4.5, 0.0, 1.0))
	if _amb_treads_player != null and _amb_treads_player.stream != null:
		if _amb_treads_vol > -42.0:
			if not _amb_treads_player.playing:
				_amb_treads_player.play()
			_amb_treads_player.volume_db = _amb_treads_vol
			_amb_treads_player.pitch_scale = _amb_treads_pitch
		elif _amb_treads_player.playing:
			_amb_treads_player.stop()

	# 3. Form 3 (DekaBase Robo 88.5m) Gyro Resonance OR Playable #02 Pat Gyror VTOL Turbine Jet Loop (100% real film OGG!)
	var robo_active := (form == 2 and (is_piloted or inside_hq_or_bridge))
	var pg_flying := patgyror_flight_spd >= 0.0
	var want_robo_db := -48.0
	var want_robo_p := 0.94
	if pg_flying:
		var p_ratio := clampf(patgyror_flight_spd / 260.0, 0.0, 1.15)
		want_robo_db = lerpf(-13.5, -5.2 if turbo_active else -8.0, clampf(p_ratio, 0.0, 1.0))
		want_robo_p = lerpf(1.06, 1.50 if turbo_active else 1.32, clampf(p_ratio, 0.0, 1.0))
	elif robo_active:
		var r_spd := clampf(speed_kmh / 65.0, 0.0, 1.0)
		want_robo_db = lerpf(-18.5, -10.5, r_spd)
		want_robo_p = lerpf(0.92, 1.12, r_spd)
	_amb_robo_vol = lerpf(_amb_robo_vol, want_robo_db, clampf(dt * 4.0, 0.0, 1.0))
	_amb_robo_pitch = lerpf(_amb_robo_pitch, want_robo_p, clampf(dt * 4.0, 0.0, 1.0))
	if _amb_robo_player != null and _amb_robo_player.stream != null:
		if _amb_robo_vol > -42.0:
			if not _amb_robo_player.playing:
				_amb_robo_player.play()
			_amb_robo_player.volume_db = _amb_robo_vol
			_amb_robo_player.pitch_scale = _amb_robo_pitch
		elif _amb_robo_player.playing:
			_amb_robo_player.stop()


func _process(delta: float) -> void:
	if _muted:
		return

	# Auto-ducking envelope for BGM (follows active Japanese voice or dramatic finisher)
	if _voice_player != null and _voice_player.playing:
		_bgm_duck_target = minf(_bgm_duck_target, -7.2)
		_bgm_duck_hold = maxf(_bgm_duck_hold, 0.20)
	if _bgm_duck_hold > 0.0:
		_bgm_duck_hold = maxf(0.0, _bgm_duck_hold - delta)
	else:
		_bgm_duck_target = 0.0

	var duck_spd := 9.0 if _bgm_duck_target < _bgm_duck_db else 2.6
	_bgm_duck_db = lerpf(_bgm_duck_db, _bgm_duck_target, clampf(delta * duck_spd, 0.0, 1.0))

	# Smooth dual-deck BGM crossfade
	var cur_deck := _bgm_a if _bgm_active_a else _bgm_b
	var old_deck := _bgm_b if _bgm_active_a else _bgm_a
	if bgm_enabled:
		if _bgm_fade_t < 1.0:
			_bgm_fade_t = minf(1.0, _bgm_fade_t + delta / maxf(0.1, _bgm_fade_dur))
			var target_db := _bgm_base_db + _bgm_duck_db
			cur_deck.volume_db = lerpf(-44.0, target_db, _bgm_fade_t)
			if old_deck.playing:
				old_deck.volume_db = lerpf(target_db, -48.0, _bgm_fade_t)
				if _bgm_fade_t >= 1.0:
					old_deck.stop()
		elif cur_deck.playing:
			cur_deck.volume_db = _bgm_base_db + _bgm_duck_db


func get_audio_stats() -> Dictionary:
	return {
		"loaded_clips": _loaded_count,
		"missing_count": _missing_paths.size(),
		"missing_paths": _missing_paths,
		"sfx_keys": _sfx_streams.size(),
		"voice_keys": _voice_streams.size(),
		"bgm_tracks": _bgm_streams.size(),
		"active_bgm": _bgm_state,
		"buses": AudioServer.bus_count,
	}
