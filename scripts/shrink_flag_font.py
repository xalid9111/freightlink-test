"""How assets/fonts/flags/NotoColorEmoji-Flags.woff2 was made lighter
(owner, 16.12.2026, "1-A": the 693 KB flags font loaded on every open).

    python3 scripts/shrink_flag_font.py <original.woff2> <out.woff2> 128 0.5 3

The same flags of Noto Color Emoji (SIL OFL 1.1, see assets/fonts/flags/
OFL.txt), drawn with coarser coordinates (units per em 1024 -> 128; the
COLR paints / clip boxes scaled by hand, fontTools' scale_upem would wrap
every layer in a transform), repeated / straight-line points dropped and
the specks narrower than 3 units (about 2 % of a flag) left out — invisible
at the size the app shows flags, a little less sharp when drawn very
large. 693 KB -> 320 KB; all 259 flags kept. Needs: pip install fonttools
brotli.
"""
import sys, os
from fontTools.ttLib import TTFont
from fontTools.ttLib.scaleUpem import scale_upem
from fontTools.ttLib.tables._g_l_y_f import GlyphCoordinates

def clean_contour(pts, flags, tol):
    # drop points equal to the previous one; drop on-curve points lying on the
    # straight line between their on-curve neighbours (within tol units)
    out=[]
    for p,f in zip(pts,flags):
        if out and out[-1][0]==p and (out[-1][1]&1)==(f&1): continue
        out.append((p,f))
    if len(out)>1 and out[0][0]==out[-1][0] and (out[0][1]&1)==(out[-1][1]&1): out.pop()
    changed=True
    while changed and len(out)>3:
        changed=False; n=len(out); keep=[]
        for i in range(n):
            p,f=out[i]; a,fa=out[i-1]; b,fb=out[(i+1)%n]
            if (f&1) and (fa&1) and (fb&1):
                (x0,y0),(x1,y1),(x2,y2)=a,p,b
                cross=abs((x1-x0)*(y2-y0)-(y1-y0)*(x2-x0))
                L=max(1e-9,((x2-x0)**2+(y2-y0)**2)**.5)
                if cross/L<=tol and min(x0,x2)-tol<=x1<=max(x0,x2)+tol and min(y0,y2)-tol<=y1<=max(y0,y2)+tol:
                    changed=True; continue
            keep.append((p,f))
        out=keep
    return out

MIN_SIDE=0
def scale_colr(colr, k):
    t=colr.table; seen=set()
    R=lambda v: int(round(v*k))
    def walk(p):
        if p is None or id(p) in seen: return
        seen.add(id(p)); fm=p.Format
        if fm in (4,5):
            for a in ('x0','y0','x1','y1','x2','y2'): setattr(p,a,R(getattr(p,a)))
        elif fm in (6,7):
            for a in ('x0','y0','r0','x1','y1','r1'): setattr(p,a,R(getattr(p,a)))
        elif fm in (8,9):
            p.centerX=R(p.centerX); p.centerY=R(p.centerY)
        elif fm in (12,13):
            tr=p.Transform; tr.dx=tr.dx*k; tr.dy=tr.dy*k
        elif fm in (14,15):
            p.dx=R(p.dx); p.dy=R(p.dy)
        elif fm in (1,2,3,10,11,32):
            pass
        else:
            raise SystemExit('unhandled paint format %d' % fm)
        for a in ('Paint','SourcePaint','BackdropPaint'):
            if hasattr(p,a): walk(getattr(p,a))
    for r in t.BaseGlyphList.BaseGlyphPaintRecord: walk(r.Paint)
    for p in t.LayerList.Paint: walk(p)
    if t.ClipList:
        for g,cb in t.ClipList.clips.items():
            for a in ('xMin','yMin','xMax','yMax'): setattr(cb,a,R(getattr(cb,a)))
def shrink(src, dst, upem, tol):
    f=TTFont(src)
    old=f['head'].unitsPerEm
    if upem != old:
        keep=TTFont(src)['COLR']   # scale_upem wraps every layer in a transform; scale COLR by hand
        scale_upem(f, upem)
        scale_colr(keep, upem/old)
        f['COLR']=keep
    glyf=f['glyf']; before=after=0
    for name in f.getGlyphOrder():
        g=glyf[name]
        if g.numberOfContours<=0: continue
        coords=list(g.coordinates); flags=list(g.flags); ends=g.endPtsOfContours
        before+=len(coords); start=0; nc=[]; nf=[]; ne=[]
        for e in ends:
            c=clean_contour(coords[start:e+1], flags[start:e+1], tol); start=e+1
            if len(c)<3: continue
            xs=[q[0][0] for q in c]; ys=[q[0][1] for q in c]
            if max(max(xs)-min(xs), max(ys)-min(ys)) < MIN_SIDE: continue
            nc+= [p for p,_ in c]; nf+=[fl for _,fl in c]; ne.append(len(nc)-1)
        after+=len(nc)
        if not ne:  # only invisible specks: an empty glyph (its layer draws nothing)
            from fontTools.ttLib.tables._g_l_y_f import Glyph
            glyf[name]=Glyph(); continue
        g.coordinates=GlyphCoordinates(nc); g.flags=bytearray(nf); g.endPtsOfContours=ne
        g.numberOfContours=len(ne); g.program=g.program if hasattr(g,'program') else None
    f.flavor='woff2'; f.save(dst)
    print(f'upem {upem} tol {tol}: points {before}->{after}, {os.path.getsize(dst)//1024} KB')

if __name__=='__main__':
    MIN_SIDE=float(sys.argv[5]) if len(sys.argv)>5 else 0
    shrink(sys.argv[1], sys.argv[2], int(sys.argv[3]), float(sys.argv[4]))
