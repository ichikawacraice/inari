import Foundation

/// Avisa quando algo entra, sai ou é renomeado numa pasta (evento de vnode, sem varredura por relógio).
/// Cria a pasta (0700) se faltar; se a própria pasta for apagada ou renomeada, reabre a nova.
public final class VigiaDePasta: @unchecked Sendable {
    private let pasta: URL
    private let fila: DispatchQueue
    private let aoMudar: @Sendable () -> Void
    /// Só tocado dentro de `fila`.
    private var fonte: DispatchSourceFileSystemObject?

    public init(pasta: URL, fila: DispatchQueue, aoMudar: @escaping @Sendable () -> Void) {
        self.pasta = pasta
        self.fila = fila
        self.aoMudar = aoMudar
    }

    public func iniciar() {
        fila.sync { abrir() }
    }

    public func parar() {
        fila.sync {
            fonte?.cancel()
            fonte = nil
        }
    }

    private func abrir() {
        fonte?.cancel()
        fonte = nil
        criarPastaPrivada(pasta)
        let descritor = open(pasta.path, O_EVTONLY)
        guard descritor >= 0 else { return }
        let nova = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descritor, eventMask: [.write, .delete, .rename], queue: fila)
        nova.setEventHandler { [weak self] in
            guard let self else { return }
            if !nova.data.isDisjoint(with: [.delete, .rename]) { self.abrir() }
            self.aoMudar()
        }
        nova.setCancelHandler { close(descritor) }
        fonte = nova
        nova.resume()
    }
}
