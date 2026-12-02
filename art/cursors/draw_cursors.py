from PIL import Image
PAL={'O':(5,4,13,255),'L':(168,255,240,255),'T':(61,242,208,255),'D':(30,158,138,255),'S':(255,163,61,255),'Y':(255,224,140,255),'W':(237,233,255,255),'.':(0,0,0,0)}
def grid(rows,name,scale=1):
    h=len(rows); w=max(len(r) for r in rows)
    im=Image.new('RGBA',(w,h),(0,0,0,0))
    for y,r in enumerate(rows):
        for x,ch in enumerate(r):
            im.putpixel((x,y),PAL[ch])
    im.save(name+'.png')
    return im
arrow=[
"O.........",
"OO........",
"OLO.......",
"OLTO......",
"OLTTO.....",
"OLTTTO....",
"OLTTTTO...",
"OLTTYTTO..",
"OLTTSTTTO.",
"OLTTTTTTDO",
"OLTTTTTOOOO",
"OLTTOTTO..",
"OLTOOTDO..",
"OLO..OTDO.",
"OO...OTDO.",
"O.....OTDO",
"......OTDO",
".......OO.",
]
hand=[
"....OO..........",
"...OLTO.........",
"...OLTO.........",
"...OLTO.........",
"...OLTOOO.OO....",
"...OLTOLTOLTO...",
"OO.OLTOLTOLTOOO.",
"OLOOLTTTTTTTOLTO",
"OLTOLTTTTTTTTLTO",
".OTTLTTTTTTTTTTO",
".OLTTTTTYTTTTTTO",
"..OTTTTTSTTTTTDO",
"..OLTTTTTTTTTTDO",
"...OTTTTTTTTTDO.",
"....OTTTTTTTDDO.",
"....OOOOOOOOOO..",
]
ibeam=[
"OOO.OOO",
"OWWOWWO",
"OOOWOOO",
"..OWO..",
"..OWO..",
"..OWO..",
"..OWO..",
"..OWO..",
"..OWO..",
"..OWO..",
"..OWO..",
"..OWO..",
"..OWO..",
"OOOWOOO",
"OWWOWWO",
"OOO.OOO",
]
# loading: small crystal, facets rotate light around it (4 frames)
base=[
"......O......",
".....OAO.....",
"....OABCO....",
"...OAABCCO...",
"..OAAABCCCO..",
".OAAAABCCCCO.",
"OAAAAASCCCCCO",
".ODDDDBEEEEO.",
"..ODDDBEEEO..",
"...ODDBEEO...",
"....ODBEO....",
".....OBO.....",
"......O......",
]
shades=[('L','T','T','D'),('T','L','T','D'),('T','T','D','L'),('D','T','L','T')]
for i,(a,c,d,e) in enumerate(shades):
    rows=[r.replace('A',a).replace('C',c).replace('D','#').replace('E',e).replace('#',d).replace('B','T') for r in base]
    grid(rows,f'loading{i}')
grid(arrow,'arrow'); grid(hand,'hand'); grid(ibeam,'text')
# preview sheet at 6x
names=['arrow','hand','text','loading0','loading1','loading2','loading3']
ims=[Image.open(n+'.png') for n in names]
S=8; W=sum(im.width*S+40 for im in ims)+40; H=max(im.height for im in ims)*S+80
sheet=Image.new('RGBA',(W,H),(18,16,42,255)); x=40
for im in ims:
    big=im.resize((im.width*S,im.height*S),Image.NEAREST); sheet.alpha_composite(big,(x,40)); x+=big.width+40
sheet.convert('RGB').save('sheet.png')
