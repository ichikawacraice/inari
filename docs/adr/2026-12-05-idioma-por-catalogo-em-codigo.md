# Idioma do app por catálogo em código, com troca na hora

- **Data:** 2026-12-05
- **Status:** aceito
- **Item:** INA-F64

## Contexto

O Inari passa a sair em PT-BR e inglês. O padrão segue o idioma do macOS; nos Ajustes há Automático / Português / English, e a escolha vence o sistema e persiste. O projeto não usa Xcode (só `swift build`). Medição em 05/12/2026 nesta máquina: `xcrun --find xcstringstool` falha ("unable to find utility") com só as Command Line Tools, então o SwiftPM não compila `.xcstrings`. São ~500 textos visíveis em ~70 arquivos, metade deles montada no `InariNucleo` (cartões, contas, agenda), fora do SwiftUI.

## Decisão

- Um catálogo em código: `tr("texto em português", "text in English")` no `InariNucleo`, que devolve o texto do idioma em uso. O português fica legível no ponto de uso, e o compilador cobra a versão inglesa de cada texto.
- O idioma em uso mora em `IdiomaDoApp.atual` (`@Observable`, guardado por `Mutex`): a tela SwiftUI que lê um `tr(...)` se redesenha sozinha quando o idioma muda, sem reabrir o app. Um `@TaskLocal` (`IdiomaDoApp.$forcado`) troca o idioma só dentro de um teste, sem atrapalhar os testes paralelos.
- Antes do app ler os ajustes, o idioma é português: os testes que conferem textos seguem estáveis em qualquer máquina.
- `PreferenciaDeIdioma` (`automatico`, `portugues`, `ingles`) vai nos `AjustesDoInari`; `Idioma.doSistema(_:)` escolhe pela primeira língua preferida do macOS que o app fala (pt → português, en → inglês), e inglês quando nenhuma.
- Datas formatadas usam `IdiomaDoApp.atual.idioma.locale`. A escolha também grava `AppleLanguages` do app, para os textos do próprio macOS (botões de sistema) seguirem na próxima abertura.
- Não se traduz o que vem de fora (texto da pergunta, nome da sessão, saída do Claude ou do Codex) nem o que é protocolo (chaves, caminhos, padrões lidos da saída de outro programa).

## Alternativas consideradas

- **`.xcstrings` no SwiftPM:** precisa do `xcstringstool`, que só vem com o Xcode. Fora pela regra do projeto.
- **`Localizable.strings` em `Resources` com `defaultLocalization`:** compila sem Xcode, mas o `Bundle` escolhe o idioma na abertura; trocar na hora pede carregar o `.lproj` à mão e passar `bundle:` em cada `Text`. Chave e texto ficam em arquivos separados, sem conferência do compilador de que toda chave tem as duas línguas.
- **`AppleLanguages` e reabrir o app:** padrão do macOS, mas obriga a reiniciar e ainda depende dos `.strings`.

## Consequências

- Trocar o idioma nos Ajustes muda as telas na hora. O que já foi montado antes (um cartão que já está na ilha) fica no idioma de quando chegou; o próximo vem no novo.
- Terceiro idioma = trocar `tr(_:_:)` por chaves ou por arquivos; com dois, o par no ponto de uso é o mais simples.
- Texto novo de tela se escreve como `tr("…", "…")`; `Text("literal")` direto fica só para o que não é texto (símbolo, número).
