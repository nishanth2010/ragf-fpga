// Records the control signals of the ten-stage block (random images, trained numbers left at small random values: the timing does not depend on them).
#include "Vragf4_axis.h"
#include "verilated.h"
#include "Vragf4_axis___024root.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
using namespace std; typedef unsigned long long u64;
static Vragf4_axis*d; static u64 cyc=0; static FILE*lg;
static void lo(){d->aclk=0;d->eval();}
static void hi(){static int o[7]={-1,-1,-1,-1,-1,-1,-1};auto*r=d->rootp;int s=r->ragf4_axis__DOT__at__DOT__s;
 int n[7]={r->ragf4_axis__DOT__st,s,r->ragf4_axis__DOT__pv,r->ragf4_axis__DOT__e,d->m_axis_tvalid&d->m_axis_tready,r->ragf4_axis__DOT__at__DOT__nb,d->s_axis_tvalid&d->s_axis_tready};
 for(int i=0;i<7;i++)if(n[i]!=o[i]&&!(i==1&&s<=17&&o[1]<=17&&s>0&&o[1]>0&&0)){fprintf(lg,"%llu,%d,%d\n",cyc,i,n[i]);o[i]=n[i];}
 d->aclk=1;d->eval();cyc++;}
static void tick(){lo();hi();}
static void wr(int a,unsigned v){d->s_axi_awaddr=a*4;d->s_axi_wdata=v;d->s_axi_awvalid=d->s_axi_wvalid=1;d->s_axi_bready=1;for(;;){lo();bool r=d->s_axi_awready;hi();if(r)break;}d->s_axi_awvalid=d->s_axi_wvalid=0;tick();tick();}
static unsigned rr(int a){d->s_axi_araddr=a*4;d->s_axi_arvalid=1;d->s_axi_rready=0;tick();d->s_axi_arvalid=0;lo();unsigned v=d->s_axi_rdata;d->s_axi_rready=1;hi();d->s_axi_rready=0;return v;}
int main(int c,char**v){int W=atoi(v[1]),H=atoi(v[2]),pitch=atoi(v[3]),strips=atoi(v[4]),first=atoi(v[5]);size_t N=(size_t)W*H,Ns=(size_t)strips*8*W;lg=fopen("trace.csv","w");
 d=new Vragf4_axis;d->aresetn=0;d->s_axis_tkeep=15;for(int i=0;i<8;i++)tick();d->aresetn=1;for(int i=0;i<8;i++)tick();srand(3);printf("id %08x\n",rr(3));
 wr(0x710,0);for(int i=0;i<3882;i++)wr(0x711,rand()&0x3f);for(int i=0;i<1008;i++)wr(0x713,rand()&0x77777777);wr(0x712,0x666);wr(0x714,(1u<<30)/Ns);wr(0x715,0x01000100);wr(0x716,0x01000100);for(int i=0;i<6;i++)wr(0x717+i,0x100);
 wr(0x702,Ns);wr(0x703,(unsigned)strips<<22|pitch<<11|first);wr(0x700,0);printf("Ns %zu\n",Ns);
 for(int m=1;m<=2;m++){wr(0x701,m);printf("mode %d starts at %llu\n",m,cyc);u64 last=cyc;int im=3;size_t total=im*(N+(m==1?Ns:0)),k=0,o=0;d->m_axis_tready=1;d->s_axis_tvalid=1;
  while(o<im*N){lo();d->s_axis_tvalid=k<total;d->s_axis_tdata=(k*2654435761u>>12)&0x1f1f1f;d->eval();bool ti=d->s_axis_tvalid&&d->s_axis_tready,to=d->m_axis_tvalid;if(to){if(o%N==0)printf(" image %zu first output at %llu\n",o/N,cyc);o++;if(o%N==0){printf(" image %zu out, %llu clocks since the last\n",o/N,cyc-last);last=cyc;}}hi();if(ti)k++;if(cyc>60000000){puts("TIMEOUT");return 1;}}
  d->s_axis_tvalid=0;for(int i=0;i<40000;i++)tick();printf(" table clocks %u\n",rr(6));}
 fclose(lg);return 0;}
