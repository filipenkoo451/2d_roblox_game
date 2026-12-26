# Crisper group icon: tighter crop plus sharpening, because Roblox shows it at about 128 px.
from PIL import Image, ImageFilter, ImageEnhance
G='/mnt/project-files/art/store/group/'
a=Image.open(G+'group_icon_A_raw.png').convert('RGB')
c=a.crop((32,42,976,986))
s=c.resize((420,420),Image.LANCZOS)
s=ImageEnhance.Contrast(s).enhance(1.08); s=ImageEnhance.Color(s).enhance(1.12)
s=s.filter(ImageFilter.UnsharpMask(3.2,70,0)).filter(ImageFilter.UnsharpMask(1.2,60,0))
s.save('crisp420.png'); s.resize((840,840),Image.LANCZOS).save('crisp.png')
