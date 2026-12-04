import os, sys
import xml.etree.ElementTree as ET

bad = 0
for root, _, files in os.walk(sys.argv[1]):
    for fn in files:
        if not fn.endswith('.xml'):
            continue
        p = os.path.join(root, fn)
        try:
            ET.parse(p)
        except ET.ParseError as e:
            bad += 1
            print(f'INVALID: {p} ({e})')
            try:
                with open(p, 'r', encoding='utf-8', errors='replace') as f:
                    lines = f.readlines()
                ln = getattr(e, 'position', (1,))[0]
                for i in range(max(0, ln - 3), min(len(lines), ln + 2)):
                    print(f'  {i+1}: {lines[i].rstrip()[:200]}')
            except Exception:
                pass
print(f'total invalid xml: {bad}')
