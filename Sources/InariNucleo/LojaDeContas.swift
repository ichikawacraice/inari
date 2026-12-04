import Foundation

public struct ContaGuardada: Sendable, Equatable, Identifiable {
    public var id: String
    public var nome: String
    public var salva: Bool
    public var ativa: Bool

    public init(id: String, nome: String, salva: Bool, ativa: Bool) {
        self.id = id
        self.nome = nome
        self.salva = salva
        self.ativa = ativa
    }
}

/// A pasta de logins guardados (formato do Claude Account Switcher).
public struct LojaDeContas: Sendable {
    public static let padrao: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".claude-account-switcher")

    let raiz: URL
    let app: PastaDoApp

    public init(raiz: URL, app: PastaDoApp) {
        self.raiz = raiz
        self.app = app
    }

    public static func idSeguro(_ id: String) -> Bool {
        guard let primeiro = id.unicodeScalars.first, id.unicodeScalars.allSatisfy(Self.ehSeguro) else { return false }
        return primeiro != "-" && primeiro != "_"
    }

    private static func ehSeguro(_ c: Unicode.Scalar) -> Bool {
        (c.value < 128) && (c.properties.isAlphabetic || ("0"..."9").contains(c) || c == "-" || c == "_")
    }

    public func perfil(_ id: String) -> URL {
        raiz.appendingPathComponent("contas").appendingPathComponent(id)
    }

    public func configDoPerfil(_ id: String) throws(ErroDaPasta) -> [(String, JSONOrdenado)] {
        guard Self.idSeguro(id) else { throw .idInseguro }
        return try PastaDoApp.lerConferido(perfil(id).appendingPathComponent("config.json"))
    }

    public func contas() throws(ErroDaPasta) -> [ContaGuardada] {
        let ativa = try app.contaAtiva()
        var lista: [ContaGuardada] = []
        for (id, nome) in lerEstado() {
            lista.append(montar(id: id, nome: nome, ativa: id == ativa))
        }
        if let ativa, !lista.contains(where: { $0.id == ativa }) {
            lista.append(montar(id: ativa, nome: nil, ativa: true))
        }
        return lista
    }

    private func montar(id: String, nome: String?, ativa: Bool) -> ContaGuardada {
        let salva = FileManager.default.fileExists(atPath: perfil(id).appendingPathComponent("config.json").path)
        let exibido = (nome?.isEmpty == false ? nome : nil) ?? String(id.prefix(8))
        return ContaGuardada(id: id, nome: exibido, salva: salva, ativa: ativa)
    }

    /// `estado.json` não é conferido (a página grava com 2 espaços); ausente ou torto = vazio.
    private func lerEstado() -> [(String, String?)] {
        guard let dados = try? Data(contentsOf: raiz.appendingPathComponent("estado.json")),
              let texto = String(data: dados, encoding: .utf8),
              let estado = try? JSONOrdenado.ler(texto),
              case let .objeto(contas)? = estado["contas"]
        else { return [] }
        return contas.compactMap { (id, valor) -> (String, String?)? in
            guard Self.idSeguro(id), case .objeto = valor else { return nil }
            return (id, valor["nome"]?.comoTexto)
        }
    }

    // MARK: Gravar o estado

    private var arquivoDoEstado: URL { raiz.appendingPathComponent("estado.json") }

    /// Lê o `estado.json` para reescrever: ausente = objeto vazio; torto = recusa (não apaga o que não entende).
    private func estadoParaGravar() throws -> JSONOrdenado {
        guard FileManager.default.fileExists(atPath: arquivoDoEstado.path) else { return .objeto([]) }
        guard let dados = try? Data(contentsOf: arquivoDoEstado),
              let texto = String(data: dados, encoding: .utf8),
              let estado = try? JSONOrdenado.ler(texto),
              case .objeto = estado
        else { throw ErroDaPasta.formato }
        return estado
    }

    private func gravarEstado(_ estado: JSONOrdenado) throws {
        try escreverAtomico(arquivoDoEstado, estado.texto(recuo: .espacos(2)))
    }

    /// Anota a conta em `contas` (mantém o nome; `salvoEm` em ISO 8601 com milissegundos, como o `toISOString` do JS).
    /// Campos que o Inari não conhece, no estado e na conta, ficam como estavam.
    public func registrar(_ id: String, agora: Date) throws {
        guard Self.idSeguro(id) else { throw ErroDaPasta.idInseguro }
        var estado = try estadoParaGravar()
        var contas = estado["contas"] ?? .objeto([])
        if case .objeto = contas {} else { contas = .objeto([]) }
        var conta = contas[id] ?? .objeto([])
        if case .objeto = conta {} else { conta = .objeto([]) }
        let nome = conta["nome"]?.comoTexto ?? ""
        conta.definir("nome", .texto(nome.isEmpty ? String(id.prefix(8)) : nome))
        conta.definir("salvoEm", .texto(Self.iso(agora)))
        contas.definir(id, conta)
        estado.definir("contas", contas)
        try gravarEstado(estado)
    }

    /// Marca a conta ativa no `estado.json`.
    public func marcarAtiva(_ id: String) throws {
        guard Self.idSeguro(id) else { throw ErroDaPasta.idInseguro }
        var estado = try estadoParaGravar()
        estado.definir("ativa", .texto(id))
        try gravarEstado(estado)
    }

    private static func iso(_ data: Date) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.string(from: data)
    }
}
