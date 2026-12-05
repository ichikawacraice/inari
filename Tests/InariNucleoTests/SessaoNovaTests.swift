import Foundation
import Testing
@testable import InariNucleo

@Suite struct SessaoNovaTests {
    private let titulos = [
        "Izanagi", "inari", "wicomm-design", "dracamilameister ~/Developer/Projects",
        "dracamilameister ~/Developer/Projects/dracamilameister", "Abrir uma pasta",
    ]

    @Test func abreviaAHome() {
        #expect(abreviarPasta("/Users/x/Dev/inari", home: "/Users/x") == "~/Dev/inari")
        #expect(abreviarPasta("/Users/x", home: "/Users/x") == "~")
        #expect(abreviarPasta("/opt/y", home: "/Users/x") == "/opt/y")
        #expect(abreviarPasta("/Users/xavier/a", home: "/Users/x") == "/Users/xavier/a")
    }

    @Test func tituloDoSeletor() {
        #expect(tituloDoSeletorDePasta("/home/Developer/Projects/inari", home: "/home") == "Pasta: ~/Developer/Projects/inari")
    }

    @Test func achaPeloNome() {
        #expect(itemDaPasta("/home/Developer/Projects/inari", em: titulos, home: "/home") == 1)
    }

    @Test func achaPeloNomeComPai() {
        #expect(itemDaPasta("/home/Developer/Projects/dracamilameister", em: titulos, home: "/home") == 3)
    }

    @Test func nomeRepetidoNaoAcha() {
        #expect(itemDaPasta("/home/Developer/Projects/inari", em: ["inari", "inari"], home: "/home") == nil)
        #expect(itemDaPasta("/home/Developer/Projects/inari", em: ["inari", "inari ~/Outra"], home: "/home") == nil)
    }

    @Test func pastaForaDoMenuNaoAcha() {
        #expect(itemDaPasta("/home/Developer/Projects/outra", em: titulos, home: "/home") == nil)
    }

    private func raizTemporaria() throws -> URL {
        let raiz = FileManager.default.temporaryDirectory.appendingPathComponent("sessoes-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: raiz, withIntermediateDirectories: true)
        return raiz
    }

    private func id(_ n: Int) -> String { "local_0000000\(n)-0000-0000-0000-000000000000" }

    private func grava(_ raiz: URL, conta: String, _ sessao: String, titulo: String?, pasta: String, ms: Double, arquivada: Bool = false, usaOrigem: Bool = true) throws {
        let dir = raiz.appendingPathComponent(conta).appendingPathComponent("org")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var obj: [String: Any] = ["sessionId": sessao, "lastActivityAt": ms, "isArchived": arquivada, usaOrigem ? "originCwd" : "cwd": pasta]
        if usaOrigem { obj["cwd"] = "/outro" }
        if let titulo { obj["title"] = titulo }
        try JSONSerialization.data(withJSONObject: obj).write(to: dir.appendingPathComponent(sessao + ".json"))
    }

    @Test func sessoesRecentesOrdenaEPulaArquivadas() throws {
        let raiz = try raizTemporaria()
        defer { try? FileManager.default.removeItem(at: raiz) }
        try grava(raiz, conta: "a", id(1), titulo: "Um", pasta: "/p/um", ms: 1_000)
        try grava(raiz, conta: "a", id(2), titulo: "Dois", pasta: "/p/dois", ms: 3_000)
        try grava(raiz, conta: "a", id(3), titulo: "Arq", pasta: "/p/arq", ms: 9_000, arquivada: true)
        try grava(raiz, conta: "a", id(4), titulo: nil, pasta: "/p/sem", ms: 8_000)
        try grava(raiz, conta: "a", id(5), titulo: "Cinco", pasta: "/p/cinco", ms: 2_000, usaOrigem: false)
        let todas = sessoesRecentes(em: raiz)
        #expect(todas.map(\.titulo) == ["Dois", "Cinco", "Um"])
        #expect(todas[1].pasta == "/p/cinco")
        #expect(todas[0].ultimaAtividade == Date(timeIntervalSince1970: 3))
        #expect(sessoesRecentes(em: raiz, limite: 2).map(\.titulo) == ["Dois", "Cinco"])
    }

    /// O app guarda milhares de sessões (4,3 GB na máquina do operador, 40 s para ler todas): a lista do "Para"
    /// lê pela data do arquivo, da mais nova, e para quando nenhuma mais velha pode entrar (INA-F74).
    @Test func sessoesRecentesNaoAbreArquivoQueNaoPodeEntrar() throws {
        let raiz = try raizTemporaria()
        defer { try? FileManager.default.removeItem(at: raiz) }
        for n in 1...30 {
            let ms = Double(n) * 60_000
            try grava(raiz, conta: "a", "local_\(String(format: "%08d", n))-0000-0000-0000-000000000000",
                titulo: "S\(n)", pasta: "/p/\(n)", ms: ms)
            let arquivo = raiz.appendingPathComponent("a/org/local_\(String(format: "%08d", n))-0000-0000-0000-000000000000.json")
            // O app grava o arquivo quando a sessão tem atividade: a data dele nunca é anterior à atividade.
            try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: ms / 1000)], ofItemAtPath: arquivo.path)
        }
        var abertos = 0
        let r = sessoesRecentes(em: raiz, limite: 5) { abertos += 1; return lerSessaoRecente($0) }
        #expect(r.map(\.titulo) == ["S30", "S29", "S28", "S27", "S26"])
        #expect(abertos <= 6, "abriu \(abertos) de 30 arquivos")
    }

    @Test func sessaoEmDuasContasFicaAMaisNova() throws {
        let raiz = try raizTemporaria()
        defer { try? FileManager.default.removeItem(at: raiz) }
        try grava(raiz, conta: "a", id(1), titulo: "Velha", pasta: "/p/um", ms: 1_000)
        try grava(raiz, conta: "b", id(1), titulo: "Nova", pasta: "/p/um", ms: 5_000)
        let r = sessoesRecentes(em: raiz)
        #expect(r.count == 1)
        #expect(r[0].titulo == "Nova")
    }

    @Test func pastasRecentesSemRepetir() {
        func s(_ n: Int, _ p: String) -> SessaoRecente {
            SessaoRecente(sessaoDoApp: "x\(n)", titulo: "t", pasta: p, ultimaAtividade: .distantPast)
        }
        #expect(pastasRecentes([s(1, "/a"), s(2, "/b"), s(3, "/a")]) == ["/a", "/b"])
    }
}
