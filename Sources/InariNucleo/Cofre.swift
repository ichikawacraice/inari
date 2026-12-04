import CommonCrypto
import Foundation

/// Erros do cofre: só o código, nunca o valor (senha, chave ou token).
public enum ErroDoCofre: Error, Equatable {
    case naoDecifrou, negou, semResposta, semSecurity
}

/// Chave do app do Claude derivada da senha do Keychain (PBKDF2-HMAC-SHA1, "saltysalt", 1003 voltas, 16 bytes).
/// Só vive em memória, num buffer alocado à parte que `descartar()` e o `deinit` zeram com `memset_s`.
/// Cópias da struct compartilham a mesma caixa: descartar numa esvazia todas.
public struct ChaveDoApp: Sendable, CustomStringConvertible, CustomDebugStringConvertible {
    fileprivate final class Caixa: @unchecked Sendable {
        private let trava = NSLock()
        private var memoria: UnsafeMutablePointer<UInt8>?
        private var tamanho = 0

        init(_ origem: [UInt8]) {
            guard !origem.isEmpty else { return }
            let novo = UnsafeMutablePointer<UInt8>.allocate(capacity: origem.count)
            novo.initialize(from: origem, count: origem.count)
            memoria = novo
            tamanho = origem.count
        }

        deinit { liberar() }

        var quantidade: Int {
            trava.lock(); defer { trava.unlock() }
            return tamanho
        }

        func usar<R>(_ corpo: (UnsafeBufferPointer<UInt8>) -> R) -> R {
            trava.lock(); defer { trava.unlock() }
            return corpo(UnsafeBufferPointer(start: memoria, count: tamanho))
        }

        func descartar() {
            trava.lock(); defer { trava.unlock() }
            liberar()
        }

        /// Chamar com a trava (ou no `deinit`).
        private func liberar() {
            guard let memoria else { return }
            _ = memset_s(memoria, tamanho, 0, tamanho)
            memoria.deallocate()
            self.memoria = nil
            tamanho = 0
        }
    }

    fileprivate let caixa: Caixa

    public init(senha: String) {
        var saida = [UInt8](repeating: 0, count: 16)
        let sal = Array("saltysalt".utf8)
        var senhaBytes = Array(senha.utf8)
        let situacao = CCKeyDerivationPBKDF(
            CCPBKDFAlgorithm(kCCPBKDF2), senhaBytes.map { Int8(bitPattern: $0) }, senhaBytes.count,
            sal, sal.count, CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA1), 1003, &saida, saida.count)
        caixa = Caixa(situacao == Int32(kCCSuccess) ? saida : [])
        for i in saida.indices { saida[i] = 0 }
        for i in senhaBytes.indices { senhaBytes[i] = 0 }
    }

    /// Chave já derivada (a que o cofre guardou). Quem chama zera a própria cópia dos bytes.
    public init(bytes: [UInt8]) {
        caixa = Caixa(bytes)
    }

    public var vazia: Bool { caixa.quantidade == 0 }

    /// Os bytes da chave, só dentro de `corpo` (para o cofre gravar); vazio depois de `descartar()`.
    public func comBytes<R>(_ corpo: (UnsafeBufferPointer<UInt8>) -> R) -> R { caixa.usar(corpo) }

    public func descartar() { caixa.descartar() }

    func bytesParaTeste() -> [UInt8] { caixa.usar { Array($0) } }

    public var description: String { "ChaveDoApp(…)" }
    public var debugDescription: String { "ChaveDoApp(…)" }
}

extension ChaveDoApp: CustomReflectable {
    public var customMirror: Mirror { Mirror(self, children: []) }
}

/// Decifra um valor `v10…` em base64 (AES-128-CBC, IV de 16 espaços, PKCS7) para UTF-8.
/// O `CCCrypt` não confere o PKCS7, então o padding é tirado e conferido aqui.
public func decifrar(_ base64: String, com chave: ChaveDoApp) throws(ErroDoCofre) -> String {
    guard chave.caixa.quantidade == 16,
          let dados = Data(base64Encoded: base64),
          dados.count > 3,
          Array(dados.prefix(3)) == Array("v10".utf8)
    else { throw .naoDecifrou }
    let cifrado = Array(dados.dropFirst(3))
    guard !cifrado.isEmpty, cifrado.count % kCCBlockSizeAES128 == 0 else { throw .naoDecifrou }
    let iv = [UInt8](repeating: 0x20, count: 16)
    var saida = [UInt8](repeating: 0, count: cifrado.count + kCCBlockSizeAES128)
    var tamanho = 0
    let situacao = chave.caixa.usar { k in
        CCCrypt(
            CCOperation(kCCDecrypt), CCAlgorithm(kCCAlgorithmAES), CCOptions(0),
            k.baseAddress, k.count, iv, cifrado, cifrado.count, &saida, saida.count, &tamanho)
    }
    defer { for i in saida.indices { saida[i] = 0 } }
    guard situacao == Int32(kCCSuccess), tamanho == cifrado.count, let ultimo = saida[..<tamanho].last
    else { throw .naoDecifrou }
    let n = Int(ultimo)
    guard (1...kCCBlockSizeAES128).contains(n),
          saida[(tamanho - n)..<tamanho].allSatisfy({ $0 == ultimo }),
          let texto = String(bytes: saida[..<(tamanho - n)], encoding: .utf8)
    else { throw .naoDecifrou }
    return texto
}

/// O token de acesso da conta: entre as entradas `acct:<conta>|…` com `user:profile` ainda não vencidas,
/// o de maior `expiresAt` (milissegundos desde 1970); empate → o menor nome de chave.
/// Texto que não é JSON ou não é objeto → `.naoDecifrou` (a chave não abriu o login); sem token válido → `nil`.
public func tokenDaConta(_ cacheJSON: String, conta: String, agora: Date) throws(ErroDoCofre) -> String? {
    guard let dados = cacheJSON.data(using: .utf8),
          let cache = (try? JSONSerialization.jsonObject(with: dados)) as? [String: Any]
    else { throw .naoDecifrou }
    let agoraMs = agora.timeIntervalSince1970 * 1000
    var melhor: (expira: Double, nome: String, token: String)?
    for (nome, valor) in cache where nome.hasPrefix("acct:\(conta)|") {
        guard let entrada = valor as? [String: Any],
              let token = entrada["token"] as? String, !token.isEmpty,
              let expira = (entrada["expiresAt"] as? NSNumber).flatMap({ numero -> Double? in
                  CFGetTypeID(numero) == CFBooleanGetTypeID() ? nil : numero.doubleValue
              }),
              expira.isFinite, expira > agoraMs,
              temEscopo(nome, entrada)
        else { continue }
        if let atual = melhor, expira < atual.expira || (expira == atual.expira && nome >= atual.nome) { continue }
        melhor = (expira, nome, token)
    }
    return melhor?.token
}

private func temEscopo(_ chave: String, _ entrada: [String: Any]) -> Bool {
    if chave.contains("user:profile") { return true }
    return ["scopes", "scope"].contains { campo in
        switch entrada[campo] {
        case let lista as [Any]:
            return lista.contains { ($0 as? String) == "user:profile" }
        case let texto as String:
            return texto.split(whereSeparator: { $0.isWhitespace || $0 == "," }).contains("user:profile")
        default:
            return false
        }
    }
}

/// Onde a chave derivada fica guardada entre uma execução do Inari e a próxima (INA-F31).
public protocol CofreDaChave: Sendable {
    /// A chave guardada, ou `nil` se não há nenhuma (ou o cofre não deixou ler sem aviso).
    func ler() async -> ChaveDoApp?
    func guardar(_ chave: ChaveDoApp) async
    func apagar() async
}

public protocol FonteDaSenha: Sendable {
    func lerSenha() async throws(ErroDoCofre) -> String
}

/// Lê a senha do Keychain pelo `/usr/bin/security` (o aviso do macOS é do `security`). Sem shell, prazo de 60 s.
public struct SenhaPorSecurity: FonteDaSenha {
    let executavel: URL
    let argumentos: [String]
    let prazo: Duration
    var aoIniciar: (@Sendable (Int32) -> Void)?

    public init(
        executavel: URL = URL(fileURLWithPath: "/usr/bin/security"),
        argumentos: [String] = ["find-generic-password", "-w", "-s", "Claude Safe Storage"],
        prazo: Duration = .seconds(60)
    ) {
        self.executavel = executavel
        self.argumentos = argumentos
        self.prazo = prazo
    }

    private final class Caixa: @unchecked Sendable {
        let processo = Process()
    }

    private enum Fim { case terminou(Int32), prazo, cancelado }

    /// Lê o pipe até o fim, fora do pool cooperativo.
    private static func lerTudo(_ leitor: FileHandle) async -> Data {
        await withCheckedContinuation { continuacao in
            DispatchQueue.global().async {
                continuacao.resume(returning: leitor.readDataToEndOfFile())
            }
        }
    }

    public func lerSenha() async throws(ErroDoCofre) -> String {
        let caixa = Caixa()
        let processo = caixa.processo
        let saida = Pipe()
        processo.executableURL = executavel
        processo.arguments = argumentos
        processo.standardOutput = saida
        processo.standardError = FileHandle.nullDevice
        processo.standardInput = FileHandle.nullDevice

        let terminou = AsyncStream<Int32>.makeStream()
        processo.terminationHandler = { p in
            terminou.continuation.yield(p.terminationStatus)
            terminou.continuation.finish()
        }
        do { try processo.run() } catch { throw .semSecurity }
        aoIniciar?(processo.processIdentifier)

        // Lê em paralelo à espera: saída grande não pode travar o processo.
        let leitor = saida.fileHandleForReading
        let leitura = Task { await Self.lerTudo(leitor) }

        let prazo = self.prazo
        let fim = await withTaskGroup(of: Fim.self) { grupo in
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
            throw .semResposta
        case .terminou(let status):
            var dados = await leitura.value
            defer { dados.resetBytes(in: 0..<dados.count) }
            guard status == 0 else { throw .negou }
            guard var texto = String(data: dados, encoding: .utf8) else { throw .negou }
            if texto.hasSuffix("\n") { texto.removeLast() }
            return texto
        }
    }
}
