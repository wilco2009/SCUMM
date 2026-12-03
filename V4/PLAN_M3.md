# M3: el motor Z80 de Monkey Island 1 EGA (SCUMM v4) — plan (2026-12-01)

Punto de partida: M1 (datos) y M2 (modelo de referencia en Python) cerrados; ver `ESTUDIO_V4.md`. M3 pasa lo del modelo al Z80, en `IF DEFINED V4`
(programa propio, como Loom: `compila_scumm.bat monkey`). Hoy `build_scumm.sh monkey` ensambla (residente hasta `$7FF8`, B 7.572 B, C 7.680 B, D 8.186 B)
pero el programa NO se ha ejecutado nunca con datos de Monkey.

## Reglas que mandan (de las sesiones anteriores)
- **Indy3 byte a byte igual** (programas, overlays, `DATA.BIN`) en cada paso; las trazas de `scenarios-core` de Indy3 tambien. Cualquier regresion se pregunta antes.
- La logica sigue a ScummVM (se portan las funciones, no atajos) y no hay parches por sala; solo los dos de `o5_isEqual` ya decididos.
- Nada de codigo por encima de `$8000`; no usar la pagina 63; sin `_` en nombres de la SD; no compilar el firmware del STM32.
- Pruebas: de dia solo las del cambio (<= 30 min); la bateria completa, una vez de noche (`pruebas_noche.sh`).
- Tras cada fase: `ESTUDIO_V4.md` al dia y lo que afecte al usuario en `manual_pendiente.md`.

## Lo que M3 tiene que meter (medido)
| Necesidad | Monkey | Z80 hoy | Fase |
|---|---|---|---|
| Variables | hasta la 359 (y 544, 686, 767 sueltas) | 256 (`VARS` en `$E000`, `rd_var` por la alta = 0) | M3-1 |
| Variables de bit | 4.096 bits aparte | bits de las palabras de `Var[]` | M3-1 |
| Cadenas (id) / verbos | id 40 / 50 ranuras | 0-39 / 52 | M3-1 |
| Caminata | clase `Actor` base (16.16, paso x escala, `findPathTowards`) | `Actor_v3` | M3-3 |
| Escala de actores | 37 ranuras (escala 10-255 continua en 31 salas) y cajas fijas | ninguna | M3-3 y M3-6 |
| `matrixOps` / `createBoxMatrix` | 335 usos | no existe | M3-3 |
| Pantalla | sala de 144 y 200 lineas, 320 px de ancho | 128 + 16, ventana de 256 | M3-4 |
| Texto e interfaz | pantalla virtual 320 px, fuente del juego, franja negra | 6 px fijos, 46 glifos | M3-5 |
| Sala 39 | blob 1.870 B (RB_MAX 1.536) | no cabe | M3-0 / M3-8 |
| Traje 116 (KABOOM) | imagen 118 x 106 escalada de 5 a 245, posicion final | sin datos | M3-6 |
| Escenas especiales | pelea de insultos (`fighting`), mapa (63), `cu-naviga` | no | M3-8 |

## Fases

**M3-0. Presupuesto — HECHO (2026-12-02): `PRESUPUESTO_M3.md`.** Todo lo de abajo compite por lo mismo: el residente tiene 7 B libres, B/C/D ~0, el bloque 7 esta lleno
(`RBLOB` hasta `$EFD0`; el estudio de la sala 39 dio 310-315 B recuperables contra 334 necesarios) y el bloque 4 solo tiene huecos sueltos.
Entregable: un mapa de RAM, paginas y overlays de Monkey y la decision de **cuantos overlays nuevos** (E, F...), en que paginas fisicas libres (hay que listar cuales
usa hoy el programa: A 50, B 49, C 48, D 46, fria 47, tablas 15, cache de paginas) y como se llaman (`call_ovb` / `call_ovd` ya son 3 caminos; un 4.º cuesta
un salto). Tambien decide donde van las variables nuevas (ver M3-1) y si el blob de sala pasa a una pagina propia mapeada (cierra la sala 39).
Criterio de cierre: una tabla con cada byte nuevo previsto y su sitio, sin que Indy3 cambie.

**M3-1. Almacen de variables y limites (nucleo).**
- Variables 256..767: `rd_var` conserva el camino rapido (alta = 0); `rv_x`/`var_rd` pasa a un segundo array o a una tabla dispersa (solo se usan ~60 numeros > 255: 300-309, 350-359 y 3 sueltos), de unos 130-250 B en vez de 1.088.
- Bits: array de 4.096 bits (512 B) o solo los usados (medir con el modelo: indices de `Var[n Bit k]` en todos los scripts).
- Ids de cadena > 39 y ranuras de verbo > 52: subir `NUM_STRINGS` / `NUM_VERBS` con sus tablas (`STRLEN`, `STRPOS`, `VERBS` 36 x 18 B hoy, bloque 4: ojo, 100 verbos x 18 B = 1,8 KB).
- `CoreVM` (el modelo del Z80) aprende lo mismo: `matrixOps`, bits, limites de Monkey. Es lo que el arnes compara.
Verificacion: `scenarios-core` de Monkey (nueva) igual en el Z80 y en el modelo; Indy3 intacto.

**M3-2. Arnes con Monkey y opcodes v4.** `build_test.sh` ya acepta carpeta de juego; falta `DATA.BIN` de Monkey sin parches (necesita la sala 39: ver M3-0) y que `test_vm.cpp` use `--equ V4=1`.
Los opcodes que cambian: `roomOps` (subopcode primero), `print` 6 sin parametro y sin valores por omision, `cursorCommand` (variables 52 y 53, el 14 con vararg),
`actorOps` 17, `verbOps` (color de resalte 0), `endOverride`, `isEqual` con los dos parches, el codigo de clic 1/2, `displayDialog` v4 (despues de la camara y esperando a que acabe).
Gran parte ya esta en `gen_vmtables3.py` por juego. Verificacion: el arranque (script 1, Dial-A-Pirate tecleado por el arnes) llega a la sala 33 en el mismo fotograma que el modelo (2.141) con el mismo digest `D` fotograma a fotograma.

**M3-3. Actores y cajas v4 (overlay D).** Port de `calc_movement_factor4`, `actor_walk_step4`, `walk_actor4`, `find_path_towards`, `setBox` + `setupActorScale`,
`createBoxMatrix` (Kleene sobre 64 cajas: 4 KB de matriz de trabajo; cabe en la pagina fria), `walkActorToActor` con escala. D esta lleno (8.186 B): hay que partirlo
(D1 geometria y caminata de v3; D2 la de v4) o usar el overlay nuevo de M3-0; `geom.asm`/`walk.asm` de Indy3 no se tocan. Aritmetica de 32 bits: ya existe `arith32.asm`.
Verificacion: caminatas con el mismo digest que el modelo (`walk_trace`); `test_vmmodel4.py` como referencia de los numeros.

**M3-4. Pantalla virtual de 320 x 200.** Decidido: ventana movil de 256 px (hoy 0 o 64) en los dos sentidos y pantalla virtual de 25 filas con el scroll vertical fino de la FPGA (V1 del estudio).
Es la fase con mas riesgo de hardware: el vertical (fase 3 del scroll, sintetizado y commiteado) solo esta probado con SCROLLM en el emulador, y `HR_DIRTY`/`HR_RECTS` hay que moverlos. Salas de 144 y de 200 lineas (17 salas a 200).
Antes de escribir Z80: prueba en la placa de lo que la FPGA ya tiene (pendientes en `project_scroll_board_checks`).

**M3-5. Texto e interfaz.** Fuente proporcional del juego (`99.LFL`, 96 glifos + anchos, por encima de `$8000`), franja negra para el texto sobre la sala, interfaz de verbos en coordenadas de SCUMM
(sin tabla de columnas), corte de lineas por anchura (`addLinebreaks`) con la posicion del texto sobre el actor (v4: `VAR_V5_TALK_STRING_Y + y + elevacion`).
Es la parte que mas rehace `ui3.asm` / `txtlayer.asm`; **primero en Monkey, luego se lleva a Indy3** (decidido), asi que Indy3 queda congelado hasta que Monkey la pruebe.

**M3-6. Dibujo de actores escalados.** *Decision abierta* (abajo). El motor dibuja los actores con sprites de hardware de celdas de 8 x 8 a 1:1; Monkey los escala de 10 a 255 segun la y.

**M3-7. Paletas, sonido, guardado.** Paletas de sala y actor (ya existen, 10n); sonidos con los bucles nuevos (`SOUNDS.TXT`: 10 con bucle); guardar y cargar v4: bits, ranuras de escala, `scalex/scaley` por actor,
matriz recalculada, `RESMAP` (8 `pseudoRoom`) y `VAR_CURSORSTATE`.

**M3-8. Casos especiales.** Sala 39 (hellmaze), traje 116 (imagen escalada por software, solo la posicion final), la pelea de insultos (`fighting`/`melee`: scripts propios, sin imagen de sala),
el mapa (63), la navegacion (`cu-naviga`), `lights` (1 uso) y `InitCharset` (46 usos: titulos y creditos con otra fuente).

**M3-9. Pruebas y placa.** Bateria de noche con Monkey (arranque, escenarios, objetos, actores, guardar); mutaciones; despues la prueba en la placa por tandas (`PRUEBAS_PLACA.md`) y el emulador.
Entregable: manual, release (version por componente).

## Orden y paralelismo
M3-0 va primero y solo. Luego M3-1 y M3-2 en serie (el arnes necesita las variables). M3-3 y M3-4/M3-5 son independientes entre si (caminata frente a pantalla/texto) y podrian ir en sesiones separadas, **con carpetas de archivos distintas**
(`geom.asm`/`walk.asm`/`ovld*` frente a `ui3.asm`/`txtlayer.asm`/`hr*.asm`/FPGA) y sin commit hasta que se junten; M3-6 depende de la decision y de M3-4; M3-7 y M3-8 al final.

## Decisiones abiertas (usuario)
1. **Dibujo escalado (M3-6).** Escala 10-255 continua en 31 salas. Opciones:
   - **A. Trajes pre-escalados en la conversion** (vecino mas cercano como `drawStrip`/`scaleTable` de ScummVM) con N niveles (por ejemplo 8-16) y elegir el mas cercano: coste en datos (`DATA.BIN` pasaria de ~1,1 MB a varios MB, estan en la SD) y en el conversor, cero en el Z80; el paso de la caminata SI usa la escala exacta.
   - **B. Dibujo por software** en el bitmap (como ScummVM): exacto, pero cuesta T-estados por actor y restaurar el fondo; el mismo codigo sirve para el traje 116.
   - **C. Escala en la FPGA** (sprites con un factor): lo mas rapido en ejecucion pero gasta LUTs (hoy ~96 % en la rama de sprites con 64 sprites y 76 % en la del scroll 160) y toca el hardware.
   **Resuelto (2026-12-02, `ESTUDIO_ESCALA.md`): ni A (cache) ni la FPGA (45 slices libres al 96 %: el motor de escalado y la escala por sprite no caben).** Camino: **escalado en el Z80 al preparar cada postura** (borrado de columnas y filas como ScummVM, postura siguiente por adelantado repartida en fotogramas; ~22 ms por postura a escala 1 en el peor caso, estimado, solo al cambiar de postura o nivel) con datos a 1:1 en cache; una ayuda `pext` en la FPGA (~25 slices, a sintetizar) solo si hiciera falta.
2. **Presupuesto de RAM (M3-0):** overlays nuevos frente a mas contorsiones en el bloque 7. Propuesta: overlays nuevos y blob de sala en pagina propia.
3. **Orden entre el sistema de pantalla (M3-4/5) y el nucleo (M3-1/3):** propuesta: nucleo primero (se prueba entero en el arnes sin hardware) y pantalla despues.

## Riesgos
- Sin harness de Monkey en el Z80 los cambios de M1 (`ovb_rslocal`, `svb_gb`, `gnb` paginado, mascara literal) siguen sin ejecutarse: M3-2 los estrena y puede descubrir fallos.
- El residente y los overlays estan al limite: cada rutina de v4 compite con Indy3 si no se aisla con `IF DEFINED V4` y overlays nuevos.
- El vertical de la FPGA y la escala son los dos puntos donde puede hacer falta hardware nuevo; conviene saberlo antes de gastar tiempo en el Z80 que dependa de ellos.

## M3-1: decisiones aceptadas (2026-12-02)
- Overlay E y espacio de trabajo W salen de 2 paginas de la cache de datos (42 -> 40).
- OBJOWN empaquetado en nibbles (bajo `IF DEFINED V4`); RB_MAX = 2036 para Monkey.
- Hecho: `pack_data3.py` usa BLOB_MAX 2036 con monkey (1536 con el resto); `compila_scumm.bat monkey nocopia` genera DATA.BIN completo (1,3 MB).
- Pendiente del lado Z80: OBJOWN en nibbles (~15 sitios), variables >255, bits, limites, arnes Monkey. Indy3 debe seguir identico byte a byte.

## M3-1: estado (2026-12-02, sin commit)
Hecho en el Z80 (todo bajo `IF DEFINED V4`; Indy3 sale byte a byte igual; Loom no se comprueba, no esta hecho):
- Variables 258-308 y 350-359 (`EXT1`/`EXT2`, comprimidas; `ext_addr`), bits 0-623 (`BITS`, alineado a 512; `bit_addr` con `cp 39`), NSLOT 20, NSTR 41, `VCLR` (vm_init borra desde `EXT2`). Los numeros 544/686/767 eran desajustes del desensamblador; la palabra de bit 241 tambien lo parece (da error si se usa).
- `OBJOWN` en nibbles (500 B): `own_get` residente, `own_put` en B (entrada OVB_OWNPUT), `RBLOB` $E7DC, `RB_MAX` 2036; `pack_data3` lo empaqueta y lo comprueba.
- Guardado: descriptores nuevos en ovc9 (EXT2+BITS; EXT1 va detras de LOCALS).
- Hueco: `protection_hook` de Indy3 anulado en V4, timers de Indy3 fuera, `restart` movido al overlay B (`ovb_restart`).
- Margenes de Monkey: residente 27 B, B 14 B, C 4 B (todo casi lleno: el overlay E es imprescindible para M3-3).
Pendiente: el arnes de Monkey (`V4=1 sh test/build_test.sh`, ya ensambla y empaqueta) falla en `boot_snapshot` (supone el arranque de Indy3 hasta la sala 1): es el primer paso de M3-2. NLOCAL se queda en 16 (la direccion es ranura x 32).

## M3-2: estado del arnes de Monkey (2026-12-02, sin commit)
Arnes: `V4=1 sh V3/ENGINE/test/build_test.sh "../../../V4/Monkey Island" 1 33` (salida en `test/build4`; `SKIPGEN=1` reutiliza escenarios y esperado, que tardan ~7 min). El DATA.BIN del arnes lleva sonidos pero no trajes (no caben las paginas) y no hay escenarios sinteticos (son bytecode de v3).
Cambios de M3-1/M3-2 en el Z80 (todos bajo `IF DEFINED V4`; Indy3 sigue identico byte a byte):
- Variables 256-359 en `EXT` (final del bloque 4, `STRMAX` 992: los scripts usan vectores indexados como `Var[309 + Local[1]]`) y bits en `BITS` (palabras 0-39) y `BITS2` (241-248; vector que empieza en el bit 3860). Los bits y variables indexados no se vieron en el primer analisis (el regex de `descumm` no los capta): para otros rangos hay que ampliar `bit_addr` / `ext_addr`.
- `roomOps` v4 (subopcode primero), `print` v4 (sin valores por omision), `actorOps` 17, `wait` con subopcodes (`b_wait`, overlay C; en Indy3 sigue `h3_wait`), `getActorX/Y` con palabra, `endOverride` pone VAR_OVERRIDE a 0, displayDialog despues de moveCamera, clic derecho = clic 2 y codigo de clic 1/2 en `check_exec_verbs`, `CURSTATE`/`USERPUT` = variables 52/53.
Resultado con la sala 33 (211 escenarios): **189 iguales, 22 distintos**: 19 son de caminata/actores (cwlk*, cscr039; es M3-3), 1 de verbos (`cscr022`: W) y 1 de `displayDialog` con la camara (`cscr116`: falta `CAMLAST` y la espera del v4; en el modelo `CoreVM.step_frame` tampoco actualiza `cam['last']`; no cabia en B: 15 B libres).
Margenes de Monkey: **residente 1 B**, B 15 B, C 19 B, D 6 B. El overlay E es ya imprescindible; `protection_hook` de Monkey (Dial-A-Pirate, sala 90) falta (ml_nv no llama a ninguno).

## M3-2: overlay E (2026-12-02, sin commit)
- **Pagina fisica 45** (`OVE_PAGE`, solo `IF DEFINED V4`), sacada de la cache: `dp_cache.inc` salta 45-50 (`DP_SKIP0` 45, `DP_NSKIP` 6, `DP_NIDX` 41). Fichero `DATA/OVLE.BIN` (`ovle.asm`, solo con `--equ V4=1`); lo carga `ov_load_all`, lo copia `compila_scumm.bat` y `build_scumm.sh monkey` / `build_test.sh` (V4=1) lo montan. `test_vm.cpp` lo carga con el 9.o argumento.
- **Enlace**: en V4 `call_ovb/c/d/e` comparten la cola `call_ovx` (cada entrada 8 B + 10 de cola = lo que ocupaban tres): el cuarto overlay no cuesta bytes en el residente. Indy3 sin cambios (el codigo de siempre bajo `ELSE`; binario identico).
- **Primer uso: displayDialog de v4.** `tf_dd` (vm_core) en V4 es `ld hl,OVE_DD / jp call_ove` y `ove_dd` hace lo que hacia el Z80 mas la espera de la camara (`dest/8 != cur/8` o `cur != CAMLAST`, `CAMLAST = SC+24`, a 160 en `vm_init`); `OVE_CHK` (+3) es lo mismo sin actualizar `CAMLAST` y lo llama el final de `actor_talk` en B (en ScummVM actorTalk llama a displayDialog). Corregido de paso un fallo de `talk_frame`: con `TALKDLY = 0` saltaba a `tf_dd` ANTES de moveCamera. `CoreVM.step_frame` pone `cam['last'] = cam['cur']` tras displayDialog.
- **Margenes (programa Monkey)**: residente 10 B libres (antes 1), B 9, C 19, D 6, E ~8.100 B de 8.192 (solo 58 B usados).
- **Arnes**: 190 de 211 iguales en la sala 33 (cscr116 resuelto). Quedan 21: 19 caminata/actores (M3-3), `cscr022` (CRC de los verbos W) y `cscr033`... (ver la lista del ultimo recuento). OJO: `build_test.sh` sin carpeta de juego empaqueta Indy3; para Monkey: `V4=1 sh build_test.sh "../../../V4/Monkey Island" 1 33` (y `SKIPGEN=1` solo si el modelo no ha cambiado: reutiliza `expected.txt`).
- Pendiente: pagina de trabajo W (otra pagina de la cache) cuando llegue el escalado; el resto de lo que va a E (PRESUPUESTO_M3.md §4.1).

## M3-3: la caminata v4 (2026-12-02, sin commit)
Hecho en el Z80 (todo bajo `IF DEFINED V4`; Indy3 sigue identico byte a byte):
- **Registro del actor** (vm_core.asm, `A_*` de V4): `deltaXFactor` / `deltaYFactor` de 32 bits (`A_DXF4` 47, `A_DYF4` 51), `_scalex` / `_scaley` (`A_SCX` 55, `A_SCY` 56) y `walkdata.cur` (`A_CURX` 57, `A_CURY` 31). Sustituyen a facing/stepx, xadd/yadd/umbral y al punto 3 de v3 (el modelo empaqueta lo mismo: `Actor.pack` de v4).
- **`walk4.asm`** (overlay D, lo incluye `walk.asm`; el codigo de v3 queda en el `ELSE`): `calc_movement_factor4` (factores 16.16 con `mul32` / `div32s` del residente, igual de ancho que el `int` de C), `actor_walk_step4` (paso x escala en 32 bits), `walk_actor4`, `find_path_towards` (el nuevo de boxes.cpp: cuatro esquinas por caja, el caso horizontal se hace trasponiendo ejes), `setBox` + `setupActorScale` (`set_box4`). Las puertas (`getGates`, `findPathTowardsOld`, `gate_table`) no existen en V4: salen del overlay (y el empaquetador ya no calcula la tabla de puertas de Monkey).
- **Escala** (`SCSLOT` `$8530`, 20 ranuras de 10 B; `BXSC` `$8640`, una palabra por caja con el bit 15 = ranura): `pack_data3.matrix_blob` anade tras la matriz la escala de cada caja y el bloque SA; al cargar la sala el overlay E (`ove_rscale`) los copia. `getScaleFromSlot` esta en E (`ove_slotsc`; D no cabia). `actorOps 17` (`OVE_SETSC`) y `initActor(0)` (`OVE_INITACT`, el cuerpo de `ao_k8`) tambien van a E; `adjust_actor_pos` (B) llama a `OVD_SETBOX` (D).
- **`matrixOps`** (subopcodes 1-3 en E, `ove_matrix`; un subopcode fuera de 1-4 no hace nada, como ScummVM; el 4 `createBoxMatrix` esta en `cbm.asm`, ver abajo): `b_matrixOps` en C es un salto a E. `walkActorToActor` v4 usa la escala (`OVE_WTADIST`) y ya no llama a `adjustXYToBeInBox`.
- D baja a 7.975 B (el `ovd_ui.asm` de la zona de verbos se ha movido a E con `OVE_UITEXT` / `OVE_UIBOX`); E ocupa 1.249 B.
- Modelo: `pack` de v4, `CoreVM` carga tambien las ranuras de la sala (SA), `matrixOps` entra en `CORE_OPS`, los opcodes `invalid` dan E_BADOP y el espejo de la clase 20 solo vale para los actores 1+ (como el Z80).
Arnes (salas 1, 10, 20, 25, 30, 33, 40, 41, 45, 48: 650 escenarios): **640 iguales**. Los 10 distintos no son de la caminata: 3 `cwlk` con un `CODE` de plantilla de v3 que se desincroniza ("fin del codigo" en el modelo, el Z80 sigue con ceros), 4 `cloc`/`cobj` (la base de los scripts locales en paginas grandes, ya fallaban) y `cscr022` / `cgapverb` (CRC de los verbos `W`, aun sin investigar). Con el arnes: `V4=1 sh build_test.sh "../../../V4/Monkey Island" 1 1,10,20,25,30,33,40,41,45,48`.
Pendiente de M3-3: la caminata en la placa (`SCSLOT` / `BXSC` ya van en las partidas; ojo: una matriz creada con createBoxMatrix no se guarda, al cargar vuelve la de los datos). Margenes del programa de Monkey: residente 4 B, B ~103 B, C ~22 B, D ~217 B, E ~6.900 B.

### M3-3: createBoxMatrix (2026-12-02, sin commit)
- `cbm.asm` (overlay E, `ove_cbm`; `matrixOps` 4): `areBoxesNeighbors` (aristas colineales; antes un rechazo rapido por rectangulos), Kleene sobre `adj` e `itin` y la matriz comprimida de `getNextBox`, igual que el modelo. Usa la **pagina de trabajo W** (fisica 44, otra pagina de la cache: `DP_SKIP0` 44, 40 paginas de cache): `adj` en `$2000` e `itin` en `$3000` del bloque 1 (64 x 64 B cada una); la matriz sale encima de `adj` (u16 tamano + bytes) y `MATPG = $FF` le dice a `gnb` (`geom.asm`) que la lea de W (`map_phys`). Se pierde si se recarga la sala (como en ScummVM).
- Aprovecha que `adj` es simetrica (solo parejas i < j; `cb_imp` actualiza las dos). Coste medido en el arnes (instrucciones del Z80, a ~7,5 T cada una): sala 39 (61 cajas) ~2,2 M (~5 s a 3,25 MHz), sala 85 ~1 M (~2,5 s), sala 58 ~0,6 M: solo lo llaman 5 sitios de Monkey; si molesta, repartirlo en fotogramas.
- Arnes: escenarios nuevos `ccbm` (banderas de caja, createBoxMatrix, una linea `MATRIX` que compara el CRC de la matriz del Z80 con el del modelo, y clics): iguales en las 13 salas (1, 10, 20, 25, 30, 33, 39, 40, 41, 45, 48, 58, 85). Total 830 de 840; los 10 distintos son los de antes (plantillas de v3, `cloc`, verbos).

### M3-3: cierre (2026-12-02)
- Arreglos de paso: el verbo nuevo de v4 nace con `hicolor = 0` (v3: 14; `script_v5.cpp`) y el arnes lee bien la base de los scripts locales de mas de una pagina (`slot_base_off`). `SCSLOT` y `BXSC` van en las partidas (`ovc9.asm`).
- `wait` con subopcode 4 (frase) daba E_BADSUB en el Z80 (`b_wait`, `cp 4` / `jp nc`): arreglado, era un fallo real. Arnes (13 salas, 840 escenarios): **837 iguales**; los 3 distintos son `cwlk` con plantilla de v3 ("fin del codigo": ruido del generador).

### Proteccion de Monkey (Dial-A-Pirate), 2026-12-02
- `ove_prot` (overlay E, `OVE_PROT`; `ml_nv` lo llama cada fotograma): con `proteccion = 0` en `V4/games/monkey.cfg` (PROF+255 -> `PROTON`), en la sala 90 y pasados 30 fotogramas, cada vez que `Var[105]` vale -1 le da el siguiente digito de `Var[266]` (como `vmmodel3.protection_hook`). Con `proteccion = 1` (omision) no hace nada. Estado en `MKIN` / `MKDG` / `PROTON` (`SCSLOT+200..202`); `ove_init` los pone a cero y se llama ya desde `sm_ok1` (con DATA.BIN cargado).
- Arnes: escenario `cprot90` (CoreVM llama al gancho en `FRAMES` para Monkey; el arnes llama a `OVE_PROT` antes de cada fotograma): 242/242 iguales en las salas 90, 33 y 10. Residente de Monkey: **0 B libres** (`$7FFF`).
- Para probar en la placa sin teclear: poner `proteccion = 0`, `compila_scumm.bat monkey` y copiar `DATA.BIN`. Con `1`, el codigo hay que teclearlo; el texto que se escribe no se ve hasta M3-5.

## M3-4: analisis previo y etapas (2026-12-03, sin codigo)
Lo que hay hoy (leido en `hr.asm`, `ovcgf.asm`, `txtlayer.asm`): la pantalla es la de Indy3 (`HR_TOP = 16`: 16 lineas de mensajes + ventana de W = 128 lineas de sala + 48 de interfaz). Una sala de 144 lineas se recorta con `hv_ytop = 16`, es decir, **se pierden las 16 lineas de arriba de la imagen** y la frase va arriba. Eso es lo que se ve hoy en Monkey y no es lo decidido.
Lo decidido (`ESTUDIO_V4.md`, 2b): sala de 144 lineas completa arriba (filas 0-17), frase en y = 144 (fila 18), verbos en las filas 19-22, inventario de las filas 19-24; los textos de los personajes sobre la sala en franja negra; coordenadas de SCUMM (320 px) y fuente proporcional del juego. Los verbos no tienen ancho de columna fijo: `drawVerb` (`verbs.cpp:1121-1186`) los dibuja en la x en pixeles del script con el ancho real del texto.
`HR_TOP` ya esta parametrizado (unos 20 usos: `hr.asm`, `ovcgf.asm`, `ovd_act.asm`, `txtlayer.asm`, `ui3.asm`), asi que bajar la sala a la linea 0 es viable sin reescribir el dibujo. Lo que NO esta parametrizado son las filas de mensajes (0-1) y de interfaz del texto (`ui3`/`hrui`/`txtlayer`), que es M3-5.
Etapas propuestas (cada una deja Indy3 byte a byte igual, con `IF DEFINED V4`):
1. **Disposicion de Monkey**: `HR_TOP = 0` y `hr_layout` con W = 144, `hv_ytop = 0`, sin banda de mensajes; la interfaz sigue siendo la de 6 px hasta M3-5 (los mensajes saldran encima de la sala). Se ve la imagen entera. Sin hardware nuevo. Verificacion: `check_hr.py` / arnes de pantalla con Monkey y prueba en la placa.
2. **Salas de 200 lineas** (17: primeros planos, mapa, titulos): reusar la ventana vertical `vy_update` (ya existe en la disposicion COMPLETA) con W = 192 y sin interfaz.
3. **Ventana de 320 px**: generalizar `pan_on` (hoy 0 o 64) a la camara de SCUMM.
4. **Scroll fino vertical (V1)** para la fila 25 del inventario: solo si la etapa 1 deja a la vista que falta; es la parte con riesgo de hardware (`project_scroll_board_checks`).

### M3-4 etapa 1: HECHA en el codigo (2026-12-03, sin commit, sin probar en placa)
Todo bajo `IF DEFINED V4` (Indy3 sale byte a byte igual: scumm, ovlb, ovlc, ovld):
- `hr.asm`: `HR_TOP = 0` y `HR_W0 = 144` (Indy3: 16 y 128); el estado inicial de la disposicion usa `HR_W0`.
- `ovcgf.asm` (`hr_layout`): la CLASICA de Monkey es W = 144 y `hv_ytop = 0` (la sala entera, sin recorte); la mascara del scroll horizontal de las filas 16-23 (POKE 2093) sale de `(HR_TOP + W) / 8 - 16` (en Indy3 sigue valiendo `W / 8 - 14`). En la COMPLETA (salas de 200 lineas) `hu_rows` pasa a 3 (hr_ui empieza en la fila 2).
- `ui3.asm` (`hr_ui`): empieza en la fila 2 de UIVB, asi que no pinta las filas de pantalla 0-1 (son de la sala). Consecuencia: **los mensajes de las filas 0-1 de UIVB no se ven** hasta M3-5 (el texto de los personajes sobre la sala si, es la capa de texto); la frase y los verbos (filas 18-23) si.
- `scumm.asm`: POKE 2091 = `$FF` (el scroll horizontal mueve las filas 0-17).
- Residente de Monkey: 0 B libres (acaba en `$8000` justo).
- Arnes de Monkey (sala 38): 214/214 iguales; no cubre el dibujo (no hay volcado de pantalla de Monkey): `check_hr.py` sigue fijo en `HR_TOP = 16` y solo vale para Indy3.
Lo que hay que mirar en la placa: sala completa (144 lineas desde la linea 0), el scroll horizontal sin tocar la interfaz de abajo, y los actores a la altura correcta.

### M3-4 etapa 2 y raton (2026-12-03, sin commit)
Probada la etapa 1 en la placa por el usuario: sala entera sin recorte, scroll horizontal sin tocar la interfaz y actores a su altura.
- **Dos botones = ESC (v4).** `ScummEngine::parseEvent` (`input.cpp:432-450`): en v4+ pulsar los dos botones a la vez en el mismo fotograma equivale a la tecla de salir de la escena cortada (`lastKeyHit = ESC`); el derecho solo (`MBS_RIGHT_CLICK`) es un clic derecho normal, el ESC con el derecho solo es de v0-v3. `in_poll` (`ui3.asm`) detecta los dos botones nuevos a la vez y manda la tecla 27 (`vi_esc`: `abort_cutscene`); el clic derecho llega ahora como una tecla `$4000` (`ip_rc` -> `vi_kmk` deja `MKSTAT = $4000`), lo que permite quitar la rama de tipo 2 de `vm_input.asm` (el residente de Monkey sigue en `$8000` justo). El arnes (`test_vm.cpp`) traduce RCLICK a esa tecla en v4.
- **Etapa 2 (salas de 200 lineas).** La disposicion COMPLETA de Monkey usa toda la pantalla: `HR_WMAX = 192` (Indy3: 176) en `hr_layout`, el borrado de `OV_FLG` y la mascara del scroll (`(HR_TOP + W) / 8 - 16` = 8 filas). Si la sala mide 200, la ventana vertical (`vy_update`) mueve 8 lineas segun el cursor. Indy3 sale byte a byte igual. `hr_ui` pinta la fila 2 de UIVB (pantalla 18) en la COMPLETA: si un script de una sala de 200 lineas deja texto en esa fila, taparia 8 lineas de imagen; falta ver si ocurre.

### M3-4 etapa 3: ya esta hecha por la ventana movil existente (2026-12-03)
Leido `pan_update` / `cam_update` (`txtlayer.asm`) y `scumm.asm`: la ventana de 256 px sobre los 320 de SCUMM ya existe (`pan_on`: se corre 64 px a la derecha cuando el cursor llega al borde derecho o el protagonista pasa de x = 224 en pantalla, y vuelve a la izquierda; `pan_px` = lo corrida de verdad, acotada al ancho de la sala; el raton y la capa de texto de la sala la tienen en cuenta: `in_conv`, `ov_left`). Generalizarla a la camara de SCUMM no aporta nada: la camara de SCUMM ya la sigue `cam_update`, y la ventana solo elige que 256 de los 320 se ven.
Lo que NO sigue a la ventana es la **interfaz** (frase, verbos, inventario): `hr_ui` pinta UIVB (42 columnas de 6 px = 252 px, fijas) y no usa `pan_px`. Con las posiciones reales de Monkey (inventario en x = 176-319, flechas en 149) parte de la interfaz queda fuera de los 256 px o mal colocada. Eso es **M3-5**: interfaz y texto en coordenadas de SCUMM (320 px) con la fuente proporcional del juego, copiando a la pantalla los 256 px que tocan segun `pan_px`.
Primer paso propuesto de M3-5: buffer virtual de la zona de interfaz (48 lineas x 40 bytes = 1.920 B de bitmap, texto blanco sobre negro: los atributos son constantes), fuente proporcional de `99.LFL` (96 glifos + anchos, por encima de `$8000`), `drawVerb`/`drawString` a x en pixeles, y `hr_ui` pasa a copiar 32 bytes por linea desde el byte `pan_px / 8` (0 u 8) en vez de pintar celdas de 4 caracteres. Todo en el overlay E (el residente de Monkey esta lleno).

### M3-5: primer paso (2026-12-03): fuente y maqueta, sin Z80 todavia
- **`TOOLS/charset4.py`**: lector de `901-904.LFL` segun `ScummEngine_v4::loadCharset`, `CharsetRendererCommon::setCurID` y `CharsetRendererClassic` (`getCharWidth`, `prepareDraw`, `drawBitsN`). Fichero + 21 = `_fontPtr`; +0 bpp, +1 alto, +2 numero de caracteres, +4 + 4c desplazamiento del caracter c; cada caracter: ancho, alto, offsX, offsY y las filas con bpp bits por pixel. El avance es ancho + offsX. **Charset 1 (901.LFL, 2.264 B): 1 bit por pixel, 8 lineas de alto, proporcional** ("A" 6 px, "i" 2 px): encaja con el bitmap de 1 bit por pixel por linea de la pantalla de 8x1; los charsets 2 (2 bpp, 9 lineas, 3.335 B) y 4 (2 bpp, hasta 15 lineas, 4.368 B) son los de titulos y dialogos.
- **`TOOLS/preview_ui4.py`**: arranca el modelo hasta un fotograma y dibuja los verbos como `drawVerb` (`verbs.cpp:1121-1186`): x, y en pixeles del script, color del verbo, sin columnas. Maqueta de la sala 33 en `preview_maquetas/ui_monkey_sala33.png`: 12 verbos en (2, 48, 100) x (153, 162, 171, 180) y la frase (verbo 100) centrada en x = 160, y = 144; con la fuente proporcional no se pisan ("Turn off" mide 44 px y cabe antes de la columna siguiente).
- Siguientes pasos de M3-5 (Z80): (1) convertir 901.LFL a una tabla compacta (96 glifos, anchos) para el overlay E; (2) `drawString` de 1 bpp en un buffer virtual de 48 lineas x 40 bytes con el desplazamiento de bits por la x en pixeles; (3) `ui_redraw`/`hr_ui` de V4 pasan al overlay E y copian 32 bytes por linea desde `pan_px / 8` (las rutinas de Indy3 de esos dos puntos quedan fuera de V4 y liberan residente); (4) la frase y el inventario salen del mismo camino (son verbos); (5) texto de personajes sobre la sala con franja negra (`txtlayer`), despues.

### M3-5 paso 2: interfaz de Monkey en el Z80 (2026-12-03, sin commit, sin probar en placa)
- **`V4/TOOLS/gen_font4.py`** -> `V3/ENGINE/font4.bin` (1.152 B, no va al repo: es del juego): 128 caracteres x (avance + 8 filas de 1 byte) de `901.LFL`. Lo generan `build_scumm.sh`, `compila_scumm.bat` y `test/build_test.sh` (V4).
- **`compila_scumm.bat` no ensamblaba el overlay E** (solo `b c d`: usaba el `ovle.bin` que dejaba `build_scumm.sh`): ahora lo hace para Monkey.
- **`ui4.asm`** (overlay E, entrada `OVE_UIREDRAW` +36): `ui_redraw` de V4. Borra las lineas 144-191 (bitmap y atributos) y dibuja cada verbo de texto visible (`V_ID`, `V_MODE`, `V_SAVE`, sin imagen, `V_TOP` en 144-191) en su x, y en pixeles con la fuente proporcional: x de SCUMM (centrada: menos anchura / 2, no negativa) menos `pan_px`; el desplazamiento por bit (`x & 7`) se hace por fila con un 16 bits; atributo = `ega2chroma[color]` (curmode 2: `V_DIM`) sobre papel negro. Se redibuja con `ui_dirty` (EV_VERB, relayout, y cuando `pan_px` cambia: `cam_update`).
- **`ui4w.asm`** (E, en el arnes tambien): `font4` y `ove_vwidth` (+39): `V_LEN` pasa a ser la **anchura en pixeles** (`vd_draw` en V4 usa `ovb_vname` + `OVE_VWIDTH`, y devuelve la ventana de datos a la pagina del script) y `find_verb` ya no multiplica por 8. Modelo: `verb_text_len` / `find_verb_at_pos` de `vmgame3.py` igual en V4 (charset 1 por `charset4.py`).
- **Residente de Monkey: 340 B libres** (acaba en `$7EA9`): salen de V4 `ui_clear_from`, `ui_redraw`, `ui_verb` e `ic_if` (la rejilla de celdas del clic). Indy3 byte a byte igual. El clic de la zona de abajo usa `in_conv` como el de la sala (x + pan, y sin rejilla).
- Verificado: arnes de Monkey (salas 33 y 38) 239/239 iguales con la anchura nueva; el programa completo en `test_scumm` (Z80 de EightyOne, DATA.BIN y overlays de Monkey) dibuja los 12 verbos de la sala 33 en su sitio (`test/dump2png.py` convierte el volcado a PNG). Para repetirlo: `TS_POKE` con `MAINH = 144`, `MAINTOP = 0`, `room 33` y los scripts 22 y 9 (DBG_START), `TS_NOSTOP=1 TS_MODELDELTA=1 build/test_scumm.exe prog_monkey/scumm.bin ... build/sdboot4 400 volcado.bin`.
- Pendiente de la interfaz: la frase (verbo 100, centrada, color de resalte al pasar el cursor), el inventario y sus flechas con los datos reales (arnes sin juego), `hicolor` al pasar el cursor (`handleMouseOver`), y el texto de personajes sobre la sala con franja negra (`txtlayer`).

### M3-5 paso 3: correcciones del usuario (2026-12-03)
- **Redibujo continuo (parpadeo y lentitud):** el `ui_redraw` de Indy3 ponia `ui_dirty` a 0 y el de V4 (overlay E) no: la interfaz se redibujaba en cada fotograma. `ove_uiredraw` lo pone a 0 al empezar. En el arnes: 15,3 M a 6,1 M instrucciones de Z80 en 400 fotogramas.
- **La interfaz no tiene scroll horizontal**; solo lo siguen: las respuestas de un dialogo (verbos 120-128; `ui_dlg`) y los textos que se superponen a la sala (capa de texto). Verbos, frase e inventario van con x de pantalla = x de SCUMM. El clic en la zona de abajo suma `pan_px` solo con respuestas de dialogo en pantalla, y el cursor en esa zona no corre la ventana (`pan_update`) salvo con dialogo. `cam_update` redibuja por cambio de `pan_px` solo con `ui_dlg`.
- **A decidir:** lo que cae fuera de los 256 px de la pantalla sin scroll: el inventario empieza en x = 176 (le quedan 80 px) y la frase centrada en x = 160 pierde lo que pase de 255.

### M3-5 paso 4: repintado parcial, frase centrada y pasos de andar (2026-12-03)
- **Repintado parcial** (`ui4.asm`): `UIREC` (residente, tras `code_end`: 5 B por ranura = byte izquierdo, byte derecho, linea y firma de su registro) y `UIEV` (ids de los `verbOps` desde el ultimo dibujo; 255 = todo). Pasada 1: un verbo cuya firma cambia o al que un `verbOps` ha tocado borra su rectangulo (y los que ya no se dibujan); pasada 2: dibuja esos y los vecinos que comparten bytes con lo borrado. `evh_verb` apunta el id; la pantalla borrada (`hr_clear`, relayout) y el cambio de `pan_px` con dialogo piden todo. Medido en `test_scumm`: cambiar el color de un verbo toca solo su rectangulo (22 B de bitmap y atributos). Antes todo `ui_dirty` repintaba la zona entera: de ahi el parpadeo al pasar el cursor y las dos pasadas al pinchar (cada `verbOps` del script generaba un evento en un fotograma distinto).
- **Frase centrada en 256 px**: los verbos centrados (`V_FLG` bit 0) se corren 32 px (el centro de SCUMM es 160 y el de la pantalla del ZX81 128).
- **Pasos de andar (V4)**: con un solo paso de andar el actor parece deslizarse. `costume3.split_blobs` (solo Monkey): si el principal sale con `andar 1`, prueba un principal con solo andar y quieto (primero con todos los fotogramas de andar, despues solo STAND y WALK) con 4, 3 o 2 pasos; el inicio, las bocas y los demas pasan al extra y la cadena. Guybrush (traje 1): principal 5.142 B con **2 pasos**, extra 5.658 B, cadena 6.014 B, sin perdidos. Siguen con 1 paso 11 trajes de personajes secundarios (2, 9, 21, 23, 26, 27, 28, 32, 54, 75, 92): con 2 pasos y solo andar + quieto no caben en una pagina de 6.100 B. Pendiente: decidir si se parten (el andar en dos paginas) o se acepta.
- Pendiente: mascaras (el usuario lo ve poco a poco), `hicolor`, frase/inventario con datos reales.

### M3-5 paso 5: mascaras y ciclo de andar (2026-12-03, sin commit, sin probar en placa)
- **Fallo de la mascara (raiz del "cuerpo dentro de la piedra")**: en v4 (GF_SMALL_HEADER sin GF_OLD_BUNDLE) cada plano de mascara empieza con un u16 (el desplazamiento al plano siguiente) y la tabla de tiras va en +2 (`Gdi::decodeMask`: `READ_LE_UINT16(zplane_list[i] + stripnr * 2 + 2)`); `scumm3res.decode_mask` leia la tabla en +0 (lo de v3/OLD_BUNDLE): **todas las mascaras de Monkey salian corridas una tira (8 px)** y la tira 0 con basura. Ahora `Room.mtbl = 2` para Monkey (`decode_mask(..., tbl)`), y `scumm4v3._pad_zplane` rellena con `+ 2`. Indy3: `DATA.BIN` byte a byte igual.
- **Planos 2 y 3**: 57 de las 81 salas tienen mas de un plano y la mascara de la caja del actor (`Actor::drawCostume`: `_zbuf = getMaskFromBox`, recortada a los planos de la sala) elige cual lo tapa; el Z80 solo usaba el 1. `Room.plane_offsets / room_mask / object_mask` (planos encadenados por el u16) y `pack_data3`: un blob por plano (con las mascaras de los objetos de ese plano); el 2 va en ROOMDIR +22 (pagina y direccion) y el 3 en +25 (direccion, misma pagina: se empaquetan juntos); si falta el plano 1 se escribe uno vacio. `aq_mkdec` (`mk_plane`, ovd_act.asm): plano = mascara de la caja, o el mayor que tenga la sala. `gt_load` (V4) ya no lee +22/+25 como tabla de puertas. +72 KB de `DATA.BIN`. Maqueta de la sala 38 (plano 1 en rojo) = el muro de primer plano.
- **Ciclo de andar**: el cuerpo de Guybrush es un solo miembro con 6 imagenes por direccion; con 2 pasos se guardaban la 0 y la 3 (las dos con las piernas juntas: solo se movian los brazos). `costume3.best_pair` (solo Monkey, 2 pasos, ciclo par): elige la pareja (i, i + n / 2) que mas se diferencia de la cintura para abajo: la 2 y la 5 (las dos zancadas). Guybrush: principal 5.699 B.
- Pendiente: el actor "detras del cielo" de la segunda captura (probablemente la escala o la mascara de objetos de los planos 2/3: los objetos de la sala solo llevan hoy la mascara de su plano 1... en realidad ya llevan la de cada plano), 11 trajes con 1 paso de andar.
- (2026-12-03, a peticion del usuario) Guybrush (traje 1): los dos pasos de andar son la 1.a y la 6.a imagen del ciclo (`costume3.WALK_PICK = {1: (0, -1)}`), no la pareja de `best_pair`; principal 5.772 B. Los demas trajes siguen con `best_pair`.

### M3-5 paso 6: mensajes sobre la sala (2026-12-03)
- **`ui4m.asm`** (overlay E, `OVE_MSG` +42 y `OVE_MSGCLR` +45; `ut_msg` / `ut_clr` de `ui3.asm` en V4 saltan a ellos): `ScummEngine::displayDialog` en lo que pinta. Posicion: `overhead` = sobre el actor que habla (`VAR_TALK_ACTOR`, x del actor menos el borde izquierdo de SCUMM entre 80 y 240; y = `VAR_V5_TALK_STRING_Y` (variable 54, -0x50) + y + elevacion en v4, minimo 1); si no, `xpos`/`ypos` de `print` (`WRK`). Ancho maximo = `right - xpos - 1`; centrado, el doble del menor entre eso y `xpos`. Partir por palabras como `CharsetRenderer::addLinebreaks` (el ultimo espacio que no cabe pasa a 13) y cada linea centrada (o desde `xpos`), con la fuente de 901.LFL en una **franja negra** (celdas de 8 x 1 con papel negro y la tinta del que habla). Se dibuja en el bitmap con x de memoria = x de SCUMM + `ov_left` - 8 * `hv_cam` (sigue al scroll) y se recuerda el rectangulo; al desaparecer (EV_TEXT 255 o la pagina siguiente) `ov_mark` marca esas columnas y lineas y `hr_objupd` recompone la sala.
- Verificado en `test_scumm` con un script sintetico (`SCUMM_SYNTH`: `print(1, center, overhead, "...")` en la sala 38 con el actor 1): el texto sale sobre el actor, centrado, partido en tres lineas y, al acabar, la sala queda restaurada entera. Indy3 igual; arnes 212/212.
- Pendiente: `keepText` (seguir escribiendo tras la pagina anterior), los `print` con posicion (ranura 1: siguen por la capa de 6 px), colores de texto con `_charsetColorMap`, el texto que cae fuera de los 256 px (se ve al correr la ventana), y el cambio de `hv_cam` mientras el mensaje esta en pantalla (el scroll lo mueve con la imagen, pero las columnas que entran no lo llevan).

### M3-5 paso 7: correcciones de los mensajes (2026-12-03)
- **Caja negra mal / agujeros**: `ove_msg` borraba la pagina anterior con `ov_mark` y dibujaba la nueva de inmediato; `hr_objupd` recomponia despues las columnas marcadas y se llevaba lo nuevo. Ahora `ove_msg` solo calcula (posicion, ancho, partido) y deja el mensaje pendiente (`mm_pend`); `ove_msgtick` (una vez por fotograma desde `ui_frame`) lo dibuja cuando `gd_pending` y `ov_dc0` dicen que la sala ya esta recompuesta.
- **Texto fuera de la ventana**: `ove_msgtick` vuelve a dibujar el mensaje cuando cambia `hv_cam` (el texto se mueve con la imagen y las columnas que entran lo reciben); el rectangulo se recalcula en cada dibujo.
- **Acentos**: `font4.bin` pasa a 256 caracteres (2.304 B; la 901.LFL de la version en espanol trae 33 glifos de 128-255), y `ue_char`, `ue_width` y `om_wrap` ya no cortan en 128.
- La primera letra que faltaba era la que caia a la izquierda del borde de la pantalla con la ventana corrida: el texto centrado de 320 px sale por los dos lados; se ve al correr la ventana.

### M3-5 paso 8: posicion y color de los mensajes con letra grande (2026-12-03)
- Los creditos del titulo salian blancos y arriba a la izquierda: los valores por omision de la ranura 0 (x = y = 0, color 15). Causa probable: `WRK` es la copia de trabajo de **cualquier** `print` (cada uno carga en ella los valores por omision de su ranura, tambien los de las ranuras 2 y 3, que no hacen nada) y `displayDialog` lee `WRK` en las paginas siguientes, ya pisada. Ahora `pm_talk` (V4) copia `WRK` a `WRK0` (`vm_core.asm`, 11 B de `TXT_END`) antes de `actorTalk` y `ui4m.asm` lee de `WRK0`.
- La letra grande de los creditos (charsets 2-4, 2 bpp) sigue con la fuente de 8 lineas: solo cambian posicion y color. Sin reproducir en el arnes (el arranque no pasa de la proteccion en `test_scumm`): sala 10 con DBG_ROOM y "Press ENTER to continue..." salen bien.

### M3-5 paso 9: los valores por omision de print tambien se guardan en v4 (2026-12-03)
- Los creditos (script global 149: `14 FF 0F "Created and Designed by" FF 01 "Ron Gilbert" FF 02 00`) no llevan posicion ni color: usan los de un `print` anterior que acaba en `0xFF` sin texto. `ScummEngine_v5::decodeParseString` (`script_v5.cpp:3461 y 3576`, que v4 hereda) hace `loadDefault()` al empezar y `saveDefault()` al acabar con `0xFF`, **sin comprobar la version**; el Z80 (`pm_ff`) y el modelo (`decode_parse_string`) lo saltaban en v4 con un comentario equivocado ("solo version <= 3"). Corregidos los dos (Indy3 sigue igual: ya los guardaba). La copia `WRK0` del paso anterior no era la causa, pero sigue siendo correcta (otras ranuras pisan `WRK`). Arnes de Monkey (salas 10, 33 y 38): 255/255 iguales.

### M3-6: plan del escalado de actores (2026-12-03, sin codigo)
Decidido antes con el usuario (`ESTUDIO_ESCALA.md` §7-10): sprites de 4 bpp (formato B) y escalado en el Z80 al preparar cada postura (borrar columnas y filas como ScummVM). Lo que hay: formato B hecho y probado en el motor de **v2** (`V2/PLAN_TRAJES4.md`: poses a 1/1 en DATA.BIN, hoja en el bloque 0 con `POKE 2129`, 4 bpp por celda de 32 B + 8 B de forma); las rutinas de escalado de B medidas (`TOOLS/escala/escala5.asm`: 91/91 casos iguales a ScummVM; ~50 ms por postura a escala 192, 8-10 ms de SETUP al cambiar de escala). El motor v3/v4 (`ovd_act.asm`) dibuja en formato A (2 colores por fila de celda). Etapas:
1. **Datos (Python)**: `costume3` para Monkey emite celdas de 4 bpp (`costume2.cells4`/`costume4`: celda de 32 B + forma) con el origen (0, 0) ya corregido; medir tamano (se espera ~1,7x: Guybrush de 3 a ~5 paginas de cache) y que cada postura quepa en una pagina.
2. **Dibujo a 1:1 en formato B** (`ovd_act.asm`, V4): celda a la hoja del bloque 0 (pagina por sprite, `POKE 2129-2131`, paleta del actor nibble a nibble), mascara = forma AND profundidad; el overlay D esta lleno (8.022 de 8.192): el dibujo de V4 pasa a un overlay nuevo o a E (6.792 de 7.680). Con esto los trajes dejan de perder colores (2 colores por fila de 8).
3. **Escalado**: `escala5.asm` integrado (SETUP al cambiar `_scalex/_scaley`, postura siguiente por adelantado repartida en fotogramas, nivel 255 sin escalar), con la escala de `A_SCX/A_SCY` (ya calculada por la caminata). Traje 116 (KABOOM): una vez, en la pantalla.
Riesgos: presupuesto de RAM/overlays; sprites por linea.

### M3-6 etapa 1: medida (2026-12-03)
`V4/TOOLS/medir_trajes4.py` (resultado en `V4/medidas_trajes4.md`): los 114 trajes en celdas de 4 bpp (`costume2.cells4` con la identidad como emap) ocuparian **786.535 B frente a 711.930 B** del formato A: **x1,10** en total (no x1,7: en Monkey las celdas de 2 colores por fila ya eran casi tan grandes y B las comparte mejor). Guybrush (traje 1): 21.627 B frente a 17.444 (x1,24: de 3 a 4 paginas de cache). Extremos: traje 95 x2,04, 9 x1,91, 54 x1,77; 107 x0,80 y 16 x0,45 (salen menos poses en la estimacion). Fotogramas con mas de 63 celdas (no caben en los 63 sprites normales + 15 extra de una vez): trajes 16 (84), 24 (79), 59 (94), 83 (110), 86 (101), 107 (72), 113 (70) y 116 (173, KABOOM): los mismos casos que hoy no se dibujan completos. Pendiente de la etapa 1: el empaquetado real (sub-bloques de una pagina con directorio, como `costume2.keys_blob4` / `costume4` de v2) y comprobar que cada postura cabe en una pagina de 6.100 B.

### M3-6 etapa 1: empaquetado real (2026-12-03, sin commit)
- `costume3.py --4bpp` (`FORMAT_B`): el mismo conversor con celdas de 4 bpp. Con una pagina por blob **no cabe**: Guybrush en B solo cabe con 1 paso de andar (2 pasos de andar = 6.117 B solo el fotograma 2; con el quieto 8.947 B). Por eso el formato B de Monkey usa el diseno de v2: **fondos de celdas compartidos por el traje y grupos de animaciones que los referencian**.
- **`V4/TOOLS/costume4b.py`**: fondo = tabla u16 + registros de 41 B (`cell_rec4`); grupo = `na`, listas, fotogramas (`dx`, `dy`, `cw`, `ch`, `n`, y por celda: posicion, fondo, indice) y listas de pasos (bit 7 = una vez); directorio = grupos, fondos y el grupo de cada animacion. Cada bloque cabe en una pagina de 6.100 B. Los 114 trajes (andar con 4 pasos y todos los fotogramas del traje): **grupos 132.565 B + fondos 1.164.784 B + directorios 4.713 B = 1.302.062 B**, 0 errores al volver a leerlos y compararlos con `cells4`; todos los trajes caben en **1 grupo** y de 3 a **8 fondos** (el mayor: traje 87, 8 fondos de ~5,7 KB). Guybrush: 1 grupo (2.660 B) y 4 fondos (22.102 B). Los fondos dominan; la cache de 6 KB tiene que traer los de las posturas en uso: cada celda de un fotograma apunta a su fondo, y un fotograma mezcla hasta 4-8 paginas (el v2 lo resolvia con una pagina de fondo por celda al dibujar; +15 % de instrucciones).
- Siguiente (etapa 2): `pack_data3` con estos bloques (hoy empaqueta los `COSTnnn*.bin` de formato A) y el dibujo en `ovd_act.asm`; el orden de los registros dentro de los fondos (primer uso) se puede mejorar agrupando por postura para que un fotograma toque pocas paginas.

### M3-6 etapa 1: `pack_data3 --costumes4` y presupuesto de paginas (2026-12-03)
- `pack_data3.py --costumes4 carpeta` (salida de `costume4b.py --salida`): cada traje mete sus grupos y fondos en paginas y `COSTDIR[traje]` apunta a su **directorio** (`ngrupos`, `nfondos`, el grupo de cada animacion, y detras la tabla de grupos y la de fondos: pagina u8 + direccion u16 de cada uno). Sustituye a `--costumes` (formato A).
- **Presupuesto**: DATA.BIN tiene como mucho 240 paginas (16-255, ~1,46 MB) y el resto de Monkey ocupa ~480 KB. `costume4b.py` con todos los fotogramas y andar con 4 pasos (1,30 MB) o con 4 pasos sin los fotogramas que ningun script pide (966 KB) o con 3 pasos (sin ellos) **no caben**. **Cabe: andar con 2 pasos y solo los fotogramas pedidos por los scripts (`--walk 2 --sin-resto`): 791 KB de trajes, DATA.BIN de 225 paginas (1,40 MB).** Es lo que se usara; los trajes con mas pasos o los fotogramas sin uso necesitarian mas de 255 paginas (el indice de pagina es un u8) o paginas de 16 bits.
- Pendiente (etapa 2): el Z80 (`ovd_act.asm`: buscar la animacion por el directorio, mapear el fondo de cada celda, celda a la hoja del bloque 0 con la paleta nibble a nibble, `POKE 2129-2131`) y el arnes (`test_scumm.cpp` de v3 no pinta sprites de formato B; el de v2 si).

### M3-6 etapa 2: diseno del dibujo en formato B (2026-12-03, sin codigo; para una sesion nueva)
**Lo que hay en `ovd_act.asm` (leido)**: `actors_run` ordena los actores de la sala y les da sprites 0, 1, 2...; `aq_find` (A = fotograma) busca la animacion `fotograma * 4 + direccion antigua` en el blob principal (`COSTDIR`), el extra (`COSTDIR2`) y la cadena (enlace tras la tabla de animaciones) y deja la pagina del blob en la ventana (`aq_cpage`, `map_page`) y HL = lista de pasos; `aq_sel` elige el paso (contador por actor), `aq_draw`/`acd_cell` recorren las celdas del fotograma (cada una: posicion `cx | cy << 4`, indice en el fondo del propio blob), aplican la paleta del actor (`aq_ptab`, `ovd_pal.asm`), la mascara de profundidad (`aq_mkdec`/`aq_mask_px`: 8 filas por celda) y escriben un sprite por celda (`aq_slot`: `POKE 2100-2104` posicion y forma, colores por fila `2105`, pixel `2113`, mascara `2121`); cache de firma `aq_hash`. El overlay D esta en 8.022 de 8.192 B: el dibujo B va en un **overlay F nuevo** (una pagina fisica de la cache: 40 -> 39) que `actors_run` de V4 llama en lugar de `acd_cell`.
**Formato de datos (hecho, `costume4b.py` / `pack_data3 --costumes4`)**: `COSTDIR[traje]` = pagina + direccion del directorio (`ngrupos`, `nfondos`, `grupo[anim]` (255 = no esta), tabla de grupos (u8 pagina, u16 direccion) y de fondos); grupo = `na`, u16 0, u16 lista por animacion, 3 B, fotogramas (`dx`, `dy`, `cw`, `ch`, `n`, n x (`cx | cy << 4`, fondo, indice)), listas (u8 pasos | 0x80 una vez, u16 por paso); fondo = u16 por celda (desplazamiento desde el principio del fondo) y registros de 41 B (banderas bit 0 forma completa, nibble alto = color transparente, 32 B de pixeles de 4 bpp, 8 B de forma).
**Plan Z80**: (1) `ovf_find`: directorio -> grupo -> lista de pasos (sin cadena ni extra: el directorio lo resuelve); (2) copiar las referencias del fotograma elegido a un bufer (como `acd_nd` de v2) y, por celda, mapear la pagina del fondo (`map_page`), leer el registro, aplicar la paleta del actor nibble a nibble (solo si cambia: `ac_pf`), `forma AND mascara de profundidad` (`aq_mask_px` ya trabaja con 8 filas de bits) y escribir la celda en la hoja del bloque 0 (celda de 32 B en la pagina de hoja del sprite; `POKE 2129 = 0`, campo 29 del sprite = pagina, mascara en los campos 20-27, transparente = nibble alto de `POKE 2103`; zonas del bloque 0 que no se pisan en `V2/PLAN_TRAJES4.md`, D1); (3) los 63 sprites normales + 15 extra de siempre; (4) la escala (`TOOLS/escala/escala5.asm`) se enchufa despues entre el registro del fondo y la hoja.
**Verificacion**: (a) un arnes de Z80 que ejecute (1)-(2) sobre `DATA.BIN` y compare las celdas con `costume4b.unpack` para todos los trajes (sin sprites); (b) `test_scumm.cpp` con el volcado de la hoja (como el de v2: `render_screen.py` pinta celdas de 4 bpp) para ver los actores; (c) la placa.

### M3-6: lo que confirma el usuario sobre la placa (2026-12-03)
- En **todos** los bloques las escrituras del Z80 van a la sombra y las lecturas salen de la RAM (en los de lectura/escritura, las escrituras van a la sombra y a la RAM). Escribir en el bloque 0 con el overlay mapeado llega a la sombra; leerlo devuelve el overlay: **las celdas se montan en RAM y se copian al bloque 0**. No hay riesgo: es el mecanismo de los sprites (los POKE de `$07E0-$085F` y las hojas).
- La hoja de celdas se pone con `POKE 2129` (base en el bloque 0, celda *n* en `$0000 + 32 * n`); el sprite lleva la pagina en el campo 29 y el transparente es el nibble alto de `POKE 2103`.
- **Una celda escrita se ve al instante**: reescribirla mientras se pinta puede dar un parpadeo; conviene escribir justo despues del VSYNC o con la celda de otra pagina y cambiar el campo 29 del sprite despues.
- **Sprites por linea**: 12 en los 64 primeros; del 65 al 128 puede perderse alguno, con mas probabilidad cuanto mayor sea el numero. El motor de v3 usa 63 normales + 15 extra (64 + k): los extra son los que pueden perder una linea.
- Mapa de paginas libres de la sombra y zonas que no se pisan: las de `V2/PLAN_TRAJES4.md` (D1), sujetas a las actualizaciones posteriores del manual (`claude/planning/manual_pendiente.md`): hay que comprobarlas contra el manual antes de fijar el mapa de V4.

### M3-6: cruce con el manual (Apendice H, 2026-12-03)
Contrastado el mapa de `V2/PLAN_TRAJES4.md` (D1) con `MANUAL/ES/SD81_Manual_ES.md` (Apendice H y `manual_pendiente.md`): **coincide**.
- La hoja de formato B es el bloque de 8 KB de `POKE 2129` (0-7), la celda de la pagina p en `bloque * 8192 + p * 32`. El manual recomienda los bloques 2-7 porque el 0 y el 1 llevan las tablas de los sprites; SCUMM no puede (el programa ocupa `$4200-$7FFF`, bloques 2-3), asi que va en el **bloque 0**: las tablas de los sprites de `$07E0-$085F` son las paginas 63-66 y no se pisan; con los POKE de `$0C00-$0FFF` (96-127), la traza del depurador `$1000-$17FF` (128-191), los bufferes de entrada del scroll `$1800-$1BFF` (192-223) y la fuente `$1E00-$1FFF` (240-255) quedan libres las paginas **16-62, 67-95 y 224-239 = 92**; las 1-15 son las entradas de los extra (la entrada del extra j = la pagina j de la hoja: 32 B con los campos de un sprite normal, mascara en +20..+27, pagina en +29).
- Transparente del formato B: bits 4-7 de `POKE 2103` (por omision 0; con otro, el 0 es un color mas); mascara a 0 = el sprite B no se ve.
- **Limites por linea**: 12 sprites por linea; si hay mas, se dibujan los 12 de indice **mas alto** (los demas no salen); ademas un tiempo fijo por linea: con los 64 normales siempre caben los 12; cada extra resta tiempo en todas las lineas y cargar un sprite B cuesta mas que uno A (con 64 extra solo 5 B garantizados por linea). Con 15 extra el margen es mayor, pero los extra de **numero mas alto** son los que se pierden primero: dar numeros bajos a lo que no debe desaparecer (el ego). Un sprite activo fuera de la pantalla tambien ocupa hueco (desactivarlo). Un cambio en los datos de un sprite se ve desde la linea siguiente.
- Al salir de SCUMM hay que dejar los sprites en la pagina 0 (la ROM solo los limpia al arrancar) y los extra pisan las variables del sistema (`sc_quit` reinicia el ordenador; ya anotado en `manual_pendiente.md` para Zak).
