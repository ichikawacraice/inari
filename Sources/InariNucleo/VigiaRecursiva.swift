import CoreServices
import Foundation

/// Avisa quando algo muda em qualquer nível abaixo de uma pasta (FSEvents, sem varredura por relógio).
/// Não cria a pasta: se ela não existir, `iniciar()` devolve `false`.
/// `aoMudar` roda na `fila`, uma vez por lote em que algum caminho passa no `filtro`.
public final class VigiaRecursiva: @unchecked Sendable {
    private let pasta: URL
    private let fila: DispatchQueue
    private let latencia: TimeInterval
    private let filtro: @Sendable (String) -> Bool
    private let aoMudar: @Sendable () -> Void
    private let trava = NSLock()
    /// Só tocado com `trava` tomada.
    private var fluxo: FSEventStreamRef?

    public init(
        pasta: URL, fila: DispatchQueue, latencia: TimeInterval = 0.3,
        filtro: @escaping @Sendable (String) -> Bool = { _ in true },
        aoMudar: @escaping @Sendable () -> Void
    ) {
        self.pasta = pasta
        self.fila = fila
        self.latencia = latencia
        self.filtro = filtro
        self.aoMudar = aoMudar
    }

    deinit { parar() }

    @discardableResult
    public func iniciar() -> Bool {
        trava.lock()
        defer { trava.unlock() }
        guard fluxo == nil else { return true }
        var ehPasta: ObjCBool = false
        guard FileManager.default.fileExists(atPath: pasta.path, isDirectory: &ehPasta), ehPasta.boolValue
        else { return false }

        var contexto = FSEventStreamContext(
            version: 0, info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil, release: nil, copyDescription: nil)
        let retorno: FSEventStreamCallback = { _, info, quantidade, caminhos, _, _ in
            guard let info else { return }
            let vigia = Unmanaged<VigiaRecursiva>.fromOpaque(info).takeUnretainedValue()
            let lista = unsafeBitCast(caminhos, to: CFArray.self) as? [String] ?? []
            vigia.receber(Array(lista.prefix(quantidade)))
        }
        let flags = UInt32(
            kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagNoDefer
                | kFSEventStreamCreateFlagUseCFTypes)
        // Resolve symlinks (`/var` -> `/private/var`) para casar com os caminhos que o FSEvents entrega.
        let raiz = pasta.resolvingSymlinksInPath().path
        guard let novo = FSEventStreamCreate(
            nil, retorno, &contexto, [raiz] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow), latencia, flags)
        else { return false }
        FSEventStreamSetDispatchQueue(novo, fila)
        guard FSEventStreamStart(novo) else {
            FSEventStreamInvalidate(novo)
            FSEventStreamRelease(novo)
            return false
        }
        fluxo = novo
        return true
    }

    public func parar() {
        trava.lock()
        defer { trava.unlock() }
        guard let atual = fluxo else { return }
        fluxo = nil
        FSEventStreamStop(atual)
        FSEventStreamInvalidate(atual)
        FSEventStreamRelease(atual)
    }

    private func receber(_ caminhos: [String]) {
        if caminhos.contains(where: filtro) { aoMudar() }
    }
}
