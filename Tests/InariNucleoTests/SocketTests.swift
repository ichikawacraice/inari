import Foundation
import Testing
@testable import InariNucleo

@Suite(.timeLimit(.minutes(1))) struct SocketTests {
    /// `/tmp` curto: a pasta temporária do macOS (`/var/folders/...`) pode passar de 103 bytes.
    func caminhoCurto() -> URL {
        let letras = "abcdefghijklmnopqrstuvwxyz0123456789"
        let sufixo = String((0..<6).map { _ in letras.randomElement()! })
        return URL(fileURLWithPath: "/tmp/inari-\(sufixo).sock")
    }

    func envelope(_ nome: String = "PermissionRequest") -> Envelope {
        Envelope(
            id: UUID(),
            evento: EventoDeHook(
                nome: nome, sessao: "s1", pasta: "/tmp",
                ferramenta: "Bash", entrada: .objeto(["command": .texto("ls -la")])
            ),
            sessaoDoApp: "local_abc"
        )
    }

    /// Chama o cliente (bloqueante) fora do pool cooperativo.
    func enviar(_ e: Envelope, caminho: URL, esperarAte: Duration = .seconds(120)) async -> Decisao {
        await withCheckedContinuation { c in
            DispatchQueue.global().async {
                c.resume(returning: ClienteDeSocket.enviar(e, caminho: caminho, esperarAte: esperarAte))
            }
        }
    }

    /// Primeiro valor do fluxo, ou `nil` se o prazo vencer (o prazo só protege contra travar o teste).
    func primeiro<T: Sendable>(_ fluxo: AsyncStream<T>, prazo: Duration = .seconds(5)) async -> T? {
        await withTaskGroup(of: T?.self) { grupo in
            grupo.addTask { for await v in fluxo { return v }; return nil }
            grupo.addTask { try? await Task.sleep(for: prazo); return nil }
            let r = await grupo.next() ?? nil
            grupo.cancelAll()
            return r
        }
    }

    func comEndereco(_ caminho: URL, _ corpo: (UnsafePointer<sockaddr>, socklen_t) -> Int32) -> Int32 {
        var endereco = sockaddr_un()
        endereco.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutableBytes(of: &endereco.sun_path) { $0.copyBytes(from: Array(caminho.path.utf8)) }
        return withUnsafePointer(to: &endereco) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                corpo($0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
    }

    /// Socket cru que escuta e nunca lê nada (o kernel completa o `connect`).
    func escutaMuda(_ caminho: URL) -> Int32 {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        unlink(caminho.path)
        _ = comEndereco(caminho) { bind(fd, $0, $1) }
        listen(fd, 4)
        return fd
    }

    @Test func idaEVolta() async throws {
        let caminho = caminhoCurto()
        let (recebidos, recebido) = AsyncStream.makeStream(of: Envelope.self)
        let servidor = ServidorDeSocket(
            caminho: caminho,
            aoReceber: { e in recebido.yield(e); return .permitir },
            aoCair: { _ in }
        )
        try servidor.iniciar()
        defer { servidor.parar() }

        let e = envelope()
        #expect(await enviar(e, caminho: caminho) == .permitir)
        #expect(await primeiro(recebidos) == e)
    }

    @Test func socketCriadoComPermissao0600() throws {
        let caminho = caminhoCurto()
        let servidor = ServidorDeSocket(caminho: caminho, aoReceber: { _ in .permitir }, aoCair: { _ in })
        try servidor.iniciar()
        defer { servidor.parar() }
        let atributos = try FileManager.default.attributesOfItem(atPath: caminho.path)
        #expect((atributos[.posixPermissions] as? NSNumber)?.intValue == 0o600)
    }

    @Test func pararRemoveOSocket() throws {
        let caminho = caminhoCurto()
        let servidor = ServidorDeSocket(caminho: caminho, aoReceber: { _ in .permitir }, aoCair: { _ in })
        try servidor.iniciar()
        servidor.parar()
        #expect(!FileManager.default.fileExists(atPath: caminho.path))
    }

    @Test func semServidorVoltaRapido() async {
        let relogio = ContinuousClock()
        let inicio = relogio.now
        let d = await enviar(envelope(), caminho: caminhoCurto())
        #expect(d == .semDecisao)
        #expect(relogio.now - inicio < .milliseconds(200))
    }

    @Test func servidorMudoExpira() async throws {
        let caminho = caminhoCurto()
        let (liberar, liberacao) = AsyncStream.makeStream(of: Void.self)
        let servidor = ServidorDeSocket(
            caminho: caminho,
            aoReceber: { _ in for await _ in liberar {}; return .semDecisao },
            aoCair: { _ in }
        )
        try servidor.iniciar()
        defer { servidor.parar(); liberacao.finish() }

        let relogio = ContinuousClock()
        let inicio = relogio.now
        #expect(await enviar(envelope(), caminho: caminho, esperarAte: .milliseconds(100)) == .semDecisao)
        #expect(relogio.now - inicio < .seconds(1))
    }

    /// Foco de revisão 1: o app fecha com o hook esperando.
    @Test func servidorCaiDuranteAEspera() async throws {
        let caminho = caminhoCurto()
        let (recebidos, recebido) = AsyncStream.makeStream(of: UUID.self)
        let (liberar, liberacao) = AsyncStream.makeStream(of: Void.self)
        let servidor = ServidorDeSocket(
            caminho: caminho,
            aoReceber: { e in recebido.yield(e.id); for await _ in liberar {}; return .permitir },
            aoCair: { _ in }
        )
        try servidor.iniciar()
        defer { liberacao.finish() }

        let cliente = Task { await enviar(envelope(), caminho: caminho) }
        #expect(await primeiro(recebidos) != nil)

        let relogio = ContinuousClock()
        let inicio = relogio.now
        servidor.parar()
        #expect(await cliente.value == .semDecisao)
        #expect(relogio.now - inicio < .seconds(1))
    }

    @Test func clienteCaiAvisaOServidor() async throws {
        let caminho = caminhoCurto()
        let (caidos, caiu) = AsyncStream.makeStream(of: UUID.self)
        let (liberar, liberacao) = AsyncStream.makeStream(of: Void.self)
        let servidor = ServidorDeSocket(
            caminho: caminho,
            aoReceber: { _ in for await _ in liberar {}; return .semDecisao },
            aoCair: { id in caiu.yield(id) }
        )
        try servidor.iniciar()
        defer { servidor.parar(); liberacao.finish() }

        let e = envelope()
        let relogio = ContinuousClock()
        let inicio = relogio.now
        #expect(await enviar(e, caminho: caminho, esperarAte: .milliseconds(100)) == .semDecisao)
        #expect(await primeiro(caidos) == e.id)
        #expect(relogio.now - inicio < .seconds(1))
    }

    @Test func jsonInvalidoFechaSemResposta() async throws {
        let caminho = caminhoCurto()
        let servidor = ServidorDeSocket(caminho: caminho, aoReceber: { _ in .permitir }, aoCair: { _ in })
        try servidor.iniciar()
        defer { servidor.parar() }

        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        defer { close(fd) }
        #expect(comEndereco(caminho) { connect(fd, $0, $1) } == 0)
        var tempo = timeval(tv_sec: 2, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tempo, socklen_t(MemoryLayout<timeval>.size))
        _ = Array("nao e json\n".utf8).withUnsafeBytes { write(fd, $0.baseAddress, $0.count) }
        var byte: UInt8 = 0
        #expect(read(fd, &byte, 1) == 0)
    }

    @Test func caminhoLongoDemais() async {
        let caminho = URL(fileURLWithPath: "/tmp/" + String(repeating: "a", count: 115))
        #expect(caminho.path.utf8.count == 120)
        let servidor = ServidorDeSocket(caminho: caminho, aoReceber: { _ in .permitir }, aoCair: { _ in })
        #expect(throws: ErroDeSocket.caminhoLongoDemais(bytes: 120)) { try servidor.iniciar() }
        #expect(await enviar(envelope(), caminho: caminho) == .semDecisao)
    }

    @Test func segundaInstanciaRecebeEmUso() throws {
        let caminho = caminhoCurto()
        let a = ServidorDeSocket(caminho: caminho, aoReceber: { _ in .permitir }, aoCair: { _ in })
        try a.iniciar()
        defer { a.parar() }
        let b = ServidorDeSocket(caminho: caminho, aoReceber: { _ in .permitir }, aoCair: { _ in })
        #expect(throws: ErroDeSocket.emUso) { try b.iniciar() }
        #expect(FileManager.default.fileExists(atPath: caminho.path))
    }

    @Test func pararNaoApagaSocketDeOutro() throws {
        let caminho = caminhoCurto()
        let a = ServidorDeSocket(caminho: caminho, aoReceber: { _ in .permitir }, aoCair: { _ in })
        try a.iniciar()
        let outro = escutaMuda(caminho)  // troca o arquivo por outro socket
        defer { close(outro); unlink(caminho.path) }
        a.parar()
        #expect(FileManager.default.fileExists(atPath: caminho.path))
    }

    /// Socket que aceita e não lê: sem confirmação de recebimento, o cliente desiste rápido.
    @Test func servidorQueNaoLeVoltaRapido() async {
        let caminho = caminhoCurto()
        let fd = escutaMuda(caminho)
        defer { close(fd); unlink(caminho.path) }
        let relogio = ContinuousClock()
        let inicio = relogio.now
        #expect(await enviar(envelope(), caminho: caminho, esperarAte: .seconds(120)) == .semDecisao)
        #expect(relogio.now - inicio < .seconds(1))
    }

    /// A2-3: cada envelope virava uma `Task` solta, e um `PostToolUse` podia entrar no coordenador antes do
    /// `PreToolUse` da mesma chamada. Os eventos sem espera entram na ordem em que o socket os aceitou.
    @Test func eventosSemEsperaEntramNaOrdemDeChegada() async throws {
        let caminho = caminhoCurto()
        let (entrou, avisarEntrou) = AsyncStream.makeStream(of: String.self)
        let (liberar, liberacao) = AsyncStream.makeStream(of: Void.self)
        let (concluidos, concluiu) = AsyncStream.makeStream(of: String.self)
        let servidor = ServidorDeSocket(
            caminho: caminho,
            aoReceber: { e in
                avisarEntrou.yield(e.evento.nome)
                if e.evento.nome == "PreToolUse" { for await _ in liberar {} }
                concluiu.yield(e.evento.nome)
                return .semDecisao
            },
            aoCair: { _ in }
        )
        try servidor.iniciar()
        defer { servidor.parar(); liberacao.finish() }

        _ = await enviar(envelope("PreToolUse"), caminho: caminho, esperarAte: .milliseconds(50))
        #expect(await primeiro(entrou) == "PreToolUse")
        // O cliente do `PostToolUse` só volta depois da confirmação de recebimento: o servidor já o aceitou.
        _ = await enviar(envelope("PostToolUse"), caminho: caminho, esperarAte: .milliseconds(200))
        liberacao.finish()
        var ordem: [String] = []
        for await nome in concluidos {
            ordem.append(nome)
            if ordem.count == 2 { break }
        }
        #expect(ordem == ["PreToolUse", "PostToolUse"])
    }

    /// A1-05 (via A2-3): o `Stop` atrasado do turno 1 entra antes do `PermissionRequest` do turno 2, e o pedido
    /// continua decidível (a fila não espera a decisão dele).
    @Test func pedidoDepoisDeStopAtrasadoEntraDepoisEContinuaDecidivel() async throws {
        let caminho = caminhoCurto()
        let (entrou, avisarEntrou) = AsyncStream.makeStream(of: String.self)
        let (liberar, liberacao) = AsyncStream.makeStream(of: Void.self)
        let servidor = ServidorDeSocket(
            caminho: caminho,
            aoReceber: { e in
                avisarEntrou.yield(e.evento.nome)
                if e.evento.nome == "Stop" {
                    for await _ in liberar {}
                    avisarEntrou.yield("Stop-fim")
                }
                return e.evento.esperaResposta ? .permitir : .semDecisao
            },
            aoCair: { _ in }
        )
        try servidor.iniciar()
        defer { servidor.parar(); liberacao.finish() }

        _ = await enviar(envelope("Stop"), caminho: caminho, esperarAte: .milliseconds(50))
        var ordem: [String] = []
        for await nome in entrou { ordem.append(nome); break }
        let pedido = Task { await enviar(envelope(), caminho: caminho) }
        // Dá tempo de o pedido ser aceito com o `Stop` ainda preso: sem a fila em ordem, ele entraria agora.
        try await Task.sleep(for: .milliseconds(200))
        liberacao.finish()
        for await nome in entrou {
            ordem.append(nome)
            if ordem.count == 3 { break }
        }
        #expect(ordem == ["Stop", "Stop-fim", "PermissionRequest"])
        #expect(await pedido.value == .permitir)
    }

    /// `aoCair` só para quem espera resposta; um `Stop` que cai não apaga o cartão.
    @Test func semAoCairParaQuemNaoEspera() async throws {
        let caminho = caminhoCurto()
        let (caidos, caiu) = AsyncStream.makeStream(of: UUID.self)
        let (liberar, liberacao) = AsyncStream.makeStream(of: Void.self)
        let servidor = ServidorDeSocket(
            caminho: caminho,
            aoReceber: { _ in for await _ in liberar {}; return .semDecisao },
            aoCair: { id in caiu.yield(id) }
        )
        try servidor.iniciar()
        defer { servidor.parar(); liberacao.finish() }

        #expect(await enviar(envelope("Stop"), caminho: caminho, esperarAte: .milliseconds(100)) == .semDecisao)
        let pedido = envelope()
        #expect(await enviar(pedido, caminho: caminho, esperarAte: .milliseconds(100)) == .semDecisao)
        #expect(await primeiro(caidos) == pedido.id)
    }
}
