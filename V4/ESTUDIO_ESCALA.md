# Escala de actores en Monkey Island: estudio de viabilidad en la FPGA (2026-12-02)

Pregunta del usuario: se puede hacer el escalado con funciones en la FPGA que rellenen los sprites (a peticion de la CPU)? Sospecha: no cabe.
Requisitos: los datos entran en la cache al entrar en la sala y andar no toca el disco (por eso el pre-escalado por niveles queda descartado: `ESTUDIO_V4.md`, M3-6); un solo juego de datos a 1:1.

## 1. Lo que hay en la FPGA hoy

Ultimo MAP del repo (`FPGA/SD81V2.1000/SD81_map.mrp`, 11 nov; ISE 14.7, XC6SLX9):

| Recurso | Usado | Disponible | % |
|---|---:|---:|---:|
| Slice LUTs | 4.447 | 5.720 | 77 % |
| **Slices ocupados** | **1.385** | **1.430** | **96 %** |
| Slice registers | 2.972 | 11.440 | 25 % |
| RAMB16 | 32 | 32 | 100 % (toda la RAM de sombra de 64 K x 8) |
| DSP48A1 | 4 | 16 | 25 % |
| IOB | 99 | 102 | 97 % |

**El limite real son los slices: quedan 45** (unas 180 LUTs si el empaquetado fuera perfecto, que a ese nivel de ocupacion no lo es). Las LUTs libres (1.273) no se pueden usar sin slices; la BRAM esta llena; los DSP48 estan casi libres pero solo hacen aritmetica. (`claude/planning/fpga_recursos.md` explica como se llego a esto y que se ahorro con los sprites por linea.)

## 2. Variantes y su coste (estimaciones por inspeccion del diseno, sin sintetizar)

| Variante | Que anade | LUTs (est.) | Slices (est.) | Cabe en 45? |
|---|---|---:|---:|---|
| **F1. Motor de escalado** (como `scroll_motor.v`: maquina de estados por el puerto B en el borrado) | contadores de origen y destino de 16 bits, acumuladores de paso x e y, empaquetado de nibbles y mascara, 8-10 registros de CPU, tres entradas mas en los multiplexores de direccion y dato de la sombra | 350-600 | 100-180 | **No** |
| **F2. Escala por sprite** en `sprite_engine.v` (tamano de salida por sprite, muestreo en el slot, lectura extra de los candidatos) | contador de muestreo y tabla (j*8/ancho) por slot (K = 12), un paso mas por sprite candidato, campos 28/30/31 | 150-300 | 45-90 | **No** (y el presupuesto de pasos por linea ya esta justo) |
| **F3. Ayuda minima**: un `pext` de 8 bits (junta los bits de una fila que se conservan segun una mascara) con dos puertos de E/S | red de seleccion (unas 50 LUTs) + registros y decodificacion de puerto | 60-90 | 20-30 | **Quiza**, con riesgo de colocacion al 96 % |
| **F4. Sin FPGA**: el Z80 escala al preparar cada postura | nada | 0 | 0 | Si |

Conclusion de la FPGA: **F1 y F2 no son viables sin quitar logica a la FPGA actual** (la palanca serian los dos AY, ~14 % de las LUTs, u otra funcion; no se propone). F3 es lo unico que podria entrar, y solo ayuda a una parte del trabajo (ver 3).

## 3. F4 y F3: el coste del Z80 (estimado por conteo de instrucciones, sin medir en la placa)

ScummVM no remuestrea: **borra columnas y filas** segun una tabla de escala (nearest neighbour). Eso es una compresion de bits (`pext`) por fila y un salto de filas, y se puede replicar exacto.
- Guybrush (traje 1) tiene 13-18 celdas con datos por postura (quieto 17, andar 13-18 segun direccion: del blob a 1:1), 8 filas cada una: **~120 filas de celda por postura**. A escala `s`, las filas a procesar bajan a ~`s` (se saltan las borradas).
- Por fila de celda hay que comprimir 2 bytes (pixel y mascara) y recolocar los bits resultantes en las celdas de salida (cada celda de salida junta bits de dos de origen) y elegir tinta y papel de la fila de salida (el formato A tiene dos colores por fila de 8 pixeles).
  - **F4 en software puro** (bucle de 8 bits por byte, ~280 T): ~600 T por fila -> 120 filas = 72.000 T = **~22 ms por postura** a 3,25 MHz (a escala 0,5, la mitad: ~11 ms).
  - **F3 con `pext` por puerto**: ~150 T por fila -> **~5,5 ms por postura** (~3 ms a 0,5).
- **Cuando se paga**: no cada fotograma, solo al **cambiar de postura** (cada 6-8 fotogramas al andar) o de nivel de escala. Se puede preparar la siguiente postura por adelantado (las celdas escaladas son pocas: Guybrush a 0,5 son ~6 celdas x 24 B = 144 B por postura) y repartir el trabajo en varios fotogramas, de modo que cambiar de escala por una pendiente no da un tiron. Se pagan los 22 ms de F4 en 1-2 fotogramas de cada 6-8: ~15-25 % de la CPU **solo mientras anda un actor escalado**.
- Sin disco: solo lee los datos a 1:1 que ya estan en la cache (Guybrush: `COST001` + X + Y = 14,6 KB = 3 paginas). El resultado se escribe directamente en los campos del sprite (`$0C00 + sprite*32 + campo`), igual que hoy se escribe una postura a 1:1: no hace falta almacen nuevo.
- Calidad: igual a ScummVM (borrado de columnas y filas), no un remuestreo aproximado; la rejilla de celdas de salida es la de la imagen escalada (se pierde la alineacion a 8 de la imagen original: el conversor ya lo hace asi con `costume2.SCALE`).

## 4. Recomendacion

1. **No hacer F1 ni F2**: no caben (45 slices libres, 96 % de ocupacion) y no hay nada que se pueda quitar sin decidirlo.
2. **Empezar por F4** (Z80 puro, tablas de escala de ScummVM, postura siguiente por adelantado y repartida en fotogramas). Medirlo en el arnes y en la placa antes de pensar en hardware: la estimacion de 22 ms por postura es el peor caso y se amortiza.
3. **Dejar F3 como segunda baza** si F4 no llega: son dos puertos y ~25 slices, pero hay que sintetizar para ver si coloca al 96 %; el beneficio es ~4x en la parte de bits, no en la logica de celdas.
4. **Traje 116 (KABOOM)** y similares: F4 en un solo golpe, con la imagen en la pantalla (posicion final), como ya se decidio.
5. Presupuesto de Z80: la rutina de escalado va en un overlay nuevo (M3-0) y su tabla de escala (256 B) en una pagina fria; no toca Indy3.

## 5. Lo que no se ha comprobado
- Ninguna cifra de LUTs sale de una sintesis: son estimaciones por inspeccion de `sprite_engine.v`, `scroll_motor.v` y el informe de recursos. Un `pext` de 8 bits y un FSM de este tamano se pueden sintetizar aparte en la VM de ISE si se quisiera afinar F3.
- Los T por fila del Z80 son conteo a mano de un bucle; hay que medirlos en el arnes antes de fiarse.

## 6. Prueba en el Z80 (2026-12-02): medida, no estimada

Codigo y arnes en `TOOLS/escala/` (`sh corre.sh`): `escala_ref.py` (referencia exacta en Python: borrado de columnas y filas con `smallCostumeScaleTable` de ScummVM, `pext` por fila, color de la fila de salida = el de la celda de origen con pixeles opacos cuyo punto medio de bits cae en ella), `escala.asm` (V1) y `escala2.asm` (V2) para el Z80, y `escala_test.cpp`, que ejecuta las rutinas en el Z80 de EightyOne (el mismo nucleo de `V3/ENGINE/test`, sin contencion), compara con la referencia y cuenta T-estados. Datos reales: las 12 posturas distintas de Guybrush (`COST001.bin`: 3 x 6 celdas, 13-18 celdas con datos cada una) a 7 escalas. **84 de 84 casos identicos a la referencia en las dos versiones.** Tiempos a 3,25 MHz (reloj del ZX81; el SD81 va igual).

| Escala | V1 (bucles de bits, sin optimizar): T / ms | V2 (nibbles, listas de filas, tablas de desplazamiento): T / ms |
|---:|---:|---:|
| 224 | 235.769 / 72,5 | 146.056 / 44,9 |
| 192 | 204.061 / 62,8 | 126.014 / 38,8 |
| 160 | 165.323 / 50,9 | 101.200 / 31,1 |
| 128 | 132.956 / 40,9 | 80.966 / 24,9 |
| 96 | 102.328 / 31,5 | 61.406 / 18,9 |
| 64 | 75.756 / 23,3 | 43.233 / 13,3 |
| 40 | 35.530 / 10,9 | 20.224 / 6,2 |

**SETUP por cambio de escala** (tablas por columna y por fila, `V_SX`...): V1 17.400 T (5,4 ms); V2 72.000-90.000 T (22-28 ms): V2 construye las tablas de nibbles de las 8 columnas de celdas posibles (Guybrush usa 3) y las 64 filas (usa 48), con una rutina generica.

**Lo que dice el perfil de V2** (`PROFILE=1`, todos los casos, incluidos 84 SETUP): el `pext` (dos consultas de nibble) es solo el **8 %**; colocar los bits (tablas SHL/SHR) otro 8 %; el resto es direccionamiento y memoria de trabajo del bucle de filas, y el SETUP. **Una ayuda `pext` en la FPGA (F3) no merece la pena: como mucho ahorraria un 6-7 %.** El coste por fila de celda de origen es de ~1.300 T en V2 (~1.800 en V1).

**Proyeccion (conteo de instrucciones, no medida)**: pasando el estado del bucle de filas de memoria a registros (hoy lee y escribe `V_PP`, `V_MP`, `V_DST`, `V_LP`... en cada fila) y generando las tablas de nibbles solo de las columnas del fotograma, se puede llegar a ~600 T por fila y a ~10.000 T de SETUP: unos **12 ms por postura a escala 128, 18 ms a 192 y 21 ms a 224** (la escala 255 no escala: datos a 1:1) y ~3-6 ms de SETUP.

**Lectura**:
- Es **viable**, funciona y reproduce a ScummVM, pero **no es barato**: hoy 25-45 ms por postura a escalas medias y altas (mas que un fotograma de 20 ms), y la mitad optimizado.
- Se paga al **cambiar de postura** (cada 6-8 fotogramas al andar) y el SETUP al cambiar el nivel de escala. Un Guybrush andando por una pendiente en una sala 10-255 gastaria ~10-30 % de la CPU en el escalado, y hay que repartir una postura en dos o tres fotogramas para que no haya un tiron.
- La escala solo se aplica a los actores escalados (de lo jugado hasta la sala 49, solo Guybrush en 5 salas).
- Quedan sin resolver: el orden de colores (el formato A de celdas solo tiene tinta y papel por fila y el escalado mezcla filas de celdas distintas: la regla del punto medio es una aproximacion y NO se ha evaluado visualmente), la limitacion a 8 celdas de ancho y 8 de alto del prototipo (`cw`, `ch` <= 8; los trajes grandes llegan a 35 x 31 celdas) y el almacen de posturas escaladas para el dibujo.

## 7. Formato de los sprites: la prueba es de formato A; los trajes de SCUMM v3 NO estan en 4 bpp (2026-12-02)

Comprobado en el codigo: el motor de V3 (Indy3) dibuja los actores en **formato A** (`ovd_act.asm`: por cada sprite `POKE 2100-2104` y los campos de color por fila `2105`, pixel `2113` y mascara `2121`; los extra tambien con pagina 0) y `costume3.py` usa `costume2.cells_of` (tinta y papel por fila de 8 pixeles). Los **trajes de 4 bpp (formato B, pal16, hoja en el bloque 0 de la sombra, pagina por sprite)** solo estan hechos en el motor de **v2** (commit 4afaccd, `V2/PLAN_TRAJES4.md`: poses precalculadas a 1/1, sin escala) y en AGI (GFX4). La FPGA ya los soporta (`sprite_engine.v`, `POKE 2129-2131`).

Consecuencias para Monkey si se usa el formato B:
- **Colores exactos por pixel**: desaparece el problema de tinta y papel al escalar (la regla del "punto medio" de la prueba deja de hacer falta) y los trajes dejan de perder colores a 1:1.
- **Datos**: celda de 32 B + 8 B de mascara en lugar de 24 B (~1,7 veces: unos 1,2 MB los 114 trajes a 1:1; Guybrush de 3 a unas 5 paginas de cache).
- **El escalado se rehace**: el origen son nibbles (4 bits) y no bits; borrar columnas es compactar nibbles (mas lento por fila que el `pext` de 1 bit; estimado ~1,5-2 veces la prueba actual, sin medir) y la mascara sigue siendo `pext` de bits. A cambio, el destino puede ser **la propia hoja** (celdas de 32 B en las paginas de la sombra) y cada sprite solo lleva su pagina: no hay copia a los campos de sprite.
- **El motor de V3 tiene que pasar al formato B** (`ovd_act.asm`, overlay D lleno; la gestion de la hoja, `POKE 2129-2131`, paginas libres de la sombra) y `costume3.py` generar celdas de 4 bpp (`costume2.cells4` / `costume4` ya existen).

## 8. Prueba en FORMATO B (4 bpp), medida (2026-12-02)

Decidido con el usuario: Monkey usa el formato B (sprites de 4 bpp). Se mide el escalado con celdas de 32 bytes de pixeles (8 filas de 4 bytes, nibble alto = pixel de la izquierda) y 8 de forma. Codigo: `TOOLS/escala/escala3.asm` (Z80), `escala_ref_b.py` (referencia: las posturas de Guybrush con `costume3.costume_poses` + `costume2.cells4`, escaladas borrando las mismas columnas y filas que en el formato A) y el mismo arnes. **91 de 91 casos identicos a la referencia a la primera.** Mismo nivel de optimizacion que la V2 del formato A (listas de filas, `pext` de la forma por nibbles, variables en memoria), para que la comparacion sea limpia. 13 posturas distintas de Guybrush (3 x 6 celdas, 13-16 con datos).

| Escala | Formato A (V2): T / ms | **Formato B: T / ms** | B / A |
|---:|---:|---:|---:|
| 224 | 146.056 / 44,9 | 280.293 / **86,2** | 1,9 |
| 192 | 126.014 / 38,8 | 224.980 / **69,2** | 1,8 |
| 160 | 101.200 / 31,1 | 169.879 / **52,3** | 1,7 |
| 128 | 80.966 / 24,9 | 125.651 / **38,7** | 1,6 |
| 96 | 61.406 / 18,9 | 86.857 / **26,7** | 1,4 |
| 64 | 43.233 / 13,3 | 54.997 / **16,9** | 1,3 |
| 40 | 20.224 / 6,2 | 23.294 / **7,2** | 1,2 |

SETUP por cambio de escala: 71.000-89.000 T (22-27 ms), igual que en el formato A (la forma sigue siendo un `pext` de bits). El coste es ~2.500 T por fila de celda de origen a escala 224 (A: ~1.300).

**Perfil**: mover los nibbles a su pixel (`put_pix`, una consulta de desplazamiento y un OR por pixel conservado: ~190 T cada uno) es el 17 % del total y el bucle de bytes y bits de origen otro 12 %; el resto es lo mismo que en A (direccionamiento, listas de filas, la forma, SETUP).

**Proyeccion con el bucle ajustado (conteo, no medida)**: en B se puede juntar los nibbles conservados de una fila de origen en bytes de salida en registros (~35 T por pixel) y mezclarlos con los bytes de destino de una vez (~200 T por fila), en vez de ~190 T por pixel: ~1.000 T por fila (A ajustado: ~600). Eso daria unos **20 ms por postura a escala 128, 35 ms a 224 y 15 ms a 64**.

**Lectura**: el formato B cuesta ~1,6-1,9 veces mas CPU que el A en el escalado (a cambio de colores exactos, sin regla de color ni aproximacion, y de poder escribir el destino en la hoja sin copiar a campos de sprite). Las mismas conclusiones de la seccion 6 valen: se paga solo al cambiar de postura o de escala, hay que repartir el trabajo en varios fotogramas y la escala 255 no escala. Con B hay que ajustar el bucle antes de integrarlo (la version actual a escalas altas tarda mas de 3 fotogramas por postura).

## 9. Formato B ajustado (V4b), medido (2026-12-02)

`TOOLS/escala/escala4.asm`, **91 de 91 casos identicos a la referencia** (misma salida que `escala3.asm`). Cambios: (1) SETUP sin tablas de nibbles por columna: usa `NIBT`, una tabla FIJA de `pext` de 4 bits, y solo recorre las `V_SCW` x `V_SCH` celdas del traje (el mayor fotograma: 3 x 6 en Guybrush) en vez de 8 columnas y 64 filas; (2) los pixeles no se colocan de uno en uno: SETUP genera por columna de celdas una RECETA de bytes de salida (que byte y mitad de origen da cada nibble, y donde cae) y el bucle de filas la recorre con la fila de origen en un bufer y la direccion de la fila de salida parcheada en el propio codigo; (3) `pext` de la forma con la tabla fija. Las tablas fijas (`NIBT`, `XFT` de cambio de mitad, `SHLT`/`SHRT`) son 5 KB de datos que van en una pagina fria.

| Escala | A (V2) | B sin ajustar | **B ajustado** | ajustado / sin ajustar |
|---:|---:|---:|---:|---:|
| 224 | 146.056 T / 44,9 ms | 280.293 T / 86,2 ms | **205.831 T / 63,3 ms** | 0,73 |
| 192 | 126.014 / 38,8 | 224.980 / 69,2 | **176.959 / 54,4** | 0,79 |
| 160 | 101.200 / 31,1 | 169.879 / 52,3 | **127.120 / 39,1** | 0,75 |
| 128 | 80.966 / 24,9 | 125.651 / 38,7 | **102.045 / 31,4** | 0,81 |
| 96 | 61.406 / 18,9 | 86.857 / 26,7 | **68.485 / 21,1** | 0,79 |
| 64 | 43.233 / 13,3 | 54.997 / 16,9 | **48.706 / 15,0** | 0,89 |
| 40 | 20.224 / 6,2 | 23.294 / 7,2 | **21.139 / 6,5** | 0,91 |

**SETUP por cambio de escala**: de 71.000-89.000 T (22-27 ms) a **18.400-31.800 T (5,6-9,8 ms)** (crece con la escala porque hay mas columnas y filas conservadas que anotar).

**Perfil del ajustado**: el bucle de recetas de pixeles es el 29 % (~200 T por byte de salida); el trabajo por fila de celda (listas, direcciones de la fila de salida, copia de la fila de origen) otro 30 %; el `pext` y la colocacion de la forma ~12 %; poner a cero el destino (`LDIR`, 21 T por byte) ~5 %; SETUP de filas ~11 % (el total incluye un SETUP por caso).

**Lectura**: el ajuste quita ~20-27 % de la CPU en B a escalas medias y altas y un 70 % del SETUP. Queda en ~1.800 T por fila de celda de origen (la proyeccion de 1.000 T necesita mas: generar codigo por columna de celdas en vez de recorrer una receta, y tratar la forma por fila entera). Ideas sin hacer: poner a cero con `push` en bloque (5,5 T por byte, con interrupciones desactivadas) en vez de `LDIR` (-5 % del total), una tabla por fila de salida que junte la direccion de pixeles y la de forma, y que la forma tambien se junte en una receta. **A escala 128 son 31 ms por postura (15 ms a 64, 54 ms a 192)**: sigue siendo mas de un fotograma, asi que hay que repartir la postura en varios fotogramas y prepararla por adelantado.

## 10. Mejoras de coste bajo y medio (V5b), medidas (2026-12-02)

`TOOLS/escala/escala5.asm` (**91 de 91 casos identicos**) sobre `escala4.asm`: (1) poner a cero el destino con `PUSH` en bloque (7 T por byte en vez de 21 del `LDIR`; las interrupciones ya estan siempre desactivadas en el motor (`di` en `scumm_main` y ningun `ei`), asi que no hace falta tocarlas; **escala5.asm termina con un `ei` que hay que quitar** al integrarlo), (2) las tablas de direcciones de las filas de salida solo se rehacen cuando cambia cw' o ch' (no cada postura), (3) la forma sin llamadas cuando no desborda a la celda siguiente (dos consultas de `SHL8` ya posicionadas y un solo OR). Medido agrupando las posturas por escala (`SORT=1`: varias posturas seguidas al mismo nivel de escala, como al andar; sin agrupar el cache de las tablas casi no se usa):

| Escala | B sin ajustar (V3b) | B ajustado (V4b) | **B con mejoras (V5b)** | V5b / V4b | V5b / V3b |
|---:|---:|---:|---:|---:|---:|
| 224 | 280.293 T / 86,2 ms | 205.831 / 63,3 | **187.762 / 57,8** | 0,91 | 0,67 |
| 192 | 224.980 / 69,2 | 176.959 / 54,4 | **162.083 / 49,9** | 0,92 | 0,72 |
| 160 | 169.879 / 52,3 | 127.120 / 39,1 | **116.415 / 35,8** | 0,92 | 0,69 |
| 128 | 125.651 / 38,7 | 102.045 / 31,4 | **93.744 / 28,8** | 0,92 | 0,75 |
| 96 | 86.857 / 26,7 | 68.485 / 21,1 | **61.442 / 18,9** | 0,90 | 0,71 |
| 64 | 54.997 / 16,9 | 48.706 / 15,0 | **44.491 / 13,7** | 0,91 | 0,81 |
| 40 | 23.294 / 7,2 | 21.139 / 6,5 | **19.399 / 6,0** | 0,92 | 0,83 |

SETUP por cambio de escala: igual que V4b (18.400-31.800 T, 5,6-9,8 ms).

**Lo que dieron las mejoras**: ~9 % mas sobre V4b (33 % menos que V3b a escala 224), menos de lo estimado (~33 % mas). No se hicieron dos de las "medias": (a) recorrer por fila de salida en vez de por celda y fila: cada (celda, fila) tendria que cargar las constantes de su columna (~80 T), lo que cuesta lo que se ahorra en busquedas de la fila; (b) la forma con una receta de bits: los `pext` de 8 bits ya van por nibbles y las tablas posicionadas por columna costarian ~29.000 T de SETUP por escala (mas que el ahorro de ~90 T por celda y fila a menos de 300 filas). **Lo que queda por exprimir sin cambiar de algoritmo es poco**: generar codigo por columna de celdas (~16 %, con 400-600 B de RAM ejecutable que hay que encontrar) y desenrollar el bucle de recetas (~2 %).

**Conclusion**: a escala 128 son ~29 ms por postura (2 fotogramas) y a 224 ~58 ms (3). El bucle ya no da mucho mas: el camino es **no repetir el trabajo** (cache de las posturas escaladas del nivel actual, escala cuantizada, preparar la siguiente postura mientras se ve la actual).
