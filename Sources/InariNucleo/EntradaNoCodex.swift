import Foundation
import Synchronization

/// Primeiro `codex` executável: pastas do `path`, nvm (versão mais nova primeiro), Homebrew e afins.
public func acharCodex(casa: URL, path: String?) -> URL? {
    let fm = FileManager.default
    var candidatos: [String] = (path ?? "").split(separator: ":").map { "\($0)/codex" }
    let nvm = casa.appending(path: ".nvm/versions/node")
    let versoes = ((try? fm.contentsOfDirectory(atPath: nvm.path)) ?? [])
        .sorted { $0.localizedStandardCompare($1) == .orderedDescending }
    candidatos += versoes.map { nvm.appending(path: "\($0)/bin/codex").path }
    candidatos += [
        "/opt/homebrew/bin/codex", "/usr/local/bin/codex",
        casa.appending(path: ".local/bin/codex").path, casa.appending(path: ".bun/bin/codex").path,
    ]
    return candidatos.first { caminho in
        caminho.hasPrefix("/") && fm.isExecutableFile(atPath: caminho)
    }.map { URL(fileURLWithPath: $0) }
}

/// Linhas (aparadas) do `ps -axo comm=` cujo último componente do caminho é exatamente `codex`.
public func contarProcessosDoCodex(_ saidaDoPs: String) -> Int {
    saidaDoPs.split(whereSeparator: \.isNewline).count { linha in
        linha.trimmingCharacters(in: .whitespaces).split(separator: "/").last == "codex"
    }
}

/// Quantos processos `codex` estão abertos agora; qualquer falha conta 0.
public func processosDoCodexAbertos() async -> Int {
    let fim = await executarComPrazo(URL(fileURLWithPath: "/bin/ps"), ["-axo", "comm="], prazo: .seconds(5))
    guard case let .terminou(status, saida) = fim, status == 0 else { return 0 }
    return contarProcessosDoCodex(String(decoding: saida, as: UTF8.self))
}

public enum FaseDaEntradaNoCodex: Sendable, Equatable {
    case abrindo
    case esperando(prazo: Date, endereco: URL?)
}

/// Roda `codex login` numa casa temporária (`CODEX_HOME`) e guarda o login novo na loja.
/// Segredo: só o endereço de login vai para `fase`; a saída do `codex` e o `auth.json` nunca são impressos.
public struct EntradaNoCodex: Sendable {
    public static let prazo: Duration = .seconds(600)
    private static let inicioDoEndereco = "https://auth.openai.com/"

    let loja: LojaDoCodex
    let codex: URL
    let pastaTemporaria: URL

    public init(loja: LojaDoCodex, codex: URL, pastaTemporaria: URL) {
        self.loja = loja
        self.codex = codex
        self.pastaTemporaria = pastaTemporaria
    }

    /// Acumula a saída do processo só até achar o endereço (depois descarta tudo).
    private final class Leitor: Sendable {
        private let estado = Mutex<(texto: String, endereco: URL?)>(("", nil))

        func receber(_ dados: Data) {
            guard !dados.isEmpty else { return }
            estado.withLock { e in
                guard e.endereco == nil else { return }
                e.texto += String(decoding: dados, as: UTF8.self)
                e.endereco = Self.procurar(e.texto, completo: false)
                if e.endereco != nil { e.texto = "" } else if e.texto.count > 65_536 { e.texto = String(e.texto.suffix(4096)) }
            }
        }

        /// No fim, aceita o endereço mesmo sem quebra de linha depois dele.
        func fechar() -> URL? {
            estado.withLock { e in
                if e.endereco == nil { e.endereco = Self.procurar(e.texto, completo: true) }
                e.texto = ""
                return e.endereco
            }
        }

        var endereco: URL? { estado.withLock { $0.endereco } }

        private static func procurar(_ texto: String, completo: Bool) -> URL? {
            guard let inicio = texto.range(of: EntradaNoCodex.inicioDoEndereco) else { return nil }
            let resto = texto[inicio.lowerBound...]
            let fim = resto.firstIndex { $0.isWhitespace || $0.isNewline || $0.asciiValue.map { $0 < 0x20 } == true }
            if fim == nil && !completo { return nil }
            return URL(string: String(resto[..<(fim ?? resto.endIndex)]))
        }
    }

    public func entrar(
        prazo: Duration = Self.prazo, agora: Date = Date(),
        cancelado: @escaping @Sendable () -> Bool,
        fase: @escaping @Sendable (FaseDaEntradaNoCodex) -> Void
    ) async throws(ErroDoCodex) -> (id: String, jaExistia: Bool) {
        let casaTemporaria = pastaTemporaria.appending(path: "login-\(UUID().uuidString)", directoryHint: .isDirectory)
        criarPastaPrivada(casaTemporaria)
        defer { try? FileManager.default.removeItem(at: casaTemporaria) }

        let limite = agora.addingTimeInterval(Double(prazo.components.seconds))
        let minutos = Int(prazo.components.seconds / 60)

        let processo = Process()
        let saida = Pipe(), erro = Pipe()
        processo.executableURL = codex
        processo.arguments = ["login"]
        processo.environment = [
            "HOME": FileManager.default.homeDirectoryForCurrentUser.path,
            "PATH": "\(codex.deletingLastPathComponent().path):/usr/bin:/bin:/usr/sbin:/sbin",
            "CODEX_HOME": casaTemporaria.path,
        ]
        processo.standardInput = FileHandle.nullDevice
        processo.standardOutput = saida
        processo.standardError = erro

        fase(.abrindo)
        let leitor = Leitor()
        var ultimoEndereco: URL?
        for pipe in [saida, erro] {
            pipe.fileHandleForReading.readabilityHandler = { h in
                let dados = h.availableData
                if dados.isEmpty { h.readabilityHandler = nil } else { leitor.receber(dados) }
            }
        }
        func desligar() {
            saida.fileHandleForReading.readabilityHandler = nil
            erro.fileHandleForReading.readabilityHandler = nil
        }
        do { try processo.run() } catch {
            desligar()
            throw .semCodex
        }
        fase(.esperando(prazo: limite, endereco: nil))

        var desfecho: ErroDoCodex?
        while processo.isRunning {
            if cancelado() { desfecho = .cancelado; break }
            if Date() >= limite { desfecho = .prazo(minutos: minutos); break }
            if let e = leitor.endereco, e != ultimoEndereco {
                ultimoEndereco = e
                fase(.esperando(prazo: limite, endereco: e))
            }
            try? await Task.sleep(for: .milliseconds(200))
        }
        if let desfecho {
            processo.terminate()
            desligar()
            throw desfecho
        }
        // O último pedaço da saída pode chegar logo depois da saída do processo.
        try? await Task.sleep(for: .milliseconds(200))
        desligar()
        if let e = leitor.fechar(), e != ultimoEndereco { fase(.esperando(prazo: limite, endereco: e)) }

        let auth = casaTemporaria.appending(path: "auth.json")
        guard processo.terminationStatus == 0, FileManager.default.fileExists(atPath: auth.path) else {
            throw .naoEntrou
        }
        return try loja.importar(auth, agora: agora)
    }
}
