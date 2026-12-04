# INA-F27 · Pílula mostra a maior cota — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o pedido do operador e o brief da orquestradora decidem o que se constrói (maior %, vermelho a partir de 90%, ativa a cada 1 min, demais a cada 5 min).

**Objetivo:** a pílula fechada mostra o maior % entre a janela de 5 h e a da semana da conta em uso, com anel vermelho a partir de 90%; a conta em uso é relida a cada 1 min e as demais a cada 5 min.
**Arquitetura:** a escolha da maior janela e o limiar ficam em `cotaDaBarra` (núcleo, puro). O ritmo fica no `LeitorDeCotas`: `reler(outrasACada:)` lê sempre a conta ativa e só as outras cuja última tentativa passou do intervalo. O laço do `ModeloDeContas` passa a dormir 60 s.
**Stack:** Swift 6, SwiftPM, swift-testing.
**Branch:** `f27-maior-cota` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Causa medida da parada de ~4 h (04/12)

- `cotas.json`: última leitura 08:54 (SP); pasta `caixa` do Inari nasceu 09:08 → o Inari foi reaberto; leitura só voltou às 14:02:36, 9 s depois de uma reabertura às 14:02:27 seguida de clique.
- Código: a chave do Keychain mora só na memória do `LeitorDeCotas`; `iniciar()` não a pede e `reler()` devolve `.semChave` em silêncio até o gesto "Ler cotas". Toda reabertura (remontagem pelas sessões, reinício) para a leitura.
- Não é consertado aqui: muda o que o operador vê ao abrir o app (aviso do Keychain). Pergunta **INA-Q48**.

## Restrições globais
- Textos da interface em PT-BR; identificadores em português sem acento.
- Respeitar `tentarDepois` (429) de cada conta como hoje.

## Foco de revisão
- Conta ativa com login que não decifra, outras boas: com a leitura só da ativa, não pode descartar a chave (`chaveNaoServe` só quando nenhuma conta foi pulada pelo intervalo). Teste na Tarefa 2.
- Conta sem janela de 5 h: a maior é a semana. Teste na Tarefa 1.
- Empate 5 h × semana: mostra a de 5 h (renova antes). Teste na Tarefa 1.

## Decisões assumidas
- *Assumida, a confirmar:* o limiar de 90% vale só para a pílula (`CotaDaBarra.limiar`, igual ao `VigiaDeCotas.limiar` do aviso). A barra de 5 h da aba Contas segue vermelha a partir de 85% (`LinhaDeConta.limiarVermelho`). Custo se errado: uma constante.
- *Assumida, a confirmar:* a dica (tooltip) ganha a linha `Mostrando: semana` / `Mostrando: 5 h` depois do nome.
- *Assumida, a confirmar (orquestradora):* ativa a cada 60 s, demais a cada 300 s.

### Tarefa 1: maior janela e limiar de 90% na pílula

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/ApresentacaoDeContas.swift` (`CotaDaBarra`, `cotaDaBarra`)
- Mudar: `Sources/Inari/Ilha/IlhaView.swift` (comentário do `AnelDeCota`)
- Teste: `Tests/InariNucleoTests/ApresentacaoDeContasTests.swift` (`CotaDaBarraTests`)

**Interfaces:**
- Produz: `CotaDaBarra.limiar: Double = 90`; `cotaDaBarra(_:)` com a mesma assinatura.

- [ ] Testes: semana 98 e 5 h 5 → `uso == 98`, `texto == "98%"`, `noLimite`; 89.9 → não; 90 → sim; sem 5 h e semana 20 → `uso == 20`; empate 40/40 → `Mostrando: 5 h`; dica `Conta A\nMostrando: 5 h\n5 h 62% · …\nSemana 38% · …`.
- [ ] Ver falhar, implementar, ver passar: `swift test --filter CotaDaBarraTests`.

### Tarefa 2: leitor relê a ativa sempre e as outras a cada intervalo

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/LeitorDeCotas.swift`
- Teste: `Tests/InariNucleoTests/LeitorDeCotasTests.swift`

**Interfaces:**
- Produz: `LeitorDeCotas.reler(outrasACada: TimeInterval? = nil) async -> DesfechoDaLeitura` (`nil` = todas, como hoje).

- [ ] Testes: `relerComIntervaloLeSoAAtivaAteVencerOIntervalo` (gesto lê A e B; +60 s `reler(outrasACada: 300)` chama só TOKEN-A e B mantém a cota de antes; +300 s chama os dois); `ativaComChaveRuimNaoDescartaAChaveQuandoOutrasForamPuladas`.
- [ ] Ver falhar, implementar (`tentadaEm: [String: Date]` gravado a cada ida à rede; `chaveNaoServe` só sem contas puladas pelo intervalo), ver passar: `swift test --filter LeitorDeCotasTests`.

### Tarefa 3: laço de 60 s

**Risco:** não
**Depende de:** Tarefa 2
**Arquivos:**
- Mudar: `Sources/Inari/ModeloDeContas.swift` (`iniciar`, `reler`)

- [ ] Constantes `releituraDaAtiva = 60`, `releituraDasOutras = 300`; o laço dorme a primeira e chama `leitor.reler(outrasACada:)` com a segunda. `terminouTroca` segue lendo todas.
- [ ] `swift build`; prova no app (`scripts/montar-app.sh`, com aviso ao operador antes).

## Ondas
- Onda 1: Tarefas 1, 2
- Onda 2: Tarefa 3
