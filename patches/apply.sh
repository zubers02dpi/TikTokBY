#!/usr/bin/env bash
set -e
DIR="$1"

# 1) stub invalid PNG resources
python3 - "$DIR/res" <<'EOF'
import os, sys, zlib, struct

PNG_SIG = b'\x89PNG\r\n\x1a\n'

def make_png():
    def chunk(t, d):
        return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    ihdr = chunk(b'IHDR', struct.pack('>IIBBBBB', 1, 1, 8, 6, 0, 0, 0))
    raw = b'\x00' + b'\x00\x00\x00\x00'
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

# 2) manifest: fix split refs, drop vending meta-data, inject TikTokBY provider/activity
python3 - "$DIR/AndroidManifest.xml" <<'EOF'
import re, sys
p = sys.argv[1]
with open(p, 'r', encoding='utf-8') as f:
    t = f.read()
t2, n = re.subn(r'@?com\.zhiliaoapp\.musically\.df_[\w.]+:(xml/[\w.]+)', r'@\1', t)
t3, m = re.subn(r'<meta-data\b[^>]*android:name="com\.android\.vending\.splits"[^>]*/?>', '', t2)
t4, m2 = re.subn(r'<meta-data\b[^>]*android:resource="@xml/splits\d+"[^>]*/?>', '', t3)
print(f'patch manifest: re-pointed {n} split refs, removed {m + m2} vending/splits meta-data')
changed = n + m + m2
if 'com.tiktokby' not in t4:
    INJ = ('<provider android:name="com.tiktokby.P" android:authorities="com.tiktokby.prefs" android:exported="false"/>'
           '<activity android:name="com.tiktokby.SettingsActivity" android:exported="true" android:label="TikTokBY Settings"/>'
           '<activity-alias android:name="com.tiktokby.Launcher" android:label="TikTokBY Settings" '
           'android:icon="@android:drawable/ic_menu_preferences" android:targetActivity="com.tiktokby.SettingsActivity" '
           'android:enabled="true" android:exported="true">'
           '<intent-filter><action android:name="android.intent.action.MAIN"/>'
           '<category android:name="android.intent.category.LAUNCHER"/></intent-filter></activity-alias>')
    t4 = t4.replace('</application>', INJ + '</application>')
    changed += 1
    print('patch manifest: injected TikTokBY provider + settings activity')
with open(p, 'w', encoding='utf-8', newline='') as f:
    f.write(t4)
EOF

# 3) smali hooks: override SIM/network country with region from TikTokBY settings
python3 - "$DIR" <<'EOF'
import os, re, sys

HOOKS = {
    'getSimCountryIso()Ljava/lang/String;': 'simCountryIso',
    'getNetworkCountryIso()Ljava/lang/String;': 'networkCountryIso',
}
count = 0
scanned = 0
for root, _, files in os.walk(sys.argv[1]):
    for fn in files:
        if not fn.endswith('.smali'):
            continue
        scanned += 1
        p = os.path.join(root, fn)
        with open(p, encoding='utf-8', errors='replace') as f:
            lines = f.readlines()
        out = []
        changed = False
        i = 0
        while i < len(lines):
            line = lines[i]
            out.append(line)
            i += 1
            meth = None
            if 'TelephonyManager' in line:
                for sig, m in HOOKS.items():
                    if sig in line:
                        meth = m
                        break
            if meth:
                while i < len(lines):
                    l2 = lines[i]
                    out.append(l2)
                    i += 1
                    mm = re.match(r'\s*move-result-object (v\d+)', l2)
                    if mm:
                        reg = mm.group(1)
                        out.append(f'    invoke-static {{{reg}}}, Lcom/tiktokby/Hook;->{meth}(Ljava/lang/String;)Ljava/lang/String;\n')
                        out.append(f'    move-result-object {reg}\n')
                        changed = True
                        count += 1
                        break
                    if l2.strip() == '' or l2.strip().startswith('.'):
                        break
        if changed:
            with open(p, 'w', encoding='utf-8', newline='') as f:
                f.writelines(out)
print(f'patch smali: scanned {scanned} smali files, hooked {count} country-iso call sites')
EOF

# 3b) patch device-info params: override sim_country / carrier_country values
python3 - "$DIR" <<'EOF'
import os, re, sys

KEYS = ('sim_country', 'carrier_country')
count = 0
for root, _, files in os.walk(sys.argv[1]):
    for fn in files:
        if not fn.endswith('.smali'):
            continue
        p = os.path.join(root, fn)
        with open(p, encoding='utf-8', errors='replace') as f:
            lines = f.readlines()
        out = []
        changed = False
        i = 0
        while i < len(lines):
            l = lines[i]
            hit = any(f'"{k}"' in l and 'const-string' in l for k in KEYS)
            if not hit:
                out.append(l)
                i += 1
                continue
            j = i + 1
            found = None
            while j < min(i + 15, len(lines)):
                mm = re.search(r'invoke-\w+ \{([^}]*)\}, \S+->put\w*\(', lines[j])
                if mm:
                    regs = [r.strip() for r in mm.group(1).split(',')]
                    if len(regs) >= 3:
                        found = (j, regs[-1])
                    break
                if lines[j].strip().startswith('.'):
                    break
                j += 1
            if found:
                jpos, reg = found
                for k in range(i, jpos):
                    out.append(lines[k])
                out.append(f'    invoke-static {{{reg}}}, Lcom/tiktokby/Hook;->simCountryIso(Ljava/lang/String;)Ljava/lang/String;\n')
                out.append(f'    move-result-object {reg}\n')
                out.append(lines[jpos])
                changed = True
                count += 1
                i = jpos + 1
                continue
            out.append(l)
            i += 1
        if changed:
            with open(p, 'w', encoding='utf-8', newline='') as f:
                f.writelines(out)
print(f'patch smali: rewrote {count} sim/carrier country params')
EOF

# 4) hide social login buttons in layouts
python3 - "$DIR/res" <<'EOF'
import os, re, sys

res = sys.argv[1]
# default strings: name -> text (scan all values xml for string entries)
strmap = {}
valdir = os.path.join(res, 'values')
for vf in os.listdir(valdir):
    if not vf.endswith('.xml'):
        continue
    with open(os.path.join(valdir, vf), encoding='utf-8', errors='replace') as f:
        for m in re.finditer(r'<string name="([^"]+)"[^>]*>([^<]*)</string>', f.read()):
            strmap.setdefault(m.group(1), m.group(2))
social = re.compile(r'continue with (google|apple|snapchat|twitter|kakao[a-z]*|line|instagram)', re.I)
names = {n for n, t in strmap.items() if social.search(t)}
probe = {n: t for n, t in strmap.items() if 'oogle' in t.lower() and 'ongle' not in t}
print(f'patch login: {len(names)} social button strings found; google-ish probes: {list(probe.items())[:8]}')
if not names:
    raise SystemExit(0)

def hide_tag(text, name):
    pat = re.compile(r'<[\w.]+[^>]*@string/' + re.escape(name) + r'\b[^>]*?(/?)>', re.S)
    def rep(m):
        tag = m.group(0)
        if 'android:visibility' in tag:
            return tag
        ins = ' android:visibility="gone"'
        if m.group(1):
            return tag[:-2] + ins + '/>'
        return tag[:-1] + ins + '>'
    return pat.sub(rep, text)

edited = 0
for root, _, files in os.walk(os.path.join(res, 'layout')):
    for fn in files:
        if not fn.endswith('.xml'):
            continue
        p = os.path.join(root, fn)
        with open(p, encoding='utf-8', errors='replace') as f:
            t = f.read()
        if '@string/' not in t:
            continue
        t2 = t
        for n in names:
            if '@string/' + n in t2:
                t2 = hide_tag(t2, n)
        if t2 != t:
            with open(p, 'w', encoding='utf-8', newline='') as f:
                f.write(t2)
            edited += 1
print(f'patch login: edited {edited} layouts')
EOF
