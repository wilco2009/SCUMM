# Cobertura de Monkey Island 1 EGA (SCUMM v4) en el motor Z80 — auditoria de huecos (2026-12-06)

Auditoria de SOLO LECTURA: no se ha tocado codigo del motor ni de los conversores. Pregunta: ¿lo que usan de verdad los scripts de Monkey esta cubierto por lo que hay
implementado (y por lo previsto en M3-8 / M3-9)? Respuesta corta: **el nucleo esta cubierto (los 91 opcodes y todos los subcomandos usados salvo uno), pero hay 1 hueco que
impide jugar (la pelea de insultos), 1 sospechoso de alto impacto de una linea (`VAR_FIXEDDISK`), 2 riesgos de datos (fotogramas de traje pedidos por variable, trajes
de mas de 63 celdas) y una cola de cosas cosmeticas sin dueno.**

## 1. Metodo (reproducible)

- **Que se ha recorrido**: los **1.181 scripts** de Monkey con `V3/TOOLS/scumm3dis.py` en modo v4 (`all_scripts`): 170 globales, 376 locales de sala, 81 de entrada y 81 de salida de sala
  y 473 de verbos de objetos (los trajes no llevan bytecode). `python -I scumm3dis.py "../../V4/Monkey Island" stats salida.json` da el histograma:
  **322.502 bytes de codigo, 40.109 instrucciones, 91 opcodes distintos, 0 fallos de decodificacion**. Las cuentas son **estaticas** (apariciones en el bytecode,
  no veces ejecutadas); un barrido lineal puede contar algo de codigo muerto, pero no hay desincronizaciones (0 fallos).
- **Para ejemplos y operandos literales** (que scumm3dis no imprime) se enganchan metodos de `Decoder` (`o_startScript`, `o_cursorCommand`, `o_actorOps`, `o_move`...) desde un
  script externo y se cuenta por etiqueta de script (`script-N`, `room-N-local-M`, `room-N-entry`, `room-N-obj-ID`). No se ha dejado ningun fichero en el repo
  (los scripts de apoyo son de usar y tirar; la tecnica esta en 6.).
- **Z80**: tabla de despacho `V3/ENGINE/tables3.inc` (generada por `gen_vmtables3.py`), `vmmodel3.CORE_OPS`, y los cuerpos de `ovb4b.asm`, `ovb4c.asm`, `ovc1.asm`,
  `ovle.asm`, `ovd_act.asm`, `ui4*.asm`; `prog_host` (`txtlayer.asm:1448`) es lo que hace el "anfitrion" en la placa: **solo `drawBox` (opcode 0x3F); todo lo demas que cae a
  `host_call` es un `ret`**.
- **ScummVM**: siempre contrastado con `SCUMMVM source code/engines/scumm/` (`script_v5.cpp`, `script_v4.cpp`, `vars.cpp`, `gfx.cpp`, `camera.cpp`, `string.cpp`), citado abajo con linea.
- **Limite**: el arnes de M3 compara el Z80 contra el modelo de Python (`vmmodel3.py`), no contra ScummVM. Donde los dos comparten un hueco, el arnes sale "igual". Los dos
  huecos mas importantes de abajo son de ese tipo.

## 2. Opcodes: todo lo que usa Monkey esta implementado

Los 91 opcodes usados estan en `CORE_OPS` y tienen manejador. Mas usados (usos estaticos): breakHere 4.607, jumpRelative 3.180, move 2.960, print 2.286, wait 2.163, isEqual 2.161,
stopObjectCode 1.936, animateActor 1.688, startScript 1.652, expression 1.021, printEgo 888, increment 825, resourceRoutines 771, verbOps 755, notEqualZero 747, actorOps 716, add 698,
equalZero 664, subtract 624, delay 608, drawObject 586, setClass 521, putActorInRoom 494, stringOps 415, putActor 404, roomOps 375, beginOverride 356, walkActorTo 349,
setState 348, isLess 341, matrixOps 335, isScriptRunning 322, cutscene/endCutscene 319, stopScript 318, cursorCommand 225, getRandomNr 195, ... hasta los de 1-2 usos
(getActorWidth, getActorElevation, findInventory, ifNotState, debug, freezeScripts, systemOps, getInventoryCount, divide, lights 4...).

Los que NO hacen nada en el Z80 aunque el opcode "existe" (caen a `host_call` -> `prog_host`): **`oldRoomEffect` (41 usos)**, `debug` (2, sin efecto en ScummVM de todas formas),
y subcomandos concretos (tabla 3). `drawBox` (21) si va (`ov_box_add`).

## 3. Subcomandos usados y estado

| Opcode.sub (nombre ScummVM) | Usos | Z80 | ScummVM |
|---|---|---|---|
| actorOps a1 costume 324, a2 stepDist 71, a3 sound 18, a4/a5/a6 anim andar/hablar/quieto 18/146/11, a8 default 156, a9 elevacion 78, a11 paleta 107, a12 talkColor 140, a13 nombre 31, a14 initAnim 5, a16 ancho 12, a17 escala 87 | 1.2xx | **completo** (`b_actorOps`, tabla `ao_tab`; a17 y a11 por overlay E) | script_v5.cpp:454-600 |
| roomOps m1 scroll 12, m2 palette 204, m3 screen 35, m4 shadow 120 | 371 | **completo** (`ovc1.asm` `ro_1/ro_24/ro_3`) | script_v5.cpp:2361-2436 |
| **roomOps m5/m6 shake on/off** | 2 + 2 (salas 11 y 53) | **no-op** (`ro_fix` -> `host_call`) | script_v5.cpp:2437-2442, gfx.cpp:2071 `setShake` |
| cursorCommand c1-c4 (cursor/userput on/off) 48/22/51/23, c5-c8 soft 4/4/5/5 | 162 | completo (`cc_p/cc_inc`) | script_v5.cpp:~890 |
| **cursorCommand c13 InitCharset** (ids 1 x8, 2 x34, 3 x1, 4 x20) | 63 | **no-op** (`cursorCommand` 10,11,13,14 "solo el anfitrion") | script_v5.cpp:906 -> `string.cpp:2012 initCharset` |
| verbOps v2 name 630, v3 color 78, v4 hicolor 49, v5 at 644, v6 on 607, v7 off 81, v9 new 70, v16 dimcolor 6, v18 key 622, v19 center 2 | 2.789 | completo (`b_verbOps`) | script_v5.cpp:3132-3262 |
| **verbOps v20 NAME_STR (nombre del verbo desde una cadena)** | 2 (`script-72`, `script-86`) | **E_BADSUB** (`ovb4b.asm:1074`; el modelo igual: `vmmodel3.py:1698`) | script_v5.cpp:3237-3249 |
| resourceRoutines r1 150, r2 67, r3 96, r4 2, r9 144, r10 34, r11 64, r12 1, r13 114, r14 24, r15 67, r16 1, r17 2 | 766 | no-op a proposito (todo esta en `DATA.BIN`); valida el rango | script_v5.cpp:2216 |
| resourceRoutines **r18 loadCharset** | 5 (`script-1`, `script-149`, `room-51-local-207`) | no-op | script_v5.cpp:2312 |
| stringOps t1 109, t2 1, t3 298, t4 4, t5 3 | 415 | completo (`b_stringOps`) | script_v5.cpp:~3040-3110 |
| saveRestoreVerbs w1 5, w2 4 | 9 | completo | script_v5.cpp |
| wait s1 386, s2 1.731, s3 44, s4 2 | 2.163 | completo (`b_wait`, overlay C) | script_v5.cpp (o5_wait) |
| print s0 446, s1 334, s2 7, s4 40, s6 58, s7 4, s15 2.253; printEgo s0/s1/s4/s7/s15 | 3.174 | completo (`pm_*`, `ovb4c.asm`) incl. escapes `$FF 1-7` y `$FE` (`ovb4c.asm:667`) | string.cpp:250-330, 1573 |
| expression e1-e6 (e6: getRandomNr 142, getActorX 33, getActorY 19, getActorElevation 2, getDist 1, getActorFacing 1, getActorWidth 1) | 1.021 | completo (`exec_one` ejecuta cualquier manejador) | script_v5.cpp (o5_expression) |
| matrixOps x1 setBoxFlags 330, x4 createBoxMatrix 5 | 335 | completo (E + `cbm.asm`) | script_v5.cpp (o5_matrixOps) |
| systemOps y3 quit 2 (`script-1`, `script-152`) | 2 | E_HALT = salir | script_v5.cpp |
| lights `lights(11,0,0)` | 4 | completo para `c == 0` (`b_lights`) | script_v5.cpp |
| startSound (46 ids literales + 47 con variable), stopSound 70 (39 con variable) | 216 | completo: los **90** sonidos de Monkey tienen VGM (ningun id literal sin VGM); `startMusic` no se usa | — |
| **oldRoomEffect** (efecto 0x8181/129 x30, 128 x9, 0x0101 x2) | 41 | **no-op** | script_v4.cpp:118-142 -> gfx.cpp:4383 `fadeIn` |

Variables: usadas hasta la 359 (ids 256-300, 307-308, 350-359 > 255) y bits de variable 15..~640 + vectores indexados con base hasta 521; todo dentro de `EXT` (256-359), `BITS`/`BITS2`
(M3-1/M3-2). Locales 0-11 (16 ranuras). Sin huecos.

## 4. TABLA DE HUECOS (ordenada por impacto en la historia)

Columnas: **Crit.** = impide jugar de principio a fin (SI) / degrada (MEDIO) / cosmetico (NO). **Dueno** = que fase lo cubre hoy. Costes de ingenieria estimados por quien audita (a confirmar).

| # | Hueco | Usos / donde | Estado hoy | ScummVM | Crit. | Dueno | Coste / fase propuesta |
|---|---|---|---|---|---|---|---|
| **H1** | **`verbOps` sub 20 (verbo con nombre desde una cadena) -> E_BADSUB. Es el menu de la pelea de insultos** | 2 usos: `script-72` y `script-86` (bucle que crea un verbo por cada insulto/respuesta, `verbOps(v5 at, v20 name-str, v6 on, v18 key)`). Arranque: `script-111/113` -> 70 -> 87 -> 76/77 -> 72/86. Estos scripts viven en el contenedor "sala 88 `fighting`" | **El Z80 y el modelo paran con E_BADSUB**. El arnes los ejecuta (`cscr070...`) y sale "igual" porque los DOS fallan | script_v5.cpp:3237 (`getResourceAddress(rtString, id)` + `loadPtrToResource(rtVerb, slot, ptr)`: COPIA la cadena en el verbo) | **SI** (hay que ganar los duelos de espada, incluido el Maestro de Espada) | **Nadie.** M3-8 lista "pelea de insultos" pero la revision del 2026-12-06 solo dice "los scripts van en DATA.BIN y el arnes los ejecuta"; no menciona este subcomando | ~0,5-1 dia. Verbo con id de cadena + copia (el monton de cadenas se mueve: copiar a un bufer propio del verbo, ~8 x 80 B) y `ui4`/`ove_vwidth` leen de ahi. B tiene 9 B libres: el subcomando va por E (~1 KB libre). **Nueva fase M3-8b**, antes de M3-9 |
| **H2** | `VAR_FIXEDDISK` (variable 51) no se inicializa a 1 | 48 usos en 29 scripts (entradas de sala 1, 14, 15, 16, 31, 37...; `script-4` es el aviso "inserte el disco N" con `print` y pulsacion de tecla; 17 llamadas desde locales de sala). `script-4` escribe 0 y 1 en la 51 | `vm_init` pone VIDEOMODE=13, LIGHTS=3, CHARINC=4 (valores de Indy3) y nada mas. **Ni el Z80 ni `vmgame3.reset_vars_v3` ponen la 51**; ScummVM si | vars.cpp:800-801 (`if (_game.version >= 4) VAR(VAR_FIXEDDISK) = 1`), vars.cpp:92 (51 = FIXEDDISK) | **PROBABLE, SIN VERIFICAR** (puede salir el aviso de cambio de disco al cruzar entre discos; no he ejecutado nada) | Nadie | 1 linea en `vm_init` bajo `IF DEFINED V4` + igual en el modelo (`reset_vars_v3`). Comprobar con el arnes que cambia el digest del arranque (si el modelo/Z80 ya pasaban por script-4, saldra diferencia: es lo esperado). Hacerlo YA / M3-8b |
| **H3** | Fotogramas de traje pedidos por VARIABLE no estan empaquetados (`--sin-resto`): el actor no se dibuja en esa postura (`aq_find4` devuelve "no esta" y se omite) | `costume3.py frames`: 24 `animateActor` con fotograma en variable, 22 con actor en variable, 5 `setCostume` con variable (`script-64` actor 11; `room-39-local-207/208` actores 8-11), 7 `actorOps 5`, 3 `actorOps 4`, 4 `actorOps 6`, 41 `actorOps 11` con parametros variables. **34 de 115 trajes no tienen ninguna peticion literal** (3, 4, 5, 16, 17, 18, 35, 36, 38, 43-47, 59-62, 67, 72, 78, 79, 85, 87, 90-92, 99-103, 111, 114). De 797 fotogramas definidos, **225 (28 %) se descartan** con `--sin-resto` (trajes 5, 18, 44, 45 y 87 con 16-24 cada uno) | Los literales y los fijados por `actorOps 4/5/6/14` si; el resto no. La eleccion se hizo para caber en 240 paginas de `DATA.BIN` (hoy 225) | `Actor::animateActor` / `costume.cpp` (cualquier fotograma definido puede pedirse) | **MEDIO-ALTO** (actores que no hablan/no se mueven/desaparecen en algun momento; ver trajes con `inicio`/`hablar` fijados por variable) | M3-9 lo menciona solo como "bateria"; nadie tiene el analisis dinamico | ~1 dia: trazar (traje, fotograma) realmente pedidos en el modelo con una partida guiada y/o propagar constantes en el analisis; anadir los que falten (hay ~15 paginas libres = 90 KB; 225 fotogramas completos no caben, solo los que se vean). Mientras tanto, red de seguridad barata: fotograma ausente -> reutilizar el de pie (no dejar al actor invisible). **M3-9a** |
| **H4** | Trajes con mas de 63 celdas en algun fotograma: el actor **no se dibuja** (si no caben todos sus sprites, `ovd_act.asm:843`) | Traje **83** (110 celdas; actor 1 = **Guybrush**, `script-104`), **86** (101; actor 8 en sala 53), **59** (94; sala 10 `local-202`), **16** (84; sala 37 `local-200`), **107** (72; actor 3, `script-57`, `script-110`), **113** (70; actor 12, `script-134`, final), **24** (79; piratas sala 28: resuelto con el parche de fondo de `gfx_patch.py`, **solo para esa sala y ese traje**), **116** (173, KABOOM; ver H6) | Sin solucion salvo el 24 | M3-6 etapa 3 ("trajes con mas de 63 celdas siguen sin dibujarse enteros") | **MEDIO** (el 83 es el protagonista: hay que ver en que escena y con cuantos fotogramas; el 113 es el final) | **Nadie** (M3-8 solo cita el 116) | 2-3 dias para una solucion general (dibujar en el bitmap lo que exceda de 78 sprites, o recortar celdas transparentes/duplicadas); minimo: medir fotogramas > 63 por traje y decidir. **M3-6 etapa 5** (antes del M3-9) |
| H5 | `InitCharset` (63 usos; ids 1 x8, 2 x34, 3 x1, 4 x20) y `loadCharset` (5): el texto sale siempre con la fuente 1 (901.LFL, 1 bpp, 8 lineas) | `script-1`, `script-17`, `script-22`, `script-57`, `script-105/117/118/119/127` (los rotulos "Meanwhile..."), `room-36-local-201`, `room-51-local-207`, `room-53-local-210`, `room-63-entry/exit` (mapa), `room-64-local-200`... | no-op | string.cpp:2012 `initCharset`: fija el charset por omision de `print` y `vs->charset_nr` de los verbos nuevos | NO (fidelidad tipografica) | **M3-8** (decision del usuario pendiente) | ~8 KB de fuentes + dibujante de 2 bpp, 2-3 dias; el overlay E tiene ~1 KB libre (hace falta overlay nuevo o partir G) |
| H6 | Traje 116 (KABOOM): el actor no se ve (el texto si) | `script-134`, actor 9, sala 85; escala 5 -> 245 en 12 pasos, 3 posiciones y despues `loadRoom 10` | no se dibuja | — | NO (una escena, el final) | **M3-8** (decision pendiente) | ver PLAN_M3 (variante barata: pre-escalar a ~128, 56 celdas) |
| H7 | `VAR_SCROLL_SCRIPT` (variable 27): el interprete debe ejecutar el script local cada vez que se mueve la camara | Una sala: la 53 (640 de ancho), `room-53-entry` pone `Var[27] = 202` y `room-53-exit` la deja en 0 | **No existe** en el Z80 ni en el modelo (`vmgame3.py:1909`: "no existe en v3") | camera.cpp:52, 163, 230, 354 (`runScript(VAR(VAR_SCROLL_SCRIPT), 0, 0, nullptr)`) | MEDIO-BAJO (lo que haga el local 202 de la sala 53 no ocurre; no he visto que es) | **Nadie** | ~0,25 dia: en `cam_update` si `Var[27] != 0` y la camara cambio, `startScript`. Mirar el script antes. **M3-9a** |
| H8 | `oldRoomEffect` (41 usos): sin efecto de transicion | 30 usos con el valor 0x8181/129 (ScummVM: `case 129: break`, es decir, tampoco hace nada visible, solo la pantalla negra previa de `fadeOut`), 9 con 128 (disolucion, `dissolveEffectSelector`), 2 con 0x0101 (`transitionEffect`) | no-op (el cambio de sala es instantaneo) | script_v4.cpp:118-142; gfx.cpp:4383-4430 `fadeIn`, 4441 `fadeOut` | NO | **Nadie** | Opcional: ~0,5 dia para una disolucion barata en las 9+2 apariciones; el resto no tiene efecto |
| H9 | `roomOps` shake on/off | 2 + 2: `room-11-local-200`, `room-53-local-210` | no-op | script_v5.cpp:2437; gfx.cpp:2071 | NO | **Nadie** | Opcional (efecto de temblor con el desplazamiento vertical de la FPGA): ~0,5 dia, o dejarlo |
| H10 | Resalte del verbo bajo el cursor (`hicolor`, `handleMouseOver`) | todos los verbos (49 `verbOps v4`) | `V_HI` se guarda pero **nada lo lee** (`grep V_HI`: solo `ovb4b.asm` y `vm_core.asm`) | script.cpp / verbs.cpp (`verbMouseOver`) | NO (pero se nota: el cursor no marca el verbo) | M3-5 lo lista como pendiente | ~0,25 dia en `ui4.asm` (color V_HI mientras el cursor esta sobre el verbo, repintado parcial `UIEV`) |
| H11 | `VAR_SOUNDCARD`, `VAR_HEAPSPACE`, `VAR_INPUTMODE`, `VAR_MACHINE_SPEED`: Z80/modelo no los ponen (`script-1` pone `Var[48] = 3` y `Var[6] = 2` por su cuenta) | 50 usos de la 48 en 9 scripts; la 6: 27 usos | Hoy leen lo que escriba el script; `HEAPSPACE`(40) y `INPUTMODE` no se leen en Monkey | vars.cpp:798-803 | NO | — | Nada que hacer; solo constancia |
| H12 | 11 trajes secundarios con 1 paso de andar (2, 9, 21, 23, 26, 27, 28, 32, 54, 75, 92) | — | andar "deslizando" | — | NO | M3-5 paso 4 (pendiente decidir) | cosmetico |
| H13 | Pocas pruebas dinamicas: guardar/cargar con `MATNEW=1`, menu F5/SHIFT+S (raton, paginas 2-4, error de guardado), escalado con 2 actores y falta de buffer (3 buffers) | — | no probado en placa | — | MEDIO | **M3-9** | la bateria de noche + placa |

Nota sobre la **cobertura de ScummVM que NO usa Monkey** (no son huecos): `roomOps` 7-16 (scale, intensity, fade, RGB, cycle speed, transform...), `cursorCommand` 10-12 y 14, `verbOps` 1/8/17/22/23, `actorOps` 7/10/15/18-23,
`saveLoadGame`/`saveLoadVars`, `startMusic`, `pickupObject` v3, `getAnimCounter`, `printEgo` s2... Ninguno aparece en los 40.109 opcodes. No hay ciclos de color ni `palManipulate` (el MI1 EGA no los trae).

## 5. Lo que ya cubre M3-8 y lo que NO

M3-8 (ver `PLAN_M3.md`, seccion "M3-8: casos especiales, revision (2026-12-06, parcial)"):

| Caso de M3-8 | Estado real (contrastado) |
|---|---|
| Sala 39 (hellmaze) | **Resuelto** desde M3-1 (`RB_MAX` 2036). Arnes 292/292 |
| Salas 88 (`fighting`) y 94 (`roland`) | No son salas (contenedores): 88 = 21 scripts globales 70-72, 76-87, 97, 98, 110, 112, 157, 158 + traje 44 + sonidos 38-41; 94 = 19 sonidos Roland descartados. **Los scripts de la pelea estan en DATA.BIN pero fallan por H1** |
| `melee` (85), `cu-naviga` (86), mapa 63, recipe 84 | Sin diferencias en el arnes. El mapa y la navegacion solo dependen de `InitCharset` (H5) |
| `lights` (4 usos) | Sin trabajo |
| Inventario v4 (`clearOwnerOf`) | **Fallo real encontrado y arreglado** (commit 47bb597) |
| `InitCharset` | **Hecho para las fuentes 3 y 4** (2026-12-06; la 1 ya es la de la interfaz, la 2 sigue con la nuestra): ver PLAN_M3.md, ultima seccion (H5) |
| Traje 116 KABOOM | **Pendiente de decision** (H6) |

**Sin dueno en ninguna fase** (lo que M3-8/M3-9 NO cubren): **H1** (verbOps 20, y es el hueco que impide la pelea), **H2** (FIXEDDISK), **H3** (fotogramas por variable), **H4** (trajes de mas de 63 celdas salvo 116 y 24), **H7** (scroll script), H8, H9, y la
parte de pruebas dinamicas (H13) mas alla de "bateria". H10 y H12 son pendientes sueltos de M3-5.

Orden propuesto: **M3-8b** = H1 + H2 (+ H7); **M3-6 etapa 5** = H4; **M3-9a** = H3 (analisis dinamico + red de seguridad); luego M3-9 como estaba. Los cosmeticos (H8-H10) al final, solo si
sobra memoria de overlay (E ~1 KB, B 9 B, residente 0-10 B: **todo hueco nuevo compite por 1 KB**; H1 y H5 no caben juntos sin un overlay nuevo).

## 6. Como repetirlo

```
cd SCUMM/V3/TOOLS
python -I scumm3dis.py "../../V4/Monkey Island" stats salida.json      # histograma de opcodes y subcomandos
python -I costume3.py "../../V4/Monkey Island" frames                  # fotogramas pedidos por traje y lo no resuelto
```
Para operandos literales y "quien llama a quien": un script que importe `scumm3dis` y `scumm3res`, sustituya un `Decoder.o_<opcode>` (leyendo operandos como el original, con
`vb`/`vw`/`var`) y recorra `all_scripts(ix)` con `sweep(code, starts)`, anotando `label` (`script-N`, `room-N-local-M`, ...). Asi se obtuvo el reparto de `startScript` (72/86 <- 87 <- 70 <- 111/113),
los ids de `InitCharset`, los sonidos, los valores de `oldRoomEffect`, los `Var[n]` escritos con `move` y los trajes por actor (`actorOps` a1).

## 7. Lo que no se ha podido comprobar

- Nada se ha ejecutado: ni H1 en el Z80 (se lee en `ovb4b.asm:1074` y `vmmodel3.py:1698`), ni H2 (no se ha medido que `script-4` se dispare).
- Los usos son estaticos; las frecuencias de ejecucion reales (por ejemplo cuantas veces un traje pide un fotograma por variable) piden una partida guiada.
- No se ha leido el cuerpo de `room-53-local-202` (H7) ni sabemos que traje es cada actor (el repo no tiene nombres de sala/personaje).
