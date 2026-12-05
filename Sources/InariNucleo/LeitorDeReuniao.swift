import Foundation

/// Lê do macOS se a tela está sendo gravada ou compartilhada, sem pedir permissão.
/// Câmera e microfone não contam (decisão do operador, 04/12/2026). O indicador de privacidade
/// não serve de reserva: ele acende igual com a câmera (ver o ADR de 04/12/2026).
public enum LeitorDeReuniao {
    private typealias Consulta = @convention(c) () -> Bool

    /// `SLSIsScreenWatcherPresent` (SkyLight, privado): verdadeiro com captura de tela ou de janela em curso.
    /// Resolvido uma vez; nil se o símbolo sumir numa versão futura do macOS.
    private nonisolated(unsafe) static let observadorDeTela: Consulta? = {
        guard let skylight = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY),
              let simbolo = dlsym(skylight, "SLSIsScreenWatcherPresent")
        else { return nil }
        return unsafeBitCast(simbolo, to: Consulta.self)
    }()

    /// O macOS desta máquina oferece a leitura. Falso: só o botão manual liga o modo.
    public static var disponivel: Bool { observadorDeTela != nil }

    public static func ler() -> SinaisDeReuniao {
        ler(com: observadorDeTela.map { consulta in { consulta() } })
    }

    static func ler(com consulta: (() -> Bool)?) -> SinaisDeReuniao {
        SinaisDeReuniao(telaCompartilhada: consulta?() ?? false)
    }
}
