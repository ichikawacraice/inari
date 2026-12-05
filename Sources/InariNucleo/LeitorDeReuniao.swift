import CoreAudio
import CoreGraphics
import CoreMediaIO
import Foundation

/// Lê do macOS os sinais de reunião: câmera, microfone por processo e indicador de privacidade.
/// Só usa APIs que não pedem permissão. Falha de leitura conta como sinal desligado.
public enum LeitorDeReuniao {
    static let donoDoIndicador = "Window Server"
    static let nomeDoIndicador = "StatusIndicator"
    /// Bundle id mostrado quando o processo não tem um.
    private static let semBundleId = "?"

    public static func ler(ignorando: Set<String>) -> SinaisDeReuniao {
        let janelas = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        return SinaisDeReuniao(
            camera: cameraEmUso(),
            microfone: processosComMicrofone().filter { !ignorando.contains($0) },
            indicador: indicadorAceso(janelas)
        )
    }

    /// Alguma janela é o indicador de privacidade do sistema.
    public static func indicadorAceso(_ janelas: [[String: Any]]) -> Bool {
        janelas.contains {
            ($0[kCGWindowOwnerName as String] as? String) == donoDoIndicador
                && ($0[kCGWindowName as String] as? String) == nomeDoIndicador
        }
    }

    /// Algum aparelho de vídeo está rodando em algum processo.
    private static func cameraEmUso() -> Bool {
        let sistema = CMIOObjectID(kCMIOObjectSystemObject)
        var lista = CMIOObjectPropertyAddress(
            mSelector: CMIOObjectPropertySelector(kCMIOHardwarePropertyDevices),
            mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
            mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain)
        )
        var tamanho: UInt32 = 0
        guard CMIOObjectGetPropertyDataSize(sistema, &lista, 0, nil, &tamanho) == noErr, tamanho > 0 else { return false }
        var aparelhos = [CMIODeviceID](repeating: 0, count: Int(tamanho) / MemoryLayout<CMIODeviceID>.size)
        var usado: UInt32 = 0
        guard CMIOObjectGetPropertyData(sistema, &lista, 0, nil, tamanho, &usado, &aparelhos) == noErr else { return false }
        return aparelhos.contains { id in
            var rodando = CMIOObjectPropertyAddress(
                mSelector: CMIOObjectPropertySelector(kCMIODevicePropertyDeviceIsRunningSomewhere),
                mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeWildcard),
                mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementWildcard)
            )
            var valor: UInt32 = 0
            var lido: UInt32 = 0
            let status = CMIOObjectGetPropertyData(id, &rodando, 0, nil, UInt32(MemoryLayout<UInt32>.size), &lido, &valor)
            return status == noErr && valor != 0
        }
    }

    /// Bundle ids dos processos com entrada de áudio ligada.
    private static func processosComMicrofone() -> [String] {
        let sistema = AudioObjectID(kAudioObjectSystemObject)
        var lista = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyProcessObjectList,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var tamanho: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(sistema, &lista, 0, nil, &tamanho) == noErr, tamanho > 0 else { return [] }
        var processos = [AudioObjectID](repeating: 0, count: Int(tamanho) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(sistema, &lista, 0, nil, &tamanho, &processos) == noErr else { return [] }
        return processos.compactMap { id in
            var entrada = AudioObjectPropertyAddress(
                mSelector: kAudioProcessPropertyIsRunningInput,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            var valor: UInt32 = 0
            var tamanhoValor = UInt32(MemoryLayout<UInt32>.size)
            guard AudioObjectGetPropertyData(id, &entrada, 0, nil, &tamanhoValor, &valor) == noErr, valor != 0 else { return nil }
            return bundleId(do: id) ?? semBundleId
        }
    }

    private static func bundleId(do processo: AudioObjectID) -> String? {
        var endereco = AudioObjectPropertyAddress(
            mSelector: kAudioProcessPropertyBundleID,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var nome: Unmanaged<CFString>?
        var tamanho = UInt32(MemoryLayout<CFString?>.size)
        guard AudioObjectGetPropertyData(processo, &endereco, 0, nil, &tamanho, &nome) == noErr else { return nil }
        return nome?.takeRetainedValue() as String?
    }
}
