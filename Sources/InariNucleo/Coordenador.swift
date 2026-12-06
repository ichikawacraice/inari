import Foundation

/// Guarda as pendências e liga cada decisão ao pedido (hook) que a espera, pelo `id`.
public actor Coordenador {
    /// O hook espera 120 s; o app desiste antes de ele cair sozinho. Só o hook é solto (o aviso nativo
    /// do app assume): o cartão fica na ilha como "esperando você no app" até ser decidido lá.
    public static let esperaMaximaPadrao: Duration = .seconds(115)

    /// O Codex não tem `idle_prompt`: o `Stop` dele agenda o "Esperando você" para esta espera depois.
    public static let esperaAteParadaPadrao: Duration = .seconds(60)

    /// O pedido de controle da tela só vira cartão se seguir aberto depois desta espera: com a aprovação
    /// da sessão já dada, a chamada volta na hora e o cartão piscaria (INA-F69).
    public static let esperaAtePedidoNoAppPadrao: Duration = .seconds(2)

    private let esperaMaxima: Duration
    private let esperaAtePedidoNoApp: Duration
    /// Pedidos no app agendados, pelo `tool_use_id` (ou sessão + agente, sem ele).
    private var pedidosAgendados: [String: (evento: EventoDeHook, tarefa: Task<Void, Never>)] = [:]
    private let esperaAteParada: Duration
    private let agora: @Sendable () -> Date
    private var lista: [Pendencia] = []
    private var continuacoes: [UUID: CheckedContinuation<Decisao, Never>] = [:]
    private var expiracoes: [UUID: Task<Void, Never>] = [:]
    /// Ids abandonados cujo `receber` ainda não chegou; entradas mais velhas que `esperaMaxima` saem.
    private var abandonados: [UUID: Date] = [:]
    /// "Esperando você" agendado pelo `Stop` do Codex, por sessão (INA-F41).
    private var paradasAgendadas: [String: Task<Void, Never>] = [:]
    private var observadores: [UUID: AsyncStream<[Pendencia]>.Continuation] = [:]
    /// Sinais de sessão para a raposinha (INA-F24): um por evento, na ordem em que chegam.
    public nonisolated let sinais: AsyncStream<SinalDoClaude>
    private let emissor: AsyncStream<SinalDoClaude>.Continuation
    /// Vigia de sessão travada ou em laço (INA-F51) e o relógio que a alimenta.
    private var vigia: VigiaDeTravamento
    private let relogio: @Sendable () -> TimeInterval
    private let intervaloDoTique: Duration
    /// Último envelope de cada sessão em turno: de onde sai a pasta, a sessão do app e o produto do cartão.
    private var ultimosEnvelopes: [String: Envelope] = [:]
    private var tique: Task<Void, Never>?

    private static let referenciaDoRelogio = SuspendingClock.now

    /// Segundos desde uma referência fixa, sem contar o sono do Mac.
    public static let relogioQueDorme: @Sendable () -> TimeInterval = {
        referenciaDoRelogio.duration(to: SuspendingClock.now).emSegundos
    }

    public init(
        esperaMaxima: Duration = Coordenador.esperaMaximaPadrao,
        esperaAteParada: Duration = Coordenador.esperaAteParadaPadrao,
        esperaAtePedidoNoApp: Duration = Coordenador.esperaAtePedidoNoAppPadrao,
        agora: @Sendable @escaping () -> Date = Date.init,
        limitesDeTravamento: LimitesDeTravamento = .init(),
        relogio: @Sendable @escaping () -> TimeInterval = Coordenador.relogioQueDorme,
        intervaloDoTique: Duration = .seconds(15)
    ) {
        self.vigia = VigiaDeTravamento(limites: limitesDeTravamento)
        self.relogio = relogio
        self.intervaloDoTique = intervaloDoTique
        self.esperaMaxima = esperaMaxima
        self.esperaAteParada = esperaAteParada
        self.esperaAtePedidoNoApp = esperaAtePedidoNoApp
        self.agora = agora
        (sinais, emissor) = AsyncStream.makeStream(of: SinalDoClaude.self, bufferingPolicy: .unbounded)
    }

    /// Mais antiga primeiro.
    public var pendencias: [Pendencia] { lista }

    public func observar() -> AsyncStream<[Pendencia]> {
        let chave = UUID()
        let (stream, continuacao) = AsyncStream.makeStream(
            of: [Pendencia].self, bufferingPolicy: .unbounded)
        observadores[chave] = continuacao
        continuacao.yield(lista)
        continuacao.onTermination = { [weak self] _ in
            Task { await self?.removerObservador(chave) }
        }
        return stream
    }

    /// Para evento que espera resposta, suspende até `decidir`, `abandonar` ou `esperaMaxima`.
    /// Para os demais, devolve `.semDecisao` na hora.
    public func receber(_ envelope: Envelope) async -> Decisao {
        let evento = envelope.evento
        // Abandonado antes de chegar: ninguém mais espera por esta resposta.
        if abandonados.removeValue(forKey: envelope.id) != nil { return .semDecisao }
        // Id já em uso: não toca no pedido que já existe.
        if continuacoes[envelope.id] != nil || lista.contains(where: { $0.id == envelope.id }) {
            return .semDecisao
        }
        vigia.registrar(evento, produto: envelope.produtoEfetivo, em: relogio())
        ultimosEnvelopes[evento.sessao] = envelope
        defer { ligarTique() }
        if evento.esperaResposta {
            // A sessão voltou a trabalhar: o aviso de "parada" dela deixa de valer.
            if envelope.produtoEfetivo == .codex { cancelarParada(de: evento.sessao) }
            lista.removeAll { $0.tipo == .sessaoParada && $0.sessao == evento.sessao }
            let tipo: Pendencia.Tipo = evento.nome == "PermissionRequest" ? .permissao : .pergunta
            let criada = agora()
            lista.append(
                criar(envelope, tipo: tipo, criadaEm: criada, expiraEm: criada.addingTimeInterval(esperaMaxima.emSegundos)))
            _ = reconciliarTravamento(de: evento.sessao)
            notificar()
            let id = envelope.id
            return await withCheckedContinuation { continuacao in
                continuacoes[id] = continuacao
                expiracoes[id] = Task { [esperaMaxima] in
                    try? await Task.sleep(for: esperaMaxima)
                    if Task.isCancelled { return }
                    self.soltarHook(id)
                }
            }
        }
        aplicarSemEspera(envelope)
        if reconciliarTravamento(de: evento.sessao) { notificar() }
        return .semDecisao
    }

    /// Reconcilia o cartão "Sessão travada?" de todas as sessões em turno (chamado pelo tique de 15 s).
    public func verificarTravamentos() {
        var mudou = false
        for sessao in vigia.expirarAbandonadas(em: relogio()) {
            emissor.yield(.turnoSumiu(sessao: sessao))
            if reconciliarTravamento(de: sessao) { mudou = true }
        }
        for sessao in vigia.sessoesEmTurno where reconciliarTravamento(de: sessao) { mudou = true }
        if mudou { notificar() }
    }

    /// Entrega a decisão ao pedido que espera. Sem continuação (cartão de aviso), só remove a pendência.
    /// Id desconhecido ou já encerrado (expirou, abandonado): não faz nada.
    public func decidir(_ id: UUID, _ decisao: Decisao) {
        encerrar(id, com: decisao)
    }

    /// Solta o hook sem tirar o cartão: o pedido segue aberto no app do Claude. Sem pedido vivo, não faz nada.
    public func soltar(_ id: UUID) {
        soltarHook(id)
    }

    /// O operador escolheu um botão do app no pedido de permissão `own_initiative` (INA-F20): aprova o hook
    /// e troca o cartão, no mesmo lugar e com o mesmo id, por uma sessão sugerida que espera o `task_…`.
    /// Sem hook vivo (expirou, solto, decidido) ou pedido de outro tipo: não faz nada e devolve `false`.
    public func encomendar(_ id: UUID, _ botao: BotaoDoApp) -> Bool {
        guard let i = lista.firstIndex(where: { $0.id == id }), pedidoDeSessaoPropria(lista[i].evento) != nil,
            let continuacao = continuacoes.removeValue(forKey: id)
        else { return false }
        expiracoes.removeValue(forKey: id)?.cancel()
        lista[i].tipo = .sessaoSugerida
        lista[i].expiraEm = nil
        lista[i].encomenda = botao
        notificar()
        continuacao.resume(returning: .permitir)
        return true
    }

    /// A conexão do hook caiu. Pedido já solto não some por isso: o cartão sai pelos sinais do app ou por Dispensar.
    public func abandonar(_ id: UUID) {
        if lista.contains(where: { $0.id == id && ($0.soltoNoApp || $0.encomenda != nil) }) { return }
        let conhecido = continuacoes[id] != nil || lista.contains { $0.id == id }
        encerrar(id, com: .semDecisao)
        if !conhecido {
            // Pode ter chegado antes do `receber` do mesmo id (o socket chama os dois em tarefas soltas).
            let hoje = agora()
            let limite = hoje.addingTimeInterval(-esperaMaxima.emSegundos)
            abandonados = abandonados.filter { $0.value > limite }
            abandonados[id] = hoje
        }
    }

    // MARK: - Interno

    private func soltarHook(_ id: UUID) {
        expiracoes.removeValue(forKey: id)?.cancel()
        guard let continuacao = continuacoes.removeValue(forKey: id) else { return }
        if let i = lista.firstIndex(where: { $0.id == id }) {
            lista[i].soltoNoApp = true
            lista[i].expiraEm = nil
            notificar()
        }
        continuacao.resume(returning: .semDecisao)
    }

    private func encerrar(_ id: UUID, com decisao: Decisao) {
        if let travada = lista.first(where: { $0.id == id && $0.tipo == .sessaoTravada }) {
            vigia.ignorar(travada.sessao)
        }
        expiracoes.removeValue(forKey: id)?.cancel()
        let continuacao = continuacoes.removeValue(forKey: id)
        let antes = lista.count
        lista.removeAll { $0.id == id }
        if lista.count != antes { notificar() }
        continuacao?.resume(returning: decisao)
    }

    private func aplicarSemEspera(_ envelope: Envelope) {
        let evento = envelope.evento
        let codex = envelope.produtoEfetivo == .codex
        if codex, Self.cancelamParadaDoCodex.contains(evento.nome) { cancelarParada(de: evento.sessao) }
        // Decidir no app do Claude não derruba o hook (medido no 2.1.335, INA-F11). O pedido se fecha
        // pelo que vem depois: o lote de ferramentas do agente terminou (Permitir ou Negar) ou o turno acabou.
        let resolvidos: [UUID]
        switch evento.nome {
        case "PostToolBatch":
            resolvidos = lista.filter {
                $0.esperaResposta && $0.sessao == evento.sessao && $0.evento.agente == evento.agente
            }.map(\.id)
        case "Stop", "StopFailure":
            resolvidos = lista.filter { $0.esperaResposta && $0.sessao == evento.sessao }.map(\.id)
        case "Interrupt" where codex:
            resolvidos = lista.filter { $0.esperaResposta && $0.sessao == evento.sessao }.map(\.id)
        default:
            resolvidos = []
        }
        for id in resolvidos { encerrar(id, com: .semDecisao) }
        let antes = lista
        removerOfertas(evento, codex: codex)
        if !codex { tratarPedidoNoApp(envelope) }
        switch evento.nome {
        // `Stop` (fim de turno) não gera aviso: o cartão a cada turno incomodava (pedido do operador).
        case "Notification" where evento.tipoDeAviso == "idle_prompt":
            marcarParada(envelope)
        case "StopFailure":
            lista.append(criar(envelope, tipo: .turnoFalhou, criadaEm: agora(), expiraEm: nil))
        case "UserPromptSubmit":
            removerAvisos(da: evento.sessao)
            removerSoltos(da: evento.sessao)
            removerPerguntasNoApp(da: evento.sessao)
            lista.removeAll { $0.tipo == .sessaoSugerida && $0.sessao == evento.sessao }
        case "SessionEnd" where codex:
            // No Codex, `other` é o fim de verdade (fechou, arquivou, ociosa sem cliente).
            removerAvisos(da: evento.sessao)
            removerSoltos(da: evento.sessao)
            removerPerguntasNoApp(da: evento.sessao)
            lista.removeAll { $0.tipo == .sessaoSugerida && $0.sessao == evento.sessao }
        case "SessionEnd":
            if evento.motivo != "other" {
                removerAvisos(da: evento.sessao)
                lista.removeAll { $0.tipo == .sessaoSugerida && $0.sessao == evento.sessao }
            }
            removerSoltos(da: evento.sessao)
        case "PostToolUse" where codex:
            // O Codex não tem `PostToolBatch`: a ferramenta rodar é o sinal de que o pedido foi decidido no app.
            removerSoltos(da: evento.sessao)
            if evento.ehPerguntaDoCodex {
                lista.append(criar(envelope, tipo: .pergunta, criadaEm: agora(), expiraEm: nil))
            }
        case "Interrupt" where codex:
            removerPerguntasNoApp(da: evento.sessao)
        case "PreToolUse", "PostToolUse":
            tratarSessaoSugerida(envelope)
        default:
            break
        }
        if lista != antes { notificar() }
        // Depois da lista: o humor decide o `.respondeu` olhando as pendências que sobraram (a oferta sai no Stop).
        emitirSinal(evento, codex: codex)
        if codex, evento.nome == "Stop" { agendarParada(envelope) }
    }

    private static let cancelamParadaDoCodex: Set<String> = [
        "UserPromptSubmit", "PermissionRequest", "SessionStart", "SessionEnd", "Interrupt",
    ]

    private func cancelarParada(de sessao: String) {
        paradasAgendadas.removeValue(forKey: sessao)?.cancel()
    }

    /// Imita o `idle_prompt` do Claude: o cartão só sai se a sessão seguir parada depois da espera.
    private func agendarParada(_ envelope: Envelope) {
        let sessao = envelope.evento.sessao
        cancelarParada(de: sessao)
        paradasAgendadas[sessao] = Task { [esperaAteParada] in
            try? await Task.sleep(for: esperaAteParada)
            if Task.isCancelled { return }
            self.dispararParada(envelope)
        }
    }

    private func dispararParada(_ envelope: Envelope) {
        let sessao = envelope.evento.sessao
        paradasAgendadas.removeValue(forKey: sessao)
        // A pergunta aberta na ilha já diz que a sessão espera o operador.
        if !lista.contains(where: { $0.ehPerguntaNoApp && $0.sessao == sessao }) {
            marcarParada(envelope)
            notificar()
        }
        emissor.yield(.ficouParada(sessao: sessao))
    }

    private static let trocasNaMesmaJanela: Set<String> = ["clear", "compact"]

    private func emitirSinal(_ evento: EventoDeHook, codex: Bool) {
        switch evento.nome {
        case "UserPromptSubmit": emissor.yield(.pedidoEnviado(sessao: evento.sessao))
        case "Stop": emissor.yield(.respondeu(sessao: evento.sessao))
        case "StopFailure": emissor.yield(.falhou(sessao: evento.sessao))
        // clear e compact trocam de sessão na mesma janela: nada de oi.
        case "SessionStart" where !Self.trocasNaMesmaJanela.contains(evento.origem ?? ""):
            emissor.yield(.sessaoComecou(sessao: evento.sessao))
        case "Notification" where evento.tipoDeAviso == "idle_prompt": emissor.yield(.ficouParada(sessao: evento.sessao))
        // "other": o app desktop encerra processos ociosos; não é a sessão acabando.
        case "SessionEnd" where codex: emissor.yield(.sessaoTerminou(sessao: evento.sessao))
        case "SessionEnd" where evento.motivo != "other" && evento.motivo != "clear": emissor.yield(.sessaoTerminou(sessao: evento.sessao))
        default: break
        }
    }

    /// A oferta (`PreToolUse`) some quando o lote do agente acaba ou o turno termina; a de iniciativa
    /// própria (`PostToolUse`) fica até ser descartada, iniciada ou o operador voltar à sessão.
    private func removerOfertas(_ evento: EventoDeHook, codex: Bool) {
        switch evento.nome {
        case "PostToolBatch":
            lista.removeAll { ehOferta($0) && $0.sessao == evento.sessao && $0.evento.agente == evento.agente }
        case "Stop", "StopFailure", "Interrupt" where codex:
            lista.removeAll { (ehOferta($0) || esperaTarefa($0)) && $0.sessao == evento.sessao }
        default:
            break
        }
    }

    /// Encomenda aprovada cujo `PostToolUse` ainda não chegou.
    private func esperaTarefa(_ p: Pendencia) -> Bool { p.encomenda != nil && p.evento.nome == "PermissionRequest" }

    private func ehOferta(_ p: Pendencia) -> Bool { p.tipo == .sessaoSugerida && p.evento.nome == "PreToolUse" }

    private func tratarSessaoSugerida(_ envelope: Envelope) {
        let evento = envelope.evento
        guard evento.nome == "PostToolUse" || evento.ferramenta == ferramentaIniciarSessao else { return }
        if evento.nome == "PostToolUse" {
            // Dispensar a tarefa ou começar a sessão dela encerra a proposta de iniciativa própria.
            let fechada: String?
            switch evento.ferramenta {
            case ferramentaDispensarTarefa: fechada = campoTexto(evento.entrada, "task_id")
            case ferramentaIniciarSessao: fechada = campoTexto(evento.entrada, "proposal_id")
            default: fechada = nil
            }
            if let fechada {
                lista.removeAll {
                    $0.tipo == .sessaoSugerida && $0.sessao == evento.sessao
                        && propostaDeSessao($0.evento)?.tarefa == fechada
                }
            }
        }
        if evento.nome == "PostToolUse", evento.ferramenta == ferramentaIniciarSessao,
            campoTexto(evento.entrada, "initiation") == "own_initiative",
            let i = lista.firstIndex(where: {
                esperaTarefa($0) && $0.sessao == evento.sessao
                    && pedidoDeSessaoPropria($0.evento) == campoTexto(evento.entrada, "title")
            })
        {
            // Resposta da encomenda: com `task_…` o mesmo cartão passa a levar a tarefa; recusada, sai.
            if propostaDeSessao(evento) != nil {
                lista[i].evento = evento
            } else {
                lista.remove(at: i)
            }
            return
        }
        guard let proposta = propostaDeSessao(evento) else { return }
        let repetida = lista.contains {
            guard $0.tipo == .sessaoSugerida, $0.sessao == evento.sessao,
                let existente = propostaDeSessao($0.evento)
            else { return false }
            return proposta.tarefa != nil ? existente.tarefa == proposta.tarefa : ehOferta($0) && existente.titulo == proposta.titulo
        }
        if !repetida { lista.append(criar(envelope, tipo: .sessaoSugerida, criadaEm: agora(), expiraEm: nil)) }
    }

    /// Chave da chamada de ferramenta: o `tool_use_id`, ou sessão + agente quando ele falta.
    private static func chaveDaChamada(_ e: EventoDeHook) -> String {
        e.idDaFerramenta ?? "\(e.sessao)\u{0}\(e.agente ?? "")"
    }

    /// INA-F69: o diálogo do app não passa pelo `PermissionRequest`; só o `PreToolUse` (antes) e o
    /// `PostToolUse` (depois do clique) chegam. O cartão nasce depois da espera e sai quando a chamada
    /// acaba, o lote do agente acaba, o turno acaba ou o operador volta à sessão.
    private func tratarPedidoNoApp(_ envelope: Envelope) {
        let evento = envelope.evento
        let fechar: (@escaping (EventoDeHook) -> Bool) -> Void = { condicao in
            for (chave, agendado) in self.pedidosAgendados where condicao(agendado.evento) {
                agendado.tarefa.cancel()
                self.pedidosAgendados.removeValue(forKey: chave)
            }
            self.lista.removeAll { $0.tipo == .pedidoNoApp && condicao($0.evento) }
        }
        let mesmaSessao: (EventoDeHook) -> Bool = { $0.sessao == evento.sessao }
        switch evento.nome {
        case "PreToolUse" where evento.ferramenta == ferramentaControleDaTela:
            let chave = Self.chaveDaChamada(evento)
            pedidosAgendados[chave]?.tarefa.cancel()
            let tarefa = Task { [esperaAtePedidoNoApp] in
                try? await Task.sleep(for: esperaAtePedidoNoApp)
                if Task.isCancelled { return }
                self.mostrarPedidoNoApp(envelope, chave: chave)
            }
            pedidosAgendados[chave] = (evento, tarefa)
        case "PostToolUse", "PostToolUseFailure":
            let chave = Self.chaveDaChamada(evento)
            fechar { mesmaSessao($0) && Self.chaveDaChamada($0) == chave }
        case "PostToolBatch":
            fechar { mesmaSessao($0) && $0.agente == evento.agente }
        case "Stop", "StopFailure", "UserPromptSubmit":
            fechar(mesmaSessao)
        case "SessionEnd" where evento.motivo != "other":
            fechar(mesmaSessao)
        default:
            break
        }
    }

    private func mostrarPedidoNoApp(_ envelope: Envelope, chave: String) {
        guard pedidosAgendados.removeValue(forKey: chave) != nil else { return }
        lista.append(criar(envelope, tipo: .pedidoNoApp, criadaEm: agora(), expiraEm: nil))
        notificar()
    }

    private func marcarParada(_ envelope: Envelope) {
        lista.removeAll { $0.tipo == .sessaoParada && $0.sessao == envelope.evento.sessao }
        var parada = criar(envelope, tipo: .sessaoParada, criadaEm: agora(), expiraEm: nil)
        // O `idle_prompt` do Claude não traz a última fala (INA-F52); o `Stop` do Codex traz.
        if parada.evento.ultimaMensagem == nil {
            parada.evento.ultimaMensagem = ultimaMensagemDoTranscript(parada.evento.transcricao)
        }
        lista.append(parada)
    }

    private func removerAvisos(da sessao: String) {
        lista.removeAll { ($0.tipo == .sessaoParada || $0.tipo == .turnoFalhou) && $0.sessao == sessao }
    }

    /// Pedido vivo não sai por estes eventos; o solto sim (o operador seguiu em frente ou a sessão acabou).
    private func removerSoltos(da sessao: String) {
        lista.removeAll { $0.esperaResposta && $0.soltoNoApp && $0.sessao == sessao }
    }

    private func removerPerguntasNoApp(da sessao: String) {
        lista.removeAll { $0.ehPerguntaNoApp && $0.sessao == sessao }
    }

    private func criar(_ envelope: Envelope, tipo: Pendencia.Tipo, criadaEm: Date, expiraEm: Date?) -> Pendencia {
        Pendencia(
            id: envelope.id, tipo: tipo, sessao: envelope.evento.sessao,
            sessaoDoApp: envelope.sessaoDoApp, pasta: envelope.evento.pasta,
            evento: envelope.evento, criadaEm: criadaEm, expiraEm: expiraEm,
            produto: envelope.produtoEfetivo)
    }

    /// Põe o cartão da sessão de acordo com a vigia; pedido de permissão ou pergunta aberto na ilha o segura.
    /// Devolve `true` se a lista mudou (quem chama notifica).
    private func reconciliarTravamento(de sessao: String) -> Bool {
        let esperaOperador = lista.contains { ($0.tipo == .permissao || $0.tipo == .pergunta) && $0.sessao == sessao }
        let motivo = esperaOperador ? nil : vigia.alarme(de: sessao, em: relogio())
        defer { if !vigia.sessoesEmTurno.contains(sessao) { ultimosEnvelopes.removeValue(forKey: sessao) } }
        let i = lista.firstIndex { $0.tipo == .sessaoTravada && $0.sessao == sessao }
        switch (motivo, i) {
        case (nil, nil):
            return false
        case (nil, let i?):
            lista.remove(at: i)
            return true
        case (let motivo?, let i?):
            guard lista[i].motivoDoTravamento != motivo else { return false }
            lista[i].motivoDoTravamento = motivo
            return true
        case (let motivo?, nil):
            guard let ultimo = ultimosEnvelopes[sessao] else { return false }
            var cartao = criar(
                Envelope(id: UUID(), evento: ultimo.evento, sessaoDoApp: ultimo.sessaoDoApp, produto: ultimo.produto),
                tipo: .sessaoTravada, criadaEm: agora(), expiraEm: nil)
            cartao.motivoDoTravamento = motivo
            lista.append(cartao)
            return true
        }
    }

    /// Enquanto houver sessão em turno, confere o silêncio a cada `intervaloDoTique`.
    private func ligarTique() {
        guard tique == nil, !vigia.sessoesEmTurno.isEmpty else { return }
        tique = Task { [weak self, intervaloDoTique] in
            while !Task.isCancelled {
                try? await Task.sleep(for: intervaloDoTique, clock: .suspending)
                guard let self, !Task.isCancelled, await self.passoDoTique() else { return }
            }
        }
    }

    private func passoDoTique() -> Bool {
        verificarTravamentos()
        guard vigia.sessoesEmTurno.isEmpty else { return true }
        tique = nil
        return false
    }

    private func notificar() {
        for continuacao in observadores.values { continuacao.yield(lista) }
    }

    private func removerObservador(_ chave: UUID) {
        observadores.removeValue(forKey: chave)
    }
}

private extension Duration {
    var emSegundos: TimeInterval {
        let c = components
        return TimeInterval(c.seconds) + TimeInterval(c.attoseconds) / 1e18
    }
}

private extension Pendencia {
    /// Pedido que segura um hook à espera da decisão.
    var esperaResposta: Bool { (tipo == .permissao || tipo == .pergunta) && evento.esperaResposta }
}
