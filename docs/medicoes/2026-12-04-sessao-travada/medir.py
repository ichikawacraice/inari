"""INA-F51: mede silêncios e repetições nos transcripts do Claude Code.

Uso: python3 -I medir.py DIAS SAIDA.json
Para cada sessão (arquivo principal + subagents/), junta os eventos de ferramenta em ordem de tempo e mede:
- silencio_pre_post: maior intervalo entre eventos Pre (tool_use) / Post (tool_result) / início de turno, sem
  contar o tempo em que uma ferramenta roda (coberto pelo timeout dela). Aproxima o que o Inari vê com Pre+Post.
- silencio_so_post: intervalo entre Posts consecutivos (o que o Inari veria só com PostToolUse).
- duracao de ferramenta por nome, e Bash contra o timeout pedido.
- repetições seguidas de (ferramenta, entrada) no mesmo agente, e de erro igual.
"""
import json, os, sys, glob, time, collections
from datetime import datetime

DIAS = float(sys.argv[1]); SAIDA = sys.argv[2]
limite = time.time() - DIAS * 86400
HUMANO = {"AskUserQuestion", "ExitPlanMode", "mcp__ccd_session__start_session", "EnterPlanMode"}

def ts(s):
    return datetime.fromisoformat(s.replace("Z", "+00:00")).timestamp()

def eventos(caminho, agente):
    out = []
    with open(caminho, "rb") as f:
        for linha in f:
            if b'"tool_use"' not in linha and b'"tool_result"' not in linha and b'"type":"user"' not in linha \
                    and b'"type":"assistant"' not in linha and b'stop_hook_summary' not in linha:
                continue
            if linha.startswith(b'{"type":"api-request'):
                continue
            try:
                d = json.loads(linha)
            except Exception:
                continue
            t = d.get("type"); s = d.get("timestamp")
            if t == "system" and d.get("subtype") == "stop_hook_summary" and s and agente == "main":
                out.append((ts(s), "fim", agente, None)); continue
            if t not in ("user", "assistant") or not s:
                continue
            c = (d.get("message") or {}).get("content")
            tt = ts(s)
            if t == "user":
                if isinstance(c, str) or (isinstance(c, list) and any(x.get("type") == "text" for x in c)
                                          and not any(x.get("type") == "tool_result" for x in c)):
                    if agente == "main":
                        out.append((tt, "prompt", agente, None))
                    continue
                if isinstance(c, list):
                    for x in c:
                        if x.get("type") == "tool_result":
                            txt = x.get("content")
                            if isinstance(txt, list):
                                txt = " ".join(y.get("text", "") for y in txt if isinstance(y, dict))
                            out.append((tt, "post", agente, (x.get("tool_use_id"), bool(x.get("is_error")),
                                                             str(txt)[:300])))
            else:
                if isinstance(c, list):
                    tem_uso = False
                    for x in c:
                        if x.get("type") == "tool_use":
                            tem_uso = True
                            out.append((tt, "pre", agente, (x.get("id"), x.get("name"),
                                                            json.dumps(x.get("input"), sort_keys=True))))
                    if not tem_uso and agente == "main":
                        out.append((tt, "fala", agente, None))
    return out

arquivos = [p for p in glob.glob(os.path.expanduser("~/.claude/projects/*/*.jsonl")) if os.path.getmtime(p) >= limite]
res = dict(silencio_pre_post=[], silencio_so_post=[], dur=collections.defaultdict(list), bash=[],
           rep_entrada=collections.Counter(), rep_erro=collections.Counter(), exemplos_rep=[], exemplos_sil=[],
           sessoes=0, ferramentas=0)
for n, p in enumerate(arquivos):
    try:
        ev = eventos(p, "main")
        pasta = p[:-6] + "/subagents"
        for s in glob.glob(pasta + "/agent-*.jsonl"):
            ev += eventos(s, os.path.basename(s))
    except Exception as e:
        continue
    ev.sort(key=lambda e: e[0])
    res["sessoes"] += 1
    abertos = {}   # tool_use_id -> (t, nome, entrada)
    ultimo = None  # último evento de progresso
    ultimo_post = None
    em_turno = False
    seq = {}       # agente -> (chave, contagem)
    seqerr = {}
    for t, k, ag, dados in ev:
        if k == "prompt":
            em_turno = True; ultimo = t; ultimo_post = t; abertos.clear(); seq.clear(); seqerr.clear()
            continue
        if not em_turno:
            continue
        rodando = any(v[1] not in HUMANO for v in abertos.values())
        humano = any(v[1] in HUMANO for v in abertos.values())
        if ultimo is not None and not rodando and not humano:
            g = t - ultimo
            res["silencio_pre_post"].append(g)
            if g > 300 and len(res["exemplos_sil"]) < 40:
                res["exemplos_sil"].append((os.path.basename(p), datetime.fromtimestamp(ultimo).isoformat(), round(g)))
        if k == "pre":
            uid, nome, entrada = dados
            res["ferramentas"] += 1
            abertos[uid] = (t, nome, entrada)
            chave = (nome, entrada)
            a = seq.get(ag)
            seq[ag] = (chave, a[1] + 1) if a and a[0] == chave else (chave, 1)
            if seq[ag][1] >= 2:
                res["rep_entrada"][seq[ag][1]] += 1
                if seq[ag][1] >= 3 and len(res["exemplos_rep"]) < 60:
                    res["exemplos_rep"].append((os.path.basename(p), nome, seq[ag][1], entrada[:160]))
            ultimo = t
        elif k == "post":
            uid, erro, txt = dados
            info = abertos.pop(uid, None)
            if info:
                d = t - info[0]
                res["dur"][info[1]].append(d)
                if info[1] == "Bash":
                    inp = json.loads(info[2]) if info[2] else {}
                    res["bash"].append((d, inp.get("timeout"), bool(inp.get("run_in_background"))))
            if ultimo_post is not None and info and info[1] not in HUMANO:
                res["silencio_so_post"].append(t - ultimo_post)
            ultimo_post = t
            if erro:
                a = seqerr.get(ag)
                seqerr[ag] = (txt, a[1] + 1) if a and a[0] == txt else (txt, 1)
                if seqerr[ag][1] >= 2:
                    res["rep_erro"][seqerr[ag][1]] += 1
                    if seqerr[ag][1] >= 3 and len(res["exemplos_rep"]) < 60:
                        res["exemplos_rep"].append((os.path.basename(p), "ERRO", seqerr[ag][1], txt[:160]))
            else:
                seqerr.pop(ag, None)
            ultimo = t
        elif k == "fala":
            ultimo = t
        elif k == "fim":
            em_turno = False; abertos.clear()
    if n % 200 == 0:
        print(n, len(arquivos), file=sys.stderr, flush=True)

def pct(v, qs=(50, 90, 99, 99.9, 99.99)):
    v = sorted(v)
    if not v: return {}
    return {q: round(v[min(len(v) - 1, int(len(v) * q / 100))], 1) for q in qs} | {"max": round(v[-1], 1), "n": len(v)}

def acima(v, xs=(120, 300, 600, 900, 1200, 1800)):
    return {x: sum(1 for g in v if g > x) for x in xs}

dur_top = {k: pct(v) for k, v in sorted(res["dur"].items(), key=lambda kv: -len(kv[1]))[:25]}
bash_lento = sorted(((round(d), to or 0, bg) for d, to, bg in res["bash"] if d > 120), reverse=True)[:30]
bash_estouro = sum(1 for d, to, bg in res["bash"] if d > (to or 120000) / 1000 + 30)
json.dump(dict(
    sessoes=res["sessoes"], ferramentas=res["ferramentas"],
    silencio_pre_post=pct(res["silencio_pre_post"]), silencio_pre_post_acima=acima(res["silencio_pre_post"]),
    silencio_so_post=pct(res["silencio_so_post"]), silencio_so_post_acima=acima(res["silencio_so_post"]),
    duracao_por_ferramenta=dur_top, bash_lento=bash_lento, bash_passou_do_timeout_mais_30s=bash_estouro,
    rep_entrada=dict(sorted(res["rep_entrada"].items())), rep_erro=dict(sorted(res["rep_erro"].items())),
    exemplos_rep=res["exemplos_rep"], exemplos_sil=res["exemplos_sil"],
), open(SAIDA, "w"), indent=1, ensure_ascii=False, default=str)
print("ok", file=sys.stderr)
