#!/usr/bin/env python3
"""Render an app's adaptive launcher icon (VectorDrawable foreground on a
colour background) to a PNG, for apps that ship no store icon. Only the
features the cloudless.club apps use are handled: one group with a
translate/scale, and paths with fill and stroke attributes.

  tools/vd2png.py <app/src/main/res> <out.png> [size]
"""
import re, subprocess, sys, xml.etree.ElementTree as ET

A = '{http://schemas.android.com/apk/res/android}'
res, out = sys.argv[1], sys.argv[2]
size = sys.argv[3] if len(sys.argv) > 3 else '512'

colors = {}
for f in subprocess.run(['sh', '-c', f'cat {res}/values/*.xml'], capture_output=True, text=True).stdout.split('<color')[1:]:
    m = re.match(r'\s*name="([^"]+)"\s*>\s*([^<]+)<', f)
    if m: colors[m.group(1)] = m.group(2).strip()
bg = colors['ic_launcher_background']

def col(v):
    if not v or v.startswith('@'): return 'none'
    v = v.lstrip('#')
    if len(v) == 8:
        return 'none' if v[:2] == '00' else '#' + v[2:]
    return '#' + v

root = ET.parse(f'{res}/drawable/ic_launcher_foreground.xml').getroot()
body = []
def walk(node, depth=0):
    for ch in node:
        if ch.tag == 'group':
            t = f"translate({ch.get(A+'translateX','0')} {ch.get(A+'translateY','0')}) scale({ch.get(A+'scaleX','1')} {ch.get(A+'scaleY','1')})"
            body.append(f'<g transform="{t}">'); walk(ch, depth + 1); body.append('</g>')
        elif ch.tag == 'path':
            a = {
                'd': ch.get(A+'pathData'),
                'fill': col(ch.get(A+'fillColor')),
                'stroke': col(ch.get(A+'strokeColor')),
                'stroke-width': ch.get(A+'strokeWidth', '0'),
                'stroke-linecap': ch.get(A+'strokeLineCap', 'butt'),
                'stroke-linejoin': ch.get(A+'strokeLineJoin', 'miter'),
            }
            body.append('<path ' + ' '.join(f'{k}="{v}"' for k, v in a.items()) + '/>')
walk(root)
# The launcher shows the middle 72 of the 108 units; the store icon is that
# area with rounded corners, like the cloudless.club repository icon.
svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="18 18 72 72">'
       f'<rect x="18" y="18" width="72" height="72" rx="16" fill="{bg}"/>' + ''.join(body) + '</svg>')
subprocess.run(['rsvg-convert', '-w', size, '-h', size, '-o', out], input=svg.encode(), check=True)
print(out)
