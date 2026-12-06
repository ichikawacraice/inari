import CommonCrypto
import Foundation
import Synchronization
import Testing
@testable import InariNucleo

// MARK: ajudantes

private func derivar(_ senha: String) -> [UInt8] {
    var saida = [UInt8](repeating: 0, count: 16)
    let sal = Array("saltysalt".utf8)
    _ = CCKeyDerivationPBKDF(
        CCPBKDFAlgorithm(kCCPBKDF2), senha, senha.utf8.count, sal, sal.count,
        CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA1), 1003, &saida, saida.count)
    return saida
}

private func cifrar(_ texto: String, senha: String = "peanuts") -> String {
    let chave = derivar(senha)
    let entrada = Array(texto.utf8)
    let iv = [UInt8](repeating: 0x20, count: 16)
    var saida = [UInt8](repeating: 0, count: entrada.count + 16)
    var tamanho = 0
    _ = CCCrypt(
        CCOperation(kCCEncrypt), CCAlgorithm(kCCAlgorithmAES), CCOptions(kCCOptionPKCS7Padding),
        chave, chave.count, iv, entrada, entrada.count, &saida, saida.count, &tamanho)
    return Data(Array("v10".utf8) + saida.prefix(tamanho)).base64EncodedString()
}

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

private func login(conta: String, token: String) -> String {
    let expira = (t0.timeIntervalSince1970 + 3600) * 1000
    let cache: [String: Any] = ["acct:\(conta)|x user:profile": ["token": token, "expiresAt": expira]]
    return String(decoding: try! JSONSerialization.data(withJSONObject: cache), as: UTF8.self)
}

private func config(_ pares: [(String, JSONOrdenado)]) -> String {
    JSONOrdenado.objeto(pares).texto(recuo: .tabulacao)
}

private func escrever(_ texto: String, em url: URL) throws {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try texto.write(to: url, atomically: true, encoding: .utf8)
}

private func corpo(_ json: String) -> Data { Data(json.utf8) }

private let corpoBom = #"{"five_hour":{"utilization":42.5,"resets_at":"2026-12-03T18:00:00.123Z"},"seven_day":{"utilization":10,"resets_at":"2026-12-08T00:00:00Z"}}"#

actor Portao {
    private var aberto = false
    private var esperando: [CheckedContinuation<Void, Never>] = []
    func esperar() async {
        if aberto { return }
        await withCheckedContinuation { esperando.append($0) }
    }
    func abrir() {
        aberto = true
        for c in esperando { c.resume() }
        esperando = []
    }
}

enum Resp: Sendable {
    case ok(Int, Data, retryAfter: String? = nil)
    case falha
}

private struct ErroFalso: Error {}

actor ClienteFalso: ClienteHTTP {
    var uso: [String: Resp] = [:]
    var perfil: [String: Resp] = [:]
    private(set) var chamadasDeUso: [String] = []
    private(set) var chamadasDePerfil: [String] = []
    private var portao: Portao?
    private var entrou: AsyncStream<Void>.Continuation?

    func definirUso(_ token: String, _ r: Resp) { uso[token] = r }
    func definirPerfil(_ token: String, _ r: Resp) { perfil[token] = r }
    func prender(portao: Portao, aviso: AsyncStream<Void>.Continuation) { self.portao = portao; entrou = aviso }

    nonisolated func get(_ url: URL, token: String) async throws -> (status: Int, corpo: Data, retryAfter: String?) {
        try await resolver(url, token)
    }

    private func resolver(_ url: URL, _ token: String) async throws -> (status: Int, corpo: Data, retryAfter: String?) {
        let ehPerfil = url.path.hasSuffix("/profile")
        if ehPerfil { chamadasDePerfil.append(token) } else {
            chamadasDeUso.append(token)
            if let portao {
                entrou?.yield()
                await portao.esperar()
            }
        }
        guard let r = (ehPerfil ? perfil : uso)[token], case let .ok(status, dados, retry) = r else { throw ErroFalso() }
        return (status, dados, retry)
    }
}

actor SenhaFalsa: FonteDaSenha {
    let resultado: Result<String, ErroDoCofre>
    private(set) var chamadas = 0
    init(_ resultado: Result<String, ErroDoCofre>) { self.resultado = resultado }
    func lerSenha() async throws(ErroDoCofre) -> String {
        chamadas += 1
        return try resultado.get()
    }
}

/// Cofre na memória; nunca toca o Keychain.
actor CofreFalso: CofreDaChave {
    private(set) var bytes: [UInt8]?
    private(set) var apagados = 0
    init(_ bytes: [UInt8]? = nil) { self.bytes = bytes }
    func ler() async -> ChaveDoApp? { bytes.map { ChaveDoApp(bytes: $0) } }
    func guardar(_ chave: ChaveDoApp) async -> Bool { bytes = chave.comBytes { Array($0) }; return true }
    func apagar() async { bytes = nil; apagados += 1 }
}

final class RelogioFalso: Sendable {
    private let agora = Mutex(t0)
    var valor: Date { agora.withLock { $0 } }
    func definir(_ data: Date) { agora.withLock { $0 = data } }
}

private struct Cenario {
    let raiz: URL
    let loja: LojaDeContas
    let cache: URL
    let relogio: RelogioFalso

    init(logins: [(id: String, ativa: Bool, token: String?, textoCifrado: String?)]) throws {
        raiz = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let app = raiz.appendingPathComponent("app")
        let pasta = raiz.appendingPathComponent("logins")
        cache = raiz.appendingPathComponent("dados/cotas.json")
        relogio = RelogioFalso()
        loja = LojaDeContas(raiz: pasta, app: PastaDoApp(raiz: app))
        var estado: [(String, JSONOrdenado)] = []
        for l in logins {
            let cifrado = l.textoCifrado ?? l.token.map { cifrar(login(conta: l.id, token: $0)) }
            var pares: [(String, JSONOrdenado)] = []
            if let cifrado { pares.append(("oauth:tokenCacheV2", .texto(cifrado))) }
            pares.append(("lastKnownAccountUuid", .texto(l.id)))
            if l.ativa { try escrever(config(pares), em: app.appendingPathComponent("config.json")) }
            else { try escrever(config(pares), em: pasta.appendingPathComponent("contas/\(l.id)/config.json")) }
            estado.append((l.id, .objeto([("nome", .texto("Conta \(l.id)"))])))
        }
        try escrever(JSONOrdenado.objeto([("contas", .objeto(estado))]).texto(recuo: .espacos(2)), em: pasta.appendingPathComponent("estado.json"))
    }

    func leitor(senha: any FonteDaSenha, http: any ClienteHTTP, cofre: (any CofreDaChave)? = nil) -> LeitorDeCotas {
        let r = relogio
        return LeitorDeCotas(loja: loja, cache: cache, senha: senha, http: http, cofre: cofre, relogio: { r.valor })
    }

    func apagar() { try? FileManager.default.removeItem(at: raiz) }
}

private func duasContas() throws -> Cenario {
    try Cenario(logins: [("aaa", true, "TOKEN-A", nil), ("bbb", false, "TOKEN-B", nil)])
}

// MARK: testes

@Suite struct LeitorDeCotasTests {
    @Test func corpoDeCota() {
        let r = cotaDoCorpo(corpo(corpoBom), lidaEm: t0)
        #expect(r?.cincoHoras?.uso == 42.5)
        let base = ISO8601DateFormatter().date(from: "2026-12-03T18:00:00Z")!.timeIntervalSince1970
        #expect(abs((r?.cincoHoras?.renovaEm?.timeIntervalSince1970 ?? 0) - (base + 0.123)) < 0.01)
        #expect(r?.semana.uso == 10)
        #expect(r?.semana.renovaEm != nil)
        #expect(cotaDoCorpo(corpo("não é json"), lidaEm: t0) == nil)
        #expect(cotaDoCorpo(corpo(#"{"seven_day":{"utilization":true}}"#), lidaEm: t0) == nil)
        #expect(cotaDoCorpo(corpo(#"{"five_hour":"x","seven_day":{"utilization":1}}"#), lidaEm: t0) == nil)
        #expect(cotaDoCorpo(corpo(#"{"seven_day":{"utilization":1}}"#), lidaEm: t0)?.cincoHoras == nil)
    }

    @Test func leCincoHorasESemanaDeDuasContasEGravaOCache() async throws {
        let c = try duasContas(); defer { c.apagar() }
        let http = ClienteFalso()
        await http.definirUso("TOKEN-A", .ok(200, corpo(corpoBom)))
        await http.definirUso("TOKEN-B", .ok(200, corpo(#"{"five_hour":{"utilization":5},"seven_day":{"utilization":70}}"#)))
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: http)
        #expect(await leitor.lerComGesto() == .lidas)
        #expect(await leitor.estadoDaChave == .pronta)
        let cotas = await leitor.cotas()
        #expect(cotas["aaa"]?.cincoHoras?.uso == 42.5)
        #expect(cotas["aaa"]?.semana?.uso == 10)
        #expect(cotas["aaa"]?.lidaEm == t0)
        #expect(cotas["aaa"]?.erro == nil)
        #expect(cotas["bbb"]?.semana?.uso == 70)
        // outra instância lê do disco
        let outro = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: ClienteFalso())
        let doDisco = await outro.cotas()
        #expect(doDisco["aaa"]?.semana?.uso == 10)
        #expect(doDisco["bbb"]?.cincoHoras?.uso == 5)
        let atributos = try FileManager.default.attributesOfItem(atPath: c.cache.path)
        #expect((atributos[.posixPermissions] as? Int) == 0o600)
    }

    @Test func cacheQueNaoGravaMantemALeituraNaMemoria() async throws {
        let c = try duasContas(); defer { c.apagar() }
        let arquivo = c.raiz.appendingPathComponent("arquivo-comum")
        try escrever("x", em: arquivo)
        let http = ClienteFalso()
        await http.definirUso("TOKEN-A", .ok(200, corpo(corpoBom)))
        await http.definirUso("TOKEN-B", .ok(200, corpo(corpoBom)))
        let r = c.relogio
        let leitor = LeitorDeCotas(
            loja: c.loja, cache: arquivo.appendingPathComponent("cotas.json"),
            senha: SenhaFalsa(.success("peanuts")), http: http, relogio: { r.valor })
        #expect(await leitor.lerComGesto() == .lidas)
        #expect(await leitor.cotas()["aaa"]?.semana?.uso == 10)
        #expect(await leitor.cotas()["aaa"]?.lidaEm == t0)
        #expect(await leitor.guardouNoDisco == false)
    }

    @Test func zeroPorCentoEhNumero() async throws {
        let c = try Cenario(logins: [("aaa", true, "T", nil)]); defer { c.apagar() }
        let http = ClienteFalso()
        await http.definirUso("T", .ok(200, corpo(#"{"five_hour":{"utilization":0},"seven_day":{"utilization":0}}"#)))
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: http)
        _ = await leitor.lerComGesto()
        let cota = await leitor.cotas()["aaa"]
        #expect(cota?.cincoHoras?.uso == 0)
        #expect(cota?.semana?.uso == 0)
        #expect(cota?.erro == nil)
    }

    @Test func planoSemJanelaDeCincoHoras() async throws {
        let c = try Cenario(logins: [("aaa", true, "T", nil)]); defer { c.apagar() }
        let http = ClienteFalso()
        await http.definirUso("T", .ok(200, corpo(#"{"five_hour":null,"seven_day":{"utilization":33}}"#)))
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: http)
        _ = await leitor.lerComGesto()
        let cota = await leitor.cotas()["aaa"]
        #expect(cota?.cincoHoras == nil)
        #expect(cota?.semana?.uso == 33)
        #expect(cota?.erro == nil)
    }

    @Test func cinquentaEUmEmTextoEhFormato() async throws {
        let c = try Cenario(logins: [("aaa", true, "T", nil)]); defer { c.apagar() }
        let http = ClienteFalso()
        await http.definirUso("T", .ok(200, corpo(#"{"five_hour":{"utilization":"51"},"seven_day":{"utilization":3}}"#)))
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: http)
        _ = await leitor.lerComGesto()
        #expect(await leitor.cotas()["aaa"]?.erro == .formato)
    }

    @Test func quatrocentosEUmVenceEMantemOUsoELidaEmAnteriores() async throws {
        let c = try Cenario(logins: [("aaa", true, "T", nil)]); defer { c.apagar() }
        let http = ClienteFalso()
        await http.definirUso("T", .ok(200, corpo(corpoBom)))
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: http)
        _ = await leitor.lerComGesto()
        await http.definirUso("T", .ok(401, Data()))
        c.relogio.definir(t0.addingTimeInterval(600))
        #expect(await leitor.reler() == .lidas)
        let cota = await leitor.cotas()["aaa"]
        #expect(cota?.erro == .venceu)
        #expect(cota?.semana?.uso == 10)
        #expect(cota?.cincoHoras?.uso == 42.5)
        #expect(cota?.lidaEm == t0)
    }

    @Test func outrosErrosDeRede() async throws {
        let c = try duasContas(); defer { c.apagar() }
        let http = ClienteFalso()
        await http.definirUso("TOKEN-A", .ok(500, Data()))
        // TOKEN-B sem resposta: o cliente lança
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: http)
        _ = await leitor.lerComGesto()
        let cotas = await leitor.cotas()
        #expect(cotas["aaa"]?.erro == .rede)
        #expect(cotas["bbb"]?.erro == .rede)
    }

    @Test func quatrocentosEVinteENoveMarcaTentarDepoisENaoRelePelaRede() async throws {
        let c = try Cenario(logins: [("aaa", true, "T", nil)]); defer { c.apagar() }
        let http = ClienteFalso()
        await http.definirUso("T", .ok(429, Data(), retryAfter: "120"))
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: http)
        _ = await leitor.lerComGesto()
        let cota = await leitor.cotas()["aaa"]
        #expect(cota?.erro == .limite)
        #expect(cota?.tentarDepois == t0.addingTimeInterval(120))
        #expect(await http.chamadasDeUso.count == 1)
        c.relogio.definir(t0.addingTimeInterval(60))
        #expect(await leitor.reler() == .lidas)
        #expect(await http.chamadasDeUso.count == 1)
        #expect(await leitor.cotas()["aaa"]?.erro == .limite)
        // vencido o prazo, volta a ler
        c.relogio.definir(t0.addingTimeInterval(121))
        await http.definirUso("T", .ok(200, corpo(corpoBom)))
        _ = await leitor.reler()
        #expect(await http.chamadasDeUso.count == 2)
        #expect(await leitor.cotas()["aaa"]?.erro == nil)
    }

    @Test func relerComIntervaloLeSoAAtivaAteVencerOIntervalo() async throws {
        let c = try duasContas(); defer { c.apagar() }
        let http = ClienteFalso()
        await http.definirUso("TOKEN-A", .ok(200, corpo(corpoBom)))
        await http.definirUso("TOKEN-B", .ok(200, corpo(#"{"five_hour":{"utilization":5},"seven_day":{"utilization":70}}"#)))
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: http)
        #expect(await leitor.lerComGesto() == .lidas)
        #expect(await http.chamadasDeUso == ["TOKEN-A", "TOKEN-B"])
        c.relogio.definir(t0.addingTimeInterval(60))
        #expect(await leitor.reler(outrasACada: 300) == .lidas)
        #expect(await http.chamadasDeUso == ["TOKEN-A", "TOKEN-B", "TOKEN-A"])
        let cotas = await leitor.cotas()
        #expect(cotas["aaa"]?.lidaEm == t0.addingTimeInterval(60))
        #expect(cotas["bbb"]?.semana?.uso == 70)
        #expect(cotas["bbb"]?.lidaEm == t0)
        c.relogio.definir(t0.addingTimeInterval(300))
        _ = await leitor.reler(outrasACada: 300)
        #expect(await http.chamadasDeUso.suffix(2) == ["TOKEN-A", "TOKEN-B"])
    }

    @Test func ativaComChaveRuimNaoDescartaAChaveQuandoOutrasForamPuladas() async throws {
        let c = try duasContas(); defer { c.apagar() }
        let http = ClienteFalso()
        await http.definirUso("TOKEN-A", .ok(200, corpo(corpoBom)))
        await http.definirUso("TOKEN-B", .ok(200, corpo(corpoBom)))
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: http)
        _ = await leitor.lerComGesto()
        // o login da ativa passa a não decifrar com a chave
        let configDaAtiva = c.raiz.appendingPathComponent("app/config.json")
        try escrever(config([("oauth:tokenCacheV2", .texto(cifrar("x", senha: "outra"))), ("lastKnownAccountUuid", .texto("aaa"))]), em: configDaAtiva)
        c.relogio.definir(t0.addingTimeInterval(60))
        #expect(await leitor.reler(outrasACada: 300) == .lidas)
        #expect(await leitor.estadoDaChave == .pronta)
    }

    @Test func ativaComChaveRuimPreservaChaveQuandoOutroPerfilAguarda() async throws {
        let c = try duasContas(); defer { c.apagar() }
        let http = ClienteFalso()
        await http.definirUso("TOKEN-A", .ok(200, corpo(corpoBom)))
        await http.definirUso("TOKEN-B", .ok(429, Data(), retryAfter: "120"))
        let cofre = CofreFalso()
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: http, cofre: cofre)
        #expect(await leitor.lerComGesto() == .lidas)
        #expect(await leitor.cotas()["bbb"]?.erro == .limite)
        // a conta ativa passa a ter um login que a chave não decifra; o perfil salvo segue em espera
        let ilegivel = cifrar(login(conta: "aaa", token: "TOKEN-A"), senha: "outra")
        try escrever(config([("oauth:tokenCacheV2", .texto(ilegivel)), ("lastKnownAccountUuid", .texto("aaa"))]),
                     em: c.raiz.appendingPathComponent("app/config.json"))
        c.relogio.definir(t0.addingTimeInterval(30))
        #expect(await leitor.reler() == .lidas)
        #expect(await leitor.estadoDaChave == .pronta)
        #expect(await cofre.apagados == 0)
        // vencida a espera, com o perfil também ilegível: a rodada que tentou todas descarta
        try escrever(config([("oauth:tokenCacheV2", .texto(cifrar(login(conta: "bbb", token: "TOKEN-B"), senha: "outra"))),
                             ("lastKnownAccountUuid", .texto("bbb"))]),
                     em: c.raiz.appendingPathComponent("logins/contas/bbb/config.json"))
        c.relogio.definir(t0.addingTimeInterval(200))
        #expect(await leitor.reler() == .chaveNaoServe)
        #expect(await leitor.estadoDaChave == .sem)
    }

    @Test func retryAfterSemCabecalhoEForaDosLimites() async throws {
        let casos: [(String?, TimeInterval)] = [(nil, 300), ("0", 1), ("99999", 3600), ("lixo", 300)]
        for (cabecalho, esperado) in casos {
            let c = try Cenario(logins: [("aaa", true, "T", nil)]); defer { c.apagar() }
            let http = ClienteFalso()
            await http.definirUso("T", .ok(429, Data(), retryAfter: cabecalho))
            let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: http)
            _ = await leitor.lerComGesto()
            #expect(await leitor.cotas()["aaa"]?.tentarDepois == t0.addingTimeInterval(esperado))
        }
        // data HTTP
        let c = try Cenario(logins: [("aaa", true, "T", nil)]); defer { c.apagar() }
        let http = ClienteFalso()
        let data = "Sun, 27 Sep 2026 08:30:00 GMT"
        await http.definirUso("T", .ok(429, Data(), retryAfter: data))
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: http)
        _ = await leitor.lerComGesto()
        // data no passado em relação ao relógio: o mínimo de 1 s
        #expect(await leitor.cotas()["aaa"]?.tentarDepois == t0.addingTimeInterval(1))
    }

    @Test func chaveQueNaoAbreNenhumaContaEDescartadaECacheFicaIgual() async throws {
        let c = try duasContas(); defer { c.apagar() }
        let http = ClienteFalso()
        await http.definirUso("TOKEN-A", .ok(200, corpo(corpoBom)))
        await http.definirUso("TOKEN-B", .ok(200, corpo(corpoBom)))
        let bom = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: http)
        #expect(await bom.lerComGesto() == .lidas)
        let antes = try Data(contentsOf: c.cache)
        let ruim = c.leitor(senha: SenhaFalsa(.success("outra")), http: http)
        #expect(await ruim.lerComGesto() == .chaveNaoServe)
        #expect(await ruim.estadoDaChave == .sem)
        #expect(try Data(contentsOf: c.cache) == antes)
        #expect(await ruim.reler() == .semChave)
    }

    @Test func umaContaComLoginTortoNaoDerrubaAOutra() async throws {
        let c = try Cenario(logins: [
            ("aaa", true, "TOKEN-A", nil),
            ("bbb", false, nil, cifrar("isto não é json")),
        ]); defer { c.apagar() }
        let http = ClienteFalso()
        await http.definirUso("TOKEN-A", .ok(200, corpo(corpoBom)))
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: http)
        #expect(await leitor.lerComGesto() == .lidas)
        #expect(await leitor.estadoDaChave == .pronta)
        let cotas = await leitor.cotas()
        #expect(cotas["aaa"]?.semana?.uso == 10)
        #expect(cotas["bbb"]?.erro == .venceu)
    }

    @Test func contaSemLoginVenceSemCulparAChave() async throws {
        let c = try Cenario(logins: [("aaa", true, "TOKEN-A", nil), ("bbb", false, nil, nil)]); defer { c.apagar() }
        let http = ClienteFalso()
        await http.definirUso("TOKEN-A", .ok(200, corpo(corpoBom)))
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: http)
        #expect(await leitor.lerComGesto() == .lidas)
        #expect(await leitor.cotas()["bbb"]?.erro == .venceu)
        #expect(await leitor.estadoDaChave == .pronta)
    }

    @Test func senhaNegadaNaoChamaARede() async throws {
        let c = try duasContas(); defer { c.apagar() }
        for resultado in [Result<String, ErroDoCofre>.failure(.negou), .success("")] {
            let http = ClienteFalso()
            let leitor = c.leitor(senha: SenhaFalsa(resultado), http: http)
            #expect(await leitor.lerComGesto() == .negada(.negou))
            #expect(await leitor.estadoDaChave == .negada(.negou))
            #expect(await http.chamadasDeUso.isEmpty)
            #expect(await leitor.reler() == .semChave)
        }
        let semResposta = c.leitor(senha: SenhaFalsa(.failure(.semResposta)), http: ClienteFalso())
        #expect(await semResposta.lerComGesto() == .negada(.semResposta))
    }

    @Test func pedeASenhaUmaVezSo() async throws {
        let c = try duasContas(); defer { c.apagar() }
        let http = ClienteFalso()
        await http.definirUso("TOKEN-A", .ok(200, corpo(corpoBom)))
        await http.definirUso("TOKEN-B", .ok(200, corpo(corpoBom)))
        let senha = SenhaFalsa(.success("peanuts"))
        let leitor = c.leitor(senha: senha, http: http)
        #expect(await leitor.lerComGesto() == .lidas)
        #expect(await leitor.lerComGesto() == .lidas)
        #expect(await senha.chamadas == 1)
    }

    @Test func configDoAppIlegivelEhSemContasENaoPedeASenha() async throws {
        let c = try duasContas(); defer { c.apagar() }
        try escrever("{ torto", em: c.raiz.appendingPathComponent("app/config.json"))
        let senha = SenhaFalsa(.success("peanuts"))
        let http = ClienteFalso()
        let leitor = c.leitor(senha: senha, http: http)
        #expect(await leitor.lerComGesto() == .semContas)
        #expect(await senha.chamadas == 0)
        #expect(await http.chamadasDeUso.isEmpty)
    }

    @Test func relerSemChaveEhSemChave() async throws {
        let c = try duasContas(); defer { c.apagar() }
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: ClienteFalso())
        #expect(await leitor.reler() == .semChave)
    }

    @Test func esquecerAChaveVoltaAoEstadoSem() async throws {
        let c = try duasContas(); defer { c.apagar() }
        let http = ClienteFalso()
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: http)
        _ = await leitor.lerComGesto()
        await leitor.esquecerChave()
        #expect(await leitor.estadoDaChave == .sem)
        #expect(await leitor.reler() == .semChave)
    }

    @Test func duasLeiturasAoMesmoTempoUmaEhOcupado() async throws {
        let c = try Cenario(logins: [("aaa", true, "T", nil)]); defer { c.apagar() }
        let http = ClienteFalso()
        await http.definirUso("T", .ok(200, corpo(corpoBom)))
        let portao = Portao()
        let (avisos, aviso) = AsyncStream<Void>.makeStream()
        await http.prender(portao: portao, aviso: aviso)
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: http)
        let primeira = Task { await leitor.lerComGesto() }
        for await _ in avisos { break } // a primeira está dentro da rede
        #expect(await leitor.reler() == .ocupado)
        #expect(await leitor.lerComGesto() == .ocupado)
        await portao.abrir()
        #expect(await primeira.value == .lidas)
    }

    /// A2-6: a conta que a lista dava como ativa trocou por fora (a página de contas) enquanto a leitura esperava
    /// a rede. O `config.json` do app já era da outra conta, e o login guardado e válido virava "vencido".
    @Test func trocaExternaDuranteALeituraNaoVenceOLoginGuardado() async throws {
        let c = try Cenario(logins: [("bbb", false, "TOKEN-B", nil), ("aaa", true, "TOKEN-A", nil)]); defer { c.apagar() }
        let fm = FileManager.default
        let perfilA = c.loja.perfil("aaa").appendingPathComponent("config.json")
        try fm.createDirectory(at: perfilA.deletingLastPathComponent(), withIntermediateDirectories: true)
        try fm.copyItem(at: c.loja.app.config, to: perfilA) // A tem o login guardado, como depois de qualquer troca
        let http = ClienteFalso()
        await http.definirUso("TOKEN-A", .ok(200, corpo(corpoBom)))
        await http.definirUso("TOKEN-B", .ok(200, corpo(corpoBom)))
        let portao = Portao()
        let (avisos, aviso) = AsyncStream<Void>.makeStream()
        await http.prender(portao: portao, aviso: aviso)
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: http)
        let leitura = Task { await leitor.lerComGesto() }
        for await _ in avisos { break } // a leitura de B está na rede
        try fm.removeItem(at: c.loja.app.config)
        try fm.copyItem(at: c.loja.perfil("bbb").appendingPathComponent("config.json"), to: c.loja.app.config)
        await portao.abrir()
        #expect(await leitura.value == .lidas)
        let cotas = await leitor.cotas()
        #expect(cotas["aaa"]?.erro == nil)
        #expect(cotas["aaa"]?.semana?.uso == 10)
        #expect(await http.chamadasDeUso == ["TOKEN-B", "TOKEN-A"])
    }

    @Test func emailDoPerfilEntraEOutroUuidNaoVale() async throws {
        let c = try duasContas(); defer { c.apagar() }
        let http = ClienteFalso()
        await http.definirUso("TOKEN-A", .ok(200, corpo(corpoBom)))
        await http.definirUso("TOKEN-B", .ok(200, corpo(corpoBom)))
        await http.definirPerfil("TOKEN-A", .ok(200, corpo(#"{"account":{"uuid":"aaa","email":"a@exemplo.com"}}"#)))
        await http.definirPerfil("TOKEN-B", .ok(200, corpo(#"{"account":{"uuid":"outra","email":"b@exemplo.com"}}"#)))
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: http)
        _ = await leitor.lerComGesto()
        let cotas = await leitor.cotas()
        #expect(cotas["aaa"]?.email == "a@exemplo.com")
        #expect(cotas["bbb"]?.email == nil)
        #expect(cotas["bbb"]?.erro == nil)
        // quem já tem e-mail não pede o perfil de novo
        let antes = await http.chamadasDePerfil.count
        _ = await leitor.reler()
        #expect(await http.chamadasDePerfil.count == antes + 1) // só a bbb, que segue sem e-mail
    }

    @Test func emailInvalidoNaoVale() {
        #expect(emailValido("a@b.com") == "a@b.com")
        #expect(emailValido("a b@c.com") == nil)
        #expect(emailValido("a@@c.com") == nil)
        #expect(emailValido("semarroba") == nil)
        #expect(emailValido("a@c\u{07}.com") == nil)
        #expect(emailValido(String(repeating: "a", count: 250) + "@b.com") == nil)
    }

    @Test func cacheNaoContemOTokenNemOauth() async throws {
        let c = try duasContas(); defer { c.apagar() }
        let http = ClienteFalso()
        await http.definirUso("TOKEN-A", .ok(200, corpo(corpoBom)))
        await http.definirUso("TOKEN-B", .ok(401, Data()))
        await http.definirPerfil("TOKEN-A", .ok(200, corpo(#"{"account":{"email":"a@exemplo.com"}}"#)))
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: http)
        _ = await leitor.lerComGesto()
        let texto = try String(contentsOf: c.cache, encoding: .utf8)
        #expect(!texto.contains("TOKEN"))
        #expect(!texto.contains("oauth"))
        #expect(!texto.contains("peanuts"))
        #expect(!texto.contains("tentarDepois"))
    }

    @Test func cacheTortoEVazio() async throws {
        let c = try duasContas(); defer { c.apagar() }
        try escrever("{ isto não", em: c.cache)
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: ClienteFalso())
        #expect(await leitor.cotas().isEmpty)
    }

    // MARK: chave guardada (INA-F31)

    @Test func gestoQueAbreUmLoginGuardaAChave() async throws {
        let c = try duasContas(); defer { c.apagar() }
        let http = ClienteFalso()
        await http.definirUso("TOKEN-A", .ok(200, corpo(corpoBom)))
        let cofre = CofreFalso()
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: http, cofre: cofre)
        #expect(await leitor.lerComGesto() == .lidas)
        #expect(await cofre.bytes == derivar("peanuts"))
    }

    @Test func gestoComChaveQueNaoAbreNadaNaoGuardaEApaga() async throws {
        let c = try duasContas(); defer { c.apagar() }
        let cofre = CofreFalso()
        let leitor = c.leitor(senha: SenhaFalsa(.success("outra")), http: ClienteFalso(), cofre: cofre)
        #expect(await leitor.lerComGesto() == .chaveNaoServe)
        #expect(await cofre.bytes == nil)
        #expect(await cofre.apagados == 1)
    }

    @Test func gestoSemNenhumLoginNaoGuardaAChave() async throws {
        let c = try Cenario(logins: [("aaa", true, nil, nil)]); defer { c.apagar() }
        let cofre = CofreFalso()
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: ClienteFalso(), cofre: cofre)
        #expect(await leitor.lerComGesto() == .lidas)
        #expect(await cofre.bytes == nil)
    }

    @Test func retomarComChaveGuardadaLeSemPedirASenha() async throws {
        let c = try duasContas(); defer { c.apagar() }
        let http = ClienteFalso()
        await http.definirUso("TOKEN-A", .ok(200, corpo(corpoBom)))
        let senha = SenhaFalsa(.success("peanuts"))
        let leitor = c.leitor(senha: senha, http: http, cofre: CofreFalso(derivar("peanuts")))
        #expect(await leitor.retomar())
        #expect(await leitor.estadoDaChave == .pronta)
        #expect(await leitor.reler() == .lidas)
        #expect(await leitor.cotas()["aaa"]?.semana?.uso == 10)
        #expect(await senha.chamadas == 0)
    }

    @Test func retomarComChaveQueNaoServeApagaOCofre() async throws {
        let c = try duasContas(); defer { c.apagar() }
        let cofre = CofreFalso(derivar("outra"))
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: ClienteFalso(), cofre: cofre)
        #expect(await leitor.retomar())
        #expect(await leitor.reler() == .chaveNaoServe)
        #expect(await leitor.estadoDaChave == .sem)
        #expect(await cofre.bytes == nil)
    }

    @Test func retomarSemChaveValidaNoCofreFicaSemChave() async throws {
        let c = try duasContas(); defer { c.apagar() }
        for cofre in [CofreFalso(), CofreFalso([UInt8](repeating: 7, count: 15))] {
            let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: ClienteFalso(), cofre: cofre)
            #expect(await leitor.retomar() == false)
            #expect(await leitor.estadoDaChave == .sem)
            #expect(await leitor.reler() == .semChave)
        }
    }

    @Test func chaveGuardadaQueNaoAbreNadaEApagadaMesmoComContaSemLogin() async throws {
        let c = try Cenario(logins: [("aaa", true, "TOKEN-A", nil), ("bbb", false, nil, nil)]); defer { c.apagar() }
        let cofre = CofreFalso(derivar("outra"))
        let leitor = c.leitor(senha: SenhaFalsa(.success("peanuts")), http: ClienteFalso(), cofre: cofre)
        #expect(await leitor.retomar())
        #expect(await leitor.reler() == .chaveNaoServe)
        #expect(await cofre.bytes == nil)
    }

    @Test func gestoPedeASenhaDeNovoQuandoAChaveNaoAbreAContaEmUso() async throws {
        // A senha do Claude mudou: o login da conta em uso já usa a nova; o guardado no switcher, a velha.
        let c = try Cenario(logins: [
            ("aaa", true, nil, cifrar(login(conta: "aaa", token: "TOKEN-A"), senha: "peanuts")),
            ("bbb", false, nil, cifrar(login(conta: "bbb", token: "TOKEN-B"), senha: "velha")),
        ]); defer { c.apagar() }
        let http = ClienteFalso()
        await http.definirUso("TOKEN-A", .ok(200, corpo(corpoBom)))
        await http.definirUso("TOKEN-B", .ok(200, corpo(corpoBom)))
        let cofre = CofreFalso(derivar("velha"))
        let senha = SenhaFalsa(.success("peanuts"))
        let leitor = c.leitor(senha: senha, http: http, cofre: cofre)
        #expect(await leitor.retomar())
        #expect(await leitor.reler() == .lidas)
        #expect(await leitor.cotas()["aaa"]?.erro == .venceu)
        #expect(await leitor.lerComGesto() == .lidas)
        #expect(await senha.chamadas == 1)
        #expect(await leitor.cotas()["aaa"]?.semana?.uso == 10)
        #expect(await cofre.bytes == derivar("peanuts"))
    }
}
