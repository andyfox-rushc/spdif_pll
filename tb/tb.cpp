// Testbench: jittery S/PDIF source + behavioural fractional-N PLL.
// With -DMMCM the PLL is an ideal MMCM steered by phase steps, plus optional
// white edge jitter (an assumption, not a device figure).
// args: name ppm jit_hz jit_UIpp rand_ns rate44 seconds dropout(0/1) [mmcm_jitter_ps [min_atten_dB [max_tie_ps]]]
//   mmcm_jitter_ps is ignored without -DMMCM (pass 0 as a placeholder).
//   min_atten_dB > 0: fail unless the jit_hz tone is attenuated by at least that much.
//   max_tie_ps > 0: fail if the rms TIE above 100 Hz exceeds it. 0 = no limit.
#ifdef MMCM
#include "Vspdif_mmcm_core.h"
typedef Vspdif_mmcm_core Dut;
#else
#include "Vspdif_clock_cleaner.h"
typedef Vspdif_clock_cleaner Dut;
#endif
#include "verilated.h"
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <random>
#include <vector>
#include <cstdint>
double sc_time_stamp(){return 0;}
static const double SKIP=2.0, DROP=1.6;   // settling time excluded; dropout start
int main(int c,char**v){
  if(c<9){puts("usage: tb name ppm jit_hz jit_UIpp rand_ns rate44 seconds dropout");return 2;}
  double ppm=atof(v[2]),fj=atof(v[3]),aj=atof(v[4])/2,rn=atof(v[5])*1e-9; int r44=atoi(v[6]);
  double T=atof(v[7]); int drop=atoi(v[8]);
  double minat=c>10?atof(v[10]):0, maxtie=c>11?atof(v[11]):0;
  if(minat>0&&fj<=0){puts("min_atten_dB needs a jitter tone (jit_hz > 0)");return 2;}
  double fui=(r44?5.6448e6:6.144e6)*(1+ppm*1e-6),ui=1/fui;
  std::mt19937_64 rng(1); std::normal_distribution<double> nd;
  Dut d; d.rst_n=0; d.clk=0; d.mclk=0;
#ifdef MMCM
  if(r44!=FS44){puts("rate does not match build");return 2;}
  d.psdone=0; double mj=c>9?atof(v[9])*1e-12:0, pstep=1/(56*(r44?1128.96e6:614.4e6)), shift=0, grid=1e-6; int pscnt=0,dir=0; uint64_t steps=0,sat=0,satall=0;
  std::mt19937_64 rng2(2);
#else
  d.rate_44k1=r44;
#endif
  d.spdif_in=0; d.eval();
  // source: biphase-mark frames with preambles (X/Y/Z pattern 3-UI pulses)
  const uint64_t M=1<<16; std::vector<uint8_t> tx(M); uint64_t n=0; int lvl=0,half=0,sub=0; bool one=0;
  auto gen=[&]{ int p=sub%64; if(p<8){static const int X[8]={1,1,1,0,0,0,1,0},Y[8]={1,1,1,0,0,1,0,0};
      static int inv=0; if(p==0)inv=lvl; lvl=((sub/64)&1?Y[p]:X[p])^inv; }
    else { if(!half){one=rng()&1;lvl^=1;} else if(one)lvl^=1; }
    half=(p>=7)?((p+1)&1):0; sub=(sub+1)%128; return lvl; };
  auto edgeT=[&](uint64_t k){double t=k*ui; return t+ui*aj*sin(2*M_PI*fj*t)+rn*std::max(-4.,std::min(4.,nd(rng)));};
  double tn=edgeT(0);
  // PLL: VCO frequency = fref * N through three 40 kHz poles
  const double fref=12.5e6,a=1-exp(-2*M_PI*40e3/fref); double f1=31,f2=31,f3=31; 
  double mph=0,mT=0; double mper=1/(fref*31/16), tm=1e-6; bool mhi=0;
  std::vector<double> rec; uint64_t mc=0; std::vector<uint8_t> rx; bool al=false; uint64_t off=0,errs=0,chk=0;
  double trk=-1; int slips=0; std::vector<double> evs; double lastp=0;
  uint64_t N=(uint64_t)(T*100e6);
  for(uint64_t i=0;i<N;i++){
    double t=i*10e-9;
    if(i==20)d.rst_n=1;
    while(tm<t){ // clean-clock edges before this clk edge
      mhi=!mhi; d.mclk=mhi; d.eval();
      if(mhi){ mc++;
        if(trk>0&&t>trk+SKIP&&mc%512==0)rec.push_back(tm);
        if(d.spdif_out_stb&&d.tracking){ // data integrity
          rx.push_back(d.spdif_out);
          if(!al&&rx.size()==256){ for(uint64_t o=0;o<2000&&!al;o++){ bool ok=true; for(int k=0;k<256&&ok;k++) ok=rx[255-k]==tx[(n-1-o-k)%M]; if(ok){al=true;off=n-1-o+1;} } rx.clear(); if(!al)errs++; }
          else if(al){ errs+=rx[0]!=tx[off%M]; off++; chk++; rx.clear(); } } }
#ifdef MMCM
      grid+=0.5/(r44?22.5792e6:24.576e6); tm=grid+shift+(mj>0?mj*nd(rng2):0); }
#else
      tm+=0.5*mper; }
#endif
    if(tn<=t){ bool dead=drop&&t>DROP&&t<DROP+0.2; int b=gen(); tx[n%M]=b; n++; if(!dead)d.spdif_in=b; tn=edgeT(n); }
    d.clk=1; d.eval();
    if(d.tracking&&trk<0){trk=t;} if(!d.tracking&&trk>0){trk=-1;rec.clear();al=false;rx.clear();}
    slips+=d.slip;
#ifdef MMCM
    // PSDONE 12 PSCLK cycles after PSEN; the phase has moved by then
    d.psdone=0; if(pscnt&&--pscnt==0){d.psdone=1;shift+=dir*pstep;steps++;}
    if(d.psen){ if(pscnt){puts("PSEN while busy");return 1;} pscnt=12; dir=d.psincdec?1:-1; }
    satall+=d.steer_sat; if(trk>0&&t>trk+SKIP)sat+=d.steer_sat;
#else
    if(d.ref_en){ f1+=a*(d.div_n-f1); f2+=a*(f1-f2); f3+=a*(f2-f3); mper=16/(fref*f3); }
#endif
    d.clk=0; d.eval();
  }
  // analysis: TIE against best-fit quadratic (removes slow settling), Hann-windowed tone
  size_t L=rec.size(); if(L<1000){
#ifdef MMCM
    printf("steer_sat cycles=%llu ",(unsigned long long)satall);
#endif
    printf("%-10s NOT TRACKING slips=%d\n",v[1],slips);return 1;}
  auto fit=[&](int ord){ std::vector<double> y(rec); int m=ord+1; std::vector<std::vector<double>> q(m,std::vector<double>(L));
    for(int p=0;p<m;p++){ for(size_t i=0;i<L;i++)q[p][i]=p?q[p-1][i]*(2.0*i/(L-1)-1):1; for(int rep=0;rep<2;rep++)for(int r=0;r<p;r++){double s=0;for(size_t i=0;i<L;i++)s+=q[p][i]*q[r][i];for(size_t i=0;i<L;i++)q[p][i]-=s*q[r][i];}
      double s=0;for(double x:q[p])s+=x*x;s=sqrt(s);for(double&x:q[p])x/=s; }
    for(int rep=0;rep<2;rep++)for(int p=0;p<m;p++){double s=0;for(size_t i=0;i<L;i++)s+=q[p][i]*y[i];for(size_t i=0;i<L;i++)y[i]-=s*q[p][i];} return y;};
  auto y=fit(2); double fs=(L-1)/(rec[L-1]-rec[0]);
  auto tone=[&](double f){double I=0,Q=0,W=0;for(size_t i=0;i<L;i++){double w=.5-.5*cos(2*M_PI*i/(L-1));W+=w;I+=w*y[i]*cos(2*M_PI*f*rec[i]);Q+=w*y[i]*sin(2*M_PI*f*rec[i]);}return 2*sqrt(I*I+Q*Q)/W;};
  // rms above 100 Hz: 4th-order Butterworth high-pass (two biquads, Q 0.5412 and 1.3066),
  // -3 dB at 100 Hz, about -104 dB at 5 Hz; the first L/10 samples (filter settling) are skipped
  double s=0; size_t cnt=0;
  { double w=2*M_PI*100/fs, cw=cos(w), sw=sin(w), Q[2]={0.54119610,1.30656296}, b[2][3], a[2][3], z[2][4]={};
    for(int j=0;j<2;j++){ double al=sw/(2*Q[j]), a0=1+al;
      b[j][0]=(1+cw)/2/a0; b[j][1]=-(1+cw)/a0; b[j][2]=(1+cw)/2/a0; a[j][1]=-2*cw/a0; a[j][2]=(1-al)/a0; }
    for(size_t i=0;i<L;i++){ double x=y[i];
      for(int j=0;j<2;j++){ double o=b[j][0]*x+b[j][1]*z[j][0]+b[j][2]*z[j][1]-a[j][1]*z[j][2]-a[j][2]*z[j][3];
        z[j][1]=z[j][0]; z[j][0]=x; z[j][3]=z[j][2]; z[j][2]=o; x=o; }
      if(i>L/10){s+=x*x;cnt++;} } }
  double rt=0;for(double x:y)rt+=x*x;
  double in=aj*ui,out=fj>0?tone(fj):0;
  double fo=fs*512, fe=fui*4;
  printf("%-10s freq_err=%+.4fppm slips=%d bits=%llu errs=%llu | TIE total=%.1fps >100Hz=%.1fps",v[1],(fo/fe-1)*1e6,slips,(unsigned long long)chk,(unsigned long long)errs,sqrt(rt/L)*1e12,sqrt(s/cnt)*1e12);
  double att=fj>0?-20*log10(out/in):0; bool attfail=minat>0&&!(att>=minat);
  if(fj>0)printf(" | tone %gHz in=%.1fns pk out=%.3fps pk atten=%.1fdB",fj,in*1e9,out*1e12,-att);
  if(minat>0)printf(attfail?" ATTEN FAIL (limit %.1fdB)":" (limit %.1fdB)",minat);
  double tie100=sqrt(s/cnt)*1e12; bool tiefail=maxtie>0&&!(tie100<=maxtie);
  if(maxtie>0)printf(tiefail?" | TIE>100Hz FAIL (%.1fps, limit %.1fps)":" | TIE>100Hz %.1fps (limit %.1fps)",tie100,maxtie);
#ifdef MMCM
  printf(" | steps=%llu sat=%llu",(unsigned long long)steps,(unsigned long long)sat);
  if(sat){puts("");return 1;}
#endif
  puts(""); return (errs||!al||slips||attfail||tiefail)?1:0;
}
