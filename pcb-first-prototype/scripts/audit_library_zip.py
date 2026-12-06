"""Read-only ZIP survey with safe D-drive extraction and explicit duplicate scopes."""
from pathlib import Path, PurePosixPath
from collections import Counter, defaultdict
import argparse, csv, hashlib, json, re, shutil, stat, zipfile

def digest(data): return hashlib.sha256(data).hexdigest()

def survey(archive, out):
    archive, out = Path(archive).resolve(), Path(out).resolve()
    if out.drive.upper() != 'D:': raise ValueError('Output must be on D:')
    out.mkdir(parents=True, exist_ok=True)
    source=out/'source'; source.mkdir(exist_ok=True)
    copy=source/archive.name
    if archive!=copy:
        if copy.exists() and digest(copy.read_bytes())!=digest(archive.read_bytes()):
            raise ValueError('Existing source copy differs; choose another output directory')
        if not copy.exists(): shutil.copy2(archive, copy)
    extracted=out/'extracted'; extracted.mkdir(exist_ok=True)
    rows=[]; devices=[]; texts=[]; groups=defaultdict(list); paths=set()
    with zipfile.ZipFile(copy) as z:
        for n,item in enumerate(z.infolist()):
            if item.is_dir():continue
            name=item.filename.replace('\\','/')
            if not item.flag_bits & 0x800:
                try:name=name.encode('cp437').decode('gbk')
                except (UnicodeEncodeError,UnicodeDecodeError):pass
            rel=PurePosixPath(name)
            if rel.is_absolute() or '..' in rel.parts or any(':' in p for p in rel.parts):
                raise ValueError('Unsafe archive member: '+name)
            if stat.S_ISLNK(item.external_attr>>16):raise ValueError('Symlink member: '+name)
            target=extracted.joinpath(*rel.parts).resolve()
            if not target.is_relative_to(extracted):raise ValueError(name)
            if str(target).casefold() in paths:raise ValueError('Case-insensitive path collision: '+name)
            paths.add(str(target).casefold())
            data=z.read(item) # zipfile validates CRC during the full read
            target.parent.mkdir(parents=True, exist_ok=True)
            if target.exists() and target.read_bytes()!=data:raise ValueError('Extraction target differs: '+str(target))
            if not target.exists():target.write_bytes(data)
            ext=rel.suffix.lower()
            row={'path':name,'directory':str(rel.parent),'name':rel.name,'extension':ext,
                 'size':len(data),'sha256':digest(data),'zip_crc32':f'{item.CRC:08x}'}
            rows.append(row);groups[(rel.name.casefold(),ext)].append(row)
            if ext=='.txt':
                text=None
                for encoding in ('utf-8-sig','gb18030','cp1252'):
                    try:text=data.decode(encoding);break
                    except UnicodeDecodeError:pass
                if text is None:continue
                p=re.search(r'''^\s*PACKAGE\s+('[^']*'|"[^"]*"|[^\s]+)''',text,re.M|re.I)
                if not p:
                    texts.append({'path':name,'preview':text[:300]});continue
                pc=re.search(r'^\s*PINCOUNT\s+(\d+)',text,re.M|re.I)
                cl=re.search(r'^\s*CLASS\s+([^\s]+)',text,re.M|re.I)
                swaps=re.findall(r'^\s*PINSWAP\s+([^\n]*(?:\n[ \t]+[^\n]*)*)',text,re.M|re.I)
                devices.append({'path':name,'package':p.group(1).strip("'\""),'pin_count':int(pc.group(1)) if pc else None,
                  'class':cl.group(1) if cl else None,'pinswap_blocks':swaps})
    byname=defaultdict(list)
    for r in rows:byname[r['name'].casefold()].append(r)
    conflicts=[]
    for (name,ext),lst in groups.items():
        hashes={r['sha256'] for r in lst}
        if len(hashes)>1 and ext in ('.pad','.dra','.psm','.ssm','.fsm','.bsm','.osm'):
            conflicts.append({'name':name,'extension':ext,'occurrences':len(lst),'distinct_hashes':len(hashes),'files':lst})
    for d in devices:
        symbol=d['package'].lower()+'.psm'
        candidates=byname[symbol]
        local=[r for r in candidates if r['directory']==str(PurePosixPath(d['path']).parent)]
        d['psm_resolution']='same_directory' if local else 'elsewhere_in_archive' if candidates else 'absent_in_archive'
        d['psm_variants_in_archive']=len({r['sha256'] for r in candidates})
    exts=Counter(r['extension'] for r in rows)
    summary={'archive':str(archive),'source_copy':str(copy),'archive_sha256':digest(copy.read_bytes()),
        'crc_all_members_passed':True,'file_count':len(rows),'uncompressed_bytes':sum(r['size'] for r in rows),
        'extensions':dict(exts),'unique_content_by_extension':{e:len({r['sha256'] for r in rows if r['extension']==e}) for e in exts},
        'same_name_different_content_groups':dict(Counter(c['extension'] for c in conflicts)),
        'device_files':len(devices),'device_psm_resolution':dict(Counter(d['psm_resolution'] for d in devices)),
        'device_with_pinswap':sum(bool(d['pinswap_blocks']) for d in devices)}
    for name,obj in [('summary',summary),('inventory',rows),('name_conflicts',conflicts),('devices',devices),('other_text',texts)]:
        (out/(name+'.json')).write_text(json.dumps(obj,ensure_ascii=False,indent=2),encoding='utf-8')
    with (out/'inventory.csv').open('w',encoding='utf-8-sig',newline='') as f:
        w=csv.DictWriter(f,fieldnames=list(rows[0]));w.writeheader();w.writerows(rows)
    print(json.dumps(summary,ensure_ascii=False,indent=2))

if __name__=='__main__':
    ap=argparse.ArgumentParser();ap.add_argument('archive');ap.add_argument('output');a=ap.parse_args();survey(a.archive,a.output)
