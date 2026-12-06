import Foundation

public enum FaseDoAdicionar: Sendable, Equatable {
    case fechando
    case esperando(prazo: Date, abriuSozinho: Bool)
    case voltando
}

public struct ResultadoDoAdicionar: Sendable, Equatable {
    /// A que entrou.
    public var conta: String
    public var igualAAnterior: Bool
    public var voltouPara: String
    public var cortadas: [ConversaCortada]
}

/// O que fazer quando a pessoa pede para sair do Inari (A2-1).
public enum PedidoDeSaida: Sendable, Equatable {
    case agora
    /// Espera a troca ou o "Adicionar conta" acabar. `cancelarEspera`: pede ao adicionar que pare de esperar a
    /// outra conta e volte já para a de antes (sem isso, a saída ficaria até 15 min presa na espera).
    case esperar(cancelarEspera: Bool)
}

/// Sair no meio de uma troca ou de um "Adicionar conta" deixaria o Claude fechado ou sem login.
public func pedidoDeSaida(trocando: Bool, adicionando: Bool) -> PedidoDeSaida {
    if adicionando { return .esperar(cancelarEspera: true) }
    return trocando ? .esperar(cancelarEspera: false) : .agora
}

/// "Adicionar e voltar": guarda o login de uma conta nova e devolve o app à conta de antes.
/// Port de `adicionarEVoltar` em `troca/troca.mjs` do ichikawa-plugins. Mesmas regras de gravação e de mensagem da troca.
extension TrocaDeConta {
    public static let prazoDoAdicionar: Duration = .seconds(15 * 60)

    private enum Motivo { case entrou, prazo, cancelado }

    public func adicionar(
        prazo: Duration = TrocaDeConta.prazoDoAdicionar,
        intervalo: Duration = .seconds(2),
        assentar: Duration = .seconds(8),
        cancelado: @escaping @Sendable () -> Bool = { false },
        esperar: @escaping @Sendable (Duration) async -> Void = { try? await Task.sleep(for: $0) },
        fase: @escaping @Sendable (FaseDoAdicionar) -> Void = { _ in }
    ) async throws(ErroDeTroca) -> ResultadoDoAdicionar {
        // 1. Para onde voltar, antes de fechar qualquer coisa.
        let antes: String
        do {
            _ = try app.lerConfig()
            guard let ativa = try app.contaAtiva() else { throw ErroDeTroca.semAtiva }
            antes = ativa
        } catch let erro as ErroDeTroca {
            throw erro
        } catch {
            throw Self.erroDaLeitura(error as? ErroDaPasta ?? .formato)
        }
        // 2. Uma troca por vez, presa até o fim (as duas reaberturas e a espera).
        let trava = try travar()
        defer { try? FileManager.default.removeItem(at: trava) }

        // 3. Primeiro fechamento: guarda o login de antes e deixa o app sem login.
        fase(.fechando)
        let andamento = lista.emAndamento(agora: relogio())
        let saiuEm = relogio()
        do { try await controle.fechar() } catch { throw .naoFechou }

        let mesmaAtiva: Bool
        do { mesmaAtiva = try app.contaAtiva() == antes } catch { mesmaAtiva = false }
        guard mesmaAtiva else {
            try? await controle.abrir()
            throw .falhou(tr("A conta do Claude mudou durante a troca; nada foi gravado.", "The Claude account changed during the switch; nothing was written."))
        }
        guard let backup = try? fazerBackup(saiuEm) else {
            try? await controle.abrir()
            throw .falhou(tr("Não consegui fazer o backup do login atual; nada foi gravado.", "Could not back up the current login; nothing was written."))
        }
        do { try sairDeAntes(antes) } catch {
            var erro = error
            do { try restaurarBackup(backup) } catch { erro = .falhou("\(erro.mensagem) \(error.mensagem)") }
            try? await controle.abrir()
            throw erro
        }
        var abriuSozinho = true
        do { try await controle.abrir() } catch { abriuSozinho = false }

        // 4. Espera a outra conta entrar.
        let prazoEm = relogio().addingTimeInterval(Double(prazo.components.seconds))
        fase(.esperando(prazo: prazoEm, abriuSozinho: abriuSozinho))
        let motivo: Motivo
        while true {
            if cancelado() { motivo = .cancelado; break }
            if ((try? app.contaAtiva()) ?? nil) != nil { motivo = .entrou; break }
            if relogio() >= prazoEm { motivo = .prazo; break }
            await esperar(intervalo)
        }
        fase(.voltando)
        if motivo == .entrou { await esperar(assentar) }

        // 5. Segundo fechamento: guarda quem entrou e põe de volta o login de antes.
        let guardado = tr("O login dela está guardado: troque para ela aqui na aba Contas.", "Its login is saved: switch to it here in the Accounts tab.")
        do { try await controle.fechar() } catch {
            throw .falhou(tr("O Claude não fechou para voltar à conta de antes. \(guardado)", "Claude did not close to go back to the previous account. \(guardado)"))
        }
        let ativaAgora = (try? app.contaAtiva()) ?? nil
        guard let backup2 = try? fazerBackup(relogio()) else {
            try? await controle.abrir()
            throw .falhou(tr("Não consegui fazer o backup do login atual. \(guardado)", "Could not back up the current login. \(guardado)"))
        }
        var novaConta: String?
        var naoGuardou = false
        if let ativaAgora {
            do {
                try salvarPerfil(ativaAgora)
                try loja.registrar(ativaAgora, agora: relogio())
                novaConta = ativaAgora
            } catch { naoGuardou = true }
        }
        do { try restaurarPerfil(antes) } catch {
            var erro = ErroDeTroca.falhou(tr("Não consegui pôr de volta o login da conta de antes. \(guardado)", "Could not put back the previous account's login. \(guardado)"))
            do { try restaurarBackup(backup2) } catch { erro = .falhou("\(erro.mensagem) \(error.mensagem)") }
            try? await controle.abrir()
            throw erro
        }
        // Falha ao anotar a ativa não desfaz a volta: as duas ferramentas leem a conta do config.json do app.
        try? loja.marcarAtiva(antes)
        var cortadas: [ConversaCortada] = []
        let orgs = lista.organizacoes(da: antes)
        if !orgs.isEmpty {
            cortadas = lista.marcarRetomada(conta: antes, orgs: orgs, desde: saiuEm, andamento: andamento)
        }

        // 6. Reabre e dá o desfecho.
        var abriu = true
        do { try await controle.abrir() } catch { abriu = false }
        if let novaConta {
            if !abriu { throw .abriuNao }
            return ResultadoDoAdicionar(conta: novaConta, igualAAnterior: novaConta == antes, voltouPara: antes, cortadas: cortadas)
        }
        let erro: ErroDeTroca = if naoGuardou || motivo == .entrou { .naoGuardou }
            else if motivo == .cancelado { .cancelado }
            else { .prazo(minutos: Int(prazo.components.seconds / 60)) }
        // O login de antes voltou, mas o Claude ficou fechado: a mensagem não pode só dizer que ele "voltou".
        if !abriu { throw .falhou("\(erro.mensagem) " + tr("Não consegui abrir o Claude: abra-o à mão.", "Could not open Claude: open it by hand.")) }
        throw erro
    }

    /// Guarda o login de quem sai e deixa o app sem login. Mensagens como as de `mudar`.
    private func sairDeAntes(_ antes: String) throws(ErroDeTroca) {
        do { try salvarPerfil(antes) } catch { throw .falhou(tr("Não consegui guardar o login da conta atual.", "Could not save the current account's login.")) }
        do { try loja.registrar(antes, agora: relogio()) } catch {
            throw .falhou(tr("Não consegui anotar a conta salva na lista.", "Could not record the saved account in the list."))
        }
        do { try limparLogin() } catch { throw .falhou(tr("Não consegui deixar o Claude sem login.", "Could not leave Claude signed out.")) }
        try? loja.desmarcarAtiva()
    }

    /// Apaga os cookies do app e tira as 3 chaves do login do `config.json` (as outras ficam na ordem), por último,
    /// como `limparLogin` de `perfis.mjs`. Não faz Sign out (revogaria o token guardado). Cookie ausente não é erro.
    private func limparLogin() throws {
        var cfg = JSONOrdenado.objeto(try app.lerConfig())
        for chave in PastaDoApp.chavesDoLogin { cfg.remover(chave) }
        guard case let .objeto(pares) = cfg else { throw ErroDeTroca.formato }
        let fm = FileManager.default
        for f in app.cookies where fm.fileExists(atPath: f.path) { try fm.removeItem(at: f) }
        try app.gravarConfig(pares)
    }
}
