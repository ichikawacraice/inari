import Foundation

public enum MotivoDoGitHub: String, Sendable, Codable {
    case mencao, mencaoDoTime, pedidoDeRevisao, autor

    public var rotulo: String {
        switch self {
        case .mencao: tr("Menção", "Mention")
        case .mencaoDoTime: tr("Menção ao time", "Team mention")
        case .pedidoDeRevisao: tr("Pedido de revisão", "Review request")
        case .autor: tr("Atividade no que você abriu", "Activity on what you opened")
        }
    }
}

public struct AvisoDoGitHub: Sendable, Equatable, Identifiable, Codable {
    public var id: String
    public var motivo: MotivoDoGitHub
    public var titulo: String
    public var repositorio: String
    public var link: URL
    public var atualizadoEm: Date

    /// Muda quando a conversa ganha atividade nova: dispensado que se mexe volta.
    public var chaveDeVisto: String { "\(id)@\(Int(atualizadoEm.timeIntervalSince1970))" }

    public init(id: String, motivo: MotivoDoGitHub, titulo: String, repositorio: String, link: URL, atualizadoEm: Date) {
        self.id = id
        self.motivo = motivo
        self.titulo = titulo
        self.repositorio = repositorio
        self.link = link
        self.atualizadoEm = atualizadoEm
    }
}

public enum EstadoDoGitHub: Sendable, Equatable { case desligado, lendo, ok, semGh, deslogado, falhou }

public struct RespostaDoGh: Sendable, Equatable {
    public var status: Int
    /// Chaves em minúsculas.
    public var cabecalhos: [String: String]
    public var corpo: Data

    public init(status: Int, cabecalhos: [String: String], corpo: Data) {
        self.status = status
        self.cabecalhos = cabecalhos
        self.corpo = corpo
    }
}

/// Interpreta a saída de `gh api -i`: linha de status, cabeçalhos, linha vazia, corpo.
public func interpretarSaidaDoGh(_ saida: Data) -> RespostaDoGh? {
    let crlf = Data("\r\n\r\n".utf8)
    let lf = Data("\n\n".utf8)
    let r1 = saida.range(of: crlf)
    let r2 = saida.range(of: lf)
    let corte: Range<Data.Index>
    switch (r1, r2) {
    case let (a?, b?): corte = a.lowerBound <= b.lowerBound ? a : b
    case let (a?, nil): corte = a
    case let (nil, b?): corte = b
    case (nil, nil): corte = saida.endIndex..<saida.endIndex
    }
    guard let texto = String(data: saida[saida.startIndex..<corte.lowerBound], encoding: .utf8) else { return nil }
    let linhas = texto.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
    guard let primeira = linhas.first, primeira.hasPrefix("HTTP/") else { return nil }
    let partes = primeira.split(separator: " ")
    guard partes.count >= 2, let status = Int(partes[1]) else { return nil }
    var cabecalhos: [String: String] = [:]
    for linha in linhas.dropFirst() {
        guard let dois = linha.firstIndex(of: ":") else { continue }
        let nome = linha[linha.startIndex..<dois].trimmingCharacters(in: .whitespaces).lowercased()
        let valor = linha[linha.index(after: dois)...].trimmingCharacters(in: .whitespaces)
        cabecalhos[nome] = valor
    }
    let corpo = corte.upperBound <= saida.endIndex ? Data(saida[corte.upperBound...]) : Data()
    return RespostaDoGh(status: status, cabecalhos: cabecalhos, corpo: corpo)
}

private let motivosQueChamam: [String: MotivoDoGitHub] = [
    "mention": .mencao,
    "team_mention": .mencaoDoTime,
    "review_requested": .pedidoDeRevisao,
    "author": .autor,
]

private struct ThreadDoGitHub: Decodable {
    struct Assunto: Decodable {
        var title: String
        var type: String
        var url: String?
    }
    struct Repositorio: Decodable { var full_name: String }
    var id: String
    var reason: String
    var updated_at: String
    var subject: Assunto
    var repository: Repositorio
}

/// Decodifica a lista tolerando thread malformada (ela some, a lista fica).
private struct ListaTolerante: Decodable {
    var threads: [ThreadDoGitHub]
    init(from decoder: Decoder) throws {
        var contenedor = try decoder.unkeyedContainer()
        var threads: [ThreadDoGitHub] = []
        while !contenedor.isAtEnd {
            if let t = try? contenedor.decode(ThreadDoGitHub.self) {
                threads.append(t)
            } else {
                _ = try? contenedor.decode(IgnoraTudo.self)
            }
        }
        self.threads = threads
    }
}

private struct IgnoraTudo: Decodable {
    init(from decoder: Decoder) throws {}
}

public func avisos(deJSON dados: Data) throws -> [AvisoDoGitHub] {
    let lista = try JSONDecoder().decode(ListaTolerante.self, from: dados)
    let formato = ISO8601DateFormatter()
    return lista.threads.compactMap { t in
        guard let motivo = motivosQueChamam[t.reason],
            let data = formato.date(from: t.updated_at),
            let link = linkNoGitHub(repositorio: t.repository.full_name, tipo: t.subject.type, urlDaApi: t.subject.url)
        else { return nil }
        return AvisoDoGitHub(
            id: t.id, motivo: motivo, titulo: t.subject.title, repositorio: t.repository.full_name, link: link,
            atualizadoEm: data)
    }
}

private func nomeValido(_ parte: Substring) -> Bool {
    guard !parte.isEmpty, parte != ".", parte != ".." else { return false }
    return parte.unicodeScalars.allSatisfy {
        ($0.isASCII && ($0.properties.isAlphabetic || ("0"..."9").contains(Character($0)))) || $0 == "_" || $0 == "." || $0 == "-"
    }
}

/// Monta `https://github.com/<dono>/<repo>[/pull|issues/<n>]` só de campos validados; nunca usa a URL crua.
public func linkNoGitHub(repositorio: String, tipo: String, urlDaApi: String?) -> URL? {
    let partes = repositorio.split(separator: "/", omittingEmptySubsequences: false)
    guard partes.count == 2, partes.allSatisfy(nomeValido) else { return nil }
    var caminho = "/\(repositorio)"
    if let urlDaApi, let secao = ["PullRequest": "pull", "Issue": "issues"][tipo],
        urlDaApi.contains("/repos/\(repositorio)/"),
        let numero = urlDaApi.split(separator: "/").last,
        !numero.isEmpty, numero.allSatisfy({ $0.isASCII && $0.isNumber })
    {
        caminho += "/\(secao)/\(numero)"
    }
    var c = URLComponents()
    c.scheme = "https"
    c.host = "github.com"
    c.path = caminho
    return c.url
}

/// Quanto tempo um dispensado que sumiu da leitura continua lembrado.
public let memoriaDosVistos: TimeInterval = 30 * 86_400

/// Guarda os dispensados que vieram na leitura e os de atividade recente. A leitura traz só uma página:
/// podar pelo que veio faria o dispensado que saiu da página voltar como novo.
public func podarVistos(_ vistos: Set<String>, lista: [AvisoDoGitHub], agora: Date) -> Set<String> {
    let naLista = Set(lista.map(\.chaveDeVisto))
    let limite = agora.timeIntervalSince1970 - memoriaDosVistos
    return vistos.filter { chave in
        if naLista.contains(chave) { return true }
        guard let segundos = chave.split(separator: "@").last.flatMap({ Double($0) }) else { return false }
        return segundos >= limite
    }
}
