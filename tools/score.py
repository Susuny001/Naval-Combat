"""Deterministic original Tidefront score. Requires numpy, scipy and ffmpeg."""
from pathlib import Path
import io, subprocess, wave
import numpy as np
from scipy import signal
R=44100
TAU=2*np.pi
OUT=Path(__file__).resolve().parents[1]/'game/audio'
rng=np.random.default_rng(19677)
def time(d): return np.arange(round(d*R))/R
def hz(n): return 440*2**((n-69)/12)
def osc(f,t): return np.sin(TAU*f*t)
def noise(t,lo,hi):
    return signal.sosfilt(signal.butter(2,(lo,hi),fs=R,btype='bandpass',output='sos'),rng.normal(size=t.size))
def env(t,a=.008,r=.06): return np.minimum(1,t/a)*np.minimum(1,(t[-1]-t)/r)
def tine(n,d):
    t=time(d); f=hz(n); y=np.zeros_like(t)
    for k,g in enumerate((1,.35,.19,.12,.09,.05,.026),1):
        for det in (-.0014,.0014):
            y+=.5*g*osc(f*k*(1+det+k*k*.000036),t)*np.exp(-t*(1.75+k*.82))
    return (y+noise(t,380,6000)*.12*np.exp(-48*t))*env(t,.004,.09)
def bow(n,d):
    t=time(d); f=hz(n)
    y=sum(np.sin(TAU*f*k*(1+det)*t+.12*k*osc(v,t))/k**1.55 for k in range(1,7) for det,v in ((-.0029,4.7),(.0032,5.1),(0,4.5)))/3
    return (y+.12*noise(t,340,1900))*np.sin(np.pi*np.clip(t/d,0,1))**.81
def impact(d,start,end):
    t=time(d); p=end*t+(start-end)*.071*(1-np.exp(-t/.071))
    return np.sin(TAU*p)*np.exp(-t*9)*env(t,.002,.06)
def pcm(y,peak):
    y=y/(max(1e-10,np.max(np.abs(y))))*peak
    return np.int16(y*32767).tobytes()
def wav(data,channels):
    f=io.BytesIO()
    with wave.open(f,'wb') as w: w.setparams((channels,2,R,0,'NONE','not compressed')); w.writeframes(data)
    return f.getvalue()
def score():
    bar=2.88; beat=bar/4; N=round(R*bar*20); bus=np.zeros((N,2))
    def add(y,s,g,p=0):
        i=(round(s*R)+np.arange(y.size))%N
        bus[i,0]+=y*g*np.cos((p+1)*np.pi/4)
        bus[i,1]+=y*g*np.sin((p+1)*np.pi/4)
    chords=[(38,53,57,60,64),(34,53,57,60,62),(41,53,55,57,60),(36,52,55,59,62),
            (38,53,57,60,64),(34,53,57,60,65),(43,50,57,58,62),(33,52,55,61,64),
            (38,57,60,64,65),(34,53,57,60,65),(41,55,57,60,64),(36,52,55,59,62),
            (43,53,57,58,62),(34,53,57,60,65),(38,53,57,60,64),(33,52,55,61,64),
            (38,53,57,60,64),(34,53,57,60,62),(43,50,53,58,62),(33,52,55,57,64)]
    lead=[
        (0,[(0,69),(1.5,72),(2.5,76),(3.25,74)]),(1,[(1,69),(2.75,65)]),
        (2,[(0,67),(1.5,69),(3,72)]),(3,[(1.5,64)]),
        (4,[(0,69),(1.5,72),(2.5,76),(3.5,77)]),(5,[(1,74),(2.75,72)]),
        (6,[(0,70),(1.75,69),(3,74)]),(7,[(0,73),(2.5,76)]),
        (8,[(0,81),(1.5,84),(2.5,88),(3.25,89)]),(9,[(1,84),(2.75,81)]),
        (10,[(0,79),(1.5,81),(3,84)]),(11,[(1.5,76),(3,74)]),
        (12,[(0,77),(1.5,81),(2.5,82)]),(13,[(0.5,84),(2.5,81)]),
        (14,[(0,76),(1.5,77),(2.5,81)]),(15,[(1,73),(2.75,76)]),
        (16,[(0,69),(1.5,72),(2.5,76)]),(17,[(1,74),(2.75,69)]),
        (18,[(0,70),(2.5,67)]),(19,[(1.5,64)])]
    for b,ch in enumerate(chords):
        s=b*bar; energy=[.48,.54,.6,.66,.72,.8,.84,.92,1.,1.12,1.12,1.1,1.12,1.02,.96,.81,.67,.6,.52,.48][b]
        for k,n in enumerate(ch):
            add(bow(n,bar+.96),s-.48,energy*(.15 if k==0 else .037),(-.67,-.62,.57,-.29,.7)[k])
        add(tine(ch[0]+12,2.7),s,.19*energy,-.1)
        if 4<=b<=16:
            for j in range(8):
                if j in (2,6): continue
                add(tine(ch[[1,3,2,4,1,2,4,3][j]]+12,1.2),s+j*beat/2,.056*energy,(-1)**j*.33)
            for j in ([0,2.5] if 7<=b<=14 else [0]):
                at=s+j*beat; add(impact(.7,98,40),at,.10*energy)
                tt=time(.7); add(noise(tt,55,230)*np.exp(-tt*10)*env(tt),at,.13*energy)
        if 8<=b<=15:
            n=(74,74,72,71,70,72,69,73)[b-8]
            add(bow(n,bar+.45),s-.15,.085*energy,.5)
        if b in (3,7,11,15,19):
            tt=time(2.35); add(noise(tt,270,2900)*np.sin(np.pi*tt/tt[-1])**2,s+1.55,.048*energy,.2)
    for b, notes in lead:
        for j,n in notes:
            y=tine(n,2.9); s=b*bar+beat*j+float(rng.uniform(-.012,.012))
            add(y,s,.19 if n<79 else .143,-.18)
            add(y,s+.267,.045,.68)
            add(y,s+.54,.026,-.68)
    tt=np.arange(N)/R
    for c in range(2):
        a=rng.normal(size=N); f=np.fft.rfftfreq(N,1/R)
        a=np.fft.irfft(np.fft.rfft(a)*(1-np.exp(-(f/38)**4))*np.exp(-(f/(440+c*120))**1.45),n=N)
        bus[:,c]+=.071*a*(1+.55*osc(9/(N/R),tt+c*.64)+.21*osc(17/(N/R),tt))
    dry=bus.copy()
    for dt,g,swap in ((.039,.107,True),(.069,.082,False),(.111,.064,True),(.181,.045,False),(.241,.039,True),(.367,.027,False),(.509,.021,True)):
        bus+=g*np.roll(dry[:,::-1] if swap else dry,round(dt*R),axis=0)
    bus=.52*np.tanh(bus*1.35)
    assert np.max(np.abs(bus[0]-bus[-1]))<.025
    subprocess.run(['ffmpeg','-v','error','-y','-f','wav','-i','pipe:0','-c:a','libvorbis','-q:a','4',str(OUT/'music.ogg')],input=wav(pcm(bus,.77),2),check=True)
def effects():
    def sweep(d,f1,f2):
        t=time(d); f=(f2-f1)/d
        return np.sin(TAU*(f1*t+.5*f*t*t))*env(t,.01,.07)*np.exp(-t*5)
    def chord(d,notes,spacing,scale=.6):
        y=np.zeros(time(d).size)
        for i,n in enumerate(notes):
            s=round(i*spacing*R); a=tine(n,(y.size-s)/R)
            y[s:]+=a*(scale if i==0 else 1)
        return y
    def foam(d,lo,hi,decay):
        t=time(d); return noise(t,lo,hi)*np.exp(-t*decay)*env(t,.009,.05)
    t=time(.64)
    splash=foam(.64,180,6900,6)*(.72+.25*osc(12,t))+.42*foam(.64,90,800,5)
    for at,nn in ((.035,1260),(.103,855),(.192,640),(.241,535)):
        k=round(at*R); u=time(.64)[k:]-at; splash[k:]+=.046*osc(nn,u)*np.exp(-u*41)
    sounds={
      'tap':(.34,.65*tine(88,.105)+.8*foam(.105,440,4200,70)),
      'select':(.42,chord(.26,[76,88],.045)),
      'buy':(.53,chord(.52,[60,67,76,79],.059)+.195*foam(.52,250,5200,31)),
      'move':(.39,.24*sweep(.31,580,145)+.32*foam(.31,140,1800,12)+.07*tine(69,.31)),
      'shot':(.78,.83*impact(.5,170,57)+.85*foam(.5,360,5100,28)+.84*foam(.5,85,540,13)),
      'splash':(.67,splash),
      'burst':(.82,impact(.97,98,31)+1.35*foam(.97,60,440,6)+.75*foam(.97,380,6600,17)),
      'capture':(.58,chord(1.3,[62,69,72,76,81],.11)+.21*bow(50,1.3)),
      'supply':(.44,chord(.72,[69,74,81],.088)+.23*sweep(.72,190,340)),
      'win':(.62,chord(2.8,[50,57,62,66,69,74,78,81],.135)+.49*bow(50,2.8)+.24*bow(69,2.8)),
      'loss':(.56,chord(2.65,[69,65,64,58,50],.19)+.48*bow(38,2.65)+.22*bow(58,2.65))}
    for name,(peak,y) in sounds.items(): (OUT/(name+'.wav')).write_bytes(wav(pcm(y,peak),1))
if __name__=='__main__':
    score(); effects()
