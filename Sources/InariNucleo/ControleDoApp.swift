import Foundation

/// Fechar, abrir e perguntar pelo app desktop do Claude.
public protocol ControleDoApp: Sendable {
    func rodando() async -> Bool
    func fechar() async throws(ErroDeTroca)
    func abrir() async throws(ErroDeTroca)
}

/// O controle de verdade: `pgrep`, `osascript`, `pkill` e `open`. Nenhum teste o executa (fecha o Claude de quem está usando).
/// `-a` no `pgrep` e no `pkill`: sem ele os dois pulam o próprio processo e todos os ancestrais.
public struct ControleRealDoApp: ControleDoApp {
    public init() {}

    public func rodando() async -> Bool {
        Self.executar("/usr/bin/pgrep", ["-a", "-x", "Claude"]) == 0
    }

    public func fechar() async throws(ErroDeTroca) {
        guard await rodando() else { return }
        _ = Self.executar("/usr/bin/osascript", ["-e", "tell application \"Claude\" to quit"])
        if await esperarSair(segundos: 20) { return }
        _ = Self.executar("/usr/bin/pkill", ["-9", "-a", "-x", "Claude"])
        if await esperarSair(segundos: 10) { return }
        throw .naoFechou
    }

    public func abrir() async throws(ErroDeTroca) {
        guard Self.executar("/usr/bin/open", ["-a", "Claude"]) == 0 else { throw .naoAbriu }
    }

    /// Olha a cada 300 ms; quando o app sai, espera mais 700 ms (o app solta os arquivos).
    private func esperarSair(segundos: Double) async -> Bool {
        let fim = Date().addingTimeInterval(segundos)
        while Date() < fim {
            if !(await rodando()) {
                try? await Task.sleep(for: .milliseconds(700))
                return true
            }
            do { try await Task.sleep(for: .milliseconds(300)) } catch { return false }
        }
        return false
    }

    private static func executar(_ caminho: String, _ argumentos: [String]) -> Int32 {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: caminho)
        p.arguments = argumentos
        p.standardInput = FileHandle.nullDevice
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return -1 }
        p.waitUntilExit()
        return p.terminationStatus
    }
}
