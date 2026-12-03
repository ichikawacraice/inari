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
    case permitir, negar, responder, abrirNoClaude, dispensar
}

/// O que um cartão mostra e o que o operador pode fazer nele.
public struct ModeloDeCartao: Sendable, Equatable {
    public var cabecalho: String
    public var titulo: String
    /// Texto curto (até 240 caracteres, termina em `…` quando cortado).
    public var corpo: String
    /// Texto inteiro: a UI oferece "Ver tudo" quando difere de `corpo`.
    public var corpoCompleto: String
    public var perguntas: [Pergunta]
    public var acoes: [Acao]
    public var link: URL?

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

public func cartao(de p: Pendencia) -> ModeloDeCartao {
    let link = linkDaSessao(p.sessaoDoApp)
    func montar(_ titulo: String, _ completo: String, perguntas: [Pergunta] = [], _ acoes: [Acao]) -> ModeloDeCartao {
        ModeloDeCartao(
            cabecalho: p.projeto, titulo: titulo, corpo: encurtar(completo), corpoCompleto: completo,
            perguntas: perguntas, acoes: acoes, link: link)
    }
    switch p.tipo {
    case .permissao:
        let (titulo, completo) = tituloECorpo(ferramenta: p.evento.ferramenta, entrada: p.evento.entrada)
        return montar(titulo, completo, [.permitir, .negar, .abrirNoClaude])
    case .pergunta:
        return montar("Pergunta", "", perguntas: perguntas(de: p.evento.entrada), [.responder, .abrirNoClaude])
    case .sessaoParada:
        let completo = p.evento.ultimaMensagem.flatMap { $0.isEmpty ? nil : $0 } ?? "A sessão terminou o turno."
        return montar("Esperando você", completo, [.abrirNoClaude, .dispensar])
    case .turnoFalhou:
        return montar("O turno falhou", p.evento.mensagem ?? "", [.abrirNoClaude, .dispensar])
    }
}

public func linkDaSessao(_ sessaoDoApp: String?) -> URL? {
    guard let sessaoDoApp, sessaoDoApp.hasPrefix("local_") else { return nil }
    return URL(string: "claude://claude.ai/epitaxy/\(sessaoDoApp)")
}

/// Múltipla escolha junta com `, `.
public func respostas(de escolhas: [String: [String]]) -> [String: String] {
    escolhas.mapValues { $0.joined(separator: ", ") }
}

private let limiteDoCorpo = 240

private func encurtar(_ texto: String) -> String {
    texto.count <= limiteDoCorpo ? texto : String(texto.prefix(limiteDoCorpo - 1)) + "…"
}

private func tituloECorpo(ferramenta: String?, entrada: ValorJSON?) -> (String, String) {
    let nome = ferramenta ?? "Ferramenta"
    func campo(_ chave: String) -> String? {
        if case .objeto(let o)? = entrada, case .texto(let t)? = o[chave] { return t }
        return nil
    }
    let conhecida: (String, String?)? = switch nome {
    case "Bash": ("Rodar comando", campo("command"))
    case "Edit", "MultiEdit": ("Editar arquivo", campo("file_path"))
    case "Write": ("Criar arquivo", campo("file_path"))
    case "Read": ("Ler arquivo", campo("file_path"))
    case "WebFetch": ("Abrir página", campo("url"))
    default: nil
    }
    if let (titulo, corpo) = conhecida, let corpo { return (titulo, corpo) }
    return (conhecida?.0 ?? nome, jsonLegivel(entrada))
}

private func jsonLegivel(_ valor: ValorJSON?) -> String {
    guard let valor else { return "" }
    let codificador = JSONEncoder()
    codificador.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    guard let dados = try? codificador.encode(valor) else { return "" }
    return String(decoding: dados, as: UTF8.self)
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
