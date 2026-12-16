import Foundation
import InariNucleo
import Observation
import Synchronization

/// O que a aba Contas mostra: as linhas, o estado da chave e os avisos. A lógica mora no `InariNucleo`.
@MainActor @Observable
final class ModeloDeContas {
    private(set) var linhas: [LinhaDeConta] = []
    /// Quantas `ContasView` estão na tela (ilha e janela de configurações): só a última a sair cancela os pedidos.
    @ObservationIgnored var telasAbertas = 0
    /// Quando as linhas foram montadas: o "agora" da idade da leitura na pílula.
    private(set) var montadasEm = Date()
    private(set) var estadoDaChave: EstadoDaChave = .sem
    private(set) var lendo = false
    private(set) var mensagem: String?
    private(set) var aviso: String?
    /// Sem chave guardada e sem gesto: só o clique em "Permitir leitura" destrava as cotas (INA-F39).
    private(set) var precisaPermitir = false
    /// A caixa de confirmação aberta numa linha (uma por vez). `confirmacao` é `nil` enquanto as conversas são conferidas.
    private(set) var pedido: PedidoDeTroca?
    private(set) var trocando = false
    /// De que produto é a troca em andamento (o texto de "Trocando…" muda).
    private(set) var produtoDaTroca: Produto = .claude
    /// A caixa de confirmação do "Adicionar conta do Codex": quando abriu (a trava de 0,5 s); `nil` = fechada.
    private(set) var pedidoDeAdicionarCodex: Date?
    /// Não nulo enquanto o `codex login` numa pasta temporária roda.
    private(set) var faseDoCodex: FaseDaEntradaNoCodex?
    /// A caixa de confirmação do "Adicionar conta"; `conferindoAdicionar` enquanto as conversas são conferidas.
    private(set) var pedidoDeAdicionar: ConfirmacaoDeAdicionar?
    private(set) var conferindoAdicionar = false
    /// Não nulo enquanto o "Adicionar conta" roda; `voltarPara` é o nome da conta de antes.
    private(set) var faseDoAdicionar: FaseDoAdicionar?
    private(set) var voltarPara = ""
    /// A linha com a caixa "Dar nome" aberta (uma por vez) e o erro da última gravação.
    private(set) var editandoNome: String?
    private(set) var erroDoNome: String?
    /// Cartão "troca sugerida" em "Precisa de você"; some ao dispensar, aceitar ou mudar a conta em uso.
    private(set) var sugestao: SugestaoDeTroca?
    /// Limite (%) da maior cota (5 h ou semana) que dispara a sugestão; `nil` = ajuste desligado (tira o cartão da tela).
    @ObservationIgnored var limiteDaSugestao: Double? = 85 {
        didSet { if limiteDaSugestao == nil { sugestao = nil } }
    }

    /// A conta em uso é relida a cada minuto; as outras, a cada 5 min (segundos).
    private static let releituraDaAtiva: TimeInterval = 60
    private static let releituraDasOutras: TimeInterval = 300

    struct PedidoDeTroca: Equatable {
        let id: String
        let confirmacao: ConfirmacaoDeTroca?
        let destino: String
        var produto: Produto = .claude
        /// O texto da caixa de uma troca do Codex (`nil` enquanto os processos são contados) e quando abriu.
        var confirmacaoDoCodex: String?
        var abertaEm: Date?

        /// A confirmação já pode ser mostrada com o botão ligado.
        var pronto: Bool { produto == .codex ? confirmacaoDoCodex != nil : confirmacao != nil }

        func aceitaConfirmar(agora: Date) -> Bool {
            if produto == .codex { return abertaEm.map { agora.timeIntervalSince($0) >= 0.5 } ?? false }
            return confirmacao?.aceitaConfirmar(agora: agora) ?? false
        }
    }

    /// Chamado depois de cada recálculo das linhas (a raposinha reage a ele).
    @ObservationIgnored var aoAtualizar: (() -> Void)?
    /// A conta em uso mudou de fato (troca confirmada ou sugestão aceita): a raposinha troca de chapéu.
    @ObservationIgnored var aoTrocarDeConta: (() -> Void)?

    @ObservationIgnored private let loja: LojaDeContas
    @ObservationIgnored private let leitor: LeitorDeCotas
    @ObservationIgnored private let troca: TrocaDeConta
    @ObservationIgnored private let lojaDoCodex: LojaDoCodex
    @ObservationIgnored private let leitorDoCodex: LeitorDoCodex
    @ObservationIgnored private var conferencia: Task<Void, Never>?
    @ObservationIgnored private var vigia = VigiaDeCotas()
    @ObservationIgnored private var vigiaDeTroca = VigiaDeTroca()
    @ObservationIgnored private var vigiaDeTrocaDoCodex = VigiaDeTroca()
    /// As leituras recentes da janela de 5 h das contas em uso, para prever quando ela acaba (INA-F55).
    @ObservationIgnored private var historico = HistoricoDeUso()
    @ObservationIgnored private var vigiaDePrevisao = VigiaDePrevisao()
    @ObservationIgnored private var vigiaDePrevisaoDoCodex = VigiaDePrevisao()
    /// O "Agora não" do cartão de troca; gravado para sobreviver a reabrir o app (INA-F97).
    @ObservationIgnored private var pausa = ModeloDeContas.lerPausa()
    private static let chaveDaPausa = "inari.pausasDaTroca"
    /// Série da prova manual (`INARI_SERIE_DA_COTA`): fica no lugar da série da conta Claude em uso.
    @ObservationIgnored private var serieDaProva: [LeituraDeUso]? = ProcessInfo.processInfo.environment[
        "INARI_SERIE_DA_COTA"
    ].flatMap { serieForcada($0, agora: Date()) }
    @ObservationIgnored private var laco: Task<Void, Never>?
    /// Verdadeiro depois que o laço tentou `retomar()` (antes disso "sem chave" ainda não quer dizer nada).
    @ObservationIgnored private var retomadaTentada = false
    /// Sem cofre (build ad hoc ou `swift run`) não há chave a retomar: o Inari não avisa, fica no gesto "Ler cotas".
    @ObservationIgnored private let temCofre: Bool
    @ObservationIgnored private var montagem: Task<Void, Never>?
    @ObservationIgnored private var conferenciaDoAdicionar: Task<Void, Never>?
    /// Lido pela espera do adicionar, fora do `MainActor`.
    @ObservationIgnored private let cancelarEspera = Bandeira()
    @ObservationIgnored private let cancelarEsperaDoCodex = Bandeira()

    init() {
        let lojaDoCodex = LojaDoCodex(raiz: LojaDoCodex.raizPadrao, casaDoCodex: LojaDoCodex.casaPadrao)
        self.lojaDoCodex = lojaDoCodex
        self.leitorDoCodex = LeitorDoCodex(
            loja: lojaDoCodex, cache: LojaDoCodex.cachePadrao, http: ClienteURLSessionDoCodex())
        let loja = LojaDeContas(raiz: LojaDeContas.padrao, app: PastaDoApp(raiz: PastaDoApp.padrao))
        self.loja = loja
        let cofre = Self.prepararCofre()
        self.temCofre = cofre != nil
        self.leitor = LeitorDeCotas(
            loja: loja, cache: Caminhos.cacheDeCotas, senha: SenhaPorSecurity(), http: ClienteURLSession(),
            cofre: cofre)
        let app = PastaDoApp(raiz: PastaDoApp.padrao)
        let casa = FileManager.default.homeDirectoryForCurrentUser
        self.troca = TrocaDeConta(
            app: app, loja: loja,
            lista: ListaDeConversas(
                raiz: app.sessoes, projetos: casa.appending(path: ".claude/projects", directoryHint: .isDirectory),
                dados: LojaDeContas.padrao),
            controle: ControleRealDoApp())
    }

    /// Instala o `inari-cofre` do pacote fora do app (só se mudou) e devolve o cofre. `nil` sem a identidade local
    /// (build ad hoc ou `swift run`): aí a chave não é guardada e tudo volta ao gesto "Ler cotas", sem aviso
    /// (`temCofre` falso não deixa `precisaPermitir` ligar).
    private static func prepararCofre() -> (any CofreDaChave)? {
        guard let folha = Assinatura.folhaPropria() else { return nil }
        let origem = Bundle.main.bundleURL.appending(path: "Contents/Helpers/inari-cofre", directoryHint: .notDirectory)
        let requisito = Assinatura.requisito(identificador: Assinatura.identificadorDoCofre, folha: folha)
        guard let instalado = AjudanteDoCofre.instalar(
            origem: origem, pasta: Caminhos.pastaDoCofre, confere: { Assinatura.arquivo($0, satisfaz: requisito) })
        else { return nil }
        let pasta = Caminhos.pastaDoCofre
        let outros = AjudanteDoCofre.outras(em: pasta)
            .filter { Assinatura.arquivo($0, satisfaz: requisito) } // binário que não confere nunca é executado
            .map { CofreNoAjudante(executavel: $0) }
        return CofreComMigracao(
            atual: CofreNoAjudante(executavel: instalado), outros: outros,
            limparOutros: { AjudanteDoCofre.apagarOutras(em: pasta) })
    }

    /// Troca, leitura ou adicionar em andamento: os outros gestos esperam.
    var ocupado: Bool { trocando || lendo || faseDoAdicionar != nil || faseDoCodex != nil }

    /// Conta ativa do Claude com o último uso bom em 90 % ou mais; erro de leitura não conta (INA-F78).
    var cotaPerto: Bool { cotaPertoDoFim(linhas) }

    /// Monta as linhas do cache (sem pedir senha), retoma a chave guardada (INA-F31) e liga a releitura (em uso a
    /// cada 1 min, outras a cada 5 min) enquanto a chave estiver pronta. Sem chave guardada, nada é lido até o gesto
    /// "Ler cotas": o laço só remonta as linhas, para a idade da leitura andar e a pílula ficar cinza.
    func iniciar() {
        guard laco == nil else { return }
        atualizarLista()
        laco = Task { [weak self] in
            await self?.lerDoCodex(outrasACada: nil) // o Codex não depende da chave do Claude
            if let self {
                if await self.leitor.retomar() {
                    self.estadoDaChave = .pronta
                    self.retomadaTentada = true
                    self.recalcularPermissao()
                    await self.reler() // a primeira leitura sai já, de todas as contas
                } else if self.temCofre {
                    self.retomadaTentada = true
                    self.recalcularPermissao()
                }
            }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Self.releituraDaAtiva))
                if Task.isCancelled { return }
                guard let self else { return }
                await self.voltaDoLaco()
            }
        }
    }

    private func voltaDoLaco() async {
        await lerDoCodex(outrasACada: Self.releituraDasOutras)
        guard await leitor.estadoDaChave == .pronta else {
            if !ocupado { await montarLinhas(avaliar: false) }
            return
        }
        await reler(outrasACada: Self.releituraDasOutras)
    }

    func parar() {
        laco?.cancel()
        laco = nil
        montagem?.cancel()
        conferencia?.cancel() // a troca em andamento nunca é cancelada: cancelar pula a espera e mata o Claude
        conferenciaDoAdicionar?.cancel() // o adicionar também não: ele sempre volta para a conta de antes
        cancelarEsperaDoCodex.valor = true // o login do Codex só roda numa pasta temporária: pode parar
    }

    /// Gesto do operador: pede a senha do Keychain (uma vez por execução) e lê as cotas.
    func lerCotas() {
        guard !lendo, !trocando, faseDoAdicionar == nil, faseDoCodex == nil else { return }
        lendo = true
        mensagem = nil
        if estadoDaChave != .pronta { estadoDaChave = .lendo }
        Task { [weak self] in
            guard let self else { return }
            async let codex: Void = leitorDoCodex.ler() // o Codex relê junto, sem esperar o Keychain
            let desfecho = await leitor.lerComGesto()
            await codex
            await concluir(desfecho)
        }
    }

    /// Abre a confirmação da linha `id` (fecha a anterior) e confere, fora do `MainActor`, as conversas no meio de um turno.
    func pedirTroca(_ id: String) {
        guard !ocupado, let linha = linhas.first(where: { $0.id == id }), linha.podeTrocar else { return }
        cancelarPedidoDeAdicionar()
        cancelarPedidoDeAdicionarCodex()
        conferencia?.cancel()
        mensagem = nil
        if linha.produto == .codex {
            pedido = PedidoDeTroca(id: id, confirmacao: nil, destino: linha.nome, produto: .codex)
            conferencia = Task { [weak self] in
                let abertos = await Task.detached { await processosDoCodexAbertos() }.value
                guard !Task.isCancelled, let self, self.pedido?.id == id, self.pedido?.pronto == false else { return }
                let texto = tr("O Codex passa a usar a conta \(linha.nome). ", "Codex will use the account \(linha.nome). ")
                    + (abertos == 0
                        ? tr("Nenhum processo do Codex está aberto.", "No Codex process is open.")
                        : abertos == 1
                        ? tr(
                            "1 processo do Codex pode continuar na conta anterior até ser reaberto.",
                            "1 Codex process may stay on the previous account until it restarts.")
                        : tr(
                            "\(abertos) processos do Codex podem continuar na conta anterior até serem reabertos.",
                            "\(abertos) Codex processes may stay on the previous account until they restart."))
                self.pedido = PedidoDeTroca(
                    id: id, confirmacao: nil, destino: linha.nome, produto: .codex, confirmacaoDoCodex: texto,
                    abertaEm: Date())
            }
            return
        }
        pedido = PedidoDeTroca(id: id, confirmacao: nil, destino: linha.nome)
        let troca = troca
        conferencia = Task { [weak self] in
            let titulos = await Task.detached { troca.conversasEmTurno() }.value
            guard !Task.isCancelled, let self, self.pedido?.id == id, self.pedido?.confirmacao == nil else { return }
            let confirmacao = ConfirmacaoDeTroca(destino: linha.nome, conversasEmTurno: titulos, abertaEm: Date())
            self.pedido = PedidoDeTroca(id: id, confirmacao: confirmacao, destino: linha.nome)
        }
    }

    /// "Agora não": o cartão some por 1 h, ou até a maior cota da conta em uso chegar a 98 % (INA-F97).
    func dispensarSugestao() {
        if let sugestao {
            pausa.dispensar(sugestao, agora: Date())
            gravarPausa()
        }
        sugestao = nil
    }

    /// "Trocar para Y": abre a confirmação de sempre na linha da conta sugerida (a ilha muda para a aba Contas).
    func aceitarSugestao() {
        guard let destino = sugestao?.destino else { return }
        pedirTroca(destino)
        if pedido?.id == destino { sugestao = nil } // lendo ou trocando: o cartão fica para outro clique
    }

    func cancelarTroca() {
        guard !trocando else { return }
        conferencia?.cancel()
        pedido = nil
    }

    /// Ignora o clique dentro da trava de 0,5 s da caixa. A troca roda fora do `MainActor` e não tem cancelamento.
    func confirmarTroca(agora: Date) {
        guard !trocando, !lendo, let pedido, pedido.pronto, pedido.aceitaConfirmar(agora: agora) else { return }
        let id = pedido.id
        let nome = pedido.destino
        self.pedido = nil
        trocando = true
        produtoDaTroca = pedido.produto
        mensagem = nil
        if pedido.produto == .codex {
            let loja = lojaDoCodex
            Task { [weak self] in
                let desfecho = await Task.detached { () -> Result<Bool, ErroDoCodex> in
                    do throws(ErroDoCodex) { return .success(try loja.trocar(para: id, agora: Date())) } catch { return .failure(error) }
                }.value
                await self?.terminouTrocaDoCodex(desfecho, nome: nome)
            }
            return
        }
        let troca = troca
        Task { [weak self] in
            let desfecho = await Task.detached { () -> Result<ResultadoDaTroca, ErroDeTroca> in
                do throws(ErroDeTroca) { return .success(try await troca.trocar(para: id)) } catch { return .failure(error) }
            }.value
            await self?.terminouTroca(desfecho, nome: nome)
        }
    }

    private func terminouTrocaDoCodex(_ desfecho: Result<Bool, ErroDoCodex>, nome: String) async {
        switch desfecho {
        case .success(true): mensagem = tr("Codex agora na conta \(nome).", "Codex is now on the account \(nome).")
        case .success(false): mensagem = tr("Essa conta do Codex já está em uso.", "That Codex account is already in use.")
        case .failure(let erro): mensagem = erro.mensagem
        }
        trocando = false
        atualizarLista()
        await lerDoCodex(outrasACada: nil)
    }

    private func terminouTroca(_ desfecho: Result<ResultadoDaTroca, ErroDeTroca>, nome: String) async {
        switch desfecho {
        case .success(let resultado):
            mensagem = textoDoFimDaTroca(resultado, nome: nome)
            if !resultado.jaAtiva {
                aviso = nil // era da conta que saiu
                aoTrocarDeConta?()
            }
        case .failure(let erro):
            mensagem = erro.mensagem
            if erro == .abriuNao { // a conta mudou, só o app não abriu
                aviso = nil
                aoTrocarDeConta?()
            }
        }
        trocando = false
        atualizarLista()
        await reler() // só lê com a chave pronta
    }

    // MARK: Adicionar conta

    /// Abre a confirmação do "Adicionar conta" (fecha a da troca) e confere as conversas no meio de um turno.
    func pedirAdicionar() {
        guard !ocupado, pedidoDeAdicionar == nil, !conferindoAdicionar else { return }
        guard let ativa = linhas.first(where: { $0.ativa && $0.produto == .claude }) else {
            mensagem = ErroDeTroca.semAtiva.mensagem
            return
        }
        cancelarTroca()
        cancelarPedidoDeAdicionarCodex()
        mensagem = nil
        conferindoAdicionar = true
        let troca = troca
        conferenciaDoAdicionar = Task { [weak self] in
            let titulos = await Task.detached { troca.conversasEmTurno() }.value
            guard !Task.isCancelled, let self, self.conferindoAdicionar else { return }
            self.conferindoAdicionar = false
            self.pedidoDeAdicionar = ConfirmacaoDeAdicionar(
                voltarPara: ativa.nome, conversasEmTurno: titulos, abertaEm: Date())
        }
    }

    func cancelarPedidoDeAdicionar() {
        conferenciaDoAdicionar?.cancel()
        conferindoAdicionar = false
        pedidoDeAdicionar = nil
    }

    /// Ignora o clique dentro da trava de 0,5 s. Roda fora do `MainActor`; só a espera pela outra conta se cancela.
    func confirmarAdicionar(agora: Date) {
        guard !ocupado, pedido == nil, let confirmacao = pedidoDeAdicionar, confirmacao.aceitaConfirmar(agora: agora)
        else { return }
        pedidoDeAdicionar = nil
        editandoNome = nil
        mensagem = nil
        voltarPara = confirmacao.voltarPara
        faseDoAdicionar = .fechando
        cancelarEspera.valor = false
        let troca = troca
        let cancelar = cancelarEspera
        let fase: @Sendable (FaseDoAdicionar) -> Void = { [weak self] nova in
            Task { @MainActor in
                guard let self, self.faseDoAdicionar != nil else { return } // fase que chega depois do fim é descartada
                self.faseDoAdicionar = nova
            }
        }
        Task { [weak self] in
            let desfecho = await Task.detached { () -> Result<ResultadoDoAdicionar, ErroDeTroca> in
                do throws(ErroDeTroca) {
                    return .success(try await troca.adicionar(cancelado: { cancelar.valor }, fase: fase))
                } catch { return .failure(error) }
            }.value
            self?.terminouAdicionar(desfecho, nomeDeAntes: confirmacao.voltarPara)
        }
    }

    /// Troca ou "Adicionar conta" em andamento: o Inari não pode sair (o Claude ficaria fechado ou sem login).
    var seguraASaida: Bool { trocando || faseDoAdicionar != nil }

    /// Pedido de saída do Inari: no "Adicionar conta", cancela a espera (em qualquer fase, o laço confere o pedido
    /// antes de cada volta) para o Claude voltar logo à conta de antes. Devolve se a saída precisa esperar.
    func prepararSaida() -> Bool {
        switch pedidoDeSaida(trocando: trocando, adicionando: faseDoAdicionar != nil) {
        case .agora: return false
        case .esperar(let cancelar):
            if cancelar { cancelarEspera.valor = true }
            return true
        }
    }

    /// "Cancelar" durante a espera pela outra conta: o Claude volta para a conta de antes.
    func cancelarAdicionar() {
        guard case .esperando = faseDoAdicionar else { return }
        cancelarEspera.valor = true
    }

    private func terminouAdicionar(_ desfecho: Result<ResultadoDoAdicionar, ErroDeTroca>, nomeDeAntes: String) {
        switch desfecho {
        case .success(let r):
            mensagem = textoDoFimDoAdicionar(r, nomeDeAntes: nomeDeAntes)
            if !r.igualAAnterior {
                editandoNome = r.conta
                erroDoNome = nil
            }
        case .failure(let erro):
            mensagem = erro.mensagem
        }
        faseDoAdicionar = nil
        atualizarLista()
    }

    // MARK: Adicionar conta do Codex

    func pedirAdicionarCodex() {
        guard !ocupado, pedidoDeAdicionarCodex == nil, !conferindoAdicionar, pedidoDeAdicionar == nil else { return }
        cancelarTroca()
        mensagem = nil
        pedidoDeAdicionarCodex = Date()
    }

    func cancelarPedidoDeAdicionarCodex() {
        pedidoDeAdicionarCodex = nil
    }

    /// Ignora o clique dentro da trava de 0,5 s. O `codex login` roda fora do `MainActor`; só a espera se cancela.
    func confirmarAdicionarCodex(agora: Date) {
        guard !ocupado, pedido == nil, let desde = pedidoDeAdicionarCodex, agora.timeIntervalSince(desde) >= 0.5
        else { return }
        pedidoDeAdicionarCodex = nil
        editandoNome = nil
        mensagem = nil
        let casa = FileManager.default.homeDirectoryForCurrentUser
        guard let codex = acharCodex(casa: casa, path: ProcessInfo.processInfo.environment["PATH"]) else {
            mensagem = ErroDoCodex.semCodex.mensagem
            return
        }
        faseDoCodex = .abrindo
        cancelarEsperaDoCodex.valor = false
        let entrada = EntradaNoCodex(
            loja: lojaDoCodex, codex: codex, pastaTemporaria: LojaDoCodex.raizPadrao.appending(path: "tmp"))
        let cancelar = cancelarEsperaDoCodex
        let fase: @Sendable (FaseDaEntradaNoCodex) -> Void = { [weak self] nova in
            Task { @MainActor in
                guard let self, self.faseDoCodex != nil else { return } // fase que chega depois do fim é descartada
                self.faseDoCodex = nova
            }
        }
        Task { [weak self] in
            let desfecho = await Task.detached { () -> Result<(id: String, jaExistia: Bool), ErroDoCodex> in
                do throws(ErroDoCodex) {
                    return .success(try await entrada.entrar(cancelado: { cancelar.valor }, fase: fase))
                } catch { return .failure(error) }
            }.value
            await self?.terminouAdicionarCodex(desfecho)
        }
    }

    /// "Cancelar" durante a espera pela outra conta: nada muda.
    func cancelarAdicionarCodex() {
        guard faseDoCodex != nil else { return }
        cancelarEsperaDoCodex.valor = true
    }

    private func terminouAdicionarCodex(_ desfecho: Result<(id: String, jaExistia: Bool), ErroDoCodex>) async {
        switch desfecho {
        case .success(let r):
            await montarLinhas(avaliar: false) // a linha precisa existir antes de abrir o "Dar nome"
            if r.jaExistia {
                mensagem = tr("Essa conta do Codex já estava na lista; o login dela foi atualizado.", "That Codex account was already in the list; its login was updated.")
            } else {
                mensagem = tr("Conta do Codex adicionada. Agora dê um nome a ela.", "Codex account added. Now give it a name.")
                editandoNome = r.id
                erroDoNome = nil
            }
        case .failure(let erro):
            mensagem = erro.mensagem
        }
        faseDoCodex = nil
        await lerDoCodex(outrasACada: nil)
    }

    // MARK: Dar nome

    func editarNome(_ id: String) {
        guard !ocupado, linhas.contains(where: { $0.id == id }) else { return }
        editandoNome = id
        erroDoNome = nil
    }

    func cancelarNome() {
        editandoNome = nil
        erroDoNome = nil
    }

    /// Grava no `estado.json` (arquivo pequeno: no `MainActor` mesmo).
    func salvarNome(_ nome: String) {
        guard let id = editandoNome, faseDoAdicionar == nil, faseDoCodex == nil, !trocando else { return }
        let produto = linhas.first(where: { $0.id == id })?.produto ?? .claude
        do throws(ErroDeNome) {
            _ = produto == .codex ? try lojaDoCodex.nomear(id, nome: nome) : try loja.nomear(id, nome: nome)
            editandoNome = nil
            erroDoNome = nil
            if ["Conta adicionada.", "Account added.", "Conta do Codex adicionada.", "Codex account added."].contains(where: { mensagem?.hasPrefix($0) == true }) { mensagem = nil } // o pedido de nome foi atendido
            atualizarLista()
        } catch {
            erroDoNome = error.mensagem
        }
    }

    /// Tira da lista a conta da caixa de nome (não a em uso); o login vai para `removidas/`, não é apagado.
    func removerConta() {
        guard let id = editandoNome, faseDoAdicionar == nil, faseDoCodex == nil, !trocando else { return }
        let produto = linhas.first(where: { $0.id == id })?.produto ?? .claude
        do throws(ErroDeNome) {
            if produto == .codex { try lojaDoCodex.remover(id) } else { try loja.remover(id) }
            editandoNome = nil
            erroDoNome = nil
            atualizarLista()
        } catch {
            erroDoNome = error.mensagem
        }
    }

    /// Monta as linhas de novo, sem ler a rede.
    func atualizarLista() {
        montagem?.cancel()
        montagem = Task { [weak self] in
            await self?.montarLinhas(avaliar: false)
        }
    }

    /// Lê as contas do Codex (rede, sem a chave do Claude) e remonta as linhas.
    private func lerDoCodex(outrasACada: TimeInterval?) async {
        await leitorDoCodex.ler(outrasACada: outrasACada)
        await montarLinhas(avaliar: true)
    }

    /// `outrasACada` `nil` lê todas as contas (depois da troca).
    private func reler(outrasACada: TimeInterval? = nil) async {
        guard !ocupado, pedido == nil, await leitor.estadoDaChave == .pronta, !ocupado, pedido == nil else { return } // o gesto pode ter começado no await
        lendo = true
        let desfecho = await leitor.reler(outrasACada: outrasACada)
        await concluir(desfecho)
    }

    private func concluir(_ desfecho: DesfechoDaLeitura) async {
        switch desfecho {
        case .lidas:
            mensagem = await leitor.guardouNoDisco ? nil : tr("Cotas lidas, mas não consegui guardar no disco.", "Quotas read, but could not save them to disk.")
        case .ocupado, .semChave:
            mensagem = nil
        case .semContas:
            mensagem = tr("Não consegui ler o config do app do Claude.", "Could not read the Claude app config.")
        case .chaveNaoServe:
            mensagem = tr("A senha do Keychain não abriu nenhum login. Leia de novo.", "The Keychain password did not open any login. Read again.")
        case .negada(let erro):
            switch erro {
            case .negou, .naoDecifrou:
                mensagem = tr("O macOS não deu a senha do Keychain. Clique em Ler cotas e escolha Permitir.", "macOS did not give the Keychain password. Click Read quotas and choose Allow.")
            case .semResposta: mensagem = tr("O aviso do Keychain não foi respondido em 60 s.", "The Keychain prompt was not answered within 60 s.")
            case .semSecurity: mensagem = tr("Este Mac não tem o comando security.", "This Mac does not have the security command.")
            }
        }
        estadoDaChave = await leitor.estadoDaChave
        lendo = false
        recalcularPermissao()
        await montarLinhas(avaliar: desfecho == .lidas)
    }

    private func montarLinhas(avaliar: Bool) async {
        let cotas = await leitor.cotas()
        let cotasDoCodex = await leitorDoCodex.cotas()
        let contasDoCodex = lojaDoCodex.contas()
        let contasDoClaude = try? loja.contas()
        guard contasDoClaude != nil || !contasDoCodex.isEmpty else {
            if linhas.isEmpty { aoAtualizar?() }
            return
        }
        let contas = contasDoClaude ?? []
        let agora = Date()
        var montadas = linhasDeConta(
            contas + contasDoCodex, cotas: cotas.merging(cotasDoCodex) { a, _ in a }, agora: agora)
        let previsoes = preverFins(&montadas, agora: agora)
        linhas = montadas
        montadasEm = agora
        if let s = sugestao,
           linhas.first(where: { $0.ativa && $0.produto == s.produto })?.id != s.contaEmUso { sugestao = nil }
        if avaliar, let limite = limiteDaSugestao {
            // O cartão mais novo vence: o do Codex é avaliado por último.
            let antes = pausa
            let novas = [
                candidata(.claude, limite: limite, previsoes: previsoes, agora: agora),
                candidata(.codex, limite: limite, previsoes: previsoes, agora: agora),
            ]
            if let nova = novas.compactMap({ $0 }).last { sugestao = nova }
            if pausa != antes { gravarPausa() }
        }
        if estadoDaChave == .sem { estadoDaChave = await leitor.estadoDaChave }
        recalcularPermissao()
        if avaliar, let ativa = contas.first(where: \.ativa) {
            let nome = linhas.first(where: { $0.id == ativa.id })?.nome ?? ativa.nome
            if let novo = vigia.avaliar(conta: ativa.id, cota: cotas[ativa.id]) {
                aviso = textoDoAviso(novo, nome: nome, agora: agora)
            } else if !acimaDoLimiar(cotas[ativa.id]) {
                aviso = nil
            }
        }
        aoAtualizar?()
    }

    /// O cartão do produto: a previsão vence o limite (diz a hora em que acaba, INA-F55); o "Agora não" segura os dois.
    private func candidata(
        _ produto: Produto, limite: Double, previsoes: [Produto: (conta: String, previsao: PrevisaoDeFim)], agora: Date
    ) -> SugestaoDeTroca? {
        var nova = produto == .claude
            ? vigiaDeTroca.avaliar(linhas, limite: limite, produto: .claude)
            : vigiaDeTrocaDoCodex.avaliar(linhas, limite: limite, produto: .codex)
        let p = previsoes[produto]
        if let p, let porPrevisao = sugestaoPorPrevisao(linhas, previsao: p.previsao, produto: produto) {
            let avisou = produto == .claude
                ? vigiaDePrevisao.avaliar(conta: p.conta, previsao: p.previsao, agora: agora)
                : vigiaDePrevisaoDoCodex.avaliar(conta: p.conta, previsao: p.previsao, agora: agora)
            if avisou != nil { nova = porPrevisao }
        }
        return pausa.filtrar(nova, produto: produto, linhas: linhas, limite: limite, previsao: p?.previsao, agora: agora)
    }

    private static func lerPausa() -> PausaDaTroca {
        guard let dados = UserDefaults.standard.data(forKey: chaveDaPausa),
              let lida = try? JSONDecoder().decode(PausaDaTroca.self, from: dados) else { return PausaDaTroca() }
        return lida
    }

    private func gravarPausa() {
        guard let dados = try? JSONEncoder().encode(pausa) else { return }
        UserDefaults.standard.set(dados, forKey: Self.chaveDaPausa)
    }

    /// Registra a leitura de 5 h de cada conta em uso, põe "acaba ~HH:MM no ritmo atual" na linha e devolve a
    /// previsão de cada produto (só quando acaba antes de renovar).
    private func preverFins(
        _ linhas: inout [LinhaDeConta], agora: Date
    ) -> [Produto: (conta: String, previsao: PrevisaoDeFim)] {
        var previsoes: [Produto: (conta: String, previsao: PrevisaoDeFim)] = [:]
        for i in linhas.indices where linhas[i].ativa {
            let l = linhas[i]
            if l.produto == .claude, let serie = serieDaProva {
                historico.substituir(conta: l.id, por: serie) // fica no lugar das leituras reais até a série envelhecer
            } else if let uso = l.usoCincoHoras, let lida = l.lidaEm {
                historico.registrar(conta: l.id, LeituraDeUso(em: lida, uso: uso, renovaEm: l.cincoHorasRenovaEm))
            }
            guard let p = preverFim(historico.leituras(conta: l.id), agora: agora) else { continue }
            linhas[i].previsaoDeFim = textoDaPrevisaoNaLinha(p)
            previsoes[l.produto] = (l.id, p)
        }
        return previsoes
    }

    private func recalcularPermissao() {
        let precisa = PedidoDePermissao.precisa(
            estado: estadoDaChave, temContas: linhas.contains { $0.produto == .claude }, retomadaTentada: retomadaTentada)
        if precisa != precisaPermitir { precisaPermitir = precisa }
    }

    private func acimaDoLimiar(_ cota: Cota?) -> Bool {
        guard let cota, cota.erro == nil else { return false }
        return [cota.cincoHoras, cota.semana].contains { ($0?.uso ?? 0) >= VigiaDeCotas.limiar }
    }
}

/// Um `Bool` lido e gravado de qualquer thread (o "Cancelar" da espera do adicionar).
final class Bandeira: Sendable {
    private let trava = Mutex(false)
    var valor: Bool {
        get { trava.withLock { $0 } }
        set { trava.withLock { $0 = newValue } }
    }
}

