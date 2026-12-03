// Arnes de la prueba de coste del escalado en el Z80 (escala.asm; referencia en escala_ref.py). Ejecuta SETUP y SCALE_FRAME en el Z80 de EightyOne
// sobre una memoria plana de 64 KB, compara con los casos de escala_ref.py --export y cuenta T-estados.
//
// Uso: escala_test escala.bin escala.sym DIR_CASOS [hw]      (DIR_CASOS: blob.bin, scaletab.bin, casos.txt)
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cstdint>
#include <string>
#include <vector>
#include <map>
#include <algorithm>
extern "C" {
#include "z80.h"
int tstates = 0;
int StackChange = 0, StepOutRequested = 0, RetExecuted = 0;
int z80_fetch_is_m1 = 0;
void z80_m1_backtrack(void) {}
void debug(int) {}
}

static uint8_t mem[65536];
static inline uint8_t rd(int a) { return mem[a & 0xFFFF]; }
static inline void wr(int a, uint8_t v) { mem[a & 0xFFFF] = v; }

// ayuda por puerto (variante PEXT_HW): $F3 = K, $F2 = origen (escribe) / resultado (lee)
static uint8_t hw_k = 0, hw_res = 0;
static uint8_t pext8(uint8_t v, uint8_t k) {
  uint8_t out = 0;
  for (int j = 7; j >= 0; j--) if ((k >> j) & 1) out = (out << 1) | ((v >> j) & 1);
  return out;
}

extern "C" {
int z80_contend_wrapper(int, int, int t) { return t; }
int z80_contend_io_wrapper(int, int, int t) { return t; }
BYTE z80_readbyte_wrapper(int a) { return rd(a); }
BYTE z80_readoperandbyte_wrapper(int a) { return rd(a); }
BYTE z80_opcode_fetch_wrapper(int a) { z80_fetch_is_m1 = 0; return rd(a); }
void z80_writebyte_wrapper(int a, int d) { wr(a, (uint8_t)d); }
void z80_writeport_wrapper(int port, int d, int*) {
  if ((port & 0xFF) == 0xF3) hw_k = d & 0xFF;
  else if ((port & 0xFF) == 0xF2) hw_res = pext8(d & 0xFF, hw_k);
}
BYTE z80_readport_wrapper(int port, int*) { return (port & 0xFF) == 0xF2 ? hw_res : 0xFF; }
}

static std::map<std::string, int> sym;
static int S(const char* n) {
  auto it = sym.find(n);
  if (it == sym.end()) { printf("falta el simbolo %s\n", n); exit(2); }
  return it->second;
}

static long long prof[65536];
static bool do_prof = false;
static long long run(int addr) {
  const int TRAP = 0x0003;
  z80.sp.w = 0xFFF0;
  wr(0xFFF0, TRAP & 255); wr(0xFFF1, TRAP >> 8);
  z80.pc.w = addr; z80.halted = 0; z80.iff1 = z80.iff2 = 0;
  long long t = 0;
  long n = 0;
  while (z80.pc.w != TRAP) {
    int pc0 = z80.pc.w;
    tstates = 0;
    z80_do_opcode();
    t += tstates;
    if (do_prof) prof[pc0] += tstates;
    if (++n > 20000000) { printf("no termina\n"); exit(3); }
  }
  return t;
}

static std::vector<uint8_t> readfile(const std::string& p) {
  std::vector<uint8_t> v;
  FILE* f = fopen(p.c_str(), "rb");
  if (!f) { printf("no puedo leer %s\n", p.c_str()); exit(2); }
  int c;
  while ((c = fgetc(f)) != EOF) v.push_back((uint8_t)c);
  fclose(f);
  return v;
}

int main(int argc, char** argv) {
  if (argc < 4) { printf("uso: escala_test escala.bin escala.sym DIR_CASOS\n"); return 1; }
  std::string dir = argv[3];
  FILE* s = fopen(argv[2], "r");
  if (!s) { printf("no puedo leer %s\n", argv[2]); return 2; }
  char line[256];
  while (fgets(line, sizeof line, s)) {
    char name[128]; unsigned v;
    if (sscanf(line, "%127s EQU %xH", name, &v) == 2) sym[name] = (int)v;
  }
  fclose(s);
  auto prog = readfile(argv[1]);
  memcpy(mem + 0x4200, prog.data(), prog.size());
  auto tab = readfile(dir + "/scaletab.bin");
  memcpy(mem + S("T_SCALE"), tab.data(), 256);
  auto blob = readfile(dir + "/blob.bin");
  memcpy(mem + S("BLOB"), blob.data(), blob.size());
  // tablas de la variante PEXT_NIB
  if (sym.count("NIBT")) {
    int nibt = S("NIBT");
    for (int k = 0; k < 16; k++)
      for (int v = 0; v < 16; v++) {
        int out = 0;
        for (int j = 3; j >= 0; j--) if ((k >> j) & 1) out = (out << 1) | ((v >> j) & 1);
        mem[nibt + (k << 4 | v)] = out;
      }
    for (int k = 0; k < 16; k++) mem[nibt + 0x100 + k] = __builtin_popcount(k);
  }
  if (sym.count("SHLT")) {                                                // V2: tablas de desplazamiento y bit mas bajo
    for (int t = 0; t < 8; t++)
      for (int v = 0; v < 256; v++) { mem[S("SHLT") + t * 256 + v] = (v << t) & 255; mem[S("SHRT") + t * 256 + v] = v >> t; }
    if (sym.count("CTZ4")) for (int n = 1; n < 16; n++) mem[S("CTZ4") + n] = __builtin_ctz(n);
    if (sym.count("FFMASK")) for (int i = 0; i < 8; i++) mem[S("FFMASK") + i] = 0xFF;   // mascara llena (constante del programa)
  }
  if (sym.count("DOFFL"))                                                // formato B: desplazamiento del pixel de salida p en su fila: (p >> 3) * 40 + ((p & 7) >> 1)
    for (int p = 0; p < 64; p++) { int off = (p >> 3) * 40 + ((p & 7) >> 1); mem[S("DOFFL") + p] = off & 255; mem[S("DOFFH") + p] = off >> 8; }
  if (sym.count("XFT")) {                                                    // escala4: tablas de cambio de mitad (forma = origen_bajo * 2 + destino_bajo)
    for (int v = 0; v < 256; v++) {
      mem[S("XFT") + v] = v & 0xF0; mem[S("XFT") + 256 + v] = v >> 4; mem[S("XFT") + 512 + v] = (v & 0x0F) << 4; mem[S("XFT") + 768 + v] = v & 0x0F;
    }
    mem[S("SRCBUF") + 4] = 0;
    wr(S("V_SCW"), getenv("SCW") ? atoi(getenv("SCW")) : 3);
    wr(S("V_SCH"), getenv("SCH") ? atoi(getenv("SCH")) : 6);
  }
  do_prof = getenv("PROFILE") != nullptr;
  z80_init(); z80_reset();
  int tab_off = blob[1] | (blob[2] << 8);
  FILE* c = fopen((dir + "/casos.txt").c_str(), "r");
  if (!c) { printf("no puedo leer casos.txt\n"); return 2; }
  static char buf[20000];
  int nok = 0, nbad = 0;
  std::map<int, std::pair<long long, int>> t_setup, t_frame;          // por escala: (suma, cuantos)
  std::map<int, long long> t_frame_max;
  int last_scale = -1;
  std::vector<std::string> lines_all;
  while (fgets(buf, sizeof buf, c)) lines_all.push_back(buf);
  if (getenv("SORT"))                                                    // SORT=1: los casos agrupados por escala (varias posturas seguidas a la misma escala, como al andar)
    std::stable_sort(lines_all.begin(), lines_all.end(), [](const std::string& a, const std::string& b) {
      int fa, sa, fb, sb;
      sscanf(a.c_str(), "%d %d", &fa, &sa); sscanf(b.c_str(), "%d %d", &fb, &sb);
      return sa < sb;
    });
  for (auto& ln : lines_all) {
    strncpy(buf, ln.c_str(), sizeof buf - 1);
    int fo, sc;
    char hex[19000];
    if (sscanf(buf, "%d %d %18999s", &fo, &sc, hex) != 3) continue;
    std::vector<uint8_t> exp;
    for (size_t i = 0; hex[i] && hex[i + 1]; i += 2) { unsigned v; sscanf(hex + i, "%2x", &v); exp.push_back(v); }
    wr(S("V_SX"), sc); wr(S("V_SY"), sc); wr(S("V_XI0"), 0); wr(S("V_YI0"), 0);
    if (sc != last_scale) {
      long long ts = run(S("SETUP"));
      t_setup[sc].first += ts; t_setup[sc].second++;
      last_scale = sc;
    }
    int fp = S("BLOB") + fo;
    wr(S("V_FPTR"), fp & 255); wr(S("V_FPTR") + 1, fp >> 8);
    wr(S("V_TAB"), tab_off & 255); wr(S("V_TAB") + 1, tab_off >> 8);
    wr(S("V_BASE"), S("BLOB") & 255); wr(S("V_BASE") + 1, S("BLOB") >> 8);
    memset(mem + S("DEST"), 0xEE, 2048);                                  // se comprueba que la rutina pone a cero lo que usa
    long long tf = run(S("SCALE_FRAME"));
    t_frame[sc].first += tf; t_frame[sc].second++;
    t_frame_max[sc] = std::max(t_frame_max[sc], tf);
    bool ok = memcmp(mem + S("DEST"), exp.data(), exp.size()) == 0;
    if (ok) nok++; else {
      nbad++;
      if (nbad <= 30) {
        printf("DISTINTO: fotograma @%d escala %d (%zu bytes)\n", fo, sc, exp.size());
        for (size_t i = 0; i < exp.size(); i++) if (mem[S("DEST") + i] != exp[i]) { printf("  primer byte distinto en %zu: Z80 %02X, referencia %02X\n", i, mem[S("DEST") + i], exp[i]); break; }
      }
    }
    if (getenv("DUMPFO") && atoi(getenv("DUMPFO")) == fo && atoi(getenv("DUMPSC")) == sc) {
      printf("Z80:  "); for (size_t i = 0; i < exp.size(); i++) printf("%02X ", mem[S("DEST") + i]); printf("\n");
      printf("ref:  "); for (size_t i = 0; i < exp.size(); i++) printf("%02X ", exp[i]); printf("\n");
    }
    if (getenv("DUMPADDR") && atoi(getenv("DUMPFO")) == fo && atoi(getenv("DUMPSC")) == sc) {
      int ad = (int)strtol(getenv("DUMPADDR"), 0, 16), ln = atoi(getenv("DUMPLEN"));
      printf("MEM %04X: ", ad); for (int i = 0; i < ln; i++) printf("%02X ", mem[ad + i]); printf("\n");
    }
    if (getenv("DUMPTAB") && atoi(getenv("DUMPFO")) == fo && atoi(getenv("DUMPSC")) == sc) {
      printf("ROWMAP: "); for (int i = 0; i < 48; i++) printf("%02X ", mem[S("ROWMAP") + i]); printf("\n");
      printf("DROWL:  "); for (int i = 0; i < 24; i++) printf("%02X ", mem[S("DROWL") + i]); printf("\n");
      printf("DROWH:  "); for (int i = 0; i < 24; i++) printf("%02X ", mem[S("DROWL") + 256 + i]); printf("\n");
      printf("K: "); for (int i = 0; i < 4; i++) printf("%02X ", mem[S("T_K") + i]); printf(" N: "); for (int i = 0; i < 4; i++) printf("%02X ", mem[S("T_N") + i]);
      printf(" PREF: "); for (int i = 0; i < 9; i++) printf("%02X ", mem[S("T_PREF") + i]); printf(" T: "); for (int i = 0; i < 4; i++) printf("%02X ", mem[S("T_T") + i]);
      printf(" HPREF: "); for (int i = 0; i < 9; i++) printf("%02X ", mem[S("T_HPREF") + i]); printf("\n");
    }
    last_scale = sc;
    // los casos vienen agrupados por fotograma: SETUP otra vez en la escala siguiente (la rutina cambia las tablas por escala)
  }
  fclose(c);
  if (do_prof) {
    std::vector<std::pair<int, std::string>> labs;
    for (auto& kv : sym) if (kv.second >= 0x4200 && kv.second < 0x7E00) labs.push_back({kv.second, kv.first});
    std::sort(labs.begin(), labs.end());
    std::map<std::string, long long> by;
    long long tot = 0;
    for (int a = 0x4200; a < 0x7E00; a++) if (prof[a]) {
      auto it = std::upper_bound(labs.begin(), labs.end(), std::make_pair(a, std::string("\xff")));
      std::string nm = it == labs.begin() ? "?" : (it - 1)->second;
      by[nm] += prof[a]; tot += prof[a];
    }
    std::vector<std::pair<long long, std::string>> v;
    for (auto& kv : by) v.push_back({kv.second, kv.first});
    std::sort(v.rbegin(), v.rend());
    printf("PERFIL (todos los casos; total %lld T):\n", tot);
    for (size_t i = 0; i < v.size() && i < 22; i++) printf("  %-10s %10lld  %5.1f %%\n", v[i].second.c_str(), v[i].first, 100.0 * v[i].first / tot);
  }
  printf("%d casos iguales, %d distintos\n", nok, nbad);
  printf("escala  SETUP(T)   fotograma: medio(T)  max(T)   en ms a 3,25 MHz (medio)\n");
  for (auto& kv : t_frame) {
    int sc = kv.first;
    double avg = (double)kv.second.first / kv.second.second;
    long long setup = t_setup.count(sc) ? t_setup[sc].first / t_setup[sc].second : 0;
    printf("%5d  %8lld  %12.0f %9lld  %8.2f\n", sc, setup, avg, t_frame_max[sc], avg / 3250.0);
  }
  return nbad ? 1 : 0;
}
