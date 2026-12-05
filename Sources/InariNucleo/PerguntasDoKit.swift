import Foundation

public enum EstadoDaPergunta: String, Sendable { case aberta, respondida, descartada }

/// Pergunta do kit `orquestracao` (`<raiz>/perguntas/<projeto>/Q<n>.json`).
public struct PerguntaDoKit: Sendable, Equatable, Identifiable {
    public var id: String { "\(projeto)/\(numero)" }
    public let projeto: String
    public let numero: String
    public let sigla: String
    public var rotulo: String { "\(sigla)-\(numero)" }
    public let titulo: String
    public let caso: String
    public let seNaoDecidir: String?
    public let recomendacao: String?
    public let item: String?
    public let sessao: String?
    public let estado: EstadoDaPergunta
    public let criadoEm: Date?
    public let arquivo: URL
}

/// Valor gravado no arquivo do kit: contrato (docs/contratos.md), fica em português em qualquer idioma.
public let respostaPadraoDoKit = "Sim, siga a recomendação."

/// `ICHIKAWA_HOME` se definido e não vazio; senão `~/.claude/ichikawa`.
public func raizDoKit(ambiente: [String: String] = ProcessInfo.processInfo.environment) -> URL {
    if let casa = ambiente["ICHIKAWA_HOME"], !casa.isEmpty {
        return URL(filePath: casa, directoryHint: .isDirectory)
    }
    return FileManager.default.homeDirectoryForCurrentUser
        .appending(path: ".claude/ichikawa", directoryHint: .isDirectory)
}

/// Mesma regra de `sigla()` do kit: configurada (`^[A-Z0-9]{3}$`) ou as 3 primeiras letras/dígitos, completadas com `X`.
public func siglaDoProjeto(_ projeto: String, configuradas: [String: String]) -> String {
    if let c = configuradas[projeto], c.utf8.count == 3,
       c.utf8.allSatisfy({ ($0 >= 0x41 && $0 <= 0x5A) || ($0 >= 0x30 && $0 <= 0x39) }) {
        return c
    }
    let base = projeto.unicodeScalars
        .filter { $0.isASCII && ($0.properties.isAlphabetic || ("0"..."9").contains($0)) }
        .map { Character($0) }
    let tres = String(base).uppercased().prefix(3)
    return String(tres) + String(repeating: "X", count: 3 - tres.count)
}

public func dataISOdoKit(_ d: Date) -> String {
    let f = ISO8601DateFormatter()
    f.timeZone = TimeZone(identifier: "UTC")
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return f.string(from: d)
}

func lerDataDoKit(_ s: String) -> Date? {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let d = f.date(from: s) { return d }
    f.formatOptions = [.withInternetDateTime]
    return f.date(from: s)
}

public enum ResultadoDaGravacao: Sendable, Equatable { case gravada, jaNaoEstaAberta, sumiu }

/// Origem dos cartões que o kit grava na caixa a cada `perguntas nova` (lib/caixa.mjs).
public let origemDoKitNaCaixa = "kit-orquestracao"

/// Com a aba Perguntas no ar, o cartão do kit na caixa é a mesma pergunta duas vezes (e duas respostas
/// possíveis): fica fora. Sem a aba, a caixa é o único caminho e ele fica.
public func cartoesDaCaixaVisiveis(_ cartoes: [CartaoDaCaixa], abaDePerguntas: Bool) -> [CartaoDaCaixa] {
    abaDePerguntas ? cartoes.filter { $0.origem != origemDoKitNaCaixa } : cartoes
}

/// Leitura já feita por caminho, valendo enquanto data de modificação e tamanho não mudam.
final class CacheDeLeitura: @unchecked Sendable {
    private struct Entrada {
        let data: Date
        let tamanho: Int
        let pergunta: PerguntaDoKit?
    }

    private let trava = NSLock()
    private var entradas: [String: Entrada] = [:]

    /// `nil` quando o arquivo não está no cache ou mudou desde a última leitura.
    func procurar(_ caminho: String, data: Date, tamanho: Int) -> PerguntaDoKit?? {
        trava.withLock {
            guard let e = entradas[caminho], e.data == data, e.tamanho == tamanho else { return nil }
            return .some(e.pergunta)
        }
    }

    func guardar(_ caminho: String, data: Date, tamanho: Int, pergunta: PerguntaDoKit?) {
        trava.withLock { entradas[caminho] = Entrada(data: data, tamanho: tamanho, pergunta: pergunta) }
    }

    /// Esquece os caminhos que não apareceram na última varredura.
    func manter(_ caminhos: Set<String>) {
        trava.withLock { entradas = entradas.filter { caminhos.contains($0.key) } }
    }
}

public struct PastaDePerguntas: Sendable {
    public let raiz: URL
    public var perguntas: URL { raiz.appending(path: "perguntas", directoryHint: .isDirectory) }

    static let limiteDeBytes = 256 * 1024
    private let cache = CacheDeLeitura()

    public init(raiz: URL) { self.raiz = raiz }

    static func nomeDePastaValido(_ n: String) -> Bool {
        guard !n.isEmpty, !n.hasPrefix(".") else { return false }
        return n.utf8.allSatisfy {
            ($0 >= 0x30 && $0 <= 0x39) || ($0 >= 0x41 && $0 <= 0x5A) || ($0 >= 0x61 && $0 <= 0x7A)
                || $0 == 0x5F || $0 == 0x2E || $0 == 0x2D
        }
    }

    private static func ehArquivoDePergunta(_ n: String) -> Bool {
        guard n.hasPrefix("Q"), n.hasSuffix(".json") else { return false }
        let miolo = n.dropFirst().dropLast(5)
        return !miolo.isEmpty && miolo.utf8.allSatisfy { $0 >= 0x30 && $0 <= 0x39 }
    }

    func siglasConfiguradas() -> [String: String] {
        let url = raiz.appending(path: "siglas.json", directoryHint: .notDirectory)
        guard let texto = try? String(contentsOf: url, encoding: .utf8),
              case let .objeto(pares)? = try? JSONOrdenado.ler(texto) else { return [:] }
        var mapa: [String: String] = [:]
        for (k, v) in pares { if let t = v.comoTexto { mapa[k] = t } }
        return mapa
    }

    /// Todas as válidas, qualquer estado. Nunca cria pasta.
    public func ler() -> [PerguntaDoKit] {
        let fm = FileManager.default
        guard let projetos = try? fm.contentsOfDirectory(atPath: perguntas.path) else { return [] }
        let siglas = siglasConfiguradas()
        var saida: [PerguntaDoKit] = []
        var vistos: Set<String> = []
        for projeto in projetos.sorted() where Self.nomeDePastaValido(projeto) {
            let pasta = perguntas.appending(path: projeto, directoryHint: .isDirectory)
            var ehPasta: ObjCBool = false
            guard fm.fileExists(atPath: pasta.path, isDirectory: &ehPasta), ehPasta.boolValue,
                  let nomes = try? fm.contentsOfDirectory(atPath: pasta.path) else { continue }
            let sigla = siglaDoProjeto(projeto, configuradas: siglas)
            for nome in nomes.sorted() where Self.ehArquivoDePergunta(nome) {
                let url = pasta.appending(path: nome, directoryHint: .notDirectory)
                vistos.insert("\(sigla)|\(url.path)")
                if let p = lerComCache(url, projeto: projeto, sigla: sigla) { saida.append(p) }
            }
        }
        cache.manter(vistos)
        return saida
    }

    /// Só lê e interpreta o arquivo se a data ou o tamanho mudou desde a última vez (a sigla entra na chave
    /// porque `siglas.json` pode mudar sem o arquivo da pergunta mudar).
    private func lerComCache(_ url: URL, projeto: String, sigla: String) -> PerguntaDoKit? {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let data = attrs[.modificationDate] as? Date else { return nil }
        let tamanho = attrs[.size] as? Int ?? 0
        let chave = "\(sigla)|\(url.path)"
        if let achada = cache.procurar(chave, data: data, tamanho: tamanho) { return achada }
        let p = Self.lerArquivo(url, projeto: projeto, sigla: sigla)
        cache.guardar(chave, data: data, tamanho: tamanho, pergunta: p)
        return p
    }

    static func lerJSON(_ url: URL) -> JSONOrdenado? {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              (attrs[.size] as? Int ?? 0) <= limiteDeBytes,
              let texto = try? String(contentsOf: url, encoding: .utf8),
              let json = try? JSONOrdenado.ler(texto), case .objeto = json else { return nil }
        return json
    }

    private static func lerArquivo(_ url: URL, projeto: String, sigla: String) -> PerguntaDoKit? {
        guard let json = lerJSON(url), let numero = json["id"]?.comoTexto, !numero.isEmpty else { return nil }
        // Contrato v1 do kit: `estado` é sempre um dos três; fora disso, não é pergunta que o Inari trate.
        guard case let .texto(t)? = json["estado"], let estado = EstadoDaPergunta(rawValue: t) else { return nil }
        return PerguntaDoKit(
            projeto: projeto, numero: numero, sigla: sigla,
            titulo: json["titulo"]?.comoTexto ?? "", caso: json["caso"]?.comoTexto ?? "",
            seNaoDecidir: json["seNaoDecidir"]?.comoTexto, recomendacao: json["recomendacao"]?.comoTexto,
            item: json["item"]?.comoTexto, sessao: json["sessao"]?.comoTexto, estado: estado,
            criadoEm: json["criadoEm"]?.comoTexto.flatMap(lerDataDoKit), arquivo: url)
    }

    public func abertas() -> [PerguntaDoKit] { ler().filter { $0.estado == .aberta } }

    public func responder(_ p: PerguntaDoKit, com resposta: String, agora: Date) throws -> ResultadoDaGravacao {
        let iso = dataISOdoKit(agora)
        return try regravar(p) { json in
            json.definir("estado", .texto("respondida"))
            json.definir("resposta", .texto(resposta))
            json.definir("respondidaEm", .texto(iso))
            json.definir("atualizadoEm", .texto(iso))
            json.definir("lida", .booleano(false))
            json.definir("via", .texto("inari"))
        }
    }

    public func dispensar(_ p: PerguntaDoKit, agora: Date) throws -> ResultadoDaGravacao {
        let iso = dataISOdoKit(agora)
        return try regravar(p) { json in
            json.definir("estado", .texto("descartada"))
            json.definir("atualizadoEm", .texto(iso))
        }
    }

    /// Relê, confere que ainda está aberta, aplica a mudança e troca o arquivo por temp + rename.
    private func regravar(_ p: PerguntaDoKit, _ mudar: (inout JSONOrdenado) -> Void) throws -> ResultadoDaGravacao {
        let fm = FileManager.default
        guard fm.fileExists(atPath: p.arquivo.path), var json = Self.lerJSON(p.arquivo) else { return .sumiu }
        switch json["estado"] {
        case .texto("aberta")?: break
        default: return .jaNaoEstaAberta
        }
        mudar(&json)
        let dados = Data((json.texto(recuo: .espacos(2)) + "\n").utf8)
        let temporario = "\(p.arquivo.path).\(getpid()).tmp"
        let permissoes = (try? fm.attributesOfItem(atPath: p.arquivo.path)[.posixPermissions]) ?? nil
        do {
            try dados.write(to: URL(filePath: temporario), options: [])
            if let permissoes { try fm.setAttributes([.posixPermissions: permissoes], ofItemAtPath: temporario) }
            guard rename(temporario, p.arquivo.path) == 0 else {
                throw CocoaError(.fileWriteUnknown)
            }
        } catch {
            try? fm.removeItem(atPath: temporario)
            throw error
        }
        return .gravada
    }
}

public struct GrupoDePerguntas: Sendable, Equatable {
    public let sigla: String
    public let perguntas: [PerguntaDoKit]
}

/// Grupos pela pergunta mais antiga de cada um; dentro do grupo, mais antiga primeiro, sem data por último,
/// desempate pelo número (`Q2` antes de `Q10`).
public func agruparPorSigla(_ abertas: [PerguntaDoKit]) -> [GrupoDePerguntas] {
    func numeral(_ p: PerguntaDoKit) -> Int { Int(p.numero.drop { !$0.isNumber }) ?? Int.max }
    func antes(_ a: PerguntaDoKit, _ b: PerguntaDoKit) -> Bool {
        switch (a.criadoEm, b.criadoEm) {
        case let (x?, y?) where x != y: return x < y
        case (_?, nil): return true
        case (nil, _?): return false
        default:
            if numeral(a) != numeral(b) { return numeral(a) < numeral(b) }
            return a.id < b.id
        }
    }
    let porSigla = Dictionary(grouping: abertas, by: \.sigla)
    let grupos = porSigla.map { GrupoDePerguntas(sigla: $0.key, perguntas: $0.value.sorted(by: antes)) }
    return grupos.sorted { a, b in
        guard let pa = a.perguntas.first, let pb = b.perguntas.first else { return a.sigla < b.sigla }
        if antes(pa, pb) { return true }
        if antes(pb, pa) { return false }
        return a.sigla < b.sigla
    }
}

extension PastaDePerguntas {
    /// `perguntas/` existe e é pasta: sem ela (kit não instalado) a aba Perguntas some.
    public var existe: Bool {
        var ehPasta: ObjCBool = false
        return FileManager.default.fileExists(atPath: perguntas.path, isDirectory: &ehPasta) && ehPasta.boolValue
    }
}

// MARK: - Aviso "N perguntas pendentes"

/// Por quanto tempo o aviso fica na pílula.
public let duracaoDoAvisoDePerguntas: TimeInterval = 5

public struct AvisoDePerguntas: Sendable, Equatable {
    public let quantidade: Int
    public let ateQuando: Date

    public init(quantidade: Int, ateQuando: Date) {
        self.quantidade = quantidade
        self.ateQuando = ateQuando
    }
}

/// Um aviso só, para pergunta que chega: a primeira leitura da regra só registra o número (ao abrir o app a
/// pílula mostra direto o selo); depois, aparece quando o número sobe (e então dura 5 s de novo);
/// visível, qualquer mudança troca o N no mesmo aviso; zero esconde.
public struct RegraDoAvisoDePerguntas: Sendable {
    public private(set) var aviso: AvisoDePerguntas?
    private var ultima: Int?

    public init() {}

    public mutating func contagem(_ n: Int, agora: Date) {
        defer { ultima = n }
        if n <= 0 {
            aviso = nil
            return
        }
        guard let anterior = ultima else { return }
        if n > anterior {
            aviso = AvisoDePerguntas(quantidade: n, ateQuando: agora.addingTimeInterval(duracaoDoAvisoDePerguntas))
        } else if let atual = aviso {
            aviso = AvisoDePerguntas(quantidade: n, ateQuando: atual.ateQuando)
        }
    }

    public mutating func tempo(_ agora: Date) {
        if let atual = aviso, agora >= atual.ateQuando { aviso = nil }
    }
}

public func textoDoAvisoDePerguntas(_ n: Int) -> String {
    n == 1
        ? tr("1 pergunta pendente", "1 pending question")
        : tr("\(n) perguntas pendentes", "\(n) pending questions")
}

// MARK: - Selo na pílula fechada (INA-F42)

/// O número do selo da pílula fechada: as abertas, enquanto houver e o kit estiver instalado. Some durante o aviso
/// "N perguntas pendentes", que já diz o número no título.
public func seloDePerguntas(abertas: Int, disponivel: Bool, avisoNaTela: Bool) -> Int? {
    guard disponivel, abertas > 0, !avisoNaTela else { return nil }
    return abertas
}
