# GERA game/data/yard_run.json (níveis, metas, trechos e tempos da Corrida do quintal). Rode dentro de game/:
#   python3 ../tools/corrida_dados.py
# Depois meça com tests/yard_run_measure.gd. Não edite o JSON à mão.
import json
S=[]
def s(id,mn,rows,mx=99): S.append({"id":id,"min":mn,"max":mx,"rows":rows})
# nível 1: trocar de pista, pular tronco e cerca, abaixar na placa
s("abre",1,["... .-.","CC. ../","... .-.",".CC \\.."],4)
s("tronco",1,["LLL .a.","... .o."],6)
s("cerca_lado",1,["C.C .-.","... ./.","FFF ..a"],6)
s("placa",1,["GGG .o.","... o.o"],6)
s("caixas",1,["C.. ..-","..C -..","C.. ..-"],6)
s("barris",1,["B.B .-.",".B. o..",".BB o.."],6)
s("escolhe",1,["FCG a.o","... .o."],8)
s("vai_e_volta",1,["CC. ../",".CC /..","... .-."],5)
# 2: ossinho no alto do pulo, poça e varal
s("ossinho",2,["PPP .b.","... .o."],7)
s("varal",2,["VVV o.o","LLL .b."],8)
s("poca_lado",2,["CPC .b.","... ./.","CCV ..o"],8)
s("dois_ossos",2,["LCL b.b","... .-.","CPC .b."],9)
s("pula_abaixa",2,["LLL .a.","GGG .o.","FFF .b."],99)
s("espantalho",2,["S.S .-.",".S. o.o","LSL b.b"],8)
# 3: fardos com rampa e letras
s("rampa",3,["R.. o..","=.. -..","=C. -..","... t.."],8)
s("rampa_meio",3,[".R. .o.","C=C .-.","C=C .b.","... .t."],99)
s("corredor",3,["R.R o.o","=.= -.-","=L= .b.","... .t."],9)
s("sobe_troca",3,["R.. o..","==. .-.",".=C .-.","... t.t"],99)
# 4: petisco em dobro: muito petisco nas pistas
s("fartura",4,["... .o.","... -.-","C.C -.-","L.L o.o"],9)
s("fartura_salto",4,["W.W .o.","... -.-","GGG -.-","... t.b"],99)
s("carrinho",4,["W.. .o.",".W. b..","WLW .b."],99)
# 5: galinha
s("galinha",5,["hhh .o.","... .-."],6)
s("galinhas",5,["h.C .b.","... o..","C.h .b."],99)
s("galinha_varal",5,["VhV .b.","... .t.","LLL a.a"],99)
# 6: muita coisa para derrubar no turbo
s("fileira",6,["BFB .o.","... .-.","C.B .o.",".CC o.."],8)
s("cerca_tripla",6,["FFF .b.","PPP .a.","GGG .o."],99)
# 7: fardo rolando
s("rolando",7,["w.. ..o","..w o..",".w. b.b"],99)
s("rolando_dois",7,["w.w .-.","... .t.",".ww o.."],99)
s("rola_pula",7,["wLw .b.","... .o.","VwV o.o"],99)
# 8: gralha (vem voando: abaixe)
s("gralha",8,["ggg .o.","... .-."],99)
s("gralha_pula",8,["gLg .b.","... .o.","LgL o.o"],99)
# 8 a 10
s("zigue",8,["CC. ..o",".CC o..","CC. ..b"],99)
s("aperto",8,["CLC .b.","CGC .o.","CFC .b."],99)
s("tudo",8,["WhG .b.","FwP b.b","... .o.","GCL o.b"],99)
s("teto",9,["R.. o..","=ww -..","=CL b..","... t.."],99)
s("corre",9,["ChC .b.","VwV o.o","PPP b.b","CC. ..o"],99)
s("mestre",10,["wFw .b.","GGG o.o","CC. ..b",".wC o..","hhh .b."],99)
need={1:([50,90,120],"treats","ui/yard/treat_carrot","Petiscos na pista","Junte os petiscos da pista!","Junte petiscos",["petisco","petiscos"]),
 2:([3,6,9],"bones","ui/yard/treat_bone","Ossinhos no alto","O ossinho fica no alto: pule para pegar!","Pegue ossinhos",["ossinho","ossinhos"]),
 3:([4,9,14],"letters","ui/yard/run/letter","O nome dele","Pegue T, I, R e O para escrever o nome dele!","Pegue letras",["letra","letras"]),
 4:([70,115,145],"treats","ui/yard/treat_carrot","Petisco em dobro","Com o ×2, cada petisco vale dois!","Junte petiscos",["petisco","petiscos"]),
 6:([3,5,7],"smash","ui/yard/run/turbo","Derruba tudo","Pegue o raio e derrube o que vier!","Derrube tudo",["derrubado","derrubados"])}
# nível: (aviso, velocidade, batida, corações, cortes, cenário, poderes em ordem, um poder a cada tantos segundos)
N=[("Três pistas e um ímã!",560,1.1,4,[0,0],"garden",["magnet"],11),
 ("Voe com os balões!",600,1.0,4,[0,0],"garden",["fly","magnet"],9),
 ("Suba nos fardos!",640,.95,4,[0,0],"river",["bubble","fly","magnet"],7.5),
 ("Petisco em dobro!",680,.92,4,[0,0],"river",["double","magnet","bubble"],6.5),
 ("Galinha e trampolim!",715,.88,4,[4200,5900],"orchard",["spring","bubble","magnet"],6.5),
 ("Turbo: derrube tudo!",750,.85,4,[0,0],"orchard",["turbo","bubble"],4.5),
 ("O fardo rola!",785,.82,3,[4900,7200],"autumn",["bubble","spring","double","turbo"],6.5),
 ("Olha a gralha!",820,.79,3,[4200,5600],"autumn",["turbo","bubble","fly","double"],6.5),
 ("Corrida na noite!",860,.76,3,[5400,7900],"night",["bubble","double","spring","magnet"],6.5),
 ("Mestre da corrida!",900,.73,3,[4900,7100],"night",["bubble","turbo","double","fly"],6)]
L=[]
for n,(txt,sp,be,he,pa,th,to,ev) in enumerate(N,1):
    l={"level":n,"text":txt,"speed":sp,"beat":be,"hearts":he,"paws":pa,"theme":th,"toys":to,"toy_every":ev}
    if n==2: l["from"]=2
    if n in need:
        k=need[n]; l["goal"]={"kind":k[1],"need":k[0],"icon":k[2],"name":k[3],"how":k[4],"todo":k[5],"left":k[6]}
    L.append(l)
d={"_":"Corrida do quintal: motor em scripts/state/yard_run.gd, regras em docs/plans/corrida/01_JOGO.md. Linha de trecho = 'obstáculos petiscos [batidas]'.",
"schema":1,
"match":{"seconds":35,"ramp":0.07,"lead":1.5,"tail":2.2,"home_seconds":1.9,"out_seconds":1.3},
"lane":{"width":105,"seconds":0.17},
"jump":{"height":122,"seconds":0.64,"buffer":0.2,"drop":900},
"duck":{"seconds":0.62},
"hit":{"side":44,"depth":14,"low":28,"high":92,"safe_seconds":1.5,"drop":12,"slow":0.5,"slow_seconds":0.55},
"bale":{"height":62,"ramp":95,"step":26},
"hen":{"reach":520,"pace":0.34},
"roller":{"rush":0.55},
"magnet":{"seconds":5,"reach":170},
"fly":{"height":165,"seconds":3.6},
"spring":{"height":230,"seconds":1.3},
"double":{"seconds":7},
"turbo":{"seconds":2.6,"pace":1.5},
"letters":{"every":0.85},
"points":{"treat":10,"bone":40,"letter":30,"word":200,"smash":15,"combo_step":10,"max_mult":4},
"lesson":{"speed":430,"beat":1.5,"rows":["... .-.","CC. ../","... ..-",".CC \\..","... -..","LLL a..","... .-.","GGG .o.","... .-.","LCG a.o"]},
"rewards":{"level_coins":3},
"progress":{"paws_xp":[100,100,100],"master_score":9999},
"challenge":{"coins":10,"list":[
 {"kind":"treats","need":60,"text":"Pegue 60 petiscos","icon":"ui/yard/treat_carrot","min_level":1},
 {"kind":"jumps","need":12,"text":"Pule 12 vezes","icon":"ui/yard/menu_run","min_level":1},
 {"kind":"bones","need":5,"text":"Pegue 5 ossinhos","icon":"ui/yard/treat_bone","min_level":2},
 {"kind":"combo","need":40,"text":"Pegue 40 sem bater","icon":"ui/yard/star","min_level":1}]},
"levels":L,"segments":S}
t=json.dumps(d,ensure_ascii=False,indent=1)
import re
t=re.sub(r'\[\n\s+((?:[^\[\]{}]|\n)*?)\n\s+\]',lambda m:'['+re.sub(r'\n\s+',' ',m.group(1))+']',t)
t=re.sub(r'\{\n\s+([^\[{}]*?(?:\[[^\[\]{}]*\][^\[{}]*?)*)\n\s+\}',lambda m:'{'+re.sub(r'\n\s+',' ',m.group(1))+'}',t)
open('data/yard_run.json','w').write(t+'\n'); json.loads(t)
