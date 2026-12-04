# Cotas voltam a ser lidas sozinhas ao reabrir (INA-F31) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — aprovado pelo operador na INA-Q47 (chave derivada guardada depois de um "Ler cotas" bom, retomada ao abrir, apagada quando não serve); o lugar da chave está em aberto na INA-Q52.

**Objetivo:** depois de um "Ler cotas" que abriu pelo menos um login, a chave derivada fica guardada fora da memória do Inari; ao reabrir, o Inari a retoma e volta a ler sem clique e sem aviso do macOS.
**Arquitetura:** o `LeitorDeCotas` ganha um `CofreDaChave` injetado (protocolo, como o `FonteDaSenha`): guarda a chave quando ela provou abrir um login, retoma ao abrir e apaga quando ela não serve. O cofre real é decidido pela INA-Q52 (a medição mostrou que um item do Keychain gravado pelo próprio Inari pede aviso a cada rebuild).
**Stack:** Swift 6, SwiftPM, Security.framework.
**Branch:** `f31-chave-guardada` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter LeitorDeCotasTests` + `swift build`

## Restrições globais
- Nunca guardar a senha do Claude; só a chave derivada de 16 bytes.
- Nenhum teste toca o Keychain real.
- Nada de "Permitir sempre" no `security` nem pedir a senha sozinho ao abrir.
- Textos da interface em PT-BR; identificadores em português sem acento.

## Foco de revisão
- Chave guardada que não abre nenhum login (senha do Claude trocada) → apagada do cofre, estado `.sem`, sem laço de retentativa.
- Gesto em que nenhuma conta tem login (todas "venceu" sem decifrar) → nada é guardado (a chave não provou nada).
- Cofre que devolve bytes de tamanho errado → tratado como vazio.
- Retomar enquanto o gesto lê → não troca a chave no meio.
- Build sem a identidade (ad hoc) → não usa o cofre, volta ao gesto sem aviso.

## Decisões assumidas
- "Provou" = pelo menos uma conta decifrou o login com a chave (antes da rede). *assumida, a confirmar* — custo se errada: guarda uma chave cujo token depois deu 401, o que é problema do login, não da chave.
- `esquecerChave()` passa a ser `async` e também apaga o cofre. *assumida, a confirmar*.
- Ao reabrir com chave retomada, a primeira leitura é de todas as contas, logo no início (sem esperar 1 min).

### Tarefa 1: cofre no leitor

**Risco:** sim — segredo
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/Cofre.swift` (protocolo `CofreDaChave`, `ChaveDoApp(bytes:)`, `ChaveDoApp.comBytes`)
- Mudar: `Sources/InariNucleo/LeitorDeCotas.swift`
- Teste: `Tests/InariNucleoTests/LeitorDeCotasTests.swift`

**Interfaces — produz:**
- `public protocol CofreDaChave: Sendable { func ler() async -> ChaveDoApp?; func guardar(_ chave: ChaveDoApp) async; func apagar() async }`
- `ChaveDoApp.init(bytes: [UInt8])`, `ChaveDoApp.comBytes<R>(_: (UnsafeBufferPointer<UInt8>) -> R) -> R`
- `LeitorDeCotas.init(…, cofre: (any CofreDaChave)? = nil, …)`; `func retomar() async -> Bool`; `func esquecerChave() async`

- [ ] testes: gesto bom guarda a chave (bytes = PBKDF2 de "peanuts"); gesto com chave ruim não guarda e apaga; gesto sem login nenhum não guarda; retomar com chave boa lê sem pedir senha (`SenhaFalsa.chamadas == 0`); retomar com chave ruim → `.chaveNaoServe`, cofre vazio, `.sem`; cofre vazio ou com 15 bytes → `retomar() == false`, `reler() == .semChave`.
- [ ] ver falhar, implementar, ver passar.

### Tarefa 2: modelo retoma ao iniciar

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:** Mudar: `Sources/Inari/ModeloDeContas.swift`
- [ ] `iniciar()` chama `leitor.retomar()` e, se `true`, relê todas antes do laço; `swift build`.

### Tarefa 3: ajudante fixo `inari-cofre` (INA-Q52: "Sim, ajudante fixo")

**Risco:** sim — segredo
**Depende de:** Tarefa 1
**Arquivos:**
- Criar: `Sources/inari-cofre/main.swift` (ler/guardar/apagar no Keychain; só atende pai assinado como o Inari com o mesmo certificado; interação do Keychain desligada)
- Criar: `Sources/InariNucleo/Assinatura.swift` (folha e cdhash próprios, requisito, conferir processo e arquivo)
- Criar: `Sources/InariNucleo/CofreNoAjudante.swift` (`FormatoDaChave`, `CofreNoAjudante`, `AjudanteDoCofre.instalar`)
- Criar: `Sources/InariNucleo/Processo.swift` (`executarComPrazo`, extraído do `SenhaPorSecurity`)
- Mudar: `Package.swift`, `scripts/montar-app.sh`, `Sources/InariNucleo/Caminhos.swift`, `Sources/Inari/ModeloDeContas.swift`
- Teste: `Tests/InariNucleoTests/CofreNoAjudanteTests.swift` (scripts de shell no lugar do ajudante)
- [ ] ADR `docs/adr/2026-12-04-chave-das-cotas-no-ajudante-fixo.md`; `docs/contratos.md` seção Cotas.
- [ ] Prova: fechar e reabrir o Inari, e rebuild → cotas lidas sem clique e sem aviso (SecurityAgent calado no log).

## Ondas
Onda 1: Tarefa 1 · Onda 2: Tarefa 2 · Onda 3: Tarefa 3
