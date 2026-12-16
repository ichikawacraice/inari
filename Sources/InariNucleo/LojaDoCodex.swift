import Foundation

public enum ErroDoCodex: Error, Equatable {
    case semLogin, contaDesconhecida, modoChaveiro, formato, naoGravou, semCodex
    case prazo(minutos: Int)
    case cancelado, naoEntrou

    public var mensagem: String {
        switch self {
        case .semLogin: tr("O Codex não tem login em ~/.codex/auth.json. Entre no Codex e tente de novo.", "Codex has no login in ~/.codex/auth.json. Sign in to Codex and try again.")
        case .contaDesconhecida: tr("Essa conta do Codex não está mais na lista.", "That Codex account is no longer in the list.")
        case .modoChaveiro:
            tr("O Codex guarda o login no Keychain (cli_auth_credentials_store); o Inari só troca contas guardadas em arquivo.",
               "Codex keeps the login in the Keychain (cli_auth_credentials_store); Inari only switches accounts kept in a file.")
        case .formato: tr("O auth.json do Codex está num formato que o Inari não conhece; nada foi gravado.", "Codex's auth.json is in a format Inari does not recognize; nothing was written.")
        case .naoGravou: tr("Não consegui gravar o login do Codex; nada mudou.", "Could not save the Codex login; nothing changed.")
        case .semCodex: tr("Não achei o comando codex. Instale o Codex CLI e tente de novo.", "Could not find the codex command. Install the Codex CLI and try again.")
        case let .prazo(minutos): tr("A outra conta não entrou em \(minutos) min; nada mudou.", "The other account did not sign in within \(minutos) min; nothing changed.")
        case .cancelado: tr("Cancelado; nada mudou.", "Cancelled; nothing changed.")
        case .naoEntrou: tr("O login do Codex não terminou; nada mudou.", "The Codex login did not finish; nothing changed.")
        }
    }
}

/// Os logins do Codex guardados pelo Inari (`raiz/estado.json` + `raiz/contas/<account_id>/auth.json`)
/// e o `auth.json` em uso na casa do Codex. Código de segredo: nenhum conteúdo de `auth.json` sai daqui
/// em mensagem de erro, log ou `print`.
public struct LojaDoCodex: Sendable {
    public static var raizPadrao: URL { Caminhos.pastaDeDados.appending(path: "codex", directoryHint: .isDirectory) }
    public static var cachePadrao: URL { Caminhos.pastaDeDados.appending(path: "cotas-codex.json") }

    /// `$CODEX_HOME` se definido e absoluto, senão `~/.codex`.
    public static var casaPadrao: URL {
        if let casa = ProcessInfo.processInfo.environment["CODEX_HOME"], casa.hasPrefix("/") {
            return URL(fileURLWithPath: casa, isDirectory: true)
        }
        return FileManager.default.homeDirectoryForCurrentUser.appending(path: ".codex", directoryHint: .isDirectory)
    }

    let raiz: URL
    let casaDoCodex: URL

    public init(raiz: URL, casaDoCodex: URL) {
        self.raiz = raiz
        self.casaDoCodex = casaDoCodex
    }

    private var authEmUso: URL { casaDoCodex.appending(path: "auth.json") }
    private var arquivoDoEstado: URL { raiz.appending(path: "estado.json") }

    private func guardado(_ id: String) -> URL {
        raiz.appending(path: "contas").appending(path: id).appending(path: "auth.json")
    }

    // MARK: Ler

    public func idEmUso() -> String? {
        loginEmUso()?.conta
    }

    private func loginEmUso() -> LoginDoCodex? {
        guard let dados = try? Data(contentsOf: authEmUso) else { return nil }
        return lerLoginDoCodex(dados)
    }

    public func dadosDoLogin(_ id: String) -> Data? {
        guard LojaDeContas.idSeguro(id) else { return nil }
        if idEmUso() == id { return try? Data(contentsOf: authEmUso) }
        return try? Data(contentsOf: guardado(id))
    }

    public func login(_ id: String) -> LoginDoCodex? {
        dadosDoLogin(id).flatMap(lerLoginDoCodex)
    }

    /// `cli_auth_credentials_store` no nível de cima do `config.toml`: ausente ou `file` = arquivo;
    /// qualquer outro valor (`auto`, `keyring`, ...) = o login pode não estar no `auth.json`.
    public func emModoChaveiro() -> Bool {
        guard let texto = try? String(contentsOf: casaDoCodex.appending(path: "config.toml"), encoding: .utf8) else { return false }
        for linha in texto.split(whereSeparator: \.isNewline) {
            let limpa = linha.trimmingCharacters(in: .whitespaces)
            if limpa.isEmpty || limpa.hasPrefix("#") { continue }
            if limpa.hasPrefix("[") { break }
            guard let igual = limpa.firstIndex(of: "=") else { continue }
            guard limpa[..<igual].trimmingCharacters(in: .whitespaces) == "cli_auth_credentials_store" else { continue }
            return valorDoToml(limpa[limpa.index(after: igual)...]) != "file"
        }
        return false
    }

    /// Texto entre aspas (duplas ou simples); sem aspas, até o `#`.
    private func valorDoToml(_ bruto: Substring) -> String {
        let valor = bruto.trimmingCharacters(in: .whitespaces)
        guard let abre = valor.first else { return "" }
        if abre == "\"" || abre == "'" {
            let resto = valor.dropFirst()
            guard let fecha = resto.firstIndex(of: abre) else { return String(resto) }
            return String(resto[..<fecha])
        }
        return valor.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)
            .first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
    }

    public func contas() -> [ContaGuardada] {
        let ativa = idEmUso()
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
        let salva = FileManager.default.fileExists(atPath: guardado(id).path)
        let exibido = (nome?.isEmpty == false ? nome : nil) ?? login(id)?.email ?? String(id.prefix(8))
        return ContaGuardada(id: id, nome: exibido, salva: salva, ativa: ativa, produto: .codex)
    }

    /// `estado.json` ausente ou torto = vazio.
    private func lerEstado() -> [(String, String?)] {
        guard let dados = try? Data(contentsOf: arquivoDoEstado),
              let texto = String(data: dados, encoding: .utf8),
              let estado = try? JSONOrdenado.ler(texto),
              case let .objeto(contas)? = estado["contas"]
        else { return [] }
        return contas.compactMap { (id, valor) -> (String, String?)? in
            guard LojaDeContas.idSeguro(id), case .objeto = valor else { return nil }
            return (id, valor["nome"]?.comoTexto)
        }
    }

    // MARK: Gravar

    /// Ausente = objeto vazio; torto = recusa (não apaga o que não entende).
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

    private func registrar(_ id: String, agora: Date) throws {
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

    /// Guarda o `auth.json` em uso (ou o de `origem`) e anota no `estado.json`. Devolve o id.
    private func guardar(de origem: URL, agora: Date) throws(ErroDoCodex) -> String {
        guard let dados = try? Data(contentsOf: origem) else { throw .semLogin }
        guard let login = lerLoginDoCodex(dados) else { throw .formato }
        do {
            try copiarArquivo(de: origem, para: guardado(login.conta))
            try registrar(login.conta, agora: agora)
        } catch { throw .naoGravou }
        return login.conta
    }

    public func guardarEmUso(agora: Date) throws(ErroDoCodex) -> String {
        guard FileManager.default.fileExists(atPath: authEmUso.path) else { throw .semLogin }
        return try guardar(de: authEmUso, agora: agora)
    }

    public func importar(_ arquivo: URL, agora: Date) throws(ErroDoCodex) -> (id: String, jaExistia: Bool) {
        guard let dados = try? Data(contentsOf: arquivo), let login = lerLoginDoCodex(dados) else { throw .formato }
        let jaExistia = contas().contains { $0.id == login.conta }
        return (try guardar(de: arquivo, agora: agora), jaExistia)
    }

    /// Renova o login guardado de uma conta que não está em uso, com a trava do `auth.json` presa
    /// durante toda a ida à rede (a troca para essa conta espera). `renovar` recebe o login e os bytes
    /// do GUARDADO e devolve os bytes novos, ou `nil` para não gravar nada. `nil` = nada mudou.
    public func renovarGuardado(
        _ id: String, renovar: @Sendable (LoginDoCodex, Data) async -> Data?
    ) async throws(ErroDoCodex) -> LoginDoCodex? {
        guard LojaDeContas.idSeguro(id) else { throw .contaDesconhecida }
        return try await comTravaAssincrona { () async throws(ErroDoCodex) -> LoginDoCodex? in
            guard idEmUso() != id, let atual = try? Data(contentsOf: guardado(id)) else { throw .contaDesconhecida }
            guard let login = lerLoginDoCodex(atual), login.conta == id else { throw .formato }
            guard let novos = await renovar(login, atual) else { return nil }
            guard let novoLogin = lerLoginDoCodex(novos), novoLogin.conta == id else { throw .formato }
            do { try escreverAtomico(guardado(id), String(decoding: novos, as: UTF8.self)) } catch { throw .naoGravou }
            return novoLogin
        }
    }

    /// `true` = a conta já estava em uso. Sem `auth.json` na casa não há o que guardar: recusa.
    public func trocar(para id: String, agora: Date) throws(ErroDoCodex) -> Bool {
        if emModoChaveiro() { throw .modoChaveiro }
        guard LojaDeContas.idSeguro(id) else { throw .contaDesconhecida }
        return try comTrava { () throws(ErroDoCodex) -> Bool in
            // O guardado de destino é lido e conferido já com a trava, para não apagar o destino à toa.
            guard let dadosGuardados = try? Data(contentsOf: guardado(id)) else { throw .contaDesconhecida }
            guard lerLoginDoCodex(dadosGuardados)?.conta == id else { throw .formato }
            guard FileManager.default.fileExists(atPath: authEmUso.path) else { throw .semLogin }
            guard let atual = loginEmUso() else { throw .formato }
            if atual.conta == id { return true }
            _ = try guardar(de: authEmUso, agora: agora)
            do { try copiarArquivo(de: guardado(id), para: authEmUso) } catch { throw .naoGravou }
            return false
        }
    }

    /// Quanto uma troca ou renovação espera pela trava (cobre os 15 s da rede da renovação).
    private static let esperaDaTrava: TimeInterval = 20

    private func abrirTrava() throws(ErroDoCodex) -> Int32 {
        criarPastaPrivada(casaDoCodex)
        let fd = open(casaDoCodex.appending(path: "auth.json.lock").path, O_RDWR | O_CREAT, 0o600)
        guard fd >= 0 else { throw .naoGravou }
        return fd
    }

    /// `flock` exclusivo em `casaDoCodex/auth.json.lock`, tentando por até 20 s.
    private func comTrava<T>(_ corpo: () throws(ErroDoCodex) -> T) throws(ErroDoCodex) -> T {
        let fd = try abrirTrava()
        defer { close(fd) }
        let limite = Date().addingTimeInterval(Self.esperaDaTrava)
        while flock(fd, LOCK_EX | LOCK_NB) != 0 {
            guard errno == EWOULDBLOCK, Date() < limite else { throw .naoGravou }
            usleep(50_000)
        }
        defer { flock(fd, LOCK_UN) }
        return try corpo()
    }

    /// Igual a `comTrava`, mas espera com `Task.sleep` e deixa o corpo fazer `await` com a trava presa.
    /// Tarefa cancelada desiste da trava (antes, o `sleep` cancelado voltava na hora e o laço girava sem pausa, A2-9).
    private func comTravaAssincrona<T>(_ corpo: () async throws(ErroDoCodex) -> T) async throws(ErroDoCodex) -> T {
        let fd = try abrirTrava()
        defer { close(fd) }
        let relogio = ContinuousClock()
        let limite = relogio.now.advanced(by: .seconds(Self.esperaDaTrava))
        while flock(fd, LOCK_EX | LOCK_NB) != 0 {
            guard errno == EWOULDBLOCK, relogio.now < limite else { throw .naoGravou }
            do { try await Task.sleep(for: .milliseconds(50)) } catch { throw .naoGravou }
        }
        defer { flock(fd, LOCK_UN) }
        return try await corpo()
    }

    // MARK: Dar nome

    /// Mesmas regras de `LojaDeContas.nomear`, só entre as contas do Codex e sem `troca.lock`.
    public func nomear(_ id: String, nome: String) throws(ErroDeNome) -> String {
        let limpo = nome.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpo.isEmpty else { throw .vazio }
        guard limpo.count <= LojaDeContas.tamanhoMaximoDoNome else { throw .longo }
        let lista = contas()
        guard LojaDeContas.idSeguro(id), lista.contains(where: { $0.id == id }) else { throw .contaDesconhecida }
        let pt = Locale(identifier: "pt_BR")
        let alvo = limpo.lowercased(with: pt)
        if lista.contains(where: { $0.id != id && $0.nome.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(with: pt) == alvo }) {
            throw .repetido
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

    /// Tira da lista uma conta do Codex que não está em uso; o `auth.json` dela vai para `removidas/`.
    public func remover(_ id: String, agora: Date = Date()) throws(ErroDeNome) {
        guard LojaDeContas.idSeguro(id), let conta = contas().first(where: { $0.id == id }) else {
            throw .contaDesconhecida
        }
        guard !conta.ativa else { throw .emUso }
        try removerDaLoja(
            id, raiz: raiz, pastaDoLogin: guardado(id).deletingLastPathComponent(), lerEstado: estadoParaGravar,
            gravarEstado: gravarEstado, agora: agora)
    }

    private static func iso(_ data: Date) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.string(from: data)
    }
}
