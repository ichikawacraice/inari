import Foundation

/// Valores que decidem quando uma sessão parece travada ou em laço.
public struct LimitesDeTravamento: Sendable, Equatable {
    /// Segundos sem nenhum evento da sessão.
    public var silencio: TimeInterval
    /// Segundos somados ao prazo declarado de um comando.
    public var folgaDeComando: TimeInterval
    /// Rodadas iguais seguidas que acusam laço.
    public var repeticoes: Int
    /// Segundos máximos entre o início da 1ª e o da última das `repeticoes` rodadas iguais mais recentes.
    public var janelaDeRepeticao: TimeInterval
    /// Segundos sem nenhum evento (além do prazo das ferramentas abertas) para dar o turno como sumido.
    public var abandono: TimeInterval

    public init(
        silencio: TimeInterval = 600, folgaDeComando: TimeInterval = 60, repeticoes: Int = 5,
        janelaDeRepeticao: TimeInterval = 300, abandono: TimeInterval = 3600
    ) {
        self.silencio = silencio
        self.folgaDeComando = folgaDeComando
        self.repeticoes = repeticoes
        self.janelaDeRepeticao = janelaDeRepeticao
        self.abandono = abandono
    }
}

public enum MotivoDeTravamento: Sendable, Equatable {
    case semProgresso(minutos: Int)
    case mesmaAcao(ferramenta: String, vezes: Int)
    case mesmoErro(erro: String, vezes: Int)

    /// Frase do corpo do cartão.
    public var frase: String {
        switch self {
        case .semProgresso(let minutos):
            return tr("Nenhum passo novo há \(minutos) min.", "No new step for \(minutos) min.")
        case .mesmaAcao(let ferramenta, let vezes):
            return tr(
                "Repetiu \(ferramenta) com a mesma entrada \(vezes) vezes seguidas.",
                "Repeated \(ferramenta) with the same input \(vezes) times in a row.")
        case .mesmoErro(let erro, let vezes):
            let linha = erro.split(separator: "\n", omittingEmptySubsequences: false).first.map(String.init) ?? ""
            let corte = linha.count > 80 ? String(linha.prefix(80)) + "…" : linha
            return tr(
                "O mesmo erro \(vezes) vezes seguidas: \(corte)", "The same error \(vezes) times in a row: \(corte)")
        }
    }
}

/// Decide, só com os eventos dos hooks e instantes injetados, se uma sessão em turno parece travada:
/// silêncio longo, mesma ação ou mesmo erro repetidos (INA-F51).
public struct VigiaDeTravamento: Sendable {
    private let limites: LimitesDeTravamento
    private var sessoes: [String: Estado] = [:]

    public init(limites: LimitesDeTravamento = .init()) {
        self.limites = limites
    }

    /// Sessões com turno em andamento, em ordem alfabética.
    public var sessoesEmTurno: [String] {
        sessoes.filter { $0.value.emTurno }.keys.sorted()
    }

    public mutating func registrar(_ evento: EventoDeHook, produto: Produto, em t: TimeInterval) {
        let ehFerramenta = Self.eventosDeFerramenta.contains(evento.nome)
        let ehPrompt = evento.nome == "UserPromptSubmit"
        guard sessoes[evento.sessao] != nil || ehFerramenta || ehPrompt else { return }
        var estado = sessoes[evento.sessao] ?? Estado()
        defer { sessoes[evento.sessao] = estado }

        if ehPrompt {
            estado = Estado(viuPreToolUse: estado.viuPreToolUse)
            estado.emTurno = true
            estado.ultimoEvento = t
            return
        }
        if Self.acabaOTurno(evento) {
            estado.encerrarTurno()
            estado.ultimoEvento = t
            return
        }
        estado.ultimoEvento = t
        guard ehFerramenta else { return }
        estado.emTurno = true
        let agente = evento.agente ?? ""
        switch evento.nome {
        case "PreToolUse":
            estado.viuPreToolUse = true
            let ferramenta = evento.ferramenta ?? ""
            estado.abrir(ferramenta: ferramenta, id: evento.idDaFerramenta, em: t, folga: folga(evento, produto))
            estado.rodadas[agente, default: Rodada(inicio: t)].acoes.insert(Self.acao(evento))
        case "PostToolUse":
            estado.fechar(ferramenta: evento.ferramenta ?? "", id: evento.idDaFerramenta)
            estado.rodadas[agente, default: Rodada(inicio: t)].sucesso = true
            if produto == .codex { estado.fecharRodada(agente, limites) }
        case "PostToolUseFailure":
            estado.fechar(ferramenta: evento.ferramenta ?? "", id: evento.idDaFerramenta)
            estado.rodadas[agente, default: Rodada(inicio: t)].erros.insert(evento.erro ?? "")
        case "PostToolBatch":
            if produto == .claude { estado.fecharRodada(agente, limites) }
        default:
            break
        }
    }

    /// Ignora a sessão até o próximo `UserPromptSubmit`, haja alarme ou não.
    public mutating func ignorar(_ sessao: String) {
        sessoes[sessao, default: Estado()].ignorada = true
    }

    /// Encerra o turno das sessões sem evento há mais de `abandono` (processo morto sem `Stop`) e as devolve em
    /// ordem alfabética. Espera sem prazo aberta (pergunta ao operador) nunca expira.
    public mutating func expirarAbandonadas(em t: TimeInterval) -> [String] {
        var expiradas: [String] = []
        for sessao in sessoesEmTurno {
            guard let estado = sessoes[sessao], !estado.abertas.contains(where: { $0.folga == nil }) else { continue }
            let limite = estado.abertas.reduce(estado.ultimoEvento + limites.abandono) {
                max($0, $1.inicio + ($1.folga ?? 0))
            }
            guard t > limite else { continue }
            sessoes[sessao]?.encerrarTurno()
            expiradas.append(sessao)
        }
        return expiradas
    }

    public func alarme(de sessao: String, em t: TimeInterval) -> MotivoDeTravamento? {
        guard let estado = sessoes[sessao], estado.emTurno, !estado.ignorada else { return nil }
        let agentes = estado.contagens.keys.sorted()
        for agente in agentes {
            if let c = estado.contagens[agente], let erro = c.alarmeDeErro {
                return .mesmoErro(erro: erro, vezes: c.erros)
            }
        }
        for agente in agentes {
            if let c = estado.contagens[agente], let ferramenta = c.alarmeDeAcao {
                return .mesmaAcao(ferramenta: ferramenta, vezes: c.acoes)
            }
        }
        // Sem `PreToolUse` (hooks de antes do INA-F51) não se sabe se um comando longo roda: silêncio não alarma.
        guard estado.viuPreToolUse, !estado.abertas.contains(where: { $0.folga == nil }) else { return nil }
        let limite = estado.abertas.reduce(estado.ultimoEvento + limites.silencio) {
            max($0, $1.inicio + ($1.folga ?? 0))
        }
        guard t > limite else { return nil }
        return .semProgresso(minutos: Int((t - estado.ultimoEvento) / 60))
    }

    // MARK: - Interno

    private static let eventosDeFerramenta: Set<String> = [
        "PreToolUse", "PostToolUse", "PostToolUseFailure", "PostToolBatch", "PermissionRequest",
    ]
    private static let esperasDeSempre: Set<String> = [
        "AskUserQuestion", "ExitPlanMode", "EnterPlanMode", "mcp__ccd_session__start_session",
        "mcp__computer-use__request_access", "mcp__computer-use__request_full_control",
    ]
    private static let esperasDoCodex: Set<String> = ["wait", "wait_agent", "sleep"]

    private static func acabaOTurno(_ e: EventoDeHook) -> Bool {
        switch e.nome {
        case "Stop", "StopFailure", "SessionEnd", "Interrupt": true
        case "Notification": e.tipoDeAviso == "idle_prompt"
        case "PostToolUseFailure": e.interrompido == true
        default: false
        }
    }

    /// Ferramenta + entrada em JSON de chaves ordenadas.
    private static func acao(_ e: EventoDeHook) -> String {
        let codificador = JSONEncoder()
        codificador.outputFormatting = [.sortedKeys]
        let json = e.entrada.flatMap { try? codificador.encode($0) }.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        return (e.ferramenta ?? "") + "\u{0}" + json
    }

    /// Segundos além do início em que a ferramenta ainda é esperada; `nil` = espera sem prazo.
    private func folga(_ e: EventoDeHook, _ produto: Produto) -> TimeInterval? {
        let nome = e.ferramenta ?? ""
        if Self.esperasDeSempre.contains(nome) || nome.hasPrefix("request_user_input") { return nil }
        if produto == .codex, Self.esperasDoCodex.contains(nome) { return nil }
        guard case .objeto(let entrada)? = e.entrada else {
            return nome == "Bash" ? 120 + limites.folgaDeComando : 0
        }
        if nome == "Bash", case .booleano(true)? = entrada["run_in_background"] { return 0 }
        for campo in ["timeout", "timeout_ms", "wait_for_output_ms"] {
            if case .numero(var ms)? = entrada[campo] {
                if nome == "Bash", campo == "timeout" { ms = min(ms, 600_000) }
                return ms / 1000 + limites.folgaDeComando
            }
        }
        return nome == "Bash" ? 120 + limites.folgaDeComando : 0
    }

    private struct Aberta {
        var chave: String
        var ferramenta: String
        var inicio: TimeInterval
        var folga: TimeInterval?
    }

    private struct Rodada {
        var inicio: TimeInterval
        var acoes: Set<String> = []
        var erros: Set<String> = []
        var sucesso = false

        var vazia: Bool { acoes.isEmpty && erros.isEmpty && !sucesso }
    }

    /// Repetições de um agente: rodadas fechadas seguidas com o mesmo conjunto.
    private struct Contagem {
        var ultimasAcoes: Set<String>?
        var acoes = 0
        /// Início das últimas rodadas iguais (no máximo `repeticoes`): a janela desliza com elas.
        var inicios: [TimeInterval] = []
        var alarmeDeAcao: String?
        var ultimosErros: Set<String>?
        var erros = 0
        var alarmeDeErro: String?
    }

    private struct Estado {
        var emTurno = false
        var ignorada = false
        /// Já chegou um `PreToolUse` desta sessão: os hooks de toda ferramenta estão instalados.
        var viuPreToolUse = false
        var ultimoEvento: TimeInterval = 0
        var abertas: [Aberta] = []
        var contadorSemId = 0
        var rodadas: [String: Rodada] = [:]
        var contagens: [String: Contagem] = [:]

        mutating func encerrarTurno() {
            emTurno = false
            abertas = []
            rodadas = [:]
            contagens = [:]
        }

        mutating func abrir(ferramenta: String, id: String?, em t: TimeInterval, folga: TimeInterval?) {
            let chave: String
            if let id { chave = id } else {
                contadorSemId += 1
                chave = "\(ferramenta)#\(contadorSemId)"
            }
            abertas.append(Aberta(chave: chave, ferramenta: ferramenta, inicio: t, folga: folga))
        }

        mutating func fechar(ferramenta: String, id: String?) {
            let indice = id.map { id in abertas.firstIndex { $0.chave == id } }
                ?? abertas.firstIndex { $0.ferramenta == ferramenta }
            if let indice { abertas.remove(at: indice) }
        }

        mutating func fecharRodada(_ agente: String, _ limites: LimitesDeTravamento) {
            guard let rodada = rodadas.removeValue(forKey: agente), !rodada.vazia else { return }
            var c = contagens[agente] ?? Contagem()
            if !rodada.acoes.isEmpty {
                if c.ultimasAcoes == rodada.acoes {
                    c.acoes += 1
                } else {
                    c.ultimasAcoes = rodada.acoes
                    c.acoes = 1
                    c.inicios = []
                    c.alarmeDeAcao = nil
                }
                c.inicios = Array((c.inicios + [rodada.inicio]).suffix(limites.repeticoes))
                if c.alarmeDeAcao == nil, c.acoes >= limites.repeticoes, let primeira = c.inicios.first,
                    rodada.inicio - primeira <= limites.janelaDeRepeticao {
                    c.alarmeDeAcao = rodada.acoes.compactMap { $0.split(separator: "\u{0}", omittingEmptySubsequences: false).first }
                        .map(String.init).min() ?? ""
                }
            }
            if rodada.sucesso || rodada.erros.isEmpty {
                c.ultimosErros = nil
                c.erros = 0
                c.alarmeDeErro = nil
            } else {
                if c.ultimosErros == rodada.erros {
                    c.erros += 1
                } else {
                    c.ultimosErros = rodada.erros
                    c.erros = 1
                    c.alarmeDeErro = nil
                }
                if c.erros >= limites.repeticoes { c.alarmeDeErro = rodada.erros.min() }
            }
            contagens[agente] = c
        }
    }
}
