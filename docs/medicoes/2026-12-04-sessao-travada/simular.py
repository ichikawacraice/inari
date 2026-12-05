"""INA-F51: simula a regra do detector nos transcripts do Claude e conta os alarmes.
Uso: python3 -I simular.py DIAS SAIDA.json"""
import json, os, sys, glob, time, collections
from datetime import datetime
DIAS=float(sys.argv[1]); SAIDA=sys.argv[2]
limite=time.time()-DIAS*86400
HUMANO={"AskUserQuestion","ExitPlanMode","EnterPlanMode","mcp__ccd_session__start_session","mcp__computer-use__request_access","mcp__computer-use__request_full_control"}
def ts(s): return datetime.fromisoformat(s.replace("Z","+00:00")).timestamp()
def eventos(caminho, agente):
    out=[]
    with open(caminho,"rb") as f:
        for linha in f:
            if linha.startswith(b'{"type":"api-request'): continue
            if not any(k in linha for k in (b'"tool_use"',b'"tool_result"',b'"type":"user"',b'stop_hook_summary',b'isApiErrorMessage',b'"type":"assistant"')): continue
            try: d=json.loads(linha)
            except Exception: continue
            t=d.get("type"); s=d.get("timestamp")
            if not s: continue
            tt=ts(s)
            if t=="system" and d.get("subtype")=="stop_hook_summary":
                if agente=="main": out.append((tt,"fim",agente,None))
                continue
            c=(d.get("message") or {}).get("content")
            if t=="user":
                if isinstance(c,list) and any(isinstance(x,dict) and x.get("type")=="tool_result" for x in c):
                    for x in c:
                        if isinstance(x,dict) and x.get("type")=="tool_result":
                            txt=x.get("content")
                            if isinstance(txt,list): txt=" ".join(y.get("text","") for y in txt if isinstance(y,dict))
                            out.append((tt,"post",agente,(x.get("tool_use_id"),bool(x.get("is_error")),str(txt)[:400])))
                    continue
                if agente!="main": continue
                texto=c if isinstance(c,str) else " ".join(x.get("text","") for x in (c or []) if isinstance(x,dict))
                if texto.startswith("[Request interrupted"): out.append((tt,"fim",agente,"interrompido"))
                else: out.append((tt,"prompt",agente,None))
            elif t=="assistant" and d.get("isApiErrorMessage"):
                if agente=="main": out.append((tt,"fim",agente,"falha"))
            elif t=="assistant" and isinstance(c,list):
                for x in c:
                    if isinstance(x,dict) and x.get("type")=="tool_use":
                        out.append((tt,"pre",agente,(x.get("id"),x.get("name"),x.get("input"))))
                    elif isinstance(x,dict) and x.get("type")=="text" and x.get("text")=="No response requested." and agente=="main":
                        out.append((tt,"fim",agente,"sintetico"))
    return out

def folga(nome, entrada):
    """Tempo que a ferramenta pode rodar calada. None = espera humano (sem prazo)."""
    if nome in HUMANO: return None
    if nome=="Bash":
        if entrada.get("run_in_background"): return 0
        to=entrada.get("timeout") or 120000
        return min(float(to),600000)/1000
    return 0

LS=[180,300,600,900]
alarmes={L:[] for L in LS}
reps=[]; sessoes=0
arquivos=[p for p in glob.glob(os.path.expanduser("~/.claude/projects/*/*.jsonl")) if os.path.getmtime(p)>=limite]
for n,p in enumerate(arquivos):
    try:
        ev=eventos(p,"main")
        for s in glob.glob(p[:-6]+"/subagents/agent-*.jsonl"): ev+=eventos(s,os.path.basename(s)[6:-6])
    except Exception: continue
    ev.sort(key=lambda e:e[0]); sessoes+=1
    em=False; ultimo=None; abertos={}; seq={}; seqerr={}
    for t,k,ag,dados in ev:
        # checa o prazo antes de aplicar o evento
        if em and ultimo is not None:
            humano=any(f is None for (_,_,f,_) in abertos.values())
            if not humano:
                for L in LS:
                    prazo=ultimo+L
                    for (ini,nome,f,_) in abertos.values():
                        prazo=max(prazo, ini+f+60)
                    if t>prazo:
                        alarmes[L].append((os.path.basename(p)[:8],datetime.fromtimestamp(ultimo).strftime('%m-%d %H:%M:%S'),round(t-ultimo),[x[1] for x in abertos.values()],k))
        if k=="prompt":
            em=True; ultimo=t; abertos.clear(); seq.clear(); seqerr.clear(); continue
        if k=="fim":
            em=False; abertos.clear(); continue
        if k=="pre":
            uid,nome,entrada=dados; entrada=entrada if isinstance(entrada,dict) else {}
            em=True
            abertos[uid]=(t,nome,folga(nome,entrada),ag)
            chave=(nome,json.dumps(entrada,sort_keys=True))
            a=seq.get(ag); seq[ag]=(chave,a[1]+1,a[2]) if a and a[0]==chave else (chave,1,t)
            if seq[ag][1]>=3: reps.append(("entrada",os.path.basename(p)[:8],ag[:6],nome,seq[ag][1],round(t-seq[ag][2]),chave[1][:140]))
        elif k=="post":
            uid,erro,txt=dados
            abertos.pop(uid,None)
            if erro:
                a=seqerr.get(ag); seqerr[ag]=(txt,a[1]+1,a[2]) if a and a[0]==txt else (txt,1,t)
                if seqerr[ag][1]>=3: reps.append(("erro",os.path.basename(p)[:8],ag[:6],"",seqerr[ag][1],round(t-seqerr[ag][2]),txt[:140]))
            else: seqerr.pop(ag,None)
        ultimo=t
    if n%300==0: print(n,len(arquivos),file=sys.stderr,flush=True)
json.dump(dict(sessoes=sessoes,alarmes={L:len(v) for L,v in alarmes.items()},ex={L:v[:80] for L,v in alarmes.items()},reps=reps),open(SAIDA,"w"),indent=0,ensure_ascii=False,default=str)
print("ok",file=sys.stderr)
