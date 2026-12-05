# Redesenho do Inari, onda 1 (INA-F71) — plano

## Desenho

- **Intenção:** a aba de Sessões e a de Agendar estavam "muito ruinzinhas". O operador pediu o app todo desenhado antes, com a raposinha e o layout como ponto forte. Artefato: https://claude.ai/artifact/FMDNC8r5TcBT4yp3mhe6sg
- **Aprovado (INA-Q69, 05/12):** "A nos dois", com dois ajustes:
  - Precisa de você mostra só as notificações, sem a lista "Para saber" embaixo. O app de hoje já é assim, então a mudança fica só no artefato.
  - Sessões mostra só as sessões, sem repetir o bloco "Precisa de você". A sessão que espera é uma linha como as outras, com o estado em laranja.
- **Direção:**
  - A coluna da raposinha vira **palco**: um número grande, um rótulo e uma linha por aba. A raposinha toca a cena da aba ao trocar de aba.
  - Laranja só para atenção e ação. Linha no lugar de cartão para o que não pede decisão.
  - O topo mostra o nome da aba ativa ao lado do ícone. O alfinete (F70) continua como está.
- **Sessões A:**
  - Uma linha de chips com o resumo: ausente, em andamento, entregues hoje.
  - Por projeto, a sigla e o número, depois uma linha por sessão: rótulo, título, esteira de 5 tracinhos, estado ou etapa, tempo.
  - O toque abre o detalhe (feito, falta, tempos, custo, PR), e o botão "Abrir sessão" só aparece no detalhe aberto.
  - No fim, linhas recolhidas: fila sem dona, outras sessões, entregues e computador.
- **Agendar A:**
  - Um cartão para compor: o texto, as pílulas "Para ▾" e "Quando ▾" e o botão Agendar.
  - Atalhos: "Quando a cota renovar · HH:mm" (tracejado laranja), "em 1 h", "hoje 22:00" e "amanhã 09:00".
  - Embaixo, a linha do tempo: Hoje / Amanhã / dia, o marco "a cota renova" e um cartão por pedido com × para cancelar.
- **Não-objetivos:** arte nova da raposinha; ondas 2 (Precisa de você, Perguntas, Contas) e 3 (Ajustes, Sobre/Apoie, pílula); comportamento da ilha.

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

**Objetivo:** aplicar a direção aprovada na base da ilha (cores, topo, palco) e nas abas Sessões e Agendar.
**Arquitetura:**
- A lógica pura nova mora no `InariNucleo`, com testes:
  - a reação por aba;
  - a linha do tempo e os atalhos da agenda;
  - quantos foram entregues hoje;
  - a altura mínima.
- As vistas SwiftUI no alvo `Inari` só consomem essas funções.
- Não há teste de vista no projeto: a prova é no app.

**Stack:** Swift 6, SwiftUI, macOS 15+, Swift Testing.
**Branch:** `f71-redesenho` a partir de `origin/develop`.
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`.

## Restrições globais
- Nada de Xcode. Textos da interface em PT-BR e inglês via `tr("pt", "en")`. Identificadores em português sem acento.
- Cores só pela `Paleta`. Nenhum hex solto nas vistas.
- Horas na tela no fuso de São Paulo, como hoje (`Calendar.current` na agenda, o fuso fixo em Sessões).
- Respeitar "Reduzir movimento" (`accessibilityReduceMotion`) em toda animação nova.
- A coluna de conteúdo tem 530 pt no modo normal e 486 pt no compacto: nada pode estourar a largura.

## Foco de revisão
- Agenda com pedido para depois de amanhã: o cabeçalho do dia sai como `sex 05/12`, sem cair em "Amanhã" (teste na T3).
- Cota que renova depois do último pedido: o marco aparece no fim, ainda assim (teste na T3).
- Atalho "hoje 22:00" depois das 21:00 não aparece, porque viraria uma hora quase passada (teste na T3).
- Troca de aba com aviso aberto ou na birra: a raposinha não larga o aviso (teste na T2).
- Topo no modo compacto com a aba Música presente: tudo cabe em 620 pt (prova no app).

## Decisões assumidas
- *Assumida, a confirmar:* a altura mínima da ilha aberta sobe de 190 para 236 (normal) e de 152 para 184 (compacto), para o palco caber. Custo se errado: a ilha fica 46 pt mais alta com pouca coisa na aba.
- *Assumida, a confirmar:* o rótulo curto da aba ativa no topo é Avisos, Perguntas, Sessões, Música, Contas, Agenda, Ajustes. O nome de acessibilidade continua o longo.
- *Assumida, a confirmar:* as cenas por aba são Precisa de você → ouvindo, Perguntas → pensar, Sessões → digitando, Agenda → ampulheta, Contas → lendo a notinha. Música e Ajustes não têm cena.
- *Assumida, a confirmar:* o palco de Contas mostra o % da conta em uso (`cotaNaBarra.texto`). Sem leitura, mostra "N contas".

---

### Tarefa 1: medidas e cores

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/GeometriaDaIlha.swift`
- Mudar: `Sources/Inari/Ilha/Paleta.swift`
- Teste: `Tests/InariNucleoTests/GeometriaDaIlhaTests.swift`

**Interfaces:**
- Produz: as cores novas da `Paleta`.

  | Nome | Cor |
  |---|---|
  | `elevada` | #211F1D |
  | `bordaElevada` | #3A3633 |
  | `brasa` | #2A1A0D |
  | `bordaBrasa` | #5C3412 |
  | `laranjaClaro` | #FDBA74 |
  | `salvia` | #86EFAC |
  | `textoSuave` | #D6D3D1 |
  | `discoDoPalco` | #141210 |

- Produz: `MedidasDaIlha.alturaMinima`, que passa a ser 236 (normal) e 184 (compacto).

- [x] **Passo 1:** atualizar os testes. As linhas 9, 22, 43 e 44 esperam 236 / 184 / `alturaAberta(conteudo: 50, …)` == 236 / 184. Conferir os outros testes do arquivo que dependem do mínimo.
- [x] **Passo 2:** `swift test --filter GeometriaDaIlhaTests` → FAIL.
- [x] **Passo 3:** mudar os valores e acrescentar as cores na `Paleta`.
- [x] **Passo 4:** mesmo comando + `swift build` → PASS.

### Tarefa 2: a raposinha reage à aba

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/Reacao.swift`
- Teste: `Tests/InariNucleoTests/ReacaoTests.swift`

**Interfaces:**
- Produz: `public mutating func abaMudou(para cena: Reacao?)` em `HumorDaRaposinha`.
  - Com `nil`, não faz nada.
  - Com birra (`fimDaBirra != nil`), lembrete aberto (`!lembretes.isEmpty`) ou `haPendencia`, também não faz nada, mesmo com uma cena diferente de `.ouvindo`. A pendência já põe a base em ouvindo.
  - Fora isso, chama `tocar(cena)`, que acorda se estiver dormindo.

- [x] **Passo 1: testes.**
  - `abaMudouTocaACena`: repouso, `abaMudou(para: .pensar)` → `reacao == .pensar`.
  - `abaMudouSemCenaNaoMexe`: `abaMudou(para: nil)` → `.repouso`.
  - `abaMudouComPendenciaNaoMexe`: `pendenciasMudaram(para: 1)`, depois `abaMudou(para: .digitando)` → `.ouvindo`.
  - `abaMudouNaBirraNaoMexe`: 5 cliques rápidos (veja o teste de birra existente), depois `abaMudou(para: .pensar)` → a reação continua a mesma de antes.
  - `cenaDaAbaVoltaParaABase`: `abaMudou(para: .pensar)`, depois `animacaoTerminou()` → `.repouso`.
- [x] **Passo 2:** `swift test --filter ReacaoTests` → FAIL: `abaMudou` não existe.
- [x] **Passo 3:** implementar.
- [x] **Passo 4:** mesmo comando + `swift build` → PASS.

### Tarefa 3: linha do tempo e atalhos da agenda

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/LinhaDoTempoDaAgenda.swift`
- Teste: `Tests/InariNucleoTests/LinhaDoTempoDaAgendaTests.swift`

**Interfaces (produz):**
```swift
public enum DiaDaAgenda: Equatable, Sendable { case hoje, amanha, outro(Date) }  // outro = início do dia
public enum LinhaDaAgenda: Equatable, Sendable, Identifiable {
    case dia(DiaDaAgenda)
    case marcoDaCota(Date)
    case pedido(PedidoAgendado)
    public var id: String  // "dia:<…>", "cota", pedido.id.uuidString
}
public func linhasDaAgenda(_ pedidos: [PedidoAgendado], renovacaoDaCota: Date?, agora: Date, calendario: Calendar) -> [LinhaDaAgenda]
public enum AtalhoDeHora: Equatable, Sendable { case emUmaHora(Date), hojeAs22(Date), amanhaAs9(Date) }
public func atalhosDeHora(agora: Date, calendario: Calendar) -> [AtalhoDeHora]
```

**Regras de `linhasDaAgenda`:**
- Os eventos são os pedidos e, se houver, o marco da cota. Ficam ordenados por `quando.alvo` (o marco pela renovação). No empate, o marco vem antes.
- Antes de cada evento que muda de dia, entra `.dia`. O primeiro cabeçalho é sempre `.dia(.hoje)`, mesmo que o primeiro evento seja amanhã.
- Um marco no passado (`< agora`) não entra.
- Sem pedido e sem marco, a lista é vazia.

**Regras de `atalhosDeHora`:**
- `emUmaHora` é `agora + 3600`, arredondado para cima no próximo múltiplo de 5 min.
- `hojeAs22` só entra se `agora` for antes das 21:00.
- `amanhaAs9` é amanhã às 09:00.
- A ordem é essa mesma.

- [x] **Passo 1: testes**, com o calendário em São Paulo e datas fixas como em `AgendaTests`.
  - `vaziaSemNada`.
  - `hojeEAmanha`: 2 pedidos hoje e 1 amanhã → `[.dia(.hoje), p1, p2, .dia(.amanha), p3]`.
  - `marcoEntraNaOrdem`: cota às 14:05, pedidos às 14:05 e 18:30 → `[.dia(.hoje), .marcoDaCota, p1405, p1830]`.
  - `marcoDepoisDoUltimo`.
  - `marcoPassadoNaoEntra`.
  - `diaDepoisDeAmanha`: o cabeçalho é `.outro(inícioDoDia)`.
  - `soAmanhaAindaAbreComHoje`.
  - Atalhos às 11:58 → `[emUmaHora(13:00), hojeAs22(22:00), amanhaAs9(09:00 amanhã)]`.
  - Atalhos às 21:30 → sem `hojeAs22`.
- [x] **Passo 2:** `swift test --filter LinhaDoTempoDaAgendaTests` → FAIL.
- [x] **Passo 3:** implementar.
- [x] **Passo 4:** mesmo comando + `swift build` → PASS.

### Tarefa 4: entregues hoje

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/PainelDeSessoes.swift`
- Teste: `Tests/InariNucleoTests/PainelDeSessoesTests.swift`

**Interfaces:**
- Produz: `public func entreguesHoje(_ itens: [ItemDoKit], agora: Date, calendario: Calendar) -> Int`. Conta os itens cuja `entrega?.em ?? atualizadoEm` cai no mesmo dia de `agora`, pelo `calendario`.

- [x] **Passo 1: teste** `entreguesHojeContaSoODia`: 2 itens de hoje, 1 de ontem e 1 sem data → 2. Usar o construtor de item que o arquivo de teste já tem.
- [x] **Passo 2:** `swift test --filter PainelDeSessoesTests` → FAIL.
- [x] **Passo 3:** implementar.
- [x] **Passo 4:** mesmo comando + `swift build` → PASS.

### Tarefa 5: topo com rótulo e palco da raposinha

**Risco:** não
**Depende de:** Tarefas 1, 2
**Arquivos:**
- Mudar: `Sources/Inari/Ilha/IlhaView.swift`

**Interfaces:**
- Consome: `Paleta.*` (T1) e `modelo.humor.abaMudou(para:)` (T2).

**Passos:**
- [x] **Passo 1: topo.**
  - `icone(_:ativo:)` passa a ter 34 pt de largura (era 44).
  - Na aba ativa, `iconeDaAba` mostra ícone + rótulo curto: 12 pt semibold, `Paleta.texto`, cápsula `capsulaDaAba`, padding horizontal de 10 e altura 30.
  - O número laranja das inativas continua no canto.
  - Os rótulos curtos: `tr("Avisos","Alerts")`, `tr("Perguntas","Questions")`, `tr("Sessões","Sessions")`, `tr("Música","Music")`, `tr("Contas","Accounts")`, `tr("Agenda","Schedule")`, `tr("Ajustes","Settings")`.
  - O rótulo de acessibilidade não muda.
  - A troca de aba anima a cápsula com `matchedGeometryEffect`. Com "Reduzir movimento", não anima.
- [x] **Passo 2: palco.**
  - Trocar `nomeEEstado` por `palco`.
  - Atrás da raposinha, um disco `Circle().fill(Paleta.discoDoPalco)` com o lado `medidas.raposinha + 8`, centrado nela.
  - Abaixo do disco, um `VStack(alignment: .leading, spacing: 2)` com largura `medidas.inicioDoConteudo - 30`:
    - o número, 30 pt heavy, em `laranja` quando é atenção (aba Avisos com avisos > 0) e em `texto` nas outras; o número some quando é nil;
    - o rótulo, 12 pt `secundario`, até 2 linhas;
    - a linha, 11 pt `secundario`, até 2 linhas, só no modo normal.
  - `struct ResumoDoPalco { numero: String?; rotulo: String; linha: String?; atencao: Bool }`, calculado num `private var resumoDoPalco`:

    | Aba | Número | Rótulo | Linha |
    |---|---|---|---|
    | Avisos | `avisosNaTela` se > 0 | "esperando você" ou "tudo seguindo" | — |
    | Avisos em reunião | — | "modo reunião" | — |
    | Perguntas | `abertas` | "abertas" ("aberta" se 1) | — |
    | Sessões | `emAndamento` | "em andamento" | "ausente ligado" se ligado, senão "N entregues hoje" (T4, calendário em SP) |
    | Agenda | `pedidos.count` | "agendados" | "próximo hoje 14:05" com o primeiro pedido, no mesmo formato da `AgendaView` |
    | Contas | `cotaNaBarra?.texto` | "da conta em uso" | — |
    | Contas sem leitura | `linhas.count` | "contas" | — |
    | Música | — | "tocando" ou "pausada" | — |
    | Ajustes | — | "ajustes" | — |

  - Para a linha da agenda, mova o formatador `horaDoPedido` da `AgendaView` para uma função `textoDaHoraDoPedido(_:)` de arquivo, em `AgendaView.swift`, `internal`. **Esse arquivo é da T7: a T5 só chama a função; quem a cria é a T7.** Por isso a T5 vai na onda depois da T7, ou, mais simples, a T5 mostra a linha da agenda só depois da T7 (veja Ondas).
  - O texto "Inari" sai.
  - Para acessibilidade, o `VStack` é um elemento só: "número rótulo, linha".
- [x] **Passo 3: cena por aba.**
  - `.onChange(of: estado.aba)` chama `modelo.humor.abaMudou(para: cena(da: aba))`, mas só com a ilha aberta e fora do modo reunião (`modelo.reuniao == nil`).
  - `cena(da:)` segue as decisões assumidas.
- [x] **Passo 4:** `swift build` → 0 erros. `swift test` → tudo PASS.

### Tarefa 6: Sessões A

**Risco:** não
**Depende de:** Tarefas 1, 4
**Arquivos:**
- Mudar: `Sources/Inari/Telas/SessoesView.swift`

**Interfaces:**
- Consome: `Paleta.*` (T1) e `entreguesHoje(_:agora:calendario:)` (T4).

**Passos:**
- [x] **Passo 1: resumo.**
  - O `topo` vira uma linha de chips, cápsulas `elevada`, 11 pt, altura 22: "Ausente ligado · desde HH:mm" em laranja ou "Ausente desligado", depois "N em andamento", depois "N entregues hoje" com um ponto `salvia`.
  - O aviso "Sem o status do app…" continua embaixo, 11 pt `secundario`.
- [x] **Passo 2: grupo.**
  - Rótulo da seção: `"\(sigla) · \(sessoes.count)"`, 11 pt semibold, maiúsculas, `tracking(0.8)`, `secundario`.
  - As sessões ficam num fundo `cartao` com raio 12, uma `linhaDeSessao` cada, com divisória 1 pt `trilho` entre elas.
- [x] **Passo 3: `linhaDeSessao(_ c:)`.**
  - Botão que alterna o detalhe. Altura mínima 32, padding horizontal 12.
  - Da esquerda para a direita:
    - o rótulo, 12 pt bold;
    - o título, 12 pt `textoSuave`, 1 linha, truncado;
    - `Spacer`;
    - a esteira compacta: 5 barrinhas 8×4 com raio 2 (`feito` = `secundario`, `agora` = `laranja`, `falta` = `trilho`). Acessibilidade: "etapa atual: <nome>";
    - o estado, 11 pt, em laranja em `.esperando` e `.parada`, `secundario` nos outros. O texto é `c.estado.rotulo`; em `.trabalhando`, o nome da etapa `agora`;
    - o tempo, 11 pt `secundario`: "agora" se `rodando`, senão "há X".
  - Com o detalhe aberto, abaixo e com padding 12:
    - motivo, a pergunta que espera ("Esperando você em …"), PR e o `detalhe(c)` de hoje;
    - o botão "Abrir sessão" (`BotaoContorno`), só aqui.
  - Não existe mais o cartão com botão em toda sessão nem um bloco à parte de "precisa de você".
- [x] **Passo 4: linhas recolhidas no fim de cada grupo.**
  - "Na fila sem dona · N" abre a lista de hoje.
  - "Outras sessões · N" abre as linhas `outras` de hoje.
  - Os dois no mesmo estilo de linha (chevron, 12 pt `secundario`, altura 30).
- [x] **Passo 5: rodapé.**
  - "Entregues · N hoje · M em 30 dias", com ponto `salvia`, é uma linha recolhida que abre a lista atual dos entregues (com "Ver mais").
  - Os cartões de entrega viram linhas: rótulo, título e hora, e o desfecho no detalhe aberto.
  - `UsoDoComputadorView` continua, com o rótulo fechado no mesmo estilo de linha recolhida.
- [x] **Passo 6:** `swift build` → 0 erros.

### Tarefa 7: Agendar A

**Risco:** não
**Depende de:** Tarefas 1, 3
**Arquivos:**
- Mudar: `Sources/Inari/Telas/AgendaView.swift`

**Interfaces:**
- Consome: `Paleta.*` (T1), `linhasDaAgenda`, `atalhosDeHora`, `LinhaDaAgenda` e `DiaDaAgenda` (T3).
- Produz: `func textoDaHoraDoPedido(_ q: QuandoDoPedido) -> String` (internal, livre no arquivo; é o atual `horaDoPedido`), que a T5 usa.

**Passos:**
- [x] **Passo 1: compor.**
  - Cartão `cartao` com raio 12 e padding 12.
  - O rótulo "NOVO PEDIDO" no estilo de seção.
  - O `TextField` de hoje, com fundo `preto`, borda 1 pt `trilho` e raio 8.
  - Uma linha com as duas pílulas e o botão Agendar à direita:
    - **Pílula "Para":** um `Menu` com as mesmas seções do Picker de hoje. Cápsula `elevada` com borda `bordaElevada`, altura 28. Texto "Para" em `secundario` + o nome escolhido (ou "Escolha") + "▾".
    - **Pílula "Quando":** um `Menu` com "Hora…", que mostra o `DatePicker` compacto em linha logo abaixo, e "Quando a cota renovar" (desligado sem renovação). O rótulo mostra "hoje 18:30", "amanhã 09:00" ou "quando a cota renovar".
  - A recusa continua ao lado do botão.
- [x] **Passo 2: atalhos.**
  - Uma linha de chips de 24 pt.
  - Primeiro o da cota, se `renovacaoDaCota != nil`: "Quando a cota renovar · HH:mm", borda tracejada `bordaBrasa`, texto `laranjaClaro`.
  - Depois um chip por `atalhosDeHora(agora: Date(), calendario: .current)`, com fundo `elevada` e texto `textoSuave`: "em 1 h", "hoje 22:00", "amanhã 09:00".
  - O toque escolhe o quando (`opcao`/`hora`). Não agenda.
  - O chip escolhido fica com a borda laranja.
- [x] **Passo 3: linha do tempo.**
  - Com a lista vazia, "Nada agendado." em `secundario`.
  - Senão, um `ForEach(linhasDaAgenda(...))`:
    - `.dia`: o rótulo de seção "Hoje", "Amanhã" ou "sex 05/12".
    - `.marcoDaCota`: a hora em laranja na coluna de 44 pt, um anel laranja de 9 pt, um traço tracejado `bordaBrasa` e "a cota renova" em `laranjaClaro` 11 pt.
    - `.pedido`:
      - a hora, 13 pt bold, na coluna de 44 pt à direita;
      - um trilho vertical de 1 pt `trilho` com um ponto `texto` de 9 pt;
      - o cartão `cartao`, raio 10: a 1ª linha do texto (12 pt, 1 linha), "→ destino.nome" (11 pt `secundario`), e o botão × (`xmark`, 28×28, `secundario`, acessibilidade "Cancelar pedido") com a mesma trava `aceitaClique` de hoje.
- [x] **Passo 4:** `swift build` → 0 erros. `swift test` → PASS.

### Tarefa 8: artefato e docs

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Artefato: `Sessoes-A.dc.html` e `Avisos.dc.html` (scratchpad).
- Mudar: `docs/raposinha/biblia.md`, com a seção "Palco: uma cena por aba".

- [x] Tirar o bloco "Precisa de você" de Sessões A, deixando a sessão que espera como linha, e tirar "Para saber" de Avisos. Republicar.
- [x] Na bíblia, um parágrafo com a tabela aba → cena e a regra: aviso aberto vence a cena.

## Ondas
- **Onda 1:** Tarefas 1, 2, 3, 4.
- **Onda 2:** Tarefas 6, 7, 8.
- **Onda 3:** Tarefa 5, que usa `textoDaHoraDoPedido` da T7.

## Andamento

- Tarefa 1: feita (onda 1, commit bb439f9, `swift test --filter GeometriaDaIlhaTests` → PASS)
- Tarefa 2: feita (onda 1, commit 9a523ff, `swift test --filter ReacaoTests` → PASS)
- Tarefa 3: feita (onda 1, commit d36bc68, `swift test --filter LinhaDoTempoDaAgendaTests` → PASS)
- Tarefa 4: feita (onda 1, commit 1fb749b, `swift test --filter PainelDeSessoesTests` → PASS)
- Tarefa 6: feita (onda 2, commit 36f675e; ajuste 52dc6a2: grupo vazio sem " · 0", linha recolhida 24 pt)
- Tarefa 7: feita (onda 2, commit 05ce1b1, `swift build` → 0 erros)
- Tarefa 8: feita (onda 2, artefato versão 1796488601-444c; bíblia no commit 3802c4e)
- Tarefa 5: feita (onda 3, commit 3802c4e, `swift test` → 1099 PASS, `scripts/montar-app.sh` OK)
- Decisão: o PR da executora aparece só no detalhe da linha de sessão, não na linha — linha de 32 pt não comporta — custo se errado: um toque a mais para ver o PR.
- Decisão: escolhida a hora em "Quando ▾ → Escolher hora", o seletor de data fica visível até agendar — sem ele não há como corrigir a hora — custo se errado: o cartão cresce 30 pt.
- Decisão: o atalho "hoje 22:00" some a partir das 21:00 — com menos de 1 h ele duplica "em 1 h" — custo se errado: falta o atalho entre 21:00 e 22:00.
- Prova: renders fora da tela (ImageRenderer) de Sessões, Agendar e topo; o build abriu no app, mas a captura de tela real não foi feita (sem permissão de gravação de tela na sessão).
- Revisão (revisor, diff inteiro): 1 Crítico e 1 Importante corrigidos; menores 3, 4, 10 e 12 corrigidos junto, por custarem uma linha cada.
  - Crítico: ouvindo, digitando e ampulheta são laços sem `duracaoAlvo` no kit, então a raposinha ficava presa na cena da aba. Agora as cenas são `cenaOuvindo`, `cenaDigitando` e `cenaAmpulheta`, de 3 s. O teste `CenasDeAbaTests.cenaDeAbaTerminaSozinha` lê o `sequencias.json`; antes falhava nas 3 cenas, agora passa.
  - Importante: a pílula "Para" estourava a largura com título longo. Agora o título é cortado em 24 letras.
- Decisão: o "Nada agendado." continua só sem pedido e sem marco, como no plano — custo se errado: a aba vazia mostra só o marco da cota.
- Menor (adiado): Perguntas em laranja no palco quando há abertas (fora do plano, que só põe Avisos em laranja).
- Menor (adiado): o palco de Contas usa `cotaNaBarra`, que fica nil com "Mostrar cota na barra" desligado.
- Menor (adiado): a linha do palco "próximo quando a cota renovar · amanhã 14:05" ocupa 2 linhas.
- Menor (adiado): em inglês, o dia da agenda sai `dd/MM` e o de Sessões `MM/dd`.
- Menor (adiado): o palco monta um `Calendar` de SP a cada desenho.
- Menor (adiado): `abaMudou` não reinicia o relógio do sono.
