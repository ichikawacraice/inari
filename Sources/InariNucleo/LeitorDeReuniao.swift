import CoreGraphics
import Foundation

/// Lê do macOS se a tela está sendo gravada ou compartilhada, sem pedir permissão.
/// Câmera e microfone sozinhos não contam: o FaceTime com câmera também acende o indicador
/// de privacidade, e só o SkyLight separa tela de câmera (ver o ADR de 04/12/2026).
public enum LeitorDeReuniao {
    static let donoDoIndicador = "Window Server"
    static let nomeDoIndicador = "StatusIndicator"

    private typealias Consulta = @convention(c) () -> Bool

    /// `SLSIsScreenWatcherPresent` (SkyLight, privado): verdadeiro só com captura de tela em curso.
    /// Resolvido uma vez; nil se o símbolo sumir numa versão futura do macOS.
    private nonisolated(unsafe) static let observadorDeTela: Consulta? = {
        guard let skylight = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY),
              let simbolo = dlsym(skylight, "SLSIsScreenWatcherPresent")
        else { return nil }
        return unsafeBitCast(simbolo, to: Consulta.self)
    }()

    public static func ler() -> SinaisDeReuniao {
        if let observadorDeTela {
            return SinaisDeReuniao(telaCompartilhada: observadorDeTela())
        }
        // Reserva: o indicador também acende com câmera ou microfone, mas é melhor que nada.
        let janelas = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        return SinaisDeReuniao(telaCompartilhada: indicadorAceso(janelas))
    }

    /// Alguma janela é o indicador de privacidade do sistema.
    public static func indicadorAceso(_ janelas: [[String: Any]]) -> Bool {
        janelas.contains {
            ($0[kCGWindowOwnerName as String] as? String) == donoDoIndicador
                && ($0[kCGWindowName as String] as? String) == nomeDoIndicador
        }
    }
}
