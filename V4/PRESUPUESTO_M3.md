# M3-0: presupuesto de memoria, paginas y overlays de Monkey Island (2026-12-02)

Objetivo (PLAN_M3.md): una tabla de cada byte nuevo previsto de M3 y su sitio, **sin que Indy3 cambie** (todo en `IF DEFINED V4`). Lo medido va marcado **[M]**; lo estimado, **[E]**.
Reglas: sin codigo por encima de `$8000`; la pagina 63 no se toca; las interrupciones estan **siempre desactivadas** **[M]** (`di` en `scumm_main` y ningun `ei` en todo `V3/ENGINE`): se puede remapear cualquier bloque sin ISR de por medio.

## 1. Lo que hay hoy

### Paginas fisicas (V3: 64 paginas de 8 KB) **[M]**
| Paginas | Uso |
|---|---|
| 0-7 | los 8 bloques de la RAM base (bloque 0: overlay, 1: ventana de datos, 2-3: residente, 4: tablas y variables, 5-6: pantalla HiRes, 7: estado de la VM) |
| 8-14 | la imagen de la sala (7 paginas = 56 KB; la mayor de Monkey mide 52.874 B = 6,45 paginas: **no se puede recortar**; 74 de 81 salas caben en 4) |
| 15 | tablas frias (`TABPG`) |
| 16-45 y 51-62 | **cache de datos: 42 paginas de 6 KB = 252 KB** (reloj, `dp_cache.inc`) |
| 46 / 47 / 48 / 49 / 50 | overlay D / `OBJCLS` y puertas / overlay C / overlay B / overlay A |
| 63 | monitor del depurador (la FPGA la protege) |

Cualquier pagina nueva sale de la cache (42 -> 41 -> 40...). `map_phys` mapea cualquier pagina en cualquier bloque (`OUT (C),A` con B = pagina y A = bloque).

### Hoja de sprites de 4 bpp (formato B) **[M]** (`V2/PLAN_TRAJES4.md`)
Celdas de 32 B en el bloque 0 de la sombra, **solo escritura desde el Z80** (el bloque 0 esta mapeado de solo lectura: lo que se escribe llega a la sombra y lo que se lee es el overlay). **Paginas libres: 16-62, 67-95 y 224-239 = 92 celdas** en total (0 = formato A; 1-15 = los extra). La forma (8 B) va en los campos 20-27 de cada sprite.

### Residente y overlays (compilacion V4 de hoy) **[M]**
Residente `$4200-$7FF8`: **7 B libres**; overlay B 7.572 de 8.192 (codigo hasta `$1D94`), C hasta `$1E00` (0 libres), D 8.186 B (6 libres).

### Bloque 7 (`$E000-$FFFF`), V4 **[M]** (`vm_core.asm`, `scumm.sym`)
`VARS` 512 B (256 variables) | `OBJST` 1.000 | `OBJOWN` 1.000 | `RBLOB` `$E9D0` 1.536 | `SENTN`/`SENTQ` 43 | `RESMAP` 128 | `RMV` 12 | variables de la caminata y `GW` 260 | entrada, cache de actores, `MKBUF` 512, variables del dibujo, `ROOMPAL`... hasta `$F540` | `BIGDIR` 72 | `SCRDIR` 600 | `SLOTS` 24 x 16 | `LOCALS` 24 x 16 x 2 = 768 | `NEST` 60 | ... `ARGS` 64 | `VARARG` 32 | `ESTK` 128 | ... **`$FFDC-$FFFF` libres: 36 B**.
Bloque 4: `ACTORS` 13 x 64, `VERBS` 52 x 19 = 988, `NEWNAMES`, `STRHEAP` `$9B20-$9FFF` 1.248 B (el pico de Monkey en el arranque y la primera parte: 788 B), huecos sueltos.

## 2. Lo que Monkey necesita (datos medidos)

| Necesidad | Monkey **[M]** | Hoy | Nota |
|---|---|---|---|
| Variables | hasta la **359** (y 3 sueltas: 544, 686, 767) | 256 | +104 palabras = **208 B** en la zona de variables altas |
| Variables de bit | **257 distintas usadas**, indice maximo 3.860 | 0 (son bits de `Var[]` en v3) | mapa de 4.096 bits = **512 B**, o por palabras usadas ~400 B |
| Cadenas | ids 1-40 | 0-39 | +1 id (24 B de tablas) |
| Verbos | 50 vivos en el arranque (ranura 49) | 52 | 64 -> +228 B en el bloque 4 |
| Ranuras de script | 15 vivas | 24 | |
| Argumentos de `startScript` | **17** como mucho; `Local[]` solo hasta la 11 | `NLOCAL` 16, `VARARG` 16 palabras | `VARARG` a 24 palabras (+16 B); `NLOCAL` 12 basta (los argumentos de mas se descartan) |
| Objetos | 938 con sala, id maximo 995 | 1.000 | igual |
| Blob de sala (cajas de 20 B, sin matriz) | **sala 39: 1.992 B**; **todas las demas <= 1.104** | `RB_MAX` 1.536 | falta 456 B solo para la 39 |
| Cajas con escala | 218 con ranura, 411 a 255 | sin escala | +2 B por caja ya contado en los 1.992 |
| Estado de escala | 4 ranuras de 6 enteros + `boxscale`, `scalex`, `scaley` por actor | - | ~48 B + 13 x 4 B (`ACTORS`, bloque 4) |
| Imagen de sala | max 52.874 B | 7 paginas | cabe |

## 3. Lo que M3 anade (estimado)

| Componente | Codigo | Datos de trabajo | Sitio propuesto |
|---|---:|---:|---|
| Variables >255, bits, propietarios en nibbles (accesores) | ~250 B **[E]** | las de la tabla de arriba | residente (hay 7 B libres: ver 4.4) |
| Caminata v4 (`calc_movement_factor4`, `actor_walk_step4`, `walk_actor4`, `find_path_towards`), escala (`setBox`, `getScale`) | ~1,8 KB **[E]** (el modelo: ~330 lineas Python) | variables en `GW` | overlay D: el v4 sustituye al v3 (`IF DEFINED V4`), que sale del programa de Monkey |
| `createBoxMatrix`, `areBoxesNeighbors`, `matrixOps` | ~1,0 KB **[E]** | matriz de trabajo 64 x 64 B = 4 KB (en pagina fria) | overlay E |
| **Escalado de posturas** (formato B, `escala5.asm`) | 1.177 B **[M]** | tablas fijas **5,3 KB** (`NIBT` 512, `XFT` 1.024, `SHLT` 2.048, `SHRT` 1.792; de solo lectura) + trabajo **~1 KB compactado** (hoy 16 paginas de 256 B por comodidad) + destino hasta **720 B** (18 celdas de 40 B) | codigo y tablas fijas en overlay E (6,5 KB); trabajo y destino en una pagina de RAM aparte |
| Dibujo de actores en formato B (hoja, paginas por sprite, copia de las celdas a la hoja, ~700 T por celda) | ~1,2 KB **[E]** (V2: `ovd_act` de v2 y `compose.asm`) | tabla de paginas de la hoja | overlay D (liberado del v3) o E |
| Traje 116 (imagen escalada, solo la posicion final) | ~300 B **[E]** | - | overlay E |
| Pantalla virtual de 320 px, texto con la fuente del juego, interfaz | **sin estimar** (M3-4/M3-5) | buferes de 40 B por linea | M3-4/M3-5 |

## 4. Plan de reparto

### 4.1 Paginas fisicas nuevas: **2** (cache 42 -> 40)
1. **Overlay E** (nueva pagina, de solo lectura, bloque 0): el escalado (1,2 KB) + sus tablas fijas (5,3 KB) + `createBoxMatrix` y companeros (~1,0 KB) + el traje 116 (~0,3 KB) = ~7,8 KB de 8,2 **[E]**: cabe sin holgura. Si no, las tablas `SHRT`/`SHLT` se pueden sustituir por bucles (~15 % mas de tiempo, -3,8 KB).
2. **Pagina de trabajo W** (RAM de lectura y escritura): tablas de escala compactadas (~1 KB) y el destino (720 B). Mientras escala: **bloque 1 = W** (en vez de la ventana de datos), **bloque 3 = la pagina de datos del traje** (origen, de solo lectura), **bloque 0 = overlay E**; el residente del bloque 3 queda oculto unos milisegundos (no hay interrupciones ni rutinas que lo llamen desde E: el retorno vuelve a mapear el bloque 3 antes del `ret`). El resultado se copia a la hoja con escrituras al bloque 0 (celdas de 32 B).

Coste de cache: 2 paginas = 12 KB de 252 KB (4,8 %). Alternativa descartada: recortar paginas de imagen de sala (la mayor necesita 7).

### 4.2 Bloque 7 (variables, bloque de estado): **cuadra, con holgura casi nula**
| Concepto | Bytes |
|---|---:|
| **Disponible** | |
| `OBJOWN` en nibbles (el propietario es 0-12 o 15: 4 bits; ~15 sitios del Z80 lo leen o escriben) | +500 |
| `GW` sobre `MKBUF` (las entradas de D de caminata y de dibujo no se llaman entre si; estudiado: ESTUDIO_V4.md, sala 39) | +260 |
| `RESMAP` solo para las claves 0x80-0xDC (Monkey usa 130-132 y 201-220) | +35 |
| `NLOCAL` 16 -> 12 (los argumentos de mas se descartan) y `NSLOT` 24 -> 20 (el maximo visto: 15) | +352 |
| Huecos sueltos (`$FFDC-$FFFF` 36 y otros ~20) | +56 (no contiguos) |
| **Necesario** | |
| `RB_MAX` 1.536 -> 2.036 (la sala 39 necesita 1.992) | -500 (cubre los +500 de `OBJOWN`, justo debajo de `RBLOB`, que crece hacia abajo) |
| Variables 256-359 | -208 |
| Bits (por palabras usadas, ~400 B; un mapa entero son 512) | -400 |
| `VARARG` 24 palabras, ids de cadena 41, tablas de escala | -48 |
| **Saldo** | **~ +50 B** (sin holgura real: cada cifra es una estimacion) |

### 4.3 Bloque 4
`ACTORS`: +52 B si `ASIZE` 64 no tiene hueco; `VERBS` 52 -> 64: +228 B. Se sacan de `STRHEAP` (1.248 B; el pico medido es 788 B: bajarlo a ~960 deja ~290 B). **Pendiente de medir el pico en toda la partida** (solo se ha recorrido hasta la sala 49).

### 4.4 Residente (7 B libres)
Cada rutina nueva del residente exige sacar otra al overlay. Candidatos (a estudiar en M3-1): lo que solo usan los menos frecuentes (guardado, `getActorFromPos`, `stopScript` de objetos...). El overlay E tiene ~0,4 KB de holgura; B y C no tienen.

### 4.5 Hoja de sprites (92 celdas)
Es el limite duro de lo que se ve a la vez: un Guybrush a 1:1 usa 13-18 celdas; escalado a 128, ~6. Con 3 actores y la postura actual + la siguiente por adelantado sale de 36 a 108 celdas: **se necesita una politica** (la siguiente postura solo para el protagonista y el mas cercano; los demas, la actual). La **hoja es la cache de las posturas escaladas** (no hay copia en RAM): el Z80 solo guarda en una tabla pequena que postura y escala hay en cada pagina.

### 4.6 Datos (DATA.BIN y cache)
Trajes en formato B: celdas de 40 B (frente a 24): ~1,2 MB los 114 (hoy 0,7 MB); Guybrush a 1:1: unos 24 KB = 4 paginas de cache. Con 40 paginas (240 KB) caben a la vez la sala, los trajes de 3-4 actores y los scripts de uso; el resto, por demanda como hoy.

## 5. Sala 39 y el resto de aplazados
- **Sala 39: se resuelve con `OBJOWN` en nibbles** (`RB_MAX` 2.036): ya no hace falta nada especial para la 39.
- Traje 116: overlay E.
- La pelea de insultos, el mapa y `cu-naviga`: sin estimar.

## 6. Riesgos y decisiones abiertas
1. **Holgura casi nula en el bloque 7**: todo depende de que `OBJOWN` en nibbles, `GW` sobre `MKBUF` y `NLOCAL` 12 salgan como se espera. Si no, hay que subir bits a 512 B o dejar una de las dos cosas.
2. **Mapear el bloque 3 durante el escalado** oculta el residente ~30 ms: seguro mientras no haya interrupciones (cierto hoy) y E no llame al residente; hay que probarlo en la placa (el emulador se comporta igual en las pruebas del arnes de V3).
3. **`NLOCAL` 12 y `NSLOT` 20 se han medido solo hasta la sala 49**: falta la pelea de insultos y el final.
4. **El residente**: no se ha medido que rutinas se pueden sacar; sin eso, M3-1 puede quedarse sin sitio.
5. **Decisiones para el usuario**: (a) 2 paginas de cache para E y W (-4,8 %) o buscar otra manera; (b) `NLOCAL` 12 / `NSLOT` 20 (y `OBJOWN` en nibbles) en el programa de Monkey; (c) politica de celdas de la hoja (92).
