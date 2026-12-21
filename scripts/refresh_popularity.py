#!/usr/bin/env python3
"""Snapshot verified public Aparat view counts; never infer ratings or rights."""
import concurrent.futures, datetime, json, pathlib, re, urllib.request
root = pathlib.Path(__file__).resolve().parents[1]
repo = root / 'lib/data/repositories'
a = (repo/'local_cartoon_repository.dart').read_text(); b = (repo/'aparat_preview_catalog.dart').read_text()
hashes = sorted(set(re.findall(r"_episode\(\s*'[^']+'\s*,\s*\d+\s*,\s*'([A-Za-z0-9]+)'",a) + re.findall(r'hash:\s*"([A-Za-z0-9]+)"', b) + re.findall(r"_ownerPick\(\s*'[^']+'\s*,\s*'[^']+'\s*,\s*'([A-Za-z0-9]+)'",a)))
def fetch(h):
    try:
        req=urllib.request.Request(f'https://www.aparat.com/etc/api/video/videohash/{h}',headers={'User-Agent':'Kartoniya catalog review/1.0'})
        with urllib.request.urlopen(req,timeout=15) as response: v=json.load(response)['video']
        if v['uid'] != h or v.get('process') != 'done' or v.get('isHidden') not in (None,False,0,'0'): return h,None
        n=int(v['visit_cnt']); return h, n if n>=0 else None
    except Exception: return h,None
with concurrent.futures.ThreadPoolExecutor(max_workers=5) as pool: data=dict(pool.map(fetch,hashes))
counts={h:n for h,n in data.items() if n is not None}
assert len(hashes)==111, len(hashes)
if not counts: raise SystemExit('No trustworthy counts obtained')
stamp=datetime.datetime.now(datetime.timezone.utc).date().isoformat()
output='// Generated from public Aparat metadata; no rating or rights inference.\nconst popularitySnapshotDate = '+repr(stamp)+';\nconst aparatViewCounts = <String, int>{\n'+''.join(f"  '{h}': {n},\n" for h,n in sorted(counts.items()))+'};\n'
(repo/'aparat_popularity.dart').write_text(output)
print(f'{len(counts)}/{len(hashes)} verified public view counts')
