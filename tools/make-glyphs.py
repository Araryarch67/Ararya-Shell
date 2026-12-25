# For developers: takes the shapes named in config/quickshell/assets/icons/names.json out of Material Symbols, into config/quickshell/assets/icons/glyphs.json
import json
from pathlib import Path
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
import sys
here=Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).resolve().parent.parent/"config/quickshell/assets/icons"
names=json.loads((here/'names.json').read_text())
font='/usr/share/fonts/TTF/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf'
out={}
for style,fill,parts in (('line',0,('actions','places','plain')),('fill',1,('places','files'))):
    f=instantiateVariableFont(TTFont(font),{'FILL':fill,'GRAD':0,'opsz':24,'wght':400}); glyphs=f.getGlyphSet(); cmap=set(f.getGlyphOrder())
    for g in sorted({g for p in parts for g in names[p]}):
        if g not in cmap: print('no glyph',g); continue
        pen=SVGPathPen(glyphs,ntos=lambda n:str(round(n))); glyphs[g].draw(TransformPen(pen,(1,0,0,-1,0,960))); out.setdefault(style,{})[g]=pen.getCommands()
(here/'glyphs.json').write_text(json.dumps(out,indent=0,sort_keys=True)+'\n')
print({k:len(v) for k,v in out.items()},(here/'glyphs.json').stat().st_size)
