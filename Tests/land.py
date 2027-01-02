from PIL import Image,ImageDraw
import math,random,json
from pathlib import Path
out=Path('Sources/Masterhood'); catalog=out/'Resources/Assets.xcassets'
fields=[]
for z,(a,b,c) in enumerate([(9,34,22),(17,41,30),(6,27,39)]):
 random.seed(30+z);R=random.randint
 m=[list('.'*48) for _ in range(40)]
 for y in range(40):
  for x in range(48):
   v=19+int(3*math.sin(x*.19+z))
   if y in range(v,v+3):m[y][x]='=' if min(abs(x-a),abs(x-b))<=1 else '~'
   elif min(x,y,47-x,39-y)<2:m[y][x]='#'
   elif ((x-11-z*6)**2+2*(y-29)**2<29 or (x-32+z*8)**2+2*(y-10)**2<25):m[y][x]='#'
   elif math.sin(x*.57+z)*math.cos(y*.45)>.5 or R(0,18)==0:m[y][x]='T'
 def path(*ps):
  for (x,y),(u,v) in zip(ps,ps[1:]):
   for i in range(81):
    X=round(x+(u-x)*i/80);Y=round(y+(v-y)*i/80)
    for j in range(Y-1,Y+2):
     for k in range(X-1,X+2):
      if m[j][k] not in '~=':m[j][k]=':' if j==Y or k==X else '.'
 path((24,36),(24,31),(a,26),(a,14),(c,5),(b,14),(b,26),(24,31))
 path((a,14),(23,11),(b,14));path((a,26),(6,33),(24,34),(41,32),(b,26));path((23,11),(c,5));path((24,31),(29,27),(b,26))
 spots=[(22,33,'Camp'),(26,31,'Duel'),(a,25,'Rune'),(b,15,'Duel'),(6,33,'Warp'),(a,13,'Warp'),(23,11,'Rune'),(41,32,'Camp'),(c,5,'Boss' if z==2 else 'Gate'),(29,27,'Duel')]
 if z:spots.append((24,36,'Back'))
 for x,y,t in spots:
  for j in range(y-1,y+2):
   for k in range(x-1,x+2):
    if m[j][k] not in '~=':m[j][k]=':'
 q=[(24,33)];seen=set(q)
 for x,y in q:
  for i,j in [(x-1,y),(x+1,y),(x,y-1),(x,y+1)]:
   if m[j][i] in '.:=' and (i,j) not in seen:q.append((i,j));seen.add((i,j))
 assert all((x,y) in seen for x,y,t in spots);print(z,len(seen),len(spots))
 im=Image.new('RGB',(768,640));d=ImageDraw.Draw(im)
 g,h,l=[('#427660','#28504c','#8eb961'),('#33677a','#213c5a','#6eb8af'),('#624376','#352d5d','#bc739a')][z]
 for j,row in enumerate(m):
  for i,t in enumerate(row):
   x=i*16;y=j*16;d.rectangle((x,y,x+15,y+15),g)
   for _ in range(8):
    X=x+R(1,13);Y=y+R(1,13);d.line((X,Y,X+1,Y-1),random.choice([l,h,g]))
   if t==':':
    d.rectangle((x,y,x+15,y+15),'#b89469');
    for _ in range(4):
     X=x+R(0,12);Y=y+R(1,14);d.line((X,Y,X+3,Y),random.choice(['#d2b782','#98725e']))
   if t in '~=':
    d.rectangle((x,y,x+15,y+15),'#19557c');d.line((x+2,y+R(4,8),x+9,y+6),'#52c3ca');d.line((x+8,y+12,x+14,y+12),'#367fa1')
    if m[j-1][i] not in '~=':d.rectangle((x,y,x+15,y+3),'#193758')
   if t=='=':
    for k in range(0,16,4):d.rectangle((x,y+k,x+15,y+k+2),'#c9884c');d.line((x,y+k,x+15,y+k),'#ffcb75')
   if t=='#':
    d.rectangle((x,y,x+15,y+15),'#393049');d.rectangle((x+1,y,x+14,y+13),'#625674');d.rectangle((x,y,x+15,y+5),'#aa8791');d.line((x,y,x+15,y),'#efc68f');d.rectangle((x+3,y+6,x+5,y+12),'#4f4164')
 for j,row in enumerate(m):
  for i,t in enumerate(row):
   if t!='T':continue
   x=i*16+8;y=j*16+11;d.ellipse((x-8,y-5,x+12,y+3),'#15283d');d.rectangle((x-3,y-13,x+3,y),'#5a3841');d.line((x-2,y-10,x-2,y),'#b5734d')
   for k,shade in enumerate(['#132d42',h,g,l]):
    r=11-k*2;Y=y-13-k*4;d.ellipse((x-r,Y-6,x+r,Y+6),shade);d.ellipse((x-r+2,Y-10,x+2,Y+1),shade)
 name='Vale'+str(z);p=catalog/(name+'.imageset');p.mkdir(exist_ok=True);im.save(p/(name+'.png'));(p/'Contents.json').write_text(json.dumps({'images':[dict(idiom='universal',scale='1x',filename=name+'.png')],'info':dict(version=1,author='xcode')}))
 fields.append('Field(name: "'+name+'", rows: '+json.dumps([''.join(r) for r in m])+', sites: ['+', '.join('Site(%d,%d,"%s")'%s for s in spots)+'])')
(out/'Regions.swift').write_text('extension Field {\n    static let regions = [\n'+',\n'.join(fields)+'\n    ]\n}\n')
