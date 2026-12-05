"""INA-F51: repetições por rodada (mensagem do assistente = lote). Uso: python3 -I repeticoes.py DIAS SAIDA.json"""
import json,os,sys,glob,time
from datetime import datetime
DIAS=float(sys.argv[1]); SAIDA=sys.argv[2]; limite=time.time()-DIAS*86400
def ts(s): return datetime.fromisoformat(s.replace("Z","+00:00")).timestamp()
def rodadas(caminho):
    """lista de rodadas: (t, [(nome, entrada, id)]), e resultados por id: (t, erro, texto)"""
    rod={}; res={}; ordem=[]
    with open(caminho,"rb") as f:
        for linha in f:
            if b'"tool_use"' not in linha and b'"tool_result"' not in linha: continue
            if linha.startswith(b'{"type":"api-request'): continue
            try: d=json.loads(linha)
            except Exception: continue
            m=d.get("message") or {}; c=m.get("content"); s=d.get("timestamp")
            if not isinstance(c,list) or not s: continue
            for x in c:
                if not isinstance(x,dict): continue
                if d.get("type")=="assistant" and x.get("type")=="tool_use":
                    mid=m.get("id") or x.get("id")
                    if mid not in rod: rod[mid]=(ts(s),[]); ordem.append(mid)
                    rod[mid][1].append((x.get("name"),json.dumps(x.get("input"),sort_keys=True),x.get("id")))
                elif d.get("type")=="user" and x.get("type")=="tool_result":
                    txt=x.get("content")
                    if isinstance(txt,list): txt=" ".join(y.get("text","") for y in txt if isinstance(y,dict))
                    res[x.get("tool_use_id")]=(ts(s),bool(x.get("is_error")),str(txt)[:300])
    return [rod[k] for k in ordem],res
seqs=[]
arqs=[p for p in glob.glob(os.path.expanduser("~/.claude/projects/*/*.jsonl")) if os.path.getmtime(p)>=limite]
for p in arqs:
    fontes=[p]+glob.glob(p[:-6]+"/subagents/agent-*.jsonl")
    for fonte in fontes:
        try: rs,res=rodadas(fonte)
        except Exception: continue
        # ação: conjunto da rodada; erro: conjunto de erros da rodada
        ant_a=None; na=0; ini_a=0; durs=[]
        ant_e=None; ne=0; ini_e=0
        def fecha_a():
            if na>=3: seqs.append(("acao",os.path.basename(p)[:8],na,round(t_ult-ini_a),sorted(durs)[len(durs)//2] if durs else 0,ant_a[:160]))
        def fecha_e():
            if ne>=3: seqs.append(("erro",os.path.basename(p)[:8],ne,round(t_ult-ini_e),0,ant_e[:160]))
        t_ult=0
        for t,itens in rs:
            chave=json.dumps(sorted((n,e) for n,e,_ in itens))
            erros=sorted(set(res[i][2] for _,_,i in itens if i in res and res[i][1]))
            todos_erro=all(i in res and res[i][1] for _,_,i in itens)
            if chave==ant_a: na+=1
            else:
                fecha_a(); ant_a=chave; na=1; ini_a=t; durs=[]
            durs+= [res[i][0]-t for _,_,i in itens if i in res]
            ek=json.dumps(erros) if erros and todos_erro else None
            if ek and ek==ant_e: ne+=1
            else:
                fecha_e(); ant_e=ek; ne=1 if ek else 0; ini_e=t
            t_ult=t
        fecha_a(); fecha_e()
json.dump(seqs,open(SAIDA,"w"),ensure_ascii=False)
import collections
for tipo in ("acao","erro"):
    for N in (3,4,5,6,8,10):
        v=[s for s in seqs if s[0]==tipo and s[2]>=N]
        rap=[s for s in v if s[4]<60]
        print(tipo,N,len(v),"rapidas(<60s/chamada):",len(rap))
