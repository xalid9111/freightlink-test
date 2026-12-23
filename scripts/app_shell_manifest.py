#!/usr/bin/env python3
"""Writes build/web/app_shell.json: the files push_sw.js keeps on the device
(owner, 22.12.2026, faster opening) with their SHA-256, for one version.

Usage: app_shell_manifest.py build/web <commit>   (after index.html is final)
"""
import hashlib
import json
import os
import re
import sys

root, build = sys.argv[1], sys.argv[2]

# The engine (canvaskit) and Roboto come from Google's own address with a year's
# browser cache; texts (assets/assets/i18n) are read fresh by the app.
NAMES = [
    r'index\.html', r'main\.dart\.js(_\d+\.part\.js)?', r'flutter_bootstrap\.js',
    r'pwa_guard\.js', r'msg_alert\.js', r'push\.js', r'autofix\.js',
    r'assets/(AssetManifest\.bin\.json|FontManifest\.json)',
    r'assets/fonts/.+', r'assets/assets/fonts/.+', r'assets/packages/cupertino_icons/.+\.ttf',
    r'assets/assets/images/home_road_(night|day)\.jpg',
    r'assets/assets/images/cargo/type_.+\.png', r'assets/assets/images/jobs/job_center_(night|day)\.png',
    r'assets/assets/images/brand/[^/]+\.(png|webp)',
    r'icons/tirlink-splash(-day)?-v5-144\.(webp|png)',
]
KEEP = re.compile('^(?:' + '|'.join(NAMES) + ')$')

files = {}
for d, _, names in os.walk(root):
    for n in names:
        p = os.path.join(d, n)
        rel = os.path.relpath(p, root).replace(os.sep, '/')
        if KEEP.match(rel):
            with open(p, 'rb') as f:
                files['/' + rel] = hashlib.sha256(f.read()).hexdigest()

for needed in ('/index.html', '/main.dart.js', '/flutter_bootstrap.js'):
    if needed not in files:
        sys.exit('app shell: missing ' + needed)
with open(os.path.join(root, 'app_shell.json'), 'w') as f:
    json.dump({'build': build, 'files': dict(sorted(files.items()))}, f, separators=(',', ':'))
total = sum(os.path.getsize(root + k) for k in files)
print(f'app shell: {len(files)} files, {total / 1e6:.1f} MB')
