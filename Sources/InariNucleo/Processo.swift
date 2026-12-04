import Foundation

/// Como terminou um executável rodado por `executarComPrazo`. `saida` é o stdout inteiro: quem recebe zera.
enum FimDoProcesso {
    case terminou(status: Int32, saida: Data)
    case naoIniciou
    case semResposta
}

private final class CaixaDoProcesso: @unchecked Sendable {
    let processo = Process()
}

private enum Corrida { case terminou(Int32), prazo, cancelado }

/// Lê o pipe até o fim, fora do pool cooperativo.
private func lerTudo(_ leitor: FileHandle) async -> Data {
    await withCheckedContinuation { continuacao in
        DispatchQueue.global().async {
            continuacao.resume(returning: leitor.readDataToEndOfFile())
        }
    }
}

/// Roda `executavel` sem shell, com stdin = `entrada` (ou vazio) e stderr descartado. Prazo vencido ou tarefa
/// cancelada matam o processo. O stdout é lido em paralelo à espera: saída grande não trava o processo.
func executarComPrazo(
    _ executavel: URL, _ argumentos: [String], entrada: Data? = nil, prazo: Duration,
    aoIniciar: (@Sendable (Int32) -> Void)? = nil
) async -> FimDoProcesso {
    let caixa = CaixaDoProcesso()
    let processo = caixa.processo
    let saida = Pipe()
    let entradaPipe = entrada.map { _ in Pipe() }
    processo.executableURL = executavel
    processo.arguments = argumentos
    processo.standardOutput = saida
    processo.standardError = FileHandle.nullDevice
    processo.standardInput = entradaPipe ?? FileHandle.nullDevice

    let terminou = AsyncStream<Int32>.makeStream()
    processo.terminationHandler = { p in
        terminou.continuation.yield(p.terminationStatus)
        terminou.continuation.finish()
    }
    do { try processo.run() } catch { return .naoIniciou }
    aoIniciar?(processo.processIdentifier)

    if let entradaPipe, let entrada {
        let escritor = entradaPipe.fileHandleForWriting
        try? escritor.write(contentsOf: entrada)
        try? escritor.close()
    }

    let leitor = saida.fileHandleForReading
    let leitura = Task { await lerTudo(leitor) }

    let fim = await withTaskGroup(of: Corrida.self) { grupo in
        grupo.addTask {
            for await status in terminou.stream { return .terminou(status) }
            return .cancelado
        }
        grupo.addTask {
            do { try await Task.sleep(for: prazo) } catch { return .cancelado }
            return .prazo
        }
        let primeiro = await grupo.next() ?? .cancelado
        grupo.cancelAll()
        return primeiro
    }

    switch fim {
    case .prazo, .cancelado:
        if caixa.processo.isRunning { caixa.processo.terminate() }
        return .semResposta
    case .terminou(let status):
        return .terminou(status: status, saida: await leitura.value)
    }
}
