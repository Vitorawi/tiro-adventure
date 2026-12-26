from PIL import Image,ImageDraw,ImageFont
F='../../../../game/assets/fonts/'
import glob;fs=glob.glob(F+'*redoka*.ttf');print(fs)
def f(n):
    t=ImageFont.truetype(fs[0],n); t.set_variation_by_axes([600] if len(t.get_variation_axes())==1 else [600,100]); return t
K=1.5;w,h=int(390*K),int(844*K);gap=48;top=190
W=w*3+gap*4;H=h+top+100
i=Image.new('RGB',(W,H),'#fff6e6');d=ImageDraw.Draw(i)
for k,(n,a,b) in enumerate([('hoje','Ângulo de hoje','o que está atrás some'),('casa','Ângulo da Casa','cada coisa no seu lugar'),('longe','Afastando a câmera','quase a praça toda de uma vez')]):
    im=Image.open(n+'.png').convert('RGB').resize((w,h),Image.LANCZOS)
    m=Image.new('L',(w,h),0);ImageDraw.Draw(m).rounded_rectangle((0,0,w-1,h-1),54,fill=255)
    x=gap+k*(w+gap);i.paste(im,(x,top),m)
    d.text((x+w/2,70),a,font=f(54),fill='#5a3423',anchor='mm');d.text((x+w/2,135),b,font=f(36),fill='#9a6b4f',anchor='mm')
d.text((W/2,H-48),'Maquete de blocos com a mesma praça nos três, só para comparar o ângulo. Não é a arte.',font=f(34),fill='#9a6b4f',anchor='mm')
i.save('comparar.jpg',quality=88);print(i.size)
