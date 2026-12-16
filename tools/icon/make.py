# Generates the layers of AppIcon.icon:
#   python3 tools/icon/make.py AppIcon.icon/Assets
import math, sys, json, os
out = sys.argv[1]
C = 512.0
def blades(n=7, r0=80, r1=338, sweep=math.radians(34), w=math.radians(13.5), samples=160):
    paths = []
    for k in range(n):
        base = -math.pi/2 + k*2*math.pi/n
        lead, trail = [], []
        for i in range(samples+1):
            t = i/samples
            r = r0 + (r1-r0)*t
            c = base + sweep*(t**1.25)
            # broad, rounded tip; narrow root that merges into the hub
            h = w*(0.62 + 0.38*t)*math.sqrt(max(0.0, 1 - t**4))
            lead.append((C + r*math.cos(c + h), C + r*math.sin(c + h)))
            trail.append((C + r*math.cos(c - h*0.82), C + r*math.sin(c - h*0.82)))
        pts = lead + trail[::-1]
        d = "M" + " L".join(f"{x:.2f} {y:.2f}" for x, y in pts) + "Z"
        paths.append(d)
    return " ".join(paths)
svg = lambda body: f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">{body}</svg>\n'
open(os.path.join(out, "blades.svg"), "w").write(svg(f'<path fill="#fff" d="{blades()}"/>'))
# Shroud: a thin ring around the blades.
R, s = 372, 30
ring = f'M{C-R} {C}a{R} {R} 0 1 0 {2*R} 0a{R} {R} 0 1 0 {-2*R} 0Z M{C-R+s} {C}a{R-s} {R-s} 0 1 1 {2*(R-s)} 0a{R-s} {R-s} 0 1 1 {-2*(R-s)} 0Z'
open(os.path.join(out, "ring.svg"), "w").write(svg(f'<path fill="#fff" fill-rule="evenodd" d="{ring}"/>'))
h = 84
open(os.path.join(out, "hub.svg"), "w").write(svg(f'<circle cx="{C}" cy="{C}" r="{h}" fill="#fff"/>'))
