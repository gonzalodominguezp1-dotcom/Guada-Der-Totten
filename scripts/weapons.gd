extends RefCounted
## Datos y modelos de las armas (pistola M1911 y escopeta de caza de dos
## cañones), con manos y mangas para la vista en primera persona.
## Convención: el arma apunta a -Z; "sight_y" es la altura de la línea de
## mira sobre el origen del modelo, para que al apuntar quede centrada.

const DATA := {
	"pistola": {
		"name": "Pistola M1911",
		"damage": 50.0, "pellets": 1, "mag": 8, "reserve": 80,
		"fire_delay": 0.16, "reload": 1.5, "auto": false,
		"spread_hip": 0.018, "spread_ads": 0.003, "range": 150.0, "falloff": 999.0,
		"recoil": 1.0, "kick": 0.010, "sound": "shot_1911", "pitch": 1.0, "volume": -3.0,
		"cost": 0, "hip": Vector3(0.17, -0.165, -0.40), "ads": Vector3(0.0, -0.054, -0.30),
		"sight_y": 0.0585, "muzzle": Vector3(0, 0.036, -0.19), "ads_fov": 60.0,
	},
	"escopeta": {
		"name": "Escopeta de caza",
		"damage": 75.0, "pellets": 8, "mag": 2, "reserve": 60,
		"fire_delay": 0.28, "reload": 2.4, "auto": false,
		"spread_hip": 0.065, "spread_ads": 0.045, "range": 40.0, "falloff": 9.0,
		"recoil": 1.8, "kick": 0.04, "sound": "shot_pump", "pitch": 0.9, "volume": 0.0,
		"cost": 500, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22),
		"sight_y": 0.059, "muzzle": Vector3(0, 0.03, -0.70), "ads_fov": 62.0,
	},
	# ---- armas de pared y de la caja (estilo World at War)
	"kar98": {
		"name": "Kar98k",
		"damage": 180.0, "pellets": 1, "mag": 5, "reserve": 50,
		"fire_delay": 0.95, "reload": 3.0, "auto": false,
		"spread_hip": 0.03, "spread_ads": 0.0, "range": 200.0, "falloff": 999.0,
		"recoil": 2.0, "kick": 0.045, "sound": "shot_bolt", "pitch": 1.0, "volume": -1.0,
		"cost": 200, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0, "muzzle": Vector3(0, 0.03, -0.78),
		"model": {"recv": 0.2, "barrel": 0.56, "stock": "rifle", "mag": "none", "fore": 0.42, "bolt": true},
	},
	"mp40": {
		"name": "MP40",
		"damage": 45.0, "pellets": 1, "mag": 32, "reserve": 192,
		"fire_delay": 0.1, "reload": 2.3, "auto": true,
		"spread_hip": 0.04, "spread_ads": 0.012, "range": 120.0, "falloff": 999.0,
		"recoil": 0.6, "kick": 0.012, "sound": "shot_smg", "pitch": 1.05, "volume": -4.0,
		"cost": 1000, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0, "muzzle": Vector3(0, 0.03, -0.46),
		"model": {"recv": 0.24, "barrel": 0.2, "stock": "folding", "mag": "stick", "fore": 0.0},
	},
	"thompson": {
		"name": "Thompson",
		"damage": 50.0, "pellets": 1, "mag": 30, "reserve": 180,
		"fire_delay": 0.085, "reload": 2.4, "auto": true,
		"spread_hip": 0.045, "spread_ads": 0.014, "range": 110.0, "falloff": 999.0,
		"recoil": 0.7, "kick": 0.013, "sound": "shot_ppsh", "pitch": 0.95, "volume": -3.5,
		"cost": 1200, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0, "muzzle": Vector3(0, 0.03, -0.5),
		"model": {"recv": 0.24, "barrel": 0.24, "stock": "wood", "mag": "stick", "fore": 0.12, "fins": true},
	},
	"stg44": {
		"name": "StG 44",
		"damage": 70.0, "pellets": 1, "mag": 30, "reserve": 180,
		"fire_delay": 0.11, "reload": 2.6, "auto": true,
		"spread_hip": 0.045, "spread_ads": 0.01, "range": 160.0, "falloff": 999.0,
		"recoil": 0.9, "kick": 0.018, "sound": "shot_sks", "pitch": 1.0, "volume": -2.5,
		"cost": 1200, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0, "muzzle": Vector3(0, 0.03, -0.62),
		"model": {"recv": 0.3, "barrel": 0.3, "stock": "wood", "mag": "curved", "fore": 0.16},
	},
	"mg42": {
		"name": "MG42",
		"damage": 75.0, "pellets": 1, "mag": 125, "reserve": 375,
		"fire_delay": 0.055, "reload": 4.6, "auto": true,
		"spread_hip": 0.07, "spread_ads": 0.025, "range": 160.0, "falloff": 999.0,
		"recoil": 1.0, "kick": 0.02, "sound": "shot_ak", "pitch": 1.15, "volume": -2.0,
		"cost": 0, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0, "muzzle": Vector3(0, 0.03, -0.82),
		"model": {"recv": 0.34, "barrel": 0.46, "stock": "wood", "mag": "drum", "fore": 0.0, "jacket": true},
	},
	# ---- armas modernas con modelo 3D libre (CC0, packs "Flat Guns" de pichuliru)
	#      y disparos grabados de verdad (CC0, "The Free Firearm Sound Library")
	"subfusil": {
		"name": "Subfusil MPX",
		"damage": 55.0, "pellets": 1, "mag": 30, "reserve": 180,
		"fire_delay": 0.075, "reload": 2.2, "auto": true,
		"spread_hip": 0.04, "spread_ads": 0.012, "range": 110.0, "falloff": 999.0,
		"recoil": 0.6, "kick": 0.011, "sound": "shot_smg", "pitch": 1.0, "volume": -4.0,
		"cost": 1300, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "smg_full_west", "len": 0.56, "hands": "long", "muzzle": Vector3(0, 0.029, -0.392),
	},
	"metralleta": {
		"name": "Metralleta de bolsillo",
		"damage": 42.0, "pellets": 1, "mag": 32, "reserve": 192,
		"fire_delay": 0.06, "reload": 1.9, "auto": true,
		"spread_hip": 0.05, "spread_ads": 0.02, "range": 90.0, "falloff": 999.0,
		"recoil": 0.55, "kick": 0.01, "sound": "shot_ppsh", "pitch": 1.05, "volume": -5.0,
		"cost": 1000, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "smg_compact_east", "len": 0.5, "hands": "long", "muzzle": Vector3(0, 0.029, -0.350),
	},
	"ak": {
		"name": "Fusil AK",
		"damage": 95.0, "pellets": 1, "mag": 30, "reserve": 180,
		"fire_delay": 0.1, "reload": 2.6, "auto": true,
		"spread_hip": 0.045, "spread_ads": 0.01, "range": 170.0, "falloff": 999.0,
		"recoil": 1.0, "kick": 0.02, "sound": "shot_ak", "pitch": 1.0, "volume": -2.0,
		"cost": 1600, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "rifle_assault_east", "len": 0.72, "hands": "long", "muzzle": Vector3(0, 0.029, -0.504),
	},
	"carabina": {
		"name": "Carabina M4",
		"damage": 80.0, "pellets": 1, "mag": 30, "reserve": 210,
		"fire_delay": 0.085, "reload": 2.4, "auto": true,
		"spread_hip": 0.04, "spread_ads": 0.008, "range": 170.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_ar", "pitch": 1.0, "volume": -2.5,
		"cost": 1500, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "rifle_assault_west", "len": 0.7, "hands": "long", "muzzle": Vector3(0, 0.029, -0.490),
	},
	"fusil_combate": {
		"name": "Fusil de combate",
		"damage": 130.0, "pellets": 1, "mag": 20, "reserve": 120,
		"fire_delay": 0.12, "reload": 2.7, "auto": true,
		"spread_hip": 0.045, "spread_ads": 0.008, "range": 190.0, "falloff": 999.0,
		"recoil": 1.2, "kick": 0.024, "sound": "shot_ar", "pitch": 0.85, "volume": -1.5,
		"cost": 0, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "rifle_battle_west", "len": 0.8, "hands": "long", "muzzle": Vector3(0, 0.029, -0.560),
	},
	"corredera": {
		"name": "Escopeta de corredera",
		"damage": 120.0, "pellets": 8, "mag": 6, "reserve": 54,
		"fire_delay": 0.75, "reload": 3.0, "auto": false,
		"spread_hip": 0.07, "spread_ads": 0.05, "range": 40.0, "falloff": 9.0,
		"recoil": 2.0, "kick": 0.045, "sound": "shot_pump", "pitch": 1.0, "volume": 0.0,
		"cost": 1500, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "shotgun_pump_east", "len": 0.85, "hands": "long", "muzzle": Vector3(0, 0.029, -0.595),
	},
	"escopeta_auto": {
		"name": "Escopeta automática",
		"damage": 95.0, "pellets": 8, "mag": 10, "reserve": 60,
		"fire_delay": 0.22, "reload": 3.2, "auto": true,
		"spread_hip": 0.075, "spread_ads": 0.055, "range": 38.0, "falloff": 9.0,
		"recoil": 1.6, "kick": 0.035, "sound": "shot_auto12", "pitch": 1.0, "volume": 0.0,
		"cost": 0, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "shotgun_auto_west", "len": 0.78, "hands": "long", "muzzle": Vector3(0, 0.029, -0.546),
	},
	"francotirador": {
		"name": "Rifle de francotirador",
		"damage": 600.0, "pellets": 1, "mag": 5, "reserve": 40,
		"fire_delay": 1.1, "reload": 3.4, "auto": false,
		"spread_hip": 0.06, "spread_ads": 0.0, "range": 300.0, "falloff": 999.0,
		"recoil": 2.4, "kick": 0.05, "sound": "shot_sniper", "pitch": 1.0, "volume": 0.0,
		"cost": 0, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "sniper_rifle_east", "len": 0.95, "hands": "long", "muzzle": Vector3(0, 0.029, -0.665),
	},
	"antimaterial": {
		"name": "Rifle antimaterial",
		"damage": 1500.0, "pellets": 1, "mag": 5, "reserve": 30,
		"fire_delay": 1.4, "reload": 4.0, "auto": false,
		"spread_hip": 0.07, "spread_ads": 0.0, "range": 350.0, "falloff": 999.0,
		"recoil": 3.0, "kick": 0.07, "sound": "shot_sniper", "pitch": 0.7, "volume": 2.0,
		"cost": 0, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "sniper_material_west", "len": 1.05, "hands": "long", "muzzle": Vector3(0, 0.029, -0.735),
	},
	"pistola_auto": {
		"name": "Pistola automática",
		"damage": 60.0, "pellets": 1, "mag": 18, "reserve": 144,
		"fire_delay": 0.07, "reload": 1.6, "auto": true,
		"spread_hip": 0.03, "spread_ads": 0.008, "range": 120.0, "falloff": 999.0,
		"recoil": 0.7, "kick": 0.012, "sound": "shot_ppq", "pitch": 1.0, "volume": -3.0,
		"cost": 0, "box_only": true, "hip": Vector3(0.17, -0.165, -0.40), "ads": Vector3(0.0, -0.054, -0.30), "sight_y": 0.0585, "ads_fov": 60.0,
		"glb": "pistol_full_east", "len": 0.22, "hands": "pistol", "muzzle": Vector3(0, 0.0285, -0.136),
	},
	# ---- arsenal moderno (catálogo del colega: 49 armas; el escudo no está). Modelos CC0 por
	#      categoría; los lanzadores llevan modelo propio y explotan.
	"a_m4a1": {
		"name": "M4A1", "cat": "Fusil de asalto",
		"damage": 75.6, "pellets": 1, "mag": 30, "reserve": 120,
		"fire_delay": 0.095, "reload": 2.2, "auto": true,
		"spread_hip": 0.045, "spread_ads": 0.009, "range": 250.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_ar", "pitch": 1.0, "volume": -2.0,
		"cost": 1200, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "rifle_assault_west", "len": 0.70, "hands": "long", "muzzle": Vector3(0, 0.029, -0.487),
	},
	"a_m16a4": {
		"name": "M16A4", "cat": "Fusil de asalto",
		"damage": 91.8, "pellets": 1, "mag": 30, "reserve": 120,
		"fire_delay": 0.22, "reload": 2.4, "auto": false,
		"spread_hip": 0.045, "spread_ads": 0.009, "range": 280.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_ar", "pitch": 1.0, "volume": -2.0,
		"cost": 1100, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "rifle_assault_east", "len": 0.74, "hands": "long", "muzzle": Vector3(0, 0.029, -0.518),
	},
	"a_scarl": {
		"name": "SCAR-L", "cat": "Fusil de asalto",
		"damage": 94.5, "pellets": 1, "mag": 30, "reserve": 120,
		"fire_delay": 0.105, "reload": 2.3, "auto": true,
		"spread_hip": 0.045, "spread_ads": 0.009, "range": 280.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_ar", "pitch": 1.0, "volume": -2.0,
		"cost": 1300, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "rifle_battle_east", "len": 0.78, "hands": "long", "muzzle": Vector3(0, 0.029, -0.549),
	},
	"a_cm901": {
		"name": "CM901", "cat": "Fusil de asalto",
		"damage": 91.8, "pellets": 1, "mag": 30, "reserve": 120,
		"fire_delay": 0.11, "reload": 2.4, "auto": true,
		"spread_hip": 0.045, "spread_ads": 0.009, "range": 270.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_ar", "pitch": 1.0, "volume": -2.0,
		"cost": 1300, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "rifle_assault_west", "len": 0.70, "hands": "long", "muzzle": Vector3(0, 0.029, -0.487),
	},
	"a_type95": {
		"name": "Type 95", "cat": "Fusil de asalto",
		"damage": 108.0, "pellets": 1, "mag": 30, "reserve": 120,
		"fire_delay": 0.24, "reload": 2.5, "auto": false,
		"spread_hip": 0.045, "spread_ads": 0.009, "range": 300.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_ar", "pitch": 1.0, "volume": -2.0,
		"cost": 1400, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "rifle_assault_east", "len": 0.74, "hands": "long", "muzzle": Vector3(0, 0.029, -0.518),
	},
	"a_g36c": {
		"name": "G36C", "cat": "Fusil de asalto",
		"damage": 81.0, "pellets": 1, "mag": 30, "reserve": 120,
		"fire_delay": 0.1, "reload": 2.3, "auto": true,
		"spread_hip": 0.045, "spread_ads": 0.009, "range": 260.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_ar", "pitch": 1.0, "volume": -2.0,
		"cost": 1250, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "rifle_battle_east", "len": 0.78, "hands": "long", "muzzle": Vector3(0, 0.029, -0.549),
	},
	"a_acr68": {
		"name": "ACR 6.8", "cat": "Fusil de asalto",
		"damage": 86.4, "pellets": 1, "mag": 30, "reserve": 120,
		"fire_delay": 0.1, "reload": 2.2, "auto": true,
		"spread_hip": 0.045, "spread_ads": 0.009, "range": 300.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_ar", "pitch": 1.0, "volume": -2.0,
		"cost": 1600, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "rifle_assault_west", "len": 0.70, "hands": "long", "muzzle": Vector3(0, 0.029, -0.487),
	},
	"a_mk14": {
		"name": "MK14", "cat": "Fusil de asalto",
		"damage": 129.6, "pellets": 1, "mag": 20, "reserve": 80,
		"fire_delay": 0.2, "reload": 2.5, "auto": false,
		"spread_hip": 0.045, "spread_ads": 0.009, "range": 320.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_ar", "pitch": 1.0, "volume": -2.0,
		"cost": 1500, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "rifle_assault_east", "len": 0.74, "hands": "long", "muzzle": Vector3(0, 0.029, -0.518),
	},
	"a_ak47": {
		"name": "AK-47", "cat": "Fusil de asalto",
		"damage": 97.2, "pellets": 1, "mag": 30, "reserve": 120,
		"fire_delay": 0.115, "reload": 2.5, "auto": true,
		"spread_hip": 0.045, "spread_ads": 0.009, "range": 260.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_ak", "pitch": 1.0, "volume": -2.0,
		"cost": 1400, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "rifle_battle_east", "len": 0.78, "hands": "long", "muzzle": Vector3(0, 0.029, -0.549),
	},
	"a_fad": {
		"name": "FAD", "cat": "Fusil de asalto",
		"damage": 81.0, "pellets": 1, "mag": 40, "reserve": 160,
		"fire_delay": 0.085, "reload": 2.4, "auto": true,
		"spread_hip": 0.045, "spread_ads": 0.009, "range": 270.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_ar", "pitch": 1.0, "volume": -2.0,
		"cost": 1500, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "rifle_assault_west", "len": 0.70, "hands": "long", "muzzle": Vector3(0, 0.029, -0.487),
	},
	"a_mp5": {
		"name": "MP5", "cat": "Subfusil",
		"damage": 59.8, "pellets": 1, "mag": 30, "reserve": 120,
		"fire_delay": 0.075, "reload": 2.0, "auto": true,
		"spread_hip": 0.04, "spread_ads": 0.013, "range": 180.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_smg", "pitch": 1.0, "volume": -2.0,
		"cost": 1000, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "smg_full_west", "len": 0.53, "hands": "long", "muzzle": Vector3(0, 0.029, -0.368),
	},
	"a_ump45": {
		"name": "UMP45", "cat": "Subfusil",
		"damage": 87.4, "pellets": 1, "mag": 30, "reserve": 120,
		"fire_delay": 0.11, "reload": 2.1, "auto": true,
		"spread_hip": 0.04, "spread_ads": 0.013, "range": 190.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_smg", "pitch": 1.0, "volume": -2.0,
		"cost": 1100, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "smg_full_east", "len": 0.56, "hands": "long", "muzzle": Vector3(0, 0.029, -0.392),
	},
	"a_pp90m1": {
		"name": "PP90M1", "cat": "Subfusil",
		"damage": 55.2, "pellets": 1, "mag": 32, "reserve": 128,
		"fire_delay": 0.065, "reload": 2.1, "auto": true,
		"spread_hip": 0.04, "spread_ads": 0.013, "range": 170.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_ppsh", "pitch": 1.0, "volume": -2.0,
		"cost": 1300, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "smg_compact_west", "len": 0.59, "hands": "long", "muzzle": Vector3(0, 0.029, -0.416),
	},
	"a_p90": {
		"name": "P90", "cat": "Subfusil",
		"damage": 55.2, "pellets": 1, "mag": 50, "reserve": 200,
		"fire_delay": 0.065, "reload": 2.4, "auto": true,
		"spread_hip": 0.04, "spread_ads": 0.013, "range": 180.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_smg", "pitch": 1.0, "volume": -2.0,
		"cost": 1400, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "smg_full_west", "len": 0.53, "hands": "long", "muzzle": Vector3(0, 0.029, -0.368),
	},
	"a_pm9": {
		"name": "PM-9", "cat": "Subfusil",
		"damage": 55.2, "pellets": 1, "mag": 32, "reserve": 128,
		"fire_delay": 0.06, "reload": 2.0, "auto": true,
		"spread_hip": 0.04, "spread_ads": 0.013, "range": 160.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_smg", "pitch": 1.0, "volume": -2.0,
		"cost": 1100, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "smg_full_east", "len": 0.56, "hands": "long", "muzzle": Vector3(0, 0.029, -0.392),
	},
	"a_mp7": {
		"name": "MP7", "cat": "Subfusil",
		"damage": 57.5, "pellets": 1, "mag": 40, "reserve": 160,
		"fire_delay": 0.06, "reload": 2.1, "auto": true,
		"spread_hip": 0.04, "spread_ads": 0.013, "range": 190.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_smg", "pitch": 1.0, "volume": -2.0,
		"cost": 1500, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "smg_compact_west", "len": 0.59, "hands": "long", "muzzle": Vector3(0, 0.029, -0.416),
	},
	"a_l86lsw": {
		"name": "L86 LSW", "cat": "Ametralladora ligera",
		"damage": 88.4, "pellets": 1, "mag": 100, "reserve": 200,
		"fire_delay": 0.105, "reload": 4.0, "auto": true,
		"spread_hip": 0.06, "spread_ads": 0.014, "range": 300.0, "falloff": 999.0,
		"recoil": 1.1, "kick": 0.016, "sound": "shot_ak", "pitch": 1.0, "volume": -2.0,
		"cost": 1800, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "rifle_battle_west", "len": 0.89, "hands": "long", "muzzle": Vector3(0, 0.029, -0.625),
	},
	"a_mg36": {
		"name": "MG36", "cat": "Ametralladora ligera",
		"damage": 83.2, "pellets": 1, "mag": 100, "reserve": 200,
		"fire_delay": 0.105, "reload": 3.8, "auto": true,
		"spread_hip": 0.06, "spread_ads": 0.014, "range": 290.0, "falloff": 999.0,
		"recoil": 1.1, "kick": 0.016, "sound": "shot_ak", "pitch": 1.0, "volume": -2.0,
		"cost": 1700, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "rifle_battle_east", "len": 0.95, "hands": "long", "muzzle": Vector3(0, 0.029, -0.665),
	},
	"a_pkp": {
		"name": "PKP Pecheneg", "cat": "Ametralladora ligera",
		"damage": 98.8, "pellets": 1, "mag": 100, "reserve": 200,
		"fire_delay": 0.12, "reload": 4.2, "auto": true,
		"spread_hip": 0.06, "spread_ads": 0.014, "range": 320.0, "falloff": 999.0,
		"recoil": 1.1, "kick": 0.016, "sound": "shot_ak", "pitch": 1.0, "volume": -2.0,
		"cost": 1900, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "rifle_battle_west", "len": 1.01, "hands": "long", "muzzle": Vector3(0, 0.029, -0.705),
	},
	"a_mk46": {
		"name": "MK46", "cat": "Ametralladora ligera",
		"damage": 83.2, "pellets": 1, "mag": 100, "reserve": 200,
		"fire_delay": 0.09, "reload": 4.0, "auto": true,
		"spread_hip": 0.06, "spread_ads": 0.014, "range": 300.0, "falloff": 999.0,
		"recoil": 1.1, "kick": 0.016, "sound": "shot_ar", "pitch": 1.0, "volume": -2.0,
		"cost": 1800, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "rifle_battle_east", "len": 0.89, "hands": "long", "muzzle": Vector3(0, 0.029, -0.625),
	},
	"a_m60e4": {
		"name": "M60E4", "cat": "Ametralladora ligera",
		"damage": 104.0, "pellets": 1, "mag": 100, "reserve": 200,
		"fire_delay": 0.14, "reload": 4.5, "auto": true,
		"spread_hip": 0.06, "spread_ads": 0.014, "range": 320.0, "falloff": 999.0,
		"recoil": 1.1, "kick": 0.016, "sound": "shot_ar", "pitch": 1.0, "volume": -2.0,
		"cost": 2000, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "rifle_battle_west", "len": 0.95, "hands": "long", "muzzle": Vector3(0, 0.029, -0.665),
	},
	"a_barrett50": {
		"name": "Barrett .50 CAL", "cat": "Francotirador",
		"damage": 632.5, "pellets": 1, "mag": 10, "reserve": 40,
		"fire_delay": 0.85, "reload": 3.0, "auto": false,
		"spread_hip": 0.07, "spread_ads": 0.0, "range": 400.0, "falloff": 999.0,
		"recoil": 2.4, "kick": 0.05, "sound": "shot_sniper", "pitch": 1.0, "volume": -2.0,
		"cost": 2200, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "sniper_rifle_west", "len": 0.94, "hands": "long", "muzzle": Vector3(0, 0.029, -0.658),
	},
	"a_l118a": {
		"name": "L118A", "cat": "Francotirador",
		"damage": 577.5, "pellets": 1, "mag": 5, "reserve": 30,
		"fire_delay": 1.0, "reload": 2.8, "auto": false,
		"spread_hip": 0.07, "spread_ads": 0.0, "range": 400.0, "falloff": 999.0,
		"recoil": 2.4, "kick": 0.05, "sound": "shot_sniper", "pitch": 1.0, "volume": -2.0,
		"cost": 2000, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "sniper_rifle_east", "len": 1.00, "hands": "long", "muzzle": Vector3(0, 0.029, -0.700),
	},
	"a_dragunov": {
		"name": "Dragunov", "cat": "Francotirador",
		"damage": 495.0, "pellets": 1, "mag": 10, "reserve": 40,
		"fire_delay": 0.45, "reload": 3.0, "auto": false,
		"spread_hip": 0.07, "spread_ads": 0.0, "range": 400.0, "falloff": 999.0,
		"recoil": 2.4, "kick": 0.05, "sound": "shot_sniper", "pitch": 1.0, "volume": -2.0,
		"cost": 1900, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "sniper_material_east", "len": 1.06, "hands": "long", "muzzle": Vector3(0, 0.029, -0.742),
	},
	"a_as50": {
		"name": "AS50", "cat": "Francotirador",
		"damage": 605.0, "pellets": 1, "mag": 5, "reserve": 30,
		"fire_delay": 0.75, "reload": 3.2, "auto": false,
		"spread_hip": 0.07, "spread_ads": 0.0, "range": 400.0, "falloff": 999.0,
		"recoil": 2.4, "kick": 0.05, "sound": "shot_sniper", "pitch": 1.0, "volume": -2.0,
		"cost": 2300, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "sniper_material_west", "len": 0.94, "hands": "long", "muzzle": Vector3(0, 0.029, -0.658),
	},
	"a_rsass": {
		"name": "RSASS", "cat": "Francotirador",
		"damage": 467.5, "pellets": 1, "mag": 20, "reserve": 80,
		"fire_delay": 0.3, "reload": 3.0, "auto": false,
		"spread_hip": 0.07, "spread_ads": 0.0, "range": 400.0, "falloff": 999.0,
		"recoil": 2.4, "kick": 0.05, "sound": "shot_sniper", "pitch": 1.0, "volume": -2.0,
		"cost": 2100, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "sniper_rifle_west", "len": 1.00, "hands": "long", "muzzle": Vector3(0, 0.029, -0.700),
	},
	"a_msr": {
		"name": "MSR", "cat": "Francotirador",
		"damage": 605.0, "pellets": 1, "mag": 5, "reserve": 30,
		"fire_delay": 0.9, "reload": 2.8, "auto": false,
		"spread_hip": 0.07, "spread_ads": 0.0, "range": 400.0, "falloff": 999.0,
		"recoil": 2.4, "kick": 0.05, "sound": "shot_sniper", "pitch": 1.0, "volume": -2.0,
		"cost": 2100, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "sniper_rifle_east", "len": 1.06, "hands": "long", "muzzle": Vector3(0, 0.029, -0.742),
	},
	"a_usas12": {
		"name": "USAS-12", "cat": "Escopeta",
		"damage": 102.0, "pellets": 8, "mag": 8, "reserve": 48,
		"fire_delay": 0.25, "reload": 2.8, "auto": true,
		"spread_hip": 0.075, "spread_ads": 0.05, "range": 65.0, "falloff": 9.0,
		"recoil": 1.9, "kick": 0.04, "sound": "shot_auto12", "pitch": 1.0, "volume": -2.0,
		"cost": 1600, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "shotgun_pump_west", "len": 0.77, "hands": "long", "muzzle": Vector3(0, 0.029, -0.540),
	},
	"a_ksg12": {
		"name": "KSG 12", "cat": "Escopeta",
		"damage": 119.0, "pellets": 8, "mag": 12, "reserve": 48,
		"fire_delay": 0.55, "reload": 3.0, "auto": false,
		"spread_hip": 0.075, "spread_ads": 0.05, "range": 70.0, "falloff": 9.0,
		"recoil": 1.9, "kick": 0.04, "sound": "shot_pump", "pitch": 1.0, "volume": -2.0,
		"cost": 1700, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "shotgun_auto_east", "len": 0.82, "hands": "long", "muzzle": Vector3(0, 0.029, -0.574),
	},
	"a_spas12": {
		"name": "SPAS-12", "cat": "Escopeta",
		"damage": 119.0, "pellets": 8, "mag": 8, "reserve": 48,
		"fire_delay": 0.65, "reload": 2.8, "auto": false,
		"spread_hip": 0.075, "spread_ads": 0.05, "range": 70.0, "falloff": 9.0,
		"recoil": 1.9, "kick": 0.04, "sound": "shot_pump", "pitch": 1.0, "volume": -2.0,
		"cost": 1500, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "shotgun_pump_east", "len": 0.87, "hands": "long", "muzzle": Vector3(0, 0.029, -0.608),
	},
	"a_aa12": {
		"name": "AA-12", "cat": "Escopeta",
		"damage": 85.0, "pellets": 8, "mag": 8, "reserve": 48,
		"fire_delay": 0.18, "reload": 3.0, "auto": true,
		"spread_hip": 0.075, "spread_ads": 0.05, "range": 60.0, "falloff": 9.0,
		"recoil": 1.9, "kick": 0.04, "sound": "shot_auto12", "pitch": 1.0, "volume": -2.0,
		"cost": 1800, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "shotgun_auto_west", "len": 0.77, "hands": "long", "muzzle": Vector3(0, 0.029, -0.540),
	},
	"a_striker": {
		"name": "Striker", "cat": "Escopeta",
		"damage": 110.5, "pellets": 8, "mag": 12, "reserve": 48,
		"fire_delay": 0.3, "reload": 3.0, "auto": false,
		"spread_hip": 0.075, "spread_ads": 0.05, "range": 65.0, "falloff": 9.0,
		"recoil": 1.9, "kick": 0.04, "sound": "shot_auto12", "pitch": 1.0, "volume": -2.0,
		"cost": 1900, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "shotgun_pump_west", "len": 0.82, "hands": "long", "muzzle": Vector3(0, 0.029, -0.574),
	},
	"a_model1887": {
		"name": "Model 1887", "cat": "Escopeta",
		"damage": 153.0, "pellets": 8, "mag": 7, "reserve": 42,
		"fire_delay": 0.8, "reload": 2.8, "auto": false,
		"spread_hip": 0.075, "spread_ads": 0.05, "range": 65.0, "falloff": 9.0,
		"recoil": 1.9, "kick": 0.04, "sound": "shot_pump", "pitch": 1.0, "volume": -2.0,
		"cost": 1600, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "shotgun_auto_east", "len": 0.87, "hands": "long", "muzzle": Vector3(0, 0.029, -0.608),
	},
	"a_usp45": {
		"name": "USP .45", "cat": "Pistola",
		"damage": 66.5, "pellets": 1, "mag": 12, "reserve": 48,
		"fire_delay": 0.22, "reload": 1.6, "auto": false,
		"spread_hip": 0.03, "spread_ads": 0.008, "range": 120.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_ppq", "pitch": 1.0, "volume": -2.0,
		"cost": 500, "box_only": true, "hip": Vector3(0.17, -0.165, -0.40), "ads": Vector3(0.0, -0.054, -0.30), "sight_y": 0.0585, "ads_fov": 60.0,
		"glb": "pistol_full_west", "len": 0.21, "hands": "pistol", "muzzle": Vector3(0, 0.0285, -0.128),
	},
	"a_p99": {
		"name": "P99", "cat": "Pistola",
		"damage": 60.8, "pellets": 1, "mag": 12, "reserve": 48,
		"fire_delay": 0.2, "reload": 1.6, "auto": false,
		"spread_hip": 0.03, "spread_ads": 0.008, "range": 120.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_ppq", "pitch": 1.0, "volume": -2.0,
		"cost": 500, "box_only": true, "hip": Vector3(0.17, -0.165, -0.40), "ads": Vector3(0.0, -0.054, -0.30), "sight_y": 0.0585, "ads_fov": 60.0,
		"glb": "pistol_compact_east", "len": 0.22, "hands": "pistol", "muzzle": Vector3(0, 0.0285, -0.136),
	},
	"a_mp412": {
		"name": "MP412", "cat": "Pistola",
		"damage": 104.5, "pellets": 1, "mag": 6, "reserve": 36,
		"fire_delay": 0.35, "reload": 2.0, "auto": false,
		"spread_hip": 0.03, "spread_ads": 0.008, "range": 130.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_1911", "pitch": 1.0, "volume": -2.0,
		"cost": 650, "box_only": true, "hip": Vector3(0.17, -0.165, -0.40), "ads": Vector3(0.0, -0.054, -0.30), "sight_y": 0.0585, "ads_fov": 60.0,
		"glb": "pistol_full_east", "len": 0.23, "hands": "pistol", "muzzle": Vector3(0, 0.0285, -0.145),
	},
	"a_magnum44": {
		"name": ".44 Magnum", "cat": "Pistola",
		"damage": 123.5, "pellets": 1, "mag": 6, "reserve": 36,
		"fire_delay": 0.4, "reload": 2.0, "auto": false,
		"spread_hip": 0.03, "spread_ads": 0.008, "range": 140.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_1911", "pitch": 1.0, "volume": -2.0,
		"cost": 700, "box_only": true, "hip": Vector3(0.17, -0.165, -0.40), "ads": Vector3(0.0, -0.054, -0.30), "sight_y": 0.0585, "ads_fov": 60.0,
		"glb": "pistol_compact_west", "len": 0.21, "hands": "pistol", "muzzle": Vector3(0, 0.0285, -0.128),
	},
	"a_fiveseven": {
		"name": "Five-seveN", "cat": "Pistola",
		"damage": 53.2, "pellets": 1, "mag": 20, "reserve": 80,
		"fire_delay": 0.16, "reload": 1.8, "auto": false,
		"spread_hip": 0.03, "spread_ads": 0.008, "range": 130.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_ppq", "pitch": 1.0, "volume": -2.0,
		"cost": 650, "box_only": true, "hip": Vector3(0.17, -0.165, -0.40), "ads": Vector3(0.0, -0.054, -0.30), "sight_y": 0.0585, "ads_fov": 60.0,
		"glb": "pistol_full_west", "len": 0.22, "hands": "pistol", "muzzle": Vector3(0, 0.0285, -0.136),
	},
	"a_deserteagle": {
		"name": "Desert Eagle", "cat": "Pistola",
		"damage": 133.0, "pellets": 1, "mag": 7, "reserve": 42,
		"fire_delay": 0.35, "reload": 2.0, "auto": false,
		"spread_hip": 0.03, "spread_ads": 0.008, "range": 140.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_1911", "pitch": 1.0, "volume": -2.0,
		"cost": 750, "box_only": true, "hip": Vector3(0.17, -0.165, -0.40), "ads": Vector3(0.0, -0.054, -0.30), "sight_y": 0.0585, "ads_fov": 60.0,
		"glb": "pistol_compact_east", "len": 0.23, "hands": "pistol", "muzzle": Vector3(0, 0.0285, -0.145),
	},
	"a_fmg9": {
		"name": "FMG9", "cat": "Pistola ametralladora",
		"damage": 52.8, "pellets": 1, "mag": 32, "reserve": 128,
		"fire_delay": 0.065, "reload": 2.0, "auto": true,
		"spread_hip": 0.05, "spread_ads": 0.018, "range": 140.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_ppsh", "pitch": 1.0, "volume": -2.0,
		"cost": 800, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "smg_compact_east", "len": 0.39, "hands": "long", "muzzle": Vector3(0, 0.029, -0.276),
	},
	"a_mp9": {
		"name": "MP9", "cat": "Pistola ametralladora",
		"damage": 52.8, "pellets": 1, "mag": 32, "reserve": 128,
		"fire_delay": 0.065, "reload": 2.0, "auto": true,
		"spread_hip": 0.05, "spread_ads": 0.018, "range": 140.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_ppsh", "pitch": 1.0, "volume": -2.0,
		"cost": 800, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "smg_compact_west", "len": 0.42, "hands": "long", "muzzle": Vector3(0, 0.029, -0.294),
	},
	"a_skorpion": {
		"name": "Skorpion", "cat": "Pistola ametralladora",
		"damage": 55.0, "pellets": 1, "mag": 20, "reserve": 100,
		"fire_delay": 0.07, "reload": 1.9, "auto": true,
		"spread_hip": 0.05, "spread_ads": 0.018, "range": 130.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_ppsh", "pitch": 1.0, "volume": -2.0,
		"cost": 750, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "smg_compact_east", "len": 0.45, "hands": "long", "muzzle": Vector3(0, 0.029, -0.312),
	},
	"a_g18": {
		"name": "G18", "cat": "Pistola ametralladora",
		"damage": 48.4, "pellets": 1, "mag": 20, "reserve": 100,
		"fire_delay": 0.055, "reload": 1.9, "auto": true,
		"spread_hip": 0.05, "spread_ads": 0.018, "range": 130.0, "falloff": 999.0,
		"recoil": 0.8, "kick": 0.016, "sound": "shot_ppsh", "pitch": 1.0, "volume": -2.0,
		"cost": 850, "box_only": true, "hip": Vector3(0.16, -0.18, -0.36), "ads": Vector3(0.0, -0.055, -0.22), "sight_y": 0.059, "ads_fov": 58.0,
		"glb": "smg_compact_west", "len": 0.39, "hands": "long", "muzzle": Vector3(0, 0.029, -0.276),
	},
	"a_smaw": {
		"name": "SMAW", "cat": "Lanzador",
		"damage": 1800.0, "pellets": 1, "mag": 1, "reserve": 3,
		"fire_delay": 1.5, "reload": 2.8, "auto": false,
		"spread_hip": 0.02, "spread_ads": 0.004, "range": 300.0, "falloff": 999.0,
		"recoil": 2.5, "kick": 0.06, "sound": "launcher", "pitch": 1.0, "volume": -2.0,
		"cost": 1800, "box_only": true, "explosive": 6.0, "model_kind": "launcher", "hip": Vector3(0.2, -0.16, -0.32), "ads": Vector3(0.08, -0.1, -0.25), "sight_y": 0.06, "ads_fov": 60.0,
		"launcher": true, "muzzle": Vector3(0, 0.03, -0.75),
	},
	"a_javelin": {
		"name": "Javelin", "cat": "Lanzador",
		"damage": 2160.0, "pellets": 1, "mag": 1, "reserve": 2,
		"fire_delay": 2.0, "reload": 3.2, "auto": false,
		"spread_hip": 0.02, "spread_ads": 0.004, "range": 350.0, "falloff": 999.0,
		"recoil": 2.5, "kick": 0.06, "sound": "launcher", "pitch": 1.0, "volume": -2.0,
		"cost": 2200, "box_only": true, "explosive": 6.0, "model_kind": "launcher", "hip": Vector3(0.2, -0.16, -0.32), "ads": Vector3(0.08, -0.1, -0.25), "sight_y": 0.06, "ads_fov": 60.0,
		"launcher": true, "muzzle": Vector3(0, 0.03, -0.75),
	},
	"a_stinger": {
		"name": "Stinger", "cat": "Lanzador",
		"damage": 1800.0, "pellets": 1, "mag": 1, "reserve": 2,
		"fire_delay": 1.5, "reload": 2.8, "auto": false,
		"spread_hip": 0.02, "spread_ads": 0.004, "range": 350.0, "falloff": 999.0,
		"recoil": 2.5, "kick": 0.06, "sound": "launcher", "pitch": 1.0, "volume": -2.0,
		"cost": 2000, "box_only": true, "explosive": 6.0, "model_kind": "launcher", "hip": Vector3(0.2, -0.16, -0.32), "ads": Vector3(0.08, -0.1, -0.25), "sight_y": 0.06, "ads_fov": 60.0,
		"launcher": true, "muzzle": Vector3(0, 0.03, -0.75),
	},
	"a_xm25": {
		"name": "XM25", "cat": "Lanzador",
		"damage": 1080.0, "pellets": 1, "mag": 4, "reserve": 12,
		"fire_delay": 0.5, "reload": 2.6, "auto": false,
		"spread_hip": 0.02, "spread_ads": 0.004, "range": 250.0, "falloff": 999.0,
		"recoil": 2.5, "kick": 0.06, "sound": "launcher", "pitch": 1.0, "volume": -2.0,
		"cost": 1900, "box_only": true, "explosive": 4.0, "model_kind": "launcher", "hip": Vector3(0.2, -0.16, -0.32), "ads": Vector3(0.08, -0.1, -0.25), "sight_y": 0.06, "ads_fov": 60.0,
		"launcher": true, "muzzle": Vector3(0, 0.03, -0.75),
	},
	"a_m320glm": {
		"name": "M320 GLM", "cat": "Lanzador",
		"damage": 1560.0, "pellets": 1, "mag": 1, "reserve": 4,
		"fire_delay": 1.2, "reload": 2.5, "auto": false,
		"spread_hip": 0.02, "spread_ads": 0.004, "range": 250.0, "falloff": 999.0,
		"recoil": 2.5, "kick": 0.06, "sound": "launcher", "pitch": 1.0, "volume": -2.0,
		"cost": 1800, "box_only": true, "explosive": 6.0, "model_kind": "launcher", "hip": Vector3(0.2, -0.16, -0.32), "ads": Vector3(0.08, -0.1, -0.25), "sight_y": 0.06, "ads_fov": 60.0,
		"launcher": true, "muzzle": Vector3(0, 0.03, -0.75),
	},
	"a_rpg7": {
		"name": "RPG-7", "cat": "Lanzador",
		"damage": 1920.0, "pellets": 1, "mag": 1, "reserve": 4,
		"fire_delay": 1.5, "reload": 2.8, "auto": false,
		"spread_hip": 0.02, "spread_ads": 0.004, "range": 300.0, "falloff": 999.0,
		"recoil": 2.5, "kick": 0.06, "sound": "launcher", "pitch": 1.0, "volume": -2.0,
		"cost": 1700, "box_only": true, "explosive": 6.0, "model_kind": "launcher", "hip": Vector3(0.2, -0.16, -0.32), "ads": Vector3(0.08, -0.1, -0.25), "sight_y": 0.06, "ads_fov": 60.0,
		"launcher": true, "muzzle": Vector3(0, 0.03, -0.75),
	},
	"raygun": {
		"name": "Pistola de Rayos",
		"damage": 1000.0, "pellets": 1, "mag": 20, "reserve": 160,
		"fire_delay": 0.32, "reload": 2.8, "auto": false,
		"spread_hip": 0.012, "spread_ads": 0.002, "range": 120.0, "falloff": 999.0,
		"recoil": 1.2, "kick": 0.015, "sound": "pistol_shot", "pitch": 1.9, "volume": -2.0,
		"cost": 0, "box_only": true, "hip": Vector3(0.17, -0.165, -0.40), "ads": Vector3(0.0, -0.06, -0.30),
		"sight_y": 0.064, "muzzle": Vector3(0, 0.035, -0.26), "ads_fov": 60.0,
	},
	# Arma maravilla del mapa: se monta con 3 piezas en la mesa de trabajo.
	# Ficha del colega de Gonzalo: ráfaga de chorros, daño alto de cerca que baja
	# con la distancia (alcance medio), un solo cargador grande sin reserva.
	# Los zombies que reciben o pisan zurraspa resbalan y "se sienten sucios".
	"zurraspa": {
		"name": "Cañón de Zurraspa",
		"damage": 45.0, "pellets": 3, "mag": 60, "reserve": 0,
		"fire_delay": 0.09, "reload": 2.8, "auto": true,
		"spread_hip": 0.105, "spread_ads": 0.07, "range": 14.0, "falloff": 4.0,
		"min_factor": 0.25,
		"recoil": 0.5, "kick": 0.004, "sound": "zurraspa_spray", "pitch": 1.0, "volume": -6.0,
		"cost": 0, "hip": Vector3(0.17, -0.19, -0.42), "ads": Vector3(0.0, -0.16, -0.36),
		"sight_y": 0.16, "muzzle": Vector3(0, 0.07, -0.33), "ads_fov": 62.0,
		"spray": true, "slip": 2.0, "dirty": 5.0,
		"puddle_cooldown": 0.4, "puddle_radius": 1.8, "puddle_life": 10.0, "puddle_dps": 15.0,
		"pap": "zurraspa_pap",
	},
	# Pack-a-Punch: «¡De la taza al apocalipsis!». Dispara una avalancha que
	# atraviesa a todos los zombies de su camino y deja charcos dorados.
	# [G] = Defecación Nuclear (mata a todos los zombies, 90 s de espera).
	"zurraspa_pap": {
		"name": "Cañón de Zurraspa Dorado",
		"damage": 3000.0, "pellets": 1, "mag": 30, "reserve": 90,
		"fire_delay": 0.55, "reload": 3.2, "auto": true,
		"spread_hip": 0.0, "spread_ads": 0.0, "range": 22.0, "falloff": 999.0,
		"recoil": 1.4, "kick": 0.03, "sound": "avalanche", "pitch": 1.0, "volume": -2.0,
		"cost": 0, "hip": Vector3(0.17, -0.19, -0.42), "ads": Vector3(0.0, -0.16, -0.36),
		"sight_y": 0.16, "muzzle": Vector3(0, 0.07, -0.33), "ads_fov": 62.0,
		"wave": true, "wave_speed": 14.0, "wave_width": 5.0, "wave_height": 3.0, "wave_spacing": 3.0,
		"slip": 3.0, "dirty": 8.0,
		"puddle_radius": 2.5, "puddle_life": 14.0, "puddle_dps": 30.0,
		"nuclear_cooldown": 90.0, "gold": true,
	},
}


static var _pap_cache := {}


## Las armas normales tienen versión Pack-a-Punch automática: "<id>_pap"
## (doble de daño, más munición y camuflaje). Las maravilla la definen a mano.
static func data(id: String) -> Dictionary:
	if DATA.has(id):
		var d: Dictionary = DATA[id]
		if not d.has("pap") and not d.has("gold") and not d.has("spray") and not d.has("wave"):
			if not _pap_cache.has("+" + id):
				var dd := d.duplicate()
				dd["pap"] = id + "_pap"
				_pap_cache["+" + id] = dd
			return _pap_cache["+" + id]
		return d
	if _pap_cache.has(id):
		return _pap_cache[id]
	var base_id := id.trim_suffix("_pap")
	var b: Dictionary = DATA[base_id].duplicate()
	b.erase("pap")
	b["name"] = {"pistola": "Mustang y Sally", "escopeta": "Escopeta del Infierno", "kar98": "Kar98k Armageddon",
		"mp40": "El Afterburner", "thompson": "Gibs-o-matic", "stg44": "Spatz-447 +", "mg42": "Barracuda FU-A11",
		"raygun": "Porter's X2 Ray Gun"}.get(base_id, b["name"] + " +")
	b["damage"] = b["damage"] * 2.0
	b["mag"] = int(b["mag"] * 1.5)
	b["reserve"] = int(b["reserve"] * 1.6)
	b["reload"] = b["reload"] * 0.8
	b["pitch"] = b["pitch"] * 0.85
	b["camo"] = true
	_pap_cache[id] = b
	return b


## Armas que puede dar la caja mágica
static func box_pool() -> Array:
	var out := []
	for id in DATA:
		var d: Dictionary = DATA[id]
		if id == "pistola" or d.has("spray") or d.has("wave") or d.has("gold"):
			continue
		out.append(id)
	return out


# ---------------------------------------------------------------- materiales

static var _mats := {}


static func _mat(key: String) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var fn := FastNoiseLite.new()
	fn.frequency = 0.05
	var nt := NoiseTexture2D.new()
	nt.noise = fn
	nt.width = 128
	nt.height = 128
	nt.seamless = true
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.8, 0.8, 0.8))
	ramp.set_color(1, Color(1, 1, 1))
	nt.color_ramp = ramp
	var m := StandardMaterial3D.new()
	match key:
		"blued":
			m.albedo_color = Color(0.13, 0.135, 0.15)
			m.metallic = 0.85
			m.roughness = 0.32
		"blued_dark":
			m.albedo_color = Color(0.06, 0.06, 0.065)
			m.metallic = 0.7
			m.roughness = 0.45
		"bore":
			m.albedo_color = Color(0.0, 0.0, 0.0)
			m.roughness = 1.0
		"silver":
			m.albedo_color = Color(0.55, 0.55, 0.57)
			m.metallic = 1.0
			m.roughness = 0.3
			m.albedo_texture = nt
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(40, 40, 40)
		"walnut":
			m.albedo_color = Color(0.36, 0.17, 0.08)
			m.roughness = 0.45
			m.albedo_texture = nt
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(6, 60, 6)
		"grip":
			m.albedo_color = Color(0.30, 0.14, 0.07)
			m.roughness = 0.7
			m.albedo_texture = nt
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(120, 120, 120)
		"dot":
			m.albedo_color = Color(0.9, 0.95, 0.85)
			m.emission_enabled = true
			m.emission = Color(0.6, 0.9, 0.6)
			m.emission_energy_multiplier = 0.6
		"skin":
			# guantes de cuero oscuro (quedan mejor que la piel con formas simples)
			m.albedo_color = Color(0.11, 0.085, 0.065)
			m.roughness = 0.55
			m.albedo_texture = nt
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(30, 30, 30)
		"knuckle":
			m.albedo_color = Color(0.08, 0.06, 0.05)
			m.roughness = 0.6
		"nail":
			m.albedo_color = Color(0.72, 0.6, 0.55)
			m.roughness = 0.3
		"sleeve":
			m.albedo_color = Color(0.15, 0.17, 0.11)
			m.roughness = 0.95
			m.albedo_texture = nt
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(25, 25, 25)
		"cuff":
			m.albedo_color = Color(0.11, 0.12, 0.08)
			m.roughness = 0.95
		"rubber":
			m.albedo_color = Color(0.05, 0.05, 0.05)
			m.roughness = 0.9
		"zurraspa":
			m.albedo_color = Color(0.24, 0.13, 0.05)
			m.roughness = 0.25
		"cotton":
			m.albedo_color = Color(0.86, 0.84, 0.78)
			m.roughness = 0.95
			m.albedo_texture = nt
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(40, 40, 40)
		"elastic":
			m.albedo_color = Color(0.25, 0.3, 0.55)
			m.roughness = 0.8
		"plastic":
			m.albedo_color = Color(0.62, 0.58, 0.50)
			m.roughness = 0.55
		"plastic_dark":
			m.albedo_color = Color(0.12, 0.11, 0.10)
			m.roughness = 0.5
		"crt":
			m.albedo_color = Color(0.10, 0.14, 0.10)
			m.roughness = 0.08
			m.emission_enabled = true
			m.emission = Color(0.45, 0.30, 0.10)
			m.emission_energy_multiplier = 1.2
		"gold":
			# poco metálico: en Compatibilidad no hay reflejos y el oro puro sale negro
			m.albedo_color = Color(1.0, 0.76, 0.18)
			m.metallic = 0.45
			m.roughness = 0.3
			m.emission_enabled = true
			m.emission = Color(0.55, 0.38, 0.05)
			m.emission_energy_multiplier = 0.35
		"gold_crt":
			m.albedo_color = Color(1.0, 0.82, 0.15)
			m.metallic = 1.0
			m.roughness = 0.2
			m.emission_enabled = true
			m.emission = Color(1.0, 0.82, 0.15)
			m.emission_energy_multiplier = 2.5
		"camo":
			m.albedo_color = Color(0.38, 0.24, 0.62)
			m.metallic = 0.4
			m.roughness = 0.35
			m.albedo_texture = nt
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(30, 30, 30)
			m.emission_enabled = true
			m.emission = Color(0.25, 0.1, 0.5)
			m.emission_energy_multiplier = 0.4
		"camo_dark":
			m.albedo_color = Color(0.16, 0.1, 0.3)
			m.metallic = 0.4
			m.roughness = 0.4
			m.albedo_texture = nt
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(30, 30, 30)
		"ray_body":
			m.albedo_color = Color(0.55, 0.57, 0.6)
			m.metallic = 0.7
			m.roughness = 0.3
		"ray_glow":
			m.albedo_color = Color(1.0, 0.15, 0.1)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.1, 0.05)
			m.emission_energy_multiplier = 2.0
		"copper":
			m.albedo_color = Color(0.72, 0.40, 0.22)
			m.metallic = 1.0
			m.roughness = 0.3
		"bulb":
			m.albedo_color = Color(0.45, 0.25, 0.08, 0.75)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.05
			m.emission_enabled = true
			m.emission = Color(0.5, 0.28, 0.08)
			m.emission_energy_multiplier = 0.8
	_mats[key] = m
	return m


# ---------------------------------------------------------------- primitivas

static func _add(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _box(parent: Node3D, size: Vector3, pos: Vector3, key: String, rot := Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _add(parent, bm, pos, _mat(key), rot)


## Cilindro a lo largo de Z (cañones, bocachas)
static func _tube(parent: Node3D, r: float, length: float, pos: Vector3, key: String, seg := 20) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = length
	cm.radial_segments = seg
	cm.rings = 1
	return _add(parent, cm, pos, _mat(key), Vector3(PI * 0.5, 0, 0))


## Cápsula entre dos puntos (dedos, antebrazos, culata redondeada...)
static func _limb(parent: Node3D, a: Vector3, b: Vector3, r: float, key: String, flat := 1.0) -> MeshInstance3D:
	var d := b - a
	var L := d.length()
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = L + r * 2.0
	cm.radial_segments = 14
	cm.rings = 6
	var y := d / L
	var x := y.cross(Vector3.FORWARD)
	if x.length() < 0.01:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y).normalized()
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = _mat(key)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = Transform3D(Basis(x * flat, y, z), (a + b) * 0.5)
	parent.add_child(mi)
	return mi


static func _sphere(parent: Node3D, r: float, pos: Vector3, key: String, scl := Vector3.ONE) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 14
	sm.rings = 7
	return _add(parent, sm, pos, _mat(key), Vector3.ZERO, scl)


## Dedo de tres falanges que sigue los puntos dados
static func _finger(parent: Node3D, pts: Array, r: float) -> void:
	for i in pts.size() - 1:
		_limb(parent, pts[i], pts[i + 1], r * (1.0 - 0.08 * i), "skin")
		_sphere(parent, r * 1.02 * (1.0 - 0.08 * i), pts[i], "knuckle")
	var tip: Vector3 = pts[pts.size() - 1]
	_sphere(parent, r * 0.8, tip, "skin")


# ---------------------------------------------------------------- modelos

static func build_model(id: String, with_hands := false) -> Node3D:
	var root := Node3D.new()
	root.name = id
	match id:
		"pistola":
			_pistol(root)
			if with_hands:
				_pistol_hands(root)
		"escopeta":
			_shotgun(root)
			if with_hands:
				_shotgun_hands(root)
		"raygun":
			_raygun(root)
			if with_hands:
				_pistol_hands(root)
		"zurraspa", "zurraspa_pap":
			_zurraspa(root)
			if id == "zurraspa_pap":
				_gild(root)
			if with_hands:
				_pistol_hands(root)
		_:
			if id.ends_with("_pap") and DATA.has(id.trim_suffix("_pap")):
				root.free()
				var inner := build_model(id.trim_suffix("_pap"), with_hands)
				inner.name = id
				_camo(inner)
				return inner
			elif DATA.has(id) and DATA[id].has("launcher"):
				_launcher(root)
				if with_hands:
					_shotgun_hands(root)
			elif DATA.has(id) and DATA[id].has("glb"):
				var gd: Dictionary = DATA[id]
				_glb_gun(root, gd["glb"], gd["len"], gd["sight_y"], gd["hands"] == "pistol")
				if with_hands:
					if gd["hands"] == "pistol":
						_pistol_hands(root)
					else:
						_shotgun_hands(root)
			elif DATA.has(id) and DATA[id].has("model"):
				_longgun(root, DATA[id]["model"])
				if with_hands:
					_shotgun_hands(root)
	return root


## Lanzacohetes genérico: tubo verde oliva con mira, empuñadura y cohete asomando
static func _launcher(root: Node3D) -> void:
	var olive := StandardMaterial3D.new()
	olive.albedo_color = Color(0.24, 0.27, 0.16)
	olive.roughness = 0.7
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.06, 0.06, 0.07)
	dark.roughness = 0.5
	var tube := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.055
	cm.bottom_radius = 0.055
	cm.height = 1.05
	tube.mesh = cm
	tube.material_override = olive
	tube.rotation.x = PI * 0.5
	tube.position = Vector3(0, 0.0, -0.2)
	root.add_child(tube)
	for z in [-0.72, 0.32]:
		var ring := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.068
		rm.bottom_radius = 0.068
		rm.height = 0.06
		ring.mesh = rm
		ring.material_override = dark
		ring.rotation.x = PI * 0.5
		ring.position = Vector3(0, 0, z)
		root.add_child(ring)
	var tip := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.0
	tm.bottom_radius = 0.05
	tm.height = 0.16
	tip.mesh = tm
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.5, 0.12, 0.08)
	tip.material_override = red
	tip.rotation.x = -PI * 0.5
	tip.position = Vector3(0, 0, -0.8)
	root.add_child(tip)
	for spec in [[Vector3(0.05, 0.06, 0.1), Vector3(0, 0.08, -0.05)], [Vector3(0.035, 0.12, 0.05), Vector3(0, -0.1, 0.0)], [Vector3(0.035, 0.12, 0.05), Vector3(0, -0.1, -0.3)]]:
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = spec[0]
		b.mesh = bm
		b.material_override = dark
		b.position = spec[1]
		root.add_child(b)
	root.set_meta("glb", true)


## Arma con modelo .glb (assets/weapons): se escala a "len" metros, cañón hacia -Z,
## centrada en X y con la parte de arriba en la línea de mira.
static var _glb_cache := {}

static func _glb_gun(root: Node3D, file: String, length: float, sight_y: float, pistol: bool) -> void:
	if not _glb_cache.has(file):
		_glb_cache[file] = load("res://assets/weapons/" + file + ".glb")
	var sc: PackedScene = _glb_cache[file]
	if sc == null:
		return
	var m: Node3D = sc.instantiate()
	m.name = "glb"
	var box := _glb_aabb(m, Transform3D.IDENTITY)
	var k := length / maxf(box.size.z, 0.01)
	var front := length * (0.62 if pistol else 0.7)
	m.scale = Vector3.ONE * k
	m.position = Vector3(-box.get_center().x * k, sight_y + 0.004 - box.end.y * k, -front - box.position.z * k)
	root.add_child(m)
	root.set_meta("glb", true)


static func _glb_aabb(n: Node, xf: Transform3D) -> AABB:
	var t := xf
	if n is Node3D:
		t = xf * (n as Node3D).transform
	var out := AABB()
	var first := true
	if n is MeshInstance3D:
		out = t * (n as MeshInstance3D).get_aabb()
		first = false
	for c in n.get_children():
		var b := _glb_aabb(c, t)
		if b.size != Vector3.ZERO:
			out = b if first else out.merge(b)
			first = false
	return out


## Camuflaje del Pack-a-Punch para las armas normales (como en WaW)
static func _camo(root: Node3D) -> void:
	if root.has_meta("glb"):
		var st: Array = [root]
		while not st.is_empty():
			var g: Node = st.pop_back()
			if g is MeshInstance3D:
				(g as MeshInstance3D).material_override = _mat("camo")
			st.append_array(g.get_children())
		return
	var swap := {_mat("blued"): _mat("camo"), _mat("blued_dark"): _mat("camo_dark"), _mat("silver"): _mat("camo"),
		_mat("ray_body"): _mat("camo")}
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and swap.has(n.material_override):
			n.material_override = swap[n.material_override]
		stack.append_array(n.get_children())


## Arma larga genérica: cajón, cañón, culata, cargador y miras.
## La línea de mira queda a y = 0.059 (como la escopeta) para que cuadre al apuntar.
static func _longgun(root: Node3D, m: Dictionary) -> void:
	var recv: float = m["recv"]
	var barrel: float = m["barrel"]
	var zr := -recv * 0.5 + 0.03
	# cajón
	_box(root, Vector3(0.042, 0.05, recv), Vector3(0, 0.025, zr), "blued")
	_box(root, Vector3(0.03, 0.012, recv * 0.9), Vector3(0, 0.054, zr), "blued_dark")
	# cañón
	var zb := 0.03 - recv
	if m.get("jacket", false):
		_tube(root, 0.02, barrel * 0.8, Vector3(0, 0.03, zb - barrel * 0.4), "blued_dark", 10)
		for k in 6:
			_box(root, Vector3(0.042, 0.012, 0.03), Vector3(0, 0.03, zb - 0.05 - k * barrel * 0.12), "bore")
	_tube(root, 0.011, barrel, Vector3(0, 0.03, zb - barrel * 0.5), "blued", 14)
	_tube(root, 0.008, 0.012, Vector3(0, 0.03, zb - barrel), "bore", 10)
	if m.get("fins", false):
		for k in 5:
			_tube(root, 0.016, 0.006, Vector3(0, 0.03, zb - 0.03 - k * 0.025), "blued_dark", 12)
	# miras (punto a 0.059)
	_box(root, Vector3(0.004, 0.012, 0.006), Vector3(0, 0.053, zb - barrel + 0.02), "blued_dark")
	_sphere(root, 0.003, Vector3(0, 0.059, zb - barrel + 0.02), "silver")
	_box(root, Vector3(0.026, 0.01, 0.01), Vector3(0, 0.061, 0.0), "blued_dark")
	# guardamanos de madera
	var fore: float = m.get("fore", 0.0)
	if fore > 0.0:
		_limb(root, Vector3(0, 0.012, zb + 0.02), Vector3(0, 0.012, zb + 0.02 - fore), 0.021, "walnut", 1.15)
	# cerrojo
	if m.get("bolt", false):
		_box(root, Vector3(0.05, 0.008, 0.008), Vector3(0.03, 0.045, 0.0), "silver")
		_sphere(root, 0.009, Vector3(0.055, 0.045, 0.0), "silver")
	# cargador
	match str(m.get("mag", "none")):
		"stick":
			_box(root, Vector3(0.022, 0.15, 0.034), Vector3(0, -0.07, zr - recv * 0.25), "blued_dark")
		"curved":
			_box(root, Vector3(0.022, 0.08, 0.04), Vector3(0, -0.035, zr - recv * 0.2), "blued_dark", Vector3(-0.15, 0, 0))
			_box(root, Vector3(0.022, 0.08, 0.04), Vector3(0, -0.105, zr - recv * 0.2 - 0.02), "blued_dark", Vector3(-0.4, 0, 0))
		"drum":
			_tube(root, 0.055, 0.05, Vector3(-0.045, -0.02, zr), "blued_dark", 16)
	# empuñadura de pistola y gatillo
	_box(root, Vector3(0.03, 0.09, 0.034), Vector3(0, -0.04, 0.06), "grip", Vector3(0.25, 0, 0))
	_box(root, Vector3(0.008, 0.005, 0.06), Vector3(0, -0.02, 0.01), "blued")
	# culata
	match str(m.get("stock", "wood")):
		"wood":
			_limb(root, Vector3(0, 0.0, 0.08), Vector3(0, -0.045, 0.36), 0.026, "walnut", 0.8)
			_box(root, Vector3(0.04, 0.1, 0.02), Vector3(0, -0.045, 0.37), "rubber", Vector3(-0.1, 0, 0))
		"rifle":
			_limb(root, Vector3(0, 0.005, -0.04), Vector3(0, -0.02, 0.12), 0.022, "walnut", 1.0)
			_limb(root, Vector3(0, -0.02, 0.12), Vector3(0, -0.06, 0.38), 0.03, "walnut", 0.8)
		"folding":
			_box(root, Vector3(0.008, 0.008, 0.28), Vector3(0.016, 0.0, 0.2), "blued_dark", Vector3(0.1, 0, 0))
			_box(root, Vector3(0.008, 0.008, 0.28), Vector3(-0.016, 0.0, 0.2), "blued_dark", Vector3(0.1, 0, 0))
			_box(root, Vector3(0.04, 0.07, 0.012), Vector3(0, -0.02, 0.34), "blued_dark")


## Pistola de Rayos: cuerpo rechoncho con aletas y anillos rojos
static func _raygun(root: Node3D) -> void:
	_box(root, Vector3(0.036, 0.05, 0.14), Vector3(0, 0.03, -0.04), "ray_body")
	_tube(root, 0.024, 0.14, Vector3(0, 0.035, -0.17), "ray_body", 16)
	for k in 3:
		_tube(root, 0.03, 0.012, Vector3(0, 0.035, -0.13 - k * 0.04), "ray_glow", 16)
	_tube(root, 0.012, 0.02, Vector3(0, 0.035, -0.25), "ray_glow", 12)
	for x in [-0.03, 0.03]:
		_box(root, Vector3(0.012, 0.05, 0.07), Vector3(x, 0.03, -0.06), "ray_body", Vector3(0.0, 0, 0.3 * signf(x)))
	_box(root, Vector3(0.004, 0.01, 0.006), Vector3(0, 0.059, -0.22), "blued_dark")
	_sphere(root, 0.003, Vector3(0, 0.064, -0.22), "ray_glow")
	_box(root, Vector3(0.026, 0.01, 0.01), Vector3(0, 0.066, 0.02), "blued_dark")
	_box(root, Vector3(0.03, 0.1, 0.035), Vector3(0, -0.035, 0.03), "grip", Vector3(0.25, 0, 0))


static func _pistol(root: Node3D) -> void:
	# Corredera (se anima al disparar)
	var slide := Node3D.new()
	slide.name = "slide"
	root.add_child(slide)
	_box(slide, Vector3(0.029, 0.026, 0.218), Vector3(0, 0.034, -0.064), "blued")
	_tube(slide, 0.0145, 0.218, Vector3(0, 0.0405, -0.064), "blued", 18)       # lomo redondeado
	_box(slide, Vector3(0.024, 0.004, 0.2), Vector3(0, 0.0545, -0.066), "blued")  # canal de mira
	for k in 9:
		_box(slide, Vector3(0.0305, 0.02, 0.0018), Vector3(0, 0.036, 0.008 + k * 0.0042), "blued_dark")
	_box(slide, Vector3(0.002, 0.011, 0.034), Vector3(0.0148, 0.042, -0.03), "bore")     # ventana de expulsión
	_tube(slide, 0.0098, 0.012, Vector3(0, 0.0345, -0.17), "blued", 18)        # casquillo del cañón
	_tube(slide, 0.0052, 0.014, Vector3(0, 0.0345, -0.1708), "bore", 12)       # ánima
	# Miras de tres puntos
	_box(slide, Vector3(0.0036, 0.009, 0.012), Vector3(0, 0.0545, -0.162), "blued_dark")
	_sphere(slide, 0.0013, Vector3(0, 0.0555, -0.1555), "dot")
	for x in [-0.0055, 0.0055]:
		_box(slide, Vector3(0.0045, 0.009, 0.009), Vector3(x, 0.0545, 0.032), "blued_dark")
		_sphere(slide, 0.0012, Vector3(x, 0.0555, 0.0368), "dot")
	_box(slide, Vector3(0.016, 0.004, 0.009), Vector3(0, 0.0505, 0.032), "blued_dark")
	# Armazón
	_box(root, Vector3(0.027, 0.02, 0.168), Vector3(0, 0.012, -0.058), "blued")
	_box(root, Vector3(0.025, 0.014, 0.06), Vector3(0, 0.006, -0.138), "blued")     # guardapolvo
	_box(root, Vector3(0.006, 0.006, 0.02), Vector3(-0.0155, 0.022, -0.035), "blued_dark")  # retén de corredera
	# Guardamonte y gatillo
	_box(root, Vector3(0.008, 0.004, 0.052), Vector3(0, -0.026, -0.04), "blued")
	_box(root, Vector3(0.008, 0.03, 0.004), Vector3(0, -0.012, -0.066), "blued", Vector3(0.25, 0, 0))
	_box(root, Vector3(0.006, 0.018, 0.006), Vector3(0, -0.008, -0.03), "silver", Vector3(-0.2, 0, 0))
	# Empuñadura con cachas de nogal estriadas
	var gr := Node3D.new()
	gr.position = Vector3(0, -0.012, 0.012)
	gr.rotation.x = -0.21
	root.add_child(gr)
	_box(gr, Vector3(0.027, 0.112, 0.054), Vector3(0, -0.048, 0.0), "blued")
	for side in [-1.0, 1.0]:
		_box(gr, Vector3(0.005, 0.092, 0.044), Vector3(side * 0.0158, -0.044, 0.0), "grip")
		_sphere(gr, 0.0028, Vector3(side * 0.0185, -0.012, 0.0), "silver")
		_sphere(gr, 0.0028, Vector3(side * 0.0185, -0.078, 0.0), "silver")
	_box(gr, Vector3(0.026, 0.008, 0.052), Vector3(0, -0.106, 0.0), "blued_dark")    # base del cargador
	_box(gr, Vector3(0.022, 0.09, 0.008), Vector3(0, -0.045, 0.028), "blued_dark")   # seguro de empuñadura
	# Cola de castor y martillo
	_box(root, Vector3(0.024, 0.008, 0.026), Vector3(0, 0.022, 0.05), "blued")
	_tube(root, 0.0065, 0.006, Vector3(0, 0.03, 0.046), "blued_dark", 12)


static func _pistol_hands(root: Node3D) -> void:
	var h := Node3D.new()
	h.name = "manos"
	root.add_child(h)
	# Mano derecha empuñando
	_limb(h, Vector3(0.022, -0.05, 0.03), Vector3(0.024, -0.085, 0.02), 0.026, "skin", 0.75)    # palma
	_limb(h, Vector3(0.022, -0.06, 0.05), Vector3(0.04, -0.13, 0.1), 0.03, "skin")               # muñeca
	_limb(h, Vector3(0.04, -0.13, 0.1), Vector3(0.09, -0.36, 0.2), 0.038, "sleeve")             # antebrazo
	_limb(h, Vector3(0.038, -0.125, 0.098), Vector3(0.05, -0.17, 0.12), 0.042, "cuff")
	for i in 3:
		var y := -0.04 - i * 0.022
		_finger(h, [Vector3(0.02, y, 0.0), Vector3(0.012, y - 0.003, -0.03), Vector3(-0.006, y - 0.004, -0.035), Vector3(-0.018, y - 0.004, -0.02)], 0.0085)
	# índice fuera del gatillo, apoyado en el armazón
	_finger(h, [Vector3(0.018, -0.008, -0.01), Vector3(0.017, -0.004, -0.045), Vector3(0.016, -0.002, -0.075)], 0.0082)
	# pulgar derecho por encima del pulgar izquierdo
	_finger(h, [Vector3(0.004, -0.02, 0.035), Vector3(-0.012, -0.004, 0.0), Vector3(-0.018, 0.002, -0.03)], 0.0095)
	# Mano izquierda de apoyo
	_limb(h, Vector3(-0.03, -0.06, 0.02), Vector3(-0.026, -0.1, 0.0), 0.027, "skin", 0.75)
	_limb(h, Vector3(-0.032, -0.08, 0.03), Vector3(-0.06, -0.15, 0.08), 0.03, "skin")
	_limb(h, Vector3(-0.06, -0.15, 0.08), Vector3(-0.14, -0.38, 0.18), 0.038, "sleeve")
	_limb(h, Vector3(-0.058, -0.145, 0.078), Vector3(-0.074, -0.19, 0.1), 0.042, "cuff")
	for i in 3:
		var y := -0.05 - i * 0.021
		_finger(h, [Vector3(-0.03, y, -0.01), Vector3(-0.022, y - 0.002, -0.042), Vector3(0.0, y - 0.004, -0.05), Vector3(0.018, y - 0.004, -0.04)], 0.0085)
	_finger(h, [Vector3(-0.03, -0.035, 0.0), Vector3(-0.022, -0.012, -0.03), Vector3(-0.019, -0.005, -0.06)], 0.0092)


static func _shotgun(root: Node3D) -> void:
	# Dos cañones yuxtapuestos con banda
	for x in [-0.0165, 0.0165]:
		_tube(root, 0.0162, 0.64, Vector3(x, 0.03, -0.37), "blued", 20)
		_tube(root, 0.0118, 0.012, Vector3(x, 0.03, -0.687), "bore", 14)
	_box(root, Vector3(0.012, 0.009, 0.62), Vector3(0, 0.0495, -0.37), "blued_dark")
	_sphere(root, 0.0028, Vector3(0, 0.0565, -0.675), "silver")       # punto de mira
	_box(root, Vector3(0.02, 0.012, 0.6), Vector3(0, 0.012, -0.37), "blued_dark")
	# Guardamanos de nogal
	_limb(root, Vector3(0, 0.006, -0.12), Vector3(0, 0.006, -0.33), 0.024, "walnut", 1.1)
	# Báscula grabada
	_box(root, Vector3(0.056, 0.058, 0.12), Vector3(0, 0.02, -0.02), "silver")
	_box(root, Vector3(0.058, 0.02, 0.1), Vector3(0, 0.0, -0.02), "silver")
	_box(root, Vector3(0.012, 0.024, 0.03), Vector3(0, 0.058, 0.035), "blued_dark", Vector3(0.6, 0, 0))   # palanca
	for x in [-0.009, 0.009]:
		_box(root, Vector3(0.006, 0.014, 0.012), Vector3(x, 0.05, 0.05), "blued_dark", Vector3(0.5, 0, 0))   # martillos
	# Guardamonte y gatillos
	_box(root, Vector3(0.01, 0.005, 0.075), Vector3(0, -0.03, 0.02), "blued")
	_box(root, Vector3(0.006, 0.02, 0.006), Vector3(0, -0.016, 0.01), "silver", Vector3(-0.2, 0, 0))
	_box(root, Vector3(0.006, 0.02, 0.006), Vector3(0, -0.016, 0.03), "silver", Vector3(-0.2, 0, 0))
	# Culata con garganta de pistola
	_limb(root, Vector3(0, -0.005, 0.06), Vector3(0, -0.04, 0.14), 0.022, "walnut", 1.0)
	_limb(root, Vector3(0, -0.035, 0.12), Vector3(0, -0.075, 0.36), 0.03, "walnut", 0.85)
	_limb(root, Vector3(0, 0.0, 0.1), Vector3(0, -0.03, 0.36), 0.024, "walnut", 0.85)
	_box(root, Vector3(0.042, 0.11, 0.02), Vector3(0, -0.055, 0.385), "rubber", Vector3(-0.15, 0, 0))


static func _shotgun_hands(root: Node3D) -> void:
	var h := Node3D.new()
	h.name = "manos"
	root.add_child(h)
	# Derecha en la garganta de la culata
	_limb(h, Vector3(0.022, -0.035, 0.11), Vector3(0.02, -0.06, 0.13), 0.028, "skin", 0.75)
	_limb(h, Vector3(0.025, -0.05, 0.14), Vector3(0.05, -0.12, 0.19), 0.031, "skin")
	_limb(h, Vector3(0.05, -0.12, 0.19), Vector3(0.11, -0.36, 0.28), 0.04, "sleeve")
	_limb(h, Vector3(0.048, -0.115, 0.188), Vector3(0.062, -0.16, 0.21), 0.044, "cuff")
	for i in 3:
		var y := -0.03 - i * 0.022
		_finger(h, [Vector3(0.02, y, 0.11), Vector3(0.012, y - 0.004, 0.085), Vector3(-0.008, y - 0.006, 0.08), Vector3(-0.02, y - 0.006, 0.095)], 0.0088)
	_finger(h, [Vector3(0.018, -0.015, 0.06), Vector3(0.012, -0.018, 0.03), Vector3(0.003, -0.02, 0.012)], 0.0085)
	_finger(h, [Vector3(0.0, 0.0, 0.11), Vector3(-0.016, 0.012, 0.085), Vector3(-0.022, 0.02, 0.06)], 0.0095)
	# Izquierda bajo el guardamanos
	_limb(h, Vector3(-0.005, -0.025, -0.22), Vector3(0.0, -0.03, -0.26), 0.028, "skin", 0.8)
	_limb(h, Vector3(-0.01, -0.035, -0.2), Vector3(-0.05, -0.1, -0.12), 0.031, "skin")
	_limb(h, Vector3(-0.05, -0.1, -0.12), Vector3(-0.16, -0.34, 0.05), 0.04, "sleeve")
	_limb(h, Vector3(-0.048, -0.096, -0.124), Vector3(-0.065, -0.13, -0.1), 0.044, "cuff")
	for i in 4:
		var z := -0.205 - i * 0.02
		_finger(h, [Vector3(-0.026, -0.016, z), Vector3(-0.03, 0.006, z - 0.004), Vector3(-0.024, 0.022, z - 0.006)], 0.0082)
	_finger(h, [Vector3(0.018, -0.02, -0.205), Vector3(0.026, 0.002, -0.235), Vector3(0.024, 0.016, -0.26)], 0.009)


# ---------------------------------------------------------------- Cañón de Zurraspa

## Piezas sueltas (también se usan en el mapa para recogerlas)
static func part_model(id: String, s := 1.0) -> Node3D:
	var root := Node3D.new()
	root.name = id
	# pepino y tele de tubo modelados en Blender (tools/blender_items.py)
	if id in ["pepino", "tele"]:
		var pm := Props.mesh("item_" + id)
		if pm:
			var mi := MeshInstance3D.new()
			mi.mesh = pm
			mi.scale = Vector3.ONE * s
			root.add_child(mi)
			return root
	match id:
		"calzoncillo":
			_box(root, Vector3(0.34, 0.05, 0.22) * s, Vector3(0, 0.1, 0) * s, "elastic")
			_box(root, Vector3(0.3, 0.16, 0.04) * s, Vector3(0, 0.0, 0.09) * s, "cotton", Vector3(0.15, 0, 0))
			_box(root, Vector3(0.3, 0.16, 0.04) * s, Vector3(0, 0.0, -0.09) * s, "cotton", Vector3(-0.15, 0, 0))
			_box(root, Vector3(0.12, 0.06, 0.2) * s, Vector3(0, -0.09, 0) * s, "cotton")
			for side in [-1.0, 1.0]:
				_box(root, Vector3(0.04, 0.12, 0.2) * s, Vector3(0.15 * side, 0.02, 0) * s, "cotton", Vector3(0, 0, 0.3 * side))
			_sphere(root, 0.06 * s, Vector3(0.01, -0.03, -0.112) * s, "zurraspa", Vector3(1.4, 1.1, 0.25))
			_sphere(root, 0.035 * s, Vector3(-0.05, -0.08, -0.06) * s, "zurraspa", Vector3(1.0, 0.3, 1.4))
		"tele":
			_box(root, Vector3(0.44, 0.36, 0.2) * s, Vector3(0, 0, 0.0) * s, "plastic")
			_box(root, Vector3(0.32, 0.26, 0.22) * s, Vector3(0, 0, 0.19) * s, "plastic")
			_box(root, Vector3(0.18, 0.14, 0.1) * s, Vector3(0, 0, 0.33) * s, "plastic_dark")
			_box(root, Vector3(0.36, 0.28, 0.01) * s, Vector3(-0.025, 0.01, -0.101) * s, "plastic_dark")
			_sphere(root, 0.17 * s, Vector3(-0.025, 0.01, -0.095) * s, "crt", Vector3(1.0, 0.8, 0.12))
			for k in 2:
				_tube(root, 0.012 * s, 0.012 * s, Vector3(0.19, 0.06 - k * 0.06, -0.102) * s, "plastic_dark", 10)
			for side in [-1.0, 1.0]:
				_limb(root, Vector3(0.02 * side, 0.18, 0.08) * s, Vector3(0.14 * side, 0.42, 0.12) * s, 0.005 * s, "silver")
			_sphere(root, 0.05 * s, Vector3(0.12, 0.17, 0.05) * s, "zurraspa", Vector3(1.4, 0.3, 1.2))
		"pepino":
			var pep := StandardMaterial3D.new()
			pep.albedo_color = Color(0.16, 0.38, 0.1)
			pep.roughness = 0.5
			var body := MeshInstance3D.new()
			var cm := CapsuleMesh.new()
			cm.radius = 0.045 * s
			cm.height = 0.32 * s
			body.mesh = cm
			body.material_override = pep
			body.rotation.z = PI * 0.5
			root.add_child(body)
			var dot := StandardMaterial3D.new()
			dot.albedo_color = Color(0.5, 0.7, 0.3)
			for k in 10:
				var b := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.008 * s
				sm.height = 0.016 * s
				b.mesh = sm
				b.material_override = dot
				var a := k * 2.4
				b.position = Vector3((-0.11 + k * 0.024) * s, cos(a) * 0.043 * s, sin(a) * 0.043 * s)
				root.add_child(b)
		"canon":
			_tube(root, 0.05 * s, 0.38 * s, Vector3.ZERO, "blued", 20)
			for k in 3:
				var t := MeshInstance3D.new()
				var tm := TorusMesh.new()
				tm.inner_radius = 0.05 * s
				tm.outer_radius = 0.07 * s
				t.mesh = tm
				t.material_override = _mat("copper")
				t.rotation.x = PI * 0.5
				t.position = Vector3(0, 0, (-0.12 + k * 0.12) * s)
				root.add_child(t)
			_sphere(root, 0.055 * s, Vector3(0, 0.08, 0.06) * s, "bulb")
			_tube(root, 0.06 * s, 0.03 * s, Vector3(0, 0, -0.205) * s, "copper", 16)
			_sphere(root, 0.03 * s, Vector3(0.04, 0.03, -0.1) * s, "zurraspa", Vector3(1.0, 0.4, 1.6))
	return root


## Versión dorada: pantalla de la tele dorada y radiactiva, calzones de oro.
static func _gild(root: Node3D) -> void:
	var swap := {_mat("crt"): _mat("gold_crt"), _mat("cotton"): _mat("gold"), _mat("elastic"): _mat("gold"),
		_mat("plastic"): _mat("gold"), _mat("copper"): _mat("gold")}
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and swap.has(n.material_override):
			n.material_override = swap[n.material_override]
		stack.append_array(n.get_children())
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.82, 0.15)
	l.light_energy = 1.2
	l.omni_range = 1.5
	l.position = Vector3(0, 0.07, -0.36)
	root.add_child(l)


static func _zurraspa(root: Node3D) -> void:
	# empuñadura envuelta en el calzoncillo
	var gr := Node3D.new()
	gr.position = Vector3(0, -0.012, 0.012)
	gr.rotation.x = -0.21
	root.add_child(gr)
	_box(gr, Vector3(0.03, 0.11, 0.055), Vector3(0, -0.048, 0.0), "blued_dark")
	var briefs := part_model("calzoncillo", 0.42)
	briefs.position = Vector3(0, -0.05, 0.0)
	briefs.rotation = Vector3(0, PI * 0.5, PI * 0.5)
	gr.add_child(briefs)
	# cuerpo: el cañón de bobinas
	var body := part_model("canon", 0.62)
	body.position = Vector3(0, 0.035, -0.08)
	root.add_child(body)
	_box(root, Vector3(0.03, 0.02, 0.12), Vector3(0, 0.0, -0.02), "blued_dark")
	_box(root, Vector3(0.008, 0.03, 0.05), Vector3(0, -0.02, -0.04), "blued")
	# la tele hace de boca del arma
	var tv := part_model("tele", 0.42)
	tv.position = Vector3(0, 0.07, -0.25)
	root.add_child(tv)
	_box(root, Vector3(0.006, 0.02, 0.006), Vector3(0, 0.152, -0.27), "silver")
	_box(root, Vector3(0.006, 0.075, 0.006), Vector3(0, 0.115, 0.02), "blued_dark")
	for x in [-0.009, 0.009]:
		_box(root, Vector3(0.006, 0.012, 0.006), Vector3(x, 0.156, 0.02), "silver")
	for p in [Vector3(0.02, 0.06, -0.12), Vector3(-0.025, 0.02, -0.05), Vector3(0.0, 0.13, -0.22), Vector3(0.018, -0.06, 0.02)]:
		_sphere(root, 0.018, p, "zurraspa", Vector3(1.3, 0.5, 1.6))
