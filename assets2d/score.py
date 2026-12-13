"""48 kHz stereo. Re-run with system Python and numpy/scipy, no web service."""
from pathlib import Path
import numpy as np, math, json
from scipy.io import wavfile
src=Path(__file__).resolve().parent
R=48000
mix=np.zeros((round(R*52),2))
def put(t,v,pan=0):
 i=round(t*R);k=min(len(v),len(mix)-i)
 if k>0:mix[i:i+k]+=v[:k,None]*np.array([np.sqrt(1-pan),np.sqrt(1+pan)])
def note(t,midi,vol,length=4,pan=0,soft=False):
 x=np.arange(int(R*length))/R;f=440*2**((midi-69)/12)
 y=0
 for i,w in enumerate([1,.35,.18,.059,.027,.016] if not soft else [1,.24,.075],1):
  a=2*np.pi*f*i*(1+.00012*i*i)*x
  y+=w*(.66*np.sin(a)+.34*np.sin(a*1.0019))*np.exp(-(1.3+.68*i)*x/length)
 y*=vol*(1-np.exp(-x/(.003 if not soft else .42)))*np.minimum(1,(length-x)/(.26*length))**2
 put(t,y,pan);put(t+.173,y*.126,-pan);put(t+.387,y*.055,pan)
import subprocess, os
root=src.parent
out=root/'verification/local/cinema'
out.mkdir(exist_ok=True,parents=True)
ff=os.environ.get('FFMPEG') or root/'verification/local/intro-render/ffmpeg.exe'
def click(t,f):
 x=np.arange(4800)/R
 put(t,.096*(np.sin(6.283*f*x)+.55*np.sin(14*f*x))*np.exp(-x*92))
# Resonances follow the key at the end of its downstroke. The second and
# third hits are quieter recollections. The headset has a softer contact.
def contact(t, hz, strength, pan=0):
 x=np.arange(round(.16*R))/R
 attack=1-np.exp(-1700*x)
 body=np.sin(2*np.pi*hz*x)*np.exp(-55*x)
 tap=np.sin(2*np.pi*hz*4.37*x)*np.exp(-198*x)
 put(t,strength*attack*(body+.6*tap),pan)
for t,g in [(3.37,.113),(23,.054),(28.78,.061)]:
 contact(t+.024,623,g*.36)
 contact(t+.094,238,g)
 if t>6:contact(t+.702,345,g*.46)
contact(17.28,788,.027,-.08)
contact(30.666,185,.056,.41)
contact(34.468,198,.036,.41)
# The four-note ident is interrupted in the flashback and resolves at the title.
for t,m in [(.08,74),(.94,69),(1.8,65),(2.66,64)]:note(t,m,.044,3.62-t,-.21)
for t in [5.95,9.86,15.94,21.03,28.03,37.65,41.73,47.65]:
 click(t,270);click(t+.035,1214)
for i in range(4):click(41.8+i*.84,745 if i%2==0 else 910)
for t,ch in [(6,(38,53,57,64)),(9.9,(34,53,57,62)),(13,(41,53,60,64)),(16,(36,52,55,62)),
             (19,(34,53,57,62)),(21.2,(33,52,55,61)),(24,(38,53,57,64)),(28,(34,53,57,62)),
             (32,(41,53,60,64)),(35,(36,52,55,62)),(37.6,(34,53,57,62)),(41.7,(33,52,55,61)),(47.6,(38,50,57,64))]:
 for j,m in enumerate(ch):note(t+.08*j,m,[.037,.022,.019,.02][j],4.55,[-.1,.35,-.38,.42][j],j in [1,2])
for t,m in [(6.1,69),(7.6,65),(9.25,64),(10.2,62),(12.4,65),(13.6,69),(15.3,72),(16.6,67),(18.6,69),(20,65),(21.46,64),(22.4,61),(23.25,57),(24,62),(25,65),(26.8,69),(27.6,72),(28.8,74),(30.5,72),(31.35,69),(32.2,65),(34.2,64),(35.5,62),(37.6,65),(38.55,69),(39.45,72),(40.35,76),(41.8,74),(43.5,69),(44.36,61),(47.75,74),(48.47,69),(49.19,65),(49.91,64),(50.55,62)]:
 note(t,m,.04,min(52-t,3.1),.34*math.sin(t))
for t,f in [(3.6,55),(9.85,42),(21.1,49),(28.07,60),(37.61,52),(47.6,49)]:
 x=np.arange(2*R)/R
 put(t,.093*np.sin(2*np.pi*(f*x+1.6*(1-np.exp(-20*x))))*np.exp(-x*3.2)*np.minimum(1,x*32))
clock=np.arange(len(mix))/R
voices=[]
cues=[(.32,'hall_new_why-3',1.19),(6.38,'prologue_9',1.04),(10.12,'recording_0',1.13),
 (16.29,'prologue_7',1),(19.05,'recording_5',1),(24.12,'recording_7',1),
 (28.32,'studio_new_breath-sign',1.1),(32.26,'hall_honest_3',1.16),
 (38.05,'recording_new_first-listen-3',1),(45.58,'recording_10',1)]
(out/'cues.json').write_text(json.dumps(cues))
for t,k,speed in cues:
 a=np.frombuffer(subprocess.check_output([ff,'-loglevel','error','-i',root/'entry/src/main/resources/rawfile/voice/v4'/(k+'.wav'),'-af',f'atempo={speed}','-ar','48000','-ac','1','-f','f32le','-']),dtype='<f4').astype(float)
 a*=min(.79/max(abs(a)),.131/np.std(a))
 d=len(a)/R
 print(k,t,round(t+d,3),round(np.std(a),3))
 mix*=(1-.48*np.interp(clock,[t-.29,t,t+d,t+d+.38],[0,1,1,0]))[:,None]
 voices.append((t,a))
mix*=np.clip((52-clock)/.79,0,1)[:,None]
bed=mix.copy()
for t,a in voices:put(t,a)
amp=np.std((mix-bed)[:,0].reshape(-1,1600),axis=1)
amp=np.clip((np.convolve(amp,[.22,.56,.22],'same')-.017)/.174,0,1)
(out/'voice.json').write_text(json.dumps(amp.round(3).tolist()))
assert np.max(abs(mix))<.96
print('Peak',np.max(abs(mix)))
wavfile.write(out/'mix.wav',R,np.int16(mix*32767))
