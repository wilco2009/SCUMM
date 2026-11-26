# Auditoria de opcodes del interprete SCUMM v3 (V3/ENGINE y vmmodel3) frente a ScummVM

**Fecha: 2026-11-21. Solo lectura: no se ha cambiado nada del motor.** Referencia: `C:\ClaudeCode\scummvm_src\engines\scumm`
(`script_v5.cpp`, `script_v4.cpp` y `script_v3.cpp`; `metaengine.cpp`, `detection_tables.h`, `scumm.cpp`, `script.cpp`, `vars.cpp`,
`costume.cpp`, `input.cpp` y `gfx.cpp`). Lado propio: la tabla de despacho del Z80 (`TOOLS/gen_vmtables3.py`, que genera
`ENGINE/tables3.inc`, `ovbtab.inc` y `ovctab.inc` a partir de `scumm3dis.NAMES/SPEC` y `vmmodel3.CORE_OPS`), los manejadores
(`vm_ops.asm`, `ovlb.asm`, `ovb4*.asm`, `ovc1.asm`, `ovc5.asm`, `ovc6.asm`) y el anfitrion del programa (`scumm.asm`: `ev_handler`
y `prog_host`). Los numeros de linea son aproximados.

**Datos.** Hay histogramas de opcodes y subopcodes de dos juegos:
- **Indy3 EGA** (`V3/Indy Last Crusade`);
- **Loom EGA** (`Downloads\Loom (Floppy DOS EGA).zip`, descomprimido fuera del repo).

Zak256, Indy3 VGA, FM-Towns, PC-Engine y Mac no tienen ficheros: de esos juegos solo se puede razonar con el codigo de ScummVM.
Los scripts de medida estan en la carpeta de notas de la sesion (`auditoria-v3/`: `st.py`, `loc.py`, `cmp.py` y los `.json`). Son
`scumm3dis` con tres parches de prueba: 0x25/0x65/0xA5/0xE5 como `drawObject`, y `wait` y `getActorX/Y` en la forma no-Indy3.

Leyenda:
- **OK**: completo e igual que ScummVM;
- **PARCIAL**: hace algo distinto (se dice en que);
- **IGNORADO**: se lee y no se hace nada;
- **NO**: no existe (`E_BADSUB` o no se lee);
- **DECOD**: lee otros bytes que ScummVM, asi que **desincroniza el script**. Es el fallo mas grave.

Usos I/L: numero de instrucciones en Indy3 EGA / Loom EGA. Para leer bien los scripts de Loom hacen falta los parches de la
seccion 1: sin ellos fallan 61 scripts.

## 0. Juegos v3 en ScummVM y clase del motor

`metaengine.cpp`: version 3 con `GF_OLD256` -> `ScummEngine_v3`; sin el -> `ScummEngine_v3old`, que ademas lleva `GF_OLD_BUNDLE`.
Las dos usan la misma tabla de opcodes (`v5` -> `v4` -> `v3`). Loom VGA/CD y Steam son **v4**: quedan fuera.

| Juego (detection_tables.h) | Clase | Banderas que importan aqui |
|---|---|---|
| Indy3 EGA DOS / Amiga / Atari, "No AdLib" | v3old | `GF_SMALL_HEADER`, `GF_OLD_BUNDLE`, 16 colores (**es el que hay**) |
| Indy3 Mac | v3old | como el EGA, pero `wait` y `getActorX/Y` van en la forma general; `VAR(39)=320` |
| Indy3 VGA / Steam | v3 | `GF_OLD256`, `GF_FEW_LOCALS` |
| Indy3 FM-Towns | v3 | `GF_OLD256`, `GF_FEW_LOCALS`, `GF_AUDIOTRACKS` y las ramas `kPlatformFMTowns` |
| Loom EGA DOS / Amiga / Atari, Mac, demo | v3old | 16 colores (**datos medidos**) |
| Loom FM-Towns | v3 | `GF_OLD256`, `GF_AUDIOTRACKS`, Towns |
| Loom PC-Engine | v3 | `GF_OLD256`, `GF_16BIT_COLOR`: otra tabla de opcodes (0x30 = `matrixOps`), `roomOps` sin parametros delante, etc. |
| Zak McKracken FM-Towns (Zak256) | v3 | `GF_OLD256`, `GF_AUDIOTRACKS`, Towns |

## 1. Conclusion

1. **Hay tres fallos de decodificacion que desincronizan el bytecode**, uno de ellos en Indy3 EGA:
   - **D1 (Indy3 EGA, real).** En v3/v4 los opcodes **0x25, 0x65, 0xA5 y 0xE5 son `drawObject`**: `ScummEngine_v4::setupOpcodes`
     los cambia de `o5_pickupObject` a `o5_drawObject` (W1 W2 W3). El `pickupObject` de v3/v4 es 0x50/0xD0. Pero `scumm3dis.NAMES`
     los tiene como `pickupObject` (W1), y de ahi sale la tabla de despacho del Z80 (`ovctab.inc`: `25 pickupObject`) y el modelo.
     Indy3 usa **0xE5 una vez, en el ENCD de la sala 69** (`E5 0340 0140 0240` = `drawObject(Local[3], Local[1], Local[2])`).
     El Z80 lee una palabra y sigue con `01 40 02 40...` como si fueran opcodes. Con la correccion, el ENCD de la sala 69 se
     decodifica entero: era el unico fallo que daba `scumm3dis stats` (`room-69-entry: fin del codigo`). El arnes no lo puede ver,
     porque el modelo usa la misma tabla `NAMES`.
   - **D2 (Loom, Zak256, Indy3 Mac).** `o5_wait` solo va sin subopcode en **Indy3 que no es Mac** (`_opcode = 2`). En los demas
     lee un subopcode: 1 actor (B1), 2 mensaje, 3 camara y 4 frase. El Z80 (`h3_wait`) y el modelo solo hacen la forma de Indy3.
     Loom: 1.170 `wait` (492 de actor, 662 de mensaje y 16 de camara).
   - **D3 (Loom, Zak256, Indy3 Mac).** `o5_getActorX/Y` leen un **byte** solo en Indy3 que no es Mac; en los demas, una **palabra**
     (`getVarOrDirectWord`). El Z80 lee siempre un byte. Loom: 77 + 55 usos.
   - **D4 (Loom y Zak256, sin usos en Loom).** `o3_waitForActor` solo hace algo en Indy3. En los demas juegos es un NOP que **no lee
     operando**, y el Z80 lee B1 y espera.
2. Sin esos cuatro arreglos el motor solo vale para Indy3 EGA DOS/Amiga/Atari. Con ellos, **Loom EGA usa 81 opcodes distintos y
   todos tienen manejador**. Se probo con un desensamblado completo de los 25.340 bytecodes: solo falla un `roomOps 17` en el
   script 0, que tambien es `error()` en ScummVM, asi que es codigo muerto.
3. **Lo que mas falta en Indy3 EGA, aparte de D1:**
   - **`lights`**: no hay oscuridad, ni linterna, ni siluetas. Indy3 usa `lights 12` (linterna) en las salas 47, 60 y 66, y
     `lights 0` en el objeto 837 de la sala 73.
   - **`oldRoomEffect`/`roomOps 10`**: no hay barridos (25 usos).
   - **temblor** (`roomOps 5/6`): 8 usos.
   - **juegos de caracteres** (`cursorCommand 13`): 7 usos.
   - **paleta de actor dinamica** (`actorOps 11`): ahora es una aproximacion estatica en la conversion.
4. **Para Loom hace falta ademas:**
   - verbos con imagen (`verbOps 1`, 65 usos), que hoy se descartan;
   - cursor con imagen (`cursorCommand 10/11`);
   - paleta de actor (384 usos) y siluetas (`lights`, 37 usos);
   - sonido de Loom;
   - ranuras de guardar desde la cadena 9;
   - saltar la proteccion: script 201 -> 205 en la sala 69.
5. **Graficos (seccion 9).** Ademas de lo de arriba, en Indy3 EGA las salas de mas de 128 lineas se recortan (salas 8, 12, 20,
   28, 41, 43...); no estan las fuentes del juego (minusculas, acentos), ni los cursores, ni la escala; hay choque de color 8x1 y
   una ventana de 256 px. Todo lo grafico que falta, de G1 a G17, esta en 9.2 con su coste.
6. **Las variantes de 256 colores** (Zak256, Indy3 VGA y Towns) necesitan otros conversores (`GF_OLD256`: otro formato de
   recursos) y las operaciones de paleta y escala que hoy se ignoran (`roomOps 7/8/11/12/15/16` y `actorOps 17`). Las de
   FM-Towns tienen ademas sus subopcodes propios (`resourceRoutines` 32-37, audio de CD).

## 2. Tabla completa de opcodes (v3 = v5 + v4 + v3 de ScummVM)

Todos los opcodes de la tabla efectiva de v3 tienen manejador en el Z80, y no falta ningun nombre en `CORE_OPS`. Lo comprueba
`cmp.py`, que compara las 256 entradas. Las diferencias de cada uno, aqui:

| ScummVM | Opcodes | I/L | Z80 (donde) | Estado | Nota |
|---|---|---|---|---|---|
| stopObjectCode | 00 A0 | 1319/1370 | `vm_ops` | OK | |
| putActor | 01 21 41 61 81 A1 C1 E1 | 232/663 | B | OK | |
| startMusic | 02 82 | — | B -> `snd3` | PARCIAL | sonido real solo con los VGM de Indy3; Towns v3: CD (rama propia) |
| getActorRoom | 03 83 | 43/0 | B | OK | |
| isGreaterEqual, isNotEqual, isLessEqual, isLess, isEqual, isGreater | 04 84, 08 88, 38 B8, 44 C4, 48 C8, 78 F8 | — | `vm_ops` | OK | |
| drawObject | 05 45 85 C5 | 286/659 | C (`ovc5`) | OK | forma `GF_SMALL_HEADER` (W1 W2 W3) |
| **drawObject** | **25 65 A5 E5** | **1/0** (0xE5, sala 69) | C, **como `pickupObject`** | **DECOD (D1)** | `NAMES` mal: v4 los cambia a drawObject |
| getActorElevation | 06 86 | 0/8 | B | OK | |
| setState | 07 47 87 C7 | 308/184 | B | OK | |
| faceActor | 09 49 89 C9 | 30/46 | B | OK | |
| startScript | 0A 2A 4A 6A 8A AA CA EA | 1082/1648 | `vm_ops` | OK (Indy3) | faltan: Loom DOS sala 69, script 201 -> 205 (proteccion, `!_copyProtection`); los demas son `kEnh*` (seccion 6) |
| getVerbEntrypoint | 0B 4B 8B CB | 2/0 | C | OK | |
| resourceRoutines | 0C 8C | 310/404 | C -> anfitrion | PARCIAL | ver 3.4 |
| walkActorToActor | 0D 4D 8D CD | 29/11 | C -> D | OK | |
| putActorAtObject | 0E 4E 8E CE | 8/34 | B | OK | |
| ifState / ifNotState | 0F 4F 8F CF / 2F 6F AF EF | 160/0 | B | OK | el arreglo de Indy3 (objeto 367, sala 25) es `kEnhMinorBugFixes` |
| getObjectOwner | 10 90 | 53/0 | B | OK | |
| animateActor | 11 51 91 D1 | 865/1857 | B | OK | |
| panCameraTo | 12 92 | 23/21 | B | OK | |
| actorOps | 13 53 93 D3 | 345/715 | B | PARCIAL | ver 3.5 (paleta y escala) |
| print / printEgo | 14 94 / D8 | 915/1169, 612/0 | B (`ovb4c`) | OK | `decodeParseString` v3 (6 = alto); el 3 tambien es `error()` en ScummVM; fuente propia (seccion 5) |
| actorFromPos | 15 55 95 D5 | 1/0 | B | OK | |
| getRandomNr | 16 96 | 57/64 | `vm_ops` | OK | otro generador: el resultado es aleatorio igual |
| and / or | 17 97 / 57 D7 | 1/11, 0/2 | `vm_ops` | OK | |
| jumpRelative | 18 | — | `vm_ops` | OK | |
| doSentence | 19 39 59 79 99 B9 D9 F9 | 57/0 | C | OK | |
| move | 1A 9A | 1814/2122 | `vm_ops` | OK | `move_segafix` es solo de Monkey Sega CD |
| multiply, divide, add, subtract | 1B 9B, 5B DB, 5A DA, 3A BA | — | `vm_ops` | OK | |
| startSound / stopSound / isSoundRunning | 1C 9C / 3C BC / 7C FC | 221/5, 101/17, 28/3 | B -> `snd3` | PARCIAL | ver seccion 5 (sonido) |
| ifClassOfIs / setClass | 1D 9D / 5D DD | 119/99, 309/940 | B | OK | |
| walkActorTo | 1E 3E 5E 7E 9E BE DE FE | 143/491 | C -> D | OK | `adjustXYToBeInBox` de v3 |
| isActorInBox | 1F 5F 9F DF | 1/0 | C | OK | |
| stopMusic | 20 | — | B | OK | |
| saveLoadGame | 22 A2 | 5/5 | C (`ovc9`) | PARCIAL | nombres en las cadenas 10.. (Indy3); Loom empieza en la 9 (`STRINGID_SAVENAME1_LOOM`) |
| getActorY / getActorX | 23 A3 / 43 C3 | 32/55, 66/77 | B | **DECOD (D3)** fuera de Indy3 no-Mac | |
| loadRoomWithEgo | 24 64 A4 E4 | 224/81 | C | OK | rama `version <= 4` |
| setVarRange | 26 A6 | 112/142 | `vm_ops` | OK | |
| stringOps | 27 | 69/16 | B | OK | 1-5 |
| equalZero / notEqualZero | 28 / A8 | — | `vm_ops` | OK | |
| setOwnerOf | 29 69 A9 E9 | 70/0 | B | OK | |
| delayVariable / delay | 2B / 2E | — | `vm_ops` | OK | |
| cursorCommand | 2C | 298/34 | B | PARCIAL | ver 3.3 |
| putActorInRoom | 2D 6D AD ED | 191/882 | B | OK | |
| setBoxFlags | 30 B0 | 104/138 | C | OK | **Loom PC-Engine: 0x30/0xB0 = `matrixOps` (NO)** |
| getInventoryCount | 31 B1 | 3/0 | B | OK | |
| setCameraAt | 32 B2 | 28/168 | B | OK | |
| roomOps | 33 73 B3 F3 | 197/138 | C -> anfitrion | PARCIAL | ver 3.1 |
| getDist | 34 74 B4 F4 | 36/4 | B | OK | |
| findObject | 35 75 B5 F5 | 5/3 | C | OK | (10f, dif. 4: estado vivo del padre) |
| walkActorToObject | 36 76 B6 F6 | 34/34 | C -> D | OK | |
| startObject | 37 77 B7 F7 | 56/6 | C | OK | |
| waitForActor | 3B BB | 195/0 | C | OK en Indy3; **DECOD (D4)** fuera | |
| findInventory | 3D 7D BD FD | 2/0 | B | OK | |
| drawBox | 3F 7F BF FF | 26/16 | anfitrion (`txtlayer`) | PARCIAL | capa de 8 cajas + `ov_bake` y zona de verbos (`ovd_ui`); aproximacion por el hardware |
| cutscene / endCutscene / beginOverride | 40 / C0 / 58 | — | `vm_ops` | OK | |
| chainScript | 42 C2 | 66/92 | `vm_ops` | OK | |
| increment / decrement | 46 / C6 | — | `vm_ops` | OK | |
| waitForSentence | 4C | 19/0 | C | OK | |
| pickupObject (o4) | 50 D0 | 35/0 | C | OK | |
| actorFollowCamera | 52 D2 | 34/4 | B | OK | |
| setObjectName | 54 D4 | 23/19 | B | OK | |
| getActorMoving | 56 D6 | 6/4 | B | OK | |
| oldRoomEffect (o4) | 5C DC | 25/24 | anfitrion | **IGNORADO** | corte seco; ScummVM: `_switchRoomEffect` / `fadeIn` (y Towns `a == 4`) |
| freezeScripts | 60 E0 | 29/5 | `vm_ops` | OK | |
| stopScript | 62 E2 | 196/203 | `vm_ops` | OK | |
| getActorFacing | 63 E3 | 3/1 | B | OK | |
| getClosestObjActor | 66 E6 | — | B | OK | |
| getStringWidth | 67 E7 | 2/1 | B | OK | anchos de la fuente de Indy3 |
| isScriptRunning | 68 E8 | 73/153 | `vm_ops` | OK | |
| debug | 6B EB | 0/1 | `vm_ops` | OK | ScummVM solo escribe un mensaje de depuracion |
| getActorWidth | 6C EC | 2/0 | B | OK | |
| stopObjectScript | 6E EE | 7/0 | `vm_ops` | OK | |
| lights | 70 F0 | 10/37 | C | **IGNORADO** (solo la variable) | ver 3.6 |
| getActorCostume | 71 F1 | 4/1 | B | OK | |
| loadRoom | 72 F2 | 52/159 | C | OK | el de Loom (sala 29) es `kEnhVisualChanges` |
| verbOps | 7A FA | 419/74 | B | PARCIAL | ver 3.2 |
| getActorWalkBox | 7B FB | 9/47 | B | OK | |
| breakHere | 80 | — | `vm_ops` | OK | |
| systemOps | 98 | 3/1 | C | PARCIAL | 1 reinicio y 3 salir: `E_HALT`; 2 pausa: nada (el programa tiene su pausa) |
| saveLoadVars (o4) | A7 | 4/2 | B | PARCIAL | sin fichero: los puntos IQ de Indy3 no se guardan (10f, dif. 2) |
| saveRestoreVerbs | AB | 26/0 | B | OK | |
| expression | AC | 211/6 | B (`ovlb`) | OK | 1-6; el 6 ejecuta un opcode anidado cualquiera (`exec_one`) |
| wait | AE | 524/1170 | `vm_ops` | OK en Indy3 no-Mac; **DECOD (D2)** fuera | |
| pseudoRoom | CC | 7/0 | C | OK | |

**No se pueden alcanzar en v3** (ScummVM los sustituye en `setupOpcodes`, asi que no les hace falta manejador):
- `getActorScale` (3B/BB): pasa a `waitForActor`;
- `soundKludge` (4C): pasa a `waitForSentence`;
- `getAnimCounter` (22/A2): pasa a `saveLoadGame`;
- `matrixOps` (30/B0): pasa a `setBoxFlags`, salvo en Loom PC-Engine;
- `o5_pickupObject` (25…): pasa a `drawObject` (D1);
- `pickupObjectOld`, `oldRoomEffect` e `ifState` de v5: los cambia v4.

## 3. Subopcodes

### 3.1 roomOps (v3: `a` y `b` van delante del subopcode, salvo en PC-Engine)
| k | ScummVM | I/L | Z80 | Estado |
|---|---|---|---|---|
| 1 | limites de la camara (clamp a 160 .. ancho-160) | 0/13 | `ro_1` | OK |
| 2 | `_roomPalette[b] = a` | 65/59 | `EV_PALETTE` -> `hr_pal_apply` | OK (paleta de 16 a la del Chroma, fase 8) |
| 3 | `initScreens(a, b)` | 55/1 | `ro_3` (`main_top`, `main_h`) | OK |
| 4 | `_shadowPalette[b] = a` | 69/49 | `EV_PALETTE` | OK |
| 5 / 6 | temblor on / off | 4+4 / 7+9 | anfitrion | **IGNORADO** |
| 7 | escala por slots (`setScaleSlot`) | 0/0 | anfitrion | IGNORADO (256 colores) |
| 8 | `darkenPalette` | 0/0 | anfitrion | IGNORADO (256 colores) |
| 9 | savegame temporal | 0/0 | anfitrion | IGNORADO |
| 10 | efecto de cambio de sala / `fadeIn` | 0/0 | anfitrion | IGNORADO (lo mismo que `oldRoomEffect`) |
| 11 / 12 | intensidad RGB / sombra | 0/0 | anfitrion | IGNORADO (256 colores) |
| 13 / 14 | guardar o leer una cadena en un fichero | 0/0 | `err_badsub` | **justificado**: `error()` en ScummVM salvo Indy4/Monkey |
| 15 | `palManipulateInit` | 0/0 | anfitrion | IGNORADO (256 colores) |
| 16 | velocidad del ciclo de colores | 0/0 | `ro_16` (rango) | IGNORADO (no hay ciclo de colores; 256 colores) |
| 17+ | — | 0/1 (Loom s0, muerto) | `err_badsub` | justificado (`error()`) |

### 3.2 verbOps
| k | ScummVM | I/L | Z80 | Estado |
|---|---|---|---|---|
| 1 | imagen del verbo (objeto de la sala) | 0/**65** | `vo_img1`: se lee y se descarta (type = 1) | **IGNORADO** |
| 2 | nombre | 259/0 | `vo_name` (puntero al script) | OK |
| 3, 4, 16, 23 | colores | 21, 23, 3 / 0 | `vo_col`… | OK |
| 5 | posicion | 39/65 | `vo_pos` | OK |
| 6, 7, 17 | on, off, dim | 331, 55, 5 / 13, 60 | `vo_m1/m0/m2` | OK |
| 8, 9 | borrar, nuevo (v3: `hicolor = 14`) | 5, 40 / 53 | `vo_kill`, `vo_new` | OK |
| 18 | tecla | 24/0 | `vo_key` | OK |
| 19 | centrar | 0/0 | `vo_cen` | OK |
| 20 | nombre desde una cadena | 0/0 | `err_badsub` | **NO** |
| 22 | asignar un objeto (imagen) | 0/0 | `vo_img22` | OK |
| Towns v3 / Zak verbo 116 | ramas de plataforma | — | — | NO (Towns) |

### 3.3 cursorCommand
| k | I/L | Z80 | Estado |
|---|---|---|---|
| 1-8 (cursor y `userPut` on/off/+/-) | 289/30 | `CURSTATE` / `USERPUT` | OK (v3 no copia a `VAR_CURSORSTATE`, igual que ScummVM) |
| 10, 11: imagen y punto caliente del cursor | 0/1+1 | anfitrion | **IGNORADO** |
| 12: `setCursor` 0..3 | 1/1 | rango -> anfitrion | PARCIAL (cursor fijo de la interfaz) |
| 13: `initCharset` | **7**/1 | anfitrion | **IGNORADO** (una sola fuente) |
| 14: v3 lee 2 bytes y no hace nada | 1/0 | anfitrion | OK |

### 3.4 resourceRoutines
| k | Z80 | Estado |
|---|---|---|
| 1-17, 19: cargar, bloquear, desbloquear y nukear script, sonido, traje y sala; `clear heap` | anfitrion (nada) | **justificado**: en ScummVM solo cambian la cache; ningun script lo puede leer. En v3 (sala `> 0x7F` -> `_resourceMapper`) tampoco tiene efecto visible |
| 18: `loadCharset` | anfitrion (nada) | IGNORADO: va con `cursorCommand 13` |
| 20: `loadFlObject` | `err_badsub` | **NO** (0/0 usos) |
| 32-37 (FM-Towns: CD, audio y paleta) | `err_badsub` (bit 5) | **NO** (solo Towns) |

### 3.5 actorOps (`convertTable` de `GF_SMALL_HEADER`; `act_conv` en el residente)
- **OK:** 1 traje, 2 velocidad, 3 sonido, 4/5/6/14 posturas, 7 (ScummVM tambien lo descarta), 8 `initActor`, 9 elevacion,
  10 posturas por omision, 12 color de la voz, 13 nombre, 16 ancho, 20 `ignoreBoxes`.
- **11, paleta: PARCIAL.** El Z80 comprueba el rango y la descarta. La paleta va en la conversion (`costume3.py`), de forma
  estatica: por traje, el color mas frecuente. ScummVM la aplica a cada actor en cada momento (`ClassicCostumeRenderer::setPalette`).
  I/L: 48/**384**.
- **17, escala: IGNORADO** (D6). 0/0 en EGA.
- **Valores que no se pueden alcanzar:** el valor crudo 0, el 17 (pasa a 15) y los de mas de 20. ScummVM da `error()` o lee fuera de
  `convertTable`, y el Z80 da `err_badsub`. Los convertidos 18, 19 y 21-23 nunca salen de la tabla. **Justificado.**

### 3.6 lights, wait, expression, saveLoadGame, stringOps
- **lights (a, b, c).**
  - Con c == 0, `VAR_CURRENT_LIGHTS = a`: **OK**.
  - Con c == 1 (tamano de la linterna): **IGNORADO**.
  - **Efecto: NO.** `hv_dark` siempre vale 0: `dark.asm` es de v2 y en v3 no hay overlay A. Faltan:
    - la sala a oscuras (`LIGHTMODE_room_lights_on`);
    - la ventana de la linterna (`flashlight_on`, `drawFlashlight`);
    - los actores en silueta (`actor_use_colors`: paleta 8 y el 12 a 0, `costume.cpp:805`).

  Indy3 pone `lights 12` en el ENCD de las salas 47, 60 y 66 (sin luz de sala, con linterna) y `lights 0` en el objeto 837 de la
  sala 73.
- **wait:** D2.
- **expression:** OK (1-6).
- **saveLoadGame:**
  - `0x00` ranuras (100) y `0x20` unidad (3): OK;
  - cargar y guardar: de verdad en el programa (`ovc9`), con los nombres de Indy3.
- **stringOps:** OK (1-5).
- **saveLoadVars:** sin fichero (IQ).

## 4. Ramas de ScummVM por juego o plataforma que tocan a v3

| Donde | Rama | Z80 |
|---|---|---|
| `o5_wait`, `o5_getActorX/Y` | Indy3 que no es Mac: forma corta | solo la corta (D2, D3) |
| `o3_waitForActor` | solo Indy3 | Indy3 (D4) |
| `ScummEngine_v3::setupOpcodes` | Loom PCE: 0x30 = `matrixOps` | NO |
| `o5_roomOps` | PCE: los parametros van despues del subopcode | NO |
| `o5_resourceRoutines` | Towns: 32-37; Loom PCE: 2/6/10/14 | NO |
| `o5_startScript` | Loom DOS v3: proteccion de la sala 69 (201 -> 205) | NO (Indy3: perfil `proteccion = 0`, sala 92) |
| `o4_saveLoadGame` | sala de guardar 14 (Indy3), 70 (Loom), 50 (Zak); primera cadena 10 o 9 (Loom) | solo Indy3 |
| `o4_oldRoomEffect`, `o5_roomOps 10` | Towns: `a == 4`, `a == 8` | NO (efectos ignorados) |
| `o5_actorOps 11` | Loom PCE: 0,0 = toda la paleta a 0xFF; Loom CGA | NO |
| `vars.cpp` | Loom DOS: `VAR(39) = 80`; Loom y v4+: `VAR_HEAPSPACE = 1400`; Mac: `VAR(39) = 320`; `VAR_SOUNDCARD` segun el juego | solo Indy3 |
| `input.cpp:436` | v3, salvo Loom: el boton derecho es ESC | **no revisado en esta auditoria** |
| `input.cpp:993` | sala de guardar por juego (teclas de SCUMM) | solo Indy3 |
| `script.cpp:633/776` | bits de variable en la forma v3 (`var >> 4`, bit `& 0xF`), salvo Indy3 Towns y Loom PCE (`_bitVars`) | v3 (OK en los EGA) |
| `script.cpp:661` | `GF_FEW_LOCALS`: local `& 0xF` | indices medidos: Indy3 hasta 15 y Loom hasta 10 (caben en las 16) |
| `string.cpp:1243/1282` | corte de lineas de v3 | transcrito en la 4b-2 (modelo) |
| Arreglos `enhancementEnabled(kEnh…)` | Indy3: `ifState` en la sala 25 y script 125; Loom: scripts 207 y 232, sala 32, sala 29 | no (seccion 6) |

Rangos medidos (`loc.py`, solo scripts que se decodifican enteros): variable global maxima 253 (Indy3) y 213 (Loom); local
maxima 15 y 10; variable de bits maxima 95 y 221. Todo cabe en las 256 variables y 16 locales del Z80.

## 5. Partes del motor que usan esos opcodes

| Parte | Estado | Detalle |
|---|---|---|
| Nucleo (control, variables, ranuras, cutscene, expression) | OK | fase 3, contra el modelo |
| Cajas y caminata | OK | fase 6, revisada contra `actor.cpp` y `boxes.cpp` |
| Escala de actores (por caja y por slot) | NO | D6; los juegos EGA no la usan (0 usos de `roomOps 7` y `actorOps 17`) |
| Trajes | PARCIAL | formato v3old (`costume3.py`); paleta de actor estatica; siluetas (`lights`) NO; formato `GF_OLD256` NO |
| Paleta | OK en EGA | `roomOps 2/4` -> Chroma; las de 256 colores (8/11/12/15/16) NO |
| Oscuridad y linterna | NO | ver 3.6 |
| Efectos de cambio de sala | NO | corte seco (10f, dif. 1) |
| Temblor | NO | `roomOps 5/6` |
| Fuente (charset) | PARCIAL | una fuente propia; `initCharset` y `loadCharset` se ignoran |
| Cursor | PARCIAL | cursor de la interfaz; sin imagen de cursor (Loom) |
| Verbos | PARCIAL | de texto OK; imagen (1, Loom) y `nameStr` (20) NO |
| Sonido | PARCIAL | Indy3 (altavoz del PC -> VGM, `sound3vgm.py`); los formatos de Loom (AdLib/Roland/altavoz) y el audio CD de Towns NO; no se guarda en la partida |
| Guardar y cargar | PARCIAL | Indy3 (cadenas 10.., sala 14); Loom NO; IQ NO |
| Conversores (sala, objetos, trajes y sonido) | solo v3old EGA de Indy3 | `GF_OLD256` NO |

## 6. Lo que se puede dejar fuera, con su prueba

1. **Opcodes que no se pueden alcanzar** (fin de la seccion 2): la tabla efectiva de `setupOpcodes` no llega a ellos en ningun
   juego v3.
2. **`resourceRoutines` 1-17 y 19:** en ScummVM solo tocan la cache de recursos. No cambian variables ni nada que un script pueda
   leer (`script_v5.cpp`, `o5_resourceRoutines`).
3. **`roomOps 13/14`, `decodeParseString 3`, `roomOps 17+`, valores de `actorOps` fuera de `convertTable`:** ScummVM da `error()`
   (o tiene un acceso indefinido), asi que ningun juego que ScummVM complete los puede tener en codigo que se ejecute. El
   `roomOps 17` del script 0 de Loom es codigo muerto: ScummVM se pararia.
4. **`actorOps 7`, `cursorCommand 14` (v3) y `debug`:** ScummVM lee los operandos y no hace nada.
5. **`move_segafix`:** solo Monkey Sega CD.
6. **Arreglos `kEnh*`:** en ScummVM son opcionales (`enhancementEnabled`) y el interprete original no los tiene. El juego funciona
   igual que el original sin ellos. **Esto no vale para las protecciones** (`!_copyProtection`): esas van en el perfil del juego.
7. **`getRandomNr` con otro generador:** el script solo ve un numero aleatorio en el rango.

**No se justifican** (van a pendientes):
- D4 en Zak256: no hay datos. ScummVM, al no leer operando, desincronizaria si Zak tuviera el opcode con operando. Eso indica que no
  lo usa, pero no se ha comprobado.
- Todo lo que solo es de FM-Towns o PC-Engine: son juegos v3 de ScummVM. Quedan como pendiente de baja prioridad mientras no se
  decida darles soporte, porque necesitan otros conversores y audio de CD.

## 7. Pendientes, ordenados por riesgo

Memoria de hoy:
- residente: ~480 B (dato de la sesion que encargo la auditoria);
- overlay B: 1 B (`ovb_end = $1F00`, contando la tabla);
- overlay C: ~2.560 B (`ovc_end = $1600`);
- overlay D: ~250 B (`ovd_end = $1F05`).

Los costes son estimaciones de codigo Z80, sin medir.

| # | Riesgo | Que | Juegos | Coste y sitio |
|---|---|---|---|---|
| P1 | **CRITICO** | **D1: 0x25/65/A5/E5 = `drawObject`.** Corregir `scumm3dis.NAMES` (y el comentario de la linea 5) y regenerar las tablas (`gen_vmtables3.py`): la entrada pasa de `b_pickupObject` a `b_drawObject`. El modelo cambia solo | **Indy3 EGA (sala 69)** y todos | ~0 B (solo tablas). Prueba: arranque a la sala 69 y `scumm3dis stats` sin fallos |
| P2 | **CRITICO para no-Indy3** | Perfil de juego en el motor (`GAMEID` y plataforma), del que dependen P3-P5 | todos | ~4 B residente + campo en `games/*.cfg` y `pack_data3` |
| P3 | CRITICO (no-Indy3) | D2: `wait` con subopcodes 1-4 (actor en movimiento, mensaje, camara, frase: como `o5_wait`) | Loom, Zak256, Indy3 Mac | ~10 B residente (salto a C si no es Indy3) + ~70 B en C; modelo: `o_wait` por perfil |
| P4 | CRITICO (no-Indy3) | D3: `getActorX/Y` con palabra | Loom, Zak256, Indy3 Mac | B no tiene sitio: pasar las dos entradas a C (~40 B en C); `SPEC` por perfil |
| P5 | ALTO (no-Indy3) | D4: `waitForActor` como NOP sin operando | Loom, Zak256 | ~8 B en C |
| P6 | **ALTO (Indy3)** | `lights`: sala a oscuras, linterna (c == 1: tamano) y siluetas de actores. Portar `dark.asm` de v2 | Indy3 (salas 47, 60, 66 y 73), Loom (37 usos) | ~350 B residente (`dk_mask`, llamado desde `hr_put`) + ~250 B en C; siluetas: paleta de sprite (FPGA) |
| P7 | ALTO (Loom) | Paleta de actor dinamica (`actorOps 11`) | Loom (384 usos), Indy3 (48, hoy aproximado) | depende del hardware: paleta por sprite o rehacer la conversion por actor; ~150 B en D + herramienta |
| P8 | ALTO (Loom) | Verbos con imagen (`verbOps 1/22`, `drawVerb` con objeto) | Loom (65) | ~400-600 B (C + D) + conversion de las imagenes a HiRes |
| P9 | MEDIO | `oldRoomEffect` / `roomOps 10`: los efectos de cambio de sala de ScummVM (`gfx.cpp`, `transitionEffect`, `dissolveEffect`) | Indy3 (25), Loom (24) | ~250-400 B en C + llamada desde `startScene` |
| P10 | MEDIO | Fuentes: `cursorCommand 13` + `resourceRoutines 18` (los charsets del juego) | Indy3 (7: scripts 1, 83 y 118; salas 8 y 94), Loom | conversor de charsets + ~150 B (seleccion de fuente en `ui3`/`txtlayer`) |
| P11 | MEDIO | Temblor (`roomOps 5/6`) | Indy3 (scripts 80; salas 70 y 82), Loom (16) | ~40 B en C + ~20 B residente (desplazamiento por fotograma con el scroll de la FPGA) |
| P12 | MEDIO (Loom) | Cursor con imagen (`cursorCommand 10/11`) | Loom | ~100 B + sprite del cursor |
| P13 | MEDIO (Loom) | Guardar y cargar de Loom (cadena 9, sala 70), proteccion de la sala 69 (201 -> 205), `VAR(39) = 80` y `VAR_HEAPSPACE = 1400` | Loom | ~30 B en C + perfil |
| P14 | MEDIO (Loom) | Sonido de Loom (formatos v3 de AdLib/altavoz del PC) | Loom | herramienta (`sound3vgm.py`) + `snd3` |
| P15 | BAJO | `verbOps 20` (nombre desde una cadena) | ninguno medido | ~40 B en C |
| P16 | BAJO | `resourceRoutines 20` (`loadFlObject`) | ninguno medido | alto (objetos flotantes) |
| P17 | BAJO | IQ (`saveLoadVars`; `IQ.DAT`) | Indy3 | ~60 B en B/C (B no tiene sitio: a C) |
| P18 | BAJO | Revisar `input.cpp:436` (boton derecho = ESC en v3 salvo Loom) y `input.cpp:993` | Indy3, Zak256 | revision |
| P19 | BAJO (256 colores) | `roomOps 7/8/11/12/15/16`, `actorOps 17`, escala por caja | Zak256, Indy3 VGA y Towns | grande; antes, conversores `GF_OLD256` |
| P20 | BAJO (plataforma) | FM-Towns (`resourceRoutines` 32-37, CD, `oldRoomEffect a == 4`, verbos) y PC-Engine (`matrixOps`, `roomOps` sin parametros delante, `resourceRoutines`, paleta de 16 bits) | Towns, PCE | grande |

**Tambien hay un fallo del metodo:** el modelo y el Z80 salen de la misma `scumm3dis.NAMES/SPEC`, asi que el arnes no puede ver un
error de decodificacion frente a ScummVM (D1 paso todas las pruebas). Hace falta una comprobacion independiente:
- la tabla efectiva de `setupOpcodes` (`cmp.py`) contra `NAMES`;
- los formatos de operandos contra los `o5_`/`o4_`/`o3_` de ScummVM, para cada perfil.

## 8. Propuesta de fases

| Fase | Contenido | Pruebas (especificas, menos de 30 min) |
|---|---|---|
| **11a** | P1 (D1) + comprobacion de `NAMES` contra ScummVM en `test_vmmodel3.py` (`cmp.py`) | `scumm3dis stats` sin fallos; arranque a la sala 69 (`DBG_ROOM`) en arnes y placa |
| **11b** | P6 (`lights`: oscuridad, linterna y siluetas) | salas 47, 60, 66 y 73 de Indy3; `check_hr` |
| **11c** | P9 + P11 (efectos de sala y temblor) | scripts 1, 8, 10, 80, 83 y 90; salas 70 y 82 |
| **11d** | P10 (fuentes de Indy3) | scripts 1, 83 y 118; salas 8 y 94 |
| **11e** | P17 + P18 (IQ y entrada) | `mut_fase9` del IQ; boton derecho |
| **12a** (Loom, base) | P2 + P3 + P4 + P5 (perfil y las tres formas no-Indy3) + P13 | desensamblado completo de Loom; arranque del modelo con Loom |
| **12b** | conversores de Loom (salas, objetos, trajes y sonido: P14) y medidas (`sprbudget3`, `medir_recursos`) | las salas de Loom en `lfl3hr`/`costume3` |
| **12c** | P7 + P8 + P12 (paleta de actor, verbos con imagen y cursor) | la interfaz de notas de Loom |
| **13** (opcional) | P15, P16, P19 y P20 (256 colores, Towns y PCE) si se decide soportarlos | — |

Orden: 11a lo antes posible, porque es un fallo de Indy3 en una sala alcanzable. 11b-11e son el resto de Indy3. La 12 empieza
cuando el usuario decida soportar Loom. Lo grafico (seccion 9) amplia estas fases: ver 9.2.

## 9. Graficos (requisito del usuario: "no debe quedar ningun grafico sin implementar")

En lo grafico, que falte algo **no se justifica por juego**: todo lo que ScummVM dibuja para un juego v3 cuenta. Lo que no esta igual
va como pendiente, con su coste. Una "aproximacion por el hardware" tambien es un pendiente: se apunta que alternativa habria y
cuanto costaria.

En el SD81, lo que en ScummVM es dibujo en tiempo real va repartido en tres sitios:
- **conversion en el PC:** `scumm3res.py`, `lfl3hr.py`, `costume3.py`, `pack_data3.py` y `gen_font3.py`;
- **dibujo HiRes 8x1 de 16 colores:** `hr.asm`, `txtlayer.asm` y `ui3.asm`;
- **sprites de la FPGA:** `ovd_act.asm` y `mask_px.inc`.

Referencia: `gfx.cpp`, `costume.cpp`, `palette.cpp`, `cursor.cpp`, `charset.cpp`, `object.cpp` y `verbs.cpp`.

### 9.1 Estado de cada parte

| Parte (ScummVM) | Variantes v3 | SD81 | Estado |
|---|---|---|---|
| Fondo de la sala: `Gdi::drawStrip` -> `drawStripEGA` (`GF_16COLOR`) | Indy3 y Loom en EGA, Mac | `scumm3res.decode_strips` (el RLE de `drawStripEGA`) -> `lfl3hr.py` (franjas 8x1, EGA -> Chroma) | **PARCIAL**: el decodificador es igual; la pantalla tiene un choque de color de 2 colores por celda de 8x1 y una ventana de 256 de 320 px |
| Fondo de 256 colores: `decompressBitmap` (crudo, `unkDecode8-11` de Towns, `drawStripBasicH/V`, `drawStripComplex` con y sin transparencia) y el arreglo de paleta de Indy3 VGA (`_roomPalette[11/13]`) | Zak256, Indy3 VGA/Steam, Indy3/Loom Towns | — | **NO** |
| Fondo de PC-Engine: `GdiPCEngine` (teselas, `decodePCEngineGfx` y `decodeStrip`) | Loom PCE | — | **NO** |
| Imagen de objeto | v3 old bundle: una imagen por objeto (`getObjectImage`: `ptr += 0`, sin estados) | `lfl3hr.object_images` (una por objeto, como ScummVM) | OK en EGA (con el choque de color de arriba); 256 colores y PCE NO |
| Mascaras: `decodeMask`, `decompressMaskImg` (v3: `_numZBuffer = 2`, un solo zplane) | todas | `scumm3res.decode_mask`, `pack_data3.room_mask_blob`, `mo_fill` (las mascaras de objeto sustituyen a la de la sala, 10g-3) y `mask_px` por pixel | OK en EGA; zplane de 256 colores (desplazamiento +4) NO; mascaras de PCE NO |
| `drawObject` (cola de dibujo y mover el objeto a x, y) | todas | `ovc5` + `ov_zpush`/`HR_ZFL` | OK para 05/45/85/C5; **25/65/A5/E5 DECOD (P1)** |
| `drawBox` | todas | `txtlayer` (capa de 8 cajas + `ov_bake`) y `ovd_ui` (zona de verbos) | **PARCIAL**: choque de color en cajas parciales; colores de la zona de verbos a 3/4 de x |
| Trajes: `ClassicCostumeLoader` y `ClassicCostumeRenderer` (formato 0x58 con 1 color: `GF_OLD_BUNDLE`; espejo; comandos de miembro 0x79-0x7C) | Indy3 y Loom en EGA | `costume3.py`: posturas compuestas en el PC -> sprites de la FPGA | **PARCIAL**: posturas precalculadas (segunda pagina para las que no caben); paleta de actor estatica (P7); a 3/4 en las salas de `SMALL_ROOMS` |
| Trajes 0x58/0x59 con paleta de 16/32 colores (`GF_OLD256`); `byleRLEDecode_PCEngine` y `PCEngineCostumeRenderer` | Zak256, Indy3 VGA, Towns, PCE | — | **NO** |
| Escala de actores (`scaleTable`, `_scaleX/_scaleY`, escala por caja y por slot) | todas (las EGA no la piden) | — (solo el 3/4 fijo) | **NO** |
| Siluetas: `setPalette` con `LIGHTMODE_actor_use_colors` apagado (todo al 8, el 12 a 0) | todas | — | **NO** (P6) |
| Orden de los actores (por y) y numero de sprites | todas | `ovd_act` (63 sprites + extra) | PARCIAL (D6) |
| Paleta EGA (16) y `roomOps 2/4` (`_roomPalette` y `_shadowPalette`) | EGA | `hr_pal16` y `hr_pal_apply` | **PARCIAL**: en el SD81 `_roomPalette` remapea tambien los trajes (FASE3, "Paleta") |
| Paleta de 256 (`setPaletteFromPtr`/CLUT), ciclo de colores (`initCycl`, `cyclePalette`, `roomOps 16`), `palManipulate`/`palManipulateInit` (`roomOps 15`), `darkenPalette` (`roomOps 8/11`), `setShadowPalette` (`roomOps 12`) | 256 colores | — | **NO** |
| Paleta de Amiga, modos CGA y Hercules, Mac en blanco y negro (`mac_drawStripToScreen`), 16 bits de PCE | Amiga, Mac, PCE (CGA y Hercules son modos de ScummVM) | — | **NO** |
| Oscuridad y linterna: `isLightOn`, `drawFlashlight` y `clearFlashlight` | todas | `dark.asm` existe (de v2), pero no esta montado en v3 | **NO** (P6) |
| Temblor: `setShake` (`_shakeFrame`, `setShakePos`) | todas | — | **NO** (P11) |
| Transiciones: `fadeIn`/`fadeOut` con `transitionEffect` 1-6 (iris y barridos), `dissolveEffectSelector` (128), `dissolveEffect` (134, 135), `scrollEffect` (130-133) y 129 (sin efecto); los usan `oldRoomEffect` y `roomOps 10` | todas | corte seco | **NO** (P9) |
| Scroll horizontal (`moveCamera`, redibujo por franjas) | todas | scroll por hardware (`hr_frame`, hasta 8 px por fotograma) | **PARCIAL**: un salto largo de camara se ve como varios fotogramas de scroll |
| Pantalla principal de alto variable (`initScreens(a, b)`, `roomOps 3`) y salas de mas de 128 lineas | todas: Indy3 tiene salas de 144 a 200 lineas (8, 12, 20, 28, 41, 43...) | `ro_3` guarda `main_top`/`main_h`, pero `hr.asm` muestra **solo 128 lineas** (`hv_ytop` = 16 o 0: se recorta) | **PARCIAL / NO**: falta lo que sobra de 128 lineas y la pantalla completa de 200 |
| Ancho de 320 px | todas | ventana movil de 256 px (`pan_px`) | PARCIAL (hardware) |
| Fuentes: `CharsetRendererV3` (recurso CHAR: anchos variables, colores, varios juegos con `initCharset`, minusculas y acentos), `CharsetRendererTownsV3`, `CharsetRendererPCE` | todas | `gen_font3.py`: una fuente propia de 6 px con 46 glifos (espacio, cifras, mayusculas y 9 signos) | **NO** (P10): ni las fuentes del juego, ni minusculas, ni acentos (afecta a la version espanola), ni el cambio de fuente |
| Texto en pantalla: mensajes, `print` en x, y, centrado y color | todas | `ui3` (fila de arriba, color del actor) y `txtlayer` (texto suelto) | PARCIAL: posicion por celdas; la zona de verbos va en blanco |
| Verbos de texto (`drawVerb`: color, hicolor, dimcolor, bkcolor y centrado) | todas | `ui3`/`hrui` | PARCIAL: fuente propia; colores sin revisar uno a uno |
| Verbos con imagen: `verbOps 1/22` -> `setVerbObject` y `drawVerbBitmap` | Loom (65 usos) | se descarta | **NO** (P8) |
| Inventario (lo pintan los scripts con verbos) | todas | `ui3` (flechas propias) | PARCIAL (como los verbos) |
| Cursores: `setBuiltinCursor` (4 formas de `_cursorImages`, punto caliente, colores animados con `animateCursor`), `redefineBuiltinCursorFromChar` (`cursorCommand 10`), `redefineBuiltinCursorHotspot` (11), cursor de Mac, de Towns y de PCE | todas | un cursor fijo (sprite 63) | **NO** (P12) |
| Capa doble de FM-Towns (`towns_drawStripToScreen`, capa de texto) y "trim to 200" | Towns | — | **NO** |

### 9.2 Lo grafico que falta, con su coste

Los costes son estimaciones sin medir. La memoria libre de hoy es la de la seccion 7. Las tareas que solo cambian conversores en el
PC no gastan bytes del Z80, pero si espacio de la SD.

| # | Que | Variantes | Coste y sitio |
|---|---|---|---|
| G1 | **Salas de mas de 128 lineas y pantalla completa** (`initScreens` de verdad): usar las 192 lineas con la disposicion que pida `roomOps 3`; en salas de 200, scroll vertical por hardware (ya existe en la FPGA) o compresion de lineas | Indy3 EGA (salas 8, 12, 20, 28, 41, 43...) y todas | ~250 B residente (`hr.asm`: alto variable, desplazamiento vertical) + reajuste de `ui3`/`txtlayer`; sin cambios en el `.GFX` (ya trae el alto entero) |
| G2 | Oscuridad, linterna y siluetas (= P6) | todas | ~350 B residente + ~250 B en C; siluetas: paleta de sprite en la FPGA o una segunda version de los sprites |
| G3 | Transiciones de `fadeIn`/`fadeOut` (iris, 4 barridos, disolvencia y 4 scrolls; = P9) | todas | ~500-700 B en C (por columnas y lineas sobre el HiRes; disolvencia por celdas; los scrolls con el hardware) + llamada desde `startScene` |
| G4 | Temblor (= P11) | todas | ~60 B (C + residente), con el desplazamiento de la FPGA |
| G5 | Fuentes del juego (`CharsetRendererV3`: recursos CHAR, anchos variables, minusculas, acentos y cambio de fuente; = P10) | todas (y la espanola) | conversor de los CHAR a glifos de 8x1 + ~250 B (dibujo de ancho variable en `ui3`/`txtlayer`) + ~1-2 KB de glifos por fuente en una pagina fria |
| G6 | Cursores (4 formas, punto caliente, colores animados y cursor desde un caracter; = P12) | todas | ~150 B en C + formas del sprite 63 |
| G7 | Verbos con imagen (= P8) | Loom | ~400-600 B (C + D) + conversion de las imagenes a HiRes |
| G8 | Paleta de actor dinamica (= P7) | todas | paleta por sprite en la FPGA (si la hay) o una version de los sprites por paleta; ~150 B en D |
| G9 | Escala de actores (`scaleTable`, por caja y por slot; `roomOps 7`, `actorOps 17`) | 256 colores (y lo que la pidan los datos) | sprites a varias escalas en la conversion (SD) + ~200 B en D; o escalado por la FPGA |
| G10 | `drawBox` y texto sin choque de color y sin limite de 8 cajas; colores de la zona de verbos | todas | ~150 B (`txtlayer`); el choque de color es del HiRes 8x1 (ver G13) |
| G11 | `_roomPalette` sin tocar los trajes (que los sprites tengan su propia paleta) | EGA | FPGA (paleta aparte para sprites) + ~30 B en `hr_pal_apply` |
| G12 | Scroll de camara exacto (saltos en un fotograma) | todas | ~80 B residente (redibujo completo si el salto pasa de N columnas) |
| G13 | Sin choque de color y con los 320 px: otro modo de video (el modo 160w de 16 colores que usa AGI, o un HiRes con mas colores por celda) | todas | grande: otro formato de `.GFX` y otro dibujo; decision de diseno |
| G14 | Graficos de 256 colores: decodificadores de `decompressBitmap` (crudo, `unkDecode8-11`, BasicH/V, Complex), zplanes de `GF_OLD256`, trajes con paleta, CLUT, ciclo de colores, `palManipulate`, `darkenPalette` y `setShadowPalette` | Zak256, Indy3 VGA y Towns | conversores en el PC (0 B Z80) + ~600 B en C para paleta, ciclo y oscurecer; reduccion de 256 colores a lo que de el modo de video (G13) |
| G15 | PC-Engine: teselas, mascaras, trajes y paleta de 16 bits | Loom PCE | conversor en el PC + lo de G14 |
| G16 | FM-Towns: capa doble de texto, "trim to 200" y efectos propios (`oldRoomEffect a == 4`, `roomOps 10 a == 8`) | Towns | ~200 B en C + conversor |
| G17 | Modos de plataforma: paleta de Amiga, Mac en blanco y negro y CGA/Hercules | Amiga, Mac | conversor (otra tabla de colores; 0 B Z80) |

**Orden propuesto (anadido a la seccion 8):**
- **11b** se amplia con G2.
- **11c** con G3 y G4.
- **11d** con G5.
- Nueva **11f**: G1, G6, G10, G11 y G12.
- G7 y G8 van en la **12c** (Loom).
- G9 y G13-G17 van en la **13**, que deja de ser opcional para lo grafico: hace falta una decision de diseno sobre el modo de video (G13) antes de los graficos de 256 colores.

**Memoria:** solo con G1-G6 (lo grafico de Indy3) harian falta ~600 B residentes, y quedan ~480. Antes de la 11b hay que liberar
residente: pasar a C cosas que no se usan en cada fotograma, o abrir un overlay E (otra pagina de la cache de datos).
