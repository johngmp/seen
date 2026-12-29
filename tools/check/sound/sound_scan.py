# Dev sound check (see tools/check/sound/README.md).
import re, os, glob, collections
root=os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
files={}
for d in ['assets/audio/sfx','assets/audio/synth']:
    for f in glob.glob(f'{root}/{d}/*'):
        b,e=os.path.splitext(os.path.basename(f))
        if e in ('.ogg','.wav','.mp3'): files.setdefault(b,[]).append(d+'/'+os.path.basename(f))
used=collections.defaultdict(list)
src={}
for f in glob.glob(f'{root}/scripts/**/*.gd',recursive=True):
    t=open(f).read(); src[f]=t
    for i,line in enumerate(t.split('\n'),1):
        for m in re.finditer(r'Audio\.(play|play_at|loop|loop_at)\(\s*(?:"([^"]+)"\s*,\s*)?("([^"]+)"|[^,)]+)',line):
            fn=m.group(1)
            # loop/loop_at: first arg id, second name
            args=re.findall(r'"([^"]+)"',line[m.start():])
            if fn in ('loop','loop_at'):
                name=args[1] if len(args)>1 else None
            else:
                name=args[0] if args and line[m.end(1)+1:].lstrip().startswith('"') else None
            if name: used[name].append(f'{os.path.relpath(f,root)}:{i}')
            else: used['<computed>'].append(f'{os.path.relpath(f,root)}:{i}: {line.strip()[:120]}')
# also any quoted string that matches a file name (lists of names)
allsrc='\n'.join(src.values())
mentioned={n for n in files if re.search(r'["\']%s["\']'%re.escape(n),allsrc)}
print('== used names with no file:')
for n,locs in sorted(used.items()):
    if n!='<computed>' and n not in files: print(' ',n,locs[:3])
print('== computed calls:')
for l in used['<computed>']: print(' ',l)
print('== files never mentioned anywhere in code:')
unused=[n for n in sorted(files) if n not in mentioned]
for n in unused: print(' ',n, files[n])
print('== names with more than one file:', {n:v for n,v in files.items() if len(v)>1})
print('total files',len(files),'used names',len(used)-1)
