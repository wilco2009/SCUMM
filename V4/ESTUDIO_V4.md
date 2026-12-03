# Estudio: Monkey Island 1 EGA (SCUMM v4) con el motor de V3

Fecha: 2026-12-01. Juego: `V4\Monkey Island` (ingles; `V4\Monkey Spanish` queda para despues). Las dos carpetas estan en `.gitignore`.
Referencia: ScummVM (`C:\ClaudeCode\scummvm_src\engines\scumm`). Medidas: `V4\TOOLS\scumm4res.py` (lector nuevo) y `V4\medidas_monkey.md`.

## 1. Version

- `000.LFL` en ingles: md5 `1d05cd18...` = **monkey EGA, DOS, ingles** (`scumm-md5.h:124`). El espanol (`910e31cf...`) tambien es EGA.
- `detection_tables.h:200`: `GID_MONKEY_EGA`, **version 4**, `GF_16COLOR`. `ScummEngine_v4` anade `GF_SMALL_HEADER` (`scumm.cpp:600`).
- Sonido: `MDT_PCSPK | MDT_PCJR | ...`. Con PCjr, ScummVM usa `Player_V2` en v3 y v4 (`scumm.cpp:2550`): **el mismo reproductor que Indy3**.

## 2. Que cambia respecto a Indy3 (v3)

### Contenedor de datos (lo mas grande)

| | Indy3 (v3old) | Monkey (v4) |
|---|---|---|
| indice | `00.LFL` cifrado XOR 0xFF, tablas fijas | `000.LFL` **sin cifrar**, bloques `RN 0R 0S 0N 0C 0O` (`resource_v4.cpp`) |
| salas | un `nn.LFL` por sala, XOR 0xFF | `DISKnn.LEC` (5 discos), XOR 0x69: `LE` > `FO` (tabla de salas) + un `LF` por sala con el `RO` y detras los scripts, trajes y sonidos de ese disco |
| dentro de la sala | cabecera de 29 bytes con desplazamientos | bloques `HD BX SA BM OI NL SL OC EX EN LC LS` |
| cajas | 18 bytes (`SIZEOF_BOX_V3`) | **20 bytes** (`SIZEOF_BOX`: + escala) |
| fuentes | -- | `901-904.LFL` |

El contenido es el mismo (imagen en franjas EGA, mascara, objetos, codigo), en otro envoltorio. **Propuesta:** `scumm4res.py` con la misma interfaz que `scumm3res` (`Index`, `Room`, `resource`). Asi, `lfl3hr`, `costume3`, `pack_data3`, `sound3vgm`, `scumm3dis` y el modelo sirven para los dos juegos sin duplicarlos. El formato de `DATA.BIN` y del `.GFX` no tiene por que cambiar.

### Opcodes (`script_v4.cpp`, `script_v5.cpp`)

La tabla de v3 es la de v5 con los cambios de v4 y de v3. Para v4 se quitan los de v3:
- `0x30/0xB0`: `matrixOps` (v5) en vez de `setBoxFlags`;
- `0x3B/0xBB` y `0x4C`: no existen (en v3 eran `waitForActor` y `waitForSentence`).

Ademas, lo que en `script_v5.cpp` depende de la version:
- `roomOps`: los parametros van **detras** del subopcode (en v3, delante);
- `print` 6 (`SO_LEFT`): sin parametro (en v3 leia la altura);
- `cursorCommand` 14: no lee nada en v4;
- `actorOps` 17 (escala): un parametro en v4;
- `wait` con subopcode y `getActorX/Y` con palabra (como Loom: solo Indy3 es distinto; ya esta en las herramientas);
- `walkActorTo` sin `adjustXYToBeInBox` (solo v3 lo hace);
- `verbOps`: color de resalte 0 por omision (v3: 14);
- `cursorCommand`: v4 copia el estado a `VAR_CURSORSTATE` y `VAR_USERPUT`;
- `print`: v3 guarda los valores por omision, v4 no;
- `resourceRoutines 4` (cargar sala): el mapeo de `resid > 0x7F` es solo de v3.

Los scripts globales de Monkey (13.422 instrucciones) no usan ni `0x30` ni `0x3B` ni `0x4C`. Falta medirlo con los locales y los de objeto, con el desensamblador ya adaptado.

### Pantalla e interfaz

- `SetScreen(0,144)`: **sala de 144 lineas arriba y 56 de interfaz abajo** (Indy3: 16 de mensajes + 128 de sala). De 83 salas, 64 miden 144 lineas y 17 miden 200 (primeros planos, mapa, titulos). Hay dos sin imagen, `fighting` y `roland`.
- La interfaz son **verbos de texto colocados por el script**, como en Indy3:
  - la frase es el verbo 100, que el script compone con `getVerb`/`getName`;
  - 12 verbos en 4 filas (y = 153..180) y 3 columnas;
  - el inventario son los verbos 101-106, con flechas 107/108;
  - las respuestas de los dialogos son los verbos 120-128 (y = 145..190, filas de 9 lineas).
  
  `ui3.asm` ya hace esto para Indy3.
- **Posiciones reales de la interfaz** (scripts globales, coordenadas de 320 x 200):

  | Que | x | y | Fila de 8 (y / 8) |
  |---|---|---|---|
  | frase (verbo 100, centrada) | 160 | 144 | 18 |
  | verbos, 3 columnas | 2, 48, 100 | 153, 162, 171, 180 | 19, 20, 21, 22 |
  | flechas del inventario (3 filas de 2 caracteres cada una) | 149 | 153 y 176 | 19-21 y 22-24 |
  | inventario: 6 objetos en una columna (Var[119..131]) | 176 | 152, 160, ..., 192 | 19-24 |
  | respuestas de un dialogo (verbos 120-128) | 0 o 16 | 145, 154, ..., 190 | 18-23 |

  Con `fila = y / 8` no hay dos cosas en la misma fila: la pantalla de Monkey son **25 filas de texto de 8 lineas**, 18 de sala y 7 de
  interfaz. En 192 lineas caben 24: **sobra una fila**.

## 2b. Texto y reparto de la pantalla (para decidir)

**Lo que hay hoy en Indy3.** La interfaz y los mensajes ya son de 6 pixeles en 42 columnas (`UI_COLS = 42`, `ui3.asm`), y el texto
encima de la sala tambien (`txtlayer.asm`). Lo que falta:
1. **Solo hay 46 glifos:** mayusculas, cifras y `/ : . , ? - " ! '`. `font_tiles.bin` sale de `COMMON/font6.bin`, que tiene los 96
   de ASCII. Pasar a los 96 cuesta unos 400 B, pero son datos y pueden ir por encima de `$8000`.
2. **Los mensajes se cortan:** una pagina de `displayDialog` puede tener hasta 96 caracteres (`PGBUF`) y la franja de arriba tiene 2
   filas de 42 (84). Con el corte por palabras, lo que no cabe en la segunda fila se pierde (`ut_put`).

**Monkey: que hacer con la fila que sobra (25 filas en 24). Decidido (2026-12-01): V1, pantalla virtual de 25 filas** (y de 320 px de ancho: la ventana de 256 x 192 se mueve en los dos sentidos).
- **V1. Pantalla virtual de 25 filas con el scroll vertical fino de la FPGA.** El registro 8 mueve hasta 8 lineas y la fila 25 trae
  las de abajo, que es justo lo que sobra. Normalmente se ve la interfaz entera y se pierden las 8 lineas de arriba de la sala; si el
  cursor (o un texto) llega arriba, la pantalla baja 8 lineas, sin redibujar, y deja fuera la ultima fila del inventario. Todo lo de
  Monkey queda a su altura (`fila = y / 8`). Hay que mover `HR_DIRTY` y `HR_RECTS` (estan en el bufer de abajo del scroll) y comprobar
  el vertical en la placa con sprites. Coste estimado (`ESTUDIO_G1.md`, opcion B): +80 a +120 B de residente.
- **V2. Fija: se pierde la fila de arriba de la sala** (8 lineas de cielo o techo, normalmente). Es lo mas sencillo: Indy3 pierde 16.
- **V3. Fija: se pierde la sexta fila del inventario.** No sigue a ScummVM: el script pasa paginas de 6 objetos y el sexto no se veria.

**Columnas.** 42 de 6 px = 252 px para los 320 de Monkey. La fuente original es proporcional (~6 px por letra en una pantalla de
320) y aqui cada letra ocupa una columna, asi que en proporcion el texto ocupa un 25 % mas. Si las columnas fueran x / 8, "Turn off"
(columna 12, 8 letras) llegaria hasta la 19 y pisaria las flechas (columna 18). Hace falta una tabla en el perfil del juego, como la de
Indy3, por ejemplo:
verbos en las columnas 0, 6 y 14; flechas en la 22-23; inventario de la 24 a la 41 (18 letras; los nombres mas largos se cortan, como en
el original, que los corta en el borde de la pantalla). La frase y las respuestas de los dialogos usan las 42 columnas.

**Decidido (2026-12-01): franja negra.** El texto sobre la sala va en celdas con papel negro y tinta del color del texto, en el
rectangulo del texto (redondeado a 8 px). Maquetas en `V4/preview_maquetas`. Lo que hace hoy Indy3 (cambiar la tinta de la celda y
dejar el papel) no vale sobre una imagen: el texto se mezcla con el dibujo.

**Fuente proporcional (medido en Indy3: 768 paginas de mensaje, corte por palabras, en 256 px):**

| Fuente | Paginas de mas de 2 lineas |
|---|---|
| la de hoy: 6 px fijos (42 columnas) | 30 |
| la del juego (`99.LFL`, proporcional; media de 6 px en minusculas) | 18 |
| `font6` recortada (ancho de cada glifo + 1; media de 5,6 px) | 16 |
| original en 320 px | 0 (los autores ya meten los saltos de linea) |

Una fuente propia mas estrecha (media de ~4,5-5 px) se acercaria a 0. El coste esta en `ui3.asm`/`txtlayer.asm`, que hoy trabajan con
una rejilla de celdas de 6 px (`UIVB`, grupos de 4 letras), no en el dibujo de las letras (~150 B de codigo + 96 B de anchos + 768 B
de glifos, que pueden ir por encima de `$8000`). Para Monkey se haria desde el principio (M3); en Indy3 habria que rehacer esa parte con
el residente lleno.

**Decidido (2026-12-01, propuesta del usuario): texto e interfaz en una pantalla virtual de 320 px que se desplaza con la sala. Primero en Monkey; despues se lleva a Indy3.** La interfaz y
los mensajes se componen en coordenadas de SCUMM (320 px), con la fuente proporcional del propio juego, y se ven por la misma ventana
de 256 px que la sala. Cuando la ventana movil (`pan_update`, 0 o 64 px) se corre, se corren tambien. Asi la disposicion es la del
original (sin tabla de columnas en el perfil) y no se corta texto, solo queda fuera de la ventana. Medido en Indy3 con su fuente
(`99.LFL`) y el corte original a 320 px: de 810 lineas de mensaje, **84 miden mas de 256 px** (31 mas de 288; la mayor, 318). Para
esas haria falta correr la ventana hacia el mensaje al mostrarlo. Coste: un bufer de 320 px para las filas de texto (40 bytes por
linea) del que la ventana copia lo visible, o repintar esas filas al correrse; la capa de texto sobre la sala ya guarda x de la sala.

**Texto sobre la sala.** Monkey pone los textos de los personajes encima de quien habla, en varias lineas centradas. La sala se ve
por una ventana de 256 px, asi que una linea de hasta 42 letras cabe; el corte por palabras pasa a ser de 42 columnas y las lineas que
hagan falta (no 2). Choque de color en las celdas 8 x 1: la capa de texto ya lo resuelve en Indy3 para los `print` sueltos.

### Otros

- **Escala de actores:** 31 `actorOps Scale` y bloques `SA` con datos en muchas salas. El motor no escala (D6) e Indy3 usa salas a 3/4 fijas (`SMALL_ROOMS`). **Se implementa como en ScummVM** (regla del usuario: si el motor lo tiene y el juego lo usa, se hace).
- Paleta: 51 `SetPalColor` y 42 `Palette` (paletas de sala y de actor). La paleta de sala y de actor ya existe (10n).
- 46 `InitCharset`: Monkey cambia de fuente (titulos, creditos). Usaremos la nuestra de 6 px, como en Indy3, salvo que se decida otra cosa.
- 1 `lights` y escenas especiales: la pelea de insultos (`fighting`, `melee`), el mapa (63) y la navegacion (`cu-naviga`).

## 3. Tamanos (ingles)

| | Monkey EGA | Indy3 EGA |
|---|---|---|
| salas | 83 (anchas hasta 1.008 px: el muelle) | 88 |
| imagen de las salas (`BM`) | 1,14 MB | -- |
| imagenes de objeto (`OI`) | 302 KB | -- |
| scripts globales | 170, 123 KB (mayor 16.180 B) | 130 |
| scripts locales (`LS`) | 149 KB | -- |
| trajes | 115, 708 KB (mayor 20.819 B) | 100 |
| sonidos | 109, 260 KB: **89 con bloque WA (PCjr/altavoz)**; 19 son musica Roland (disco 9) | 73 |
| objetos globales | 1.000 | 1.000 |

- El script mayor (16.180 B) necesita **3 paginas** de las de `BIGDIR` (Indy3: 2, el script 95). Ya hay hasta 4 entradas.
- `DATA.BIN` saldra de ~1,1 MB y se lee por demanda, asi que no es problema.
- El motor de v4 tendra 800 variables, 4.096 bits y 200 objetos locales (`readMAXS`), como el de v3.

## 4. Plan propuesto

1. **M1. Lector y conversiones.** `scumm4res.py` con la interfaz de `scumm3res`, y las herramientas de V3 que aceptan v4 (salas, trajes, sonidos y `DATA.BIN`). Hace falta `pack_data3` con cajas de 20 bytes y 3 paginas de `BIGDIR`. Montaje `compila_scumm.bat monkey` (carpeta `SCUMM\V4\MONKEY`) con su programa propio (`--equ V4=1`).
2. **M2. Opcodes y modelo.** El desensamblador en v4 (comprobado contra `descumm -4` en todos los scripts) y el modelo con las diferencias de arriba. Despues, el arranque en el modelo hasta la primera sala.
3. **M3. Z80.** Lo mismo en el motor, en `IF DEFINED V4`. Pantalla de 144 + 48, interfaz de `ui3.asm` con las filas de Monkey y textos sobre la sala.
4. **M4.** Escala (a decidir), paletas, guardar/cargar, el mapa y la pelea de insultos. Sonido y pruebas en el arnes.

Hay que decidir antes de M3:
- la pantalla (propuesta: 144 + 48);
- que hacer con la escala.

Lo de Loom (`V3\LOOM.md`) se queda parado. La compilacion por juego y las herramientas que detectan el juego sirven igual para Monkey.

## 5. M1 (en curso, 2026-12-01)

- **Lector**: `V4/TOOLS/scumm4res.py` (indice, discos `.LEC`, bloques) y `V4/TOOLS/scumm4v3.py` (`V3View`): **cada sala se sintetiza como un
  NN.LFL de v3** (cabecera de 29 bytes, cajas de 18 bytes y matriz, imagen, OBIM, OBCD con los desplazamientos -2, EXCD, ENCD y locales),
  los scripts y sonidos como recursos de v3, y los trajes tal cual (`costume3.Costume4`: paleta de 16 colores y base con la cabecera de
  6 bytes). `scumm3res.Index(carpeta)` devuelve la vista de v4 sola si la carpeta tiene `000.LFL` y `.LEC`: el modelo, `pack_data3`,
  `lfl3hr`, `costume3` y `sound3vgm` sirven sin duplicarse. Lo que v3 no tiene va en `V3View.extra[sala]`: escala de cada caja, bloque
  `SA` y numero de planos de mascara.
- Dos salas sin imagen (`fighting` 88 y `roland` 94) no salen. Algunas imagenes acaban justo despues de la SMAP (sala 96...): el plano de
  mascara se completa con ceros (franjas sin mascara).
- **Comprobado:** `scumm3res.py check` 81 salas, 0 problemas; `scumm3dis.py spec` **40.109 instrucciones, 0 distintas**, 0 fallos;
  contra `descumm -4`: 1.173 scripts iguales y 8 distintos, todos en un `print` con `SO_LEFT` (descumm le da el parametro de v3; ScummVM
  en v4 no lo lee: los bytes `06 | 00 0500 0500 | 0F "Meanwhile"` lo confirman).
- `scumm3dis` en v4: `roomOps` con los parametros detras, `print` 6 sin parametro, `cursorCommand` 14 sin parametros, `actorOps` 17 con
  uno, `matrixOps` en 0x30/0xB0 y 0x3B/0xBB/0x4C invalidos (`err_badop` en el Z80).
- **Salas**: `lfl3hr.py "../../V4/Monkey Island" all -o ../../V4/preview_hr --png all`: 81 `.GFX` y 81 PNG.
- Montaje: `build_scumm.sh monkey` (`test/prog_monkey`, `--equ V4=1`) y `compila_scumm.bat monkey` (salida en `V4\SDOUT\SCUMM\V4\MONKEY`,
  programa propio y `LOCAL.B81`, que tambien usa Loom). Perfil `V4\games\monkey.cfg` (id 3).
- La proteccion anticopia de Monkey EGA (Dial-A-Pirate, sala 90) va como en el original: ScummVM no la salta en esta version.
- Pendiente para M3: la paleta de 16 colores de cada traje (el blob guarda indices; en v4 el actor empieza con la paleta a 0xFF y se ve la del
  traje), la escala, los planos de mascara de mas (hoy solo se usa el 1) y la interfaz/texto de la seccion 2b.


### M1: resultado de la conversion (2026-12-01)

- **Trajes**: 115 convertidos en 1 min (`costume3.py ... convert`). Cada miembro de una animacion lleva el inicio en 16 bits en v4 (0xFFFF = sin miembro) y en 8 bits en v3: `Costume4.anim_limbs` y `State.apply` lo leen por juego. Con la lectura de v3 el conversor se quedaba horas decodificando basura (4 GB de RAM) sin escribir nada. Pendientes: traje 23 (NO CABE, 6192 + 1201 B), traje 116 (NO CABE, fotograma 6 perdido) y traje 87 (IndexError).
- **Sonidos**: 90 VGM; los 8 de un solo tick estan revisados (mas abajo). Los bucles de 4, 36 y 118 (y 26, 48, 66, 100, 111, 112, 113) estan resueltos mas abajo.
- **DATA.BIN: no se monta todavia**, por limites del formato de v3 (se resuelven en M3, no son errores de la conversion):
  - bloque de cajas y objetos de sala > BLOB_MAX: sala 39 (4717 B) y sala 58 (2137 B);
  - sala 39: 169 pares de cajas no caben en la tabla de puertas;
  - mascara de profundidad > 6144 B (pagina util): sala 4 (7098 B) y sala 6 (6565 B).

### M1: mascara con tiradas literales (2026-12-01)

- **Formato V4** de los tramos de cada tira de la mascara de la sala (como `decompressMaskImg` de ScummVM): `1xxxxxxx v` repite `v` xxxxxxx veces; `0nnnnnnn b1..bn` copia n bytes; `0` acaba la tira. Solo la mascara de la SALA; las de los objetos siguen con pares (longitud, valor). Indy3 y Loom no cambian (`lfl2gfx.mask_blob_objs(..., literal)`, solo con `GAME == 'monkey'`).
- **Tamanos**: sala 4: 7098 -> 4180 B; sala 6: 6565 -> 3787 B (caben en una pagina de 6144). Ida y vuelta comprobada con `sprites3.mask_grid(..., literal=True)` en las 81 salas.
- **Z80** (`ovd_act.asm`, `mk_run`, bajo `IF DEFINED V4`; `aq_dv` como contador de literales): cada byte literal pasa por el mismo camino que un tramo de 1 fila.
- **PENDIENTE: el overlay D de V4 se pasa 32 B de las 8 KB** (Indy3: 8191 B, 1 B libre). Hay que liberar ~32 B en D en M3 (se rehace el reparto de overlays de todos modos); hasta entonces `build_scumm.sh monkey` falla en `ovld.asm` (`EL_OVERLAY_D_NO_CABE_EN_8_KB`).

### M1: matriz de cajas fuera de RBLOB (2026-12-01)

- **Limite real**: `RBLOB` ($E9D0, bloque 7) mide `RB_MAX` = 1536 B y el bloque 7 esta lleno (no se puede crecer). `BLOB_MAX` de `pack_data3.py` (2048) estaba desalineado: ahora 1536. Con el limite real se pasaban tres salas: 39 (4717 B), 58 (2137 B) y 85 (1564 B).
- **Solucion V4** (`IF DEFINED V4`): el blob lleva solo cajas y objetos; la matriz va en su pagina (`pack_data3.matrix_blob`: u16 tamano y bytes; ROOMDIR +28 pagina y +29 direccion en la ventana). `ovc_room` (overlay C) pone `MATPG` (variable nueva, RMV+11) y `MATP`; `gnb` (`geom.asm`, overlay D) mapea esa pagina, busca y vuelve con `restore_win`. Solo `walk.asm` llama a `gnb`.
- **Resultado**: salas 58 (1038 B) y 85 (972 B) caben. **La 39 sigue en 1870 B (334 B de mas): abierta.** Indy3: programa y overlays identicos byte a byte.
- **Overlay D de V4: 47 B por encima de 8 KB** (32 de la mascara literal + 15 del `gnb`); el C y el residente caben. A resolver en M3 con el reparto de overlays. Z80 sin probar (no compila el programa completo).
- **Nuevo**: 5 salas tienen un script local de mas de una pagina (6144 B): sala 25 (script 213, 6494 B), 28 (220, 6666), 30 (211, 7892), 31 (202, 6620) y 35 (216, 7462). Los globales grandes usan BIGDIR; los locales no. `pack_data3.py` para en la sala 25 hasta que se resuelva.

### M1: scripts locales de mas de una pagina (2026-12-01)

- **Datos**: Monkey tiene 4 globales grandes (56, 57, 60, 92) y 5 locales (sala 25 script 213, 28/220, 30/211, 31/202, 35/216): 9 entradas de BIGDIR (`BIG_N`). En la tabla de locales de la sala, un local grande lleva pagina 255 y su indice en BIGDIR (como SCRDIR con los globales). `pack_data3.py` (`BIG_ENTRIES` = 9 con Monkey) lo escribe y `check` lo comprueba.
- **Z80** (todo bajo `IF DEFINED V4`; Indy3 identico byte a byte):
  - `BIGDIR` pasa de $F7E0 (4 entradas) a $F540 (9 entradas = 72 B, el hueco libre hasta SCRDIR). `loader.asm` lee `BIG_N * 8` bytes.
  - `rs_local` (residente) queda en 3 instrucciones y llama al overlay B (`OVB_RSLOCAL`, `ovb_rslocal` en `ovlb.asm`), que busca el local y, si es grande, rellena `APIP/APIA/APIBIG` como los globales; sigue con `WIO_LOCAL` (mueren al salir de la sala).
  - `sv_base` (guardado, overlay C): un local grande se resuelve como un global grande (`svb_gb`).
- **Sitio**: con `rs_local` fuera, el residente gana 56 B; se han llevado `mo_fill`, `gnb_lt` y `rw_af` del overlay D al residente (`mofill.inc`): D vuelve a caber (8186 B). Estado de V4: residente $7FF8, B $1D94, C $1E00, D 8186 B. `build_scumm.sh monkey` compila.
- **Sin probar en el Z80** (no hay arnes de Monkey): `ovb_rslocal`, `svb_gb`, `gnb` con la matriz paginada y el descodificador de mascara literal.
- **DATA.BIN** (con la sala 39 y el traje 23 sin resolver): `check` correcto con 81 salas, 376 locales, 204 paginas.
- Siguen abiertos: sala 39 (blob de 1870 B, 334 B de mas), trajes 23 y 116 (no caben) y 87 (IndexError).

### M1: trajes pendientes (2026-12-01)

- **87 (IndexError)**: el inicio de un miembro en v4 es de 16 bits y puede valer 255 (0x00FF); se confundia con el 0xFF de "sin miembro" de v3. Ahora `State.apply` distingue por formato (`0xFFFF` en v4, `0xFF` en v3).
- **23 (no cabia: 6192 B con lo minimo)**: si ni lo basico cabe, el fotograma de inicio (INIT) pasa al extra, que el Z80 busca igual (por numero: principal, extra, cadena); se compone desde cero como el INIT normal (`costume_poses`). Principal 4997 B + extra 3037 B. Solo se activa cuando el principal no cabe: Indy3 no cambia (comprobados los trajes 1, 36 y 77 byte a byte).
- **95 (perdia el fotograma 13)**: con Monkey la cadena puede llegar a Y, Z y W (`CHAIN2_MAX`), como ya hacia `two_steps` con los especiales a 2 pasos.
- **116: queda sin datos.** Es la explosion (KABOOM) de la escena del cañon: una sola imagen de 118 x 106 px que el guion escala de 5 a 245. Son 210+ celdas de 8x8, mas que los sprites disponibles: hay que dibujarla por software (imagen escalada) en M3. **Decidido (2026-12-01): solo se dibuja la posicion final** (la escala mas grande que pide el guion), sin animar el crecimiento. `convert` ya no escribe el blob vacio (sin entrada en COSTDIR).
- Resultado: 114 trajes con blob; `pack_data3 check` correcto (salvo la sala 39, que sigue abierta): 212 paginas.

## Sala 39 (hellmaze): aplazada a M3 (decidido 2026-12-01)

Blob de 1870 B (61 cajas x 18 + 55 objetos x 14) contra RB_MAX 1536: faltan 334 B y el bloque 7 no tiene hueco. Se estudio solapar RAM solo en V4:
- `GW` (260 B, variables de geom/walk) sobre `MKBUF`: viable (las entradas de D de actores y de caminata no se llaman entre si; `MKBUF` se decodifica por actor; `GW` ya hace de bufer en `gt_load` y al cargar partidas). Habria que corregir el borrado de `vm_core.asm` (`GW-SENTN-1`).
- `RESMAP` no se puede quitar: Monkey usa `pseudoRoom` 8 veces (sala 58, claves 201-220; sala 1, claves 130-132). Se podria recortar a las claves 0x80-0xDC (93 B, -35 B).
- Huecos sueltos: ~20 B (`$F4FB`, `$F511`) y 36 B en `$FFDC`; el bloque 4 no tiene hueco contiguo (`STRHEAP` llega a `$9FFF`).
- Total ~310-315 B: faltan 19-24 B; moviendo tambien `P3Y` (26 B) a `$FFDC` saldria con 2-7 B de margen. Demasiado justo y sin harness de Monkey.
Se deja para M3 (pantalla virtual 320x200), que reorganiza la RAM de todos modos. Mientras, `pack_data3` para en la sala 39 sin el parche de `BLOB_MAX`.

## Sonidos: bucles sin la fase del oscilador (2026-12-01)

Los sonidos 4, 36, 48, 66, 100, 111, 113 y 118 llegaban al tope de 1 hora (849.600 ticks, VGM de hasta 9,4 MB; 33 MB en total) porque `sound3vgm.render` buscaba un estado del secuenciador IDENTICO, y la fase del vibrato (`freqmod_offset`), la de la envolvente (`hull_offset`, `hull_counter`), `freq` y `volume` (se recalculan en cada tick) no coinciden al volver a la misma posicion de la musica. Con el mismo codigo del reproductor el bucle es real: la musica vuelve a la misma posicion con los mismos contadores.
- `render(..., phase_free=True)` (solo Monkey, `hl == 6`) deja fuera esos 5 campos de la firma. Indy3 sigue con el estado completo (sus VGM y `SOUNDS.TXT` no cambian).
- Comprobado: en el segundo periodo la salida del AY solo difiere en +-1 en el periodo de tono (la fase del vibrato) en 118, 100, 111 y 113; el 48 es identico salvo 1 tick. El 112 da el mismo bucle que antes (491) y el 26 pasa de 368.761 ticks a 840.
- Resultado (inicio del bucle -> ticks): 4 y 36 (identicos, 0 -> 201.000 = 14 min, 2,2 MB cada uno; una sirena con la frecuencia base derivando), 48: 0 -> 10.000, 66: 916 -> 81.916, 100: 434 -> 7.367, 111: 261 -> 6.166, 112: 491 -> 7.686, 113: 616 -> 5.540, 118: 318 -> 10.519, 26: 120 -> 840. `snd/` pasa de 33 MB a 5,0 MB.
- Pendiente: los 4 y 36 son el mismo VGM de 2,2 MB; si pesa en la SD se puede acortar o compartir. Los 8 sonidos de 1 tick estan revisados (ver abajo).

### Los 8 sonidos de 1 tick (101-103, 108, 109, 114-116): correctos
Los ocho recursos son BYTE A BYTE IGUALES (176 B, prioridad 127): solo configuran los canales del PCjr (hull y freqmod de cada voz, sin ninguna nota) y acaban con `ff 0a 00 00` (volumen 0) y `ff 00 00 00` (fin). Son el relleno del altavoz para la musica que en DOS solo suena por Roland: Player_V2 los ejecuta, no suena nada y acaban en 1 tick. El VGM de 1 tick en silencio y `SOUNDS.TXT` (`127 0 1 -1`) reproducen eso, y el id sigue existiendo para los guiones que lo arrancan o comprueban si suena. No hay nada que cambiar.

## M2: opcodes y modelo (en curso, 2026-12-01)

### Desensamblador
`scumm3dis.py check` contra `descumm -4` (el de `V2/TOOLS/descumm/build.sh`; el binario compilado esta en el scratchpad de las sesiones): **1.173 scripts iguales y 8 distintos**, y los 8 son el mismo caso: `print` con el subopcode 6 (`script-105`, `117`, `118`, `119`, `127`, `167`, `168` y `room-84-entry`: el rotulo "Meanwhile..."). descumm -4 lo lee como v3 (con altura, palabra) y se desincroniza; `script_v5.cpp` (leido de GitHub el 2026-12-01) solo lee la altura con `_game.version == 3`: en v4 `SO_LEFT` no lleva parametro. Nuestra lectura da `Pos(5,5)` y el texto "Meanwhile^" completo, la de descumm basura: el desensamblador esta bien.
Correccion de la nota de arriba: `cursorCommand` 14 en v4 SI lee algo (`getWordVararg`, los 16 colores del juego de caracteres); la especificacion de Monkey ya lo dice (`'L'`). Monkey no lo usa. Los opcodes 0x3B, 0x4C y 0xBB los anula `ScummEngine_v4::setupOpcodes` (`setProc(nullptr)`): "invalid", como estaba.

### Modelo (`vmmodel3.py`, solo con `DIS.GAME == 'monkey'`; Indy3 intacto: `test_vmmodel3.py` OK y programas, overlays y DATA.BIN byte a byte iguales)
- `roomOps`: el subopcode va primero y los parametros detras (los bits P1/P2 son los del subopcode).
- `actorOps` 17 (escala): un solo byte en v4 (`_boxscale = i; setScale(i, i)`). **Todavia no hay estado de escala en el modelo.**
- `step_frame`: los temporizadores 39-41 son solo de Indy3; en v4 la 39 es `VAR_DEBUGMODE` y tiene que quedarse a 0 (con ellos a 18.000 el script 152 tomaba la rama de depuracion).
- `cursorCommand`: copia `_cursor.state` y `_userPut` a `VAR_CURSORSTATE` (52) y `VAR_USERPUT` (53) (v4+); el 14 lee un vararg.
- `print`: el subopcode 6 no lleva parametro (`center = overhead = false`) y los valores por omision no se guardan (solo en v3).
- `verbOps`: color de resalte por omision 0 (v3: 14).
- `protection_hook`: Dial-A-Pirate (sala 90, script 152). Sin proteccion se teclean por `Var[105]` los 4 digitos del codigo (`Var[266]`).
- **Arranque**: el modelo recorre sala 90 -> 0 -> 10 -> 38 -> 96 -> 33 (el mirador) en ~2.150 fotogramas y se queda ahi sin errores 60.000 fotogramas con 3 semillas (clics al azar). Con los limites de ScummVM (800 variables, 25 locales, 80 ranuras, 100 verbos, 100 cadenas); con los del Z80 de Indy3 falla en la primera lectura de `Var[357]`.
- Para lanzarlo: el modelo no tiene aun limites por juego; mi lanzador (`boot_monkey2.py`, en el scratchpad) los sube antes de importar `vmmodel3` y pone `MAX_INSN` (es un total, no por fotograma: 200.000 se acaban a los ~20.000 fotogramas).

### Lo que mide Monkey (todos los scripts, descumm -4)
- `Var[]` hasta la **767** (59 numeros distintos por encima de 255: 300-309, 350-359 y sueltos 544, 686, 767). El Z80 de v3 tiene 256 (`VARS` en `$E000`, `rd_var: ld h,$70 / add hl,hl`): **M3 tiene que ampliar las variables** (como minimo hasta ~360; con 768 harian 1,5 KB).
- `Local[]` hasta la 11 (caben las 16 del Z80).
- `matrixOps`: 330 `setBoxFlags` y 5 `createBoxMatrix` (sub 4); las escalas de caja vienen de los datos (no usa los subopcodes 2 y 3).

### Modelo v4 completado (2026-12-01, continuacion)
`V3/TOOLS/test_vmmodel4.py` (4 s) comprueba lo de abajo; `test_vmmodel3.py` (Indy3) sigue OK y las trazas `scenarios-core` de Indy3 (1.526 escenarios, salas 1, 15 y 28) son IDENTICAS a las de antes (comparadas con `git archive HEAD`). `vmmodel3.py "../../V4/Monkey Island" boot N [semilla]` ya funciona sin lanzador propio.
- **La caminata de v4 no es la de v3.** ScummVM usa `Actor_v3` solo en v3; Monkey usa la clase `Actor` base, con otro `calcMovementFactor` (factores 16.16), otro `actorWalkStep` (**el paso se multiplica por `_scalex`/`_scaley`**: a escala 255 son 7,97 px/fotograma con velocidad 8, a 128 son 4,0), otro `walkActor` (`setBox(destbox)` al acabar, `destbox = walkbox` si no hay ruta) y `findPathTowards` (el nuevo; v3 usa `findPathTowardsOld`). Portado tal cual de `actor.cpp` y `boxes.cpp` (`calc_movement_factor4`, `actor_walk_step4`, `walk_actor4`, `find_path_towards` en `vmgame3.py`).
- **Escala**: `Actor::_boxscale/_scalex/_scaley` (0xFF al crear), `Actor::setBox` llama a `setupActorScale` (`getBoxScale`, `getScale`, `getScaleFromSlot`). Monkey usa 218 cajas con escala por ranura (0x8000 = ranura 1: 205, 0x8001 = ranura 2: 13) y 411 con 255; las ranuras salen del bloque SA de la sala (4 ranuras de s1, y1, s2, y2; `room.cpp`: solo se sobrescriben si alguna palabra no es 0 y NO se borran al cambiar de sala) o de `roomOps` 7 (Monkey no lo usa). `actorOps` 17 guarda `_boxscale` y `_scalex = _scaley` (un byte en v4). `walkActorToActor` con distancia 0xFF usa `scalex * width / 255`.
- **`matrixOps`** (0x30/0xB0): 1 `setBoxFlags`, 2 y 3 escala de caja (no se usan), 4 `createBoxMatrix` (Kleene sobre `areBoxesNeighbors`, con las cajas invisibles fuera). Portado; con los datos de Monkey da la misma ruta que la matriz original en el 99 % de los pares (el resto son rutas distintas igual de validas: el original no calculaba siempre la mas corta). La sala 85 (264 pares sin ruta) la rehacen los scripts con flags de caja a mitad de juego.
- **Variables de bit**: en v4 son un array aparte de 4.096 bits (`_bitVars`, `readVar` con 0x8000); en v3 eran bits de las palabras de `Var[]`. Con el modelo de v3 el script de arranque machacaba `Var[24]` (VAR_CUTSCENEEXIT_KEY) y `Var[33]` (VAR_SENTENCE_SCRIPT = 2050).
- **scummLoop v4**: `displayDialog` va despues de `walkActors`/`moveCamera`/`updateObjectStates` (v3: antes de los scripts) y no hace nada mientras la camara se mueve (v4-v6); `endOverride` pone `VAR_OVERRIDE = 0`; quitar un objeto del inventario rellena el hueco (`object.cpp`, version >= 4); el codigo de un clic en un verbo o en la escena es 1 (izquierdo) o 2 (derecho) y el boton derecho ya no es ESC (ESC es la tecla o los dos botones); el parche de `getNextBox` de la sala 46 es solo de Indy3.
- **Limites**: `vmcommon3.apply_limits(game)` (la llama `World`): Indy3 y Loom los del Z80; Monkey los de ScummVM (800 variables, 25 locales, 80 ranuras, 100 verbos, 100 cadenas, `MAX_INSN` 10^8; `MAX_INSN` es un total, no por fotograma). Lo que Monkey usa de verdad en el arranque y la primera parte (6 semillas x 40.000 fotogramas con clics al azar, hasta la sala 49):
  | recurso | usado | Z80 de v3 |
  |---|---:|---:|
  | `Var[]` | hasta la 359 (y 544, 686, 767 en algun script) | 256 |
  | verbos vivos / ranura mas alta | 50 / 49 | 52 |
  | cadenas (mayor id) / monton | 40 / 788 B | 40 ids (0-39) / 1.248 B |
  | ranuras de script vivas | 15 | 24 |
  | locales (`Local[]`) | hasta la 11 | 16 |
  El id de cadena 40 NO cabe en el Z80 actual (ids 0-39) y los verbos estan a 2 de agotarse: M3 tiene que ampliar las variables (>= 360), los ids de cadena y las ranuras de verbo. La pelea de insultos y el final del juego aun no se han recorrido (el arranque aleatorio no llega).

### Pendiente de M2 (decisiones)
- **Parches de "mejoras" de ScummVM para Monkey EGA** (se activan con `enhancementEnabled`; no estan en el modelo): sala 63 (casa de Meathook) con `script 120`, `VAR_ROOM == 29` y `a == 37` -> `b = a` (sin el, mirar el mapa en vez de usar un verbo con el loro da un error fatal "Local script 207 is not in room 63", que es tambien lo que hacia el original); isla del Gancho (`a == 48`, solo EGA): animaciones raras; sala 8 `ENCD` con `Var[321]` (contenido restaurado); sala 87 `ENCD` con el Jolly Roger (visual); script 411 de la sala 30 (texto del credito, solo alemán). **Decidido (2026-12-01): se portan los dos primeros** (fallos del juego), ya en `o_isEqual` del modelo (script 120, `VAR_ROOM`, `b == 29` y `a` 37 o 48 -> `b = a`); los demas (visuales, contenido restaurado, texto aleman) no. Hay que repetirlo en el Z80 en M3.
- Fuera del modelo, para M3: el reparto del texto por anchura (`addLinebreaks`, `_charset->_right - xpos`: solo v4+), `_string[0].ypos` del texto sobre el actor (v4: `VAR_V5_TALK_STRING_Y + y + elevation`), el interfaz de verbos (`ydiff &= ~7`, v4) y la escala al dibujar.
- `CoreVM` (el modo nucleo del Z80, `scenarios-core`) todavia no conoce `matrixOps`, las variables de bit ni la escala: se hara con el Z80 en M3.
- El resumen `D` de la traza (`digest`) no incluye `bitvars`, las ranuras de escala ni `scalex/scaley`.

## M3-6: medida del pre-escalado de trajes (opcion A, 2026-12-02)

Pregunta: se pueden generar trajes ya reducidos a varias escalas y elegir el mas cercano al de cada actor (la caminata sigue con la escala exacta)?
- **El conversor ya lo soporta**: `costume2.SCALE = (num, den)` (el de Indy3 para las salas a 3/4; reparte cada pixel nuevo con el color mas frecuente de su bloque si al menos la mitad es opaco). Se convirtieron los 114 trajes a 192, 128, 96, 64, 40 y 24 de 255.
- **Tamano** (todos los blobs de `cost/`, bytes): 255: 697.225 | 192: 517.831 (0,74) | 128: 315.579 (0,45) | 96: 221.248 (0,32) | 64: 138.715 (0,20) | 40: 92.781 (0,13) | 24: 70.061 (0,10). Guybrush (traje 1): 14.588 | 11.532 | 7.115 | 4.148 | 2.646 | 1.798 | 1.485. No baja como el cuadrado de la escala (cabeceras, listas y el borde de celdas de 8).
- **Quien se dibuja escalado** (6 semillas x 40.000 fotogramas con el modelo, hasta la sala 49): de 10 trajes con actor visible, **solo el 1 (Guybrush) varia de escala** (32 a 255, 28 valores distintos, en las salas 33, 38, 57, 215 y 218); los demas van fijos (255, 239 o 128). El arranque aleatorio no llega a la ciudad ni a los barcos: faltan los PNJ de salas escaladas (los 33 de 81 salas con cajas de escala != 255: minimas de 10 a 250; 49 salas son de escala 255 pura).
- **Guybrush mide 48 px de alto (3 x 6 celdas) a escala 255.** Con niveles de altura entera: paso de 1 px = 47 niveles (error <= 0,5 px) = 340 KB; 2 px = 24 niveles (<= 1 px) = 174 KB; 3 px = 16 niveles = 118 KB; 4 px = 12 niveles = 90 KB; 6 px = 8 niveles = 62 KB. Un traje medio (de los 114) con 24 niveles son ~71 KB. Aunque 15 trajes necesitasen 24 niveles, `DATA.BIN` crece ~1 MB sobre los 1,1 MB de hoy (se lee por demanda).
- **Dibujo por software (opcion B) descartado para actores en movimiento**: un Guybrush a escala 255 son ~1.100 pixeles; a ~100 T por pixel son ~110.000 T = 31 ms con el Z80 a 3,5 MHz, mas que un fotograma (20 ms), por actor. Solo vale para el traje 116 (una vez, posicion final).
- **Lo que cuesta de verdad es en el motor**: la tabla de trajes por (traje, nivel) (`COSTDIR` 129 x 3 B hoy), elegir el nivel por `_scalex` en cada dibujo, y que cambiar de nivel mientras camina por una pendiente (sala 87: 10 -> 255) mueve otro blob por la cache de paginas: la primera vez de cada nivel es una lectura de SD. Los fotogramas pequenos usan menos celdas (menos sprites de los 64).
- **Limite de la medida**: la hoja de contacto (`costume3.py png`) y el lector de fotogramas no sirven aun para trajes v4; el alto de Guybrush sale del blob convertido a 255 (fotograma de 3 x 6 celdas).

### M3-6: el pre-escalado (A) no cumple lo que pide el usuario (2026-12-02)
Requisito del usuario: **los datos entran en la cache al entrar en la sala y andar no toca el disco** (salvo algun momento puntual); un actor que va de lejos a cerca necesita sus datos de todas las escalas, mas los de la sala. Con A:
- La cache de paginas de v3 tiene **42 paginas de 6 KB (252 KB)** (`dp_cache.inc`: fisicas 16-45 y 51-62; 46-50 son overlays y OBJCLS, la 63 el depurador), compartidas con scripts, trajes y tablas; la imagen de la sala va aparte (fisicas 8-14).
- Guybrush con 24 niveles de 2 px = 174 KB = **29 paginas** (con 47 niveles, 340 KB: mas que la cache). En salas de escala 10-255 (la 87, la 25...) hacen falta casi todos a la vez.
- Cada fallo de cache lee una pagina de 6 KB byte a byte por el protocolo del MCU (`f_read`: unos 100-110 T por byte, **estimado** por el bucle, sin medir en la placa: ~0,2 s por pagina): 29 paginas serian ~6 s al entrar en la sala.
- Conclusion: **A solo cabe con muy pocos niveles (8 de 6 px: 62 KB, ~10 paginas, ~2 s al entrar; error de hasta 3 px a escala 255 y 25 % a 24 px)**, que no es una escala suave. Descartada como solucion general; B (software) tampoco (31 ms por actor y fotograma).
- **Camino que SI cumple el requisito: escalar en el hardware de sprites**, con un solo juego de datos a 1:1 (Guybrush: `COST001` + X + Y = 14,6 KB = 3 paginas, todo en la cache al entrar en la sala). El motor de sprites ya resuelve la fila de cada sprite a 8 pixeles al cargar el slot de linea (`sprite_engine.v`), y la tabla de sombra por sprite tiene libres los campos 28, 30 y 31 de 32: bastaria un paso de muestreo en x (por slot) y en y (al elegir la fila), y que el Z80 coloque cada celda en su posicion escalada (`x_k = round(k * 8 * s)`) con su ancho y alto de salida. Coste estimado: unos cientos de LUTs y un paso mas por sprite en la busqueda de cada linea (el motor ya tiene un presupuesto de pasos por linea: `2 + NSPR + M + 8*K`). Hace falta un estudio en la FPGA (no he tocado nada).
