# Selo de perguntas na pílula fechada (INA-F42) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief já decide (selo discreto com o número junto da cota, some quando zera, toque abre a aba Perguntas).

**Objetivo:** enquanto houver pergunta aberta do kit, a pílula fechada mostra um selo com o número; o toque nele abre a aba Perguntas.
**Arquitetura:** a regra (mostrar ou não, e o número) e a largura da pílula moram no `InariNucleo`, com teste; a `DireitaDaPilula` desenha o selo e a janela abre a ilha na aba Perguntas.
**Stack:** Swift 6, SwiftUI, Swift Testing.
**Branch:** `ina-f42-selo-perguntas` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter PerguntasDoKitTests` / `--filter GeometriaDaIlhaTests` + `swift build`

## Causa medida (depurar)

- O Inari aberto às 17:54:29 tinha a F36 (binário de 17:54:28, `strings` acha "perguntas pendentes").
- Com cópia das duas abertas (`inari/Q24`, `Izanagi/Q900`) num `ICHIKAWA_HOME` de teste, o build da develop mostrou
  "2 perguntas pendentes" aos 1,5 s e aos 3 s, e nada aos 7 s. A aba mostra o "2" no ícone e "2 abertas", INA-Q24 no topo.
- Conclusão: não é defeito. O aviso apareceu ao abrir e saiu após 5 s, como desenhado; o operador olhou ~3 min depois
  e a pílula fechada não tinha nenhum sinal persistente. Lacuna de desenho, que este plano fecha.

## Restrições globais

- Textos em PT-BR; identificadores em português sem acento.
- Não tocar na leitura de cota (INA-F39): só o espaço que o anel ocupa na faixa.

## Foco de revisão

- Kit não instalado (`perguntas/` ausente): sem selo.
- Durante o aviso de 5 s o título já diz "N perguntas pendentes": o selo não aparece junto (seria o número duas vezes).
- Aviso + cota + selo ao mesmo tempo: a pílula alarga para caber os três sem cortar o anel.

## Decisões assumidas

- *Assumida, a confirmar:* selo = ícone `questionmark.bubble.fill` laranja + número, à esquerda do anel de cota; some
  quando zera e durante o aviso de 5 s. Custo se errado: trocar ícone/cor numa linha.
- *Assumida, a confirmar:* a pílula ganha 40 pt por elemento além do primeiro na faixa direita (aviso, cota, selo):
  300 / 340 / 380. Mantém os valores de hoje (aviso + cota = 340).

### Tarefa 1: regra do selo e largura

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/PerguntasDoKit.swift` (fim, seção do aviso)
- Mudar: `Sources/InariNucleo/GeometriaDaIlha.swift` (`larguraFechada`)
- Teste: `Tests/InariNucleoTests/PerguntasDoKitTests.swift`, `Tests/InariNucleoTests/GeometriaDaIlhaTests.swift`

**Interfaces — produz:**
- `public func seloDePerguntas(abertas: Int, disponivel: Bool, avisoNaTela: Bool) -> Int?`
- `larguraFechada(comAviso:comCota:comSelo: = false)` e `larguraFechada(comAviso:comCota:comSelo: = false, caracteresDoTitulo:notch:)`

- [ ] Teste `seloSoComAbertasForaDoAviso`: `(2,true,false)` → 2; `(0,true,false)` → nil; `(2,false,false)` → nil; `(2,true,true)` → nil.
- [ ] Teste `larguraCabeSelo`: `(aviso,cota,selo)` = `(t,t,t)` → 380; `(f,t,t)` → 340; `(f,f,t)` → 300; com título de 20 caracteres sem notch a largura com selo é 34 pt maior que sem.
- [ ] Ver falhar, implementar, ver passar + `swift build`.

### Tarefa 2: selo na pílula e toque

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:**
- Mudar: `Sources/Inari/Ilha/IlhaView.swift` (`direitaDaPilula`, `DireitaDaPilula`)
- Mudar: `Sources/Inari/ModeloDoApp.swift` (`larguraDaPilula`, `seloDePerguntas`)
- Mudar: `Sources/Inari/Ilha/JanelaDaIlha.swift` (abrir em Perguntas)

- [ ] `ModeloDoApp.seloDePerguntas: Int?` pela regra; `larguraDaPilula` passa `comSelo`.
- [ ] `DireitaDaPilula` ganha `perguntas: Int?` e `aoTocarNasPerguntas`; selo entre avisos e cota, toque abre a aba Perguntas, rótulo de acessibilidade "N perguntas abertas", dica "Abre a aba Perguntas".
- [ ] `swift build`; prova no app com `ICHIKAWA_HOME` de teste: selo após os 5 s, aviso ao surgir pergunta nova, toque abre a aba.

## Ondas

Onda 1: Tarefa 1 · Onda 2: Tarefa 2
