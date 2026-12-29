// Independent test of ragf4_axis version 5: still mode, video mode, and changes between them. usage: sim W H stall% params
#include "Vragf4_axis.h"
#include "verilated.h"
#include "Vragf4_axis___024root.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
#include <string>
using namespace std; typedef unsigned char u8; typedef unsigned long long u64;
static Vragf4_axis*d; static u64 cyc=0; static void lo(){d->aclk=0;d->eval();} static FILE*lg=fopen("trace.csv","w"); static void hi(){static int o[7]={-1,-1,-1,-1,-1,-1,-1};auto*r=d->rootp;int s=r->ragf4_axis__DOT__at__DOT__s;int n[7]={r->ragf4_axis__DOT__st,s==0?0:s<=17?1:s<=23?2:3,r->ragf4_axis__DOT__pv,r->ragf4_axis__DOT__e,d->m_axis_tvalid&d->m_axis_tready,r->ragf4_axis__DOT__at__DOT__nb,d->s_axis_tvalid&d->s_axis_tready};for(int i=0;i<7;i++)if(n[i]!=o[i]){fprintf(lg,"%llu,%d,%d\n",cyc,i,n[i]);o[i]=n[i];}d->aclk=1;d->eval();cyc++;} static void tick(){lo();hi();}
template<class T> static vector<T> rd(string f){FILE*p=fopen(f.c_str(),"rb");if(!p)exit(3);fseek(p,0,SEEK_END);size_t n=ftell(p);rewind(p);vector<T>v(n/sizeof(T));if(fread(v.data(),1,n,p)!=n)exit(2);fclose(p);return v;}
static void wr(int a,unsigned v){d->s_axi_awaddr=a*4;d->s_axi_wdata=v;d->s_axi_awvalid=d->s_axi_wvalid=1;d->s_axi_bready=1;for(;;){lo();bool r=d->s_axi_awready;hi();if(r)break;}d->s_axi_awvalid=d->s_axi_wvalid=0;tick();tick();}
static unsigned rr(int a){d->s_axi_araddr=a*4;d->s_axi_arvalid=1;d->s_axi_rready=0;tick();d->s_axi_arvalid=0;lo();unsigned v=d->s_axi_rdata;d->s_axi_rready=1;hi();d->s_axi_rready=0;return v;}
static int stall; static bool go(){return !stall||rand()%100>=stall;}
int main(int c,char**v){int W=atoi(v[1]),H=atoi(v[2]);stall=atoi(v[3]);string s=string(v[1])+"x"+v[2];size_t N=(size_t)W*H;auto x=rd<u8>(s+".x"),y=rd<u8>(s+".y"),sr=rd<u8>(s+".s");auto p=rd<unsigned>(s+".p"),net=rd<unsigned>(v[4]);size_t Ns=p[0];
 d=new Vragf4_axis;d->aresetn=0;d->s_axis_tkeep=15;for(int i=0;i<8;i++)tick();d->aresetn=1;for(int i=0;i<8;i++)tick();srand(11);printf("%s id=%08x stall=%d\n",s.c_str(),rr(3),stall);
 wr(0x710,0);for(int i=0;i<5832;i++)wr(0x711,net[i]);wr(0x712,net[5832]);wr(0x713,net[5833]);wr(0x715,net[5834]);wr(0x716,net[5835]);wr(0x714,p[1]);wr(0x702,p[0]);wr(0x703,p[2]);wr(0x700,0);
 // phases: mode, list of images. Tables in use before a video phase are those of the last image.
 struct Ph{int m;vector<int>im;};vector<Ph> ph={{1,{0,1,0}},{2,{1,0,0}}};int prev=-1;long tot=0;u64 last=0;
 for(auto&q:ph){wr(0x701,q.m);vector<pair<const u8*,size_t>> in;vector<const u8*> want;
  for(int i:q.im){if(q.m==1){in.push_back({&sr[3*Ns*i],Ns});want.push_back(&y[3*N*(i*3)]);}else want.push_back(&y[3*N*(i*2+prev)]);in.push_back({&x[3*N*i],N});prev=i;}
  size_t b=0,k=0,oi=0,ok=0;long bad=0;bool vld=false;u64 t0=cyc;
  while(oi<want.size()){if(cyc-t0>400*N){puts("TIMEOUT");return 1;}lo();if(!vld&&b<in.size())vld=go();d->s_axis_tvalid=vld;if(vld){const u8*u=in[b].first+3*k;d->s_axis_tdata=u[0]|u[1]<<8|u[2]<<16;d->s_axis_tlast=k==in[b].second-1;}
   d->m_axis_tready=go();d->eval();bool ti=vld&&d->s_axis_tready,to=d->m_axis_tvalid&&d->m_axis_tready;
   if(to){unsigned o=d->m_axis_tdata;const u8*u=want[oi]+3*ok;bad+=((o&0xffffff)!=(unsigned)(u[0]|u[1]<<8|u[2]<<16))||(d->m_axis_tlast!=(ok==N-1));if(++ok==N){printf("  mode %d image %d: wrong pixels %ld of %zu, %llu clocks since the last image\n",q.m,q.im[oi],bad,N,cyc-last);fflush(stdout);tot+=bad;bad=0;ok=0;oi++;last=cyc;}}
   if(ti){vld=false;if(++k==in[b].second){k=0;b++;}}hi();}
  // let the table computation of the last video image finish before the mode changes
  if(q.m==2){for(int i=0;i<200000&&(rr(7)>>2&3)!=2;i++);}for(int i=0;i<50;i++)tick();printf("  table clocks %u, overflow %u\n",rr(6),rr(0)>>31);}
 puts(tot?"FAIL":"PASS");return tot!=0;}
