#!/usr/bin/env python3
"""Deterministic import of USDA SR Legacy 2018, CC0. No fabricated nutrient values."""
import argparse,csv,hashlib,json,pathlib,re,urllib.request,zipfile
ROOT=pathlib.Path(__file__).resolve().parents[1]
URL='https://fdc.nal.usda.gov/fdc-datasets/FoodData_Central_sr_legacy_food_json_2018-04.zip'
MAP={1008:('energy','kcal'),1003:('protein','g'),1005:('carbs','g'),1004:('fat','g'),1079:('fiber','g'),2000:('sugar','g'),1258:('saturated','g'),1292:('monoFat','g'),1293:('polyFat','g'),1093:('sodium','mg'),1253:('cholesterol','mg'),1106:('vitaminA','µg'),1165:('b1','mg'),1166:('b2','mg'),1167:('b3','mg'),1170:('b5','mg'),1175:('b6','mg'),1177:('folate','µg'),1178:('b12','µg'),1162:('vitaminC','mg'),1114:('vitaminD','µg'),1109:('vitaminE','mg'),1185:('vitaminK','µg'),1087:('calcium','mg'),1089:('iron','mg'),1090:('magnesium','mg'),1091:('phosphorus','mg'),1092:('potassium','mg'),1095:('zinc','mg'),1098:('copper','mg'),1101:('manganese','mg'),1103:('selenium','µg')}
IT={171477:'Petto di pollo, solo carne, arrosto',171478:'Petto di pollo, solo carne, in umido',171287:'Uovo intero crudo',171413:'Olio di oliva',169705:'Avena',170894:'Yogurt greco bianco senza grassi',170903:'Yogurt greco bianco parzialmente scremato',171304:'Yogurt greco bianco intero',173944:'Banana cruda',171688:'Mela cruda con buccia',169756:'Riso bianco a chicco lungo crudo, non arricchito',169757:'Riso bianco cotto senza sale, non arricchito',173709:'Tonno al naturale sgocciolato',173708:'Tonno sott’olio sgocciolato',172217:'Latte intero 3,25%, non fortificato',172421:'Lenticchie bollite senza sale',168927:'Pasta secca non arricchita',174030:'Macinato di manzo crudo, 10% grassi',168249:'Filetto di maiale crudo, parte magra',168251:'Lonza di maiale cruda, parte magra',170026:'Patata cruda con buccia',170379:'Broccoli crudi'}
ALIASES={'chicken':'pollo','breast':'petto','raw':'crudo cruda crudi crude','cooked':'cotto cotta cotti cotte','roasted':'arrosto','fried':'fritto','rice':'riso','oats':'avena','oat':'avena','beef':'manzo bovino','pork':'maiale suino','turkey':'tacchino','duck':'anatra','lamb':'agnello','tuna':'tonno','salmon':'salmone','cod':'merluzzo','shrimp':'gamberi','egg':'uovo uova','eggs':'uova','milk':'latte','cheese':'formaggio','greek':'greco','lentils':'lenticchie','beans':'fagioli','chickpeas':'ceci','peas':'piselli','potatoes':'patate patata','spinach':'spinaci','carrots':'carote carota','tomatoes':'pomodori pomodoro','zucchini':'zucchine zucchina','lettuce':'lattuga','onions':'cipolle cipolla','garlic':'aglio','peppers':'peperoni','apples':'mela mele','bananas':'banana banane','oranges':'arancia arance','strawberries':'fragole','blueberries':'mirtilli','peaches':'pesche','pears':'pere','grapes':'uva','lemon':'limone','almonds':'mandorle','walnuts':'noci','peanuts':'arachidi','hazelnuts':'nocciole','pumpkin':'zucca','seeds':'semi','oil':'olio','olive':'oliva','butter':'burro','bread':'pane','flour':'farina','honey':'miele','sugar':'zucchero','coffee':'caffe','tea':'te','chocolate':'cioccolato','whole':'intero','skim':'scremato','water':'acqua','dry':'secco secca','canned':'scatola','salt':'sale','mushrooms':'funghi'}
with (ROOT/'Scripts/nomi_italiani.tsv').open(encoding='utf-8',newline='') as table:
 LABELS={int(row['fdc_id']):row for row in csv.DictReader(table,delimiter='\t')}
IT.update({fid:row['nome'] for fid,row in LABELS.items()})
def search_aliases(fid,low):
 generic={v for k,v in ALIASES.items() if re.search(r'\b'+re.escape(k)+r'\b',low)}
 return sorted(generic | set(LABELS.get(fid,{}).get('sinonimi','').split(';')) - {''})
def main():
 p=argparse.ArgumentParser();p.add_argument('--archive',type=pathlib.Path);a=p.parse_args();archive=a.archive or ROOT/'Scripts/usda-source.zip'
 if not archive.exists(): urllib.request.urlretrieve(URL,archive)
 with zipfile.ZipFile(archive) as z: foods=json.loads(z.read(z.namelist()[0]))['SRLegacyFoods']
 out=[];methods={}
 for f in foods:
  fid=f['fdcId'];original=f['description'];low=original.lower();values={};derivations={}
  if all(x in low for x in ['chicken','breast','skinless','boneless']) and low.endswith('raw') and 'solution' not in low: IT[fid]='Petto di pollo senza pelle e ossa, crudo'
  for n in f['foodNutrients']:
   spec=MAP.get(n['nutrient']['id'])
   if not spec or 'amount' not in n: continue
   key,unit=spec;assert n['nutrient']['unitName'].lower().replace('ug','µg')==unit.lower()
   if n['amount']<0:continue
   values[key]=n['amount'];derivations[key]=n.get('foodNutrientDerivation',{}).get('description','Not specified')
  out.append({'id':f'usda:{fid}','name':IT.get(fid,original),'originalName':original,'aliases':search_aliases(fid,low),'category':f.get('foodCategory',{}).get('description','USDA'),'source':'USDA SR Legacy 2018','sourceURL':f'https://fdc.nal.usda.gov/food-details/{fid}/nutrients','license':'CC0-1.0','basis':'g','referenceAmount':100,'nutrients':{'values':values,'partial':[]},'portions':[{'id':str(x['id']),'name':f"{x.get('amount',1):g} {x.get('modifier','porzione')}",'amount':x['gramWeight']} for x in f.get('foodPortions',[]) if x.get('gramWeight',0)>0],'note':'USDA: per 100 g di parte edibile. I carboidrati totali includono le fibre, diversamente dalle etichette UE. Verifica preparazione e nome originale.'})
  methods[str(fid)]=derivations
 out.sort(key=lambda f:f['id']);dest=ROOT/'Sources/FormaCore/Resources/catalog.json';dest.write_text(json.dumps(out,ensure_ascii=False,separators=(',',':')))
 (ROOT/'Docs/catalog_manifest.json').write_text(json.dumps({'source':URL,'release':'SR Legacy April 2018','archiveSHA256':hashlib.sha256(archive.read_bytes()).hexdigest(),'catalogSHA256':hashlib.sha256(dest.read_bytes()).hexdigest(),'recordCount':len(out),'translatedNames':len(IT),'license':'CC0-1.0'},indent=2))
 (ROOT/'Docs/nutrient_derivations.json').write_text(json.dumps(methods,separators=(',',':')))
 print('Imported',len(out),'records;',len(IT),'Italian names')
if __name__=='__main__':main()
