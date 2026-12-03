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
    var aba: Aba = .precisaDeVoce
    var humor = HumorDaRaposinha()
    /// Preenchido quando o servidor do socket não sobe.
    var erroDeCanal: String?

    @ObservationIgnored private let coordenador = Coordenador()
    @ObservationIgnored private var servidor: ServidorDeSocket?
    @ObservationIgnored private var espelho: Task<Void, Never>?

    func iniciar() {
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
            }
        }
    }

    func parar() {
        espelho?.cancel()
        servidor?.parar()
    }

    func decidir(_ id: UUID, _ decisao: Decisao) {
        let coordenador = coordenador
        Task { await coordenador.decidir(id, decisao) }
    }

    /// Traduz o clique num botão do cartão em decisão. Pendência que já sumiu: o coordenador ignora.
    func agir(_ acao: Acao, em p: Pendencia, escolhas: [String: [String]] = [:]) {
        switch acao {
        case .permitir:
            decidir(p.id, .permitir)
        case .negar:
            decidir(p.id, .negar(mensagem: "Negado pelo operador no Inari"))
        case .responder:
            decidir(p.id, .responder(respostas: respostas(de: escolhas)))
        case .abrirNoClaude:
            abrirNoClaude(linkDaSessao(p.sessaoDoApp))
            // O aviso nativo assume quando o Inari deixa de responder.
            if p.expiraEm != nil { decidir(p.id, .semDecisao) }
        case .dispensar:
            decidir(p.id, .semDecisao)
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
