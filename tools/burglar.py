from PIL import Image
PAL={'o':(35,26,33),'r':(184,52,46),'R':(132,36,40),'s':(238,190,150),'S':(205,148,112),'e':(35,26,33),
'g':(70,96,66),'G':(48,66,48),'p':(58,58,78),'P':(42,42,58),'b':(52,38,32),'y':(150,118,76),'Y':(112,86,54)}
HEAD_DOWN=[
"................",
".....oooooo.....",
"....orrrrrro....",
"...orrrrrrrro...",
"...orrrrrrrro...",
"..oRRRRRRRRRRo..",
"..oRrRrRrRrRRo..",
"...osssssssso...",
"...osesssseso...",
"...osesssseso...",
"....oSssssSo....",
]
BODY_DOWN=[
"...ooggggggoo...",
"..ogggGggGgggo..",
"..oggGggggGggo..",
".osgGggggggGgso.",
".osoGggggggGoso.",
"..ooGGGGGGGGoo..",
]
HEAD_UP=[
"................",
".....oooooo.....",
"....orrrrrro....",
"...orrrrrrrro...",
"...orrrrrrrro...",
"..oRRRRRRRRRRo..",
"..oRrRrRrRrRRo..",
"...oRRRRRRRRo...",
"...oRRRRRRRRo...",
"...oSSSSSSSSo...",
"....oSSSSSSo....",
]
BODY_UP=[
"...ooggggggoo...",
"..oggoyyyyoggo..",
"..ogoyyyyyyogo..",
".osgoyYyyYyogso.",
".osooYYYYYYoGso.",
"..ooGoooooooo...",
]
HEAD_SIDE=[
"................",
".....ooooo......",
"....orrrrro.....",
"...orrrrrrro....",
"...orrrrrrro....",
"..oRRRRRRRRRo...",
"..oRrRrRRRRRo...",
"...oRRssssso....",
"...oRRssseso....",
"...oRRsssssoo...",
"....oSSsssso....",
]
BODY_SIDE=[
"....oggggggo....",
"...oyogggggo....",
"...oyygGgggo....",
"...oyygGggsso...",
"...oYYgGggsoo...",
"....ooGGGGo.....",
]
LEGS_FRONT=[
["...oppppppppo...","...opppoopppo...","...opppoopppo...","...obbboobbbo...","...oooooooooo...","................"],
["...oppppppppo...","...opppoopppo...","...obbboopppo...","...oooooobbbo...","........ooooo...","................"],
["...oppppppppo...","...opppoopppo...","...opppoobbbo...","...obbboooooo...","...ooooo........","................"],
]
LEGS_SIDE=[
["....oppppppo....","....opppPppo....","....opppPppo....","....obbbbbbbo...","....ooooooooo...","................"],
["....oppppppo....","...oppppoppo....","...oppo..oppo...","...obbo..obbbo..","...oooo..ooooo..","................"],
["....oppppppo....","....oppPpppo....",".....oppPpo.....",".....obbbbbo....",".....ooooooo....","................"],
]
def frames():
    out={}
    for d,(H,B,L) in {'down':(HEAD_DOWN,BODY_DOWN,LEGS_FRONT),'up':(HEAD_UP,BODY_UP,LEGS_FRONT),'side':(HEAD_SIDE,BODY_SIDE,LEGS_SIDE)}.items():
        for i in range(3):
            rows=H+B+L[i]
            out[f'{d}{i}']=rows
    return out
if __name__=='__main__':
    fr=frames(); s=8
    img=Image.new('RGBA',(9*20*s//1+20,26*s),(90,110,90,255))
    for k,(name,rows) in enumerate(fr.items()):
        for y,row in enumerate(rows):
            assert len(row)==16,(name,y,row,len(row))
            for x,c in enumerate(row):
                if c!='.':
                    for a in range(s):
                        for b in range(s): img.putpixel((k*18*s+x*s+a+4,y*s+b+4),PAL[c]+(255,))
        assert len(rows)==23,(name,len(rows))
    img.save('/tmp/claude-0/s/060001722558/scratchpad/look/burglar.png'); print('ok')
