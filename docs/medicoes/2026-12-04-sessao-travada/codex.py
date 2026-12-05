"""INA-F51: silêncios no Codex entre chamadas de ferramenta, por nome da ferramenta que rodava."""
import json,glob,os,collections
from datetime import datetime
def ts(s): return datetime.fromisoformat(s.replace("Z","+00:00")).timestamp()
gaps=[]; por=collections.defaultdict(list)
for f in glob.glob(os.path.expanduser("~/.codex/sessions/**/*.jsonl"),recursive=True):
    em=False; ult=None; aberto={}
    for l in open(f):
        d=json.loads(l); p=d.get("payload") or {}; t=ts(d["timestamp"]); ty=p.get("type")
        if ty=="task_started": em=True; ult=t; aberto={}; continue
        if ty in ("task_complete","turn_aborted"): em=False; continue
        if not em: continue
        if ty in ("function_call","custom_tool_call"):
            if not aberto: gaps.append(t-ult)
            aberto[p.get("call_id")]=(t,p.get("name")); ult=t
        elif ty in ("function_call_output","custom_tool_call_output"):
            a=aberto.pop(p.get("call_id"),None)
            if a: por[a[1]].append(t-a[0])
            if not aberto: ult=t
gaps.sort(); print("modelo n",len(gaps),"p99",gaps[int(len(gaps)*.99)] if gaps else 0,"max",gaps[-1] if gaps else 0)
for k,v in por.items(): v.sort(); print(k,len(v),"p50",round(v[len(v)//2],1),"max",round(v[-1],1))
