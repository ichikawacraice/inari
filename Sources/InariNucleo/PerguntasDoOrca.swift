import Foundation

/// Origem dos cartões que vêm das sessões do Orca (lidas pelo `orca agent list`), sem hook nenhum.
public let origemDoOrca = "orca"

/// Uma sessão (chat ou terminal) que o `orca agent list --json` lista.
public struct AgenteDoOrca: Sendable, Equatable, Decodable {
    public let orcaSessionId: String
    /// `chat` ou `terminal`.
    public let kind: String
    public let agent: String?
    /// `working`, `blocked`, `waiting` ou `done`.
    public let state: String
    public let title: String?
    public let workspace: String?
    public let repo: String?
    public let lastAssistantMessage: String?
    /// Milissegundos desde 1970.
    public let updatedAt: Double
    /// `<repo-id>::<pasta>`: abre o workspace no Orca (`orca worktree activate --worktree id:…`).
    public let worktreeId: String?

    public init(
        orcaSessionId: String, kind: String, agent: String?, state: String, title: String?, workspace: String?,
        repo: String?, lastAssistantMessage: String?, updatedAt: Double, worktreeId: String? = nil
    ) {
        self.worktreeId = worktreeId
        self.orcaSessionId = orcaSessionId
        self.kind = kind
        self.agent = agent
        self.state = state
        self.title = title
        self.workspace = workspace
        self.repo = repo
        self.lastAssistantMessage = lastAssistantMessage
        self.updatedAt = updatedAt
    }

    /// `blocked` e `waiting`: a sessão parou num pedido da própria interface do Orca (permissão, pergunta).
    public var esperaNoOrca: Bool { state == "blocked" || state == "waiting" }
    public var atualizadoEm: Date { Date(timeIntervalSince1970: updatedAt / 1000) }
    /// Muda a cada turno: a mesma sessão com outra pergunta vira outro cartão.
    public var idDoCartao: String { "orca-\(orcaSessionId)-\(Int(updatedAt))" }

    /// O mesmo agente com outro estado: o `list` guarda `blocked` de terminal que já fechou, o `read` não.
    public func comEstado(_ novo: String) -> AgenteDoOrca {
        AgenteDoOrca(
            orcaSessionId: orcaSessionId, kind: kind, agent: agent, state: novo, title: title, workspace: workspace,
            repo: repo, lastAssistantMessage: lastAssistantMessage, updatedAt: updatedAt, worktreeId: worktreeId)
    }
}

/// `nil` se a saída não é a resposta `ok` do `orca agent list --json`.
public func agentesDoOrca(_ dados: Data) -> [AgenteDoOrca]? {
    struct Lista: Decodable {
        struct Resultado: Decodable { let agents: [AgenteDoOrca] }
        let ok: Bool
        let result: Resultado?
    }
    guard let lista = try? JSONDecoder().decode(Lista.self, from: dados), lista.ok else { return nil }
    return lista.result?.agents
}

/// O texto da última mensagem do assistente no `orca agent read --json`; o `list` corta e achata a mensagem.
public func ultimaMensagemDoOrca(_ dados: Data) -> String? { leituraDoOrca(dados)?.mensagem }

/// O que o `orca agent read --json` diz da sessão: o estado do transcript e a última fala com texto.
public struct LeituraDoAgente: Sendable, Equatable {
    public let estado: String?
    public let mensagem: String?
}

public func leituraDoOrca(_ dados: Data) -> LeituraDoAgente? {
    struct Leitura: Decodable {
        struct Resultado: Decodable {
            struct Entrada: Decodable { let kind: String; let role: String?; let text: String? }
            let entries: [Entrada]
            let state: String?
        }
        let ok: Bool
        let result: Resultado?
    }
    guard let leitura = try? JSONDecoder().decode(Leitura.self, from: dados), leitura.ok else { return nil }
    let texto = leitura.result?.entries.last {
        $0.kind == "message" && $0.role == "assistant" && !($0.text ?? "").isEmpty
    }?.text
    return LeituraDoAgente(estado: leitura.result?.state, mensagem: texto)
}

/// A parte de uma mensagem que pergunta algo ao operador.
public struct TrechoDaPergunta: Sendable, Equatable {
    /// Os títulos das perguntas marcadas (`❓ Q1 · título`), juntos; `nil` sem marca.
    public let titulo: String?
    public let corpo: String
    public let recomendacao: String?
    /// A recomendação veio de `Recommend:`: a resposta "seguir" sai em inglês.
    public var recomendacaoEmIngles = false

    /// Como a resposta cita a pergunta: o título marcado ou o começo da pergunta.
    public var referencia: String {
        if let titulo { return titulo }
        let linha = corpo.split(separator: "\n").first.map(String.init) ?? corpo
        return linha.count > 120 ? linha.prefix(119) + "…" : linha
    }
}

/// Cada pergunta marcada com ❓ vira um trecho, com a própria recomendação; sem marca, o trecho único (ou nenhum).
public func perguntasDaMensagem(_ mensagem: String) -> [TrechoDaPergunta] {
    let linhas = mensagem.components(separatedBy: "\n")
    let inicios = linhas.indices.filter { marcaPergunta(linhas[$0]) }
    guard inicios.count > 1 else { return trechoDaPergunta(mensagem).map { [$0] } ?? [] }
    return inicios.enumerated().compactMap { k, inicio in
        let fim = k + 1 < inicios.count ? inicios[k + 1] : linhas.endIndex
        return trechoDaPergunta(linhas[inicio..<fim].joined(separator: "\n"))
    }
}

/// O texto que vai à sessão: sempre cita a pergunta; "seguir a recomendação" diz qual, no idioma dela.
public func respostaComReferencia(_ texto: String, trecho: TrechoDaPergunta, seguiu: Bool) -> String {
    if seguiu, let recomendacao = trecho.recomendacao {
        return trecho.recomendacaoEmIngles
            ? "\(trecho.referencia): go with your recommendation — \(recomendacao)"
            : "\(trecho.referencia): sigo a sua recomendação — \(recomendacao)"
    }
    return "\(trecho.referencia): \(texto)"
}

/// Acha a pergunta no fim da mensagem: o bloco marcado com ❓ ou, sem marca, um dos dois últimos parágrafos
/// terminando em `?`. `nil` quando a mensagem só informa.
public func trechoDaPergunta(_ mensagem: String) -> TrechoDaPergunta? {
    let linhas = mensagem.components(separatedBy: "\n")
    let corpo: String
    var titulos: [String] = []
    if let inicio = linhas.firstIndex(where: marcaPergunta) {
        let trecho = linhas[inicio...]
        corpo = trecho.map { limparMarkdown($0).replacingOccurrences(of: "❓", with: "").trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }.joined(separator: "\n")
        titulos = trecho.filter(marcaPergunta).map { linha in
            limparMarkdown(linha).replacingOccurrences(of: "❓", with: "").trimmingCharacters(in: .whitespaces)
        }
    } else {
        let paragrafos = mensagem.components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let fim = paragrafos.suffix(2)
        guard let i = fim.firstIndex(where: terminaEmPergunta) else { return nil }
        corpo = paragrafos[i...].joined(separator: "\n\n").components(separatedBy: "\n").map(limparMarkdown)
            .joined(separator: "\n")
    }
    let achada = linhas.lazy.map(limparMarkdown).compactMap { linha -> (String, Bool)? in
        let ingles = linha.range(of: "Recomendo:") == nil
        guard let r = linha.range(of: "Recomendo:") ?? linha.range(of: "Recommend:") else { return nil }
        let resto = linha[r.upperBound...].trimmingCharacters(in: .whitespaces)
        return resto.isEmpty ? nil : (resto, ingles)
    }.last
    return TrechoDaPergunta(
        titulo: titulos.isEmpty ? nil : titulos.joined(separator: " · "),
        corpo: String(corpo.prefix(limiteDoCorpo)), recomendacao: achada?.0, recomendacaoEmIngles: achada?.1 ?? false)
}

private let limiteDoCorpo = 900

/// A linha abre uma pergunta só com o ❓ no começo (depois de `>`, `**`, `#`, `-`): citado no meio do texto, não conta.
private func marcaPergunta(_ linha: String) -> Bool {
    limparMarkdown(linha).drop { "*#-• ".contains($0) }.hasPrefix("❓")
}

private func terminaEmPergunta(_ paragrafo: String) -> Bool {
    let semFecho = paragrafo.trimmingCharacters(in: CharacterSet(charactersIn: "*_)\"' \n"))
    return semFecho.hasSuffix("?")
}

/// Tira `>`, `-`, `**` e espaços das pontas; o cartão mostra texto puro.
private func limparMarkdown(_ linha: String) -> String {
    var s = linha.trimmingCharacters(in: .whitespaces)
    while s.hasPrefix(">") { s = String(s.dropFirst()).trimmingCharacters(in: .whitespaces) }
    if s == "---" { return "" }
    if s.hasPrefix("- ") { s = "• " + s.dropFirst(2) }
    return s.replacingOccurrences(of: "**", with: "")
}

/// Só entram sessões mexidas neste prazo: pergunta de uma semana atrás já não espera ninguém.
public let janelaDoOrca: TimeInterval = 3 * 24 * 3600

/// O cartão de uma sessão do Orca, ou `nil` se ela não espera o operador.
/// `mensagem` é a última mensagem inteira (do `orca agent read`); sem ela vale a cortada do `list`.
public func cartaoDoOrca(_ a: AgenteDoOrca, mensagem: String?, agora: Date) -> CartaoDaCaixa? {
    perguntasDoOrca(a, mensagem: mensagem, agora: agora).first?.cartao
}

/// Um cartão do Orca e como a resposta a ele cita a pergunta.
public struct PerguntaDoOrca: Sendable, Equatable {
    public let cartao: CartaoDaCaixa
    /// A pergunta de onde o cartão saiu; `nil` no cartão de espera sem pergunta legível.
    public let trecho: TrechoDaPergunta?
}

/// Os cartões de uma sessão: um por pergunta marcada (ids `…-q1`, `…-q2` depois da primeira); esperando no Orca, um só.
public func perguntasDoOrca(_ a: AgenteDoOrca, mensagem: String?, agora: Date) -> [PerguntaDoOrca] {
    guard agora.timeIntervalSince(a.atualizadoEm) < janelaDoOrca else { return [] }
    let projeto = a.repo ?? a.workspace
    let sessao = a.title?.isEmpty == false ? a.title! : (a.agent ?? "Orca")
    if a.esperaNoOrca {
        let espera = tr("Esperando você no Orca (permissão ou pergunta na tela da sessão).",
                        "Waiting for you in Orca (a permission or question on the session's screen).")
        let trecho = (mensagem ?? a.lastAssistantMessage).flatMap(trechoDaPergunta)
        let ultima = (mensagem ?? a.lastAssistantMessage).map { String(limparMarkdown($0).suffix(400)) }
        let cartao = CartaoDaCaixa(
            id: a.idDoCartao, origem: origemDoOrca, titulo: trecho?.titulo.map { "\(sessao) · \($0)" } ?? sessao,
            corpo: [espera, trecho?.corpo ?? ultima].compactMap { $0 }.joined(separator: "\n\n"),
            seNaoDecidir: nil, recomendacao: trecho?.recomendacao, projeto: projeto, resposta: .aviso,
            criadoEm: a.atualizadoEm, expiraEm: nil)
        return [PerguntaDoOrca(cartao: cartao, trecho: trecho)]
    }
    guard a.state == "done", let texto = mensagem ?? a.lastAssistantMessage else { return [] }
    // Terminal não recebe texto pelo `orca agent send`: o cartão só avisa.
    let resposta: FormaDaResposta = a.kind == "chat" ? .texto(padrao: nil) : .aviso
    return perguntasDaMensagem(texto).enumerated().map { k, trecho in
        let cartao = CartaoDaCaixa(
            id: k == 0 ? a.idDoCartao : "\(a.idDoCartao)-q\(k)", origem: origemDoOrca,
            titulo: trecho.titulo.map { "\(sessao) · \($0)" } ?? sessao,
            corpo: trecho.corpo, seNaoDecidir: nil, recomendacao: trecho.recomendacao, projeto: projeto,
            resposta: resposta, criadoEm: a.atualizadoEm, expiraEm: nil)
        return PerguntaDoOrca(cartao: cartao, trecho: trecho)
    }
}

/// O `orca` do app instalado ou do `PATH`; `nil` sem Orca.
public func localizarOrca(
    caminhos: [String] = ["/Applications/Orca.app/Contents/Resources/bin/orca"],
    path: String? = ProcessInfo.processInfo.environment["PATH"]
) -> URL? {
    let doPath = (path ?? "").split(separator: ":").map { "\($0)/orca" }
    return (caminhos + doPath).first { FileManager.default.isExecutableFile(atPath: $0) }
        .map { URL(fileURLWithPath: $0) }
}

/// Chama o `orca` sem shell. Lê a lista, a última mensagem de uma sessão e manda a resposta.
public struct ClienteDoOrca: Sendable {
    public let executavel: URL

    public init(executavel: URL) { self.executavel = executavel }

    public func agentes() async -> [AgenteDoOrca]? {
        guard case let .terminou(0, saida) = await executarComPrazo(
            executavel, ["agent", "list", "--json"], prazo: .seconds(15))
        else { return nil }
        return agentesDoOrca(saida)
    }

    public func ler(_ id: String) async -> LeituraDoAgente? {
        guard case let .terminou(0, saida) = await executarComPrazo(
            executavel, ["agent", "read", id, "--limit", "6", "--json"], prazo: .seconds(15))
        else { return nil }
        return leituraDoOrca(saida)
    }

    /// Abre um agente novo no workspace com o pedido, sem tirar o foco do que está na tela.
    public func lancar(_ texto: String, worktree: String, agente: String) async -> Bool {
        guard case .terminou(0, _) = await executarComPrazo(
            executavel,
            ["agent", "launch", "--agent", agente, "--worktree", "id:\(worktree)", "--prompt", texto, "--json"],
            prazo: .seconds(60))
        else { return false }
        return true
    }

    /// Traz o Orca para a frente já no workspace da sessão; `false` se o Orca recusou (workspace apagado).
    public func abrir(worktree: String) async -> Bool {
        guard case .terminou(0, _) = await executarComPrazo(
            executavel, ["worktree", "activate", "--worktree", "id:\(worktree)", "--json"], prazo: .seconds(15))
        else { return false }
        return true
    }

    /// `true` quando o chat aceitou a mensagem (não quer dizer que o agente já leu).
    public func enviar(_ texto: String, para id: String) async -> Bool {
        guard case .terminou(0, _) = await executarComPrazo(
            executavel, ["agent", "send", id, texto, "--json"], prazo: .seconds(30))
        else { return false }
        return true
    }
}

/// Um projeto do Orca na aba Sessões: as sessões dele, da que espera você à concluída mais antiga.
public struct GrupoDoOrca: Sendable, Equatable, Identifiable {
    public var id: String { projeto.lowercased() }
    public let projeto: String
    public let agentes: [AgenteDoOrca]
}

/// Concluídas há mais que isto saem da aba; as que esperam ou trabalham ficam sempre.
public let janelaDasSessoesDoOrca: TimeInterval = 24 * 3600

/// Por projeto (`repo`, senão `workspace`); dentro, esperando → trabalhando → concluída, e a mais recente antes.
/// Os grupos seguem a sessão mais urgente de cada um e depois o nome.
public func gruposDoOrca(_ agentes: [AgenteDoOrca], agora: Date) -> [GrupoDoOrca] {
    func ordem(_ a: AgenteDoOrca) -> Int { a.esperaNoOrca ? 0 : a.state == "working" ? 1 : 2 }
    let vivos = agentes.filter {
        ordem($0) < 2 || agora.timeIntervalSince($0.atualizadoEm) <= janelaDasSessoesDoOrca
    }
    let porProjeto = Dictionary(grouping: vivos) { $0.repo ?? $0.workspace ?? "Orca" }
    return porProjeto.map { projeto, lista in
        GrupoDoOrca(projeto: projeto, agentes: lista.sorted { (ordem($0), -$0.updatedAt) < (ordem($1), -$1.updatedAt) })
    }.sorted {
        (ordem($0.agentes[0]), $0.projeto.lowercased()) < (ordem($1.agentes[0]), $1.projeto.lowercased())
    }
}

/// Manda os pedidos agendados ao Orca (INA-F57): chat pelo `agent send`, sessão nova pelo `agent launch`.
public protocol EnviaAoOrca: Sendable {
    func enviar(_ texto: String, sessao: String) async -> ResultadoDoEnvio
    func lancar(_ texto: String, worktree: String, agente: String) async -> ResultadoDoEnvio
}

/// Sem Orca ou com o comando recusado, `.naoAchou`: a agenda tenta de novo.
public struct EnviadorDoOrca: EnviaAoOrca {
    public init() {}

    public func enviar(_ texto: String, sessao: String) async -> ResultadoDoEnvio {
        guard let orca = localizarOrca() else { return .naoAchou }
        return await ClienteDoOrca(executavel: orca).enviar(texto, para: sessao) ? .enviou : .naoAchou
    }

    public func lancar(_ texto: String, worktree: String, agente: String) async -> ResultadoDoEnvio {
        guard let orca = localizarOrca() else { return .naoAchou }
        return await ClienteDoOrca(executavel: orca).lancar(texto, worktree: worktree, agente: agente) ? .enviou : .naoAchou
    }
}

/// Um workspace do Orca onde dá para abrir sessão nova, com o agente usado por último nele.
public struct PastaDoOrca: Sendable, Equatable, Identifiable {
    public let id: String
    public let nome: String
    public let agente: String
}

/// As opções do "Para" da agenda: chats (o `send` só fala com chat) e workspaces, do mais recente ao mais antigo.
public func destinosDoOrca(_ agentes: [AgenteDoOrca], limite: Int = 15) -> (chats: [AgenteDoOrca], pastas: [PastaDoOrca]) {
    let recentes = agentes.sorted { $0.updatedAt > $1.updatedAt }
    let chats = Array(recentes.filter { $0.kind == "chat" && idSeguroDoOrca($0.orcaSessionId) }.prefix(limite))
    var vistos = Set<String>()
    var pastas: [PastaDoOrca] = []
    for a in recentes {
        guard let w = a.worktreeId, !w.isEmpty, vistos.insert(w).inserted else { continue }
        let agente = a.agent.flatMap { idSeguroDoOrca($0) ? $0 : nil } ?? "claude"
        let nome = [a.repo, a.workspace].compactMap { $0 }.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        pastas.append(PastaDoOrca(id: w, nome: nome.isEmpty ? "Orca" : nome.joined(separator: " · "), agente: agente))
        if pastas.count == limite { break }
    }
    return (chats, pastas)
}
