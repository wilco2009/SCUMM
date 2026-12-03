import struct, sys
d=open('build/dump4.bin','rb').read()
lg=d[65536:131072]
sym={}
for l in open('prog_monkey/scumm.sym'):
    p=l.split()
    if len(p)==3 and p[1]=='EQU':
        try: sym[p[0]]=int(p[2].rstrip('Hh'),16)
        except: pass
V=sym['VERBS']
n=0
for i in range(52):
    r=lg[V+i*19:V+i*19+19]
    if r[0]:
        n+=1
        print(i,'id',r[0],'col',r[1],'mode',r[5],'save',r[6] if len(r)>6 else '', 'flg',r[8],'left',struct.unpack_from('<h',r,11)[0],'top',struct.unpack_from('<h',r,13)[0],'npg',r[15])
print('verbs',n,'ui_dirty',lg[sym['ui_dirty']],'ui_chg',lg[sym['ui_chg']],'hv_lay',lg[sym['hv_lay']],'pan_px',struct.unpack_from('<H',lg,sym['pan_px'])[0])
