# © 2026 Byleem Codex.
extends Node
## Autoload "Sonido": efectos posicionales, ambientes, bucles de estaciones y música adaptativa.
## El juego solo llama ganchos de una línea; el resto se deduce del estado ya replicado (animaciones, vida,
## bloques...), así que las acciones de otros jugadores también se oyen en su sitio.
## Los sonidos salen de catalog/sonidos/recetas y están en res://audio (ver sonidos.json).

const DIR := "res://audio/"
const PPM := 24.0            # px por metro del panorama 2D
const VOCES := 24
const BUSES := ["Musica", "Efectos", "Ambiente"]
const MAX_M := 22.0          # alcance por defecto
## id -> [volumen dB, polifonía, alcance m]. Los ambientes, bucles y música se listan aparte.
const EFECTOS := {
	"paso_hierba": [-9, 4, 14], "paso_piedra": [-7, 4, 16], "paso_nieve": [-8, 4, 14], "paso_tierra": [-8, 4, 14],
	"paso_arena": [-8, 4, 14], "paso_madera": [-8, 4, 16], "paso_agua_vadeo": [-9, 4, 16], "nado_braza": [-9, 3, 16],
	"chapoteo": [-7, 2, 20], "salto": [-8, 3, 14], "aterrizaje": [-6, 3, 16], "voltereta": [-7, 3, 16], "trepar": [-6, 3, 16],
	"espada_swing": [-7, 3, 18], "espada_impacto": [-5, 3, 20], "escudo_bloqueo": [-5, 3, 20],
	"herido": [-6, 2, 18], "herido_fuerte": [-4, 2, 20], "muerte": [-5, 2, 24], "hambre_aviso": [-8, 1, 8],
	"comer": [-7, 2, 14], "beber": [-7, 2, 14],
	"golpe_madera": [-4, 4, 30], "golpe_piedra": [-4, 4, 30], "mineral_golpe": [-4, 4, 30], "arbol_cae": [-3, 2, 40],
	"roca_rompe": [-4, 2, 34], "arbusto_recoger": [-7, 3, 18], "pala_tierra": [-5, 3, 22], "recoger_objeto": [-9, 4, 16],
	"construir_colocar": [-5, 4, 26], "construir_quitar": [-6, 4, 26], "puerta_abrir": [-6, 2, 22], "puerta_cerrar": [-6, 2, 22],
	"cofre_abrir": [-7, 2, 16], "cofre_cerrar": [-7, 2, 16], "herramienta_rompe": [-5, 2, 18],
	"fabricar_listo": [-6, 1, 14], "hogar_construido": [-4, 1, 0], "nivel_mejora": [-6, 1, 0],
	"ui_abrir": [-9, 2, 0], "ui_atras": [-9, 2, 0], "ui_click": [-9, 3, 0], "ui_error": [-8, 1, 0], "inventario_mover": [-7, 3, 0],
	# enemigos: <kind>_<aviso|ataque|herido|muerte|alerta|reposo>
	"limo_aviso": [-4, 2, 24], "limo_ataque": [-5, 2, 22], "limo_herido": [-5, 3, 22], "limo_muerte": [-5, 2, 24],
	"limo_alerta": [-7, 2, 20], "limo_reposo": [-10, 2, 12],
	"jabali_aviso": [-3, 2, 26], "jabali_ataque": [-4, 2, 26], "jabali_herido": [-5, 3, 24], "jabali_muerte": [-4, 2, 28],
	"jabali_alerta": [-6, 2, 24], "jabali_reposo": [-10, 2, 14],
	"lobo_aviso": [-3, 2, 26], "lobo_ataque": [-4, 2, 26], "lobo_herido": [-5, 3, 24], "lobo_muerte": [-4, 2, 28],
	"lobo_alerta": [-6, 2, 30], "lobo_reposo": [-10, 2, 14], "aullido": [-7, 1, 70],
	# combate
	"flecha_disparo": [-6, 3, 24], "flecha_impacto": [-7, 3, 22], "arco_tensar": [-8, 2, 14],
	"guardia_rota": [-3, 2, 22], "golpe_armadura": [-6, 3, 20],
	# noche, amanecer y cama (alcance 0 = aviso sin posición)
	# clima (los truenos suenan sin posición: su distancia la lleva el id y el volumen)
	"trueno_cercano": [-5, 2, 0], "trueno_lejano": [-6, 2, 0], "paso_nieve_profunda": [-7, 4, 14],
	"hielo_cruje": [-8, 2, 30], "apagar_agua": [-6, 2, 24],
	"buho": [-9, 1, 30], "gallo_amanecer": [-8, 1, 0], "aviso_atardecer": [-7, 1, 0], "dormir": [-7, 1, 0],
	# granja: <kind>_<voz|bajo|cria> (dos voces por especie y la de las crías)
	"vaca_voz": [-7, 1, 24], "vaca_bajo": [-8, 1, 18], "vaca_cria": [-8, 2, 20],
	"buey_voz": [-7, 1, 24], "buey_bajo": [-8, 1, 18], "buey_cria": [-8, 2, 20],
	"caballo_voz": [-8, 1, 24], "caballo_bajo": [-9, 1, 18], "caballo_cria": [-9, 2, 20],
	"cerdo_voz": [-8, 1, 18], "cerdo_bajo": [-9, 1, 12], "cerdo_cria": [-9, 2, 14],
	"oveja_voz": [-8, 1, 18], "oveja_bajo": [-9, 1, 12], "oveja_cria": [-9, 2, 14],
	"cabra_voz": [-9, 1, 18], "cabra_bajo": [-10, 1, 12], "cabra_cria": [-10, 2, 14],
	"gallina_voz": [-9, 1, 18], "gallina_bajo": [-10, 1, 12], "gallina_cria": [-10, 2, 14],
	"pato_voz": [-9, 1, 18], "pato_bajo": [-10, 1, 12], "pato_cria": [-10, 2, 14],
	"conejo_voz": [-10, 1, 18], "conejo_bajo": [-11, 1, 12], "conejo_cria": [-11, 2, 14],
	"zorro_voz": [-8, 1, 24], "zorro_bajo": [-9, 1, 18], "zorro_cria": [-9, 2, 20],
	"ordenar": [-7, 2, 14], "esquilar": [-7, 2, 14], "lazo": [-6, 2, 20], "comedero": [-8, 2, 14],
	"cancela": [-6, 2, 22], "vagon": [-8, 2, 22],
	# etapa 4: cuevas y minería
	"pico_pared": [-4, 4, 30], "excavar": [-3, 2, 34], "cuerda_usar": [-6, 2, 20], "escalera_usar": [-6, 2, 20],
	"montacargas_usar": [-5, 2, 30], "taladro": [-5, 2, 26], "carga_explosion": [-2, 2, 60], "goteo": [-11, 2, 20],
	# mar, barcos y pesca
	"burbujas": [-9, 3, 18], "remo": [-8, 2, 24], "vela_flamea": [-9, 2, 28], "casco_cruje": [-11, 1, 18],
	"cana_lanzar": [-7, 2, 18], "pez_pica": [-5, 1, 14], "cana_recoger": [-9, 1, 14], "pez_sacado": [-6, 1, 18],
	# caballo y ruinas
	"galope": [-6, 4, 34], "caballo_paso": [-10, 3, 22], "silbido": [-7, 1, 0],
	"losa_pisar": [-6, 2, 30], "losa_apaga": [-6, 1, 30], "losa_sello": [-4, 1, 40], "cofre_ruina": [-5, 1, 30],
	# etapa 5: el pueblo y los oficios
	"paso_interior": [-7, 4, 14], "monedas": [-8, 2, 16], "campana_hora": [-9, 1, 150], "yunque_lejano": [-10, 1, 45],
	"oficio_azada": [-8, 2, 22], "oficio_martillo": [-7, 2, 26], "oficio_serrucho": [-9, 2, 22], "oficio_cocina": [-9, 2, 16],
	"oficio_vendas": [-9, 1, 12], "oficio_armas": [-10, 1, 16],
	# murmullos sin palabras: voz<1..6>_<saludo|duda|alegria|queja|miedo>
	"voz1_saludo": [-10, 1, 16], "voz1_duda": [-10, 1, 16], "voz1_alegria": [-10, 1, 16], "voz1_queja": [-10, 1, 16], "voz1_miedo": [-10, 1, 16],
	"voz2_saludo": [-10, 1, 16], "voz2_duda": [-10, 1, 16], "voz2_alegria": [-10, 1, 16], "voz2_queja": [-10, 1, 16], "voz2_miedo": [-10, 1, 16],
	"voz3_saludo": [-10, 1, 16], "voz3_duda": [-10, 1, 16], "voz3_alegria": [-10, 1, 16], "voz3_queja": [-10, 1, 16], "voz3_miedo": [-10, 1, 16],
	"voz4_saludo": [-10, 1, 16], "voz4_duda": [-10, 1, 16], "voz4_alegria": [-10, 1, 16], "voz4_queja": [-10, 1, 16], "voz4_miedo": [-10, 1, 16],
	"voz5_saludo": [-10, 1, 16], "voz5_duda": [-10, 1, 16], "voz5_alegria": [-10, 1, 16], "voz5_queja": [-10, 1, 16], "voz5_miedo": [-10, 1, 16],
	"voz6_saludo": [-10, 1, 16], "voz6_duda": [-10, 1, 16], "voz6_alegria": [-10, 1, 16], "voz6_queja": [-10, 1, 16], "voz6_miedo": [-10, 1, 16],
	# etapa 6: alarma, órdenes, asalto y milicia (alcance 0 = aviso que oye todo el mundo)
	"campana_alarma": [-5, 1, 150], "campana_fin": [-8, 1, 150], "grito_alarma": [-6, 2, 45], "grito_milicia": [-8, 2, 30],
	"orden_reunir": [-7, 1, 60], "orden_mantener": [-7, 1, 60], "orden_replegar": [-7, 1, 60], "orden_atacar": [-7, 1, 60],
	"porton_abrir": [-6, 2, 30], "porton_cerrar": [-5, 2, 30], "porton_tranca": [-7, 2, 24],
	"golpe_porton": [-3, 3, 45], "golpe_puerta": [-5, 3, 34], "golpe_empalizada": [-4, 3, 40], "golpe_fuerte": [-2, 2, 55],
	"porton_rompe": [-2, 2, 70], "madera_rompe": [-4, 2, 40], "empalizada_rompe": [-3, 2, 55], "reparar_pieza": [-7, 2, 24],
	"bandido_alerta": [-6, 2, 34], "bandido_aviso": [-7, 2, 24], "bandido_ataque": [-6, 3, 24], "bandido_herido": [-6, 3, 26],
	"bandido_muerte": [-5, 3, 30], "bandido_rendido": [-8, 2, 24], "jefa_grito": [-4, 1, 45],
	"cuerno_asalto": [-5, 1, 0], "cuerno_retirada": [-7, 1, 0], "aviso_asalto": [-7, 1, 0], "explorador_huye": [-6, 1, 40],
	"saqueo": [-6, 2, 24], "botin_recuperado": [-7, 1, 0], "celebracion": [-6, 1, 0], "derrota": [-7, 1, 0],
	"perro_ladra": [-4, 1, 70], "perro_grune": [-9, 1, 20],
	"trampa_lazo": [-5, 2, 30], "trampa_cepo": [-4, 2, 34], "estacas_pincha": [-6, 2, 26],
	"armar_equipo": [-9, 2, 16], "alistar": [-7, 1, 24], "marcha_salida": [-7, 1, 0], "expedicion_llega": [-7, 1, 0],
	# etapa 7: facciones, caravanas y fiesta
	"cuerno_rastrojeros": [-7, 1, 0], "cuerno_rio": [-7, 1, 0], "cuerno_grises": [-7, 1, 0],
	"silbido_rastrojeros": [-7, 1, 60], "silbido_rio": [-7, 1, 60], "silbido_grises": [-7, 1, 60],
	"hacha_lejana": [-9, 1, 180], "pico_lejano": [-9, 1, 180], "remos_lejanos": [-9, 1, 180],
	"campamento_rastrojeros": [-9, 1, 34], "campamento_rio": [-9, 1, 34], "campamento_grises": [-9, 1, 34],
	"carreta_rueda": [-8, 1, 36], "carreta_sale": [-6, 1, 70], "carreta_llega": [-6, 1, 70],
	"carreta_emboscada": [-4, 1, 90], "carreta_asaltada": [-5, 1, 90],
	"fiesta_vitores": [-8, 1, 45], "fiesta_palmas": [-9, 1, 40], "fiesta_brindis": [-7, 1, 0],
	"faccion_trato": [-7, 1, 0], "faccion_regalo": [-7, 1, 0], "faccion_saqueo": [-5, 1, 40], "faccion_tregua": [-7, 1, 0],
	"rival_nombre": [-6, 1, 0], "rival_vuelve": [-5, 1, 0], "guerra_tambores": [-9, 1, 0], "alianza_sellada": [-9, 1, 0],
	"paz_vuelve": [-10, 1, 0], "asalto_lejano": [-10, 1, 0], "vasallo_jura": [-7, 1, 0], "tributo_entrega": [-7, 1, 0],
	"manada_paso": [-8, 1, 0],
	# etapa 8: el cielo (salen de world.air, replicado)
	"quemador_encender": [-6, 2, 40], "quemador_llama": [-8, 2, 40], "quemador_apagado": [-6, 1, 40], "carbon_echar": [-7, 2, 24],
	"tela_inflar": [-5, 2, 45], "tela_desinflar": [-6, 2, 40], "tela_flamea": [-9, 2, 34], "tela_rasga": [-4, 2, 50],
	"tela_remendar": [-8, 1, 20], "cuerda_embarcar": [-7, 2, 24], "cuerda_bajar": [-7, 2, 24], "cuerda_cruje": [-10, 2, 26],
	"amarre_mastil": [-4, 2, 50], "amarre_soltar": [-6, 2, 40], "ancla_echar": [-4, 1, 60], "ancla_subir": [-6, 1, 45],
	"helices_arranca": [-6, 1, 45], "helices_para": [-7, 1, 45], "helices_pedaleo": [-10, 2, 24], "timon_vira": [-8, 1, 30],
	"casco_aire_cruje": [-9, 2, 30], "cesta_cruje": [-10, 2, 20], "gas_alarma": [-4, 1, 50], "gas_cargar": [-7, 1, 24],
	"gas_barril": [-6, 1, 16], "lastre_soltar": [-6, 2, 30], "toma_tierra": [-6, 2, 40], "golpe_tierra": [-3, 2, 60],
	"rayo_aire": [-2, 2, 120], "racha_tormenta": [-7, 2, 40], "piratas_cuerno": [-6, 1, 0], "piratas_flecha": [-5, 2, 40],
	"piratas_gritos": [-7, 1, 50], "piratas_huyen": [-7, 1, 0],
	# etapa 9: jefes (salen de world.bosses, replicado), Gran Faro y logros
	"jefe_bosque_voz": [-5, 1, 60], "jefe_bosque_raices": [-4, 2, 60], "jefe_bosque_rama": [-4, 2, 60],
	"jefe_bosque_bosque_vivo": [-4, 2, 60], "jefe_bosque_fase": [-3, 1, 80], "jefe_bosque_caida": [-3, 1, 80],
	"jefe_montana_voz": [-5, 1, 60], "jefe_montana_punetazo": [-4, 2, 60], "jefe_montana_temblor": [-4, 2, 60],
	"jefe_montana_derrumbe": [-4, 2, 60], "jefe_montana_fase": [-3, 1, 80], "jefe_montana_caida": [-3, 1, 80],
	"jefe_cuevas_voz": [-5, 1, 60], "jefe_cuevas_mordisco": [-4, 2, 60], "jefe_cuevas_seda": [-4, 2, 60],
	"jefe_cuevas_telaranas": [-4, 2, 60], "jefe_cuevas_fase": [-3, 1, 80], "jefe_cuevas_caida": [-3, 1, 80],
	"jefe_nieve_voz": [-5, 1, 60], "jefe_nieve_zarpazo": [-4, 2, 60], "jefe_nieve_embestida": [-4, 2, 60],
	"jefe_nieve_aullido": [-4, 2, 60], "jefe_nieve_fase": [-3, 1, 80], "jefe_nieve_caida": [-3, 1, 80],
	"jefe_pantano_voz": [-5, 1, 60], "jefe_pantano_lengua": [-4, 2, 60], "jefe_pantano_salto": [-4, 2, 60],
	"jefe_pantano_burbujas": [-4, 2, 60], "jefe_pantano_fase": [-3, 1, 80], "jefe_pantano_caida": [-3, 1, 80],
	"jefe_mar_voz": [-5, 1, 60], "jefe_mar_dentellada": [-4, 2, 60], "jefe_mar_coletazo": [-4, 2, 60],
	"jefe_mar_remolino": [-4, 2, 60], "jefe_mar_fase": [-3, 1, 80], "jefe_mar_caida": [-3, 1, 80],
	"pieza_faro": [-6, 1, 0], "faro_primera_piedra": [-6, 1, 0], "faro_entrega": [-7, 2, 40], "faro_cimientos": [-6, 1, 0],
	"faro_fuste": [-6, 1, 0], "faro_reinos": [-6, 1, 0], "faro_encendido": [-4, 1, 0], "faro_fiesta": [-7, 1, 0],
	"faro_cohete": [-8, 3, 120], "logro": [-7, 1, 0],
}
## bucles: id -> volumen dB
const BUCLES := {"fuego_loop": -10.0, "horno_loop": -9.0, "aserradero_loop": -10.0, "mina_loop": -9.0, "fabricar_trabajo": -8.0,
	"ambiente_bosque_dia": -9.0, "ambiente_noche": -8.0, "ambiente_playa_olas": -7.0, "ambiente_viento_nieve": -9.0,
	"ambiente_rio": -8.0, "grillos": -13.0,
	"lluvia_suave": -12.0, "lluvia_fuerte": -12.0, "lluvia_tejado": -11.0, "viento_brisa": -13.0, "viento_fuerte": -12.0,
	"viento_vendaval": -10.0, "ventisca": -9.0, "fuego_grande": -6.0,
	"ambiente_primavera_dia": -9.0, "ambiente_primavera_noche": -9.0, "ambiente_verano_dia": -9.0,
	"ambiente_verano_noche": -9.0, "ambiente_otono_dia": -9.0, "ambiente_otono_noche": -9.0,
	"ambiente_invierno_dia": -9.0, "ambiente_invierno_noche": -9.0,
	"abejas_loop": -11.0, "avispones_loop": -9.0,
	"ambiente_subsuelo": -9.0, "ambiente_cavernas": -9.0, "ambiente_profundo": -8.0, "ambiente_corazon": -8.0,
	"ambiente_submarino": -7.0, "mercado_loop": -12.0, "taberna_loop": -11.0,
	"viento_altura_loop": -9.0, "helices_loop": -10.0}
const MUSICA := {"musica_exploracion_dia": -11.0, "musica_exploracion_tarde": -13.0, "musica_noche": -13.0,
	"musica_noche_tensa": -13.0, "musica_combate": -12.0,
	"musica_primavera": -11.0, "musica_verano": -11.0, "musica_otono": -11.0, "musica_invierno": -11.0,
	"musica_cueva": -12.0, "musica_mar": -12.0,
	"musica_pueblo_dia": -12.0, "musica_pueblo_noche": -13.0, "musica_fiesta": -11.0,
	"musica_asalto_aviso": -12.0, "musica_asalto_combate": -11.0, "musica_asalto_fin": -11.0,
	"musica_rastrojeros": -12.0, "musica_rio": -12.0, "musica_grises": -12.0,
	"musica_vuelo": -11.0, "musica_tormenta_aire": -11.0,
	"musica_jefe_bosque_1": -11.0, "musica_jefe_bosque_2": -11.0, "musica_jefe_bosque_3": -11.0,
	"musica_jefe_montana_1": -11.0, "musica_jefe_montana_2": -11.0, "musica_jefe_montana_3": -11.0,
	"musica_jefe_cuevas_1": -11.0, "musica_jefe_cuevas_2": -11.0, "musica_jefe_cuevas_3": -11.0,
	"musica_jefe_nieve_1": -11.0, "musica_jefe_nieve_2": -11.0, "musica_jefe_nieve_3": -11.0,
	"musica_jefe_pantano_1": -11.0, "musica_jefe_pantano_2": -11.0, "musica_jefe_pantano_3": -11.0,
	"musica_jefe_mar_1": -11.0, "musica_jefe_mar_2": -11.0, "musica_jefe_mar_3": -11.0,
	"musica_final": -10.0, "musica_menu": -11.0}
## bandidos: especie -> voz (suenan con los mismos estados que los bichos, sin voz de reposo)
const BANDIDOS := {"bandido": "bandido", "bandido_escudo": "bandido", "bandido_lanza": "bandido",
	"bandido_arquero": "bandido", "jefa": "jefa"}
const PORTONES := ["porton", "porton_reforzado"]
const CHOQUE_S := 8.0          # s de música de combate tras el último golpe de un asalto
const CHOQUE_M := 30.0         # golpes a esta distancia cuentan como combate
const CLASES_ENEMIGO := ["limo", "jabali", "lobo", "oso"]
const CLASES_ANIMAL := ["vaca", "buey", "caballo", "cerdo", "oveja", "cabra", "gallina", "pato", "conejo", "zorro"]
const ENJAMBRE_BUCLE := {"abejas": "abejas_loop", "avispon": "avispones_loop"}
const VOZ_PAUSA := 3.5         # s entre dos voces de granja, sean de quien sean
const VOZ_ESPECIE := 9.0       # s antes de que repita la misma especie
const VOZ_CADA := [14.0, 34.0] # s entre voces de un mismo animal sano
## salud -> [multiplica la espera, dB]
const VOZ_SALUD := {"sano": [1.0, 0.0], "hambre": [0.6, 0.0], "enfermo": [1.6, -4.0], "moribundo": [2.2, -8.0]}
const COMEDERO_M := 2.5        # un animal que come junto a un comedero suena a comedero
const VAGON_PAUSA := 25.0      # s entre dos vagones de la misma mina
## especies sin voz propia todavía: suenan como otra
const VOZ_PRESTADA := {"oso": "jabali"}
## estado del enemigo -> sufijo del sonido que se toca al entrar en él
const ESTADO_SONIDO := {"windup": "aviso", "attack": "ataque", "hurt": "herido", "dead": "muerte", "alert": "alerta"}
const PERSIGUEN := ["chase", "windup", "attack"]
const VIENTOS := ["", "viento_brisa", "viento_fuerte", "viento_vendaval"]   # índice = world.sky.wind()
## cuánto baja el ambiente según el tiempo (dB)
const APAGA_AMBIENTE := {"lluvia": -5.0, "tormenta": -8.0, "nieve": -3.0, "ventisca": -8.0}
const FUEGO_M := 18          # casillas alrededor en las que se busca fuego
const TRUENO_CERCA_M := 45.0
const CAPAS_TAPADAS := ["base", "bichos", "clima", "viento"]   # se apartan ante un aviso de enemigo
const COMBATE_M := 18.0      # enemigo persiguiendo a esta distancia: música de combate
const AMENAZA_M := 30.0      # de noche, enemigo vivo a esta distancia: música tensa
const EDIFICIO_BUCLE := {"fogata": "fuego_loop", "horno": "horno_loop", "fundicion": "horno_loop",
	"aserradero": "aserradero_loop", "mina": "mina_loop", "colmenar": "abejas_loop"}
const AMBIENTES := ["ambiente_bosque_dia", "ambiente_noche", "ambiente_playa_olas", "ambiente_viento_nieve", "ambiente_rio",
	"ambiente_subsuelo", "ambiente_cavernas", "ambiente_profundo", "ambiente_corazon", "ambiente_submarino"]
## plano de v3 -> ambiente (1-4 bajo tierra, 8 interiores cerrados; 5-7 son mar)
const AMBIENTE_PLANO := {1: "ambiente_subsuelo", 2: "ambiente_cavernas", 3: "ambiente_profundo", 4: "ambiente_corazon",
	8: "ambiente_subsuelo"}
const PASO_PLANO := {1: "paso_tierra", 2: "paso_piedra", 3: "paso_piedra", 4: "paso_piedra", 5: "paso_arena",
	6: "paso_arena", 7: "paso_arena", 8: "paso_piedra"}
const GALOPE_MS := 6.0         # a partir de esta velocidad el caballo galopa
## fragmento del mensaje del servidor -> sonido (el primero que aparezca)
const MENSAJES := [["Compras ", "monedas"], ["Vendes ", "monedas"], ["Encargo cumplido", "monedas"],
	["te dibuja los alrededores", "monedas"], ["Se ha roto:", "herramienta_rompe"], ["Hogar construido", "hogar_construido"],
	["mejorado al nivel", "nivel_mejora"], ["Has fabricado", "fabricar_listo"], ["Sacado del cofre", "cofre_abrir"],
	["Guardado en el cofre", "cofre_cerrar"], ["Recogido:", "recoger_objeto"], ["altan", "ui_error"], ["No tienes", "ui_error"],
	["Necesitas", "ui_error"], ["necesitas", "ui_error"], ["Inventario lleno", "ui_error"], ["No se puede", "ui_error"],
	["Casilla ocupada", "ui_error"], ["Demasiado", "ui_error"], ["Hay un", "ui_error"], ["Hay alguien", "ui_error"],
	["Has ordeñado", "ordenar"], ["Has esquilado", "esquilar"], ["Barrenando:", "taladro"], ["Tu caballo viene", "silbido"],
	["Ningún caballo te oye", "silbido"], ["Las burbujas del pantano", "gas_barril"], ["Has botado", "chapoteo"], ["Has pescado", "pez_sacado"]]
## facción -> lo que se oye a lo lejos de su trabajo diurno
const LABOR_LEJANA := {"rastrojeros": "hacha_lejana", "rio": "remos_lejanos", "grises": "pico_lejano"}
const CAMPO_M := 28.0          # dentro: su campamento y su tema
const LEJOS_M := 170.0         # dentro: se oye su trabajo
const RODAR_M := 30.0          # carreta en marcha a esta distancia
const FIESTA_M := 35.0         # de la plaza en fiesta
const SIN_TONO := ["campana_alarma", "campana_fin", "orden_reunir", "orden_mantener", "orden_replegar", "orden_atacar",
	"cuerno_asalto", "cuerno_retirada", "aviso_asalto", "celebracion", "derrota", "botin_recuperado", "marcha_salida",
	"expedicion_llega", "hogar_construido", "nivel_mejora", "fabricar_listo", "ui_error", "ui_atras", "ui_abrir", "hambre_aviso",
	"gallo_amanecer", "aviso_atardecer", "dormir", "campana_hora", "cuerno_rastrojeros", "cuerno_rio", "cuerno_grises",
	"silbido_rastrojeros", "silbido_rio", "silbido_grises", "alianza_sellada", "paz_vuelve", "vasallo_jura",
	"faccion_tregua", "faccion_regalo", "guerra_tambores", "fiesta_palmas", "gas_alarma", "piratas_cuerno", "piratas_huyen",
	"logro", "pieza_faro", "faro_primera_piedra", "faro_cimientos", "faro_fuste", "faro_reinos", "faro_encendido"]
## Gente del pueblo (grupo "npc")
const GENTE_PAUSA := 4.0       # s entre dos murmullos, sean de quien sean
const GENTE_PERSONA := 10.0    # s antes de que repita la misma persona
const GENTE_CADA := [25.0, 55.0]   # s entre murmullos sueltos de una persona
const SALUDO_M := 3.0          # al acercarte te saludan
const SALUDO_CADA := 90.0
const ASUSTADOS := ["refugiarse", "pelear", "herido", "caido"]
## oficio -> [sonido mientras trabaja, s entre dos]
const OFICIO_SONIDO := {"agricultor": ["oficio_azada", 1.5], "lenador": ["golpe_madera", 1.3],
	"minero": ["mineral_golpe", 1.4], "pastor": ["comedero", 3.5], "cocinero": ["oficio_cocina", 2.4],
	"constructor": ["oficio_martillo", 1.1], "guardia": ["oficio_armas", 7.0], "cazador": ["arco_tensar", 3.0],
	"comerciante": ["monedas", 6.0], "sanador": ["oficio_vendas", 2.8]}
const BUCLE_ALCANCE := {"mercado_loop": 24.0, "taberna_loop": 20.0, "helices_loop": 34.0}   # el resto, 16 m
const CAMPANADAS := [9, 12, 15, 18, 21]   # horas que toca la campana del pueblo
const RAYO_TELA := 20.0        # tela perdida de golpe a partir de la que es un rayo
const FLECHA_TELA := 5.5       # hasta aquí, con piratas encima, es una flecha
const GAS_AVISO := 0.2         # parte del depósito por debajo de la que suena la alarma
const FARO_SONIDO := {1: "faro_cimientos", 2: "faro_fuste", 3: "faro_reinos"}   # fase terminada (la 4 es el encendido)
const FARO_ASIENTA := 2.0      # s al entrar en los que la obra ya hecha se apunta sin sonar

## Un efecto empieza a sonar (para subtítulos). `rel`: desplazamiento en pantalla desde quien oye (x<0 izquierda), o null.
signal sonando(id: String, rel: Variant)

var mudo := false                 # sin salida de audio (pruebas sin cabeza); la lógica sigue igual
var noche_forzada := false
var reloj := 0.0                  # segundos propios (caducidad de voces y esperas)
var oyente := Vector2.ZERO
var hay_oyente := false
var cam_yaw := 0.0
var historial: Array[String] = [] # últimos sonidos pedidos (depuración y pruebas)

var _meta: Dictionary = {}        # id -> [archivos]
var _streams: Dictionary = {}
var _voces: Array = []            # {p, id, hasta, desde}
var _ultima: Dictionary = {}      # id -> variante anterior
var _main: Node = null
var _visto := -10.0
var _jugadores: Dictionary = {}   # instance_id -> estado observado
var _bucles: Dictionary = {}      # id de bucle posicional -> AudioStreamPlayer2D
var _trabajo: AudioStreamPlayer
var _capas: Dictionary = {}       # "base" / "agua" -> {id, p: [a, b], i}
var _musica: AudioStreamPlayer
var musica_id := ""
var _musica_espera := 8.0
var _musica_vol := 0.0            # 0..1, fundido
var _turno := 0
var _t_entorno := 0.0
var _panel := false
var _pausa := false
var _hambre_t := 0.0
var _pendientes: Array = []      # [instante, id, posición]: sonidos a mitad de una animación
var _musica_fin := 0.0
var _clase_antes := ""
var _enemigos: Dictionary = {}    # instance_id -> {estado, reposo, aullido}
var _animales: Dictionary = {}    # instance_id -> {estado, t, lazo}
var _voz_libre := 0.0             # instante desde el que puede sonar otra voz de granja
var _especie_libre: Dictionary = {}
var _comedero_libre := 0.0
var _minas: Dictionary = {}       # casilla -> {stock, libre}
var _combate_hasta := 0.0
var _amenaza_hasta := 0.0
var _hora_antes := -1.0
var _sonado: Dictionary = {}      # aviso -> instante en que sonó (para no repetirlo)
var _guardia := [-10.0, Vector2.ZERO]   # último bloqueo oído por la señal de combate
var _buho_t := 12.0
var bajo_techo := false
var _aviso_hasta := 0.0           # un enemigo está avisando: el clima se aparta
var _trueno_t := 20.0
var _hielo_t := 15.0
var _fuego: Variant = null        # world.fire (puede no existir)
var fuego_auto := true           # las pruebas lo apagan para poner un doble
var _fuego_sucio := false
var _fuego_centro := Vector2i.ZERO
var _ardiendo: Array[Vector2i] = []
var _fuego_bucle: AudioStreamPlayer2D = null
var _aullido_libre := 0.0
var lugar := ""                   # dónde está el oyente: "cueva", "sumergido", "barco" o "" (al raso)
var _agujeros: Dictionary = {}    # casilla -> datos del agujero vistos (para saber qué ha cambiado)
var _agujeros_listos := false
var _ruinas_vistas: Dictionary = {}  # id de sitio -> [paso, resuelto, saqueado]
var _lanzado := false
var _picando := false
var _goteo_t := 4.0
var _casco_t := 3.0
var _gente: Dictionary = {}       # instance_id -> estado observado de una persona
var _gente_libre := 0.0           # instante desde el que puede sonar otro murmullo
var _gente_urgente := 0.0         # lo mismo para un susto, que espera menos
var _pueblo: Dictionary = {}      # pueblo en el que está el oyente (world.villages.of), o {}
var _yunque_t := 8.0
var fase_asalto := ""             # música de asalto: "" | "llegada" | "combate" | "fin"
var _raid_antes: Variant = null   # world.raids.cl_phase visto (null = aún nada)
var _sitio_antes := false         # había asalto o alarma
var _choque_hasta := 0.0
var _fin_hasta := 0.0
var _rotas: Dictionary = {}       # casilla -> instante en que sonó una rotura o una trampa
var campo := ""                   # facción en cuyo campamento está el oyente, o ""
var _campo_t := 0.0
var _lejos_t := 4.0
var _rodar_t := 0.0
var _fiesta_t := 0.0
var _fiesta_n := 0
var _en_fiesta := false
var vuelo := ""                    # el jugador local en el aire: "vuelo", "tormenta_aire" o ""
var _naves: Dictionary = {}        # id de nave -> estado observado (con sus esperas)
var combate_jefe := ""             # "<id>_<fase>" del jefe con el que lucha el oyente, o ""
var final_faro := false            # dura la fiesta del encendido
var _jefes: Dictionary = {}        # id de jefe -> [estado, fase] observados
var _faro: Array = []              # [fundado, fase, entregado] observados
var _faro_desde := -1.0

func _ready() -> void:
	mudo = DisplayServer.get_name() == "headless" or "--sin-sonido" in OS.get_cmdline_user_args()
	process_mode = Node.PROCESS_MODE_ALWAYS
	_asegurar_buses()
	var f := FileAccess.open(DIR + "sonidos.json", FileAccess.READ)
	if f != null:
		for e in JSON.parse_string(f.get_as_text())["sonidos"]:
			_meta[e["id"]] = e["archivos"]
	else:
		push_warning("Sonido: falta " + DIR + "sonidos.json")
	for i in VOCES:
		var p := AudioStreamPlayer2D.new()
		p.bus = "Efectos"
		p.attenuation = 1.2
		add_child(p)
		_voces.append({"p": p, "id": "", "hasta": 0.0, "desde": 0.0})
	_trabajo = _plano("Efectos")
	_musica = _plano("Musica")
	for c in ["base", "agua", "bichos", "clima", "viento", "altura"]:
		_capas[c] = {"nombre": c, "id": "", "i": 0, "p": [_plano("Ambiente"), _plano("Ambiente")]}
	get_tree().node_added.connect(_on_node)

func _plano(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.volume_db = -60.0
	add_child(p)
	return p

func _asegurar_buses() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	# tope de seguridad: muchas voces a la vez no deben recortar la salida (suelto no llega a actuar)
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter:
			return
	var tope := AudioEffectHardLimiter.new()
	tope.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, tope)

func _on_node(n: Node) -> void:
	if n is BaseButton and not n.pressed.is_connected(_clic):
		n.pressed.connect(_clic)

func _clic() -> void:
	play("ui_click")

# ------------------------------------------------------------------ reproducción
func existe(id: String) -> bool:
	return _meta.has(id)

func stream(id: String, variante: int = 0) -> AudioStream:
	var lista: Array = _meta.get(id, [])
	if lista.is_empty():
		return null
	var ruta: String = DIR + String(lista[variante % lista.size()])
	if not _streams.has(ruta):
		var s: AudioStream
		var abs_ruta := ProjectSettings.globalize_path(ruta)
		if ruta.ends_with(".ogg"):
			var o := AudioStreamOggVorbis.load_from_file(abs_ruta)
			if o != null:
				o.loop = not MUSICA.has(id) or _en_bucle(id)
			s = o
		else:
			s = AudioStreamWAV.load_from_file(abs_ruta)
		if s == null:
			push_warning("Sonido: no se pudo cargar " + ruta)
		_streams[ruta] = s
	return _streams[ruta]

func activas(id: String) -> int:
	var n := 0
	for v in _voces:
		if v["id"] == id and v["hasta"] > reloj:
			n += 1
	return n

func callar() -> void:
	for v in _voces:
		v["p"].stop()
		v["id"] = ""
		v["hasta"] = 0.0

## Toca `id`. `pos` = Vector2(x, z) en metros del mundo, o null (sin posición: interfaz y avisos propios).
## Devuelve el número de voz usada, o -1 si no suena (fuera de alcance o id desconocido).
func play(id: String, pos: Variant = null, vol_db: float = 0.0, tono_base: float = 1.0) -> int:
	if not EFECTOS.has(id) or not _meta.has(id):
		push_warning("Sonido desconocido: " + id)
		return -1
	var cfg: Array = EFECTOS[id]
	var alcance := float(cfg[2]) if cfg[2] > 0 else MAX_M
	var rel := Vector2.ZERO
	if pos != null and hay_oyente and cfg[2] > 0:
		rel = Vector2(pos) - oyente
		if rel.length() > alcance:
			return -1
	var libre := -1
	var misma := -1
	var vieja := 0
	var n := 0
	for i in _voces.size():
		var v: Dictionary = _voces[i]
		if v["hasta"] <= reloj:
			if libre < 0:
				libre = i
			continue
		if v["id"] == id:
			n += 1
			if misma < 0 or v["desde"] < _voces[misma]["desde"]:
				misma = i
		if v["desde"] < _voces[vieja]["desde"]:
			vieja = i
	var k := misma if n >= int(cfg[1]) else (libre if libre >= 0 else vieja)
	var total: int = _meta[id].size()
	var var_i := randi() % total
	if total > 1 and var_i == int(_ultima.get(id, -1)):
		var_i = (var_i + 1) % total
	_ultima[id] = var_i
	var s := stream(id, var_i)
	if s == null:
		return -1
	var voz: Dictionary = _voces[k]
	var tono := tono_base * (1.0 if id in SIN_TONO else randf_range(0.95, 1.05))
	voz["id"] = id
	voz["desde"] = reloj
	voz["hasta"] = reloj + s.get_length() / tono
	historial.append(id)
	if historial.size() > 200:
		historial.pop_front()
	var p: AudioStreamPlayer2D = voz["p"]
	p.stop()
	p.stream = s
	p.pitch_scale = tono
	p.volume_db = float(cfg[0]) + vol_db + (0.0 if id in SIN_TONO else randf_range(-1.2, 1.2))
	p.max_distance = alcance * PPM * 1.25
	p.position = _pantalla(rel)
	if not mudo:
		p.play()
	sonando.emit(id, _pantalla(rel) - _pantalla(Vector2.ZERO) if pos != null and hay_oyente and cfg[2] > 0 else null)
	return k

func _pantalla(rel: Vector2) -> Vector2:
	var c := get_viewport().get_visible_rect().size * 0.5
	# derecha y abajo de la cámara (ver Player._read_dir)
	return c + Vector2(rel.x * cos(cam_yaw) - rel.y * sin(cam_yaw), rel.x * sin(cam_yaw) + rel.y * cos(cam_yaw)) * PPM

# ------------------------------------------------------------------ ganchos del juego
## Mensaje del servidor al jugador (faltan materiales, fabricado, hogar...).
func mensaje(texto: String) -> void:
	for m in MENSAJES:
		if texto.contains(m[0]):
			play(m[1])
			return

## Petición de inventario o fabricación del jugador local.
func pedido(m: String, args: Array) -> void:
	if m == "srv_slot" and not args.is_empty():
		play("ui_click" if args[0] == "sel" else "inventario_mover")
	elif m == "srv_cancel":
		play("ui_atras")

## Golpe a un recurso (llamar antes de que el mundo quite el objeto de la vista).
func golpe(world: Node, t: Vector2i, roto: bool) -> void:
	var e: Dictionary = world._prop_entry(t)
	if e.is_empty() or not e["props"].has(t):
		# sin objeto bajo tierra: es la pared de roca que se está picando
		if _plano_de(world, Vector2(t)) in [1, 2, 3, 4]:
			var centro := Vector2(t.x + 0.5, t.y + 0.5)
			play("pico_pared", centro)
			if roto:
				play("excavar", centro)
		return
	var kind: String = e["props"][t].get_meta("kind")
	var pos := Vector2(t.x + 0.5, t.y + 0.5)
	match kind:
		"tree":
			play("golpe_madera", pos)
			if roto:
				play("arbol_cae", pos)
		"rock", "ore":
			play("mineral_golpe" if kind == "ore" else "golpe_piedra", pos)
			if roto:
				play("roca_rompe", pos)
		"pebble":
			play("golpe_piedra", pos, -8.0)
		"twig":
			play("golpe_madera", pos, -8.0)
		_:
			play("arbusto_recoger", pos)

## Cambio de edificio o estación (antes de aplicarlo a la vista).
func edificio(world: Node, t: Vector2i, b: Dictionary) -> void:
	var e: Dictionary = world._prop_entry(t)
	if e.is_empty():
		return
	var pos := Vector2(t.x + 0.5, t.y + 0.5)
	if b.is_empty():
		if e["blds"].has(t):
			play("construir_quitar", pos)
	elif not e["blds"].has(t):
		play("construir_colocar", pos)

## Cambio de un bloque o puerta (antes de aplicarlo).
func bloque(world: Node, k: Vector3i, b: Dictionary) -> void:
	if b.has("top") or world.building == null:
		return
	var old: Dictionary = world.building.get_block(k)
	var pos := Vector2(k.x + 0.5, k.z + 0.5)
	var casilla := Vector2i(k.x, k.z)
	if b.is_empty():
		if not old.is_empty() and not old.has("top"):
			if float(old.get("dmg", 0.0)) > 0.0:
				_rotas[casilla] = reloj
				_choque(pos)
				play(_rotura(old), pos)
			elif reloj - float(_rotas.get(casilla, -10.0)) > 0.5:     # lo de encima cae con lo roto
				play("construir_quitar", pos)
	elif not old.is_empty() and float(b.get("dmg", 0.0)) != float(old.get("dmg", 0.0)):
		var dano := float(b.get("dmg", 0.0)) - float(old.get("dmg", 0.0))
		if dano > 0.0:
			_choque(pos)
			play("golpe_fuerte" if dano >= float(Estructuras.data()["asalto"]["golpe_pieza_jefa"]) else _golpe_en(b), pos)
		else:
			play("reparar_pieza", pos)
	elif old.is_empty():
		play("construir_colocar", pos)
	elif b.get("p", "") == "puerta" and b.get("o", false) != old.get("o", false):
		if String(b.get("d", "")) in PORTONES:
			if b.get("o", false):
				play("porton_abrir", pos)
			else:
				play("porton_cerrar", pos)
				_pendientes.append([reloj + 0.6, "porton_tranca", pos])
		elif _en_cerca(world, k):
			play("cancela", pos)
		else:
			play("puerta_abrir" if b.get("o", false) else "puerta_cerrar", pos)

static func _golpe_en(b: Dictionary) -> String:
	var d := String(b.get("d", ""))
	if d in PORTONES:
		return "golpe_porton"
	if d != "":
		return "golpe_empalizada"
	return "golpe_puerta" if b.get("p", "") in ["puerta", "ventana"] else "golpe_empalizada"

static func _rotura(b: Dictionary) -> String:
	var d := String(b.get("d", ""))
	if d in PORTONES:
		return "porton_rompe"
	return "empalizada_rompe" if d != "" else "madera_rompe"

## Sonido que solo sabe el anfitrión (órdenes, perro, trampas, saqueo...): llega por world.alarm.cl_sonido.
func evento(id: String, pos: Variant = null) -> void:
	if pos != null and (id.begins_with("trampa_") or id == "estacas_pincha"):
		_choque(pos)
	play(id, pos)

func _choque(pos: Vector2) -> void:
	if hay_oyente and pos.distance_to(oyente) <= CHOQUE_M:
		_choque_hasta = reloj + CHOQUE_S

## Una puerta pegada a una cerca es la cancela del corral.
func _en_cerca(world: Node, k: Vector3i) -> bool:
	for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		if world.building.get_block(k + d).get("p", "") == "cerca":
			return true
	return false

## Un objeto del suelo desaparece (taker = 0: caducó).
func recogida(world: Node, id: int, taker: int) -> void:
	if taker != 0 and world.drops.has(id):
		var d: Dictionary = world.drops[id]
		play("recoger_objeto", Vector2(d["x"], d["z"]))

## Una vez por fotograma desde Main: oyente, jugadores, bucles, ambiente, música e interfaz.
func frame(main: Node, delta: float) -> void:
	if _main != main:
		if is_instance_valid(_main) and reloj - _visto < 0.5:
			return
		_main = main
		_jugadores.clear()
		_olvidar()
		_soltar_fuego()
	_visto = reloj
	var lp: Node = main.local_player
	if not main.playing or lp == null or main.world == null or not main.world.started:
		hay_oyente = false
		_olvidar()
		return
	var world: Node = main.world
	oyente = Vector2(lp.dx, lp.dz)
	hay_oyente = true
	cam_yaw = main.cam_yaw
	for p in main.players.get_children():
		observar(world, p, delta)
	_conectar(world)
	_observar_enemigos(world, delta)
	_observar_animales(world, delta)
	_observar_gente(world, delta)
	_observar_asalto(world)
	_observar_mundo_vivo(world, delta)
	_observar_aire(world, lp, delta)
	_observar_jefes(world)
	_observar_faro(world)
	_reloj_paso(world)
	_interfaz(main)
	_hambre(lp, delta)
	_t_entorno -= delta
	if _t_entorno <= 0.0:
		_t_entorno = 0.5
		_entorno(world, lp)
		_ruinas(world)
	_pesca(world)
	_revisar_fuego(world, main)
	_trabajo_fabricar(world)

func _interfaz(main: Node) -> void:
	var ui: Variant = main.get("ui")
	var hud: Variant = main.get("hud")
	var panel: bool = ui != null and ui.has_method("any_open") and ui.any_open()
	var box: Variant = hud.get("pause_box") if hud != null else null
	var pausa: bool = box != null and box.visible
	if panel != _panel or pausa != _pausa:
		play("ui_abrir" if (panel and not _panel) or (pausa and not _pausa) else "ui_atras")
	_panel = panel
	_pausa = pausa

func _hambre(lp: Node, delta: float) -> void:
	_hambre_t = maxf(0.0, _hambre_t - delta)
	if lp.food < float(Economy.data["hambre"]["sin_aguante_bajo"]) and lp.hp > 0.0 and _hambre_t <= 0.0:
		_hambre_t = 45.0
		play("hambre_aviso")

func _trabajo_fabricar(world: Node) -> void:
	var on: bool = not world.eco.my_job.is_empty()
	if on and _trabajo.stream == null:
		_trabajo.stream = stream("fabricar_trabajo")
		_trabajo.volume_db = BUCLES["fabricar_trabajo"]
		if not mudo:
			_trabajo.play()
	elif not on and _trabajo.stream != null:
		_trabajo.stop()
		_trabajo.stream = null

# ------------------------------------------------------------------ jugadores (propio y ajenos)
## Deduce los sonidos de un jugador de su estado replicado.
func observar(world: Node, p: Node, delta: float) -> void:
	var key := p.get_instance_id()
	var anim: String = p.anim
	if not _jugadores.has(key):
		_jugadores[key] = {"anim": anim, "seq": p.anim_seq, "hp": p.hp, "fase": -1, "agua": false, "herido_t": 0.0,
			"xz": Vector2(p.dx, p.dz), "plano": _plano_de(world, Vector2(p.dx, p.dz)), "monta": _monta(p), "v": 0.0, "ritmo": 0.0}
		return
	var o: Dictionary = _jugadores[key]
	var pos := Vector2(p.dx, p.dz)
	var monta := _monta(p)
	var en_agua: bool = monta != "boat" and monta != "dive" and p.dy < 0.3 and world.wg.liquid(pos.x, pos.y)
	if en_agua and not o["agua"]:
		play("chapoteo", pos, 0.0 if anim.begins_with("swim") else -6.0)
	o["agua"] = en_agua
	if anim != o["anim"] or p.anim_seq != o["seq"]:
		_al_empezar(p, anim, o["anim"], pos)
	if p.hp < float(o["hp"]) - 0.5 and p.hp > 0.0 and reloj >= o["herido_t"]:
		o["herido_t"] = reloj + 0.4
		if anim.begins_with("block"):
			# si la señal de combate ya lo contó (bloqueo o guardia rota), no suena dos veces
			if not (reloj - float(_guardia[0]) < 0.6 and pos.distance_to(_guardia[1]) < 3.0):
				play("escudo_bloqueo", pos)
		else:
			play("herido_fuerte" if float(o["hp"]) - p.hp >= 8.0 else "herido", pos)
	o["hp"] = p.hp
	o["anim"] = anim
	o["seq"] = p.anim_seq
	var plano := _plano_de(world, pos)
	if plano != int(o.get("plano", plano)):
		_cambio_de_plano(world, int(o["plano"]), plano, pos)
	o["plano"] = plano
	_montado(world, p, o, monta, pos, delta)
	# pasos y brazadas al ritmo de los fotogramas
	var actor: Variant = p.actor
	if actor == null:
		return
	var nada: bool = actor.anim == "swim"
	var anda: bool = p.moving and (actor.anim in ["walk", "run", "sprint", "walk_hurt", "crouch_walk", "block_walk"] or "_attack_" in actor.anim)
	if not nada and not anda:
		o["fase"] = -1
		return
	var fase := int(actor.phase() * (1.0 if nada else 2.0))   # dos apoyos por ciclo; una brazada
	if fase != o["fase"]:
		if o["fase"] >= 0:
			if nada:
				play("nado_braza", pos)
			else:
				var vol := -6.0 if actor.anim == "crouch_walk" else (1.5 if actor.anim in ["run", "sprint"] else 0.0)
				var suelo := _con_nieve(world, superficie(world, pos.x, pos.y, p.dy), pos)
				if suelo in ["paso_madera", "paso_piedra"] and _dentro(world, pos, p.dy):
					suelo = "paso_interior"
				play(suelo, pos, vol)
		o["fase"] = fase

func _al_empezar(p: Node, anim: String, antes: String, pos: Vector2) -> void:
	if anim.begins_with("attack_") or "_attack_" in anim:
		# pasar el mismo tajo de parado a andando no lo repite
		var mismo := ("_attack_" in anim or "_slash" in anim) and ("_attack_" in antes or "_slash" in antes) \
			and anim.right(1) == antes.right(1) and anim != antes
		if p.get("_bow") == true:      # solo se sabe del jugador propio
			play("arco_tensar", pos)
		elif not mismo:
			play("espada_swing", pos, 2.0 if anim == "attack_heavy" else 0.0)
		return
	if anim == antes and not anim in ["roll", "jump_start", "climb_ledge", "eat", "drink"]:
		return
	match anim:
		"roll":
			play("voltereta", pos)
		"climb_ledge":
			play("trepar", pos)
		"jump_start":
			play("salto", pos)
		"land":
			play("aterrizaje", pos)
		"death":
			play("muerte", pos)
		"sleep":
			dormir()
		"eat":
			play("comer", pos)
		"drink":
			play("beber", pos)
		"use_tool":
			if p.equipped("main_hand") == "hoe":
				_pendientes.append([reloj + 0.25, "pala_tierra", pos])   # cuando entra la hoja

static func _monta(p: Node) -> String:
	var r: Variant = p.get("ride")
	return String(r.get("type", "")) if r is Dictionary else ""

static func _plano_de(world: Node, pos: Vector2) -> int:
	var wg: Variant = world.get("wg")
	return 0 if wg == null or wg.gen < 3 else int(wg.plane_of(pos.x, pos.y))

## Quien cambia de capa junto a un agujero equipado suena a lo que ha usado.
func _cambio_de_plano(world: Node, antes: int, ahora: int, pos: Vector2) -> void:
	var capas: Variant = world.get("layers")
	if capas == null or absi(ahora - antes) != 1 or maxi(antes, ahora) > 4:
		return
	var h: Dictionary = capas.hole_near(pos.x, pos.y, 8.0)
	if not h.is_empty() and h["from"] == mini(antes, ahora) and h["eq"] != "":
		play(h["eq"] + "_usar", pos)

## Caballo, barco y buceo: cada uno tiene su ritmo mientras dura.
func _montado(world: Node, p: Node, o: Dictionary, monta: String, pos: Vector2, delta: float) -> void:
	var avance := pos.distance_to(o.get("xz", pos))
	o["xz"] = pos
	if delta > 0.0 and avance < 4.0:      # un salto mayor es un traslado, no velocidad
		o["v"] = lerpf(float(o.get("v", 0.0)), avance / delta, minf(1.0, delta * 6.0))
	var nueva: bool = monta != String(o.get("monta", ""))
	o["monta"] = monta
	if monta == "":
		return
	if nueva:
		o["ritmo"] = 0.0
		if monta == "dive":
			play("chapoteo", pos)
	o["ritmo"] = float(o.get("ritmo", 0.0)) - delta
	if o["ritmo"] > 0.0:
		return
	match monta:
		"dive":
			play("burbujas", pos)
			o["ritmo"] = randf_range(2.5, 4.5)
		"horse":
			if p.moving:
				var galopa: bool = float(o["v"]) > GALOPE_MS
				play("galope" if galopa else "caballo_paso", pos)
				o["ritmo"] = 0.42 if galopa else 0.55
		"boat":
			if p.moving:
				var boats: Variant = world.get("boats")
				var bid: int = 0 if boats == null else boats.boat_of(p.peer_id)
				if bid != 0 and boats.boats[bid]["k"] == "velero":
					play("vela_flamea", pos)
					o["ritmo"] = randf_range(2.5, 4.5)
				else:
					play("remo", pos)
					o["ritmo"] = 1.3

# ------------------------------------------------------------------ agujeros, ruinas y pesca
## Un agujero cambia (señal replicada): se ha abierto o ensanchado, o le han puesto o quitado equipo.
func _on_agujero(t: Vector2i, datos: Dictionary) -> void:
	var antes: Dictionary = _agujeros.get(t, {})
	if datos.is_empty():
		_agujeros.erase(t)
	else:
		_agujeros[t] = datos.duplicate()
	if not hay_oyente or not is_instance_valid(_main):
		return
	var world: Node = _main.world
	var desde := _plano_de(world, Vector2(t))
	var mio := _plano_de(world, oyente)
	var casilla: Vector2i = Capas.shift(t, desde, desde + 1) if mio == desde + 1 else t
	var pos := Vector2(casilla) + Vector2.ONE * float(datos.get("s", antes.get("s", 1))) * 0.5
	var eq := String(datos.get("eq", ""))
	var eq_antes := String(antes.get("eq", ""))
	var by := String(datos.get("by", "natural"))
	if by != "natural" and int(datos.get("s", 0)) > int(antes.get("s", 0)):
		play("carga_explosion" if by == "carga" else "excavar", pos)
	elif eq != eq_antes:
		play((eq if eq != "" else eq_antes) + "_usar", pos)

## Losas, sello y cofre: se deducen de world.ruins.states (replicado) para las ruinas de alrededor.
func _ruinas(world: Node) -> void:
	var r: Variant = world.get("ruins")
	if r == null or world.building == null:
		return
	var cambios: Dictionary = {}
	for id in r.states:
		var st: Dictionary = r.states[id]
		var ahora := [int(st["step"]), bool(st["solved"]), bool(st["looted"])]
		var antes: Variant = _ruinas_vistas.get(id)
		if antes != null and antes != ahora:
			cambios[id] = [antes, ahora]
		_ruinas_vistas[id] = ahora
	if cambios.is_empty():
		return
	for e in world.building.site_stamps().sites(world.chunk_of(Vector2i(floori(oyente.x), floori(oyente.y)))):
		var c: Variant = cambios.get(e[0]["id"])
		if c == null:
			continue
		var pos: Vector2 = e[0]["pos"] + Vector2(e[1])
		if c[1][2] and not c[0][2]:
			play("cofre_ruina", pos)
		if c[1][1] and not c[0][1]:
			play("losa_sello", pos)
		elif c[1][0] > c[0][0]:
			play("losa_pisar", pos)
		elif c[1][0] < c[0][0]:
			play("losa_apaga", pos)

## Solo la caña propia: world.fishing lleva `casting` y `biting` del jugador local.
func _pesca(world: Node) -> void:
	var f: Variant = world.get("fishing")
	if f == null:
		return
	if f.casting != _lanzado:
		play("cana_lanzar" if f.casting else "cana_recoger", oyente)
	if f.biting and not _picando:
		play("pez_pica", oyente)
	_lanzado = f.casting
	_picando = f.biting

# ------------------------------------------------------------------ combate y enemigos
func _conectar(world: Node) -> void:
	var f: Variant = world.get("fire")
	if fuego_auto and f is Object:
		conectar_fuego(f)
	var capas: Variant = world.get("layers")
	if capas != null:
		if not _agujeros_listos:       # lo que ya estaba abierto no suena
			_agujeros_listos = true
			for t in capas.index:
				_agujeros[t] = capas._stored(t).duplicate()
		if not capas.hole_changed.is_connected(_on_agujero):
			capas.hole_changed.connect(_on_agujero)
	var c: Variant = world.get("combat")
	if c == null:
		return
	if not c.fx.is_connected(_on_fx):
		c.fx.connect(_on_fx)
	if not c.arrow_fired.is_connected(_on_flecha):
		c.arrow_fired.connect(_on_flecha)

func _on_fx(kind: String, pos: Vector2) -> void:
	match kind:
		"bloqueo":
			_guardia = [reloj, pos]
			play("escudo_bloqueo", pos)
		"guardia_rota":
			_guardia = [reloj, pos]
			play("guardia_rota", pos)
		"armadura":
			play("golpe_armadura", pos)

func _on_flecha(desde: Vector2, hasta: Vector2) -> void:
	play("flecha_disparo", desde)
	_pendientes.append([reloj + desde.distance_to(hasta) / 35.0, "flecha_impacto", hasta])

## Los enemigos no llaman al audio: se deduce de `kind` y `state`, que son iguales en anfitrión y cliente.
func _observar_enemigos(world: Node, delta: float) -> void:
	var vistos: Dictionary = {}
	var noche := es_noche(world)
	for n in get_tree().get_nodes_in_group("enemy"):
		if not world.is_ancestor_of(n):
			continue
		var kind := String(n.get("kind"))
		if BANDIDOS.has(kind):
			_observar_bandido(n, kind, vistos)
			continue
		if not kind in CLASES_ENEMIGO:
			continue
		var estado := String(n.get("state"))
		var pos: Vector2 = n.combat_pos()
		var key: int = n.get_instance_id()
		var o: Dictionary = _enemigos.get(key, {})
		if o.is_empty():          # recién aparecido: sin ruido hasta que cambie
			o = {"estado": estado, "reposo": randf_range(3.0, 10.0), "aullido": randf_range(8.0, 30.0)}
		elif estado != o["estado"]:
			var sufijo: String = ESTADO_SONIDO.get(estado, "")
			if sufijo != "" and (estado != "alert" or o["estado"] in ["idle", "patrol", "return"]):
				play(String(VOZ_PRESTADA.get(kind, kind)) + "_" + sufijo, pos)
			o["estado"] = estado
			if estado in ["windup", "alert"] and pos.distance_to(oyente) <= AMENAZA_M:
				_aviso_hasta = reloj + 1.5
		vistos[key] = o
		if estado == "dead":
			continue
		var d := pos.distance_to(oyente)
		if d <= COMBATE_M and estado in PERSIGUEN:
			_combate_hasta = reloj + 6.0
		if d <= AMENAZA_M:
			_amenaza_hasta = reloj + 10.0
		if estado in ["idle", "patrol"]:
			o["reposo"] -= delta
			if o["reposo"] <= 0.0:
				o["reposo"] = randf_range(6.0, 14.0)
				play(String(VOZ_PRESTADA.get(kind, kind)) + "_reposo", pos)
		if kind == "lobo" and noche and estado in ["idle", "patrol", "alert", "chase", "search"]:
			o["aullido"] -= delta
			if o["aullido"] <= 0.0:
				o["aullido"] = randf_range(25.0, 60.0)
				if reloj >= _aullido_libre:       # la manada no aúlla toda a la vez
					_aullido_libre = reloj + 15.0
					play("aullido", pos)
	_enemigos = vistos

## Bandidos y su jefa: gritos al lanzarse, avisar, golpear, caer y rendirse (`state` replicado).
func _observar_bandido(n: Node, kind: String, vistos: Dictionary) -> void:
	var estado := String(n.get("state"))
	var pos: Vector2 = n.combat_pos()
	var key: int = n.get_instance_id()
	var o: Dictionary = _enemigos.get(key, {})
	if o.is_empty():
		o = {"estado": estado}
	elif estado != o["estado"]:
		var voz: String = BANDIDOS[kind]
		var id := ""
		match estado:
			"alert", "chase":
				if o["estado"] in ["idle", "patrol", "return", "block"]:
					id = "bandido_alerta"
			"windup":
				id = "arco_tensar" if kind == "bandido_arquero" else "bandido_aviso"
			"attack":
				id = "bandido_ataque"
			"hurt":
				id = "bandido_herido"
			"down", "dead":
				if not o["estado"] in ["down", "dead"]:
					id = "bandido_muerte"
			"surrender":
				id = "bandido_rendido"
		if voz == "jefa" and id in ["bandido_alerta", "bandido_aviso"]:
			id = "jefa_grito"
		if id != "":
			play(id, pos)
		o["estado"] = estado
		if estado in ["windup", "alert"] and pos.distance_to(oyente) <= AMENAZA_M:
			_aviso_hasta = reloj + 1.5
		if estado in ["windup", "attack", "hurt", "down", "dead"]:
			_choque(pos)
	vistos[key] = o
	if estado in ["dead", "down", "surrender"]:
		return
	var d := pos.distance_to(oyente)
	if d <= COMBATE_M and estado in PERSIGUEN:
		_combate_hasta = reloj + 6.0
	if d <= AMENAZA_M:
		_amenaza_hasta = reloj + 10.0

# ------------------------------------------------------------------ asaltos
## Cuernos y fase de la música a partir de lo replicado: world.raids.cl_phase y world.alarm.active().
## llegada (hay asalto o alarma, aún sin golpes) -> combate -> fin (retirada o rematada).
func _observar_asalto(world: Node) -> void:
	var raids: Variant = world.get("raids")
	var alarma: Variant = world.get("alarm")
	if raids == null or alarma == null:
		return
	var raid: String = raids.cl_phase
	var sitio: bool = raid != "" or alarma.active()
	if _raid_antes != null and raid != _raid_antes:
		if raid == "asalto":
			play("cuerno_asalto")
		elif raid == "huida":
			play("cuerno_retirada")
	var f := fase_asalto
	if raid == "huida":
		f = "fin"
	elif (raid == "asalto" and _raid_antes != "asalto") or (sitio and not _sitio_antes):
		f = "llegada"
		_choque_hasta = 0.0       # lo de antes no cuenta: primero se llega
	elif not sitio and f in ["llegada", "combate"]:
		f = "fin"
	if f == "llegada" and reloj < _choque_hasta:
		f = "combate"
	elif f == "fin" and fase_asalto == "fin" and not sitio and reloj >= _fin_hasta:
		f = ""
	if f == "fin" and fase_asalto != "fin":
		var s := stream("musica_asalto_fin")
		_fin_hasta = reloj + (s.get_length() + 2.0 if s != null else 0.0)
	fase_asalto = f
	_raid_antes = raid
	_sitio_antes = sitio

# ------------------------------------------------------------------ facciones y mundo vivo
## Campamentos, su trabajo a lo lejos, carretas en marcha y fiesta: todo a partir de lo replicado.
func _observar_mundo_vivo(world: Node, delta: float) -> void:
	_campo_t -= delta
	_lejos_t -= delta
	_rodar_t -= delta
	_fiesta_t -= delta
	var f: Variant = world.get("factions")
	var cerca := ""
	var lejos := ""
	var dc := CAMPO_M
	var dl := LEJOS_M
	if f != null:
		for id in f.groups:
			var d: float = oyente.distance_to(f.groups[id]["pos"])
			if d <= dc:
				dc = d
				cerca = id
			elif d > CAMPO_M and d <= dl:
				dl = d
				lejos = id
	if cerca != campo:
		campo = cerca
		_campo_t = 0.0
	if campo != "" and _campo_t <= 0.0:
		_campo_t = randf_range(5.0, 11.0)
		play("campamento_" + campo, f.groups[campo]["pos"])
	var hora: Variant = world.get("hora")
	if lejos != "" and _lejos_t <= 0.0 and hora != null and float(hora) >= 7.0 and float(hora) < 20.0:
		_lejos_t = randf_range(9.0, 20.0)
		play(LABOR_LEJANA[lejos], f.groups[lejos]["pos"])
	var c: Variant = world.get("caravans")
	if c == null:
		return
	for r in c.seen:          # [id, x, z, estado, dx, dz, destino]
		var at := Vector2(r[1], r[2])
		if r[3] == "viaje" and _rodar_t <= 0.0 and oyente.distance_to(at) <= RODAR_M:
			_rodar_t = 1.7
			play("carreta_rueda", at)
	_en_fiesta = false
	if c.feast_today() and not _pueblo.is_empty() and _pueblo.has("plaza"):
		var plaza: Vector2 = Vector2(_pueblo["plaza"]) + Vector2(0.5, 0.5)
		_en_fiesta = oyente.distance_to(plaza) <= FIESTA_M
		if _en_fiesta and _fiesta_t <= 0.0:
			_fiesta_t = randf_range(3.5, 7.0)
			_fiesta_n += 1
			play("fiesta_vitores" if _fiesta_n % 2 == 0 else "fiesta_palmas", plaza)

# ------------------------------------------------------------------ las grandes metas
## Jefes: voz al despertar y al avisar, su golpe, el cambio de fase y la caída. Todo sale de world.bosses.live
## (replicado), así que suena igual en anfitrión y cliente.
func _observar_jefes(world: Node) -> void:
	var jefes: Variant = world.get("bosses")
	combate_jefe = ""
	if jefes == null:
		return
	var vistos: Dictionary = {}
	for id in jefes.live:
		var b: Node = jefes.live[id]
		var estado := String(b.state)
		var fase := int(b.phase)
		var pos: Vector2 = b.pos
		var lucha: bool = estado in b.FIGHTING
		var o: Array = _jefes.get(id, [])
		var voz: String = "jefe_" + id + "_"
		if o.is_empty():          # recién visto: solo saluda si ya está peleando
			if lucha:
				play(voz + "voz", pos)
		elif lucha and fase > int(o[1]):
			play(voz + "fase", pos)
		elif estado != o[0]:
			if estado == "golpe":
				play(voz + String(b.attack), pos)
			elif estado == "aviso" or (lucha and o[0] == "reposo"):
				play(voz + "voz", pos)
				if estado == "aviso" and pos.distance_to(oyente) <= AMENAZA_M:
					_aviso_hasta = reloj + 1.5
			elif estado in ["calma", "muerto"] and not o[0] in ["calma", "muerto"]:
				play(voz + "caida", pos)
		vistos[id] = [estado, fase]
		# la música es de quien está en la arena (como la barra de vida)
		if lucha and pos.distance_to(oyente) <= jefes.cfg("arena_m") + 4.0:
			combate_jefe = "%s_%d" % [id, fase]
	_jefes = vistos

## El Gran Faro: primera piedra, entregas y fases terminadas (world.project.state, replicado).
func _observar_faro(world: Node) -> void:
	var p: Variant = world.get("project")
	final_faro = false
	if p == null:
		return
	final_faro = float(p._party_t) > 0.0
	var entregado := 0
	for item in p.state.get("given", {}):
		entregado += int(p.state["given"][item])
	var ahora := [p.founded(), p.phase(), entregado]
	if _faro_desde < 0.0:
		_faro_desde = reloj
	if reloj - _faro_desde >= FARO_ASIENTA and not _faro.is_empty():
		if ahora[0] and not _faro[0]:
			play("faro_primera_piedra")
		elif ahora[1] > _faro[1]:
			if FARO_SONIDO.has(ahora[1]):
				play(FARO_SONIDO[ahora[1]])
		elif ahora[2] > _faro[2]:
			play("faro_entrega", p.center())
	_faro = ahora

# ------------------------------------------------------------------ el cielo
## Globos y dirigibles: todo se deduce de world.air.list (replicado), así que suena igual en anfitrión y cliente.
func _observar_aire(world: Node, lp: Node, delta: float) -> void:
	var air: Variant = world.get("air")
	vuelo = ""
	if air == null:
		return
	var vistos: Dictionary = {}
	for id in air.list:
		var c: Dictionary = air.list[id]
		var ahora := _foto_nave(c)
		var o: Dictionary = _naves.get(id, {})
		if o.is_empty():          # recién vista: callada hasta que le pase algo
			o = {"esperas": {}}
		else:
			_cambios_nave(c, o, ahora)
		o.merge(ahora, true)
		vistos[id] = o
		_ratos_nave(world, c, o, delta)
	_naves = vistos
	var mia: int = air.craft_of(lp.peer_id)
	var alto := 0.0
	if mia != -1 and _naves.has(mia) and _naves[mia]["arriba"]:
		var c: Dictionary = air.list[mia]
		alto = float(c["h"])
		vuelo = "tormenta_aire" if Viento.state(world, c["pos"], world.game_time) == "tormenta" else "vuelo"
	_capa("altura", "viento_altura_loop" if vuelo != "" else "", -8.0 + minf(alto, 3.0) * 3.0)

func _foto_nave(c: Dictionary) -> Dictionary:
	var h := float(c["h"])
	return {"arriba": h > 0.001, "h": h, "moored": bool(c["moored"]), "anchored": bool(c.get("anchored", false)),
		"marcha": bool(c.get("marcha", false)), "rumbo": int(c.get("rumbo", 0)), "lastre": int(c["lastre"]),
		"fuel": float(c["fuel"]), "tela": float(c["tela"]), "pir": c.has("pir"),
		"gente": c["aboard"].size() + int(c.get("npc_n", 0)) + int(c.get("troop_n", 0))}

## Lo que acaba de cambiar en una nave: cada cosa toca lo suyo, donde está.
func _cambios_nave(c: Dictionary, o: Dictionary, a: Dictionary) -> void:
	var pos: Vector2 = c["pos"]
	var barco := Dirigible.is_ship(c)
	var poso: bool = o["arriba"] and not a["arriba"]
	var pierde: float = float(o["tela"]) - float(a["tela"])
	if a["moored"] != o["moored"]:
		play("amarre_mastil" if a["moored"] else "amarre_soltar", pos)
	if a["anchored"] != o["anchored"]:
		play("ancla_echar" if a["anchored"] else "ancla_subir", pos)
	if a["arriba"] and not o["arriba"]:
		play("tela_inflar", pos)
	elif poso and not a["moored"]:
		play("golpe_tierra" if pierde > 0.5 and pierde < RAYO_TELA else "toma_tierra", pos)
		play("tela_desinflar", pos)
	if pierde >= RAYO_TELA:
		play("rayo_aire", pos)
	elif pierde > 0.5 and not poso:
		play("piratas_flecha" if a["pir"] and pierde <= FLECHA_TELA else "tela_rasga", pos)
	elif pierde < -0.5:
		play("tela_remendar", pos)
	if float(a["fuel"]) - float(o["fuel"]) > 0.5:
		play("gas_cargar" if barco else "carbon_echar", pos)
	elif not barco and a["fuel"] <= 0.0 and o["fuel"] > 0.0:
		play("quemador_apagado", pos)
	if a["lastre"] < o["lastre"]:
		play("lastre_soltar", pos)
	if a["gente"] != o["gente"]:
		play("cuerda_embarcar" if a["gente"] > o["gente"] else "cuerda_bajar", pos)
	if a["marcha"] != o["marcha"]:
		play("helices_arranca" if a["marcha"] else "helices_para", pos)
	if a["rumbo"] != o["rumbo"]:
		play("timon_vira", pos)
	if a["pir"] != o["pir"]:
		play("piratas_cuerno" if a["pir"] else "piratas_huyen", pos)
		if a["pir"]:
			_choque(pos)

## Toca `id` cada [a, b] segundos mientras `si`; la primera vez, enseguida.
func _rato(o: Dictionary, id: String, si: bool, delta: float, a: float, b: float, pos: Vector2) -> void:
	var e: Dictionary = o["esperas"]
	if not si:
		e.erase(id)
		return
	var t: float = float(e.get(id, randf_range(0.2, 0.8))) - delta
	if t <= 0.0:
		t = randf_range(a, b)
		play(id, pos)
	e[id] = t

## Lo que se repite mientras dura: quemador, tela, crujidos, pedales, alarma, tormenta y piratas.
func _ratos_nave(world: Node, c: Dictionary, o: Dictionary, delta: float) -> void:
	var pos: Vector2 = c["pos"]
	if pos.distance_to(oyente) > 130.0:
		o["esperas"].clear()
		return
	var barco := Dirigible.is_ship(c)
	var arriba: bool = o["arriba"]
	var sube := float(c["vh"]) > 0.01
	if not barco:
		var prende: bool = sube and float(c["fuel"]) > 0.0
		if prende and not o.get("sube", false):
			play("quemador_encender", pos)
		o["sube"] = prende
		_rato(o, "quemador_llama", prende, delta, 2.2, 3.4, pos)
	var sujeta: bool = o["moored"] or o["anchored"]
	_rato(o, "cuerda_cruje", sujeta, delta, 6.0, 12.0, pos)
	_rato(o, "tela_flamea", arriba and not sujeta, delta, 5.0, 10.0, pos)
	_rato(o, "casco_aire_cruje" if barco else "cesta_cruje", arriba, delta, 5.0, 11.0, pos)
	_rato(o, "helices_pedaleo", barco and arriba and o["marcha"] and int(c.get("npc_n", 0)) > 0 and float(c["fuel"]) > 0.0,
		delta, 1.3, 2.0, pos)
	if barco:
		_rato(o, "gas_alarma", arriba and float(c["fuel"]) < float(Aire.cfg_of(c)["gas_max"]) * GAS_AVISO, delta, 9.0, 11.0, pos)
	_rato(o, "racha_tormenta", arriba and Viento.state(world, pos, world.game_time) == "tormenta", delta, 3.5, 7.0, pos)
	_rato(o, "piratas_gritos", o["pir"], delta, 4.0, 8.0, pos)

## El bucle de las hélices, en el dirigible en marcha más cercano.
func _sonar_aire(world: Node, cerca: Dictionary) -> void:
	var air: Variant = world.get("air")
	if air == null:
		return
	for c in air.list.values():
		if not c.get("marcha", false) or float(c["h"]) <= 0.0 or int(c.get("npc_n", 0)) <= 0 or float(c["fuel"]) <= 0.0:
			continue
		var d: float = oyente.distance_to(c["pos"])
		if d < float(BUCLE_ALCANCE["helices_loop"]) and (not cerca.has("helices_loop") or d < cerca["helices_loop"][0]):
			cerca["helices_loop"] = [d, c["pos"]]

# ------------------------------------------------------------------ gente y pueblo
## Las personas no llaman al audio: se deduce de `state`, `job`, `anim`, `moving` y su ficha (todo replicado).
## Murmullos espaciados: una pausa común y otra por persona.
func _observar_gente(world: Node, delta: float) -> void:
	var vistos: Dictionary = {}
	for n in get_tree().get_nodes_in_group("npc"):
		if not world.is_ancestor_of(n):
			continue
		var estado := String(n.get("state"))
		var pos: Vector2 = n.combat_pos()
		var ficha: Variant = n.get("ficha")
		var problema := String(ficha.get("problema", "")) if ficha is Dictionary else ""
		var key: int = n.get_instance_id()
		var o: Dictionary = _gente.get(key, {})
		if o.is_empty():          # recién vista: callada hasta que le toque
			o = {"estado": estado, "problema": problema, "anim": String(n.get("anim")), "t": randf_range(6.0, GENTE_CADA[1]), "libre": 0.0,
				"saludo": 0.0, "golpe": randf_range(0.3, 1.0), "paso": 0.0}
		vistos[key] = o
		var anim := String(n.get("anim"))
		if anim != o["anim"]:
			if anim.begins_with("attack_") or "_attack_" in anim:
				play("espada_swing", pos)
				_choque(pos)
			elif anim == "hurt":
				play("herido", pos)
			o["anim"] = anim
		if estado != o["estado"]:
			if estado == "pelear" and ficha is Dictionary and ficha.get("milicia", false):
				play("grito_milicia", pos)
			if estado in ASUSTADOS and not o["estado"] in ASUSTADOS:
				_voz_gente(n, o, "miedo", true)
			elif estado == "comer":
				_voz_gente(n, o, "alegria")
			o["estado"] = estado
		if problema != o["problema"]:
			if problema != "":
				_voz_gente(n, o, "queja")
			o["problema"] = problema
		var moving: bool = n.get("moving") == true
		if moving:
			o["paso"] -= delta
			var cuerpo: Variant = n.get("st")
			if o["paso"] <= 0.0 and cuerpo != null and _dentro(world, pos, cuerpo.y):
				o["paso"] = 0.5
				play("paso_interior", pos, -5.0)
		if estado == "dormir" or estado == "caido":
			continue
		if pos.distance_to(oyente) <= SALUDO_M and reloj >= o["saludo"] and not estado in ASUSTADOS:
			if _voz_gente(n, o, "queja" if problema != "" else "saludo"):
				o["saludo"] = reloj + SALUDO_CADA
		# herramientas: solo en su puesto y haciendo algo (sin materiales se quedan en "idle")
		if estado == "trabajar" and not moving and String(n.get("anim")) != "idle":
			o["golpe"] -= delta
			if o["golpe"] <= 0.0:
				var oficio := String(n.get("job"))
				var cfg: Array = OFICIO_SONIDO.get(oficio, [])
				if not cfg.is_empty():
					o["golpe"] = float(cfg[1]) * randf_range(0.85, 1.2)
					var id: String = cfg[0]
					if oficio == "constructor" and randf() < 0.35:
						id = "oficio_serrucho"
					play(id, pos, -3.0)
		o["t"] -= delta
		if o["t"] <= 0.0:
			var emocion := "duda"
			if problema != "":
				emocion = "queja"
			elif estado in ASUSTADOS:
				emocion = "miedo"
			elif estado in ["ocio", "comer"]:
				emocion = ["duda", "alegria", "saludo"][randi() % 3]
			o["t"] = randf_range(GENTE_CADA[0], GENTE_CADA[1]) if _voz_gente(n, o, emocion) else randf_range(3.0, 9.0)
	_gente = vistos

## Cada persona tiene siempre la misma voz (una de 6) y su propio tono.
static func voz_de(npc_id: String) -> Array:
	return [1 + posmod(hash(npc_id), 6), 0.95 + posmod(hash(npc_id + "tono"), 11) * 0.01]

func _voz_gente(n: Node, o: Dictionary, emocion: String, urgente: bool = false) -> bool:
	if reloj < (_gente_urgente if urgente else maxf(_gente_libre, float(o["libre"]))) or (not urgente and reloj < _aviso_hasta):
		return false
	var v := voz_de(String(n.get("npc_id")))
	if play("voz%d_%s" % [v[0], emocion], n.combat_pos(), 0.0, v[1]) < 0:
		return false
	_gente_libre = reloj + GENTE_PAUSA
	_gente_urgente = reloj + 1.5
	o["libre"] = reloj + GENTE_PERSONA
	return true

func _dentro(world: Node, pos: Vector2, y: float) -> bool:
	return world.building != null and world.building._roofed(Vector2i(floori(pos.x), floori(pos.y)), y)

## Mercado de día, taberna de tarde y noche, y un yunque a lo lejos. Añade los bucles a `cerca`.
func _sonar_pueblo(world: Node, estado: String, cerca: Dictionary) -> void:
	var v: Variant = world.get("hora")
	if _pueblo.is_empty() or v == null or estado in ["tormenta", "ventisca"]:
		return
	var h := float(v)
	var sitios: Array = []
	if h >= 7.0 and h < 19.0 and not _pueblo.get("puestos", []).is_empty():
		var centro := Vector2.ZERO
		for t in _pueblo["puestos"]:
			centro += Vector2(t) + Vector2(0.5, 0.5)
		sitios.append(["mercado_loop", centro / _pueblo["puestos"].size()])
	if (h >= 18.0 or h < 1.0) and _pueblo.has("taberna"):
		sitios.append(["taberna_loop", Vector2(_pueblo["taberna"]) + Vector2(0.5, 0.5)])
	for e in sitios:
		var d: float = oyente.distance_to(e[1])
		if d < float(BUCLE_ALCANCE[e[0]]):
			cerca[e[0]] = [d, e[1]]
	if h >= 8.0 and h < 18.0:
		_yunque_t -= 0.5
		if _yunque_t <= 0.0:
			_yunque_t = randf_range(12.0, 30.0)
			play("yunque_lejano", oyente + Vector2.from_angle(randf() * TAU) * randf_range(14.0, 30.0))

## Feria: la tarde del primer día de cada estación.
func es_fiesta(world: Node) -> bool:
	var calendario: Variant = world.get("clock")
	var sky: Variant = world.get("sky")
	var v: Variant = world.get("hora")
	if calendario == null or sky == null or v == null:
		return false
	return (int(calendario.day()) - 1) % int(sky.season_days) == 0 and float(v) >= 17.0 and float(v) < 23.0

# ------------------------------------------------------------------ granja
## Los animales no llaman al audio: se deduce de `kind`, `young`, `state` y `health` (grupo "animal").
## Voces espaciadas: cada animal espera lo suyo y además hay una pausa común y otra por especie.
func _observar_animales(world: Node, delta: float) -> void:
	var vistos: Dictionary = {}
	for n in get_tree().get_nodes_in_group("animal"):
		if not world.is_ancestor_of(n):
			continue
		var kind := String(n.get("kind"))
		if not kind in CLASES_ANIMAL:
			continue
		var estado := String(n.get("state"))
		var pos: Vector2 = n.combat_pos()
		var cria: bool = n.get("young") == true
		var salud: Array = VOZ_SALUD.get(String(n.get("health")), VOZ_SALUD["sano"])
		var key: int = n.get_instance_id()
		var o: Dictionary = _animales.get(key, {})
		if o.is_empty():          # recién visto: callado hasta que le toque
			o = {"estado": estado, "t": randf_range(3.0, VOZ_CADA[1]), "lazo": 0.0}
		elif estado != o["estado"]:
			o["estado"] = estado
			if estado == "follow" and reloj >= o["lazo"]:
				o["lazo"] = reloj + 10.0
				play("lazo", pos)
			elif estado == "flee":    # el susto no espera turno, pero una bandada no chilla a la vez
				_voz_animal(kind, "cria" if cria else "voz", pos, salud[1], true)
			elif estado == "eat" and reloj >= _comedero_libre and _junto_a_comedero(world, pos):
				if play("comedero", pos) >= 0:
					_comedero_libre = reloj + 6.0
		vistos[key] = o
		if estado == "sleep":
			continue
		o["t"] -= delta
		if o["t"] > 0.0:
			continue
		var voz := "voz" if randf() < 0.6 else "bajo"
		if cria:
			voz = "cria"
		elif salud[1] < 0.0 or estado == "eat":
			voz = "bajo"
		elif String(n.get("health")) == "hambre":
			voz = "voz"
		if _voz_animal(kind, voz, pos, salud[1], false):
			o["t"] = randf_range(VOZ_CADA[0], VOZ_CADA[1]) * float(salud[0])
		else:
			o["t"] = randf_range(2.0, 7.0)    # ocupado o lejos: vuelve a probar pronto
	_animales = vistos

func _voz_animal(kind: String, voz: String, pos: Vector2, vol: float, urgente: bool) -> bool:
	if reloj < float(_especie_libre.get(kind, 0.0)) or (not urgente and (reloj < _voz_libre or reloj < _aviso_hasta)):
		return false
	if play(kind + "_" + voz, pos, vol) < 0:
		return false
	_voz_libre = reloj + VOZ_PAUSA
	_especie_libre[kind] = reloj + (2.0 if urgente else VOZ_ESPECIE)
	return true

func _junto_a_comedero(world: Node, pos: Vector2) -> bool:
	for e in world.all_buildings():
		if e[1]["type"] == "comedero" and pos.distance_to(Vector2(e[0].x + 0.5, e[0].y + 0.5)) <= COMEDERO_M:
			return true
	return false

## Cuando el almacén de una mina sube, sale un vagón cargado (el `stock` llega replicado a todos).
func _vagon(tile: Vector2i, stock: int) -> void:
	var o: Dictionary = _minas.get(tile, {})
	if o.is_empty():
		_minas[tile] = {"stock": stock, "libre": 0.0}
		return
	if stock > int(o["stock"]) and reloj >= float(o["libre"]) and hay_oyente:
		if play("vagon", Vector2(tile.x + 0.5, tile.y + 0.5)) >= 0:
			o["libre"] = reloj + VAGON_PAUSA
	o["stock"] = stock

func _olvidar() -> void:
	_naves.clear()
	vuelo = ""
	_jefes.clear()
	_faro.clear()
	_faro_desde = -1.0
	combate_jefe = ""
	final_faro = false
	campo = ""
	_en_fiesta = false
	_enemigos.clear()
	_animales.clear()
	_gente.clear()
	fase_asalto = ""
	_raid_antes = null
	_sitio_antes = false
	_choque_hasta = 0.0
	_rotas.clear()
	_pueblo = {}
	_minas.clear()
	_hora_antes = -1.0
	_combate_hasta = 0.0
	_amenaza_hasta = 0.0
	_aviso_hasta = 0.0
	_agujeros.clear()
	_agujeros_listos = false
	_ruinas_vistas.clear()
	_lanzado = false
	_picando = false
	lugar = ""

# ------------------------------------------------------------------ reloj y cama
## Sonido de acostarse. Lo dispara la animación "sleep" o el salto de la noche; la cama puede llamarlo.
func dormir() -> void:
	_una_vez("dormir", 20.0)

func _una_vez(id: String, espera: float, retraso: float = 0.0) -> void:
	if reloj - float(_sonado.get(id, -1e9)) < espera:
		return
	_sonado[id] = reloj
	if retraso > 0.0:
		_pendientes.append([reloj + retraso, id, null])
	else:
		play(id)

## Atardecer a las 18:00 y gallo a las 06:00; si la noche se salta (todos duermen), suenan cama y gallo.
func _reloj_paso(world: Node) -> void:
	var v: Variant = world.get("hora")
	if v == null:
		return
	var h := float(v)
	var antes := _hora_antes
	_hora_antes = h
	if antes < 0.0:
		return
	var paso := fposmod(h - antes, 24.0)
	if paso > 0.0 and paso < 1.0:
		if _cruza(antes, paso, Clock.DUSK):
			_una_vez("aviso_atardecer", 60.0)
		if _cruza(antes, paso, Clock.DAWN):
			_una_vez("gallo_amanecer", 60.0)
		if not _pueblo.is_empty():
			for c in CAMPANADAS:
				if _cruza(antes, paso, float(c)):
					play("campana_hora", _pueblo["pos"])
	elif paso >= 1.0 and paso < 14.0 and (antes >= Clock.NIGHT or antes < Clock.DAWN) and h >= Clock.DAWN and h < Clock.DAWN + 2.0:
		dormir()
		_una_vez("gallo_amanecer", 60.0, 3.0)

static func _cruza(antes: float, paso: float, marca: float) -> bool:
	var d := fposmod(marca - antes, 24.0)
	return d > 0.0 and d <= paso

# ------------------------------------------------------------------ superficie
## Sonido de paso según el agua, el bloque pisado o el suelo del bioma.
func superficie(world: Node, x: float, z: float, y: float) -> String:
	var tx := floori(x)
	var tz := floori(z)
	if world.building != null:
		for h in range(Building.MAX_H, Building.FLOOR_H - 1, -1):
			var k := Vector3i(tx, h, tz)
			var b: Dictionary = world.building.get_block(k)
			if not b.is_empty() and absf(y - world.building.top_at(k, b, x, z)) < 0.3:
				return "paso_madera" if b.get("m", "madera") == "madera" else "paso_piedra"
	var wg: WorldGen = world.wg
	var plano := _plano_de(world, Vector2(x, z))
	if plano != 0 and not wg.liquid(x, z):
		return PASO_PLANO[plano]
	if y < 0.3 and wg.liquid(x, z):
		return "paso_agua_vadeo"
	if wg.gen >= 2:
		var s := wg.sample2(tx, tz)
		var soil := wg.soil_of(tx, tz, s)
		return superficie_de(wg.biome_ids[wg.art_of(s)], soil, wg._kind2(tx, tz, s, soil), s.w == WorldGen.R_MOUNTAIN)
	var bioma: String = wg.biome_ids[wg.biome_index(tx, tz)]
	var suelo := WorldGen.S_SAND if bioma == "playa" else WorldGen.S_EARTH
	return superficie_de(bioma, suelo, wg.surface_kind(tx, tz, false), false)

static func superficie_de(bioma: String, suelo: int, kind: int, montana: bool) -> String:
	if bioma == "nieve":
		return "paso_nieve"
	if suelo == WorldGen.S_SAND:
		return "paso_arena"
	if suelo == WorldGen.S_GRAVEL:
		return "paso_piedra"
	if kind == WorldGen.K_PATH:
		return "paso_piedra" if montana else "paso_tierra"
	return "paso_tierra" if suelo == WorldGen.S_CLAY else "paso_hierba"

# ------------------------------------------------------------------ clima, estaciones y fuego
## En los prados y bosques manda la estación; playa, nieve y montaña conservan su ambiente.
static func ambiente_estacion(base: String, estacion: String) -> String:
	if base == "ambiente_bosque_dia":
		return "ambiente_%s_dia" % estacion
	if base == "ambiente_noche":
		return "ambiente_%s_noche" % estacion
	return base

static func lluvia_para(estado: String, viento: int, techo: bool) -> String:
	if estado != "lluvia" and estado != "tormenta":
		return ""
	if techo:
		return "lluvia_tejado"
	return "lluvia_fuerte" if estado == "tormenta" or viento >= 2 else "lluvia_suave"

static func viento_para(estado: String, viento: int) -> String:
	return "ventisca" if estado == "ventisca" else VIENTOS[clampi(viento, 0, 3)]

## Con nieve cayendo, la hierba y la tierra suenan a nieve; donde ya había nieve (o en invierno), se hunde.
func _con_nieve(world: Node, id: String, pos: Vector2) -> String:
	var sky: Variant = world.get("sky")
	if sky == null or not sky.outdoors(pos.x, pos.y):
		return id
	var nieva: bool = sky.state(pos.x, pos.y) in ["nieve", "ventisca"]
	if id == "paso_nieve" and (nieva or sky.season_at(pos.x, pos.y) == 3):
		return "paso_nieve_profunda"
	if nieva and id in ["paso_hierba", "paso_tierra"]:
		return "paso_nieve"
	return id

## Capas de lluvia y viento, y truenos y hielo sueltos. Devuelve {estado, estacion} ("" y -1 sin world.sky).
func _tiempo(world: Node, lp: Node) -> Dictionary:
	var sky: Variant = world.get("sky")
	bajo_techo = world.building != null and world.building._roofed(Vector2i(floori(lp.px), floori(lp.pz)), lp.dy)
	# bajo tierra y bajo el agua no hay clima, truenos ni hielo
	if sky == null or lugar == "sumergido" or not sky.outdoors(lp.px, lp.pz):
		_capa("clima", "", 0.0)
		_capa("viento", "", 0.0)
		return {"estado": "", "estacion": -1}
	var estado: String = sky.state(lp.px, lp.pz)
	var viento: int = sky.wind(lp.px, lp.pz)
	var estacion: int = sky.season_at(lp.px, lp.pz)
	_capa("clima", lluvia_para(estado, viento, bajo_techo), 3.0 if bajo_techo and estado == "tormenta" else 0.0)
	_capa("viento", viento_para(estado, viento), -12.0 if bajo_techo else 0.0)
	# sin quien decida los rayos, la tormenta truena a lo lejos; con world.fire, solo sus rayos
	if estado == "tormenta" and not is_instance_valid(_fuego):
		_trueno_t -= 0.5
		if _trueno_t <= 0.0:
			_trueno_t = randf_range(20.0, 45.0)
			play("trueno_lejano", null, -8.0 if bajo_techo else 0.0)
	# hielo: zona fría, invierno o deshielo de primavera, junto al agua
	if (estacion == 3 or estacion == 0) and sky.zone(lp.px, lp.pz) == "fria" and agua_cerca(world.wg, lp.px, lp.pz)[0] != "":
		_hielo_t -= 0.5
		if _hielo_t <= 0.0:
			_hielo_t = randf_range(20.0, 50.0)
			hielo(oyente + Vector2.from_angle(randf() * TAU) * randf_range(4.0, 14.0))
	return {"estado": estado, "estacion": estacion}

## Gancho para el hielo que se rompe (además de los crujidos sueltos).
func hielo(pos: Vector2) -> void:
	play("hielo_cruje", pos)

## Escucha a world.fire: señales lightning(pos) y fire_changed(), y burning(tile).
func conectar_fuego(f: Object) -> void:
	if is_instance_valid(_fuego) and _fuego == f:
		return
	_soltar_fuego()
	_fuego = f
	_fuego_sucio = true
	if f.has_signal("lightning"):
		f.connect("lightning", _on_rayo)
	if f.has_signal("fire_changed"):
		f.connect("fire_changed", _on_fuego)

func _soltar_fuego() -> void:
	if is_instance_valid(_fuego):
		for par in [["lightning", _on_rayo], ["fire_changed", _on_fuego]]:
			if _fuego.has_signal(par[0]) and _fuego.is_connected(par[0], par[1]):
				_fuego.disconnect(par[0], par[1])
	_fuego = null
	_ardiendo.clear()
	_parar_fuego()

func _parar_fuego() -> void:
	if _fuego_bucle != null:
		_fuego_bucle.queue_free()
		_fuego_bucle = null

## El trueno llega tarde según la distancia, y apagado si se está bajo techo.
func _on_rayo(pos: Vector2) -> void:
	if not hay_oyente or lugar == "cueva" or lugar == "sumergido":
		return
	var d := pos.distance_to(oyente)
	var cerca := d < TRUENO_CERCA_M
	var vol := (-8.0 if bajo_techo else 0.0) - (0.0 if cerca else minf((d - TRUENO_CERCA_M) / 40.0, 9.0))
	_pendientes.append([reloj + minf(d / 340.0, 3.0), "trueno_cercano" if cerca else "trueno_lejano", null, vol])

func _on_fuego() -> void:
	_fuego_sucio = true

## Bucle en la casilla ardiendo más cercana; al apagarse una junto a alguien (o bajo la lluvia), sisea.
func _revisar_fuego(world: Node, main: Node) -> void:
	if not is_instance_valid(_fuego) or not _fuego.has_method("burning"):
		_ardiendo.clear()
		_parar_fuego()
		return
	var yo := Vector2i(floori(oyente.x), floori(oyente.y))
	if _fuego_sucio or yo != _fuego_centro:
		_fuego_sucio = false
		_fuego_centro = yo
		for t in _ardiendo:
			if not _fuego.burning(t) and _mojado(world, main, Vector2(t) + Vector2(0.5, 0.5)):
				play("apagar_agua", Vector2(t) + Vector2(0.5, 0.5))
				break
		_ardiendo.clear()
		for dz in range(-FUEGO_M, FUEGO_M + 1):
			for dx in range(-FUEGO_M, FUEGO_M + 1):
				var t := yo + Vector2i(dx, dz)
				if _fuego.burning(t):
					_ardiendo.append(t)
	if _ardiendo.is_empty():
		_parar_fuego()
		return
	var cerca := Vector2(INF, INF)
	for t in _ardiendo:
		var c := Vector2(t) + Vector2(0.5, 0.5)
		if c.distance_squared_to(oyente) < cerca.distance_squared_to(oyente):
			cerca = c
	if _fuego_bucle == null:
		_fuego_bucle = AudioStreamPlayer2D.new()
		_fuego_bucle.bus = "Efectos"
		_fuego_bucle.stream = stream("fuego_grande")
		_fuego_bucle.max_distance = 30.0 * PPM
		_fuego_bucle.attenuation = 1.3
		add_child(_fuego_bucle)
		if not mudo:
			_fuego_bucle.play()
	# unas pocas casillas suenan menos que un incendio
	_fuego_bucle.volume_db = BUCLES["fuego_grande"] + clampf(_ardiendo.size() - 6.0, -5.0, 4.0) + atenuacion()
	_fuego_bucle.position = _pantalla(cerca - oyente)

func _mojado(world: Node, main: Node, pos: Vector2) -> bool:
	var sky: Variant = world.get("sky")
	if sky != null and sky.state(pos.x, pos.y) in ["lluvia", "tormenta"]:
		return true
	for p in main.players.get_children():
		if Vector2(p.dx, p.dz).distance_to(pos) <= 3.5:
			return true
	return false

## dB que se le quitan al clima para que los avisos de enemigos se oigan.
func atenuacion() -> float:
	if reloj < _aviso_hasta:
		return -9.0
	return -4.0 if reloj < _combate_hasta else 0.0

# ------------------------------------------------------------------ ambiente, bucles y música
## La partida aún no tiene ciclo de día y noche: si el mundo llega a tener `hora` (0-24), se usa.
func es_noche(world: Node) -> bool:
	var h: Variant = world.get("hora") if world != null else null
	return noche_forzada or (h != null and (float(h) < 6.0 or float(h) >= 20.0))

static func ambiente_para(region: int, noche: bool) -> String:
	if region == WorldGen.R_SNOW or region == WorldGen.R_MOUNTAIN:
		return "ambiente_viento_nieve"
	if region == WorldGen.R_BEACH or region == WorldGen.R_SEA:
		return "ambiente_playa_olas"
	if region == WorldGen.R_DESERT:
		return "ambiente_viento_nieve"
	return "ambiente_noche" if noche else "ambiente_bosque_dia"

func _region(wg: WorldGen, tx: int, tz: int) -> int:
	if wg.gen >= 2:
		return wg.sample2(tx, tz).w
	match String(wg.biome_ids[wg.biome_index(tx, tz)]):
		"nieve":
			return WorldGen.R_SNOW
		"playa":
			return WorldGen.R_BEACH
	return WorldGen.R_FOREST

## Agua más cercana: [id de ambiente, volumen relativo dB] o ["", 0].
func agua_cerca(wg: WorldGen, x: float, z: float) -> Array:
	for r: float in [2.0, 5.0, 9.0, 14.0]:
		for i in 12:
			var u := Vector2.from_angle(TAU * i / 12.0) * r
			if wg.tile_is_water(x + u.x, z + u.y):
				var mar: bool = wg.gen >= 2 and wg.sample2(floori(x + u.x), floori(z + u.y)).y == WorldGen.W_SEA
				return ["ambiente_playa_olas" if mar else "ambiente_rio", -r * 0.8]
	return ["", 0.0]

func _entorno(world: Node, lp: Node) -> void:
	var wg: WorldGen = world.wg
	var plano := _plano_de(world, Vector2(lp.px, lp.pz))
	lugar = _lugar(world, lp, plano)
	var base := ambiente_para(_region(wg, floori(lp.px), floori(lp.pz)), es_noche(world))
	var agua := agua_cerca(wg, lp.px, lp.pz)
	if lugar == "sumergido":
		base = "ambiente_submarino"
		agua = ["", 0.0]
	elif plano != 0:
		base = AMBIENTE_PLANO.get(plano, base)
		if plano == 4 or plano == 8:      # la lava no suena a río
			agua = ["", 0.0]
	var raso := plano == 0 and lugar != "sumergido"
	var villas: Variant = world.get("villages")
	_pueblo = villas.of(Vector2(lp.px, lp.pz)) if raso and villas != null else {}
	var t := _tiempo(world, lp)
	var estado: String = t["estado"]
	_capa("agua", "" if agua[0] == base else agua[0], agua[1])
	if t["estacion"] >= 0:
		base = ambiente_estacion(base, Weather.season_name(t["estacion"]))
	var apaga: float = APAGA_AMBIENTE.get(estado, 0.0)
	_capa("base", base, apaga - (6.0 if bajo_techo else 0.0) - (10.0 if vuelo != "" else 0.0))
	# de noche, grillos en prado y bosque (primavera y verano), y algún búho alrededor
	var noche := es_noche(world)
	var monte := raso and noche and ambiente_para(_region(wg, floori(lp.px), floori(lp.pz)), true) == "ambiente_noche"
	_capa("bichos", "grillos" if monte and t["estacion"] < 2 else "", apaga)
	if monte and not estado in ["tormenta", "ventisca"]:
		_buho_t -= 0.5
		if _buho_t <= 0.0:
			_buho_t = randf_range(30.0, 75.0)
			play("buho", oyente + Vector2.from_angle(randf() * TAU) * randf_range(8.0, 18.0))
	if lugar == "cueva" and plano != 4:
		_goteo_t -= 0.5
		if _goteo_t <= 0.0:
			_goteo_t = randf_range(3.0, 9.0)
			play("goteo", oyente + Vector2.from_angle(randf() * TAU) * randf_range(3.0, 10.0))
	if _monta(lp) == "boat":
		_casco_t -= 0.5
		if _casco_t <= 0.0:
			_casco_t = randf_range(4.0, 9.0)
			play("casco_cruje", oyente)
	# un bucle posicional por tipo, en el edificio más cercano
	var cerca: Dictionary = {}
	var sin_abejas: bool = noche or t["estacion"] == 3      # de noche y en invierno el panal calla
	for e in world.all_buildings():
		if e[1]["type"] == "mina":
			_vagon(e[0], int(e[1].get("stock", 0)))
		var id: String = EDIFICIO_BUCLE.get(e[1]["type"], "")
		if id == "" or (id == "abejas_loop" and sin_abejas) or (e[1]["type"] in ["mina", "aserradero"] and int(e[1].get("stock", 0)) >= Eco.capacity_of(e[1])):
			continue
		var pos := Vector2(e[0].x + 0.5, e[0].y + 0.5)
		var d := pos.distance_to(oyente)
		if d < 16.0 and (not cerca.has(id) or d < cerca[id][0]):
			cerca[id] = [d, pos]
	# enjambres sueltos: no son animales ni llevan estado, solo `kind` y posición
	for grupo in ["enjambre", "animal", "enemy"]:
		for n in get_tree().get_nodes_in_group(grupo):
			var id: String = ENJAMBRE_BUCLE.get(String(n.get("kind")), "")
			if id == "" or not world.is_ancestor_of(n) or String(n.get("state")) == "dead":
				continue
			var pos: Vector2 = n.combat_pos()
			var d := pos.distance_to(oyente)
			if d < 16.0 and (not cerca.has(id) or d < cerca[id][0]):
				cerca[id] = [d, pos]
	_sonar_pueblo(world, estado, cerca)
	_sonar_aire(world, cerca)
	for id in _bucles.keys():
		if not cerca.has(id):
			_bucles[id].queue_free()
			_bucles.erase(id)
	for id in cerca:
		if not _bucles.has(id):
			var p := AudioStreamPlayer2D.new()
			p.bus = "Efectos"
			p.stream = stream(id, randi() % 4)
			p.volume_db = BUCLES[id]
			p.max_distance = (float(BUCLE_ALCANCE.get(id, 16.0)) + 2.0) * PPM
			p.attenuation = 1.5
			add_child(p)
			_bucles[id] = p
			if not mudo:
				p.play()
		_bucles[id].position = _pantalla(cerca[id][1] - oyente)

func _lugar(world: Node, lp: Node, plano: int) -> String:
	var buceo: Variant = world.get("diving")
	if plano in [5, 6, 7] or (buceo != null and buceo.depths.has(lp.get("peer_id"))):
		return "sumergido"
	if plano != 0:
		return "cueva"
	return "barco" if _monta(lp) == "boat" else ""

## Ambiente de la capa con fundido cruzado (el volumen se mueve en _process).
func _capa(capa: String, id: String, vol: float) -> void:
	var c: Dictionary = _capas[capa]
	if id != c["id"]:
		c["id"] = id
		c["i"] = 1 - int(c["i"])
		var p: AudioStreamPlayer = c["p"][c["i"]]
		p.stop()
		p.stream = stream(id) if id != "" else null
		p.volume_db = -50.0
		if p.stream != null and not mudo:
			p.play()
	c["vol"] = float(BUCLES.get(id, -60.0)) + vol

func ambiente_actual(capa: String = "base") -> String:
	return _capas[capa]["id"]

## Qué toca sonar: jefe > final > asalto > combate > noche con amenaza > noche > día (dos piezas que se turnan).
func _clase_pedida(activa: bool) -> String:
	if not activa:
		return ""
	if combate_jefe != "":
		return "jefe_" + combate_jefe
	if final_faro:
		return "final"
	if fase_asalto == "llegada":
		return "asalto_aviso"
	if fase_asalto == "combate":
		return "asalto_combate"
	if fase_asalto == "fin" and reloj < _fin_hasta:
		return "asalto_fin"
	if reloj < _combate_hasta:
		return "combate"
	if vuelo != "":
		return vuelo
	if lugar == "cueva":
		return "cueva"
	if lugar != "":
		return "mar"
	var noche := es_noche(_main.world)
	if noche and reloj < _amenaza_hasta:
		return "tensa"
	if campo != "":
		return "tema_" + campo
	if _en_fiesta:
		return "fiesta"
	if not _pueblo.is_empty():
		if es_fiesta(_main.world):
			return "fiesta"
		return "pueblo_noche" if noche else "pueblo"
	return "noche" if noche else "dia"

## Piezas que se repiten hasta que cambia la situación.
static func _en_bucle(id: String) -> bool:
	return id.begins_with("musica_jefe_") or id == "musica_menu"

## En pantalla está el menú principal (Main llama a frame cada fotograma, también fuera de partida).
func _en_menu() -> bool:
	return is_instance_valid(_main) and reloj - _visto < 0.5 and not _main.playing and _main.show_menu

static func _clase(id: String) -> String:
	if id.begins_with("musica_jefe_"):
		return id.trim_prefix("musica_")
	match id:
		"musica_menu":
			return "menu"
		"musica_final":
			return "final"
		"musica_asalto_aviso":
			return "asalto_aviso"
		"musica_asalto_combate":
			return "asalto_combate"
		"musica_asalto_fin":
			return "asalto_fin"
		"musica_combate":
			return "combate"
		"musica_noche_tensa":
			return "tensa"
		"musica_noche":
			return "noche"
		"musica_cueva":
			return "cueva"
		"musica_mar":
			return "mar"
		"musica_vuelo":
			return "vuelo"
		"musica_tormenta_aire":
			return "tormenta_aire"
		"musica_pueblo_dia":
			return "pueblo"
		"musica_pueblo_noche":
			return "pueblo_noche"
		"musica_fiesta":
			return "fiesta"
		"musica_rastrojeros", "musica_rio", "musica_grises":
			return "tema_" + id.trim_prefix("musica_")
	return "dia"

func _musica_paso(delta: float, activa: bool) -> void:
	var clase := "menu" if _en_menu() else _clase_pedida(activa)
	if musica_id != "":
		var fuera := clase != _clase(musica_id)
		# el combate entra y corta deprisa; lo demás, con calma
		var urge := clase == "menu" or clase == "combate" or clase == "final" or clase.begins_with("asalto") or clase.begins_with("jefe_")
		var fundido := 1.0 if urge else (2.0 if _en_bucle(musica_id) else 4.0)
		_musica_vol = move_toward(_musica_vol, 0.0 if fuera else 1.0, delta / fundido)
		_musica.volume_db = float(MUSICA[musica_id]) + linear_to_db(maxf(_musica_vol, 0.001))
		var fin := reloj >= _musica_fin and not _en_bucle(musica_id)   # la del jefe y la del menú se repiten
		if fin or (fuera and _musica_vol <= 0.0):
			_musica.stop()
			musica_id = ""
			_musica_espera = randf_range(45.0, 110.0) if fin else 10.0
			if urge or (clase == "tensa" and fuera):
				_musica_espera = 0.0      # la tensión no espera
			elif clase == "tensa":
				_musica_espera = randf_range(8.0, 20.0)
		return
	if clase == "menu":
		empezar_musica("musica_menu")
		_musica_vol = 0.5
		return
	if not activa:
		_musica_espera = 8.0
		return
	_musica_espera -= delta
	if clase == "tensa" and _clase_antes != "tensa":
		_musica_espera = minf(_musica_espera, 0.0)
	elif (clase in ["cueva", "mar", "pueblo", "pueblo_noche", "fiesta", "vuelo", "tormenta_aire"] or clase.begins_with("tema_")) and clase != _clase_antes:
		_musica_espera = minf(_musica_espera, 4.0)      # el sitio nuevo se presenta pronto
	_clase_antes = clase
	if clase == "combate" or clase == "final" or clase.begins_with("asalto") or clase.begins_with("jefe_"):
		_musica_espera = 0.0
	if _musica_espera <= 0.0:
		if clase == "final" or clase.begins_with("jefe_"):
			empezar_musica("musica_" + clase)
			_musica_vol = 0.5
			_turno += 1
			return
		match clase:
			"asalto_aviso", "asalto_combate", "asalto_fin":
				empezar_musica("musica_" + clase)
				_musica_vol = 0.5
			"combate":
				empezar_musica("musica_combate")
				_musica_vol = 0.5
			"tensa":
				empezar_musica("musica_noche_tensa")
			"noche":
				empezar_musica("musica_noche")
			"cueva":
				empezar_musica("musica_cueva")
			"mar":
				empezar_musica("musica_mar")
			"pueblo":
				empezar_musica("musica_pueblo_dia")
			"pueblo_noche":
				empezar_musica("musica_pueblo_noche")
			"fiesta":
				empezar_musica("musica_fiesta")
			"vuelo", "tormenta_aire":
				empezar_musica("musica_" + clase)
			"tema_rastrojeros", "tema_rio", "tema_grises":
				empezar_musica("musica_" + clase.trim_prefix("tema_"))
			_:
				var lista := lista_de_dia(_main.world)
				empezar_musica(lista[_turno % lista.size()])
		_turno += 1

## De día, la pieza de la estación se turna con las dos de exploración.
func lista_de_dia(world: Node) -> Array:
	var sky: Variant = world.get("sky")
	if sky == null:
		return ["musica_exploracion_dia", "musica_exploracion_tarde"]
	var propia: String = "musica_" + Weather.season_name(sky.season_at(oyente.x, oyente.y))
	return [propia, "musica_exploracion_dia", propia, "musica_exploracion_tarde"]

func empezar_musica(id: String) -> void:
	var s := stream(id)
	if s == null:
		return
	musica_id = id
	_musica.stream = s
	_musica_vol = 0.0
	_musica.volume_db = -60.0
	_musica_fin = reloj + s.get_length()
	if not mudo:
		_musica.play()

func _process(delta: float) -> void:
	reloj += delta
	for s in _pendientes.duplicate():
		if reloj >= s[0]:
			_pendientes.erase(s)
			play(s[1], s[2], s[3] if s.size() > 3 else 0.0)
	var activa := is_instance_valid(_main) and reloj - _visto < 0.5 and hay_oyente
	_musica_paso(delta, activa)
	for c in _capas.values():
		for i in 2:
			var p: AudioStreamPlayer = c["p"][i]
			if p.stream == null:
				continue
			var meta: float = c.get("vol", -60.0) if activa and i == c["i"] else -60.0
			var rapido := 18.0
			if meta > -60.0 and c["nombre"] in CAPAS_TAPADAS:
				meta += atenuacion()
				if reloj < _aviso_hasta:
					rapido = 60.0    # el aviso dura poco: apartarse ya
			p.volume_db = move_toward(p.volume_db, meta, delta * rapido)
			if p.volume_db <= -59.0 and meta <= -59.0:
				p.stop()
				p.stream = null
				if i == c["i"]:
					c["id"] = ""
	if not activa:
		for id in _bucles:
			_bucles[id].queue_free()
		_bucles.clear()
		_parar_fuego()
		_ardiendo.clear()
		_fuego_sucio = true
		_trabajo.stop()
		_trabajo.stream = null
		if not is_instance_valid(_main):
			_jugadores.clear()
