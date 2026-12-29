// The circuit tested on the board (Vold) and the one built from generated filters (Vnew) side by side: same tables, same pixels, same pauses, every output compared on every clock.
#include "Vold.h"
#include "Vnew.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstdint>
static uint64_t s=88172645463325252ULL; static uint32_t R(){ s^=s<<13; s^=s>>7; s^=s<<17; return s>>16; }
int main(int c,char**v){ int F=atoi(v[1]); s^=(uint64_t)atoi(v[2])<<40; Vold a; Vnew b; long cmp=0,bad=0,en=0,marks=0,ovf=0,in=0,px=0,idle=0,last=-1; static uint8_t im[H][W][3];
 auto ck=[&](){ a.clk=b.clk=0; a.eval(); b.eval(); a.clk=b.clk=1; a.eval(); b.eval(); cmp++; if(a.en){ if(a.sofo){ in=long(W)*H; } } bool df=a.rgbo!=b.rgbo||a.sofo!=b.sofo; if(in>0){ if(a.en){ px++; in--; } bad+=df; } else if(df){ idle++; last=en; } marks+=b.sofo&&a.en; ovf+=a.ovf; if(a.en) en++; };
#define SET(p,q) a.p=b.p=(q)
 SET(en,0); SET(sof,0); SET(cwe,0); SET(rgb,0);
 for(int f=0;f<F;f++){ int kt=f%5, ki=(f/5)%6;
  for(int t=0;t<3;t++) for(int i=0;i<256;i++){ SET(cwe,1); SET(ca,t*256+i); SET(cd, kt==0?256:kt==1?R()%65536:256+R()%2048); ck(); }
  for(int t=3;t<6;t++) for(int i=0;i<168;i++){ int d=i>>3; SET(ca,t*256+i); SET(cd, kt==0?R()%9:kt==1?0:kt==2?(d<int(R()%20)?0:8):kt==3?(d<6?0:d<12?R()%4:4+R()%5):R()%8); ck(); }
  SET(cwe,0); int p=1+R()%16, m=R()%256, n=1+R()%60;
  for(int y=0;y<H;y++) for(int x=0;x<W;x++) for(int k=0;k<3;k++) im[y][x][k]= ki==0?R():ki==1?(((x/p+y/p)&1)?255:0):ki==2?((R()&1)?255:0):ki==3?(uint8_t)(std::min(255,std::max(0,(int)(m+(x>W/2?60:-60)+R()%n)))):ki==4?((x/p&1)^(k==1)?255:0):(uint8_t)(x*255/W+R()%4);
  long tot=long(W)*H, pad=(f%3==2)?tot+0:60L*W+4000; bool stall=f&1;                       // every third image is followed by a full image of random empty pixels
  for(long i=0;i<tot+pad;){ bool e=!stall||(R()&3); SET(en,e); if(i<tot){ uint8_t*q=im[i/W][i%W]; SET(rgb,q[0]<<16|q[1]<<8|q[2]); SET(sof,i==0);} else { SET(rgb,R()&0xffffff); SET(sof,0);} ck(); if(e) i++; }
  SET(en,0); }
 printf("images %d of %dx%d, clocks compared %ld, enabled clocks %ld, image marks %ld, image pixels compared %ld, clocks with a difference inside images %ld, outside images %ld (last at enabled clock %ld), overflow flags in the tested circuit %ld\n",F,W,H,cmp,en,marks,px,bad,idle,last,ovf); return bad!=0; }
