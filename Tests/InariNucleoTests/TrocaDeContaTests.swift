import Foundation
import Testing
@testable import InariNucleo

// Nenhum teste toca o app, a pasta de logins ou o Keychain reais, nem executa o `ControleRealDoApp`:
// tudo vive em pastas temporárias (UUID) e o controle é falso.

private let contaA = "aaaaaaaa-1111-4111-8111-aaaaaaaaaaaa"
private let contaB = "bbbbbbbb-2222-4222-8222-bbbbbbbbbbbb"
private let org = "org-0001"
private let agoraFixo = Date(timeIntervalSince1970: 1_800_000_000)

private final class ControleFalso: ControleDoApp, @unchecked Sendable {
    private let trava = NSLock()
    private var _eventos: [String] = []
    var falharFechar = false
    var falharAbrir = false
    /// Falha só na N-ésima abertura (1 = a primeira).
    var falharAbrirNaVez: Int?
    private var _aberturas = 0
    var aberturas: Int { trava.withLock { _aberturas } }
    /// Chamado em cada `fechar`/`abrir`, para olhar o disco naquele instante.
    var aoFechar: (@Sendable () -> Void)?
    var aoAbrir: (@Sendable () -> Void)?

    var eventos: [String] { trava.withLock { _eventos } }
    private func anotar(_ e: String) { trava.withLock { _eventos.append(e) } }

    func rodando() async -> Bool { true }
    func fechar() async throws(ErroDeTroca) {
        anotar("fechar")
        aoFechar?()
        if falharFechar { throw .naoFechou }
    }
    func abrir() async throws(ErroDeTroca) {
        anotar("abrir")
        let vez = trava.withLock { () -> Int in _aberturas += 1; return _aberturas }
        aoAbrir?()
        if falharAbrir || falharAbrirNaVez == vez { throw .naoAbriu }
    }
}

private struct Ambiente {
    let base: URL
    let controle = ControleFalso()
    var appDir: URL { base.appendingPathComponent("app") }
    var lojaDir: URL { base.appendingPathComponent("loja") }
    var projetos: URL { base.appendingPathComponent("projects") }
    var app: PastaDoApp { PastaDoApp(raiz: appDir) }
    var loja: LojaDeContas { LojaDeContas(raiz: lojaDir, app: app) }
    var lista: ListaDeConversas { ListaDeConversas(raiz: app.sessoes, projetos: projetos, dados: lojaDir) }
    var config: URL { appDir.appendingPathComponent("config.json") }
    var cookies: URL { appDir.appendingPathComponent("Cookies") }
    var journal: URL { appDir.appendingPathComponent("Cookies-journal") }
    var trava: URL { lojaDir.appendingPathComponent("troca.lock") }
    var backups: URL { lojaDir.appendingPathComponent("backups") }

    func troca(pid: Int32 = 4242, vivo: @escaping @Sendable (Int32) -> Bool = { _ in false },
               relogio: @escaping @Sendable () -> Date = { agoraFixo }) -> TrocaDeConta {
        TrocaDeConta(app: app, loja: loja, lista: lista, controle: controle,
                     relogio: relogio, pid: pid, vivo: vivo)
    }

    var estado: URL { lojaDir.appendingPathComponent("estado.json") }

    /// Relógio fixo que, na chamada de número `chamada`, troca o `estado.json` por uma pasta (o próximo acesso falha).
    /// Chamadas na troca de A para B: 1 `emAndamento`, 2 `saiuEm`, 3 `registrar`, 4 `gravarResiduo`.
    func relogioQueSabotaOEstado(naChamada chamada: Int) -> @Sendable () -> Date {
        let contador = Caixa<Int>(0)
        let estado = estado
        return {
            contador.valor += 1
            if contador.valor == chamada {
                try? FileManager.default.removeItem(at: estado)
                try? FileManager.default.createDirectory(at: estado, withIntermediateDirectories: false)
            }
            return agoraFixo
        }
    }

    /// `gravarConfig` passa a falhar (o temporário vira pasta) e o app ganha o `Cookies-journal` que B terá de apagar/trocar.
    func sabotarGravacaoDoConfig() throws {
        let tmp = URL(fileURLWithPath: config.path + ".troca-tmp")
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        try "x".write(to: tmp.appendingPathComponent("dentro"), atomically: true, encoding: .utf8)
        try FileManager.default.removeItem(at: journal)
        try "journalB".write(to: loja.perfil(contaB).appendingPathComponent("Cookies-journal"), atomically: true, encoding: .utf8)
    }

    /// A é a conta ativa, com `config.json` de tabulação, cookies e estado; B tem login guardado.
    init(perfilB: Bool = true, perfilBSemCache: Bool = false) throws {
        base = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let fm = FileManager.default
        try fm.createDirectory(at: appDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: lojaDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: projetos, withIntermediateDirectories: true)
        try Self.configDeA.write(to: config, atomically: true, encoding: .utf8)
        try "cookieA".write(to: cookies, atomically: true, encoding: .utf8)
        try "journalA".write(to: journal, atomically: true, encoding: .utf8)
        let estado = """
        {
          "contas": {
            "\(contaA)": { "nome": "Conta A", "salvoEm": "2020-01-01T00:00:00.000Z" },
            "\(contaB)": { "nome": "Conta B", "extra": 7 }
          },
          "ativa": "\(contaA)",
          "desconhecido": true
        }
        """
        try estado.write(to: lojaDir.appendingPathComponent("estado.json"), atomically: true, encoding: .utf8)
        if perfilB {
            var pares: [(String, JSONOrdenado)] = [
                ("oauth:tokenCache", .texto("TOKENSECRETOB")),
                ("oauth:tokenCacheV2", .texto("TOKENSECRETOV2B")),
                ("lastKnownAccountUuid", .texto(contaB)),
            ]
            if perfilBSemCache { pares.removeAll { $0.0 == "oauth:tokenCache" } }
            let dir = lojaDir.appendingPathComponent("contas/\(contaB)")
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            try JSONOrdenado.objeto(pares).texto(recuo: .tabulacao)
                .write(to: dir.appendingPathComponent("config.json"), atomically: true, encoding: .utf8)
            try "cookieB".write(to: dir.appendingPathComponent("Cookies"), atomically: true, encoding: .utf8)
        }
    }

    static let paresDeA: [(String, JSONOrdenado)] = [
        ("tema", .texto("escuro")),
        ("oauth:tokenCache", .texto("TOKENSECRETOA")),
        ("opcoes", .objeto([("a", .numero("1")), ("b", .lista([.booleano(true), .nulo]))])),
        ("oauth:tokenCacheV2", .texto("TOKENSECRETOV2A")),
        ("fim", .texto("ç é")),
        ("lastKnownAccountUuid", .texto(contaA)),
    ]
    static var configDeA: String { JSONOrdenado.objeto(paresDeA).texto(recuo: .tabulacao) }

    func apagar() { try? FileManager.default.removeItem(at: base) }
    func texto(_ url: URL) -> String? { try? String(contentsOf: url, encoding: .utf8) }
    func existe(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }

    func entrada(_ conta: String, _ id: String) throws {
        let url = app.sessoes.appendingPathComponent(conta).appendingPathComponent(org)
            .appendingPathComponent("local_\(id).json")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let pares: [(String, JSONOrdenado)] = [
            ("sessionId", .texto("local_\(id)")),
            ("cliSessionId", .texto("cli-\(id)")),
            ("lastActivityAt", .numero("1000")),
            ("title", .texto("conversa \(id)")),
        ]
        try JSONOrdenado.objeto(pares).texto(recuo: .espacos(2)).write(to: url, atomically: true, encoding: .utf8)
    }
}

@Suite struct TrocaDeContaTests {
    @Test func trocaAParaBMudaAsTresChavesNaMesmaPosicao() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        let r = try await amb.troca().trocar(para: contaB)
        #expect(r.conta == contaB)
        #expect(r.jaAtiva == false)
        var esperado = JSONOrdenado.objeto(Ambiente.paresDeA)
        esperado.definir("oauth:tokenCache", .texto("TOKENSECRETOB"))
        esperado.definir("oauth:tokenCacheV2", .texto("TOKENSECRETOV2B"))
        esperado.definir("lastKnownAccountUuid", .texto(contaB))
        #expect(amb.texto(amb.config) == esperado.texto(recuo: .tabulacao))
        #expect(try amb.app.contaAtiva() == contaB)
    }

    @Test func cookiesDeBFicamNoLugarEOJournalAusenteApagaODoApp() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        _ = try await amb.troca().trocar(para: contaB)
        #expect(amb.texto(amb.cookies) == "cookieB")
        #expect(!amb.existe(amb.journal))
        let perfilA = amb.loja.perfil(contaA)
        #expect(amb.texto(perfilA.appendingPathComponent("Cookies")) == "cookieA")
        #expect(amb.texto(perfilA.appendingPathComponent("Cookies-journal")) == "journalA")
    }

    @Test func loginDeAFicaGuardadoEmTabulacao() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        _ = try await amb.troca().trocar(para: contaB)
        let esperado = JSONOrdenado.objeto([
            ("oauth:tokenCache", .texto("TOKENSECRETOA")),
            ("oauth:tokenCacheV2", .texto("TOKENSECRETOV2A")),
            ("lastKnownAccountUuid", .texto(contaA)),
        ]).texto(recuo: .tabulacao)
        let arquivo = amb.loja.perfil(contaA).appendingPathComponent("config.json")
        #expect(amb.texto(arquivo) == esperado)
        let permissao = try FileManager.default.attributesOfItem(atPath: arquivo.path)[.posixPermissions] as? Int
        #expect(permissao == 0o600)
    }

    @Test func estadoFicaComAtivaBECamposDesconhecidos() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        _ = try await amb.troca().trocar(para: contaB)
        let texto = try #require(amb.texto(amb.lojaDir.appendingPathComponent("estado.json")))
        let estado = try JSONOrdenado.ler(texto)
        #expect(estado["ativa"]?.comoTexto == contaB)
        #expect(estado["desconhecido"] == .booleano(true))
        #expect(estado["contas"]?[contaB]?["extra"] == .numero("7"))
        #expect(estado["contas"]?[contaA]?["nome"]?.comoTexto == "Conta A")
        #expect(estado["contas"]?[contaA]?["salvoEm"]?.comoTexto == "2027-01-15T08:00:00.000Z")
    }

    @Test func fechaAntesDeGravarEAbreNoFim() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        let original = Ambiente.configDeA
        let config = amb.config
        let noFechar = Caixa<String?>(nil)
        let noAbrir = Caixa<String?>(nil)
        amb.controle.aoFechar = { noFechar.valor = try? String(contentsOf: config, encoding: .utf8) }
        amb.controle.aoAbrir = { noAbrir.valor = try? String(contentsOf: config, encoding: .utf8) }
        _ = try await amb.troca().trocar(para: contaB)
        #expect(amb.controle.eventos == ["fechar", "abrir"])
        #expect(noFechar.valor == original)
        #expect(noAbrir.valor != original)
        #expect(noAbrir.valor == amb.texto(amb.config))
    }

    @Test func contaJaAtivaNaoFechaOApp() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        let r = try await amb.troca().trocar(para: contaA)
        #expect(r.jaAtiva)
        #expect(r.conta == contaA)
        #expect(amb.controle.eventos.isEmpty)
        #expect(amb.texto(amb.config) == Ambiente.configDeA)
    }

    @Test func contaForaDaListaEhDesconhecida() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        await #expect(throws: ErroDeTroca.contaDesconhecida) {
            try await amb.troca().trocar(para: "cccccccc-3333-4333-8333-cccccccccccc")
        }
        await #expect(throws: ErroDeTroca.contaDesconhecida) {
            try await amb.troca().trocar(para: "../fora")
        }
        #expect(amb.controle.eventos.isEmpty)
    }

    @Test func semLoginGuardadoNaoFechaOApp() async throws {
        let amb = try Ambiente(perfilB: false)
        defer { amb.apagar() }
        await #expect(throws: ErroDeTroca.semLogin) { try await amb.troca().trocar(para: contaB) }
        #expect(amb.controle.eventos.isEmpty)
        #expect(amb.texto(amb.config) == Ambiente.configDeA)
    }

    @Test func configComDoisEspacosEhFormatoESemFechar() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        let torto = JSONOrdenado.objeto(Ambiente.paresDeA).texto(recuo: .espacos(2))
        try torto.write(to: amb.config, atomically: true, encoding: .utf8)
        await #expect(throws: ErroDeTroca.formato) { try await amb.troca().trocar(para: contaB) }
        #expect(amb.controle.eventos.isEmpty)
        #expect(amb.texto(amb.config) == torto)
        #expect(!amb.existe(amb.trava))
    }

    @Test func travaDePidVivoRecusaSemFechar() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        try "9999".write(to: amb.trava, atomically: true, encoding: .utf8)
        await #expect(throws: ErroDeTroca.ocupado(pid: 9999)) {
            try await amb.troca(vivo: { $0 == 9999 }).trocar(para: contaB)
        }
        #expect(amb.controle.eventos.isEmpty)
        #expect(amb.texto(amb.config) == Ambiente.configDeA)
        #expect(amb.texto(amb.trava) == "9999")
    }

    @Test func travaDePidMortoOuIlegivelEhRetomadaESoltaNoFim() async throws {
        for conteudo in ["9999", "lixo", ""] {
            let amb = try Ambiente()
            defer { amb.apagar() }
            try conteudo.write(to: amb.trava, atomically: true, encoding: .utf8)
            let r = try await amb.troca(vivo: { _ in false }).trocar(para: contaB)
            #expect(r.conta == contaB)
            #expect(!amb.existe(amb.trava))
        }
    }

    @Test func travaTemOPidDeQuemTrocaESoltaMesmoComFalha() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        let trava = amb.trava
        let vista = Caixa<String?>(nil)
        amb.controle.aoFechar = { vista.valor = try? String(contentsOf: trava, encoding: .utf8) }
        amb.controle.falharFechar = true
        await #expect(throws: ErroDeTroca.naoFechou) { try await amb.troca(pid: 4242).trocar(para: contaB) }
        #expect(vista.valor == "4242")
        #expect(!amb.existe(amb.trava))
    }

    @Test func fecharFalhaNaoGravaNada() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        amb.controle.falharFechar = true
        await #expect(throws: ErroDeTroca.naoFechou) { try await amb.troca().trocar(para: contaB) }
        #expect(amb.texto(amb.config) == Ambiente.configDeA)
        #expect(amb.texto(amb.cookies) == "cookieA")
        #expect(amb.texto(amb.journal) == "journalA")
        #expect(!amb.existe(amb.backups))
        #expect(!amb.existe(amb.loja.perfil(contaA)))
    }

    @Test func perfilDeBTortoFalhaAntesDeMexerNoApp() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        let perfilB = amb.loja.perfil(contaB).appendingPathComponent("config.json")
        try "{ \"oauth:tokenCache\": TOKENSECRETOB ".write(to: perfilB, atomically: true, encoding: .utf8)
        let erro = await #expect(throws: ErroDeTroca.self) { try await amb.troca().trocar(para: contaB) }
        guard case .falhou? = erro else { Issue.record("esperava .falhou, veio \(String(describing: erro))"); return }
        #expect(amb.texto(amb.config) == Ambiente.configDeA)
        #expect(amb.texto(amb.cookies) == "cookieA")
        #expect(amb.controle.eventos == ["fechar", "abrir"])
        #expect(!amb.existe(amb.trava))
        #expect(!(erro?.mensagem.contains("TOKEN") ?? true))
    }

    @Test func gravarOConfigFalhaDepoisDosCookiesVoltaOBackupEReabre() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        try amb.sabotarGravacaoDoConfig()
        let erro = await #expect(throws: ErroDeTroca.self) { try await amb.troca().trocar(para: contaB) }
        guard case .falhou? = erro else { Issue.record("esperava .falhou, veio \(String(describing: erro))"); return }
        #expect(amb.texto(amb.config) == Ambiente.configDeA)
        #expect(amb.texto(amb.cookies) == "cookieA")
        #expect(!amb.existe(amb.journal))
        #expect(amb.controle.eventos == ["fechar", "abrir"])
        #expect(!amb.existe(amb.trava))
    }

    @Test func voltaDoBackupNaoPodaOBackupRecemCriadoENaoApagaNada() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        // Dez backups "mais novos" (relógio que voltou): o recém-criado seria o mais velho e sairia na poda.
        for i in 1...10 {
            let dir = amb.backups.appendingPathComponent(String(format: "20990101-000000-%03d", i))
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        try amb.sabotarGravacaoDoConfig()
        await #expect(throws: ErroDeTroca.self) { try await amb.troca().trocar(para: contaB) }
        #expect(amb.texto(amb.config) == Ambiente.configDeA)
        #expect(amb.texto(amb.cookies) == "cookieA")
        #expect(!amb.existe(amb.journal))
        let nomes = try FileManager.default.contentsOfDirectory(atPath: amb.backups.path)
        #expect(nomes.contains { $0.hasPrefix("2027") })
    }

    @Test func restaurarBackupInexistenteRecusaSemTocarEmNada() throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        let sumido = amb.backups.appendingPathComponent("nao-existe")
        #expect(throws: ErroDeTroca.falhou("O backup não existe; nada foi desfeito.")) {
            try amb.troca().restaurarBackup(sumido)
        }
        #expect(amb.texto(amb.config) == Ambiente.configDeA)
        #expect(amb.texto(amb.cookies) == "cookieA")
        #expect(amb.texto(amb.journal) == "journalA")
    }

    @Test func backupQueNaoSaiFalhaSemFecharDeNovoEReabre() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        // `backups` é um arquivo onde devia haver pasta (como em troca.test.mjs).
        try "arquivo".write(to: amb.backups, atomically: true, encoding: .utf8)
        let erro = await #expect(throws: ErroDeTroca.self) { try await amb.troca().trocar(para: contaB) }
        guard case .falhou? = erro else { Issue.record("esperava .falhou, veio \(String(describing: erro))"); return }
        #expect(amb.controle.eventos == ["fechar", "abrir"])
        #expect(amb.texto(amb.config) == Ambiente.configDeA)
        #expect(amb.texto(amb.cookies) == "cookieA")
    }

    @Test func voltaDoBackupQueFalhaDizOndeEstaOBackup() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        let appDir = amb.appDir
        // A pasta do app vira só leitura ao fechar: a gravação falha e a volta do backup também.
        amb.controle.aoFechar = { try? FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: appDir.path) }
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: appDir.path) }
        let erro = await #expect(throws: ErroDeTroca.self) { try await amb.troca().trocar(para: contaB) }
        guard case .falhou? = erro else { Issue.record("esperava .falhou, veio \(String(describing: erro))"); return }
        #expect(erro?.mensagem.contains("o backup está em") == true)
        #expect(erro?.mensagem.contains(amb.backups.path) == true)
        #expect(amb.controle.eventos == ["fechar", "abrir"])
    }

    @Test func estadoIlegivelNaoDeixaTrocarSemFechar() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        try "[1]".write(to: amb.estado, atomically: true, encoding: .utf8)
        await #expect(throws: ErroDeTroca.contaDesconhecida) { try await amb.troca().trocar(para: contaB) }
        #expect(amb.controle.eventos.isEmpty)
        #expect(amb.texto(amb.config) == Ambiente.configDeA)
    }

    @Test func estadoIlegivelFazRegistrarEMarcarAtivaRecusarSemGravar() throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        try "[1]".write(to: amb.estado, atomically: true, encoding: .utf8)
        #expect(throws: ErroDaPasta.formato) { try amb.loja.registrar(contaB, agora: agoraFixo) }
        #expect(throws: ErroDaPasta.formato) { try amb.loja.marcarAtiva(contaB) }
        #expect(amb.texto(amb.estado) == "[1]")
    }

    /// A1-07: a última etapa (anotar a ativa no `estado.json`) falhava e desfazia só config e cookies, deixando a
    /// lista de conversas de B já alterada. A ativa vem do `config.json`: a falha não desfaz mais a troca.
    @Test func marcarAtivaQueFalhaNaoDesfazATrocaNemALista() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        try amb.entrada(contaA, "um")
        try amb.entrada(contaA, "dois")
        let relogio = amb.relogioQueSabotaOEstado(naChamada: 4)
        let r = try await amb.troca(relogio: relogio).trocar(para: contaB)
        #expect(r.conta == contaB)
        #expect(r.copiadas == 2)
        #expect(try amb.app.contaAtiva() == contaB)
        #expect(amb.texto(amb.cookies) == "cookieB")
        let pasta = amb.app.sessoes.appendingPathComponent(contaB).appendingPathComponent(org)
        let nomes = ((try? FileManager.default.contentsOfDirectory(atPath: pasta.path)) ?? []).sorted()
        #expect(nomes == ["local_dois.json", "local_um.json"])
        #expect(amb.controle.eventos == ["fechar", "abrir"])
        // A sabotagem pegou mesmo o `marcarAtiva`: o estado continua pasta, sem a ativa gravada.
        var ehPasta: ObjCBool = false
        #expect(FileManager.default.fileExists(atPath: amb.estado.path, isDirectory: &ehPasta) && ehPasta.boolValue)
    }

    @Test func registrarQueFalhaDizQueNaoAnotouAContaSalva() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        let relogio = amb.relogioQueSabotaOEstado(naChamada: 3)
        let erro = await #expect(throws: ErroDeTroca.self) { try await amb.troca(relogio: relogio).trocar(para: contaB) }
        #expect(erro == .falhou("Não consegui anotar a conta salva na lista."))
        #expect(amb.texto(amb.config) == Ambiente.configDeA)
    }

    @Test func configAusenteNaoEhFormato() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        try FileManager.default.removeItem(at: amb.config)
        let erro = await #expect(throws: ErroDeTroca.self) { try await amb.troca().trocar(para: contaB) }
        #expect(erro == .falhou("Não achei o config.json do Claude; nada foi gravado."))
        #expect(amb.controle.eventos.isEmpty)
    }

    @Test func contaQueMudouDuranteOFechamentoNaoGravaNada() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        let config = amb.config
        let outra = "cccccccc-3333-4333-8333-cccccccccccc"
        let trocado = JSONOrdenado.objeto([
            ("oauth:tokenCacheV2", .texto("OUTRO")), ("lastKnownAccountUuid", .texto(outra)),
        ]).texto(recuo: .tabulacao)
        amb.controle.aoFechar = { try? trocado.write(to: config, atomically: true, encoding: .utf8) }
        let erro = await #expect(throws: ErroDeTroca.self) { try await amb.troca().trocar(para: contaB) }
        #expect(erro == .falhou("A conta do Claude mudou durante a troca; nada foi gravado."))
        #expect(amb.texto(amb.config) == trocado)
        #expect(amb.controle.eventos == ["fechar", "abrir"])
        #expect(!amb.existe(amb.loja.perfil(contaA)))
        #expect(!amb.existe(amb.backups))
    }

    @Test func conversaEmAndamentoGanhaAMarcaNaContaDeDestino() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        try amb.entrada(contaA, "um")
        let pasta = amb.projetos.appendingPathComponent("proj")
        try FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
        let transcrito = pasta.appendingPathComponent("cli-um.jsonl")
        // Resposta sem `stop_reason`: o turno está aberto.
        try "{\"type\":\"assistant\",\"message\":{\"role\":\"assistant\"}}\n".write(to: transcrito, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.modificationDate: agoraFixo], ofItemAtPath: transcrito.path)
        let r = try await amb.troca().trocar(para: contaB)
        #expect(r.cortadas.count == 1)
        let destino = amb.app.sessoes.appendingPathComponent(contaB).appendingPathComponent(org).appendingPathComponent("local_um.json")
        let entrada = try JSONOrdenado.ler(try #require(amb.texto(destino)))
        #expect(entrada["interruptedByQuitAt"] != nil)
    }

    @Test func abrirFalhaDepoisDeGravarEhAbriuNaoEConfigFicaEmB() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        amb.controle.falharAbrir = true
        await #expect(throws: ErroDeTroca.abriuNao) { try await amb.troca().trocar(para: contaB) }
        #expect(try amb.app.contaAtiva() == contaB)
        #expect(amb.texto(amb.cookies) == "cookieB")
        #expect(!amb.existe(amb.trava))
    }

    @Test func bSemTokenCacheNoPerfilRemoveAChaveDoConfig() async throws {
        let amb = try Ambiente(perfilBSemCache: true)
        defer { amb.apagar() }
        _ = try await amb.troca().trocar(para: contaB)
        let config = try amb.app.lerConfig()
        let objeto = JSONOrdenado.objeto(config)
        #expect(objeto["oauth:tokenCache"] == nil)
        #expect(objeto["oauth:tokenCacheV2"]?.comoTexto == "TOKENSECRETOV2B")
        #expect(objeto["tema"]?.comoTexto == "escuro")
    }

    @Test func backupGuardaOsDezMaisNovos() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        for i in 1...12 {
            let dir = amb.backups.appendingPathComponent(String(format: "20200101-000000-%03d", i))
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        _ = try await amb.troca().trocar(para: contaB)
        let nomes = try FileManager.default.contentsOfDirectory(atPath: amb.backups.path).sorted()
        #expect(nomes.count == 10)
        #expect(!nomes.contains("20200101-000000-001"))
        #expect(!nomes.contains("20200101-000000-003"))
        #expect(nomes.contains("20200101-000000-004"))
        #expect(nomes.contains("20200101-000000-012"))
        // O backup novo é o último (de 2027) e guarda o config e os cookies de antes.
        let novo = try #require(nomes.last)
        #expect(novo.hasPrefix("2027"))
        let dir = amb.backups.appendingPathComponent(novo)
        #expect(amb.texto(dir.appendingPathComponent("config.json")) == Ambiente.configDeA)
        #expect(amb.texto(dir.appendingPathComponent("Cookies")) == "cookieA")
        #expect(amb.texto(dir.appendingPathComponent("Cookies-journal")) == "journalA")
    }

    @Test func listaDeBRecebeAsConversasDeA() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        try amb.entrada(contaA, "um")
        try amb.entrada(contaA, "dois")
        let r = try await amb.troca().trocar(para: contaB)
        #expect(r.copiadas == 2)
        let pasta = amb.app.sessoes.appendingPathComponent(contaB).appendingPathComponent(org)
        let nomes = ((try? FileManager.default.contentsOfDirectory(atPath: pasta.path)) ?? []).sorted()
        #expect(nomes == ["local_dois.json", "local_um.json"])
        #expect(amb.existe(amb.lojaDir.appendingPathComponent("lista.json")))
    }

    @Test func conversasEmTurnoSemConversasEhVazio() throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        #expect(amb.troca().conversasEmTurno().isEmpty)
    }

    @Test func mensagemDeNenhumErroTemTextoDeToken() throws {
        let todos: [ErroDeTroca] = [
            .contaDesconhecida, .semLogin, .formato, .ocupado(pid: 12), .naoFechou, .naoAbriu, .abriuNao,
            .falhou("Não consegui trocar."),
        ]
        for e in todos {
            #expect(!e.mensagem.isEmpty)
            #expect(!e.mensagem.contains("TOKEN"))
            #expect(!e.mensagem.contains("oauth"))
        }
        #expect(ErroDeTroca.ocupado(pid: 12).mensagem == "Outra troca está em andamento (processo 12); espere ela terminar.")
        #expect(ErroDeTroca.abriuNao.mensagem == "A troca foi feita, mas não consegui abrir o Claude. Abra-o à mão, sem voltar o backup.")
        #expect(ErroDeTroca.semLogin.mensagem == "Essa conta não tem login guardado. Use Adicionar conta, aqui na aba Contas, e entre com ela no Claude.")
        #expect(ErroDeTroca.formato.mensagem == "O config.json do Claude está num formato que o Inari não conhece; nada foi gravado.")
        #expect(ErroDeTroca.naoFechou.mensagem == "O Claude não fechou; nada foi gravado.")
    }

    // MARK: Peças de apoio

    @Test func copiarArquivoComOrigemAusenteApagaODestinoESenaoCopiaComModoEData() throws {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: base) }
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        let origem = base.appendingPathComponent("origem")
        let destino = base.appendingPathComponent("sub/destino")
        try "conteudo".write(to: origem, atomically: true, encoding: .utf8)
        let data = Date(timeIntervalSince1970: 1_000_000)
        try FileManager.default.setAttributes([.modificationDate: data], ofItemAtPath: origem.path)
        try copiarArquivo(de: origem, para: destino)
        #expect(try String(contentsOf: destino, encoding: .utf8) == "conteudo")
        let atributos = try FileManager.default.attributesOfItem(atPath: destino.path)
        #expect(atributos[.posixPermissions] as? Int == 0o600)
        #expect((atributos[.modificationDate] as? Date)?.timeIntervalSince1970 == 1_000_000)
        try FileManager.default.removeItem(at: origem)
        try copiarArquivo(de: origem, para: destino)
        #expect(!FileManager.default.fileExists(atPath: destino.path))
    }

    @Test func gravarConfigUsaTabulacaoSemQuebraFinalE0600() throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        try amb.app.gravarConfig([("a", .numero("1")), ("b", .lista([.texto("x")]))])
        let texto = try #require(amb.texto(amb.config))
        #expect(texto == "{\n\t\"a\": 1,\n\t\"b\": [\n\t\t\"x\"\n\t]\n}")
        let permissao = try FileManager.default.attributesOfItem(atPath: amb.config.path)[.posixPermissions] as? Int
        #expect(permissao == 0o600)
    }

    @Test func registrarMantemONomeECamposEMarcarAtivaGravaComDoisEspacos() throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        try amb.loja.registrar(contaB, agora: agoraFixo)
        try amb.loja.marcarAtiva(contaB)
        let texto = try #require(amb.texto(amb.lojaDir.appendingPathComponent("estado.json")))
        #expect(texto.contains("\n  \"contas\""))
        let estado = try JSONOrdenado.ler(texto)
        #expect(estado["contas"]?[contaB]?["nome"]?.comoTexto == "Conta B")
        #expect(estado["contas"]?[contaB]?["extra"] == .numero("7"))
        #expect(estado["contas"]?[contaB]?["salvoEm"]?.comoTexto == "2027-01-15T08:00:00.000Z")
        #expect(estado["ativa"]?.comoTexto == contaB)
        #expect(estado["desconhecido"] == .booleano(true))
    }

    @Test func registrarContaNovaUsaOComecoDoId() throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        let nova = "dddddddd-4444-4444-8444-dddddddddddd"
        try amb.loja.registrar(nova, agora: agoraFixo)
        let estado = try JSONOrdenado.ler(try #require(amb.texto(amb.lojaDir.appendingPathComponent("estado.json"))))
        #expect(estado["contas"]?[nova]?["nome"]?.comoTexto == "dddddddd")
    }
}

private let contaC = "cccccccc-3333-4333-8333-cccccccccccc"

@Suite struct AdicionarContaTests {
    private func paresDaConta(_ conta: String, token: String) -> [(String, JSONOrdenado)] {
        [
            ("oauth:tokenCache", .texto(token)),
            ("oauth:tokenCacheV2", .texto(token + "V2")),
            ("lastKnownAccountUuid", .texto(conta)),
        ]
    }

    /// O login volta a ser posto por `restaurarPerfil`, que acrescenta as 3 chaves ao fim: a ordem muda, o conteúdo não.
    private func configEhADeAntes(_ amb: Ambiente) -> Bool {
        let porChave: ([(String, JSONOrdenado)]) -> [(String, JSONOrdenado)] = { $0.sorted { $0.0 < $1.0 } }
        guard let atual = try? amb.app.lerConfig() else { return false }
        return JSONOrdenado.objeto(porChave(atual)) == JSONOrdenado.objeto(porChave(Ambiente.paresDeA))
    }

    /// Simula a pessoa entrando: troca as 3 chaves do login no `config.json` do app (e o cookie).
    private func entrar(_ amb: Ambiente, conta: String, token: String, cookie: String) {
        var pares = ((try? amb.app.lerConfig()) ?? []).filter { !PastaDoApp.chavesDoLogin.contains($0.0) }
        pares += paresDaConta(conta, token: token)
        try? amb.app.gravarConfig(pares)
        try? cookie.write(to: amb.cookies, atomically: true, encoding: .utf8)
    }

    /// 1ª abertura: a conta C entra. As seguintes não fazem nada.
    private func simularEntradaDeC(_ amb: Ambiente, antes: (@Sendable () -> Void)? = nil) {
        let vez = Caixa<Int>(0)
        amb.controle.aoAbrir = {
            vez.valor += 1
            guard vez.valor == 1 else { return }
            antes?()
            entrar(amb, conta: contaC, token: "TOKENSECRETOC", cookie: "cookieC")
        }
    }

    private func adicionar(_ amb: Ambiente, relogio: @escaping @Sendable () -> Date = { agoraFixo },
                           prazo: Duration = TrocaDeConta.prazoDoAdicionar,
                           cancelado: @escaping @Sendable () -> Bool = { false },
                           fase: @escaping @Sendable (FaseDoAdicionar) -> Void = { _ in }) async throws(ErroDeTroca)
        -> ResultadoDoAdicionar {
        try await amb.troca(relogio: relogio).adicionar(prazo: prazo, cancelado: cancelado, esperar: { _ in }, fase: fase)
    }

    @Test func contaNovaEntraEGuardaOLoginEVoltaParaA() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        simularEntradaDeC(amb)
        let r = try await adicionar(amb)
        #expect(r.conta == contaC)
        #expect(!r.igualAAnterior)
        #expect(r.voltouPara == contaA)
        let perfilC = amb.loja.perfil(contaC)
        let esperado = JSONOrdenado.objeto(paresDaConta(contaC, token: "TOKENSECRETOC")).texto(recuo: .tabulacao)
        #expect(amb.texto(perfilC.appendingPathComponent("config.json")) == esperado)
        #expect(amb.texto(perfilC.appendingPathComponent("Cookies")) == "cookieC")
        #expect(configEhADeAntes(amb))
        #expect(amb.texto(amb.cookies) == "cookieA")
        let estado = try JSONOrdenado.ler(try #require(amb.texto(amb.estado)))
        #expect(estado["contas"]?[contaC]?["nome"]?.comoTexto == "cccccccc")
        #expect(estado["contas"]?[contaC]?["salvoEm"]?.comoTexto != nil)
        #expect(estado["ativa"]?.comoTexto == contaA)
        #expect(estado["desconhecido"] != nil)
        #expect(estado["contas"]?[contaB]?["extra"] != nil)
        #expect(amb.controle.eventos == ["fechar", "abrir", "fechar", "abrir"])
        #expect(!amb.existe(amb.trava))
    }

    @Test func noMeioDaEsperaOAppEstaSemLogin() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        let visto = Caixa<[String]?>(nil)
        let cookieExiste = Caixa<Bool?>(nil)
        simularEntradaDeC(amb) {
            let cfg = (try? amb.app.lerConfig()) ?? []
            visto.valor = cfg.map(\.0)
            cookieExiste.valor = amb.existe(amb.cookies)
        }
        _ = try await adicionar(amb)
        #expect(visto.valor == ["tema", "opcoes", "fim"])
        #expect(cookieExiste.valor == false)
        let perfilA = amb.texto(amb.loja.perfil(contaA).appendingPathComponent("config.json"))
        #expect(perfilA?.contains("TOKENSECRETOA") == true)
    }

    @Test func fasesNaOrdem() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        simularEntradaDeC(amb)
        let fases = Caixa<[FaseDoAdicionar]>([])
        _ = try await adicionar(amb, fase: { fases.valor.append($0) })
        #expect(fases.valor == [.fechando, .esperando(prazo: agoraFixo.addingTimeInterval(900), abriuSozinho: true), .voltando])
    }

    @Test func semContaAtivaRecusaSemFechar() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        let pares = Ambiente.paresDeA.filter { $0.0 != "oauth:tokenCacheV2" }
        try amb.app.gravarConfig(pares)
        await #expect(throws: ErroDeTroca.semAtiva) { try await adicionar(amb) }
        #expect(amb.controle.eventos.isEmpty)
        #expect(!amb.existe(amb.trava))
    }

    @Test func prazoVoltaParaAComAMesmaConfig() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        let t = Caixa<Double>(0)
        let relogio: @Sendable () -> Date = { t.valor += 60; return agoraFixo.addingTimeInterval(t.valor) }
        await #expect(throws: ErroDeTroca.prazo(minutos: 2)) { try await adicionar(amb, relogio: relogio, prazo: .seconds(120)) }
        #expect(configEhADeAntes(amb))
        #expect(amb.texto(amb.cookies) == "cookieA")
        let perfis = (try? FileManager.default.contentsOfDirectory(atPath: amb.lojaDir.appendingPathComponent("contas").path)) ?? []
        #expect(Set(perfis) == [contaA, contaB])
        #expect(amb.controle.eventos == ["fechar", "abrir", "fechar", "abrir"])
    }

    /// A2-1: sair do Inari só olhava a troca; no "Adicionar conta" o Claude ficava sem login.
    @Test func sairDuranteOAdicionarCancelaAEsperaEAguarda() {
        #expect(pedidoDeSaida(trocando: false, adicionando: false) == .agora)
        #expect(pedidoDeSaida(trocando: true, adicionando: false) == .esperar(cancelarEspera: false))
        #expect(pedidoDeSaida(trocando: false, adicionando: true) == .esperar(cancelarEspera: true))
    }

    /// Sair ainda no primeiro fechamento liga o cancelamento antes da espera: volta para A sem esperar a outra conta.
    @Test func canceladoDesdeOFechamentoVoltaSemEsperar() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        await #expect(throws: ErroDeTroca.cancelado) { try await adicionar(amb, cancelado: { true }) }
        #expect(configEhADeAntes(amb))
        #expect(amb.texto(amb.cookies) == "cookieA")
        #expect(amb.controle.eventos == ["fechar", "abrir", "fechar", "abrir"])
    }

    @Test func canceladoVoltaParaA() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        let pedido = Caixa<Bool>(false)
        amb.controle.aoAbrir = { pedido.valor = true }
        await #expect(throws: ErroDeTroca.cancelado) { try await adicionar(amb, cancelado: { pedido.valor }) }
        #expect(configEhADeAntes(amb))
        #expect(amb.texto(amb.cookies) == "cookieA")
    }

    @Test func mesmaContaEntraDeNovoAtualizaOLogin() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        let vez = Caixa<Int>(0)
        amb.controle.aoAbrir = {
            vez.valor += 1
            if vez.valor == 1 { entrar(amb, conta: contaA, token: "TOKENSECRETONOVOA", cookie: "cookieNovoA") }
        }
        let r = try await adicionar(amb)
        #expect(r.conta == contaA)
        #expect(r.igualAAnterior)
        #expect(r.voltouPara == contaA)
        #expect(amb.texto(amb.loja.perfil(contaA).appendingPathComponent("config.json"))?.contains("TOKENSECRETONOVOA") == true)
        #expect(amb.texto(amb.config)?.contains("TOKENSECRETONOVOA") == true)
        #expect(amb.texto(amb.cookies) == "cookieNovoA")
    }

    @Test func abrirFalhaNoPrimeiroFechamentoAEsperaSegue() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        simularEntradaDeC(amb)
        amb.controle.falharAbrirNaVez = 1
        let fases = Caixa<[FaseDoAdicionar]>([])
        let r = try await adicionar(amb, fase: { fases.valor.append($0) })
        #expect(r.conta == contaC)
        #expect(fases.valor.contains(.esperando(prazo: agoraFixo.addingTimeInterval(900), abriuSozinho: false)))
        #expect(configEhADeAntes(amb))
    }

    @Test func loginNovoQueNaoGravaVoltaParaAENaoGuardou() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        try "bloqueio".write(to: amb.loja.perfil(contaC), atomically: true, encoding: .utf8)
        simularEntradaDeC(amb)
        await #expect(throws: ErroDeTroca.naoGuardou) { try await adicionar(amb) }
        #expect(configEhADeAntes(amb))
        #expect(amb.texto(amb.cookies) == "cookieA")
        #expect(!amb.existe(amb.trava))
    }

    @Test func travaDePidVivoRecusaSemFechar() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        try "9999".write(to: amb.trava, atomically: true, encoding: .utf8)
        await #expect(throws: ErroDeTroca.ocupado(pid: 9999)) {
            try await amb.troca(vivo: { $0 == 9999 }).adicionar(esperar: { _ in })
        }
        #expect(amb.controle.eventos.isEmpty)
        #expect(configEhADeAntes(amb))
        #expect(amb.texto(amb.trava) == "9999")
    }

    @Test func voltaQueNaoReabreSemContaNovaPedeParaAbrirAMao() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        amb.controle.falharAbrirNaVez = 2
        let r: Result<ResultadoDoAdicionar, ErroDeTroca>
        do throws(ErroDeTroca) { r = .success(try await adicionar(amb, cancelado: { true })) } catch { r = .failure(error) }
        guard case let .failure(erro) = r else { Issue.record("devia falhar"); return }
        #expect(erro.mensagem.hasPrefix(ErroDeTroca.cancelado.mensagem))
        #expect(erro.mensagem.contains("abra-o à mão"))
        #expect(configEhADeAntes(amb))
    }

    @Test func contaDeAntesQueNaoVoltaDizQueOLoginEstaGuardado() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        // Na 1ª abertura o perfil de A (já guardado) fica ilegível: a volta não consegue pô-lo de novo.
        simularEntradaDeC(amb) {
            try? "{\n  \"x\": 1\n}".write(to: amb.loja.perfil(contaA).appendingPathComponent("config.json"),
                                            atomically: true, encoding: .utf8)
        }
        await #expect {
            try await adicionar(amb)
        } throws: { erro in
            (erro as? ErroDeTroca)?.mensagem.contains("O login dela está guardado") == true
        }
        #expect(try amb.app.contaAtiva() == contaC) // o backup do 2º fechamento voltou
        #expect(!amb.existe(amb.trava))
    }

    @Test func fecharFalhaNoPrimeiroNaoGravaNada() async throws {
        let amb = try Ambiente()
        defer { amb.apagar() }
        amb.controle.falharFechar = true
        await #expect(throws: ErroDeTroca.naoFechou) { try await adicionar(amb) }
        #expect(configEhADeAntes(amb))
        #expect(!amb.existe(amb.backups))
        #expect(amb.controle.eventos == ["fechar"])
    }

    @Test func mensagensNovasSemToken() {
        let novas: [ErroDeTroca] = [.semAtiva, .prazo(minutos: 15), .cancelado, .naoGuardou, .semLogin]
        for e in novas {
            #expect(!e.mensagem.isEmpty)
            #expect(!e.mensagem.contains("TOKEN"))
            #expect(!e.mensagem.contains("oauth"))
        }
        #expect(ErroDeTroca.semLogin.mensagem.contains("Adicionar conta"))
        #expect(ErroDeTroca.prazo(minutos: 15).mensagem == "A outra conta não entrou em 15 min; o Claude voltou para a conta de antes.")
        #expect(ErroDeTroca.cancelado.mensagem == "Cancelado; o Claude voltou para a conta de antes.")
    }
}

private final class Caixa<T>: @unchecked Sendable {
    private let trava = NSLock()
    private var _valor: T
    init(_ v: T) { _valor = v }
    var valor: T {
        get { trava.withLock { _valor } }
        set { trava.withLock { _valor = newValue } }
    }
}
