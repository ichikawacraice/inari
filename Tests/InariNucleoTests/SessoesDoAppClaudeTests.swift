import Foundation
import Testing
@testable import InariNucleo

@Suite struct SessoesDoAppClaudeTests {
    private func pastaTemp() throws -> URL {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("inari-sac-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }

    private func gravar(_ raiz: URL, _ conta: String, _ org: String, _ nome: String, _ json: String) throws {
        let dir = raiz.appendingPathComponent(conta).appendingPathComponent(org)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try json.write(to: dir.appendingPathComponent("\(nome).json"), atomically: true, encoding: .utf8)
    }

    private func leitor(_ raiz: URL, _ transcritos: URL? = nil) -> LeitorDeSessoesDoAppClaude {
        LeitorDeSessoesDoAppClaude(raiz: raiz, transcritos: transcritos ?? raiz.appendingPathComponent("sem-transcritos"))
    }

    private func sessao(_ id: String, rodando: Bool = false, projeto: String? = nil) -> SessaoDoApp {
        SessaoDoApp(id: id, titulo: id, projeto: projeto, arquivada: false, rodando: rodando, pr: nil, prEstado: nil,
                    ultimaAtividade: nil, link: nil)
    }

    @Test func leCamposDaEntrada() throws {
        let raiz = try pastaTemp()
        try gravar(raiz, "c1", "o1", "local_abc", """
        {"sessionId":"local_abc","title":"Fazer X","originCwd":"/x/Projects/inari","isArchived":false,
         "lastActivityAt":1796486213107,"prs":[{"prNumber":11,"state":"MERGED"},{"prNumber":12,"state":"OPEN"}]}
        """)
        let r = leitor(raiz).ler(conta: "c1", agora: Date())
        #expect(r.sessoes.count == 1)
        let s = try #require(r.sessoes.first)
        #expect(s.titulo == "Fazer X")
        #expect(s.projeto == "inari")
        #expect(s.pr == 12)
        #expect(s.prEstado == "OPEN")
        #expect(s.link == URL(string: "claude://claude.ai/epitaxy/local_abc"))
        #expect(s.ultimaAtividade == Date(timeIntervalSince1970: 1_796_486_213.107))
        #expect(!s.arquivada)
    }

    @Test func mesmaSessaoEmDuasOrgsFicaAMaisNova() throws {
        let raiz = try pastaTemp()
        try gravar(raiz, "c1", "a", "local_x", #"{"sessionId":"local_x","isArchived":false,"lastActivityAt":1000}"#)
        try gravar(raiz, "c1", "b", "local_x", #"{"sessionId":"local_x","isArchived":true,"lastActivityAt":500,"archiveSetAtMs":2000}"#)
        let r = leitor(raiz).ler(conta: "c1", agora: Date())
        #expect(r.sessoes.count == 1)
        #expect(r.sessoes.first?.arquivada == true)
    }

    @Test func soAContaPedida() throws {
        let raiz = try pastaTemp()
        try gravar(raiz, "c1", "o", "local_a", #"{"sessionId":"local_a"}"#)
        try gravar(raiz, "c2", "o", "local_b", #"{"sessionId":"local_b"}"#)
        let l = leitor(raiz)
        #expect(l.ler(conta: "c1", agora: Date()).sessoes.map(\.id) == ["local_a"])
        #expect(l.ler(conta: nil, agora: Date()).sessoes.map(\.id) == ["local_a", "local_b"])
    }

    @Test func semPastaNaoExiste() throws {
        let raiz = try pastaTemp().appendingPathComponent("nao-existe")
        let l = leitor(raiz)
        #expect(!l.existe)
        let r = l.ler(conta: nil, agora: Date())
        #expect(r.lidoEm == nil)
        #expect(r.sessoes.isEmpty)
    }

    @Test(arguments: [("null", false), ("end_turn", true)])
    func rodandoPeloTranscrito(parada: String, fim: Bool) throws {
        let raiz = try pastaTemp()
        let transcritos = try pastaTemp()
        try gravar(raiz, "c1", "o", "local_r", #"{"sessionId":"local_r","cliSessionId":"cli-1"}"#)
        let dir = transcritos.appendingPathComponent("p")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let motivo = parada == "null" ? "null" : "\"\(parada)\""
        try "{\"type\":\"assistant\",\"message\":{\"stop_reason\":\(motivo)}}\n"
            .write(to: dir.appendingPathComponent("cli-1.jsonl"), atomically: true, encoding: .utf8)
        let r = leitor(raiz, transcritos).ler(conta: "c1", agora: Date())
        #expect(r.sessoes.first?.rodando == !fim)
    }

    @Test func transcritoQueApareceDepoisEntraNaLeituraSeguinte() throws {
        let raiz = try pastaTemp()
        let transcritos = try pastaTemp()
        try gravar(raiz, "c1", "o", "local_r", #"{"sessionId":"local_r","cliSessionId":"cli-1"}"#)
        let l = leitor(raiz, transcritos)
        #expect(l.ler(conta: "c1", agora: Date()).sessoes.first?.rodando == false)
        let dir = transcritos.appendingPathComponent("p")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try "{\"type\":\"assistant\",\"message\":{\"stop_reason\":null}}\n"
            .write(to: dir.appendingPathComponent("cli-1.jsonl"), atomically: true, encoding: .utf8)
        let depois = Date().addingTimeInterval(61)
        #expect(l.ler(conta: "c1", agora: depois).sessoes.first?.rodando == true)
    }

    @Test func unirComKitFrescoCorrigeEAcrescenta() {
        let agora = Date()
        let proprias = SessoesDoApp(lidoEm: agora, sessoes: [sessao("a"), sessao("b")])
        let kit = SessoesDoApp(lidoEm: agora.addingTimeInterval(-10), sessoes: [sessao("b", rodando: true), sessao("c")])
        let u = unirSessoes(proprias: proprias, doKit: kit, agora: agora)
        #expect(u.sessoes.map(\.id) == ["a", "b", "c"])
        #expect(u.sessoes.first { $0.id == "b" }?.rodando == true)
        #expect(u.lidoEm == agora)
    }

    @Test func unirComKitVelhoIgnora() {
        let agora = Date()
        let proprias = SessoesDoApp(lidoEm: agora, sessoes: [sessao("a")])
        let kit = SessoesDoApp(lidoEm: agora.addingTimeInterval(-3600), sessoes: [sessao("a", rodando: true), sessao("c")])
        let u = unirSessoes(proprias: proprias, doKit: kit, agora: agora)
        #expect(u.sessoes.map(\.id) == ["a"])
        #expect(u.sessoes.first?.rodando == false)
        #expect(u.lidoEm == agora)
        let semApp = unirSessoes(proprias: SessoesDoApp(lidoEm: nil, sessoes: []), doKit: kit, agora: agora)
        #expect(semApp.lidoEm == kit.lidoEm)
        #expect(semApp.sessoes.isEmpty)
    }

    @Test func entradaGrandeTambemELida() throws {
        let raiz = try pastaTemp()
        let lastro = String(repeating: "x", count: 600 * 1024)
        try gravar(raiz, "c1", "o1", "local_g", """
        {"sessionId":"local_g","title":"Grande","originCwd":"/x/inari","isArchived":false,"lastActivityAt":1,
         "toolSurfaceSnapshot":{"lastro":"\(lastro)"}}
        """)
        #expect(leitor(raiz).ler(conta: "c1", agora: Date()).sessoes.map(\.titulo) == ["Grande"])
    }

    @Test func unirMantemOProjetoLidoDoApp() {
        let agora = Date()
        let proprias = SessoesDoApp(lidoEm: agora, sessoes: [sessao("b", projeto: "inari")])
        let kit = SessoesDoApp(lidoEm: agora, sessoes: [sessao("b", rodando: true, projeto: "clever-herschel")])
        let u = unirSessoes(proprias: proprias, doKit: kit, agora: agora)
        #expect(u.sessoes.first?.projeto == "inari")
        #expect(u.sessoes.first?.rodando == true)
    }
}
