#!/usr/bin/env bash
set -e
DIR="$1"
python3 - "$DIR/res" <<'EOF'
import os, sys, zlib, struct

PNG_SIG = b'\x89PNG\r\n\x1a\n'

def make_png():
    def chunk(t, d):
        return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    ihdr = chunk(b'IHDR', struct.pack('>IIBBBBB', 1, 1, 8, 6, 0, 0, 0))
    raw = b'\x00' + b'\x00\x00\x00\x00'  # filter 0 + transparent RGBA pixel
    idat = chunk(b'IDAT', zlib.compress(raw))
    return PNG_SIG + ihdr + idat + chunk(b'IEND', b'')

ONE_PX = make_png()
renamed = fixed = 0
for root, _, files in os.walk(sys.argv[1]):
    for fn in files:
        p = os.path.join(root, fn)
        if not fn.endswith('.png'):
            continue
        with open(p, 'rb') as f:
            h = f.read(16)
        if h.startswith(PNG_SIG):
            continue
        if h[:4] == b'RIFF' and h[8:12] == b'WEBP':
            os.rename(p, p[:-4] + '.webp')
            renamed += 1
        else:
            with open(p, 'wb') as f:
                f.write(ONE_PX)
            fixed += 1
print(f'patch png: renamed webp={renamed}, stubbed={fixed}')
EOF

python3 - "$DIR/AndroidManifest.xml" <<'EOF'
import re, sys
p = sys.argv[1]
with open(p, 'r', encoding='utf-8') as f:
    t = f.read()
t2, n = re.subn(r'@?com\.zhiliaoapp\.musically\.df_[\w.]+:(xml/[\w.]+)', r'@\1', t)
t3, m = re.subn(r'<meta-data\b[^>]*android:name="com\.android\.vending\.splits"[^>]*/?>', '', t2)
t4, m2 = re.subn(r'<meta-data\b[^>]*android:resource="@xml/splits\d+"[^>]*/?>', '', t3)
if n + m + m2:
    with open(p, 'w', encoding='utf-8', newline='') as f:
        f.write(t4)
print(f'patch manifest: re-pointed {n} split refs, removed {m + m2} vending/splits meta-data')
EOF

python3 - "$DIR/AndroidManifest.xml" <<'EOF'
import sys
p = sys.argv[1]
with open(p, 'r', encoding='utf-8') as f:
    t = f.read()
if 'com.tiktokby' not in t:
    INJ = ('<activity android:name="com.tiktokby.SettingsActivity" android:exported="true" android:label="TikTokBY Settings"/>'
           '<activity-alias android:name="com.tiktokby.Launcher" android:label="TikTokBY Settings" '
           'android:icon="@android:drawable/ic_menu_preferences" android:targetActivity="com.tiktokby.SettingsActivity" '
           'android:enabled="true" android:exported="true">'
           '<intent-filter><action android:name="android.intent.action.MAIN"/>'
           '<category android:name="android.intent.category.LAUNCHER"/></intent-filter></activity-alias>')
    t = t.replace('</application>', INJ + '</application>')
    with open(p, 'w', encoding='utf-8', newline='') as f:
        f.write(t)
    print('patch manifest: injected TikTokBY settings activity')
else:
    print('patch manifest: tiktokby already present')
EOF
