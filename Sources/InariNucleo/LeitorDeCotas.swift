import Foundation

public protocol ClienteHTTP: Sendable {
    func get(_ url: URL, token: String) async throws -> (status: Int, corpo: Data, retryAfter: String?)
}

/// Recusa todo redirecionamento (o token não pode seguir para outro endereço).
private final class SemRedirecionamento: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

public struct ClienteURLSession: ClienteHTTP {
    private let sessao: URLSession
    private let delegate = SemRedirecionamento()

    public init() {
        let configuracao = URLSessionConfiguration.ephemeral
        configuracao.timeoutIntervalForRequest = 15
        configuracao.timeoutIntervalForResource = 15
        configuracao.urlCache = nil
        sessao = URLSession(configuration: configuracao)
    }

    public func get(_ url: URL, token: String) async throws -> (status: Int, corpo: Data, retryAfter: String?) {
        var pedido = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        pedido.httpMethod = "GET"
        pedido.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        pedido.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        let (dados, resposta) = try await sessao.data(for: pedido, delegate: delegate)
        guard let http = resposta as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return (http.statusCode, dados, http.value(forHTTPHeaderField: "Retry-After"))
    }
}

public enum EstadoDaChave: Sendable, Equatable {
    case sem, lendo, pronta, negada(ErroDoCofre)
}

public enum DesfechoDaLeitura: Sendable, Equatable {
    /// `semContas`: a pasta de logins não pôde ser lida; nada foi lido nem gravado.
    case lidas, ocupado, semChave, chaveNaoServe, semContas, negada(ErroDoCofre)
}

/// Lê a cota de todas as contas com a chave do Keychain e guarda o resultado, sem segredo, em `cache`.
/// Com `cofre`, a chave que abriu um login fica guardada para a próxima execução (INA-F31).
public actor LeitorDeCotas {
    private static let enderecoDeUso = URL(string: "https://api.anthropic.com/api/oauth/usage")!
    private static let enderecoDoPerfil = URL(string: "https://api.anthropic.com/api/oauth/profile")!
    private static let esperaPadrao: TimeInterval = 300
    private static let esperaMaxima: TimeInterval = 3600
    private static let tamanhoDaChave = 16

    private let loja: LojaDeContas
    private let cache: URL
    private let senha: any FonteDaSenha
    private let http: any ClienteHTTP
    private let cofre: (any CofreDaChave)?
    private let relogio: @Sendable () -> Date

    private var chave: ChaveDoApp?
    /// A chave em uso já está no cofre (veio dele ou foi guardada depois de abrir um login).
    private var chaveNoCofre = false
    /// Alguma conta da leitura em curso decifrou o login com a chave.
    private var decifrouAlgum = false
    /// Na última vez em que foi lida, a conta em uso não abriu com a chave: o gesto pede a senha de novo.
    private var ativaNaoAbriu = false
    private var lendo = false
    private var tentarDepois: [String: Date] = [:]
    /// A última ida à rede de cada conta (o intervalo das contas que não estão em uso conta daqui).
    private var tentadaEm: [String: Date] = [:]
    public private(set) var estadoDaChave: EstadoDaChave = .sem
    /// Falso quando a última leitura não conseguiu ir ao disco (vale só na memória).
    public private(set) var guardouNoDisco = true
    /// A última leitura feita por este leitor; vence o disco (que pode não ter gravado).
    private var ultimas: [String: Cota]?

    public init(
        loja: LojaDeContas, cache: URL, senha: any FonteDaSenha, http: any ClienteHTTP,
        cofre: (any CofreDaChave)? = nil, relogio: @escaping @Sendable () -> Date = Date.init
    ) {
        self.loja = loja
        self.cache = cache
        self.senha = senha
        self.http = http
        self.cofre = cofre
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

    public func lerComGesto() async -> DesfechoDaLeitura {
        if lendo { return .ocupado }
        lendo = true
        defer { lendo = false }
        // Sem lista de contas não vale pedir a senha.
        guard (try? loja.contas()) != nil else { return .semContas }
        if ativaNaoAbriu, let velha = chave { // senha do Claude trocada: a chave (talvez do cofre) é a antiga
            velha.descartar()
            chave = nil
            chaveNoCofre = false
            ativaNaoAbriu = false
        }
        if chave == nil {
            estadoDaChave = .lendo
            let texto: String
            do {
                texto = try await senha.lerSenha()
            } catch {
                estadoDaChave = .negada(error)
                return .negada(error)
            }
            guard !texto.isEmpty else {
                estadoDaChave = .negada(.negou)
                return .negada(.negou)
            }
            chave = ChaveDoApp(senha: texto) // a senha sai de escopo aqui
            estadoDaChave = .pronta
        }
        return await relerTodas()
    }

    /// Relê com a chave já pronta. `outrasACada`: a conta em uso é lida sempre e as outras só quando a última
    /// ida à rede delas tem pelo menos esse tanto de segundos; `nil` lê todas.
    public func reler(outrasACada: TimeInterval? = nil) async -> DesfechoDaLeitura {
        if lendo { return .ocupado }
        guard chave != nil else { return .semChave }
        lendo = true
        defer { lendo = false }
        return await relerTodas(outrasACada: outrasACada)
    }

    /// Retoma a chave guardada no cofre (app reaberto), sem pedir a senha. Verdadeiro se a chave ficou pronta.
    /// Chave de tamanho errado é apagada do cofre; a que não abre login nenhum cai na primeira leitura.
    public func retomar() async -> Bool {
        guard chave == nil else { return estadoDaChave == .pronta }
        guard !lendo, let cofre else { return false }
        lendo = true
        defer { lendo = false }
        guard let guardada = await cofre.ler() else { return false }
        guard guardada.comBytes({ $0.count }) == Self.tamanhoDaChave else {
            guardada.descartar()
            await cofre.apagar()
            return false
        }
        chave = guardada
        chaveNoCofre = true
        estadoDaChave = .pronta
        return true
    }

    /// Descarta a chave da memória e do cofre.
    public func esquecerChave() async {
        chave?.descartar()
        chave = nil
        chaveNoCofre = false
        ativaNaoAbriu = false
        estadoDaChave = .sem
        await cofre?.apagar()
    }

    // MARK: leitura

    private struct Leitura {
        var cota: Cota?
        var erro: ErroDeCota?
        var chaveRuim = false
        var email: String?
    }

    private func relerTodas(outrasACada: TimeInterval? = nil) async -> DesfechoDaLeitura {
        guard let chave else { return .semChave }
        guard let contas = try? loja.contas().filter({ $0.salva || $0.ativa }) else { return .semContas }
        let antes = ultimas ?? lerCache()
        var depois: [String: Cota] = [:]
        var tentadas = 0
        var ruins = 0
        var puladas = 0
        decifrouAlgum = false
        for conta in contas {
            let velho = antes[conta.id] ?? Cota()
            if let intervalo = outrasACada, !conta.ativa, let ultima = tentadaEm[conta.id],
               relogio().timeIntervalSince(ultima) < intervalo {
                depois[conta.id] = velho
                puladas += 1
                continue
            }
            if let ate = tentarDepois[conta.id], ate > relogio() {
                var parada = velho
                parada.erro = .limite
                depois[conta.id] = parada
                puladas += 1 // em espera por 429: não foi verificada nesta rodada
                continue
            }
            tentadaEm[conta.id] = relogio()
            let leitura = await lerConta(conta, chave: chave, velho: velho)
            tentadas += 1
            if leitura.chaveRuim { ruins += 1 }
            if conta.ativa { ativaNaoAbriu = leitura.chaveRuim }
            var nova = leitura.cota ?? velho // o erro não apaga o último uso bom
            nova.erro = leitura.erro
            nova.email = leitura.email ?? velho.email
            nova.tentarDepois = nil
            depois[conta.id] = nova
        }
        // Só com todas tentadas (nenhuma pulada por intervalo nem em espera por 429): a conta em uso sozinha com login torto não prova que a chave não serve.
        // Conta sem login não conta a favor da chave: basta nenhuma ter decifrado.
        if ruins > 0, !decifrouAlgum, puladas == 0 {
            await esquecerChave()
            return .chaveNaoServe
        }
        if decifrouAlgum, !chaveNoCofre, let cofre {
            chaveNoCofre = await cofre.guardar(chave) // falhou: tenta de novo na próxima leitura
        }
        ultimas = depois
        guardouNoDisco = gravarCache(depois)
        return .lidas
    }

    private func lerConta(_ conta: ContaGuardada, chave: ChaveDoApp, velho: Cota) async -> Leitura {
        let token: String
        switch tokenDaContaLida(conta, chave: chave) {
        case .venceu: return Leitura(erro: .venceu)
        case .chaveRuim: return Leitura(erro: .venceu, chaveRuim: true)
        case .semLogin: return Leitura() // mantém o último uso, sem erro: a próxima leitura acerta
        case let .token(t): token = t
        }
        let resposta: (status: Int, corpo: Data, retryAfter: String?)
        do {
            resposta = try await http.get(Self.enderecoDeUso, token: token)
        } catch {
            return Leitura(erro: .rede)
        }
        switch resposta.status {
        case 401: return Leitura(erro: .venceu)
        case 429:
            tentarDepois[conta.id] = relogio().addingTimeInterval(espera(resposta.retryAfter))
            return Leitura(erro: .limite)
        case 200..<300: break
        default: return Leitura(erro: .rede)
        }
        let agora = relogio()
        guard let lida = cotaDoCorpo(resposta.corpo, lidaEm: agora) else { return Leitura(erro: .formato) }
        tentarDepois[conta.id] = nil
        let email = velho.email == nil ? await emailDoPerfil(token: token, uuid: conta.id) : nil
        return Leitura(
            cota: Cota(cincoHoras: lida.cincoHoras, semana: lida.semana, lidaEm: agora), email: email)
    }

    /// `semLogin`: a conta deixou de ser a ativa durante a leitura e não tem login guardado para ler.
    private enum LoginLido { case venceu, chaveRuim, semLogin, token(String) }

    /// Sem login (ou config ilegível) = venceu, sem culpar a chave; texto que não decifra ou não é JSON = chave ruim.
    /// A conta ativa na lista lê o `config.json` do app só se ele ainda for dela, conferido no mesmo instantâneo
    /// de onde sai o token: trocada por fora no meio da leitura, lê o login guardado (A2-6).
    private func tokenDaContaLida(_ conta: ContaGuardada, chave: ChaveDoApp) -> LoginLido {
        var pares: [(String, JSONOrdenado)]?
        if conta.ativa {
            pares = try? loja.app.lerConfig()
            if let doApp = pares, JSONOrdenado.objeto(doApp)["lastKnownAccountUuid"]?.comoTexto != conta.id {
                guard let guardado = try? loja.configDoPerfil(conta.id) else { return .semLogin }
                pares = guardado
            }
        } else {
            pares = try? loja.configDoPerfil(conta.id)
        }
        guard let pares, let bruto = JSONOrdenado.objeto(pares)["oauth:tokenCacheV2"]?.comoTexto, !bruto.isEmpty
        else { return .venceu }
        do {
            let texto = try decifrar(bruto, com: chave)
            let lido = try tokenDaConta(texto, conta: conta.id, agora: relogio())
            decifrouAlgum = true // decifrou e é JSON: a chave abriu o login, com ou sem token válido
            guard let token = lido else { return .venceu }
            return .token(token)
        } catch {
            return .chaveRuim
        }
    }

    /// O e-mail do perfil, ou `nil` em qualquer falha (a cota não depende dele). Perfil de outra conta não vale.
    private func emailDoPerfil(token: String, uuid: String) async -> String? {
        guard let r = try? await http.get(Self.enderecoDoPerfil, token: token), (200..<300).contains(r.status),
              let raiz = (try? JSONSerialization.jsonObject(with: r.corpo)) as? [String: Any],
              let conta = raiz["account"] as? [String: Any]
        else { return nil }
        if let outro = conta["uuid"], (outro as? String) != uuid { return nil }
        return emailValido(conta["email"])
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
