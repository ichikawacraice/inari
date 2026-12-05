import Foundation

public struct Pergunta: Sendable, Equatable {
    public var texto: String
    public var opcoes: [String]
    public var multipla: Bool

    public init(texto: String, opcoes: [String], multipla: Bool) {
        self.texto = texto
        self.opcoes = opcoes
        self.multipla = multipla
    }
}

public enum Acao: Sendable, Equatable {
    case permitir, permitirSempre, negar, responder, abrirNoClaude, dispensar
    /// Botões do cartão nativo no app do Claude, apertados pela Acessibilidade.
    case criarSessao, fazerAqui, descartarSugestao
}

/// O que um cartão mostra e o que o operador pode fazer nele.
public struct ModeloDeCartao: Sendable, Equatable {
    public var cabecalho: String
    public var titulo: String
    /// Texto exibido. Perguntas do Codex aparecem inteiras; os demais cartões podem usar um resumo.
    public var corpo: String
    /// Texto inteiro: a UI oferece "Ver tudo" quando difere de `corpo`.
    public var corpoCompleto: String
    public var perguntas: [Pergunta]
    public var acoes: [Acao]
    public var link: URL?
    /// Dica do cabeçalho: pasta inteira e id completo da sessão.
    public var dica: String = ""
    /// Pergunta ao operador em destaque (fim da última fala da sessão parada, INA-F52); `nil` quando não há.
    public var destaque: String? = nil
    /// Linha de estado do cartão (ex.: pedido que já está no app do Claude); `nil` quando não há.
    public var nota: String? = nil
    public var produto: Produto = .claude
    /// Frase da regra que o "Sempre permitir" grava; `nil` quando o cartão não oferece o botão.
    public var regraSempre: String? = nil
    /// A regra pede atenção (comando destrutivo ou de rede): a tela a destaca.
    public var regraSempreArriscada: Bool = false
    /// O cartão tem campo para responder à sessão (só Claude com id de app seguro, INA-F56).
    public var aceitaResposta = false
    /// Botões de resposta rápida deduzidos da pergunta final (INA-F56); vazio quando não há.
    public var respostasRapidas: [String] = []

    public init(
        cabecalho: String, titulo: String, corpo: String, corpoCompleto: String,
        perguntas: [Pergunta] = [], acoes: [Acao], link: URL? = nil
    ) {
        self.cabecalho = cabecalho
        self.titulo = titulo
        self.corpo = corpo
        self.corpoCompleto = corpoCompleto
        self.perguntas = perguntas
        self.acoes = acoes
        self.link = link
    }
}

/// `tituloDaSessao`: o título da barra lateral do app; sem ele, o cabeçalho é `projeto · id curto`.
/// `apertaNoClaude`: o Inari pode apertar os botões do app (Acessibilidade); só vale para proposta `own_initiative`.
public func cartao(de p: Pendencia, tituloDaSessao: String? = nil, apertaNoClaude: Bool = false) -> ModeloDeCartao {
    let link = linkDaSessao(de: p)
    // Codex: id UUIDv7, cujo começo é o relógio; o fim distingue as sessões.
    let idCurto = p.produto == .codex
        ? String(p.sessao.suffix(6)) : idCurtoDaSessao(sessaoDoApp: p.sessaoDoApp, sessao: p.sessao)
    let reserva = idCurto.isEmpty ? p.projeto : "\(p.projeto) · \(idCurto)"
    let cabecalho = tituloDaSessao ?? reserva
    let dica = "\(p.pasta)\n" + tr("Sessão", "Session") + " \(p.sessaoDoApp ?? p.sessao)"
    func montar(
        _ titulo: String, _ completo: String, resumo: String? = nil,
        perguntas: [Pergunta] = [], _ acoes: [Acao]
    ) -> ModeloDeCartao {
        var m = ModeloDeCartao(
            cabecalho: cabecalho, titulo: titulo, corpo: encurtar(resumo ?? completo), corpoCompleto: completo,
            perguntas: perguntas, acoes: acoes, link: link)
        m.dica = dica
        m.produto = p.produto
        if p.soltoNoApp { m.nota = tr("Esperando você no app do \(p.produto.nome)", "Waiting for you in the \(p.produto.nome) app") }
        return m
    }
    let soltas: [Acao] = [.abrirNoClaude, .dispensar]
    switch p.tipo {
    case .permissao:
        if apertaNoClaude, !p.soltoNoApp, let proposta = pedidoDeSessaoPropria(p.evento) {
            // Um clique só (INA-F20): aprova o pedido e aperta o botão no app quando a tarefa nascer.
            // O "Ver tudo" mostra modelo e entrada inteira: o clique já cria a sessão (revisão INA-F20).
            let (_, _, completo) = tituloECorpo(ferramenta: p.evento.ferramenta, entrada: p.evento.entrada)
            return montar(
                tr("Sessão sugerida", "Suggested session"), completo, resumo: proposta, [.criarSessao, .fazerAqui, .descartarSugestao, .abrirNoClaude])
        }
        let (titulo, resumo, completo) = tituloECorpo(ferramenta: p.evento.ferramenta, entrada: p.evento.entrada)
        if !p.soltoNoApp, let sempre = regraParaSempre(de: p.evento, produto: p.produto) {
            var m = montar(titulo, completo, resumo: resumo, [.permitir, .negar, .permitirSempre, .abrirNoClaude])
            let textos = sempre.regras.map(\.texto).joined(separator: ", ")
            m.regraSempre = tr(
                "Sempre permitir grava \(textos) em \(arquivoDaRegraSempre) — vale no projeto inteiro, em todos os worktrees",
                "Always allow writes \(textos) to \(arquivoDaRegraSempre) — applies to the whole project, in every worktree")
            m.regraSempreArriscada = sempre.arriscada
            return m
        }
        return montar(titulo, completo, resumo: resumo, p.soltoNoApp ? soltas : [.permitir, .negar, .abrirNoClaude])
    case .pergunta:
        if p.ehPerguntaNoApp {
            let completo = perguntasDoCodex(de: p.evento.entrada)
            var m = montar(tr("Pergunta", "Question"), completo, soltas)
            // As opções ficam no fim do corpo e precisam aparecer mesmo quando o enunciado é longo.
            m.corpo = completo
            return m
        }
        if p.soltoNoApp { return montar(tr("Pergunta", "Question"), "", soltas) }
        return montar(tr("Pergunta", "Question"), "", perguntas: perguntas(de: p.evento.entrada), [.responder, .abrirNoClaude])
    case .sessaoParada:
        let aceita = p.produto == .claude && linkSeguroDaSessao(p.sessaoDoApp ?? "") != nil
        guard let fala = p.evento.ultimaMensagem, !fala.isEmpty else {
            var vazio = montar(
                tr("Esperando você", "Waiting for you"), tr("A sessão terminou o turno.", "The session finished its turn."),
                [.abrirNoClaude, .dispensar])
            vazio.aceitaResposta = aceita
            return vazio
        }
        // INA-F52: resumo sem markdown, a pergunta final em destaque e o texto legível no "Ver tudo".
        let r = resumirTurno(fala)
        var m = montar(tr("Esperando você", "Waiting for you"), r.legivel, resumo: r.resumo, [.abrirNoClaude, .dispensar])
        m.destaque = r.pergunta
        m.aceitaResposta = aceita
        if aceita { m.respostasRapidas = respostasRapidas(fala: fala, pergunta: r.pergunta) }
        if r.cobreTudo { m.corpoCompleto = m.corpo }
        return m
    case .turnoFalhou:
        return montar(tr("O turno falhou", "The turn failed"), p.evento.mensagem ?? "", [.abrirNoClaude, .dispensar])
    case .sessaoTravada:
        return montar(tr("Sessão travada?", "Session stuck?"), p.motivoDoTravamento?.frase ?? "", soltas)
    case .pedidoNoApp:
        // O diálogo é do app do Claude: a ilha só avisa e leva até ele (INA-F69).
        return montar(
            tr("Pedido esperando no app Claude", "Request waiting in the Claude app"),
            tr("Assumir o controle da tela", "Take control of the screen"), [.abrirNoClaude, .dispensar])
    case .sessaoSugerida:
        if let encomenda = p.encomenda {
            // Esperando a tarefa (o evento ainda é o pedido): Dispensar é a saída se ela nunca chegar.
            let esperando = p.evento.nome == "PermissionRequest"
            var m = montar(tr("Sessão sugerida", "Suggested session"), tituloDaProposta(p) ?? "", esperando ? [.dispensar] : [])
            m.nota = tr("Aprovado; apertando \"\(rotuloNoApp(encomenda))\" no app…", "Approved; pressing \"\(rotuloNoApp(encomenda))\" in the app…")
            return m
        }
        let proposta = propostaDeSessao(p.evento)
        let acoes: [Acao] = apertaNoClaude && proposta?.tarefa != nil
            ? [.criarSessao, .fazerAqui, .descartarSugestao, .abrirNoClaude] : [.abrirNoClaude, .dispensar]
        return montar(tr("Sessão sugerida", "Suggested session"), proposta?.titulo ?? "", acoes)
    }
}

private func rotuloNoApp(_ botao: BotaoDoApp) -> String {
    switch botao {
    // O rótulo que o Inari aperta no app do Claude: fica em português em qualquer idioma.
    case .criarSessao: "Criar sessão"
    case .fazerAqui: "Fazer aqui"
    case .descartar: "Descartar"
    }
}

/// 6 primeiros caracteres do id da sessão do app (sem `local_`); sem ele, do `session_id`.
func idCurtoDaSessao(sessaoDoApp: String?, sessao: String) -> String {
    if let sessaoDoApp, !sessaoDoApp.isEmpty {
        let semPrefixo = sessaoDoApp.hasPrefix("local_") ? String(sessaoDoApp.dropFirst("local_".count)) : sessaoDoApp
        if !semPrefixo.isEmpty { return String(semPrefixo.prefix(6)) }
    }
    return String(sessao.prefix(6))
}

public func linkDaSessao(_ sessaoDoApp: String?) -> URL? {
    guard let sessaoDoApp, sessaoDoApp.hasPrefix("local_") else { return nil }
    return URL(string: "claude://claude.ai/epitaxy/\(sessaoDoApp)")
}

/// Codex abre pelo id da conversa; Claude pelo id da sessão do app.
public func linkDaSessao(de p: Pendencia) -> URL? {
    switch p.produto {
    case .codex: URL(string: "codex://threads/\(p.sessao)")
    case .claude: linkDaSessao(p.sessaoDoApp)
    }
}

/// Múltipla escolha junta com `, `.
public func respostas(de escolhas: [String: [String]]) -> [String: String] {
    escolhas.mapValues { $0.joined(separator: ", ") }
}

private let limiteDoCorpo = 240
/// A tela mostra o resumo sem `lineLimit`; o corte por linhas fica aqui para o "Ver tudo" aparecer.
private let limiteDeLinhas = 6

/// Corta acima de 240 caracteres ou de 6 linhas; quando corta, termina em `…`.
private func encurtar(_ texto: String) -> String {
    let linhas = texto.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
    let cortouLinhas = linhas.count > limiteDeLinhas
    guard cortouLinhas || texto.count > limiteDoCorpo else { return texto }
    let base = cortouLinhas ? linhas.prefix(limiteDeLinhas).joined(separator: "\n") : texto
    return String(base.prefix(limiteDoCorpo - 1)) + "…"
}

/// Título, resumo (o que o cartão mostra fechado; `nil` = o próprio texto completo) e texto completo.
private func tituloECorpo(ferramenta: String?, entrada: ValorJSON?) -> (String, String?, String) {
    let nome = ferramenta ?? tr("Ferramenta", "Tool")
    func campo(_ chave: String, em objeto: ValorJSON? = entrada) -> String? {
        if case .objeto(let o)? = objeto, case .texto(let t)? = o[chave] { return t }
        return nil
    }
    func troca(_ objeto: ValorJSON?) -> String? {
        guard let velho = campo("old_string", em: objeto), let novo = campo("new_string", em: objeto) else { return nil }
        return tr("Trocar:", "Replace:") + "\n\(velho)\n\n" + tr("Por:", "With:") + "\n\(novo)"
    }
    func comConteudo(_ caminho: String, _ conteudo: String?) -> (String?, String) {
        guard let conteudo, !conteudo.isEmpty else { return (nil, caminho) }
        return (caminho, "\(caminho)\n\n\(conteudo)")
    }
    switch nome {
    case "Bash":
        if let c = campo("command") { return (tr("Rodar comando", "Run command"), nil, c) }
    case "Edit":
        if let c = campo("file_path") {
            let (r, completo) = comConteudo(c, troca(entrada))
            return (tr("Editar arquivo", "Edit file"), r, completo)
        }
    case "MultiEdit":
        if let c = campo("file_path") {
            var trocas: [String] = []
            if case .objeto(let o)? = entrada, case .lista(let edicoes)? = o["edits"] {
                trocas = edicoes.compactMap(troca)
            }
            let (r, completo) = comConteudo(c, trocas.isEmpty ? nil : trocas.joined(separator: "\n\n"))
            return (tr("Editar arquivo", "Edit file"), r, completo)
        }
    case "Write":
        if let c = campo("file_path") {
            let (r, completo) = comConteudo(c, campo("content"))
            return (tr("Criar arquivo", "Create file"), r, completo)
        }
    case "Read":
        if let c = campo("file_path") { return (tr("Ler arquivo", "Read file"), nil, c) }
    case "WebFetch":
        if let c = campo("url") { return (tr("Abrir página", "Open page"), nil, c) }
    case "mcp__ccd_session__start_session":
        // O título do cartão já diz "Iniciar sessão": o corpo é só o nome da sessão e o modelo; o JSON fica no "Ver tudo" (INA-F13, INA-F30).
        if let t = campo("title") {
            var modelo = campo("model").map(nomeLegivelDoModelo) ?? tr("modelo padrão", "default model")
            if let esforco = campo("effort") { modelo += " · " + tr("esforço", "effort") + " \(nomeLegivelDoEsforco(esforco))" }
            let frase = "\(t)\n\(modelo)"
            return (tr("Iniciar sessão", "Start session"), frase, "\(frase)\n\n\(jsonLegivel(entrada))")
        }
    default:
        break
    }
    let titulos = [
        "Bash": tr("Rodar comando", "Run command"), "Edit": tr("Editar arquivo", "Edit file"),
        "MultiEdit": tr("Editar arquivo", "Edit file"), "Write": tr("Criar arquivo", "Create file"),
        "Read": tr("Ler arquivo", "Read file"), "WebFetch": tr("Abrir página", "Open page"),
    ]
    return (titulos[nome] ?? nome, nil, jsonLegivel(entrada))
}

/// "claude-sonnet-5-5" vira "Sonnet 5.5"; id fora do padrão volta como veio.
func nomeLegivelDoModelo(_ id: String) -> String {
    let partes = id.split(separator: "-").map(String.init)
    guard partes.count >= 3, partes[0] == "claude", let familia = partes[1].first, partes[1].allSatisfy(\.isLetter) else { return id }
    let versao = partes.dropFirst(2).prefix { $0.count <= 2 && $0.allSatisfy(\.isNumber) }
    guard !versao.isEmpty else { return id }
    return "\(familia.uppercased())\(partes[1].dropFirst()) \(versao.joined(separator: "."))"
}

func nomeLegivelDoEsforco(_ esforco: String) -> String {
    let nomes = [
        "low": tr("baixo", "low"), "medium": tr("médio", "medium"), "high": tr("alto", "high"),
        "xhigh": tr("muito alto", "very high"), "max": tr("máximo", "max"),
    ]
    return nomes[esforco] ?? esforco
}

private func jsonLegivel(_ valor: ValorJSON?) -> String {
    guard let valor else { return "" }
    let codificador = JSONEncoder()
    codificador.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    guard let dados = try? codificador.encode(valor) else { return "" }
    return String(decoding: dados, as: UTF8.self)
}

/// `{"questions":[{"title":…,"options":["A","B"]}]}`: uma pergunta por bloco, as opções na linha de baixo.
private func perguntasDoCodex(de entrada: ValorJSON?) -> String {
    guard case .objeto(let o)? = entrada, case .lista(let lista)? = o["questions"] else { return "" }
    let blocos: [String] = lista.compactMap { item in
        guard case .objeto(let q) = item, case .texto(let titulo)? = q["title"] else { return nil }
        guard case .lista(let ops)? = q["options"] else { return titulo }
        let opcoes = ops.compactMap { op -> String? in
            if case .texto(let t) = op { return t }
            return nil
        }
        return opcoes.isEmpty ? titulo : titulo + "\n" + opcoes.joined(separator: " · ")
    }
    return blocos.joined(separator: "\n\n")
}

private func perguntas(de entrada: ValorJSON?) -> [Pergunta] {
    guard case .objeto(let o)? = entrada, case .lista(let lista)? = o["questions"] else { return [] }
    return lista.compactMap { item in
        guard case .objeto(let q) = item, case .texto(let texto)? = q["question"] else { return nil }
        var opcoes: [String] = []
        if case .lista(let ops)? = q["options"] {
            for op in ops {
                if case .objeto(let d) = op, case .texto(let rotulo)? = d["label"] { opcoes.append(rotulo) }
            }
        }
        var multipla = false
        if case .booleano(let b)? = q["multiSelect"] { multipla = b }
        return Pergunta(texto: texto, opcoes: opcoes, multipla: multipla)
    }
}
