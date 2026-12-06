import Foundation

public enum ErroDeTroca: Error, Equatable {
    case contaDesconhecida, semLogin, formato, ocupado(pid: Int32), naoFechou, naoAbriu
    /// Adicionar conta sem nenhuma conta aberta no Claude: não há para onde voltar.
    case semAtiva
    /// A outra conta não entrou a tempo; o app voltou para a conta de antes.
    case prazo(minutos: Int)
    case cancelado
    /// O login da conta que entrou não foi guardado; o app voltou para a conta de antes.
    case naoGuardou
    /// Gravou e não reabriu.
    case abriuNao
    /// Mensagem para a pessoa, sem segredo.
    case falhou(String)

    public var mensagem: String {
        switch self {
        case .contaDesconhecida: tr("Essa conta não existe na lista.", "That account is not in the list.")
        case .semLogin:
            tr("Essa conta não tem login guardado. Use Adicionar conta, aqui na aba Contas, e entre com ela no Claude.",
               "That account has no saved login. Use Add account, here in the Accounts tab, and sign in with it in Claude.")
        case .formato: tr("O config.json do Claude está num formato que o Inari não conhece; nada foi gravado.", "Claude's config.json is in a format Inari does not recognize; nothing was written.")
        case let .ocupado(pid): tr("Outra troca está em andamento (processo \(pid)); espere ela terminar.", "Another switch is in progress (process \(pid)); wait for it to finish.")
        case .naoFechou: tr("O Claude não fechou; nada foi gravado.", "Claude did not close; nothing was written.")
        case .naoAbriu: tr("Não consegui abrir o Claude. Abra-o à mão.", "Could not open Claude. Open it by hand.")
        case .semAtiva:
            tr("O Claude não está com nenhuma conta aberta, então não há para onde voltar. Entre no Claude com a sua conta e tente de novo.",
               "Claude has no account open, so there is nothing to go back to. Sign in to Claude with your account and try again.")
        case let .prazo(minutos):
            tr("A outra conta não entrou em \(minutos) min; o Claude voltou para a conta de antes.",
               "The other account did not sign in within \(minutos) min; Claude went back to the previous account.")
        case .cancelado: tr("Cancelado; o Claude voltou para a conta de antes.", "Cancelled; Claude went back to the previous account.")
        case .naoGuardou:
            tr("Não consegui guardar o login da conta que entrou; o Claude voltou para a conta de antes.",
               "Could not save the login of the account that signed in; Claude went back to the previous account.")
        case .abriuNao:
            tr("A troca foi feita, mas não consegui abrir o Claude. Abra-o à mão, sem voltar o backup.",
               "The switch was done, but I could not open Claude. Open it by hand, without restoring the backup.")
        case let .falhou(m): m
        }
    }
}

public struct ResultadoDaTroca: Sendable, Equatable {
    public var conta: String
    public var jaAtiva: Bool
    public var copiadas: Int
    public var removidas: Int
    public var cortadas: [ConversaCortada]
}

public func processoVivo(_ pid: Int32) -> Bool {
    guard pid > 0 else { return false }
    return kill(pid, 0) == 0 || errno == EPERM
}

/// A troca de conta do app do Claude: fecha o app, guarda o login de quem sai, põe o de quem entra, copia a lista de
/// conversas, marca a retomada das cortadas e abre o app. Port de `troca/troca.mjs` e `troca/perfis.mjs` do ichikawa-plugins.
///
/// Tudo o que grava (`config.json` e cookies do app, perfis, `estado.json`, backup) passa por temporário + `rename`, `0600`.
/// Nenhuma mensagem de erro leva texto de config ou de token.
public struct TrocaDeConta: Sendable {
    static let backupsGuardados = 10

    let app: PastaDoApp
    let loja: LojaDeContas
    let lista: ListaDeConversas
    let controle: any ControleDoApp
    let relogio: @Sendable () -> Date
    let pid: Int32
    let vivo: @Sendable (Int32) -> Bool

    public init(app: PastaDoApp, loja: LojaDeContas, lista: ListaDeConversas, controle: any ControleDoApp,
                relogio: @escaping @Sendable () -> Date = Date.init, pid: Int32 = getpid(),
                vivo: @escaping @Sendable (Int32) -> Bool = processoVivo) {
        self.app = app
        self.loja = loja
        self.lista = lista
        self.controle = controle
        self.relogio = relogio
        self.pid = pid
        self.vivo = vivo
    }

    /// Títulos das conversas da conta ativa que estão no meio de um turno, para a confirmação.
    /// Lê o transcrito de cada conversa e a lista da conta (~2.300 arquivos no acervo real, ~3 s): chame fora do `MainActor`.
    public func conversasEmTurno() -> [String] {
        guard let ativa = try? app.contaAtiva() else { return [] }
        let cli = lista.emAndamento(agora: relogio())
        return lista.titulos(conta: ativa, cli: cli)
    }

    public func trocar(para id: String) async throws(ErroDeTroca) -> ResultadoDaTroca {
        // 1. Quem é quem, antes de mexer em qualquer coisa.
        let contas: [ContaGuardada]
        do { contas = try loja.contas() } catch { throw Self.erroDaLeitura(error) }
        guard LojaDeContas.idSeguro(id), contas.contains(where: { $0.id == id }) else { throw .contaDesconhecida }
        let ativaAntes = contas.first(where: \.ativa)?.id
        if id == ativaAntes {
            return ResultadoDaTroca(conta: id, jaAtiva: true, copiadas: 0, removidas: 0, cortadas: [])
        }
        guard FileManager.default.fileExists(atPath: loja.perfil(id).appendingPathComponent("config.json").path)
        else { throw .semLogin }
        // 2. Formato inesperado recusa antes de fechar o app.
        do { _ = try app.lerConfig() } catch { throw Self.erroDaLeitura(error) }
        // 3. Uma troca por vez (também contra a página de contas).
        let trava = try travar()
        defer { try? FileManager.default.removeItem(at: trava) }
        return try await trocarTravado(para: id, ativaAntes: ativaAntes)
    }

    /// `config.json` ausente não é formato desconhecido.
    static func erroDaLeitura(_ erro: ErroDaPasta) -> ErroDeTroca {
        erro == .semConfig ? .falhou(tr("Não achei o config.json do Claude; nada foi gravado.", "Could not find Claude's config.json; nothing was written.")) : .formato
    }

    // MARK: Com a trava presa

    private func trocarTravado(para id: String, ativaAntes: String?) async throws(ErroDeTroca) -> ResultadoDaTroca {
        // 4. Conversas em andamento (antes de fechar), hora da saída e fechamento.
        let andamento = lista.emAndamento(agora: relogio())
        let saiuEm = relogio()
        do { try await controle.fechar() } catch { throw .naoFechou }

        var erro: ErroDeTroca?
        var mudou = false
        var copiadas = 0
        var removidas = 0
        // Na janela do fechamento a pessoa pode ter trocado de login: o perfil de quem sai receberia outro login.
        let mesmaAtiva: Bool
        do { mesmaAtiva = try app.contaAtiva() == ativaAntes } catch { mesmaAtiva = false }
        // 5. Backup.
        let backup = mesmaAtiva ? try? fazerBackup(saiuEm) : nil
        if !mesmaAtiva {
            erro = .falhou(tr("A conta do Claude mudou durante a troca; nada foi gravado.", "The Claude account changed during the switch; nothing was written."))
        } else if let backup {
            // 6. Mudança; falha volta o backup.
            do {
                (copiadas, removidas) = try mudar(de: ativaAntes, para: id)
                mudou = true
            } catch {
                erro = error
                do { try restaurarBackup(backup) } catch {
                    erro = .falhou("\(erro?.mensagem ?? "") \(error.mensagem)")
                }
            }
        } else {
            erro = .falhou(tr("Não consegui fazer o backup do login atual; nada foi gravado.", "Could not back up the current login; nothing was written."))
        }

        // 7. Retomada das conversas cortadas pelo fechamento (falha só não retoma).
        var cortadas: [ConversaCortada] = []
        if let ativaAgora = (try? app.contaAtiva()) ?? nil {
            let orgs = lista.organizacoes(da: ativaAgora)
            if !orgs.isEmpty {
                cortadas = lista.marcarRetomada(conta: ativaAgora, orgs: orgs, desde: saiuEm, andamento: andamento)
            }
        }

        // 8. Abre o app, aconteça o que acontecer.
        do { try await controle.abrir() } catch {
            if erro == nil { erro = mudou ? .abriuNao : .naoAbriu }
        }
        if let erro { throw erro }
        return ResultadoDaTroca(conta: id, jaAtiva: false, copiadas: copiadas, removidas: removidas, cortadas: cortadas)
    }

    private func mudar(de ativaAntes: String?, para id: String) throws(ErroDeTroca) -> (copiadas: Int, removidas: Int) {
        var orgsSaida: [String] = []
        if let ativaAntes {
            orgsSaida = lista.organizacoes(da: ativaAntes)
            do { try salvarPerfil(ativaAntes) } catch { throw .falhou(tr("Não consegui guardar o login da conta atual.", "Could not save the current account's login.")) }
            do { try loja.registrar(ativaAntes, agora: relogio()) } catch {
                throw .falhou(tr("Não consegui anotar a conta salva na lista.", "Could not record the saved account in the list."))
            }
        }
        do { try restaurarPerfil(id) } catch { throw .falhou(tr("Não consegui pôr o login da conta nova.", "Could not restore the new account's login.")) }
        let (copiadas, removidas) = lista.copiar(para: id, orgsAlternativas: orgsSaida)
        // Falha ao gravar o resíduo não desfaz a troca (como no JS: só ia ao log).
        try? lista.gravarResiduo(conta: id, residuo: lista.faltamPeloNome(conta: id), agora: relogio())
        // Como no "Adicionar conta": falha ao anotar a ativa não desfaz a troca. A conta ativa vem do config.json do
        // app, e desfazer aqui voltaria config e cookies mas deixaria a lista de conversas já mexida (A1-07).
        try? loja.marcarAtiva(id)
        return (copiadas, removidas)
    }

    // MARK: Perfis (perfis.mjs)

    func salvarPerfil(_ conta: String) throws {
        let cfg = try app.lerConfig()
        let salvo = PastaDoApp.chavesDoLogin.compactMap { chave in
            cfg.first(where: { $0.0 == chave }).map { (chave, $0.1) }
        }
        let dir = loja.perfil(conta)
        criarPastaPrivada(dir)
        try escreverAtomico(dir.appendingPathComponent("config.json"), JSONOrdenado.objeto(salvo).texto(recuo: .tabulacao))
        for f in app.cookies { try copiarArquivo(de: f, para: dir.appendingPathComponent(f.lastPathComponent)) }
    }

    /// O `config.json` é gravado por último. O perfil de destino passa pela mesma conferência de ida e volta.
    func restaurarPerfil(_ conta: String) throws {
        let salvo = JSONOrdenado.objeto(try loja.configDoPerfil(conta))
        var cfg = JSONOrdenado.objeto(try app.lerConfig())
        for chave in PastaDoApp.chavesDoLogin {
            if let valor = salvo[chave] { cfg.definir(chave, valor) } else { cfg.remover(chave) }
        }
        let dir = loja.perfil(conta)
        for f in app.cookies { try copiarArquivo(de: dir.appendingPathComponent(f.lastPathComponent), para: f) }
        guard case let .objeto(pares) = cfg else { throw ErroDeTroca.formato }
        try app.gravarConfig(pares)
    }

    // MARK: Backup

    private var pastaDosBackups: URL { loja.raiz.appendingPathComponent("backups") }

    func fazerBackup(_ quando: Date) throws -> URL {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyyMMdd-HHmmss-SSS"
        let dir = pastaDosBackups.appendingPathComponent(f.string(from: quando))
        criarPastaPrivada(dir)
        for origem in [app.config] + app.cookies {
            try copiarArquivo(de: origem, para: dir.appendingPathComponent(origem.lastPathComponent))
        }
        podarBackups(guardando: dir)
        return dir
    }

    /// Recusa sem tocar em nada se o backup não tem o `config.json`: `copiarArquivo` com origem ausente apagaria o destino.
    func restaurarBackup(_ dir: URL) throws(ErroDeTroca) {
        guard FileManager.default.fileExists(atPath: dir.appendingPathComponent("config.json").path) else {
            throw .falhou(tr("O backup não existe; nada foi desfeito.", "The backup does not exist; nothing was undone."))
        }
        do {
            for destino in [app.config] + app.cookies {
                try copiarArquivo(de: dir.appendingPathComponent(destino.lastPathComponent), para: destino)
            }
        } catch {
            throw .falhou(tr("A volta do backup também falhou; o backup está em \(dir.path).", "Restoring the backup also failed; the backup is at \(dir.path)."))
        }
    }

    /// Nunca poda a pasta recém-criada (relógio que volta a deixaria entre as mais antigas).
    private func podarBackups(guardando nova: URL) {
        let fm = FileManager.default
        let nomes = ((try? fm.contentsOfDirectory(atPath: pastaDosBackups.path)) ?? []).filter { nome in
            var ehPasta: ObjCBool = false
            return fm.fileExists(atPath: pastaDosBackups.appendingPathComponent(nome).path, isDirectory: &ehPasta) && ehPasta.boolValue
        }.sorted()
        for nome in nomes.dropLast(Self.backupsGuardados) where nome != nova.lastPathComponent {
            try? fm.removeItem(at: pastaDosBackups.appendingPathComponent(nome))
        }
    }

    // MARK: Trava

    /// `<loja>/troca.lock` (`O_CREAT|O_EXCL`, `0600`, conteúdo = pid). Pid vivo recusa; morto ou ilegível é retomada uma vez.
    func travar() throws(ErroDeTroca) -> URL {
        criarPastaPrivada(loja.raiz)
        let caminho = loja.raiz.appendingPathComponent("troca.lock")
        for _ in 0..<2 {
            let fd = open(caminho.path, O_CREAT | O_EXCL | O_WRONLY | O_CLOEXEC, 0o600)
            if fd >= 0 {
                let texto = Array(String(pid).utf8)
                let escritos = texto.withUnsafeBufferPointer { write(fd, $0.baseAddress, $0.count) }
                close(fd)
                if escritos != texto.count {
                    try? FileManager.default.removeItem(at: caminho)
                    break
                }
                return caminho
            }
            guard errno == EEXIST else { break }
            let lido = (try? String(contentsOf: caminho, encoding: .utf8))?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if let lido, let outro = Int32(lido), outro > 0, vivo(outro) { throw .ocupado(pid: outro) }
            try? FileManager.default.removeItem(at: caminho)
        }
        throw .falhou(tr("Não consegui pegar a trava da troca; tente de novo.", "Could not get the switch lock; try again."))
    }
}
