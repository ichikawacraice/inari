import Foundation
import InariNucleo
import Observation

/// O que a aba Contas mostra: as linhas, o estado da chave e os avisos. A lógica mora no `InariNucleo`.
@MainActor @Observable
final class ModeloDeContas {
    private(set) var linhas: [LinhaDeConta] = []
    private(set) var estadoDaChave: EstadoDaChave = .sem
    private(set) var lendo = false
    private(set) var mensagem: String?
    private(set) var aviso: String?
    /// A caixa de confirmação aberta numa linha (uma por vez). `confirmacao` é `nil` enquanto as conversas são conferidas.
    private(set) var pedido: PedidoDeTroca?
    private(set) var trocando = false
    /// Cartão "troca sugerida" em "Precisa de você"; some ao dispensar, aceitar ou mudar a conta em uso.
    private(set) var sugestao: SugestaoDeTroca?
    /// Limite (%) da janela de 5 h que dispara a sugestão; `nil` = ajuste desligado (tira o cartão da tela).
    @ObservationIgnored var limiteDaSugestao: Double? = 85 {
        didSet { if limiteDaSugestao == nil { sugestao = nil } }
    }

    struct PedidoDeTroca: Equatable {
        let id: String
        let confirmacao: ConfirmacaoDeTroca?
        let destino: String
    }

    /// Chamado depois de cada recálculo das linhas (a raposinha reage a ele).
    @ObservationIgnored var aoAtualizar: (() -> Void)?

    @ObservationIgnored private let loja: LojaDeContas
    @ObservationIgnored private let leitor: LeitorDeCotas
    @ObservationIgnored private let troca: TrocaDeConta
    @ObservationIgnored private var conferencia: Task<Void, Never>?
    @ObservationIgnored private var vigia = VigiaDeCotas()
    @ObservationIgnored private var vigiaDeTroca = VigiaDeTroca()
    @ObservationIgnored private var laco: Task<Void, Never>?
    @ObservationIgnored private var montagem: Task<Void, Never>?

    init() {
        let loja = LojaDeContas(raiz: LojaDeContas.padrao, app: PastaDoApp(raiz: PastaDoApp.padrao))
        self.loja = loja
        self.leitor = LeitorDeCotas(
            loja: loja, cache: Caminhos.cacheDeCotas, senha: SenhaPorSecurity(), http: ClienteURLSession())
        let app = PastaDoApp(raiz: PastaDoApp.padrao)
        let casa = FileManager.default.homeDirectoryForCurrentUser
        self.troca = TrocaDeConta(
            app: app, loja: loja,
            lista: ListaDeConversas(
                raiz: app.sessoes, projetos: casa.appending(path: ".claude/projects", directoryHint: .isDirectory),
                dados: LojaDeContas.padrao),
            controle: ControleRealDoApp())
    }

    /// A conta ativa está com cota perto do fim, ou sem leitura.
    var cotaPerto: Bool {
        aviso != nil || linhas.first(where: \.ativa)?.semLeitura == true
    }

    /// Monta as linhas do cache (sem pedir senha) e liga a releitura a cada 5 min enquanto a chave estiver pronta.
    func iniciar() {
        guard laco == nil else { return }
        atualizarLista()
        laco = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(300))
                if Task.isCancelled { return }
                guard let self else { return }
                await self.reler()
            }
        }
    }

    func parar() {
        laco?.cancel()
        laco = nil
        montagem?.cancel()
        conferencia?.cancel() // a troca em andamento nunca é cancelada: cancelar pula a espera e mata o Claude
    }

    /// Gesto do operador: pede a senha do Keychain (uma vez por execução) e lê as cotas.
    func lerCotas() {
        guard !lendo, !trocando else { return }
        lendo = true
        mensagem = nil
        if estadoDaChave != .pronta { estadoDaChave = .lendo }
        Task { [weak self] in
            guard let self else { return }
            let desfecho = await leitor.lerComGesto()
            await concluir(desfecho)
        }
    }

    /// Abre a confirmação da linha `id` (fecha a anterior) e confere, fora do `MainActor`, as conversas no meio de um turno.
    func pedirTroca(_ id: String) {
        guard !trocando, !lendo, let linha = linhas.first(where: { $0.id == id }), linha.podeTrocar else { return }
        conferencia?.cancel()
        mensagem = nil
        pedido = PedidoDeTroca(id: id, confirmacao: nil, destino: linha.nome)
        let troca = troca
        conferencia = Task { [weak self] in
            let titulos = await Task.detached { troca.conversasEmTurno() }.value
            guard !Task.isCancelled, let self, self.pedido?.id == id, self.pedido?.confirmacao == nil else { return }
            let confirmacao = ConfirmacaoDeTroca(destino: linha.nome, conversasEmTurno: titulos, abertaEm: Date())
            self.pedido = PedidoDeTroca(id: id, confirmacao: confirmacao, destino: linha.nome)
        }
    }

    /// "Agora não": o cartão some e só volta quando o gatilho rearmar.
    func dispensarSugestao() {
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
        guard !trocando, !lendo, let pedido, let confirmacao = pedido.confirmacao,
              confirmacao.aceitaConfirmar(agora: agora) else { return }
        let id = pedido.id
        let nome = pedido.destino
        self.pedido = nil
        trocando = true
        mensagem = nil
        let troca = troca
        Task { [weak self] in
            let desfecho = await Task.detached { () -> Result<ResultadoDaTroca, ErroDeTroca> in
                do throws(ErroDeTroca) { return .success(try await troca.trocar(para: id)) } catch { return .failure(error) }
            }.value
            await self?.terminouTroca(desfecho, nome: nome)
        }
    }

    private func terminouTroca(_ desfecho: Result<ResultadoDaTroca, ErroDeTroca>, nome: String) async {
        switch desfecho {
        case .success(let resultado):
            mensagem = textoDoFimDaTroca(resultado, nome: nome)
            if !resultado.jaAtiva { aviso = nil } // era da conta que saiu
        case .failure(let erro):
            mensagem = erro.mensagem
            if erro == .abriuNao { aviso = nil } // a conta mudou, só o app não abriu
        }
        trocando = false
        atualizarLista()
        await reler() // só lê com a chave pronta
    }

    /// Monta as linhas de novo, sem ler a rede.
    func atualizarLista() {
        montagem?.cancel()
        montagem = Task { [weak self] in
            await self?.montarLinhas(avaliar: false)
        }
    }

    private func reler() async {
        guard !lendo, !trocando, pedido == nil, await leitor.estadoDaChave == .pronta, !lendo, !trocando, pedido == nil else { return } // o gesto pode ter começado no await
        lendo = true
        let desfecho = await leitor.reler()
        await concluir(desfecho)
    }

    private func concluir(_ desfecho: DesfechoDaLeitura) async {
        switch desfecho {
        case .lidas:
            mensagem = await leitor.guardouNoDisco ? nil : "Cotas lidas, mas não consegui guardar no disco."
        case .ocupado, .semChave:
            mensagem = nil
        case .semContas:
            mensagem = "Não consegui ler o config do app do Claude."
        case .chaveNaoServe:
            mensagem = "A senha do Keychain não abriu nenhum login. Leia de novo."
        case .negada(let erro):
            switch erro {
            case .negou, .naoDecifrou:
                mensagem = "O macOS não deu a senha do Keychain. Clique em Ler cotas e escolha Permitir."
            case .semResposta: mensagem = "O aviso do Keychain não foi respondido em 60 s."
            case .semSecurity: mensagem = "Este Mac não tem o comando security."
            }
        }
        estadoDaChave = await leitor.estadoDaChave
        lendo = false
        await montarLinhas(avaliar: desfecho == .lidas)
    }

    private func montarLinhas(avaliar: Bool) async {
        let cotas = await leitor.cotas()
        guard let contas = try? loja.contas() else {
            if linhas.isEmpty { aoAtualizar?() }
            return
        }
        let agora = Date()
        linhas = linhasDeConta(contas, cotas: cotas, agora: agora)
        if let s = sugestao, linhas.first(where: \.ativa)?.id != s.contaEmUso { sugestao = nil }
        if avaliar, let limite = limiteDaSugestao, let nova = vigiaDeTroca.avaliar(linhas, limite: limite) {
            sugestao = nova
        }
        if estadoDaChave == .sem { estadoDaChave = await leitor.estadoDaChave }
        if avaliar, let ativa = contas.first(where: \.ativa) {
            let nome = linhas.first(where: \.ativa)?.nome ?? ativa.nome
            if let novo = vigia.avaliar(conta: ativa.id, cota: cotas[ativa.id]) {
                aviso = textoDoAviso(novo, nome: nome, agora: agora)
            } else if !acimaDoLimiar(cotas[ativa.id]) {
                aviso = nil
            }
        }
        aoAtualizar?()
    }

    private func acimaDoLimiar(_ cota: Cota?) -> Bool {
        guard let cota, cota.erro == nil else { return false }
        return [cota.cincoHoras, cota.semana].contains { ($0?.uso ?? 0) >= VigiaDeCotas.limiar }
    }
}
