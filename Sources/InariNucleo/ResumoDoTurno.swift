import Foundation

/// O que o cartão "Esperando você" mostra da última fala da sessão (INA-F52), sem modelo:
/// as duas primeiras frases úteis sem markdown, a pergunta final em destaque e o texto inteiro legível.
public struct ResumoDoTurno: Sendable, Equatable {
    /// Até duas frases, sem markdown; vazio quando a fala é só a pergunta.
    public var resumo: String
    /// A última frase da fala, quando termina em `?`.
    public var pergunta: String?
    /// Texto inteiro para o "Ver tudo": markdown só inline (negrito, código, links http),
    /// tabelas em linhas `a · b`, sem cercas de código nem `#` de título.
    public var legivel: String
    /// Resumo e pergunta já dizem tudo: o "Ver tudo" não acrescentaria nada.
    public var cobreTudo: Bool
}

private let frasesNoResumo = 2
private let limiteDoResumo = 240

public func resumirTurno(_ markdown: String) -> ResumoDoTurno {
    let blocos = blocosDe(markdown)
    let prosa = blocos.filter { $0.tipo == .prosa }.flatMap { frases(limparInline($0.texto)) }
    let todas = blocos.filter { $0.tipo != .titulo }.flatMap { frases(limparInline($0.texto)) }

    var pergunta: String?
    if let ultimo = blocos.last, ultimo.tipo == .prosa, let fim = prosa.last, fim.hasSuffix("?") {
        pergunta = fim
    }
    var candidatas = prosa
    if pergunta != nil { candidatas.removeLast() }
    var uteis = candidatas.filter { !$0.hasSuffix(":") }
    // Fala que só introduz um código ou uma tabela: vale a introdução com a primeira linha dela.
    if uteis.isEmpty && pergunta == nil { uteis = todas }
    let inteiro = juntar(Array(uteis.prefix(frasesNoResumo)))
    let resumo = encurtarResumo(inteiro)
    let cobreTudo = blocos.allSatisfy { $0.tipo == .prosa } && candidatas.count <= frasesNoResumo
        && uteis.count == candidatas.count && resumo == inteiro
    return ResumoDoTurno(resumo: resumo, pergunta: pergunta, legivel: legivel(blocos), cobreTudo: cobreTudo)
}

// MARK: - Blocos

private struct Bloco {
    enum Tipo { case prosa, titulo, codigo, tabela }
    var tipo: Tipo
    /// Prosa e título: uma linha; código: as linhas da cerca; tabela: uma linha `a · b`.
    var texto: String
}

private func blocosDe(_ markdown: String) -> [Bloco] {
    var blocos: [Bloco] = []
    var dentroDeCodigo = false
    for bruta in markdown.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
        let linha = bruta.trimmingCharacters(in: .whitespaces)
        if linha.hasPrefix("```") || linha.hasPrefix("~~~") {
            dentroDeCodigo.toggle()
            continue
        }
        if dentroDeCodigo {
            if !linha.isEmpty { blocos.append(Bloco(tipo: .codigo, texto: String(bruta))) }
            continue
        }
        if linha.isEmpty { continue }
        if linha.hasPrefix("|") {
            let celulas = linha.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            // Linha separadora `|---|:--:|`.
            if celulas.allSatisfy({ $0.allSatisfy { "-:".contains($0) } }) { continue }
            blocos.append(Bloco(tipo: .tabela, texto: celulas.joined(separator: " · ")))
            continue
        }
        if let titulo = semPrefixoDeTitulo(linha) {
            blocos.append(Bloco(tipo: .titulo, texto: titulo))
            continue
        }
        blocos.append(Bloco(tipo: .prosa, texto: semMarcadorDeLista(linha)))
    }
    return blocos
}

private func semPrefixoDeTitulo(_ linha: String) -> String? {
    let cerquilhas = linha.prefix { $0 == "#" }.count
    guard (1...6).contains(cerquilhas), linha.dropFirst(cerquilhas).first == " " else { return nil }
    return linha.dropFirst(cerquilhas + 1).trimmingCharacters(in: .whitespaces)
}

private func semMarcadorDeLista(_ linha: String) -> String {
    for marcador in ["- ", "* ", "+ ", "> "] where linha.hasPrefix(marcador) {
        return String(linha.dropFirst(marcador.count))
    }
    if let r = linha.range(of: #"^\d+[.)] "#, options: .regularExpression) {
        return String(linha[r.upperBound...])
    }
    return linha
}

// MARK: - Inline

private func trocar(_ texto: String, _ padrao: String, por modelo: String) -> String {
    texto.replacingOccurrences(of: padrao, with: modelo, options: .regularExpression)
}

/// Links que não são web (`#local_…`, caminhos) viram só o texto: clicar neles não leva a lugar nenhum.
private func linksSoWeb(_ texto: String) -> String {
    let semImagem = trocar(texto, #"!\[([^\]]*)\]\([^)]*\)"#, por: "$1")
    return trocar(semImagem, #"\[([^\]]+)\]\((?!https?://)[^)]*\)"#, por: "$1")
}

private func limparInline(_ texto: String) -> String {
    var t = linksSoWeb(texto)
    t = trocar(t, #"\[([^\]]+)\]\([^)]*\)"#, por: "$1")
    t = t.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "__", with: "")
    t = trocar(t, #"(?<![\w*])\*(?!\s)([^*]+?)(?<!\s)\*(?![\w*])"#, por: "$1")
    t = t.replacingOccurrences(of: "`", with: "")
    return t.trimmingCharacters(in: .whitespaces)
}

// MARK: - Frases

/// Corta depois de `.`, `!`, `?` ou `…` seguidos de espaço; um número como "1.120.5" não corta.
private func frases(_ texto: String) -> [String] {
    var resultado: [String] = []
    var atual = ""
    var anterior: Character?
    for c in texto {
        if c == " ", let a = anterior, ".!?…".contains(a) {
            resultado.append(atual)
            atual = ""
        } else {
            atual.append(c)
        }
        anterior = c
    }
    resultado.append(atual)
    return resultado.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
}

/// Frase sem pontuação final (item de lista, linha de código) ganha ponto antes da próxima.
private func juntar(_ frases: [String]) -> String {
    frases.enumerated().map { i, f in
        let ultima = i == frases.count - 1
        guard !ultima, let fim = f.last, !".!?…:".contains(fim) else { return f }
        return f + "."
    }.joined(separator: " ")
}

private func encurtarResumo(_ texto: String) -> String {
    guard texto.count > limiteDoResumo else { return texto }
    let corte = texto.prefix(limiteDoResumo - 1)
    let ateEspaco = corte.lastIndex(of: " ").map { corte[..<$0] } ?? corte
    return ateEspaco.trimmingCharacters(in: .whitespaces) + "…"
}

// MARK: - Legível

private func legivel(_ blocos: [Bloco]) -> String {
    var linhas: [String] = []
    var anterior: Bloco.Tipo?
    for b in blocos {
        // Linha em branco entre blocos de tipos diferentes e entre parágrafos de prosa.
        if let anterior, anterior != b.tipo || b.tipo == .prosa || b.tipo == .titulo { linhas.append("") }
        switch b.tipo {
        case .titulo: linhas.append("**\(linksSoWeb(b.texto))**")
        case .codigo: linhas.append(b.texto)
        case .prosa, .tabela: linhas.append(linksSoWeb(b.texto))
        }
        anterior = b.tipo
    }
    return linhas.joined(separator: "\n")
}

// MARK: - Transcript

/// O fim do transcript basta: a última fala está nas últimas linhas.
private let bytesDoFimDoTranscript = 512 * 1024

/// A última fala em texto do agente principal no turno atual, lida do fim do transcript do Claude
/// (o `idle_prompt` não traz `last_assistant_message`). Subagente (`isSidechain`) e linha quebrada
/// são ignorados; chegar ao pedido do operador sem achar fala devolve `nil` (o turno só usou ferramentas).
public func ultimaMensagemDoTranscript(_ caminho: String?) -> String? {
    guard let caminho, let arquivo = FileHandle(forReadingAtPath: caminho) else { return nil }
    defer { try? arquivo.close() }
    guard let tamanho = try? arquivo.seekToEnd() else { return nil }
    let inicio = tamanho > UInt64(bytesDoFimDoTranscript) ? tamanho - UInt64(bytesDoFimDoTranscript) : 0
    guard (try? arquivo.seek(toOffset: inicio)) != nil, let dados = try? arquivo.readToEnd() else { return nil }
    let texto = String(decoding: dados, as: UTF8.self)
    for linha in texto.split(whereSeparator: \.isNewline).reversed() {
        guard let obj = try? JSONSerialization.jsonObject(with: Data(linha.utf8)) as? [String: Any] else { continue }
        if obj["isSidechain"] as? Bool == true || obj["isMeta"] as? Bool == true { continue }
        let conteudo = (obj["message"] as? [String: Any])?["content"]
        switch obj["type"] as? String {
        case "assistant":
            let partes = (conteudo as? [[String: Any]]) ?? []
            let fala = partes.filter { $0["type"] as? String == "text" }.compactMap { $0["text"] as? String }.joined()
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !fala.isEmpty { return fala }
        case "user":
            if conteudo is String { return nil }
            let partes = (conteudo as? [[String: Any]]) ?? []
            if partes.contains(where: { $0["type"] as? String == "text" }) { return nil }
        default:
            continue
        }
    }
    return nil
}
