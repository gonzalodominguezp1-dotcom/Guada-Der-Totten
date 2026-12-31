# Guada Der Totten — notas para Claude

Juego de zombies estilo World at War en Guadalix de la Sierra, Godot 4.6+ (renderizador
Compatibilidad: el PC del usuario no aguanta Forward+). Todo el mundo se genera por código al
arrancar (no hay escenas .tscn salvo main.tscn). Comunicación con el usuario en español neutro.

- Mapa: `data/town.json`, generado desde `data/map.osm` con
  `python3 tools/osm_to_json.py data/map.osm data/map_sur.osm data/map_pueblo.osm data/town.json --crop=-175,60,262,560 --start "Chiqui" --tanatorio data/tanatorio.osm --backdrop=-1300,-450,900,1060 --dem <PNOA_MDT05...tif> --catastro data/catastro_BU_28067.zip`
  (el .tif del MDT del IGN no está en el repo; `--dem` genera `data/terrain.bin`, rejilla de 5 m
  con alturas relativas al Bar Chiqui, y `tanatorio.town_lights`).
- Relieve: `town.gy(p)` = altura del suelo. El recorte principal se queda plano (FLAT_MARGIN/
  FLAT_BLEND); islas (Segundo Guada) y fondo siguen el MDT; los prefabs fuera llevan "pads" planos.
- Bar Chiqui (zona de inicio = todo el bar, 15x22 m como en OSM): `scripts/bar_chiqui.gd`,
  coordenadas locales (+Z = avenida). Ventanas W1-W6 en el perímetro; se descartan solas si
  dan contra otra casa. Única salida: la verja (BuyDoor estilo "gate").
- Zonas (WaW): `scripts/zones.gd` cierra las calles jugables (`PLAYABLE`/`PLAYABLE_AREAS` del
  conversor) con tapias y escombros; entre zonas hay BuyDoor estilo "debris" (avenida → lantica,
  instituto, poli, plaza; L'Antica es parte de la avenida y se compra su puerta). Los spawns de
  calle solo se usan si su zona está abierta.
- Edificios con interior en `scripts/interiors.gd` (`shell()` = caja hueca con huecos de puerta):
  bazar chino (pieza "canon"), L'Antica (al entrar sale el Panzer, que suelta la "tele"),
  polideportivo, Ayuntamiento + mesa de trabajo (grupo "workbench") y decoración de la
  Plaza Consistorial. Arma maravilla "zurraspa" (diseño de un colega del usuario): ráfaga
  de chorros que hace resbalar y ensucia (`apply_slip`/`apply_dirty` en zombie.gd) y deja charcos
  (`scripts/zurraspa_puddle.gd`). Versión Pack-a-Punch "zurraspa_pap": avalancha
  (`scripts/zurraspa_wave.gd`) y Defecación Nuclear con [G]. Pack-a-Punch dentro del
  tanatorio (`scripts/pack_a_punch.gd`, mejora según la clave "pap" de weapons.gd).
- Zona "instituto": puerta en el callejón de la biblioteca (plaza trasera del poli) → Eras de
  Abajo → glorieta → patio vallado del IES (áreas con "fence": valla negra de barrotes y "gates"). Instituto
  y colegio en interiors.gd; en el vestíbulo del instituto está el portal (`scripts/portal.gd`,
  se enciende pagando y abre la zona "tanatorio").
- Tanatorio: nivel aparte (`scripts/tanatorio.gd`, datos en la clave "tanatorio" de town.json)
  a ~2,5 km al este del pueblo, con su propia navmesh. main.gd cambia niebla/luz y oculta el
  pueblo al entrar. Al OESTE (corregido: el pueblo real queda al oeste-suroeste), mirador con pretil bajo y el
  terreno cae al valle; la tapia alta pasa al este: luces del pueblo
  (MultiMesh billboard sin niebla, `_town_lights`). El cementerio NO se modela ni se puede visitar (petición del usuario).
- Resto del pueblo de fondo (`scripts/backdrop.gd`, clave "backdrop"): casas y calles sencillas
  fuera del recorte, fusionadas por bloques de 100 m, sin colisión, visibility_range 300 m.
- AUTOBÚS APARCADO (`USE_BUS := false` en town_generator; petición del usuario: viajes muy largos). A Segundo
  Guada se va por un portal: `PortalPoli` (calle Nogal junto al polideportivo, 1000 puntos, abre "segundo") <->
  `PortalSegundoGuada` (donde estaba la parada), en `_segundo_portals()`. El código del bus sigue ahí:
- Autobús 726 (`scripts/bus.gd`): viene al momento si esperas en una parada (`_summon_check`) y sale
  enseguida si todos están dentro. Circular con 3 paradas (BUS_STOPS del conversor: Bar Chiqui,
  Instituto, Segundo Guada). Ruta = BUS_ROUTE a mano (Chiqui→instituto) + camino más corto por
  OSM (→ Segundo Guada → BUS_RETURN_VIA → avenida por el oeste → Chiqui). En marcha el viajero
  queda quieto (`player.riding_bus`) y `_carry` le aplica el movimiento del bus.
  Barreras "SOLO BUS" (Bus.make_gate) donde la ruta corta tapones/escombros. Llegar abre la zona.
- Segundo Guada = "island" de town.json (zona "segundo"): chalets de ladrillo retranqueados
  con muro de jardín (zones._garden_wall: zócalo + panel marrón opaco), casa Calle Artes 22 (prefab "artes22", ventana del
  pepino `scripts/ee_window.gd`) y portal al skatepark. `town.in_detail(p)`/`island_at(p)`.
  La navmesh grande tarda unos segundos en estar lista (los tests esperan a `_main_nav_ready`).
- Skatepark (`scripts/skatepark.gd`): nivel aparte; según se entra, a la derecha en línea quarter,
  meseta y plano inclinado; a la izquierda barandilla y olas (piezas extruidas con `_profile`); "el colega" (zombie special "npc", cara en
  assets/npc/cara.png) se queda quieto y con [F] le quitas el "calzoncillo"; con el pepino aparece la estatua del culo:
  10 muertes cerca con "zurraspa_pap" y luego [F] para meterle el pepino. Especiales (panzer, npc)
  no cuentan en la ronda (round_manager.spawn_special); zombies lejos/atascados reaparecen.
- Easter egg final (`scripts/quest.gd`, nodo "Quest" de main): objetos de misión en
  `quest.items` (modelos y nombres en `scripts/quest_items.gd`; `main.collect_part` los desvía a
  la quest). Tres cadenas independientes:
  1) Triger: al meter el pepino la estatua da la "leche" (granada [Q], `scripts/milk_grenade.gd`,
     vuelve al bolsillo si falla) → coche de Triger (`TrigerCar`, ~100 m pasado L'Antica en la
     isla "oeste") → special "triger" (Panzer con ojo) → suelta "ojo".
  2) Lito: cabina (`PhoneBooth`) en la Plaza Consistorial → "vino" en una mesa de la plaza →
     teléfono → pelea en el centro de la plaza (special "rival" + zombies; si juegas con Duyu
     pasas a ser Lito, si no Lito te ayuda: `scripts/ally.gd`) → "bandera".
  3) Vaca: "vaca_juguete" en la estantería de la casa de Wawa (prefab "casa_wawa", Segundo
     Guada) → altar de almas (`scripts/soul_altar.gd`) en la pista del Tuto (patio del IES,
     `town.school_court_center`) → "vaca_patetica" → altar delante de la iglesia (prefab
     "iglesia", isla y zona "iglesia" desde la Calle Egido) → "vaca_sagrada".
  Final: puerta del Ayuntamiento (`AytoDoor`) con ojo+bandera+vaca → patio (nivel aparte,
  `scripts/boss_arena.gd`, zona de spawns "salva") → Salva (`scripts/salva_boss.gd`): cae del
  cielo en calzoncillos de corazones, leche (charcos que frenan: `player.slow_t`), pisotón y
  culetazo; solo le hace daño lo que da en el ombligo. Decidido: NO hay desnudos ni
  contenido sexual de Salva (persona real). Personajes: Duyu, Yuintas, Señor Peralta, Diablo
  (`scripts/character_select.gd`, no sale con -s). Prueba: `tests/quest_test.gd`.
- Caras de los colegas: `assets/faces/<nombre>.webp` (webp para no pasar por Git LFS) (recortes ovalados de sus fotos) y
  `Zombie.add_face()`. Salva (jefe), Triger (Panzer), Lito (aliado); los zombies normales llevan
  al azar Nandigi, Chaqueta, Jointas o Peralta (`CROWD_FACES`, 55 %).
- [F8] muestra coordenadas, rumbo y nivel (y las copia) para que el usuario indique fallos del mapa.
- Modo tester [F10] (main._tester_mode, player.tester): dinero infinito e inmortal.
- Gráficos: tonemap ACES + bloom, pasada final `shaders/post_fx.gdshader` (gradación, viñeta,
  aberración, grano) y ceniza flotando alrededor del jugador; [F9] los quita.
- Vistazo en vídeo del easter egg final: `tests/tour.gd` (cortes, pasos por código).
- Islas extra pegadas al recorte (`EXTRA_ISLANDS` del conversor): "oeste" (avenida pasado
  L'Antica) e "iglesia". Los muros invisibles del borde se abren donde se tocan dos recuadros.
- Edificios a mano sin interior (Sala Groove nº 6) en `scripts/landmarks.gd`; su posición
  aproximada está en `EXTRA_PREFABS` de `tools/osm_to_json.py`. Plazuelas (acera ensanchada)
  delante de Casa de la Juventud y Hogar del Mayor.
- Fachadas: `shaders/facade.gdshader`, COLOR.a = tipo*64 + estilo*16 + semilla
  (tipo: enlucido/granito/ladrillo/piedra; estilo: clásico/moderno/tiendas o hexagonal/público).
- Armas en `scripts/weapons.gd`: "sight_y" y "ads" alinean la mira al apuntar. Armas WaW (kar98,
  mp40, thompson, stg44; mg42 y raygun solo en la caja) con modelo genérico `_longgun` (clave
  "model"). `data(id)` da a las normales Pack-a-Punch automático "<id>_pap" (camuflaje `_camo`).
- Reparto (`scripts/loadout.gd`, tabla SPOTS en coordenadas locales de cada prefab/nivel):
  armas de pared (tablón con patas si no hay pared), caja mágica (`scripts/mystery_box.gd`,
  950, osito y se mueve; empieza en el bar) y perks: Quick Revive (bar), Speed Cola (L'Antica),
  Juggernog (poli), Double Tap (Plaza Consistorial). Prueba: `tests/loadout_test.gd`.
- Coches aparcados y contenedores: `scripts/street_props.gd` (MultiMesh, colisión con cajas; nada en
  la ruta del bus, cruces, puertas de zona ni plazas).
- OJO: `Landmarks._box(parent, POS, SIZE, mat, colisión)` — primero la posición y luego el tamaño.
- Vallas en MultiMesh: usar `basis.scaled_local()` (con `scaled()` la escala va en ejes globales y
  las piezas salen torcidas/cruzadas).
- Puertas comprables en capa 16 (excluida de la navmesh, no hace falta rehornear).
- Barricadas: capa 8 (bloquean jugador y zombies, no balas).
- Sonidos: `python3 tools/make_sounds.py assets/sounds [nombres...]` (sintetizados). Voces de zombie con
  modelo fuente-filtro (`zombie_voice`): moan, attack, growl (cerca), death y scream (corredores).
- Bazar: productos con `shaders/product.gdshader` (MultiMesh cajas+botes) y `_bazar_clutter`. Bar Chiqui:
  `_photo_details()` (cafetera roja, tragaperras, columna roja, cortinas) según la foto del usuario.
- Prueba: `godot --headless --path . --import` y luego
  `godot --headless --path . -s tests/smoke_test.gd --fixed-fps 60` → debe acabar en "RESULTADO: OK"
  (tarda bastantes minutos). También `tests/loadout_test.gd`, `tests/quest_test.gd` y `tests/bus_ride.gd`.
- Capturas: xvfb-run + `--rendering-method gl_compatibility`.
- Armas modernas con modelo .glb libre (CC0, packs "Flat Guns" de pichuliru) en `assets/weapons/`
  (fuera de LFS por `.gitattributes`): clave "glb"/"len"/"hands" en weapons.gd (`_glb_gun`). Disparos
  grabados reales (CC0, "The Free Firearm Sound Library") en `assets/sounds/shot_*.wav`.
  NO se usan modelos ni sonidos sacados de juegos comerciales.
- Triger espera de pie junto a su Clio negro (`zombie.hold()`/`wake()`); al darle al coche (disparo,
  [F] o la leche) dice "¡No toques mi coche!" y va a por ti. El vino está en el mostrador del bazar.
- Arsenal del catálogo del colega (49 armas con nombres reales, ids "a_<id>", escudo no incluido): en
  weapons.gd con modelo CC0 por categoría; lanzadores con modelo `_launcher` y clave "explosive"
  (`player.explode`, `scripts/explosion_fx.gd`). Salen en la caja; 4 en paredes (MP5, SPAS-12, AK-47, M4A1).
- Easter egg secundario Radio de las MOAB (`scripts/moab_challenge.gd`, nodo "Moab"): botón y mesa en el
  aparcamiento del tanatorio; ronda normal parada (`rounds.paused`), portal apagado, oleada + Panzers
  (`zombie.uncounted`), radio → mesa → radio personal; [B] pide MOAB (10 s, mata y pasa de ronda; 20 min
  por jugador; una a la vez). Voz/sonidos de radio originales (nada de audio de juegos comerciales).
- Easter egg secundario Chirigota (`scripts/chirigota.gd`): 3 cubatas sin aviso (plaza junto a Double Tap,
  "casa de Mr Fran" = provisional junto a la de Wawa, skatepark) → charanga del Chiqui: música de charanga
  ORIGINAL (`charanga` en make_sounds.py; no se usa la canción real), músicos y `zombie.party_center`.
- Prueba de los secundarios y del arsenal: `tests/side_eggs_test.gd`.
- Relieve sin texturas: `shaders/bump.gdshaderinc` (`bump_normal`, derivadas de una altura procedural) en
  fachadas, aceras, asfalto, adoquín y piel/ropa de zombies. Humedad en la base de las fachadas.
- Grafitis de la Sala Groove: texturas `assets/graffiti/*.webp` hechas con `tools/make_graffiti.py` (cairo,
  letras originales) y `Landmarks._graffiti()`.
- Caras: `shaders/face_wrap.gdshader` proyecta la foto sobre media esfera (ya no es un cartón plano).
- Iluminación: farolas de sodio naranjas y ~22 % de mercurio verdosas con halo (`_lamp_halo_mesh`), luz
  ambiente/niebla azul fría, tanatorio con niebla verdosa y bidones ardiendo (`scripts/ambience.gd`).
- Zombies realistas: FBX de Mixamo (personaje "Copzombie", animaciones walk, run, attack, death, rise) en
  `assets/zombies/` (fuera de LFS); `zombie.gd` los usa en vez del cuerpo procedural. OJO: cada FBX trae una
  pista "Take 001" vacía (pose T): se coge la de más claves ("mixamo_com"). rise (6 s) y attack van acelerados.
  Las caras de los colegas van en un BoneAttachment3D del hueso Head (`_mixamo_head`).
- Objetos modelados en Blender: `python3 tools/blender_props.py assets/props` (pip install bpy) → GLB en
  `assets/props/` (fuera de LFS), cargados con `Props.mesh()/Props.instance()` (`scripts/props.gd`): mesa con
  mantel de cuadros, silla de madera curvada (comedor), silla de aluminio (terraza), taburete, tinaja, farol
  fernandino + poste + brazo de pared (farolas de town_generator). Si falta el GLB se usa lo procedural.
- Edificios singulares en Blender: `python3 tools/blender_buildings.py assets/props [nombre]` (referencias: fotos
  públicas de Google Imágenes, dic. 2026; detalle en el docstring). "Pieles" exteriores `skin_ayuntamiento`,
  `skin_polideportivo`, `skin_lantica`, `skin_tanatorio` (opción "skin" de `Interiors.shell()`: quita fachada y tejado
  procedurales y deja colisión e interior; cada builder salta su decoración exterior si `root.get_meta("skinned")`),
  `iglesia` (modelo completo; colisión en `Interiors._iglesia_colision`) y `skin_casa_juventud` (en coordenadas del
  mundo a partir de la planta OSM; entrada en el lado más cercano a su plazuela, letrero `_juventud_sign`).
  Texturas procedurales con mapa de normales (sillería, ladrillo, bloque, mampostería, teja árabe, chapa, aplacado).
  Vídeo: `tests/showcase_buildings.gd`.
- Objetos del easter egg en Blender: `python3 tools/blender_items.py assets/props [id]` → `item_<id>.glb` (vino, leche,
  ojo, bandera, vaca_juguete/patetica/sagrada, pepino, tele, cubata) y `cabina.glb` (cabina telefónica de los 80-90,
  rótulo "TELÉFONO" sin marcas). `QuestItems.model()` y `Weapons.part_model()` (pepino, tele) los usan si existen
  (escala de las vacas en `QuestItems.BLENDER_SCALE`); PhoneBooth y Cubata ocultan sus cajas y ponen el GLB.
- Edificios reales: huellas del Catastro (INSPIRE Buildings de Guadalix, municipio 28067, `data/catastro_BU_28067.zip`,
  fuente: Dirección General del Catastro) con plantas de las "buildingpart". Los edificios de OSM se quedan (tienen
  nombres) y se quitan las huellas del Catastro que caen encima. Con `--catastro` NO se inventan casas (`fill_houses`).
- Tejados de teja a cuatro aguas también en plantas del Catastro casi rectangulares (`_obb_dir`, llenado > 0,78,
  < 16 m); azotea con pretil solo en bloques altos o plantas irregulares. Ventanas con relieve (marco, hueco, vierteaguas).
- Vegetación de la sierra (`scripts/vegetation.gd`, `shaders/foliage.gdshader`): encinas, fresnos, pinos piñoneros,
  jara y retama en MultiMesh por trozos de 200 m; jardines junto a casas, dehesa en el campo, manchas peladas
  (descampados) por ruido y explanada del poli sin árboles; troncos con colisión solo en zonas jugables.
- Luces de acento por zona en `ambience._accents()` (fría en instituto/colegio, cálida en iglesia/L'Antica, verde poli).
- Nada de muros inventados: los huecos entre fachadas en los bordes de zona y las antiguas barreras "SOLO BUS"
  (con el bus apagado) son barricadas de escombros (`_rubble`), no tapias. Pendiente: muros de jardín de
  Segundo Guada (`_garden_wall`) son inventados; con el Catastro de parcelas (CP) se pondrían en su sitio real.
- Efectos de impacto (`player._burst`): polvo y chispas en paredes, sangre en zombies. Humo en los bidones.
