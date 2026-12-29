// frames.bin: int32 n, then per pixel int16 x, uint8 ee, uint8 es. out.bin: int32 y per pixel. argv: stall(0/1)
#include "Vdut.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
int main(int c,char**v){ const int W=TW,H=TH; bool stall=atoi(v[3]); FILE*f=fopen(v[1],"rb"); int n; if(fread(&n,4,1,f)!=1) return 1; std::vector<unsigned char> b(size_t(n)*W*H*4); if(fread(b.data(),1,b.size(),f)!=b.size()) return 1; fclose(f);
 Vdut d; FILE*o=fopen(v[2],"wb"); size_t N=size_t(n)*W*H,i=0,got=0; long en=0,t_first=-1; int bad=0; unsigned r=1; bool on=false; size_t pos=0;
 // garbage before the first frame
 for(long t=0;got<N&&t<long(N)*4+4000000;t++){ r=r*1103515245u+12345u; bool e=!stall||((r>>16)&3); d.en=e; bool pre=en<40; bool have=!pre&&i<N;
  if(have){ short x=*(short*)&b[4*i]; d.x=x; d.e_east=b[4*i+2]; d.e_south=b[4*i+3]; d.first=(i%(W*H)==0);} else { d.x=r>>20; d.e_east=(r>>10)&15; d.e_south=(r>>5)&15; d.first=0; }
  d.clk=0; d.eval();
  if(e){ if(d.first_o){ if(on&&pos!=0) bad++; on=true; pos=0; if(t_first<0) t_first=en-40; }
   if(on){ int y=d.y; y=(y<<(31-YMSB))>>(31-YMSB); fwrite(&y,4,1,o); got++; pos=(pos+1)%(W*H); } }
  d.clk=1; d.eval(); if(e){ if(have) i++; en++; } }
 fclose(o); printf("pixels %zu of %zu, latency %ld, frame marks wrong %d\n",got,N,t_first,bad); return 0; }
