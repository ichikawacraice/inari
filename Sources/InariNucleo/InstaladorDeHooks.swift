import Foundation

public enum ErroDoInstalador: Error, Equatable {
    case jsonInvalido
}

/// Instala e remove os hooks do Inari no `settings.json` do Claude Code.
/// Só mexe na chave `hooks`; nunca toca em `statusLine` nem em outra chave.
public struct InstaladorDeHooks {
    private static let marca = "inari-hook"

    /// Um evento que o instalador grava no `settings.json`.
    public struct Evento: Sendable, Hashable {
        public let nome: String
        public let matcher: String?
        public let timeout: Int
    }

    /// Eventos que `instalar` grava, na ordem; a tela de ajustes mostra esta lista antes de instalar.
    public static var eventosGravados: [Evento] { eventosGravados(para: .claude) }

    /// Eventos que `instalar` grava para o `produto`, na ordem.
    public static func eventosGravados(para produto: Produto) -> [Evento] {
        switch produto {
        case .claude: eventosDoClaude
        case .codex: eventosDoCodex
        }
    }

    /// Caminho do `inari-hook` dentro do `.app` em execução; `nil` fora de um `.app` (ex.: `swift run`).
    public static func caminhoDoHook(noApp bundle: URL) -> String? {
        guard bundle.pathExtension == "app" else { return nil }
        return bundle.appending(path: "Contents/Helpers/inari-hook", directoryHint: .notDirectory).path
    }

    private static let eventosDoClaude: [Evento] = [
        Evento(nome: "PermissionRequest", matcher: nil, timeout: 130),
        // Toda ferramenta: a vigia de sessão travada (INA-F51) precisa do começo, do fim e da falha.
        // A entrada sem matcher já cobre a pergunta (AskUserQuestion) e a sessão sugerida.
        Evento(nome: "PreToolUse", matcher: nil, timeout: 130),
        Evento(nome: "Notification", matcher: nil, timeout: 5),
        Evento(nome: "Stop", matcher: nil, timeout: 5),
        Evento(nome: "StopFailure", matcher: nil, timeout: 5),
        Evento(nome: "SessionStart", matcher: nil, timeout: 5),
        Evento(nome: "SessionEnd", matcher: nil, timeout: 5),
        Evento(nome: "UserPromptSubmit", matcher: nil, timeout: 5),
        // Fecha o pedido decidido no app do Claude, que não derruba o hook (INA-F11).
        Evento(nome: "PostToolBatch", matcher: nil, timeout: 5),
        Evento(nome: "PostToolUse", matcher: nil, timeout: 5),
        Evento(nome: "PostToolUseFailure", matcher: nil, timeout: 5),
    ]

    private static let eventosDoCodex: [Evento] = [
        Evento(nome: "PermissionRequest", matcher: nil, timeout: 130),
        // Começo de toda ferramenta, para a vigia de sessão travada (INA-F51).
        Evento(nome: "PreToolUse", matcher: nil, timeout: 5),
        Evento(nome: "Stop", matcher: nil, timeout: 5),
        Evento(nome: "Interrupt", matcher: nil, timeout: 3),
        Evento(nome: "UserPromptSubmit", matcher: nil, timeout: 5),
        Evento(nome: "SessionStart", matcher: nil, timeout: 5),
        Evento(nome: "SessionEnd", matcher: nil, timeout: 3),
        Evento(nome: "PostToolUse", matcher: nil, timeout: 5),
    ]

    private let caminhoDoHook: String
    private let produto: Produto

    public init(caminhoDoHook: String, produto: Produto = .claude) {
        self.caminhoDoHook = caminhoDoHook
        self.produto = produto
    }

    /// Claude: o caminho entre aspas; Codex: o mesmo com o argumento `codex`.
    private var comando: String {
        switch produto {
        case .claude: "\"\(caminhoDoHook)\""
        case .codex: "\"\(caminhoDoHook)\" codex"
        }
    }

    // MARK: Puras

    /// `true` se algum item de qualquer evento em `hooks` é do Inari, de qualquer build.
    public static func temHooksDoInari(_ dados: Data?) -> Bool {
        guard let dados,
              let raiz = (try? JSONSerialization.jsonObject(with: dados)) as? [String: Any],
              let hooks = raiz["hooks"] as? [String: Any] else { return false }
        return hooks.values.contains { valor in
            (valor as? [Any])?.contains { bloco in
                ((bloco as? [String: Any])?["hooks"] as? [Any])?.contains(where: itemEhDoInari) ?? false
            } ?? false
        }
    }

    public func comHooks(_ atual: Data?) throws -> Data {
        var raiz = try Self.raiz(atual)
        var hooks = try Self.hooksDe(raiz)
        // Dois eventos podem ter o mesmo nome (matchers diferentes): limpa uma vez por nome, depois acrescenta todos.
        let eventos = Self.eventosGravados(para: produto)
        for nome in Set(eventos.map(\.nome)) {
            hooks[nome] = Self.semInari(try Self.listaDe(hooks, nome))
        }
        for evento in eventos {
            hooks[evento.nome] = try Self.listaDe(hooks, evento.nome) + [entrada(para: evento)]
        }
        raiz["hooks"] = hooks
        return try Self.serializar(raiz)
    }

    public func semHooks(_ atual: Data) throws -> Data {
        var raiz = try Self.raiz(atual)
        guard raiz["hooks"] != nil else { return try Self.serializar(raiz) }
        var hooks = try Self.hooksDe(raiz)
        for nome in Array(hooks.keys) {
            let restante = Self.semInari(try Self.listaDe(hooks, nome))
            hooks[nome] = restante.isEmpty ? nil : restante
        }
        raiz["hooks"] = hooks.isEmpty ? nil : hooks
        return try Self.serializar(raiz)
    }

    public func estaInstalado(_ atual: Data?) -> Bool {
        guard let raiz = try? Self.raiz(atual),
              let hooks = try? Self.hooksDe(raiz) else { return false }
        let comando = self.comando
        return Self.eventosGravados(para: produto).allSatisfy { evento in
            guard let lista = hooks[evento.nome] as? [Any] else { return false }
            return lista.contains { bloco in
                guard let bloco = bloco as? [String: Any] else { return false }
                if let matcher = evento.matcher, bloco["matcher"] as? String != matcher { return false }
                let itens = bloco["hooks"] as? [Any] ?? []
                return itens.contains { ($0 as? [String: Any])?["command"] as? String == comando }
            }
        }
    }

    // MARK: Arquivo

    /// Instala os hooks em `arquivo`. Devolve o URL do backup
    /// (`settings.json.bak-inari-AAAAMMDD-HHMMSS`) ou `nil` quando nada mudou.
    /// Arquivo ausente: é criado só com os hooks e também devolve `nil`
    /// (não há original para copiar), mas a gravação acontece.
    /// JSON inválido lança `.jsonInvalido` antes de qualquer gravação.
    public func instalar(em arquivo: URL) throws -> URL? {
        try aplicar(em: arquivo) { try comHooks($0) }
    }

    /// Remove os hooks do Inari de `arquivo`. Mesmas regras de `instalar`
    /// quanto ao backup: `nil` se nada mudou (ou se o arquivo não existe, caso
    /// em que nada é criado).
    public func desinstalar(de arquivo: URL) throws -> URL? {
        try aplicar(em: arquivo, criaSeAusente: false) { try semHooks($0 ?? Data("{}".utf8)) }
    }

    private func aplicar(
        em arquivo: URL,
        criaSeAusente: Bool = true,
        _ calcular: (Data?) throws -> Data
    ) throws -> URL? {
        let fm = FileManager.default
        let arquivo = arquivo.resolvingSymlinksInPath()
        let original: Data? = fm.fileExists(atPath: arquivo.path) ? try Data(contentsOf: arquivo) : nil
        if original == nil && !criaSeAusente { return nil }
        let novo = try calcular(original)
        if let original, try Self.raiz(original).isEqual(to: Self.raiz(novo)) { return nil }

        var backup: URL?
        if original != nil {
            let destino = arquivo.deletingLastPathComponent()
                .appendingPathComponent("\(arquivo.lastPathComponent).bak-inari-\(Self.carimbo())")
            try fm.copyItem(at: arquivo, to: destino)
            backup = destino
        }
        let temporario = arquivo.deletingLastPathComponent()
            .appendingPathComponent(".\(arquivo.lastPathComponent).inari-\(UUID().uuidString).tmp")
        defer { try? fm.removeItem(at: temporario) }
        try novo.write(to: temporario)
        if original != nil {
            _ = try fm.replaceItemAt(arquivo, withItemAt: temporario)
        } else {
            try fm.moveItem(at: temporario, to: arquivo)
        }
        return backup
    }

    // MARK: Auxiliares

    private func entrada(para evento: Evento) -> [String: Any] {
        var entrada: [String: Any] = [
            "hooks": [[
                "type": "command",
                "command": comando,
                "timeout": evento.timeout,
            ] as [String: Any]],
        ]
        if let matcher = evento.matcher { entrada["matcher"] = matcher }
        return entrada
    }

    private static func raiz(_ dados: Data?) throws -> [String: Any] {
        guard let dados else { return [:] }
        guard let objeto = try? JSONSerialization.jsonObject(with: dados) as? [String: Any] else {
            throw ErroDoInstalador.jsonInvalido
        }
        return objeto
    }

    private static func serializar(_ raiz: [String: Any]) throws -> Data {
        try JSONSerialization.data(
            withJSONObject: raiz,
            options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        )
    }

    private static func hooksDe(_ raiz: [String: Any]) throws -> [String: Any] {
        guard let valor = raiz["hooks"] else { return [:] }
        guard let hooks = valor as? [String: Any] else { throw ErroDoInstalador.jsonInvalido }
        return hooks
    }

    private static func listaDe(_ hooks: [String: Any], _ nome: String) throws -> [Any] {
        guard let valor = hooks[nome] else { return [] }
        guard let lista = valor as? [Any] else { throw ErroDoInstalador.jsonInvalido }
        return lista
    }

    /// Item do Inari: o primeiro termo do comando (sem aspas) termina em `inari-hook`.
    private static func itemEhDoInari(_ item: Any) -> Bool {
        guard let comando = (item as? [String: Any])?["command"] as? String else { return false }
        let texto = comando.trimmingCharacters(in: .whitespaces)
        let termo: Substring
        if let primeira = texto.first, primeira == "\"" || primeira == "'" {
            let resto = texto.dropFirst()
            termo = resto.prefix { $0 != primeira }
        } else {
            termo = texto.prefix { !$0.isWhitespace }
        }
        return termo.split(separator: "/", omittingEmptySubsequences: false).last == Substring(marca)
    }

    /// Remove só os itens do Inari de cada bloco; apaga o bloco que ficou vazio por isso.
    private static func semInari(_ lista: [Any]) -> [Any] {
        lista.compactMap { bloco in
            guard var dict = bloco as? [String: Any], let itens = dict["hooks"] as? [Any] else { return bloco }
            let restantes = itens.filter { !itemEhDoInari($0) }
            if restantes.count == itens.count { return bloco }
            if restantes.isEmpty { return nil }
            dict["hooks"] = restantes
            return dict
        }
    }

    private static func carimbo() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMdd-HHmmss"
        return f.string(from: Date())
    }
}

private extension Dictionary where Key == String, Value == Any {
    func isEqual(to outro: [String: Any]) -> Bool {
        (self as NSDictionary).isEqual(to: outro)
    }
}
