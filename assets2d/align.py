"""Offline Mandarin forced alignment for the bundled dialogue. No remote inference."""
import json,os,re,sys
from pathlib import Path
import numpy as np
from scipy.io import wavfile
from scipy.signal import resample_poly
root=Path(__file__).resolve().parents[1]
work=root/'verification/local/cinema'
work.mkdir(exist_ok=True,parents=True)
sys.path.insert(0,str(work/'deps'))
from pypinyin import lazy_pinyin,Style
raw=root/'entry/src/main/resources/rawfile/voice/v4'
manifest=json.loads((root/'verification/voice-lines.json').read_text(encoding='utf8'))
lines={r['key']:r['text'] for r in manifest if r['speaker'] in ('xu','ning')}
def samples(k):
    rate,s=wavfile.read(raw/(k+'.wav'))
    y=s.astype(np.float32)/32768
    if y.ndim>1:y=y.mean(1)
    return resample_poly(y,16000,rate)
def acoustic():
    dll=work/'gpu/nvidia/cublas/bin'
    if dll.is_dir():os.environ['PATH']=str(dll)+os.pathsep+os.environ['PATH']
    from faster_whisper import WhisperModel
    from faster_whisper.tokenizer import Tokenizer
    gpu='--gpu' in sys.argv
    m=WhisperModel('medium',device='cuda' if gpu else 'cpu',compute_type='float16' if gpu else 'int8',
                   cpu_threads=6,local_files_only=True)
    tok=Tokenizer(m.hf_tokenizer,True,task='transcribe',language='zh')
    cache=work/'anchors.json'
    data=json.loads(cache.read_text()) if cache.exists() and '--refresh' not in sys.argv else {}
    for i,(k,line) in enumerate(lines.items()):
        if k in data and data[k]['text']==line:continue
        y=samples(k)
        # Separate tokens even when BPE would merge neighboring Mandarin characters.
        chars=re.findall('[一-龥]',line)
        if not chars:
            data[k]=dict(text=line,anchors=[])
            continue
        groups=[tok.encode(c) for c in chars]
        ids=sum(groups,[])
        features=m.feature_extractor(y)[:,:3000]
        enc=m.encode(features)
        result=m.model.align(enc,tok.sot_sequence,[ids],len(y)//160,median_filter_width=5)[0]
        pairs=np.array(result.alignments)
        ts=pairs[np.r_[True,np.diff(pairs[:,0])>0],1]*2
        starts=ts[np.cumsum([0]+list(map(len,groups[:-1])))]
        data[k]=dict(text=line,anchors=starts.tolist())
        cache.write_text(json.dumps(data))
        if i%10==0:print(i,k,line,starts,flush=True)
    return data
if __name__=='__main__' and '--compile' not in sys.argv:
    acoustic()

def vowel_shape(s):
    if 'a' in s:return '2'
    if 'o' in s:return '3'
    if 'e' in s:return '1'
    if 'i' in s:return '4'
    if 'u' in s or 'v' in s:return '5'
    return '1'
def compile_track(k,text,starts):
    y=samples(k)
    a=np.std(np.pad(y,(0,(-len(y))%160)).reshape(-1,160),axis=1)
    a=np.convolve(a,[.18,.64,.18],'same')/max(.001,np.percentile(a,92))
    voiced=np.flatnonzero(a>.047)
    if not len(voiced):
        assert not re.search('[一-龥]',text), k
        return '0'*(len(a)//4+1),[]
    lo,hi=int(voiced[0]),int(voiced[-1]+1)
    chars=re.findall('[一-龥]',text)
    py=lazy_pinyin(''.join(chars))
    finals=lazy_pinyin(''.join(chars),style=Style.FINALS,strict=True)
    assert len(chars)==len(starts)==len(py)
    # Monotonic cuts, >= 60ms spacing. Snap attention peaks to nearby energy valleys.
    cuts=[lo]
    for i,c in enumerate(starts[1:],1):
        left=cuts[-1]+6
        right=hi-(len(chars)-i)*6
        v=np.arange(max(left,min(right,c-8)),min(right,max(left,c+8))+1)
        assert len(v),k
        cut=int(v[np.argmin(((v-c)/5)**2+np.minimum(a[v],1)*1.4)])
        cuts.append(cut)
    cuts.append(hi)
    # A weak final syllable before a long pause is easy to merge into the
    # preceding stressed syllable. Reserve the last voiced 70ms for it.
    for i in range(len(chars)-1,0,-1):
        l,r=cuts[i:i+2]
        if r-l>14:
            voiced=np.flatnonzero(a[max(0,l-12):r]>.06)+max(0,l-12)
            if len(voiced) and voiced[-1]<r-7 and voiced[-1]-l<6:
                cuts[i]=max(cuts[i-1]+6,int(voiced[-1])-6)
    shape=['0']*len(a)
    data=[]
    for ch,pin,fin,l,r in zip(chars,py,finals,cuts,cuts[1:]):
        # A silent gap before or after the phoneme belongs to neither vowel.
        islands=np.flatnonzero(a[l:r]>.058)+l
        if len(islands):
            groups=np.split(islands,np.where(np.diff(islands)>7)[0]+1)
            g=max(groups,key=lambda seg:a[seg].sum())
            s,e=int(g[0]),int(g[-1])+1
        else:s,e=l,r
        if e-s<6:
            s=max(l,min(s,r-6))
            e=min(r,max(e,s+6))
        sh=vowel_shape(fin)
        stop=pin.startswith(('b','p','m'))
        start=min(5,(e-s)//3) if stop else 0
        for j in range(s,e):
            pos=(j-s)/(e-s)
            if j-s<start or a[j]<.031:continue
            val=sh
            if pos<.24 and pin.startswith('f'):val='6'
            elif pos<.24 and len(fin)>1 and fin[0] in 'uv':val='5'
            elif pos>.70 and fin.endswith(('ao','ou','iu')):val='5'
            elif pos>.70 and fin.endswith(('ai','ei')):val='4'
            elif pos>.82 and (fin.endswith(('n','ng')) or a[j]<.23):val='1'
            elif sh=='2' and a[j]<.19:val='1'
            shape[j]=val
        data.append([ch,pin,s*10,e*10,sh])
    # 25 Hz animation. Dominant pose per frame. No smoothing across a breath.
    seq=[]
    for i in range(0,len(shape),4):
        win=shape[i:i+4]
        seq.append(max(win,key=win.count))
    # Keep the vowel nucleus of each syllable even after 40ms quantization.
    for _,pin,ms,end,sh in data:
        start_i=(ms+19)//40
        end_i=(end+19)//40
        if sh not in seq[start_i:end_i]:
            seq[min(end_i-1,(start_i+end_i)//2)]=sh
    seq.append('0')
    return ''.join(seq),data
def compile_all():
    qs=json.loads((work/'anchors.json').read_text())
    tracks={}
    details={}
    for key,txt in lines.items():
        assert qs[key]['text']==txt
        tracks[key],details[key]=compile_track(key,txt,qs[key]['anchors'])
    (work/'tracks.json').write_text(json.dumps(tracks))
    (root/'assets2d/syllables.json').write_text(json.dumps(details,ensure_ascii=False,indent=None).replace(']], "',']],\n "'),encoding='utf8')
    (root/'assets2d/tracks.json').write_text(json.dumps(tracks),encoding='utf8')
    print(len(tracks),'tracks',sum(map(len,details.values())),'syllables')
    print(details['recording_10'],tracks['recording_10'])
if __name__=='__main__':compile_all()
