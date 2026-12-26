"""python screens.py <wide painting> <out prefix>: phone, wide phone and tablet screens with the game's sprites on the extended painting"""
import json,sys
from PIL import Image,ImageDraw,ImageFont
art,out=sys.argv[1:3]; U=1935; k=1.5  # drawn at 1.5 px per game unit
bg0=Image.open(art).convert('RGBA').resize((round(1935*k),round(1290*k)),Image.LANCZOS)
f=1935/1564; stops=[((110+x*1344)*f*k,(154+y*756)*f*k) for x,y in json.load(open('tools/map_art/paint/guide_stand.json'))['stops']]
load=lambda p,s:(lambda i:i.resize((round(i.width*s),round(i.height*s)),Image.LANCZOS))(Image.open(p).convert('RGBA'))
new='captures/map_new/'; bg=bg0.copy(); put=lambda i,x,y:bg.alpha_composite(i,(round(x-i.width/2),round(y-i.height/2)))
def words(im,t,x,y,size,font,fill,a='mm'): ImageDraw.Draw(im).text((x,y),t,font=ImageFont.truetype('assets/fonts/'+font,round(size*k)),fill=fill,anchor=a,stroke_width=round(2.5*k),stroke_fill='#1c1420')
CATS=[['cat01','cat02'],['cat03'],['cat07'],['cat09'],['cat05'],['cat04'],['cat08'],['cat06'],['cat10'],[]]; ST=[3,2,3]
for i,(x,y) in enumerate(stops):
    op=i<=3
    for n,c in enumerate(CATS[i]):
        s=load(f'assets/{c}.png',66*k/128)
        if not op: s=Image.composite(Image.new('RGBA',s.size,'#171524'),Image.new('RGBA',s.size),s.getchannel('A').point(lambda a:255 if a>150 else a//2))
        put(s,x+(60+n*44)*k,y-8*k)
    put(load(new+f"map_{'stop' if op else 'stop_locked'}.png",k/1.5*.86),x,y)
    if op:
        words(bg,str(i+1),x,y-1.5*k,26,'PermanentMarker-Regular.ttf','#fff4d6')
        for n in range(3): put(load(f"assets/{'star' if i<3 and n<ST[i] else 'star_empty'}.png",26*k/Image.open('assets/star.png').width),x+(n-1)*23*k,y+(37-(3 if n!=1 else 0))*k)
    else: put(load('assets/lock.png',30*k/Image.open('assets/lock.png').width),x,y-2*k)
x,y=stops[3]; put(load(new+'map_van.png',k/1.5*.95),x-78*k,y+2*k)
for name,w,h in (('phone',1664,768),('wide',1877,768),('tablet',1664,1248)):
    W,H=round(w*k),round(h*k); c=bg.crop(((bg.width-W)//2,(bg.height-H)//2,(bg.width-W)//2+W,(bg.height-H)//2+H))
    words(c,'<- Voltar',34*k,44*k,38,'Merienda-Regular.ttf','#f0f0f0','lm'); s=load('assets/star.png',44*k/Image.open('assets/star.png').width); c.alpha_composite(s,(round(W-150*k-s.width/2),round(42*k-s.height/2))); words(c,'8/30',W-122*k,44*k,34,'Merienda-Regular.ttf','#ffe08a','lm')
    c.convert('RGB').save(f'{out}_{name}.jpg',quality=90); print(name,c.size)
