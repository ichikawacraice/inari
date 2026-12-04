import AppKit
import Observation

@MainActor
final class ItemDaBarra {
    private let modelo: ModeloDoApp
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let painel: JanelaPainel
    private var balao: JanelaBalao?

    init(modelo: ModeloDoApp) {
        self.modelo = modelo
        self.painel = JanelaPainel(modelo: modelo)
        if let botao = item.button {
            botao.image = Self.icone()
            botao.imagePosition = .imageLeft
            botao.target = self
            botao.action = #selector(alternar)
        }
        atualizar()
        balao = JanelaBalao(
            modelo: modelo,
            painelVisivel: { [weak self] in self?.painel.isVisible ?? false },
            ancora: { [weak self] in self?.item.button?.window?.frame },
            abrirPainel: { [weak self] in self?.abrirPainel() })
    }

    private static func icone() -> NSImage? {
        guard
            let url = Bundle.module.url(
                forResource: "00-repouso", withExtension: "png", subdirectory: "Recursos/raposinha"),
            let imagem = NSImage(contentsOf: url)
        else { return nil }
        let proporcao = imagem.size.height > 0 ? imagem.size.width / imagem.size.height : 1
        imagem.size = NSSize(width: 18 * proporcao, height: 18)
        imagem.isTemplate = false
        return imagem
    }

    /// Relê o número de pendências e se rearma para a próxima mudança.
    private func atualizar() {
        let n = withObservationTracking {
            modelo.pendencias.count
        } onChange: { [weak self] in
            Task { @MainActor in self?.atualizar() }
        }
        item.button?.title = n > 0 ? " \(n)" : ""
    }

    /// Abre o painel (sem fechar se já está aberto); usado pelo clique no balão de aviso.
    private func abrirPainel() {
        guard !painel.isVisible, let janelaDoBotao = item.button?.window else { return }
        painel.alternar(ancoradaEm: janelaDoBotao.frame)
    }

    @objc private func alternar() {
        balao?.esconder()
        guard let janelaDoBotao = item.button?.window else { return }
        painel.alternar(ancoradaEm: janelaDoBotao.frame)
    }
}
