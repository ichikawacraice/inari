import Foundation

public enum ErroDaPasta: Error, Equatable {
    case semConfig
    case formato
    case idInseguro
}

/// A pasta de dados do app desktop do Claude. Só a troca de conta grava (`gravarConfig`).
public struct PastaDoApp: Sendable {
    public static let padrao: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Claude")

    public static let chavesDoLogin = ["oauth:tokenCache", "oauth:tokenCacheV2", "lastKnownAccountUuid"]

    let raiz: URL

    public init(raiz: URL) {
        self.raiz = raiz
    }

    public var config: URL { raiz.appendingPathComponent("config.json") }
    public var sessoes: URL { raiz.appendingPathComponent("claude-code-sessions") }

    /// `Network/Cookies*` se `Network/` existe, senão `Cookies*` na raiz.
    public var cookies: [URL] {
        var ehPasta: ObjCBool = false
        let rede = raiz.appendingPathComponent("Network")
        let base = FileManager.default.fileExists(atPath: rede.path, isDirectory: &ehPasta) && ehPasta.boolValue ? rede : raiz
        return [base.appendingPathComponent("Cookies"), base.appendingPathComponent("Cookies-journal")]
    }

    public func lerConfig() throws(ErroDaPasta) -> [(String, JSONOrdenado)] {
        try Self.lerConferido(config)
    }

    /// Grava o `config.json` em tabulação, sem `\n` final (temporário + `rename`, `0600`).
    public func gravarConfig(_ objeto: [(String, JSONOrdenado)]) throws {
        try escreverAtomico(config, JSONOrdenado.objeto(objeto).texto(recuo: .tabulacao))
    }

    /// A conta logada, ou `nil` sem login.
    public func contaAtiva() throws(ErroDaPasta) -> String? {
        let objeto = JSONOrdenado.objeto(try lerConfig())
        guard objeto["oauth:tokenCacheV2"] != nil else { return nil }
        guard let id = objeto["lastKnownAccountUuid"]?.comoTexto, !id.isEmpty else { return nil }
        guard LojaDeContas.idSeguro(id) else { throw .idInseguro }
        return id
    }

    /// Lê um config.json de tabulação e confere o formato.
    static func lerConferido(_ url: URL) throws(ErroDaPasta) -> [(String, JSONOrdenado)] {
        guard let dados = try? Data(contentsOf: url) else { throw .semConfig }
        guard let texto = String(data: dados, encoding: .utf8) else { throw .formato }
        do {
            return try JSONOrdenado.lerConferido(texto, recuo: .tabulacao)
        } catch {
            throw .formato
        }
    }
}
