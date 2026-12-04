import Foundation

public protocol ClienteDoCodex: Sendable {
    func uso(token: String, conta: String) async throws -> (status: Int, corpo: Data, retryAfter: String?)
    func renovar(refreshToken: String) async throws -> (status: Int, corpo: Data)
}

/// Recusa todo redirecionamento (o token não pode seguir para outro endereço).
private final class SemRedirecionamentoDoCodex: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

public struct ClienteURLSessionDoCodex: ClienteDoCodex {
    private let sessao: URLSession
    private let delegate = SemRedirecionamentoDoCodex()

    public init() {
        let configuracao = URLSessionConfiguration.ephemeral
        configuracao.timeoutIntervalForRequest = 15
        configuracao.timeoutIntervalForResource = 15
        configuracao.urlCache = nil
        sessao = URLSession(configuration: configuracao)
    }

    public func uso(token: String, conta: String) async throws -> (status: Int, corpo: Data, retryAfter: String?) {
        var pedido = URLRequest(url: EnderecosDoCodex.uso, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        pedido.httpMethod = "GET"
        pedido.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        pedido.setValue(conta, forHTTPHeaderField: "ChatGPT-Account-Id")
        pedido.setValue("Inari", forHTTPHeaderField: "User-Agent")
        let (dados, resposta) = try await sessao.data(for: pedido, delegate: delegate)
        guard let http = resposta as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return (http.statusCode, dados, http.value(forHTTPHeaderField: "Retry-After"))
    }

    public func renovar(refreshToken: String) async throws -> (status: Int, corpo: Data) {
        var pedido = URLRequest(url: EnderecosDoCodex.token, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        pedido.httpMethod = "POST"
        pedido.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        pedido.setValue("Inari", forHTTPHeaderField: "User-Agent")
        var permitido = CharacterSet.alphanumerics
        permitido.insert(charactersIn: "-._~")
        func codificar(_ texto: String) -> String { texto.addingPercentEncoding(withAllowedCharacters: permitido) ?? "" }
        let corpo = "grant_type=refresh_token&client_id=\(codificar(EnderecosDoCodex.clientId))&refresh_token=\(codificar(refreshToken))"
        pedido.httpBody = Data(corpo.utf8)
        let (dados, resposta) = try await sessao.data(for: pedido, delegate: delegate)
        guard let http = resposta as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return (http.statusCode, dados)
    }
}

/// Lê a cota de todas as contas do Codex e guarda o resultado, sem segredo, em `cache`.
/// A conta em uso nunca é renovada (o Codex aberto guarda o refresh_token na memória e o perderia).
public actor LeitorDoCodex {
    private static let esperaPadrao: TimeInterval = 300
    private static let esperaMaxima: TimeInterval = 3600
    private static let folgaDoVencimento: TimeInterval = 60

    private let loja: LojaDoCodex
    private let cache: URL
    private let http: any ClienteDoCodex
    private let relogio: @Sendable () -> Date

    private var tentarDepois: [String: Date] = [:]
    /// A última ida à rede de cada conta (o intervalo das contas paradas conta daqui).
    private var tentadaEm: [String: Date] = [:]
    /// Contas cujo 401 sobreviveu à renovação: não voltam à rede antes desta hora.
    private var venceuAte: [String: Date] = [:]
    private var ultimas: [String: Cota]?
    private var lendo = false

    public init(
        loja: LojaDoCodex, cache: URL, http: any ClienteDoCodex,
        relogio: @escaping @Sendable () -> Date = Date.init
    ) {
        self.loja = loja
        self.cache = cache
        self.http = http
        self.relogio = relogio
    }

    /// A última leitura na memória (ou o cache em disco, antes da primeira), mais o `tentarDepois`.
    public func cotas() -> [String: Cota] {
        var mapa = ultimas ?? lerCache()
        for (id, ate) in tentarDepois where mapa[id]?.erro == .limite {
            mapa[id]?.tentarDepois = ate
        }
        return mapa
    }

    /// `outrasACada`: a conta em uso é lida sempre e as outras só quando a última ida à rede delas
    /// tem pelo menos esse tanto de segundos; `nil` lê todas.
    public func ler(outrasACada: TimeInterval? = nil) async {
        if lendo { return }
        lendo = true
        defer { lendo = false }
        let contas = loja.contas().filter { $0.salva || $0.ativa }
        let antes = ultimas ?? lerCache()
        var depois: [String: Cota] = [:]
        for conta in contas {
            let velho = antes[conta.id] ?? Cota()
            if let intervalo = outrasACada, !conta.ativa, let ultima = tentadaEm[conta.id],
               relogio().timeIntervalSince(ultima) < intervalo {
                depois[conta.id] = velho
                continue
            }
            if let ate = tentarDepois[conta.id], ate > relogio() {
                var parada = velho
                parada.erro = .limite
                depois[conta.id] = parada
                continue
            }
            if let ate = venceuAte[conta.id], ate > relogio() {
                var parada = velho
                parada.erro = .venceu
                depois[conta.id] = parada
                continue
            }
            tentadaEm[conta.id] = relogio()
            let leitura = await lerConta(conta)
            var nova = leitura.cota ?? velho // o erro não apaga o último uso bom
            nova.erro = leitura.erro
            nova.email = leitura.email ?? velho.email
            nova.tentarDepois = nil
            depois[conta.id] = nova
        }
        ultimas = depois
        _ = gravarCache(depois)
    }

    // MARK: leitura

    private struct Leitura {
        var cota: Cota?
        var erro: ErroDeCota?
        var email: String?
    }

    private func lerConta(_ conta: ContaGuardada) async -> Leitura {
        guard var login = loja.login(conta.id) else { return Leitura(erro: .venceu) }
        let email = login.email
        let agora = relogio()
        // "Em uso" vale na hora desta conta, não na da lista do começo da leitura.
        let emUso = loja.idEmUso() == conta.id
        var renovou = false
        if emUso {
            if let expira = login.expiraEm, expira <= agora { return Leitura(erro: .venceu, email: email) }
        } else if let expira = login.expiraEm, expira <= agora.addingTimeInterval(Self.folgaDoVencimento) {
            guard let novo = await renovar(conta.id) else { return Leitura(erro: .venceu, email: email) }
            login = novo
            renovou = true
        }
        var resposta: (status: Int, corpo: Data, retryAfter: String?)
        do {
            resposta = try await http.uso(token: login.accessToken, conta: conta.id)
        } catch {
            return Leitura(erro: .rede, email: email)
        }
        if resposta.status == 401, !emUso, !renovou {
            // O token parecia valer: renova uma vez e repete.
            guard let novo = await renovar(conta.id), novo.accessToken != login.accessToken else {
                return Leitura(erro: .venceu, email: email)
            }
            renovou = true
            do {
                resposta = try await http.uso(token: novo.accessToken, conta: conta.id)
            } catch {
                return Leitura(erro: .rede, email: email)
            }
        }
        switch resposta.status {
        case 401:
            if renovou { venceuAte[conta.id] = relogio().addingTimeInterval(Self.esperaMaxima) }
            return Leitura(erro: .venceu, email: email)
        case 429:
            tentarDepois[conta.id] = relogio().addingTimeInterval(espera(resposta.retryAfter))
            return Leitura(erro: .limite, email: email)
        case 200..<300: break
        default: return Leitura(erro: .rede, email: email)
        }
        let leitura = relogio()
        guard let lida = cotaDoCodex(resposta.corpo) else { return Leitura(erro: .formato, email: email) }
        tentarDepois[conta.id] = nil
        venceuAte[conta.id] = nil
        return Leitura(cota: Cota(cincoHoras: lida.cincoHoras, semana: lida.semana, lidaEm: leitura), email: email)
    }

    /// Renova o login guardado de uma conta parada, com a trava do `auth.json` presa na ida à rede.
    /// `nil` = não renovou e o guardado ficou como estava (ou a conta entrou em uso).
    private func renovar(_ id: String) async -> LoginDoCodex? {
        let http = http
        let relogio = relogio
        let novo = try? await loja.renovarGuardado(id) { atual, dados in
            guard let refresh = atual.refreshToken,
                  let resposta = try? await http.renovar(refreshToken: refresh), resposta.status == 200
            else { return nil }
            return aplicarRenovacao(dados, resposta: resposta.corpo, agora: relogio())
        }
        return novo ?? nil
    }

    /// `Retry-After` em segundos ou data HTTP; sem cabeçalho 5 min; entre 1 s e 60 min.
    private func espera(_ valor: String?) -> TimeInterval {
        let texto = (valor ?? "").trimmingCharacters(in: .whitespaces)
        var segundos = Self.esperaPadrao
        if !texto.isEmpty, texto.allSatisfy({ $0 >= "0" && $0 <= "9" }), let n = Double(texto) {
            segundos = n
        } else if !texto.isEmpty {
            let formato = DateFormatter()
            formato.locale = Locale(identifier: "en_US_POSIX")
            formato.timeZone = TimeZone(identifier: "GMT")
            formato.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
            if let data = formato.date(from: texto) { segundos = data.timeIntervalSince(relogio()) }
        }
        return min(max(segundos, 1), Self.esperaMaxima)
    }

    // MARK: cache

    private func lerCache() -> [String: Cota] {
        guard let dados = try? Data(contentsOf: cache) else { return [:] }
        let decodificador = JSONDecoder()
        decodificador.dateDecodingStrategy = .iso8601
        guard var mapa = try? decodificador.decode([String: Cota].self, from: dados) else { return [:] }
        for id in Array(mapa.keys) {
            guard LojaDeContas.idSeguro(id) else { mapa[id] = nil; continue }
            let email = emailValido(mapa[id]?.email)
            mapa[id]?.email = email
        }
        return mapa
    }

    /// Temporário + `rename`, `0600`, pasta `0700`. Falso se não gravou (a leitura fica só em `ultimas`).
    private func gravarCache(_ mapa: [String: Cota]) -> Bool {
        let codificador = JSONEncoder()
        codificador.dateEncodingStrategy = .iso8601
        codificador.outputFormatting = [.sortedKeys, .prettyPrinted]
        guard let dados = try? codificador.encode(mapa) else { return false }
        let pasta = cache.deletingLastPathComponent()
        let gestor = FileManager.default
        guard (try? gestor.createDirectory(
            at: pasta, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])) != nil
        else { return false }
        let temporario = pasta.appendingPathComponent(".\(UUID().uuidString).tmp")
        guard gestor.createFile(atPath: temporario.path, contents: dados, attributes: [.posixPermissions: 0o600]) else { return false }
        guard rename(temporario.path, cache.path) == 0 else {
            try? gestor.removeItem(at: temporario)
            return false
        }
        return true
    }
}
