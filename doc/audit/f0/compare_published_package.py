import hashlib, io, json, subprocess, tarfile, urllib.request
from pathlib import Path
root = Path.cwd()
out = root / 'doc/audit/f0'
with urllib.request.urlopen('https://pub.dev/api/packages/islamic_utility/versions/2.0.0', timeout=30) as response:
    meta = json.load(response)
with urllib.request.urlopen(meta['archive_url'], timeout=60) as response:
    archive = response.read()
files = {}
with tarfile.open(fileobj=io.BytesIO(archive), mode='r:gz') as tar:
    for member in tar.getmembers():
        if member.isfile():
            files[member.name.removeprefix('./')] = tar.extractfile(member).read()
tracked = set(subprocess.check_output(['git', 'ls-tree', '-r', '--name-only', 'v2.0.0'], text=True).splitlines())
changed, extras = [], []
for name, content in sorted(files.items()):
    if name not in tracked:
        extras.append(name)
        continue
    original = subprocess.check_output(['git', 'show', 'v2.0.0:' + name])
    if original != content:
        changed.append(name)
report = {'version': meta['version'], 'published': meta.get('published'), 'archive_url': meta['archive_url'], 'archive_sha256_computed': hashlib.sha256(archive).hexdigest(), 'archive_sha256_pub': meta.get('archive_sha256'), 'git_ref': subprocess.check_output(['git', 'rev-parse', 'v2.0.0^{}'], text=True).strip(), 'archive_files': len(files), 'different_files': changed, 'archive_only_files': extras, 'git_only_files': sorted(tracked - set(files))}
(out / 'published-package-comparison.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
print(json.dumps(report, indent=2))
