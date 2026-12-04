# Leitura parada à vista na pílula (INA-F26) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o ritmo de 1/5 min já veio na INA-F27 (#26); aqui só se torna visível a leitura que parou, sem mudar quando a senha é pedida (isso é a INA-Q47).

**Objetivo:** quando a leitura da conta em uso tem mais de 10 min, a pílula mostra o % em cinza e a dica diz desde quando e como voltar a ler.
**Arquitetura:** `LinhaDeConta.lidaEm` e `CotaDaBarra.parada` no núcleo, calculados por `cotaDaBarra(_:agora:fuso:)`; o `ModeloDeContas` remonta as linhas a cada volta do laço mesmo sem chave, para a idade andar.
**Branch:** `f26-leitura-parada` a partir de `origin/develop`
**Verificação:** `swift test --filter CotaDaBarraTests` + `swift build`; gate `swift test` + `scripts/montar-app.sh`.

## Causa medida da leitura parada (04/12)
- `cotas.json` com `lidaEm` 08:54 SP; o Inari foi relançado 36 vezes entre 09:06 e 14:02 (`log show`, `CHECKIN` do processo Inari), e mais 11 vezes entre 14:07 e 14:24.
- A chave do Keychain só vive na memória e só é pedida por gesto (`docs/contratos.md`); depois de relançar, o laço não lê até o próximo "Ler cotas".

## Decisões assumidas
- 10 min de idade = parada; cor `Paleta.secundario`. *Assumida, a confirmar.* Custo se errado: uma constante e uma cor.

### Tarefa 1: leitura parada na pílula

**Risco:** não
**Arquivos:** `Sources/InariNucleo/ApresentacaoDeContas.swift`, `Sources/Inari/ModeloDeContas.swift`, `Sources/Inari/ModeloDoApp.swift`, `Sources/Inari/Ilha/IlhaView.swift`, `docs/contratos.md`, `Tests/InariNucleoTests/ApresentacaoDeContasTests.swift`

- [x] Testes: 5 min → `parada == false`; 11 min → `parada == true`, `texto` mantido, dica com "Leitura parada desde 17:22 · abra Contas e clique em Ler cotas".
- [x] Implementar; `swift test` → 551 passaram; `swift build` ok.
- [ ] `scripts/montar-app.sh` e conferir a pílula cinza com leitura velha.
