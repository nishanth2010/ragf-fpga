// batch: for each job "imgfile stripsfile Ns outfile" (stdin) send sampled rows then image in mode 1, write output and measured noise
#include "Vragf4_axis.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
#include <string>
using namespace std; typedef unsigned char u8;
static Vragf4_axis*d; static void lo(){d->aclk=0;d->eval();} static void hi(){d->aclk=1;d->eval();} static void tick(){lo();hi();}
template<class T> static vector<T> rd(string f){FILE*p=fopen(f.c_str(),"rb");if(!p)exit(3);fseek(p,0,SEEK_END);size_t n=ftell(p);rewind(p);vector<T>v(n/sizeof(T));if(fread(v.data(),1,n,p)!=n)exit(2);fclose(p);return v;}
static void wr(int a,unsigned v){d->s_axi_awaddr=a*4;d->s_axi_wdata=v;d->s_axi_awvalid=d->s_axi_wvalid=1;d->s_axi_bready=1;for(;;){lo();bool r=d->s_axi_awready;hi();if(r)break;}d->s_axi_awvalid=d->s_axi_wvalid=0;tick();tick();}
static unsigned rr(int a){d->s_axi_araddr=a*4;d->s_axi_arvalid=1;d->s_axi_rready=0;tick();d->s_axi_arvalid=0;lo();unsigned v=d->s_axi_rdata;d->s_axi_rready=1;hi();d->s_axi_rready=0;return v;}
int main(int c,char**v){auto net=rd<unsigned>(v[1]);size_t N=240000;d=new Vragf4_axis;d->aresetn=0;d->s_axis_tkeep=15;for(int i=0;i<8;i++)tick();d->aresetn=1;for(int i=0;i<8;i++)tick();
 wr(0x710,0);for(int i=0;i<5868;i++)wr(0x711,net[i]);wr(0x712,net[5868]);wr(0x713,net[5869]);wr(0x715,net[5870]);wr(0x716,net[5871]);wr(0x700,0);wr(0x701,1);
 char a[300],b[300],o[300];while(scanf("%299s %299s %299s",a,b,o)==3){auto x=rd<u8>(a),s=rd<u8>(b);size_t Ns=s.size()/3;wr(0x714,(unsigned)(((1ull<<34)/Ns+1)>>1));wr(0x702,Ns);
  s.insert(s.end(),x.begin(),x.end());vector<u8> y(3*N);size_t k=0,ok=0,T=Ns+N;d->m_axis_tready=1;
  while(ok<N){lo();d->s_axis_tvalid=k<T;if(k<T){const u8*u=&s[3*k];d->s_axis_tdata=u[0]|u[1]<<8|u[2]<<16;d->s_axis_tlast=(k==Ns-1||k==T-1);}d->eval();if(k<T&&d->s_axis_tready)k++;if(d->m_axis_tvalid){unsigned q=d->m_axis_tdata;y[3*ok]=q;y[3*ok+1]=q>>8;y[3*ok+2]=q>>16;ok++;}hi();}
  for(int i=0;i<50;i++)tick();FILE*f=fopen(o,"wb");fwrite(y.data(),1,3*N,f);fclose(f);printf("%s %08x %08x ovf %u\n",o,rr(4),rr(5),rr(0)>>31);fflush(stdout);}}
