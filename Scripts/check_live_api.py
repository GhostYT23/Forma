#!/usr/bin/env python3
"""Download two OFF staging fixtures; test network/parser without writing to the service."""
import argparse,base64,json,pathlib,urllib.request
p=argparse.ArgumentParser();p.add_argument('output',type=pathlib.Path);args=p.parse_args();args.output.mkdir(parents=True,exist_ok=True)
headers={'User-Agent':'Forma/0.1 (personal iOS nutrition diary)','Authorization':'Basic '+base64.b64encode(b'off:off').decode()}
paths={'product':'/api/v3/product/3017620422003.json','search':'/cgi/search.pl?search_terms=yogurt&search_simple=1&action=process&json=1&page_size=2'}
report=[]
for name,path in paths.items():
 request=urllib.request.Request('https://world.openfoodfacts.net'+path,headers=headers)
 with urllib.request.urlopen(request,timeout=25) as response:
  data=response.read();json.loads(data);(args.output/(name+'.json')).write_bytes(data)
  report.append({'endpoint':path,'status':response.status,'bytes':len(data)})
(args.output/'report.json').write_text(json.dumps(report,indent=2));print(json.dumps(report))
