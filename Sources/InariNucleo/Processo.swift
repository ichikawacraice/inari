import Foundation
import Synchronization

/// Como terminou um executável rodado por `executarComPrazo`. `saida` é o stdout inteiro: quem recebe zera.
enum FimDoProcesso {
    case terminou(status: Int32, saida: Data)
    case naoIniciou
    case semResposta
}

/// Quanto o processo tem para sair depois do `terminate()` antes do `SIGKILL`.
private let esperaAteMatar: Duration = .seconds(2)

/// `Process` não é `Sendable`; a caixa só leva o processo já lançado para o `SIGKILL` adiado.
private final class CaixaDoProcesso: @unchecked Sendable {
    let processo: Process
    init(_ processo: Process) { self.processo = processo }
}

private enum Corrida { case terminou(Int32), prazo, cancelado }

/// Junta o stdout por `readabilityHandler` (fora do pool cooperativo) e avisa no EOF. Diferente de
/// `readDataToEndOfFile`, pode ser largada no meio: um neto que segura o pipe não prende ninguém (A2-4).
private final class ColetorDeSaida: Sendable {
    private final class Acumulado: Sendable { let dados = Mutex(Data()) }
    private let acumulado = Acumulado()
    private let leitor: FileHandle
    let fim: AsyncStream<Void>
    private let avisarFim: AsyncStream<Void>.Continuation

    init(_ leitor: FileHandle) {
        self.leitor = leitor
        (fim, avisarFim) = AsyncStream.makeStream(of: Void.self)
        let acumulado = acumulado
        let avisarFim = avisarFim
        leitor.readabilityHandler = { handle in
            let pedaco = handle.availableData
            if pedaco.isEmpty {
                handle.readabilityHandler = nil
                avisarFim.finish()
            } else {
                acumulado.dados.withLock { $0.append(pedaco) }
            }
        }
    }

    /// Entrega a posse do que chegou: o coletor fica vazio, e quem recebe zera sem cópia sobrando (senha do cofre).
    func tomarLido() -> Data {
        acumulado.dados.withLock { dados in
            let lido = dados
            dados = Data()
            return lido
        }
    }

    /// Para de ler, fecha a ponta de leitura (quem ainda escrever recebe `EPIPE`) e zera o que ninguém tomou.
    func largar() {
        leitor.readabilityHandler = nil
        try? leitor.close()
        acumulado.dados.withLock { $0.resetBytes(in: 0..<$0.count) }
        avisarFim.finish()
    }
}

/// Roda `executavel` sem shell, com stdin = `entrada` (ou vazio) e stderr descartado. O `prazo` vale para o
/// processo sair **e** para o stdout chegar ao fim; vencido ou com a tarefa cancelada, o processo recebe
/// `terminate()` e, se ainda viver 2 s depois, `SIGKILL`. O stdout é lido em paralelo: saída grande não trava.
func executarComPrazo(
    _ executavel: URL, _ argumentos: [String], entrada: Data? = nil, ambiente: [String: String]? = nil,
    prazo: Duration, aoIniciar: (@Sendable (Int32) -> Void)? = nil
) async -> FimDoProcesso {
    let processo = Process()
    let saida = Pipe()
    let entradaPipe = entrada.map { _ in Pipe() }
    processo.executableURL = executavel
    processo.arguments = argumentos
    if let ambiente { processo.environment = ambiente }
    processo.standardOutput = saida
    processo.standardError = FileHandle.nullDevice
    processo.standardInput = entradaPipe ?? FileHandle.nullDevice

    let terminou = AsyncStream<Int32>.makeStream()
    processo.terminationHandler = { p in
        terminou.continuation.yield(p.terminationStatus)
        terminou.continuation.finish()
    }
    let coletor = ColetorDeSaida(saida.fileHandleForReading)
    do { try processo.run() } catch {
        coletor.largar()
        return .naoIniciou
    }
    let pid = processo.processIdentifier
    aoIniciar?(pid)

    if let entradaPipe, let entrada {
        let escritor = entradaPipe.fileHandleForWriting
        try? escritor.write(contentsOf: entrada)
        try? escritor.close()
    }

    let fim = await withTaskGroup(of: Corrida.self) { grupo in
        grupo.addTask {
            var status: Int32?
            for await s in terminou.stream { status = s }
            guard let status, !Task.isCancelled else { return .cancelado }
            for await _ in coletor.fim {}
            return Task.isCancelled ? .cancelado : .terminou(status)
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
    case .terminou(let status):
        let lido = coletor.tomarLido()
        coletor.largar()
        return .terminou(status: status, saida: lido)
    case .prazo, .cancelado:
        coletor.largar()
        encerrar(processo, pid: pid)
        return .semResposta
    }
}

/// `terminate()` já; `SIGKILL` se o processo ainda viver depois de `esperaAteMatar`.
private func encerrar(_ processo: Process, pid: Int32) {
    guard processo.isRunning else { return }
    processo.terminate()
    let caixa = CaixaDoProcesso(processo)
    Task.detached {
        try? await Task.sleep(for: esperaAteMatar)
        if caixa.processo.isRunning { kill(pid, SIGKILL) }
    }
}
