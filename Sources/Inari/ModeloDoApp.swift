import AppKit
import Foundation
import InariNucleo
import Observation

enum Aba { case precisaDeVoce, contas, ajustes }

@MainActor @Observable
final class ModeloDoApp {
    var pendencias: [Pendencia] = [] {
        didSet { humor.pendenciasMudaram(para: pendencias.count) }
    }
    /// O que o painel desenha: pendências mais os cartões recém-decididos, e a trava de clique.
    private(set) var caixa = Caixa()
    var aba: Aba = .precisaDeVoce
    var humor = HumorDaRaposinha()
    /// Preenchido quando o servidor do socket não sobe.
    var erroDeCanal: String?
    let contas = ModeloDeContas()

    @ObservationIgnored private let coordenador = Coordenador()
    @ObservationIgnored private var servidor: ServidorDeSocket?
    @ObservationIgnored private var espelho: Task<Void, Never>?

    func iniciar() {
        contas.aoAtualizar = { [weak self] in self?.atualizarTristeza() }
        contas.iniciar()
        let coordenador = coordenador
        let servidor = ServidorDeSocket(
            caminho: Caminhos.socket,
            aoReceber: { await coordenador.receber($0) },
            aoCair: { await coordenador.abandonar($0) })
        do {
            try servidor.iniciar()
            self.servidor = servidor
        } catch {
            erroDeCanal = "Não consegui abrir o canal com o Claude: \(error.localizedDescription)"
        }
        espelho = Task { [weak self] in
            for await lista in await coordenador.observar() {
                guard let self else { return }
                self.pendencias = lista
                self.caixa.receber(lista, agora: Date())
            }
        }
    }

    func parar() {
        contas.parar()
        espelho?.cancel()
        servidor?.parar()
    }

    /// A raposinha fica triste com a cota da conta ativa perto do fim ou sem leitura.
    private func atualizarTristeza() {
        humor.cotaMudou(perto: contas.cotaPerto)
    }

    /// Clique num botão do cartão. `mudouEm`: última mudança do que estava sob o cursor (painel ou balão);
    /// dentro da trava o clique é ignorado e devolve `false`. Pendência que já sumiu: o coordenador ignora.
    @discardableResult
    func agir(_ acao: Acao, em p: Pendencia, escolhas: [String: [String]] = [:], mudouEm: Date?) -> Bool {
        let agora = Date()
        guard aceitaClique(agora: agora, ultimaMudanca: mudouEm) else { return false }
        if acao == .abrirNoClaude { abrirNoClaude(linkDaSessao(p.sessaoDoApp)) }
        guard let decisao = decisao(para: acao, em: p, escolhas: escolhas) else { return true }
        caixa.decidido(p.id, Desfecho(acao), agora: agora)
        agendarLimpeza()
        let coordenador = coordenador
        Task { await coordenador.decidir(p.id, decisao) }
        return true
    }

    /// O cartão decidido sai depois de `Caixa.permanencia`.
    private func agendarLimpeza() {
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(Caixa.permanencia))
            self?.caixa.limpar(agora: Date())
        }
    }

    private func abrirNoClaude(_ link: URL?) {
        if let link, NSWorkspace.shared.open(link) { return }
        if let app = NSWorkspace.shared.runningApplications.first(where: { $0.localizedName == "Claude" }) {
            app.activate()
        } else {
            NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications/Claude.app"))
        }
    }
}
