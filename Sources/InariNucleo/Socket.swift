import Foundation
import Synchronization

// Fio: o cliente escreve uma linha JSON do `Envelope` terminada em `\n`. O servidor, ao decodificar,
// responde na hora a linha `{"recebido":true}` (confirmação de recebimento) e, quando houver decisão,
// uma linha JSON da `Decisao`, e fecha. Uma conexão por envelope.

/// Maior linha aceita no fio; acima disso a conexão fecha sem resposta.
let limiteDaLinha = 4 * 1024 * 1024
/// `sun_path` tem 104 bytes, um deles para o zero final.
let limiteDoCaminho = 103
/// Linha de confirmação de recebimento.
let linhaDeConfirmacao = Data("{\"recebido\":true}\n".utf8)

struct Confirmacao: Codable, Equatable {
    var recebido: Bool
}

public enum ErroDeSocket: Error, Equatable {
    case caminhoLongoDemais(bytes: Int)
    case jaIniciado
    /// Outro servidor já atende neste caminho.
    case emUso
    case sistema(funcao: String, codigo: Int32)
}

public final class ServidorDeSocket: Sendable {
    private let caminho: URL
    private let aoReceber: @Sendable (Envelope) async -> Decisao
    private let aoCair: @Sendable (UUID) async -> Void
    /// Fila serial de todos os eventos de socket; o estado de cada `Conexao` só é tocado nela.
    private let fila = DispatchQueue(label: "dev.ichikawa.inari.socket")
    private let estado = Mutex(Estado())

    private struct Estado {
        var aceite: (any DispatchSourceRead)?
        /// `st_dev`/`st_ino` do arquivo criado no `bind`: `parar()` só apaga se ainda for o mesmo.
        var identidade: Identidade?
        var conexoes: [ObjectIdentifier: Conexao] = [:]
        /// Fila de entrega ao `aoReceber`, na ordem em que a fila do socket aceitou os envelopes (A2-3).
        var entrega: AsyncStream<Entrega>.Continuation?
        var consumidor: Task<Void, Never>?
    }

    fileprivate struct Entrega: Sendable {
        let envelope: Envelope
        let conexao: Conexao
    }

    public init(
        caminho: URL,
        aoReceber: @Sendable @escaping (Envelope) async -> Decisao,
        aoCair: @Sendable @escaping (UUID) async -> Void
    ) {
        self.caminho = caminho
        self.aoReceber = aoReceber
        self.aoCair = aoCair
    }

    deinit { parar() }

    /// Cria a pasta pai se faltar (0700), recusa se outro servidor atende no caminho (`.emUso`),
    /// remove socket velho, `bind`, `chmod 0600`, `listen`.
    public func iniciar() throws {
        let caminhoBruto = caminho.path
        guard var endereco = enderecoUnix(caminhoBruto) else {
            throw ErroDeSocket.caminhoLongoDemais(bytes: caminhoBruto.utf8.count)
        }
        guard estado.withLock({ $0.aceite == nil }) else { throw ErroDeSocket.jaIniciado }

        let pasta = caminho.deletingLastPathComponent()
        if !FileManager.default.fileExists(atPath: pasta.path) {
            try FileManager.default.createDirectory(
                at: pasta, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        }
        if let fd = conectar(&endereco, prazoEmMs: 100) {
            close(fd)
            throw ErroDeSocket.emUso
        }
        unlink(caminhoBruto)

        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw ErroDeSocket.sistema(funcao: "socket", codigo: errno) }
        var ligado = false
        func falhou(_ funcao: String) -> ErroDeSocket {
            let codigo = errno
            close(fd)
            if ligado { unlink(caminhoBruto) }
            return .sistema(funcao: funcao, codigo: codigo)
        }
        let ligou = withUnsafePointer(to: &endereco) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard ligou == 0 else { throw falhou("bind") }
        ligado = true
        guard let identidade = Identidade(caminhoBruto) else { throw falhou("stat") }
        guard chmod(caminhoBruto, 0o600) == 0 else { throw falhou("chmod") }
        guard listen(fd, 16) == 0 else { throw falhou("listen") }
        guard tornarNaoBloqueante(fd) else { throw falhou("fcntl") }

        let fonte = DispatchSource.makeReadSource(fileDescriptor: fd, queue: fila)
        fonte.setEventHandler { [weak self, weak fonte] in
            guard let self, let fonte else { return }
            self.aceitar(fd, fonte)
        }
        fonte.setCancelHandler { close(fd) }
        let (fluxo, entrega) = AsyncStream.makeStream(of: Entrega.self)
        let registrou = estado.withLock { s -> Bool in
            guard s.aceite == nil else { return false }
            s.aceite = fonte
            s.identidade = identidade
            s.entrega = entrega
            s.consumidor = Self.consumir(fluxo, aoReceber: aoReceber, fila: fila)
            return true
        }
        // Fonte inativa não pode ser liberada: ativa sempre; se não registrou, cancela (fecha o fd).
        fonte.resume()
        guard registrou else {
            fonte.cancel()
            if Identidade(caminhoBruto) == identidade { unlink(caminhoBruto) }
            throw ErroDeSocket.jaIniciado
        }
    }

    /// Fecha a escuta e todas as conexões abertas (o cliente esperando vê EOF) e remove o arquivo do
    /// socket, se ainda for o criado por este servidor.
    public func parar() {
        let (aceite, identidade, conexoes, entrega, consumidor) = estado.withLock { s in
            let r = (s.aceite, s.identidade, Array(s.conexoes.values), s.entrega, s.consumidor)
            s.aceite = nil
            s.identidade = nil
            s.conexoes = [:]
            s.entrega = nil
            s.consumidor = nil
            return r
        }
        guard let aceite else { return }
        entrega?.finish()
        consumidor?.cancel()
        aceite.cancel()
        for conexao in conexoes { conexao.fonte.cancel() }
        if let identidade, Identidade(caminho.path) == identidade { unlink(caminho.path) }
    }

    // MARK: - Na fila

    private func aceitar(_ escuta: Int32, _ fonteDeAceite: any DispatchSourceRead) {
        while true {
            let fd = accept(escuta, nil, nil)
            if fd < 0 {
                switch errno {
                case EINTR, ECONNABORTED:
                    continue
                case EMFILE, ENFILE:
                    // Sem descritores: pausa a escuta um pouco em vez de girar a CPU.
                    fonteDeAceite.suspend()
                    fila.asyncAfter(deadline: .now() + .milliseconds(100)) { fonteDeAceite.resume() }
                    return
                default:
                    return  // EAGAIN ou erro: espera o próximo evento
                }
            }
            guard tornarNaoBloqueante(fd) else {
                close(fd)
                continue
            }
            desligarSigpipe(fd)
            let conexao = Conexao(fd: fd, fonte: DispatchSource.makeReadSource(fileDescriptor: fd, queue: fila))
            let chave = ObjectIdentifier(conexao)
            // Handlers com referência fraca: a fonte não segura a conexão que a segura (sem ciclo).
            conexao.fonte.setEventHandler { [weak self, weak conexao] in
                guard let self, let conexao else { return }
                self.ler(conexao)
            }
            conexao.fonte.setCancelHandler { [weak self, weak conexao] in
                conexao?.encerrada = true
                close(fd)
                self?.estado.withLock { _ = $0.conexoes.removeValue(forKey: chave) }
            }
            let ativo = estado.withLock { s -> Bool in
                guard s.aceite != nil else { return false }
                s.conexoes[chave] = conexao
                return true
            }
            conexao.fonte.resume()
            guard ativo else {
                conexao.fonte.cancel()
                return
            }
        }
    }

    private func ler(_ conexao: Conexao) {
        guard !conexao.encerrada else { return }
        var pedaco = [UInt8](repeating: 0, count: 64 * 1024)
        while true {
            let n = pedaco.withUnsafeMutableBytes { read(conexao.fd, $0.baseAddress, $0.count) }
            if n > 0 {
                guard conexao.envelope == nil else { continue }  // já em espera: descarta
                conexao.buffer.append(contentsOf: pedaco[0..<n])
                if let fim = conexao.buffer.firstIndex(of: UInt8(ascii: "\n")) {
                    let linha = conexao.buffer[conexao.buffer.startIndex..<fim]
                    conexao.buffer = Data()
                    receber(Data(linha), conexao)
                    if conexao.encerrada { return }
                } else if conexao.buffer.count > limiteDaLinha {
                    Self.encerrar(conexao)
                    return
                }
                continue
            }
            if n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK) { return }
            if n < 0 && errno == EINTR { continue }
            // EOF ou erro: o cliente caiu. Só avisa quem espera resposta (um `Stop` que cai não some).
            if let envelope = conexao.envelope, envelope.evento.esperaResposta, !conexao.respondida {
                let aoCair = self.aoCair
                Task { await aoCair(envelope.id) }
            }
            Self.encerrar(conexao)
            return
        }
    }

    private func receber(_ linha: Data, _ conexao: Conexao) {
        guard let envelope = try? JSONDecoder().decode(Envelope.self, from: linha),
              escreverTudo(conexao.fd, linhaDeConfirmacao, ate: .now + .seconds(1))
        else {
            Self.encerrar(conexao)
            return
        }
        conexao.envelope = envelope
        estado.withLock { _ = $0.entrega?.yield(Entrega(envelope: envelope, conexao: conexao)) }
    }

    /// Entrega em ordem: o evento sem espera (`PreToolUse`, `PostToolUse`, `Stop`…) só passa ao próximo depois
    /// de o `aoReceber` dele voltar, então um aviso atrasado não aparece depois do evento que o encerra (A2-3).
    /// O que espera decisão humana segue numa tarefa própria: a fila não pode parar até 120 s por ele, e o hook
    /// segura a sessão até a decisão, então o próximo evento da mesma sessão não chega antes.
    private static func consumir(
        _ fluxo: AsyncStream<Entrega>, aoReceber: @escaping @Sendable (Envelope) async -> Decisao, fila: DispatchQueue
    ) -> Task<Void, Never> {
        Task {
            for await entrega in fluxo {
                let (envelope, conexao) = (entrega.envelope, entrega.conexao)
                if envelope.evento.esperaResposta {
                    Task {
                        let decisao = await aoReceber(envelope)
                        fila.async { ServidorDeSocket.responder(decisao, conexao) }
                    }
                } else {
                    let decisao = await aoReceber(envelope)
                    fila.async { ServidorDeSocket.responder(decisao, conexao) }
                }
            }
        }
    }

    private static func responder(_ decisao: Decisao, _ conexao: Conexao) {
        guard !conexao.encerrada else { return }
        conexao.respondida = true
        if var dados = try? JSONEncoder().encode(decisao) {
            dados.append(UInt8(ascii: "\n"))
            _ = escreverTudo(conexao.fd, dados, ate: .now + .seconds(1))  // falha na escrita: ignora
        }
        encerrar(conexao)
    }

    private static func encerrar(_ conexao: Conexao) {
        conexao.encerrada = true
        conexao.fonte.cancel()
    }

}

/// Uma conexão aceita. Estado mutável só tocado na fila do servidor.
private final class Conexao: @unchecked Sendable {
    let fd: Int32
    let fonte: any DispatchSourceRead
    var buffer = Data()
    var envelope: Envelope?
    var respondida = false
    var encerrada = false

    init(fd: Int32, fonte: any DispatchSourceRead) {
        self.fd = fd
        self.fonte = fonte
    }
}

/// Identidade do arquivo no disco (`st_dev`, `st_ino`).
struct Identidade: Equatable {
    var dispositivo: dev_t
    var inode: ino_t

    init?(_ caminho: String) {
        var info = stat()
        guard lstat(caminho, &info) == 0 else { return nil }
        dispositivo = info.st_dev
        inode = info.st_ino
    }
}

public enum ClienteDeSocket {
    /// Envia o envelope e espera a decisão. Nunca lança: qualquer falha é `.semDecisao`.
    /// - `conectarEm`: prazo do `connect`.
    /// - `confirmarEm`: prazo da confirmação de recebimento depois de enviar; sem ela, desiste.
    /// - `esperarAte`: prazo final de tudo, contado do início da chamada.
    public static func enviar(
        _ envelope: Envelope,
        caminho: URL,
        conectarEm: Duration = .milliseconds(100),
        confirmarEm: Duration = .milliseconds(300),
        esperarAte: Duration = .seconds(120)
    ) -> Decisao {
        let relogio = ContinuousClock()
        let prazoFinal = relogio.now + esperarAte
        guard var endereco = enderecoUnix(caminho.path),
              var dados = try? JSONEncoder().encode(envelope)
        else { return .semDecisao }
        dados.append(UInt8(ascii: "\n"))

        let prazoDeConexao = min(relogio.now + conectarEm, prazoFinal)
        guard let fd = conectar(&endereco, prazoEmMs: restante(ate: prazoDeConexao)) else { return .semDecisao }
        defer { close(fd) }

        guard escreverTudo(fd, dados, ate: prazoFinal) else { return .semDecisao }

        var leitor = LeitorDeLinhas(fd: fd)
        guard let confirmacao = leitor.proxima(ate: min(relogio.now + confirmarEm, prazoFinal)),
              (try? JSONDecoder().decode(Confirmacao.self, from: confirmacao)) == Confirmacao(recebido: true),
              let linha = leitor.proxima(ate: prazoFinal)
        else { return .semDecisao }
        return (try? JSONDecoder().decode(Decisao.self, from: linha)) ?? .semDecisao
    }
}

// MARK: - Auxiliares POSIX

/// Lê linhas de um descritor não bloqueante, esperando com `poll` até o prazo de cada linha.
struct LeitorDeLinhas {
    let fd: Int32
    var buffer = Data()

    mutating func proxima(ate prazo: ContinuousClock.Instant) -> Data? {
        var pedaco = [UInt8](repeating: 0, count: 16 * 1024)
        while true {
            if let fim = buffer.firstIndex(of: UInt8(ascii: "\n")) {
                let linha = Data(buffer[buffer.startIndex..<fim])
                buffer = Data(buffer[buffer.index(after: fim)...])
                return linha
            }
            guard buffer.count <= limiteDaLinha else { return nil }
            let n = pedaco.withUnsafeMutableBytes { read(fd, $0.baseAddress, $0.count) }
            if n > 0 {
                buffer.append(contentsOf: pedaco[0..<n])
            } else if n < 0 && errno == EINTR {
                continue
            } else if n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK) {
                guard esperar(fd, POLLIN, prazoEmMs: restante(ate: prazo)) else { return nil }
            } else {
                return nil  // EOF ou erro
            }
        }
    }
}

func enderecoUnix(_ caminho: String) -> sockaddr_un? {
    let bytes = Array(caminho.utf8)
    guard !bytes.isEmpty, bytes.count <= limiteDoCaminho else { return nil }
    var endereco = sockaddr_un()
    endereco.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
    endereco.sun_family = sa_family_t(AF_UNIX)
    withUnsafeMutableBytes(of: &endereco.sun_path) { $0.copyBytes(from: bytes) }
    return endereco
}

/// Socket não bloqueante conectado, sem `SIGPIPE`; `nil` em falha ou prazo vencido.
func conectar(_ endereco: inout sockaddr_un, prazoEmMs: Int32) -> Int32? {
    let fd = socket(AF_UNIX, SOCK_STREAM, 0)
    guard fd >= 0 else { return nil }
    desligarSigpipe(fd)
    guard tornarNaoBloqueante(fd) else {
        close(fd)
        return nil
    }
    let r = withUnsafePointer(to: &endereco) {
        $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
            connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
        }
    }
    if r != 0 {
        var erro: Int32 = 0
        var tamanho = socklen_t(MemoryLayout<Int32>.size)
        guard errno == EINPROGRESS || errno == EAGAIN,
              esperar(fd, POLLOUT, prazoEmMs: prazoEmMs),
              getsockopt(fd, SOL_SOCKET, SO_ERROR, &erro, &tamanho) == 0, erro == 0
        else {
            close(fd)
            return nil
        }
    }
    return fd
}

func tornarNaoBloqueante(_ fd: Int32) -> Bool {
    let flags = fcntl(fd, F_GETFL)
    return flags >= 0 && fcntl(fd, F_SETFL, flags | O_NONBLOCK) == 0
}

func desligarSigpipe(_ fd: Int32) {
    var um: Int32 = 1
    setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &um, socklen_t(MemoryLayout<Int32>.size))
}

/// Espera evento no descritor (pronto, EOF ou erro: quem chama descobre no `read`/`write`);
/// `false` só quando o prazo vence ou o `poll` falha.
func esperar(_ fd: Int32, _ eventos: Int32, prazoEmMs: Int32) -> Bool {
    guard prazoEmMs > 0 else { return false }
    var p = pollfd(fd: fd, events: Int16(eventos), revents: 0)
    while true {
        let r = poll(&p, 1, prazoEmMs)
        if r < 0 && errno == EINTR { continue }
        return r > 0
    }
}

/// Escreve tudo num descritor não bloqueante; `false` se falhar ou o prazo vencer.
func escreverTudo(_ fd: Int32, _ dados: Data, ate prazo: ContinuousClock.Instant) -> Bool {
    dados.withUnsafeBytes { bruto in
        var feito = 0
        while feito < bruto.count {
            let n = write(fd, bruto.baseAddress! + feito, bruto.count - feito)
            if n > 0 {
                feito += n
            } else if n < 0 && errno == EINTR {
                continue
            } else if n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK) {
                guard esperar(fd, POLLOUT, prazoEmMs: restante(ate: prazo)) else { return false }
            } else {
                return false
            }
        }
        return true
    }
}

/// Milissegundos que faltam até o prazo (arredondado para cima; 0 se já venceu).
func restante(ate prazo: ContinuousClock.Instant) -> Int32 {
    let falta = prazo - ContinuousClock().now
    guard falta > .zero else { return 0 }
    let (s, atto) = falta.components
    let ms = s * 1000 + (atto + 999_999_999_999_999) / 1_000_000_000_000_000
    return Int32(clamping: ms)
}
