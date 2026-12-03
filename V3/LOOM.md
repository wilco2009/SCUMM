# Loom EGA (SCUMM v3) con el motor v3

Estado del 2026-12-01. Datos del juego en `V3\Loom` (ignorada por git, como los de Indy3). Referencia: ScummVM
(`C:\ClaudeCode\scummvm_src\engines\scumm`), clase `ScummEngine_v3old`, igual que Indy3 EGA.

## 1. Hecho

### Compilacion por juego

| | Indy3 (por omision) | Loom |
|---|---|---|
| `build_scumm.sh` | `build_scumm.sh` o `build_scumm.sh indy3` -> `test/prog/` | `build_scumm.sh loom` -> `test/prog_loom/` (`--equ LOOM=1`) |
| `compila_scumm.bat` | `compila_scumm.bat [indy3] [nocopia \| X:\]` | `compila_scumm.bat loom [nocopia \| X:\]` |
| datos | `V3\Indy Last Crusade` | `V3\Loom` |
| perfil | `games\indy3.cfg` | `games\loom.cfg` (id 2) |
| conversiones | `V3\preview_hr` | `V3\preview_loom_hr` |
| en la SD | `SCUMM\V3\SCUMM.BIN`, `SCUMM\V3\INDY3\INDY3.B81`, `INDY3\DATA\...` | `SCUMM\V3\LOOM\SCUMM.BIN`, `LOOM\LOOM.B81`, `LOOM\DATA\...` |

- **El programa de Loom es suyo** y va en la carpeta del juego: `LOOM.B81` carga `SCUMM.BIN` de la carpeta actual. Hace falta
  porque el residente tiene 3 bytes libres y los overlays C y D, 10 y 1. No cabe un motor comun que decida el juego al arrancar sin
  tocar el de Indy3. Con un programa por juego, el codigo de Loom va en `IF DEFINED LOOM` (pasmo; `IFDEF` no funciona) y puede
  ocupar el sitio del codigo que solo usa Indy3.
- `compila_scumm.bat` ya no borra todo `SDOUT`: solo la carpeta del juego que monta (y, con Indy3, `SCUMM.BIN` de V3).
- **Indy3 sale igual byte a byte**: `SCUMM.BIN`, `OVLB/C/D.BIN` y `DATA.BIN` comparados con los de antes del cambio.

### Herramientas (`V3\TOOLS`)

- `scumm3res.Index` detecta el juego por el indice (Indy3: 129 trajes y 84 sonidos; Loom: 200 y 80). Tambien se puede fijar con
  `SCUMM3_GAME=indy3|loom`. Al leer el indice avisa a `scumm3dis.set_game` y a `pack_data3.set_game`.
- `scumm3dis`: las tres lecturas que cambian fuera de Indy3 (`o5_wait` con subopcode, `getActorX/Y` con palabra y `o3_waitForActor`
  sin operando, que en Loom es un NOP). Con ellas, `scumm3dis.py ..\Loom spec` lee **25.340 instrucciones con 0 distintas**. El unico
  fallo es un `roomOps 17` del script 0, que tambien da `error()` en ScummVM: es codigo muerto. Indy3: 20.282 y 0 distintas.
- `gen_vmtables3.py` genera las tablas de los dos juegos y, si alguna sale distinta, la escribe con `IF DEFINED LOOM`. Hoy salen
  iguales, porque esos tres manejadores leen sus operandos ellos mismos: la diferencia ira en su codigo.
- `vmmodel3` (el modelo): `wait` con sus 4 subopcodes, `getActorX/Y`, `waitForActor` y el salto de la proteccion (`o5_startScript`:
  en Loom DOS, en la sala 69 y sin `copy_protection`, el script 201 pasa a ser el 205). El arranque llega a la sala 69, el menu de
  nivel (STANDARD / PRACTICE / EXPERT), que espera un clic sobre un objeto de clase 24 (script local 200).
- `pack_data3`: numero de trajes por juego (Loom: 171, porque llega al 170) y `SMALL_ROOMS` por juego (Loom: vacia, sin medir).
  `DATA.BIN` de Loom: **949.248 B** (152 paginas; trajes 61 %; ninguna sala supera el blob de 2.048 B). `check` correcto.
- `costume3`: en 4 trajes de Loom (19, 73, 78 y 110), con los fotogramas que fijan los `actorOps` el blob principal no cabia ni con lo
  minimo. Ahora esos fotogramas pasan al extra; en Indy3 este caso no se da.

### Conversiones de Loom (`V3\preview_loom_hr`)

```
python -I lfl3hr.py ..\Loom all -o ..\preview_loom_hr --png 1,2,3        (76 salas, 0 con problemas; ~1 min)
python -I costume3.py ..\Loom frames > ..\preview_loom_hr\frames.txt
python -I costume3.py ..\Loom convert -o ..\preview_loom_hr              (159 trajes)
python -I sound3vgm.py ..\Loom ..\preview_loom_hr\snd                     (31 sonidos; ~8 min)
```

Pendiente de las conversiones:
- **Trajes 147 y 148: NO CABEN** (ni el principal: mas de 256 celdas). Ademas, 66, 89, 91, 136 y 173 no son trajes validos (formato
  00/01/3C), y ScummVM tambien daria error con ellos.
- **Sonido**: Loom solo trae bloque PCjr en los sonidos 1-32 (las 8 notas de la rueca son el 1-8; 25-32 son musica). Los 33-64 solo tienen
  AdLib/Roland, asi que, como en ScummVM con PCjr, no suenan. El sonido 11 dura 2.278 s en bucle (76.802 cambios) y el 56 da error al
  convertirlo. Falta revisarlos.
- Todas las salas miden 144 lineas (Indy3 iba de 128 a 200).

## 2. Lo propio de Loom en ScummVM (v3 EGA DOS)

Sin los `enhancementEnabled(kEnh...)`, que son mejoras de ScummVM y no del original (como en Indy3), ni las ramas de Mac, FM-Towns o PC-Engine.

| # | Que | ScummVM | En el motor |
|---|---|---|---|
| L1 | `wait` con subopcode: 1 actor, 2 mensaje, 3 camara, 4 frase | `script_v5.cpp:3272` | modelo hecho; Z80 no (`h3_wait`, residente) |
| L2 | `getActorX/Y` leen una palabra | `script_v5.cpp:1347` | modelo hecho; Z80 no (`b_getActorX`, B) |
| L3 | `waitForActor` es un NOP sin operando | `script_v3.cpp:51` | modelo hecho; Z80 no (`b_waitForActor`, C) |
| L4 | proteccion: sala 69, script 201 -> 205 | `script_v5.cpp:2960` | modelo hecho; Z80 no (`h3_startScript`; sustituye a la de la sala 92) |
| L5 | `VAR(39) = 80` (numero de sonidos), `VAR_HEAPSPACE = 1400`, `VAR_SOUNDCARD` | `vars.cpp:793-905` | no |
| L6 | **pantalla**: `SetScreen(0,144)`: la sala ocupa 0-143 y la zona de verbos 144-199 (56 lineas) | script 1 | no (D3 de Indy3: 16 + 128 + 48) |
| L7 | **la rueca: verbos con imagen** (`verbOps 1` = `SO_VERB_IMAGE`): 52 verbos `New()` en el script local 211 de la sala 1 (objetos 100-...), y el script 18 los coloca en y = 144 o 152 segun el nivel (Var[123]) | `verbs.cpp` (`setVerbObject`, `drawVerbBitmap`) | no (hoy `verbOps 1` se descarta) |
| L8 | **cursor con imagen**: `SetCursorImg(1,1)` = el caracter 1 del juego de caracteres 0, con su punto caliente | `cursor.cpp:870` y `:926` | no |
| L9 | color del texto: bit 0x40 = contorno, 0x80 = sombra, color & 0x0F | `charset.cpp:890` | no |
| L10 | paleta del actor (384 `actorOps 11`); Bobbin (actor 1): `_palette[8] ^= 8` si vale 0 | `actor.cpp:4739` | la paleta por actor ya existe (10n); falta lo de Bobbin |
| L11 | `lights` / siluetas: 35 usos | `gfx.cpp` | Indy3 ya tiene la linterna (10o); falta comprobarlo en Loom |
| L12 | el boton derecho **no** es ESC en Loom | `input.cpp:436` | no |
| L13 | guardar y cargar: sala de guardar 70, nombres desde la cadena 9 (`STRINGID_SAVENAME1_LOOM`); tras cargar, `VAR(66) = 1` y `VAR_VERB_SCRIPT` = Local[2] | `script_v4.cpp:466`, `input.cpp:999`, `scumm.cpp:3718`, `scumm.cpp:4028` | no (es la de Indy3: sala 14 y cadena 10) |
| L14 | sala 70: delta = 3 en el bucle | `scumm.cpp:2908` | no |

## 3. Memoria: el problema

| | Libre hoy (Indy3) | Lo que solo usa Indy3 (candidato a salir en el montaje de Loom) |
|---|---|---|
| Residente (`$4200-$7FFD`) | 3 B | `ui3.asm` 1.771 B (verbos de texto, frase, inventario con flechas), `protection_hook` (~35 B), parte de `txtlayer.asm` (libros G1) |
| Overlay B | ~200 B (codigo hasta `$1D32`) | poco |
| Overlay C | ~10 B | parte de `ovc9.asm` (dialogo F5 de Indy3), `ovcgf.asm` (disposicion D3) |
| Overlay D | 1 B | `ovd_ui.asm` 417 B (interfaz de Indy3) |
| Tablas frias (`TABPG`) | 218 B | Loom necesita 171 trajes: COSTDIR + COSTDIR2 pasan de 7.974 a 8.226 B (**34 B mas que la pagina**) |

Lo que Loom necesita de nuevo (estimado): verbos con imagen y su dibujo (L7, ~0,6-1 KB de codigo + las imagenes en un fichero
`VERBS.GFX` sacado de los objetos de la sala 1 al convertir), cursor de caracter (L8, ~150 B), texto con contorno (L9, ~200 B), pantalla
144 + 48 (L6), L1-L5 y L12-L14 (~300 B). Total: **unos 2-3 KB**.

### Opciones

- **A. Solo el programa propio de Loom (recomendada para empezar).** En `IF DEFINED LOOM` se quita lo que solo usa Indy3 (`ui3.asm` y
  `ovd_ui.asm`: ~2,2 KB, mas la proteccion de la sala 92) y en su sitio va la interfaz de Loom. Indy3 no cambia nada. Contra: lo comun
  que ya no quepa (L1-L5) tiene que salir de lo que se quite.
- **B. Un overlay E** en otra pagina fisica: la cache de datos pasa de 42 a 41 paginas (las dos partidas, o solo Loom con
  `IF DEFINED LOOM`). Da 8 KB y no hay que apretar, pero cuesta una pagina de cache. Con Loom (949 KB de datos) eso se notaria algo mas
  al cambiar de sala.
- **C. Tablas frias:** para los 34 B de COSTDIR de Loom, o se mueve COSTDIR2 a `CLS_PG` (hay sitio tras `NM_OFF`) o, solo en Loom,
  se acorta ROOMDIR a 88 salas (Loom no pasa de la 87: libera 384 B).

**Pantalla (L6):** la sala de Loom mide 144 lineas y la zona de la rueca 56. En 192 lineas caben la sala entera y 48 de las 56 de abajo
(se pierden 8). La otra forma es la de Indy3 (16 de mensajes + 128 de sala), que pierde 16 lineas de cada sala. Recomiendo la primera,
porque Loom escribe sus textos abajo (`print` en y = 152) y la rueca empieza en y = 144 o 152.

## 4. Siguiente (propuesta de fases)

1. **L-a**: Z80 de L1-L5 (con el sitio que deje la opcion elegida), tablas frias (opcion C) y `VERBS.GFX`. Arnes: arranque hasta el
   menu de la sala 69, y con clics hasta la introduccion (`build_boot.sh` con el juego como parametro).
2. **L-b**: pantalla 144 + 48, verbos con imagen (la rueca) y cursor. `check_hr.py` contra el modelo.
3. **L-c**: texto (L9), paletas (L10), siluetas (L11), guardar (L13), y medir `SMALL_ROOMS` con `sprbudget3.py`.
4. **L-d**: sonido (revisar 11 y 56) y trajes 147/148.

## 5. Arnes

Sin hacer: el arnes del Z80 (`test/build_boot.sh`, `test_scumm.cpp`) sigue fijo a Indy3. El modelo arranca Loom hasta la sala 69
(`python -I vmmodel3.py ..\Loom boot 300`). Para seguir hace falta un clic en uno de los niveles (los objetos 876-878 de la sala 69, de 80x16, en x = 120).
