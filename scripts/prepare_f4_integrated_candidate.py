#!/usr/bin/env python3
"""Recreate the archived disposable F4 candidate without changing lib/."""
import hashlib
import json
from pathlib import Path
import tempfile
import zipfile

root = Path.cwd()
archive = root / 'doc/audit/f4-integrated-source/candidate-lib.zip'
metadata = json.loads((root / 'doc/audit/f4-integrated-source.json').read_text(encoding='utf-8'))
if hashlib.sha256(archive.read_bytes()).hexdigest() != metadata['archived_candidate_zip_sha256']:
    raise ValueError('Archived candidate hash mismatch')
dest = Path(tempfile.mkdtemp(prefix='f4-integrated-replay-', dir=root / '.dart_tool'))
with zipfile.ZipFile(archive) as bundle:
    for member in bundle.infolist():
        resolved = (dest / member.filename).resolve()
        if not resolved.is_relative_to(dest.resolve()):
            raise ValueError('Unsafe candidate archive member')
    bundle.extractall(dest)
config = json.loads((root / '.dart_tool/package_config.json').read_text(encoding='utf-8'))
for package in config['packages']:
    if package['name'] == 'islamic_utility':
        package['rootUri'] = dest.resolve().as_uri() + '/'
config_path = root / '.dart_tool/f4-integrated-replay-config.json'
config_path.write_text(json.dumps(config), encoding='utf-8')
print(f'Archived F4 candidate restored to {dest}; package config: {config_path}')
print('Production lib/ was not modified.')
