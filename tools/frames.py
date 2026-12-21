"""Bake original layered card hardware. Run from project root with Pillow, numpy and scipy."""
import numpy as np
from scipy.ndimage import gaussian_filter as blur, distance_transform_edt as edt
from PIL import Image,ImageDraw

S=2
size=(400*S,560*S)
Y,X=np.mgrid[:size[1],:size[0]].astype('f')/S
X-=200
Y-=280
rng=np.random.default_rng(12)
noise=rng.normal(size=X.shape).astype('f')
grain=noise*.021+blur(noise,(.65,6))*.12+blur(noise,5)*.28
ramps={
'g':'1c0c0a 54230e 91602e ca994c e6c474 f8df97 fffff3',
's':'0b0d20 263049 506482 90a6be d1e3eb f5ffff ffffff',
'b':'050718 081129 12204a 24407b 668fcb b0e7ff ffffff',
't':'070a18 0e1326 131c32 26344d 485877 9ea7bd ffffff',
'r':'300519 67071f af0929 dd1b3a ff5861 ffa684 ffffff',
'a':'451511 9d3605 d76003 fc9408 ffcb37 fff6aa ffffff',
'o':'03062b 051854 053697 1273ea 20cfff 97ffff ffffff'}
def color(k,v):
    pal=np.array([list(bytes.fromhex(i)) for i in ramps[k].split()])
    return np.stack([np.interp(v,np.linspace(0,1,7),ch) for ch in pal.T],-1).astype('uint8')
def mask(pts):
    m=Image.new('L',size)
    ImageDraw.Draw(m).polygon([((x+200)*S,(y+280)*S) for x,y in pts],255)
    return np.asarray(m)>0
def border(w,top,bot,d):
    return mask([(-w+d,top),(w-d,top),(w,top+d),(w,bot-d),(w-d,bot),(-w+d,bot),(-w,bot-d),(-w,top+d)])
def put(m,k,v):
    a=np.zeros((*m.shape,4),'uint8')
    a[m,:3]=color(k,v[m])
    a[m,3]=255
    base.alpha_composite(Image.fromarray(a))
def shade(m,strength=.76,rad=3):
    sh=Image.new('RGBA',size,(3,2,14,0))
    sh.putalpha(Image.fromarray((blur(m.astype('f'),rad*S)*strength*255).astype('uint8')))
    base.alpha_composite(sh,(0,int(rad*S)))

def relief(m,k='g',w=3):
    shade(m,.67,2)
    d=edt(m).astype('f')/S
    dy,dx=np.gradient(blur(np.minimum(d,w),1.4))
    light=(.52*dx+.85*dy)*S
    v=.57+.23*light-.06*Y/240+grain*.22-.16*(d<.85)
    if k!='g': v=.4+.14*light+grain*.16
    put(m,k,v)

def save(name):
    base.save('art/frames/'+name+'.png')

for spell in [False,True]:
    base=Image.new('RGBA',size)
    r=np.hypot(X,Y+99)
    if spell:
        # Original outer and inner radii were 165 and 148.
        hole=r<148*.8
        body=mask([(-168,12),(-107,-37),(107,-37),(168,12),(168,227),(157,238),(-157,238),(-168,227)])
        inner=mask([(-155,19),(-96,-22),(96,-22),(155,19),(155,213),(146,225),(-146,225),(-155,213)])
    else:
        body=border(165,-238,238,14)&(X-Y<=385)
        inner=border(150,-222,225,7)
        hole=inner
    shade(body&~hole,.65,6)
    put(inner&~hole,'t',.22+.09*np.cos(X*.013)+grain*.2)
    relief(body&~inner&~hole,'g',4)
    if spell:
        relief((r<=165*.8)&~hole,'g',4)
    else:
        for sign,tone in [(-1,'a'),(1,'r')]:
            def side(pts): return mask([(x*sign,y) for x,y in pts])
            relief(side([(69,238),(88,183),(157,183),(168,194),(168,238)]))
            relief(side([(78,231),(93,190),(154,190),(161,197),(161,231)]),tone,4)
    relief(mask([(0,210),(25,232),(0,254),(-25,232)]))
    radius=np.hypot(X+113,Y+184) if spell else np.hypot(X+139,Y+207)
    energy_radius=40.8
    blue_radius=energy_radius*.85
    relief(radius<energy_radius)
    put(radius<blue_radius,'o',.31-.003*(Y+207)-.11*(radius/blue_radius)**4)
    save('spell' if spell else 'fighter')
for extra in [0,48]:
    base=Image.new('RGBA',size)
    # Offset all six edges by the same perpendicular distance.
    slope=16/31
    def shield(inset):
        w=31-inset
        h=34-inset*np.hypot(1,slope)
        return (abs(X)<=w)&(abs(Y-extra/2)+slope*abs(X)<=h+extra/2)
    relief(shield(0))
    put(shield(6),'t',.28+grain*.2)
    save('shield_double' if extra else 'shield')
