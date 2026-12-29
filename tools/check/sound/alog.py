# Dev sound check (see tools/check/sound/README.md).
import os,re,glob,json,math,collections,sys
S=sys.argv[1]
files={x['n']:x for x in json.load(open(''+os.environ.get('TMPDIR','/tmp')+'/sound_files.json'))}
silent=collections.defaultdict(list); quiet=collections.defaultdict(list); loud=collections.defaultdict(list)
leaks=collections.Counter(); blocked=collections.Counter(); count=collections.Counter()
for f in sorted(glob.glob(S+'/*.log')):
    job=f.split('/')[-1][:-4]
    for line in open(f,errors='replace'):
        if not line.startswith('ALOG'): continue
        sc=re.search(r'scene=(\S+)',line).group(1)
        m=re.search(r'PLAY_AT (\S+) vol=(\S+) bus=(\S+) at=\(([^)]*)\) maxd=(\S+) unit=(\S+) dist=(\S+)( BLOCKED)?',line)
        if m:
            n,vol,bus,at,maxd,unit,dist,bl=m.groups(); vol=float(vol);maxd=float(maxd);unit=float(unit);dist=float(dist)
            count[(sc,n)]+=1
            if dist<0: continue
            if dist>maxd: silent[(sc,n)].append((job,round(dist),maxd)); continue
            att=min(3.0,20*math.log10(unit/max(dist,1e-3)))
            lvl=files.get(n,{}).get('short',-30)+vol+att+(-7 if bl else 0)
            if bl: blocked[(sc,n)]+=1
            if lvl<-52: quiet[(sc,n)].append((job,round(lvl),round(dist,1),bool(bl)))
            if lvl>-4: loud[(sc,n)].append((job,round(lvl),round(dist,1)))
        m=re.search(r'SCENE loops still playing: (.*?)( ear=|$)',line)
        if m and m.group(1).strip():
            for x in m.group(1).split(', '): leaks[(sc,x.split('(')[0])]+=1
def show(title,d,k=3):
    print('==',title)
    for key,v in sorted(d.items(),key=lambda kv:-len(kv[1]) if isinstance(kv[1],list) else -kv[1]):
        print('  ',key,len(v) if isinstance(v,list) else v, (v[:k] if isinstance(v,list) else ''))
show('PLAY_AT beyond its max distance (never heard)',silent)
show('PLAY_AT estimated below -52 dBFS at her ear',quiet)
show('PLAY_AT estimated above -4 dBFS',loud)
show('loops alive when the next scene started (scene = the new one)',leaks)
show('PLAY_AT behind a wall (muffled)',blocked)
