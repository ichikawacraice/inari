# Raposinha solta na tela (INA-F80) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o pedido e o critério de pronto do brief decidem o comportamento (opção desligada por padrão; janela sem moldura, transparente, acima de tudo, em todos os espaços, arrastável, posição lembrada; mesmas animações; fora da ilha quando solta). O que sobrou está em "Decisões assumidas".

**Objetivo:** opção "Raposinha solta na tela": a raposinha sai da ilha para uma janela própria, sem moldura, transparente, acima de tudo, em todos os espaços, arrastável, com a posição lembrada.
**Arquitetura:** `JanelaDaRaposinha` (NSPanel não-ativante, nível `.statusBar`) hospeda a mesma `RaposinhaView` ligada ao mesmo `modelo.humor`. Existe **uma** `RaposinhaView` por vez: solta, a ilha (pílula e aberta) não a desenha. Assim o diretor, o humor e as reações não se duplicam (duas vistas no mesmo humor dariam dois `dirigir()` e dois `animacaoTerminou()` por reação). ADR `docs/adr/2026-12-05-raposinha-solta-uma-vista-por-vez.md`.
**Stack:** Swift 6, SwiftPM, AppKit + SwiftUI, macOS 15+.
**Branch:** `f80-raposinha-solta` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Restrições globais
- Textos em PT-BR com `tr(pt, en)`; identificadores em português sem acento.
- Não mexer em `DiretorDaRaposinha`, `HumorDaRaposinha` nem no guarda-roupa (área do INA-F78).

## Foco de revisão
- Monitor removido com a raposinha nele: a posição guardada cai fora de toda tela → volta ao canto padrão da tela principal (teste em `PosicaoDaRaposinhaSoltaTests`).
- Ajustes gravados por versão antiga (sem as chaves novas) → solta desligada, posição nula (teste em `AjustesDoInariTests`).
- Ligar e desligar a opção várias vezes não deixa duas raposinhas na tela (prova no app).

## Decisões assumidas
- *assumida, a confirmar:* solta, ela some também da pílula fechada, não só da ilha aberta — uma vista por vez é o que impede o humor de andar em dobro. Custo se errado: devolver a da pílula exige separar quem dirige de quem desenha (mexe no diretor, área do F78).
- *assumida, a confirmar:* clique nela só arrasta: não abre a ilha nem faz carinho ("a única função é ver as animações").
- *assumida, a confirmar:* não rouba foco (painel não-ativante, nunca chave).
- *assumida, a confirmar:* no modo reunião continua na tela, parada (`quieta`), como na ilha.
- Tamanho: 120 pt de raposinha + 14 pt de folga em volta para o movimento não cortar. Posição padrão: canto inferior direito da área visível da tela principal, 40 pt de margem.

### Tarefa 1: ajustes e posição

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/AjustesDoInari.swift`
- Criar: `Sources/InariNucleo/PosicaoDaRaposinhaSolta.swift`
- Teste: `Tests/InariNucleoTests/AjustesDoInariTests.swift`, `Tests/InariNucleoTests/PosicaoDaRaposinhaSoltaTests.swift`

**Interfaces:**
- Produz: `AjustesDoInari.raposinhaSolta: Bool` (padrão `false`), `AjustesDoInari.posicaoDaRaposinha: PontoNaTela?`; `public struct PontoNaTela: Codable, Equatable { x, y: Double }`; `enum PosicaoDaRaposinhaSolta { static func origem(guardada: PontoNaTela?, tamanho: CGSize, telas: [CGRect], principal: CGRect?) -> CGPoint }` — `telas` e `principal` são áreas visíveis (`visibleFrame`); guardada vale se o retângulo inteiro cabe numa tela; senão canto inferior direito da principal (margem 40); sem principal, a primeira tela; sem telas, `.zero`.

- [ ] Testes: sem chaves → `raposinhaSolta == false`, `posicaoDaRaposinha == nil`; ida e volta preserva os dois. Posição: guardada dentro → ela; fora de toda tela → canto da principal; metade fora → canto.
- [ ] Ver falhar, implementar, ver passar (`swift test --filter "AjustesDoInariTests|PosicaoDaRaposinhaSoltaTests"`).

### Tarefa 2: janela e ilha

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:**
- Criar: `Sources/Inari/Raposinha/JanelaDaRaposinha.swift`
- Mudar: `Sources/Inari/AppInari.swift`, `Sources/Inari/ModeloDoApp.swift`, `Sources/Inari/Ilha/IlhaView.swift`, `Sources/Inari/Configuracoes/SecaoIlha.swift`

- [ ] `JanelaDaRaposinha(modelo:)`: NSPanel `[.borderless, .nonactivatingPanel]`, `.statusBar`, fundo claro, sem sombra, `canJoinAllSpaces, fullScreenAuxiliary, ignoresCycle`, `canBecomeKey/Main = false`; hospedeiro que arrasta com `performDrag` no `mouseDown` e grava a posição ao soltar; reposiciona quando as telas mudam. `mostrar()`/`esconder()`.
- [ ] `ModeloDoApp.aoMudarRaposinhaSolta: (Bool) -> Void`, chamado no `didSet` dos ajustes; `AppDelegate` cria/fecha a janela.
- [ ] `IlhaView`: com `raposinhaSolta`, nada de `raposinha` nem `discoDoPalco`; o palco sobe para o lugar dela.
- [ ] `SecaoIlha`: toggle "Raposinha solta na tela".
- [ ] `swift build`; prova no app.

## Ondas
Onda 1: Tarefa 1 · Onda 2: Tarefa 2
