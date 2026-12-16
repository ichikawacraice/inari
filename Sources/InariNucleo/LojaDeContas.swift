import Foundation

public struct ContaGuardada: Sendable, Equatable, Identifiable {
    public var id: String
    public var nome: String
    public var salva: Bool
    public var ativa: Bool
    public var produto: Produto

    public init(id: String, nome: String, salva: Bool, ativa: Bool, produto: Produto = .claude) {
        self.id = id
        self.nome = nome
        self.salva = salva
        self.ativa = ativa
        self.produto = produto
    }
}

public enum ErroDeNome: Error, Equatable {
    case vazio, longo, repetido, contaDesconhecida, estadoTorto, naoGravou, ocupado, emUso

    public var mensagem: String {
        switch self {
        case .vazio: tr("Diga o nome novo.", "Type the new name.")
        case .longo: tr("Nome com até \(LojaDeContas.tamanhoMaximoDoNome) letras.", "Name up to \(LojaDeContas.tamanhoMaximoDoNome) characters.")
        case .repetido: tr("Esse nome já é de outra conta.", "That name already belongs to another account.")
        case .contaDesconhecida: tr("Essa conta não está mais na lista.", "That account is no longer in the list.")
        case .estadoTorto:
            tr("O estado.json da pasta de contas está num formato que o Inari não conhece; nada foi gravado.",
               "The accounts folder's estado.json is in a format Inari does not recognize; nothing was written.")
        case .naoGravou: tr("Não consegui gravar o nome.", "Could not save the name.")
        case .ocupado: tr("Outra troca de conta está em andamento; tente quando ela terminar.", "Another account switch is in progress; try again when it finishes.")
        case .emUso: tr("A conta em uso não sai da lista; troque de conta antes.", "The account in use can't be removed; switch accounts first.")
        }
    }
}

/// Tira a conta `id` do `estado.json` e leva a pasta do login para `raiz/removidas/<id>-<carimbo>`:
/// sai da lista sem apagar nada (dá para trazer de volta à mão). Usado pelas lojas do Claude e do Codex.
func removerDaLoja(
    _ id: String, raiz: URL, pastaDoLogin: URL, lerEstado: () throws -> JSONOrdenado,
    gravarEstado: (JSONOrdenado) throws -> Void, agora: Date
) throws(ErroDeNome) {
    var estado: JSONOrdenado
    do { estado = try lerEstado() } catch { throw .estadoTorto }
    var contas = estado["contas"] ?? .objeto([])
    if case .objeto = contas { contas.remover(id) }
    estado.definir("contas", contas)
    do { try gravarEstado(estado) } catch { throw .naoGravou }
    let fm = FileManager.default
    guard fm.fileExists(atPath: pastaDoLogin.path) else { return }
    let removidas = raiz.appending(path: "removidas", directoryHint: .isDirectory)
    let carimbo = Int(agora.timeIntervalSince1970)
    // Já fora do estado: se a pasta não mover, a conta só some da lista e o login fica onde estava.
    try? fm.createDirectory(at: removidas, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    try? fm.moveItem(at: pastaDoLogin, to: removidas.appending(path: "\(id)-\(carimbo)", directoryHint: .isDirectory))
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

    /// Marca que não há conta ativa (o "adicionar" com o app na tela de entrada), como `e.ativa = ''` da página.
    public func desmarcarAtiva() throws {
        var estado = try estadoParaGravar()
        estado.definir("ativa", .texto(""))
        try gravarEstado(estado)
    }

    // MARK: Dar nome

    public static let tamanhoMaximoDoNome = 40

    /// Dá (ou troca) o nome da conta `id` no `estado.json` e devolve o nome limpo. Repetido é comparado sem diferenciar
    /// maiúscula contra o nome exibido das outras contas (o começo do uuid, se não têm nome). `salvoEm` e campos
    /// desconhecidos ficam; conta que ainda não está no estado entra com `salvoEm: null`, como na página.
    /// Com o `troca.lock` de pid vivo recusa, como a página: a troca regrava o `estado.json` lido antes e apagaria o nome.
    public func nomear(_ id: String, nome: String,
                       vivo: (Int32) -> Bool = processoVivo) throws(ErroDeNome) -> String {
        let limpo = nome.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpo.isEmpty else { throw .vazio }
        guard limpo.count <= Self.tamanhoMaximoDoNome else { throw .longo }
        guard Self.idSeguro(id), let lista = try? contas(), lista.contains(where: { $0.id == id }) else {
            throw .contaDesconhecida
        }
        let pt = Locale(identifier: "pt_BR")
        let alvo = limpo.lowercased(with: pt)
        if lista.contains(where: { $0.id != id && $0.nome.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(with: pt) == alvo }) {
            throw .repetido
        }
        if let texto = try? String(contentsOf: raiz.appendingPathComponent("troca.lock"), encoding: .utf8),
           let pid = Int32(texto.trimmingCharacters(in: .whitespacesAndNewlines)), vivo(pid) {
            throw .ocupado
        }
        var estado: JSONOrdenado
        do { estado = try estadoParaGravar() } catch { throw .estadoTorto }
        var contasDoEstado = estado["contas"] ?? .objeto([])
        if case .objeto = contasDoEstado {} else { contasDoEstado = .objeto([]) }
        var conta = contasDoEstado[id] ?? .objeto([])
        if case .objeto = conta {} else { conta = .objeto([]) }
        conta.definir("nome", .texto(limpo))
        if conta["salvoEm"] == nil { conta.definir("salvoEm", .nulo) }
        contasDoEstado.definir(id, conta)
        estado.definir("contas", contasDoEstado)
        do { try gravarEstado(estado) } catch { throw .naoGravou }
        return limpo
    }

    /// Tira da lista uma conta que não está em uso. Recusa durante uma troca, como `nomear`.
    public func remover(_ id: String, agora: Date = Date(), vivo: (Int32) -> Bool = processoVivo) throws(ErroDeNome) {
        guard Self.idSeguro(id), let conta = (try? contas())?.first(where: { $0.id == id }) else {
            throw .contaDesconhecida
        }
        guard !conta.ativa else { throw .emUso }
        if let texto = try? String(contentsOf: raiz.appendingPathComponent("troca.lock"), encoding: .utf8),
           let pid = Int32(texto.trimmingCharacters(in: .whitespacesAndNewlines)), vivo(pid) {
            throw .ocupado
        }
        try removerDaLoja(
            id, raiz: raiz, pastaDoLogin: perfil(id), lerEstado: estadoParaGravar, gravarEstado: gravarEstado,
            agora: agora)
    }

    private static func iso(_ data: Date) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.string(from: data)
    }
}
