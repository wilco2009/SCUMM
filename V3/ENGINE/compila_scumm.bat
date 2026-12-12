@echo off
rem Fase 9 (SCUMM\V3\PLAN.md): ensambla el programa SCUMM v3 de un juego y deja en una carpeta lista para copiar a la SD:
rem   indy3 (Indiana Jones and the Last Crusade, EGA; por omision):
rem     SCUMM\V3\SCUMM.BIN                          el programa (se carga en $4200 y se entra por RAND USR 16917)
rem     SCUMM\V3\INDY3\INDY3.B81                    el BASIC que lo arranca (la carpeta actual debe ser la del juego)
rem     SCUMM\V3\INDY3\DATA\...                     los datos del juego (abajo)
rem   loom (Loom, EGA): el programa es propio (lleva el codigo de Loom: --equ LOOM=1, ver V3\LOOM.md), asi que va en la carpeta del juego:
rem     SCUMM\V3\LOOM\SCUMM.BIN                     el programa
rem     SCUMM\V3\LOOM\LOOM.B81                      el BASIC que lo arranca (LOCAL.B81: carga SCUMM.BIN de la carpeta actual)
rem     SCUMM\V3\LOOM\DATA\...
rem   monkey (Monkey Island 1, EGA, ingles; SCUMM v4): igual que Loom, con --equ V4=1 (V4\ESTUDIO_V4.md), en V4\SDOUT y en la SD en SCUMM\V4:
rem     SCUMM\V4\MONKEY\SCUMM.BIN, SCUMM\V4\MONKEY\MONKEY.B81 y SCUMM\V4\MONKEY\DATA\...
rem   En DATA: DATA.BIN (scripts, objetos, trajes, cajas, tabla de sonidos y perfil de games\<juego>.cfg), OVLB.BIN OVLC.BIN OVLD.BIN (los overlays,
rem   paginas fisicas 49, 48 y 46: los lee el programa al arrancar), ROOMnn.GFX (las salas en HiRes 8x1) y SND\SOUNDnnn.VGM (los sonidos).
rem Las partidas (SAVEnn.SAV) y los puntos IQ (IQ.DAT) se guardan en la carpeta del juego.
rem Ningun nombre de fichero de la SD lleva "_" (el ZX81 no tiene ese caracter).
rem
rem Uso:  compila_scumm.bat [indy3|loom|monkey]     monta y deja la carpeta lista en V3\SDOUT\ (Monkey: V4\SDOUT\) y la copia a la SD del emulador (%BASE%)
rem       compila_scumm.bat [indy3|loom|monkey] X:\ igual pero copia a esa raiz (p. ej. la tarjeta SD: X:\SCUMM\V3\...) en vez de a la del emulador
rem       compila_scumm.bat [...] nocopia         solo monta y deja la carpeta SDOUT lista (copiala tu a la SD)
rem Antes hay que tener los datos convertidos (una vez; ver V3\FASE2.md, V3\LOOM.md y V4\ESTUDIO_V4.md), en V3\preview_hr (Indy3), V3\preview_loom_hr (Loom) o V4\preview_hr (Monkey):
rem gfx\*.GFX (lfl3hr.py), cost\ (costume3.py) y snd\*.VGM (sound3vgm.py). Este script regenera siempre DATA.BIN con pack_data3.py (el perfil va dentro).
cd /d "%~dp0"
set G=INDY3
if /i "%1"=="indy3" shift
if /i "%1"=="loom" (
  set G=LOOM
  shift
)
if /i "%1"=="monkey" (
  set G=MONKEY
  shift
)
set BASE=\ClaudeCode\Eightyone2\EightyOne\SD81\SD81
set COPIA=1
if /i "%1"=="nocopia" set COPIA=0
if not "%1"=="" if /i not "%1"=="nocopia" set BASE=%~1
set V=V3
set OUT=..\SDOUT\SCUMM\V3
if "%G%"=="MONKEY" set V=V4
if "%G%"=="MONKEY" set OUT=..\..\V4\SDOUT\SCUMM\V4
set D=%OUT%\%G%\DATA
if "%G%"=="LOOM" goto loom
if "%G%"=="MONKEY" goto monkey
set GAMEDIR=..\Indy Last Crusade
set P=..\preview_hr
set B=test\prog
set EQ=
set CFG=..\games\indy3.cfg
set PROG=%OUT%\SCUMM.BIN
set B81=SCUMM.B81
echo Juego: Indy3 EGA (datos de %P%)
goto monta
:loom
set GAMEDIR=..\Loom
set P=..\preview_loom_hr
set B=test\prog_loom
set EQ=--equ LOOM=1
set CFG=..\games\loom.cfg
set PROG=%OUT%\LOOM\SCUMM.BIN
set B81=LOCAL.B81
echo Juego: Loom EGA (datos de %P%)
goto monta
:monkey
set GAMEDIR=..\..\V4\Monkey Island
set P=..\..\V4\preview_hr
set B=test\prog_monkey
set EQ=--equ V4=1
set CFG=..\..\V4\games\monkey.cfg
set PROG=%OUT%\MONKEY\SCUMM.BIN
set B81=LOCAL.B81
echo Juego: Monkey Island 1 EGA, SCUMM v4 (datos de %P%)
:monta
if not exist %B% mkdir %B%
rem las tablas generadas (tables3.inc, ovbtab.inc, ovctab.inc, vars_v3.inc) y la fuente salen de las fuentes de Python
python -I ..\TOOLS\gen_vmtables3.py >nul || goto error
python -I ..\TOOLS\gen_font3.py >nul || goto error
rem montaje en dos pasos: el programa primero; los overlays se ensamblan contra sus simbolos (include "vm.sym": aqui vm.sym es el scumm.sym del programa)
if exist %B%\scumm.bin del %B%\scumm.bin
pasmo %EQ% scumm.asm %B%\scumm.bin %B%\scumm.sym || goto error
if not exist %B%\scumm.bin goto error
copy /y %B%\scumm.sym %B%\vm.sym >nul || goto error
for %%o in (b c d) do (
  if exist %B%\ovl%%o.bin del %B%\ovl%%o.bin
  pasmo %EQ% -I %B% ovl%%o.asm %B%\ovl%%o.bin %B%\ovl%%o.sym || goto error
  if not exist %B%\ovl%%o.bin goto error
)
rem el overlay E solo existe en V4 (Monkey): su fuente tiene la fuente del juego (font4.bin, V4\TOOLS\gen_font4.py)
if "%G%"=="MONKEY" (
  python -I ..\..\V4\TOOLS\gen_font4.py "%GAMEDIR%" >nul || goto error
  python -I ..\..\V4\TOOLS\gen_palk.py "%GAMEDIR%" >nul || goto error
  if exist %B%\ovle.bin del %B%\ovle.bin
  pasmo %EQ% -I %B% ovle.asm %B%\ovle.bin %B%\ovle.sym || goto error
  if not exist %B%\ovle.bin goto error
  rem el overlay F, M3-6: los sprites de los actores en formato B
  if exist %B%\ovlf.bin del %B%\ovlf.bin
  pasmo %EQ% -I %B% ovlf.asm %B%\ovlf.bin %B%\ovlf.sym || goto error
  if not exist %B%\ovlf.bin goto error
  rem el overlay G, M3-7: el menu de guardar y cargar
  python -I ..\TOOLS\gen_build.py %B% || goto error
  if exist %B%\ovlg.bin del %B%\ovlg.bin
  pasmo %EQ% -I %B% ovlg.asm %B%\ovlg.bin %B%\ovlg.sym || goto error
  if not exist %B%\ovlg.bin goto error
)
rem ninguna instruccion de un overlay puede coincidir con las trampas de cinta de EightyOne
python -I ..\TOOLS\chk_traps.py %B% || goto error
rem los datos: DATA.BIN se regenera siempre para que un cambio en el perfil o en los .LFL llegue a la SD
if "%G%"=="MONKEY" goto packm
python -I ..\TOOLS\pack_data3.py "%GAMEDIR%" %P%\DATA.BIN --game %CFG% --costumes %P% --sounds %P%\snd >nul || goto error
goto packed
:packm
rem Monkey: trajes de 4 bpp (M3-6; costume4b.py tarda ~2 min: solo si falta la carpeta; borra ..\..\V4\preview_hr4\cost4 para rehacerlos)
if not exist ..\..\V4\preview_hr4\cost4\COST001.D4 python -I ..\..\V4\TOOLS\costume4b.py --walk 2 --sin-resto --salida ..\..\V4\preview_hr4\cost4 >nul || goto error
rem parches de fondo (V4\TOOLS\gfx_patch.py, sobre %P%\gfx\ROOM28, ROOM29, ROOM37, ROOM45 y ROOM53.GFX; idempotente: rehace los parches desde el fondo limpio): piratas de la sala $1C (cuerpos; las cabezas son sprites), verja de la sala 37 (traje 16) y retrato / agujero de la sala 53 (traje 86) y humo del caldero de la sala 29 (traje 76, sin sprites en esa sala) y novia de la boda de la sala 45 (traje 11, sin sprites desde el fotograma 6)
python -I ..\..\V4\TOOLS\gfx_patch.py --gfxdir %P%\gfx --dir "%GAMEDIR%" >nul || goto error
python -I ..\TOOLS\pack_data3.py "%GAMEDIR%" %P%\DATA.BIN --game %CFG% --costumes4 ..\..\V4\preview_hr4\cost4 --sounds %P%\snd >nul || goto error
:packed
rem solo se rehace la carpeta de este juego (y, con Indy3, SCUMM.BIN de V3): la del otro juego se queda como estaba
if exist "%OUT%\%G%" rmdir /s /q "%OUT%\%G%"
if "%G%"=="INDY3" if exist "%OUT%\SCUMM.BIN" del "%OUT%\SCUMM.BIN"
mkdir "%D%\SND" || goto error
copy /y %B%\scumm.bin "%PROG%" >nul || goto error
copy /y %B81% "%OUT%\%G%\%G%.B81" >nul || goto error
copy /y %P%\DATA.BIN "%D%\DATA.BIN" >nul || goto error
copy /y %B%\ovlb.bin "%D%\OVLB.BIN" >nul || goto error
copy /y %B%\ovlc.bin "%D%\OVLC.BIN" >nul || goto error
copy /y %B%\ovld.bin "%D%\OVLD.BIN" >nul || goto error
if "%G%"=="MONKEY" copy /y %B%\ovle.bin "%D%\OVLE.BIN" >nul || goto error
if "%G%"=="MONKEY" copy /y %B%\ovlf.bin "%D%\OVLF.BIN" >nul || goto error
if "%G%"=="MONKEY" copy /y %B%\ovlg.bin "%D%\OVLG.BIN" >nul || goto error
copy /y %P%\gfx\*.GFX "%D%" >nul || goto error
if exist %P%\snd\*.VGM copy /y %P%\snd\*.VGM "%D%\SND" >nul
echo Carpeta lista: %OUT%  (copiala a la raiz de la SD)
if "%COPIA%"=="0" goto fin
if not exist "%BASE%" (
  echo *** No existe %BASE%: no se copia. La carpeta %OUT% esta lista.
  goto fin
)
xcopy /e /i /y "%OUT%" "%BASE%\SCUMM\%V%" >nul || goto error
echo Copiado a %BASE%\SCUMM\%V%
:fin
echo Para jugar: entra en la carpeta SCUMM\%V%\%G% y carga %G%
exit /b 0

:error
echo *** ERROR: se para aqui ***
exit /b 1
