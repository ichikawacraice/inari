import Foundation

/// Fechar, abrir e perguntar pelo app desktop do Claude.
public protocol ControleDoApp: Sendable {
    func rodando() async -> Bool
    func fechar() async throws(ErroDeTroca)
    func abrir() async throws(ErroDeTroca)
}

/// O controle de verdade: `pgrep`, `osascript`, `pkill` e `open`. Nenhum teste o executa (fecha o Claude de quem está usando).
/// `-a` no `pgrep` e no `pkill`: sem ele os dois pulam o próprio processo e todos os ancestrais.
/// Cada comando tem prazo próprio (A2-2): um `osascript` que não volta não segura o fechamento nem a saída do Inari.
public struct ControleRealDoApp: ControleDoApp {
    /// O pedido para sair espera a resposta do app; sem ela, segue para a espera e o `pkill`.
    static let prazoDoPedidoDeSaida: Duration = .seconds(10)
    static let prazoDosOutros: Duration = .seconds(5)
    /// O `open` volta quando o app termina de lançar: num Mac recém-ligado isso passa de 5 s.
    static let prazoDoAbrir: Duration = .seconds(20)

    public init() {}

    public func rodando() async -> Bool {
        Self.rodandoPeloPgrep(await executarComPrazo(
            URL(fileURLWithPath: "/usr/bin/pgrep"), ["-a", "-x", "Claude"], prazo: Self.prazoDosOutros))
    }

    /// Só o status 1 do `pgrep` ("nada encontrado") quer dizer fechado. Prazo vencido ou `pgrep` que não iniciou
    /// contam como aberto: na dúvida, o fechamento acaba em `.naoFechou` e nada é gravado com o app vivo.
    static func rodandoPeloPgrep(_ fim: FimDoProcesso) -> Bool {
        guard case let .terminou(status, _) = fim else { return true }
        return status != 1
    }

    public func fechar() async throws(ErroDeTroca) {
        guard await rodando() else { return }
        _ = await Self.executar(
            "/usr/bin/osascript", ["-e", "tell application \"Claude\" to quit"], prazo: Self.prazoDoPedidoDeSaida)
        if await esperarSair(.seconds(20)) { return }
        _ = await Self.executar("/usr/bin/pkill", ["-9", "-a", "-x", "Claude"])
        if await esperarSair(.seconds(10)) { return }
        throw .naoFechou
    }

    public func abrir() async throws(ErroDeTroca) {
        guard await Self.executar("/usr/bin/open", ["-a", "Claude"], prazo: Self.prazoDoAbrir) == 0 else { throw .naoAbriu }
    }

    /// Olha a cada 300 ms; quando o app sai, espera mais 700 ms (o app solta os arquivos). Relógio monotônico.
    private func esperarSair(_ prazo: Duration) async -> Bool {
        let relogio = ContinuousClock()
        let fim = relogio.now.advanced(by: prazo)
        while relogio.now < fim {
            if !(await rodando()) {
                try? await Task.sleep(for: .milliseconds(700))
                return true
            }
            do { try await Task.sleep(for: .milliseconds(300)) } catch { return false }
        }
        return false
    }

    /// Status de saída; `-1` se não iniciou ou se o prazo venceu (o processo é encerrado).
    private static func executar(_ caminho: String, _ argumentos: [String], prazo: Duration = prazoDosOutros) async -> Int32 {
        guard case let .terminou(status, _) = await executarComPrazo(
            URL(fileURLWithPath: caminho), argumentos, prazo: prazo)
        else { return -1 }
        return status
    }
}
