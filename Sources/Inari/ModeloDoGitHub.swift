import AppKit
import Foundation
import InariNucleo
import Observation

/// Avisos do GitHub: lê as notificações pelo `gh` a cada intervalo e guarda o que o operador já dispensou.
/// O token fica com o `gh`; aqui só passam texto e links montados pelo núcleo.
@MainActor @Observable
final class ModeloDoGitHub {
    /// Não vistos, mais novo primeiro.
    private(set) var avisos: [AvisoDoGitHub] = []
    private(set) var estado: EstadoDoGitHub = .desligado
    /// Última mudança da lista: entra na trava de clique.
    private(set) var mudouEm = Date.distantPast
    /// Desligar cancela o laço e limpa a lista; ligar começa a ler.
    var ligado = false {
        didSet {
            guard iniciado, ligado != oldValue else { return }
            if ligado { comecar() } else { desligar() }
        }
    }
    /// Chamado quando entra um aviso que não estava na lista (a primeira leitura conta).
    @ObservationIgnored var aoChegar: () -> Void = {}

    @ObservationIgnored private var iniciado = false
    @ObservationIgnored private var laco: Task<Void, Never>?
    /// Tudo que a última leitura 200 trouxe, visto ou não; some sem `gh` ou sem login.
    @ObservationIgnored private var lidos: [AvisoDoGitHub] = []
    @ObservationIgnored private var vistos: Set<String> = ModeloDoGitHub.carregarVistos()

    private static let chaveDosVistos = "inari.github.vistos"

    private static func carregarVistos() -> Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: chaveDosVistos) ?? [])
    }

    private func gravarVistos() {
        UserDefaults.standard.set(vistos.sorted(), forKey: Self.chaveDosVistos)
    }

    func iniciar(ligado: Bool) {
        self.ligado = ligado
        iniciado = true
        if ligado { comecar() } else { desligar() }
    }

    func parar() {
        iniciado = false
        laco?.cancel()
        laco = nil
    }

    /// Lê já e recomeça o intervalo.
    func lerAgora() {
        guard ligado else { return }
        comecar()
    }

    func abrir(_ aviso: AvisoDoGitHub) {
        if aviso.link.scheme == "https", aviso.link.host == "github.com" {
            NSWorkspace.shared.open(aviso.link)
        }
        dispensar(aviso)
    }

    /// Só esconde no Inari; no GitHub a notificação continua como estava.
    func dispensar(_ aviso: AvisoDoGitHub) {
        vistos.insert(aviso.chaveDeVisto)
        gravarVistos()
        recalcular()
    }

    private func desligar() {
        laco?.cancel()
        laco = nil
        lidos = []
        estado = .desligado
        recalcular()
    }

    private func novoLeitor() -> LeitorDoGitHub {
        LeitorDoGitHub(rodador: localizarGh().map { RodadorDeGhReal(executavel: $0) })
    }

    private func comecar() {
        laco?.cancel()
        if estado == .desligado { estado = .lendo }
        laco = Task { [weak self] in
            var leitor = self?.novoLeitor()
            while !Task.isCancelled, let atual = leitor {
                let leitura = await atual.ler()
                guard !Task.isCancelled, let self else { return }
                self.aplicar(leitura)
                if leitura == .semGh { leitor = self.novoLeitor() }
                let intervalo = await atual.intervalo
                try? await Task.sleep(for: intervalo)
            }
        }
    }

    private func aplicar(_ leitura: LeituraDoGitHub) {
        switch leitura {
        case .novidades(let lista):
            lidos = lista
            vistos = podarVistos(vistos, lista: lista, agora: Date())
            gravarVistos()
            estado = .ok
            recalcular()
        case .semMudanca: estado = .ok
        case .semGh, .deslogado:
            // Duradouro: os cartões eram da conta que saiu.
            lidos = []
            estado = leitura == .semGh ? .semGh : .deslogado
            recalcular()
        case .falhou: estado = .falhou
        }
    }

    private func recalcular() {
        let novos = lidos
            .filter { !vistos.contains($0.chaveDeVisto) }
            .sorted { $0.atualizadoEm > $1.atualizadoEm }
        guard novos != avisos else { return }
        let antes = Set(avisos.map(\.id))
        avisos = novos
        mudouEm = Date()
        if novos.contains(where: { !antes.contains($0.id) }) { aoChegar() }
    }
}
