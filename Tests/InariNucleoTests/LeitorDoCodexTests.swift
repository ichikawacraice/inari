import Foundation
import Testing
@testable import InariNucleo

/// Cliente falso: devolve respostas roteirizadas e conta as chamadas. Nenhuma rede.
final class ClienteFalsoDoCodex: ClienteDoCodex, @unchecked Sendable {
    private let trava = NSLock()
    private var _usos: [(token: String, conta: String)] = []
    private var _renovacoes: [String] = []
    var respostaDeUso: @Sendable (String) -> (status: Int, corpo: Data, retryAfter: String?) = { _ in (200, Data(), nil) }
    var respostaDeRenovacao: @Sendable (String) -> (status: Int, corpo: Data) = { _ in (401, Data()) }
    /// Roda dentro de `renovar`, antes da resposta (simula a demora da rede).
    var aoRenovar: (@Sendable () async -> Void)?
    /// Roda dentro de `uso`, antes da resposta.
    var aoUsar: (@Sendable (String) -> Void)?

    var usos: [(token: String, conta: String)] { trava.withLock { _usos } }
    var renovacoes: [String] { trava.withLock { _renovacoes } }

    func uso(token: String, conta: String) async throws -> (status: Int, corpo: Data, retryAfter: String?) {
        trava.withLock { _usos.append((token, conta)) }
        aoUsar?(token)
        return respostaDeUso(token)
    }

    func renovar(refreshToken: String) async throws -> (status: Int, corpo: Data) {
        trava.withLock { _renovacoes.append(refreshToken) }
        await aoRenovar?()
        return respostaDeRenovacao(refreshToken)
    }
}

final class CaixaDoTeste<T>: @unchecked Sendable {
    private let trava = NSLock()
    private var _valor: T?
    var valor: T? {
        get { trava.withLock { _valor } }
        set { trava.withLock { _valor = newValue } }
    }
}

final class RelogioDoLeitorCodex: @unchecked Sendable {
    private let trava = NSLock()
    private var agora: Date
    init(_ inicio: Date) { agora = inicio }
    var valor: Date { trava.withLock { agora } }
    func avancar(_ segundos: TimeInterval) { trava.withLock { agora = agora.addingTimeInterval(segundos) } }
}

@Suite struct LeitorDoCodexTests {
    static let contaA = "aaaa1111-0000-0000-0000-000000000001"
    static let contaB = "bbbb2222-0000-0000-0000-000000000002"
    static let inicio = Date(timeIntervalSince1970: 1_797_000_000)

    static func token(_ marca: String, exp: TimeInterval) -> String {
        AutenticacaoDoCodexTests.jwt(#"{"exp":\#(Int(exp)),"marca":"\#(marca)"}"#)
    }

    static let corpoDeUso = Data(#"{"rate_limit":{"primary_window":{"used_percent":10,"limit_window_seconds":18000,"reset_at":1797003600},"secondary_window":{"used_percent":20,"limit_window_seconds":604800,"reset_at":1797500000}}}"#.utf8)

    struct Cenario {
        let base: URL
        let loja: LojaDoCodex
        let cache: URL
        let http = ClienteFalsoDoCodex()
        let relogio = RelogioDoLeitorCodex(LeitorDoCodexTests.inicio)
        let tokenA: String
        let tokenB: String

        init(expiraA: TimeInterval = 1_797_000_000 + 86400, expiraB: TimeInterval = 1_797_000_000 + 86400) throws {
            base = FileManager.default.temporaryDirectory.appending(path: "inari-leitor-codex-\(UUID().uuidString)")
            let casa = base.appending(path: "codex")
            try FileManager.default.createDirectory(at: casa, withIntermediateDirectories: true)
            loja = LojaDoCodex(raiz: base.appending(path: "inari"), casaDoCodex: casa)
            cache = base.appending(path: "dados/cotas-codex.json")
            tokenA = LeitorDoCodexTests.token("A", exp: expiraA)
            tokenB = LeitorDoCodexTests.token("B", exp: expiraB)
            // B guardada, depois A em uso.
            let fonteB = base.appending(path: "fonte-b.json")
            try AutenticacaoDoCodexTests.auth(conta: LeitorDoCodexTests.contaB, acesso: tokenB).write(to: fonteB)
            _ = try loja.importar(fonteB, agora: LeitorDoCodexTests.inicio)
            try AutenticacaoDoCodexTests.auth(conta: LeitorDoCodexTests.contaA, acesso: tokenA)
                .write(to: casa.appending(path: "auth.json"))
        }

        var guardadoB: URL { base.appending(path: "inari/contas/\(LeitorDoCodexTests.contaB)/auth.json") }

        func leitor() -> LeitorDoCodex {
            let r = relogio
            return LeitorDoCodex(loja: loja, cache: cache, http: http, relogio: { r.valor })
        }
        func limpar() { try? FileManager.default.removeItem(at: base) }
    }

    @Test func leAEmUsoEAParada() async throws {
        let c = try Cenario(); defer { c.limpar() }
        c.http.respostaDeUso = { _ in (200, Self.corpoDeUso, nil) }
        let leitor = c.leitor()
        await leitor.ler()
        let cotas = await leitor.cotas()
        let a = try #require(cotas[Self.contaA])
        let b = try #require(cotas[Self.contaB])
        for cota in [a, b] {
            #expect(cota.erro == nil)
            #expect(cota.cincoHoras?.uso == 10)
            #expect(cota.semana?.uso == 20)
            #expect(cota.semana?.renovaEm == Date(timeIntervalSince1970: 1_797_500_000))
            #expect(cota.lidaEm == Self.inicio)
            #expect(cota.email == "a@b.co")
        }
        #expect(c.http.usos.count == 2)
        #expect(c.http.usos.contains { $0.token == c.tokenA && $0.conta == Self.contaA })
        #expect(c.http.usos.contains { $0.token == c.tokenB && $0.conta == Self.contaB })
        let texto = try String(contentsOf: c.cache, encoding: .utf8)
        for segredo in [c.tokenA, c.tokenB, "rt-antigo", AutenticacaoDoCodexTests.tokenDeIdentidade] {
            #expect(!texto.contains(segredo))
        }
        let modo = (try FileManager.default.attributesOfItem(atPath: c.cache.path)[.posixPermissions] as? Int) ?? -1
        #expect(modo == 0o600)
    }

    @Test func emUsoVencidaNaoRenova() async throws {
        let c = try Cenario(expiraA: 1_797_000_000 - 10); defer { c.limpar() }
        c.http.respostaDeUso = { _ in (200, Self.corpoDeUso, nil) }
        let leitor = c.leitor()
        await leitor.ler()
        let a = try #require(await leitor.cotas()[Self.contaA])
        #expect(a.erro == .venceu)
        #expect(c.http.renovacoes.isEmpty)
        #expect(!c.http.usos.contains { $0.conta == Self.contaA })
    }

    @Test func emUsoComUnauthorizedNaoRenova() async throws {
        let c = try Cenario(); defer { c.limpar() }
        let tokenA = c.tokenA
        c.http.respostaDeUso = { $0 == tokenA ? (401, Data(), nil) : (200, Self.corpoDeUso, nil) }
        let leitor = c.leitor()
        await leitor.ler()
        #expect(await leitor.cotas()[Self.contaA]?.erro == .venceu)
        #expect(c.http.renovacoes.isEmpty)
    }

    @Test func paradaVencidaRenovaELe() async throws {
        let c = try Cenario(expiraB: 1_797_000_000 + 30); defer { c.limpar() }
        let novoAcesso = Self.token("novo", exp: 1_797_000_000 + 864_000)
        c.http.respostaDeUso = { _ in (200, Self.corpoDeUso, nil) }
        c.http.respostaDeRenovacao = { _ in
            (200, Data(#"{"access_token":"\#(novoAcesso)","refresh_token":"rt-novo"}"#.utf8))
        }
        let leitor = c.leitor()
        await leitor.ler()
        #expect(c.http.renovacoes == ["rt-antigo"])
        #expect(c.http.usos.filter { $0.conta == Self.contaB }.map(\.token) == [novoAcesso])
        let guardado = try #require(lerLoginDoCodex(try Data(contentsOf: c.guardadoB)))
        #expect(guardado.accessToken == novoAcesso)
        #expect(guardado.refreshToken == "rt-novo")
        #expect(await leitor.cotas()[Self.contaB]?.erro == nil)
        #expect(await leitor.cotas()[Self.contaB]?.semana?.uso == 20)
    }

    @Test func renovacaoSemRefreshTokenDeixaOGuardado() async throws {
        let c = try Cenario(expiraB: 1_797_000_000 + 30); defer { c.limpar() }
        let antes = try Data(contentsOf: c.guardadoB)
        c.http.respostaDeUso = { _ in (200, Self.corpoDeUso, nil) }
        c.http.respostaDeRenovacao = { _ in (200, Data(#"{"access_token":"so-acesso"}"#.utf8)) }
        let leitor = c.leitor()
        await leitor.ler()
        #expect(await leitor.cotas()[Self.contaB]?.erro == .venceu)
        #expect(try Data(contentsOf: c.guardadoB) == antes)
        #expect(c.http.renovacoes.count == 1)
        #expect(!c.http.usos.contains { $0.conta == Self.contaB })
    }

    @Test func renovacaoComJSONTortoDeixaOGuardado() async throws {
        let c = try Cenario(expiraB: 1_797_000_000 + 30); defer { c.limpar() }
        let antes = try Data(contentsOf: c.guardadoB)
        c.http.respostaDeUso = { _ in (200, Self.corpoDeUso, nil) }
        c.http.respostaDeRenovacao = { _ in (200, Data("{torto".utf8)) }
        let leitor = c.leitor()
        await leitor.ler()
        #expect(await leitor.cotas()[Self.contaB]?.erro == .venceu)
        #expect(try Data(contentsOf: c.guardadoB) == antes)
    }

    @Test func paradaComUnauthorizedRenovaUmaVez() async throws {
        let c = try Cenario(); defer { c.limpar() }
        c.http.respostaDeUso = { _ in (401, Data(), nil) }
        c.http.respostaDeRenovacao = { _ in
            (200, Data(#"{"access_token":"outro","refresh_token":"rt-novo"}"#.utf8))
        }
        let leitor = c.leitor()
        await leitor.ler()
        #expect(c.http.renovacoes.count == 1)
        #expect(await leitor.cotas()[Self.contaB]?.erro == .venceu)
    }

    @Test func trocaDuranteARenovacaoNuncaDeixaORefreshJaUsado() async throws {
        let c = try Cenario(expiraB: 1_797_000_000 + 30); defer { c.limpar() }
        let novoAcesso = Self.token("novo", exp: 1_797_000_000 + 864_000)
        c.http.respostaDeUso = { _ in (200, Self.corpoDeUso, nil) }
        c.http.respostaDeRenovacao = { _ in
            (200, Data(#"{"access_token":"\#(novoAcesso)","refresh_token":"rt-novo"}"#.utf8))
        }
        let loja = c.loja
        let authDaCasa = c.base.appending(path: "codex/auth.json")
        let troca = CaixaDoTeste<Task<Void, Never>>()
        let casaDuranteARenovacao = CaixaDoTeste<Data>()
        c.http.aoRenovar = {
            troca.valor = Task.detached { _ = try? loja.trocar(para: Self.contaB, agora: Date()) }
            try? await Task.sleep(for: .milliseconds(400))
            casaDuranteARenovacao.valor = try? Data(contentsOf: authDaCasa)
        }
        await c.leitor().ler()
        await troca.valor?.value
        // Enquanto a renovação estava na rede, a casa seguia com a conta A (a troca esperou a trava).
        #expect(lerLoginDoCodex(try #require(casaDuranteARenovacao.valor))?.conta == Self.contaA)
        // Depois da troca o Codex fica com o refresh novo, nunca com o já usado.
        let casa = try #require(lerLoginDoCodex(try Data(contentsOf: authDaCasa)))
        #expect(casa.conta == Self.contaB)
        #expect(casa.refreshToken == "rt-novo")
    }

    @Test func contaQueViraEmUsoEntreAListaEALeituraNaoRenova() async throws {
        let c = try Cenario(); defer { c.limpar() }
        // C: guardada, com o acesso quase vencendo; entra depois de B na lista.
        let fonteC = c.base.appending(path: "fonte-c.json")
        let contaC = "cccc3333-0000-0000-0000-000000000003"
        let acessoC = Self.token("C", exp: 1_797_000_000 + 30)
        let authC = AutenticacaoDoCodexTests.auth(conta: contaC, acesso: acessoC)
        try authC.write(to: fonteC)
        _ = try c.loja.importar(fonteC, agora: Self.inicio)
        let authDaCasa = c.base.appending(path: "codex/auth.json")
        let tokenB = c.tokenB
        let virou = CaixaDoTeste<Bool>()
        c.http.respostaDeUso = { _ in (200, Self.corpoDeUso, nil) }
        // Quando B é lida (antes de C), a casa passa a ser C.
        c.http.aoUsar = { token in
            if token == tokenB, virou.valor == nil {
                virou.valor = true
                try? authC.write(to: authDaCasa)
            }
        }
        let leitor = c.leitor()
        await leitor.ler()
        #expect(virou.valor == true)
        #expect(c.http.renovacoes.isEmpty)
        #expect(try Data(contentsOf: c.base.appending(path: "inari/contas/\(contaC)/auth.json")) == authC)
    }

    @Test func unauthorizedDepoisDeRenovarNaoRenovaDeNovoEEspera() async throws {
        let c = try Cenario(); defer { c.limpar() }
        c.http.respostaDeUso = { _ in (401, Data(), nil) }
        c.http.respostaDeRenovacao = { _ in
            (200, Data(#"{"access_token":"outro","refresh_token":"rt-novo"}"#.utf8))
        }
        let leitor = c.leitor()
        await leitor.ler()
        #expect(c.http.renovacoes.count == 1)
        #expect(await leitor.cotas()[Self.contaB]?.erro == .venceu)
        let usosDeB = c.http.usos.filter { $0.conta == Self.contaB }.count
        await leitor.ler()
        #expect(c.http.renovacoes.count == 1)
        #expect(c.http.usos.filter { $0.conta == Self.contaB }.count == usosDeB)
        #expect(await leitor.cotas()[Self.contaB]?.erro == .venceu)
        c.relogio.avancar(3601)
        await leitor.ler()
        #expect(c.http.usos.filter { $0.conta == Self.contaB }.count > usosDeB)
    }

    @Test func tooManyRequestsGuardaTentarDepois() async throws {
        let c = try Cenario(); defer { c.limpar() }
        let tokenA = c.tokenA
        c.http.respostaDeUso = { $0 == tokenA ? (429, Data(), "120") : (200, Self.corpoDeUso, nil) }
        let leitor = c.leitor()
        await leitor.ler()
        let a = try #require(await leitor.cotas()[Self.contaA])
        #expect(a.erro == .limite)
        #expect(a.tentarDepois == Self.inicio.addingTimeInterval(120))
        let antes = c.http.usos.filter { $0.conta == Self.contaA }.count
        await leitor.ler()
        #expect(c.http.usos.filter { $0.conta == Self.contaA }.count == antes)
        c.relogio.avancar(121)
        await leitor.ler()
        #expect(c.http.usos.filter { $0.conta == Self.contaA }.count == antes + 1)
    }

    @Test func outrasACada300Segundos() async throws {
        let c = try Cenario(); defer { c.limpar() }
        c.http.respostaDeUso = { _ in (200, Self.corpoDeUso, nil) }
        let leitor = c.leitor()
        await leitor.ler()
        c.relogio.avancar(10)
        await leitor.ler(outrasACada: 300)
        #expect(c.http.usos.filter { $0.conta == Self.contaA }.count == 2)
        #expect(c.http.usos.filter { $0.conta == Self.contaB }.count == 1)
        c.relogio.avancar(300)
        await leitor.ler(outrasACada: 300)
        #expect(c.http.usos.filter { $0.conta == Self.contaB }.count == 2)
    }

    @Test func erroNaoApagaOUltimoUsoBom() async throws {
        let c = try Cenario(); defer { c.limpar() }
        c.http.respostaDeUso = { _ in (200, Self.corpoDeUso, nil) }
        let leitor = c.leitor()
        await leitor.ler()
        c.http.respostaDeUso = { _ in (500, Data(), nil) }
        c.relogio.avancar(60)
        await leitor.ler()
        let a = try #require(await leitor.cotas()[Self.contaA])
        #expect(a.erro == .rede)
        #expect(a.semana?.uso == 20)
        #expect(a.lidaEm == Self.inicio)
    }

    @Test func corpoIlegivelEFormato() async throws {
        let c = try Cenario(); defer { c.limpar() }
        c.http.respostaDeUso = { _ in (200, Data(#"{"x":1}"#.utf8), nil) }
        let leitor = c.leitor()
        await leitor.ler()
        #expect(await leitor.cotas()[Self.contaA]?.erro == .formato)
    }

    @Test func cacheEmDiscoSobreviveAoLeitor() async throws {
        let c = try Cenario(); defer { c.limpar() }
        c.http.respostaDeUso = { _ in (200, Self.corpoDeUso, nil) }
        await c.leitor().ler()
        let outro = c.leitor()
        #expect(await outro.cotas()[Self.contaA]?.semana?.uso == 20)
    }
}
