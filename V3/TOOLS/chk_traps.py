# uso: python -I chk_traps.py <carpeta con los ovl*.bin>
# EightyOne intercepta las rutinas de cinta de la ROM del ZX81 por direccion y primer byte (src/zx81/rompatch.cpp), tambien cuando en esa direccion hay un overlay
# nuestro en el bloque 0: cambia registros a mitad de una rutina (un CALL en $02FF dejaba DE = 1 y el menu de Monkey escribia "Loading '*'"). La placa no lo hace.
import glob, os, sys
TRAMPAS = ((0x0207, 0x21), (0x02FF, 0xCD), (0x031E, 0x5E), (0x0356, 0x1F))
mal = 0
for p in sorted(glob.glob(os.path.join(sys.argv[1], 'ovl*.bin'))):
    d = open(p, 'rb').read()
    for a, b in TRAMPAS:
        if len(d) > a and d[a] == b:
            print('*** %s: el byte $%02X en $%04X coincide con una trampa de cinta de EightyOne: mueve el codigo (un nop antes basta)' % (os.path.basename(p), b, a))
            mal = 1
sys.exit(mal)
