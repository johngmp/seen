# Dev sound check (see tools/check/sound/README.md).
import os, glob, subprocess, numpy as np, re, json, sys
root=os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
src='\n'.join(open(f).read() for f in glob.glob(root+'/scripts/**/*.gd',recursive=True))
looping=re.search(r'const LOOPING := \[(.*?)\]',src,re.S).group(1)
looping=set(re.findall(r'"([^"]+)"',looping))
# names used with loop/loop_at
for m in re.finditer(r'Audio\.loop(?:_at)?\(\s*[^,]+,\s*"([^"]+)"',src): looping.add(m.group(1))
sfx={os.path.splitext(os.path.basename(f))[0] for f in glob.glob(root+'/assets/audio/sfx/*.ogg')}
rows=[]
for f in sorted(glob.glob(root+'/assets/audio/sfx/*.ogg')+glob.glob(root+'/assets/audio/synth/*.wav')):
    n=os.path.splitext(os.path.basename(f))[0]
    if f.endswith('.wav') and n in sfx: continue
    info=subprocess.run(['ffprobe','-v','error','-show_entries','stream=channels,sample_rate','-of','csv=p=0',f],capture_output=True,text=True).stdout.strip()
    ch,sr=[int(x) for x in info.split(',')][::-1] if False else (None,None)
    parts=info.split(','); sr=int(parts[0]); ch=int(parts[1])
    raw=subprocess.run(['ffmpeg','-v','error','-i',f,'-f','f32le','-ac',str(ch),'-'],capture_output=True).stdout
    a=np.frombuffer(raw,dtype=np.float32).reshape(-1,ch)
    mono=a.mean(axis=1)
    dur=len(a)/sr
    peak=20*np.log10(max(np.abs(a).max(),1e-9))
    rms=20*np.log10(max(np.sqrt((mono**2).mean()),1e-9))
    # loudest 400 ms window, a rough "how loud does it get"
    w=int(sr*0.4); 
    if len(mono)>w:
        c=np.convolve(mono**2,np.ones(w)/w,'valid'); short=20*np.log10(max(np.sqrt(c.max()),1e-9))
    else: short=rms
    thr=10**(-50/20)
    nz=np.where(np.abs(mono)>thr)[0]
    lead=(nz[0]/sr) if len(nz) else dur
    tail=((len(mono)-1-nz[-1])/sr) if len(nz) else 0
    dc=float(mono.mean())
    seam=None
    if n in looping:
        k=int(sr*0.02)
        e=np.sqrt((mono[-k:]**2).mean()); s=np.sqrt((mono[:k]**2).mean())
        jump=abs(20*np.log10(max(e,1e-9))-20*np.log10(max(s,1e-9)))
        step=float(np.abs(a[-1]-a[0]).max())
        seam=(round(float(jump),1),round(step,3))
    rows.append(dict(n=n,f=os.path.relpath(f,root),sr=sr,ch=ch,dur=round(float(dur),2),peak=round(float(peak),1),rms=round(float(rms),1),short=round(float(short),1),lead=round(float(lead),3),tail=round(float(tail),2),dc=round(float(dc),4),loop=n in looping,seam=seam))
json.dump(rows,open(''+os.environ.get('TMPDIR','/tmp')+'/sound_files.json','w'),indent=0)
print(len(rows))
