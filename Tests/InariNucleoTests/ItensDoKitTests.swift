import Foundation
import Testing
@testable import InariNucleo

@Suite struct ItensDoKitTests {
    private func raizTemporaria() throws -> URL {
        let raiz = FileManager.default.temporaryDirectory
            .appending(path: "inari-itens-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: raiz, withIntermediateDirectories: true)
        return raiz
    }

    @discardableResult
    private func gravar(_ raiz: URL, _ caminho: String, _ texto: String) throws -> URL {
        let url = raiz.appending(path: caminho, directoryHint: .notDirectory)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(texto.utf8).write(to: url)
        return url
    }

    private func item(_ numero: String, titulo: String = "T", extra: String = "") -> String {
        #"{"id":"\#(numero)","titulo":"\#(titulo)","etapa":"planejamento","historico":[{"etapa":"planejamento","em":"2026-12-04T00:07:33-03:00"}]\#(extra)}"#
    }

    @Test func leItensDeTodosOsProjetosComSigla() throws {
        let raiz = try raizTemporaria()
        try gravar(raiz, "siglas.json", #"{"inari":"INA"}"#)
        try gravar(raiz, "itens/inari/F60.json", item("F60"))
        try gravar(raiz, "itens/Izanagi/F7.json", item("F7"))
        let leitura = PastaDeItens(raiz: raiz).ler()
        #expect(leitura.itens.count == 2)
        let ina = try #require(leitura.itens.first { $0.projeto == "inari" })
        #expect(ina.rotulo == "INA-F60")
        #expect(ina.id == "inari/F60")
        #expect(ina.numero == "F60")
        #expect(ina.etapa == "planejamento")
        #expect(ina.historico.count == 1)
        #expect(leitura.itens.first { $0.projeto == "Izanagi" }?.sigla == "IZA")
        #expect(Set(leitura.projetos) == ["inari", "Izanagi"])
    }

    @Test func ignoraArquivoInvalidoEArquivados() throws {
        let raiz = try raizTemporaria()
        try gravar(raiz, "itens/inari/F1.json", "{")
        try gravar(raiz, "itens/inari/Q1.json", item("Q1"))
        try gravar(raiz, "itens/inari/arquivo/F2.json", item("F2"))
        #expect(PastaDeItens(raiz: raiz).ler().itens.isEmpty)
    }

    @Test func leEntregaEAndamento() throws {
        let raiz = try raizTemporaria()
        let extra = #","pr":12,"andamento":{"feito":"x","falta":"","em":"2026-12-04T10:00:00-03:00"},"entrega":{"desfecho":"entregue","resultado":"ok","proximos":["depois"],"em":"2026-12-04T11:00:00-03:00"}"#
        try gravar(raiz, "itens/inari/F60.json", item("F60", extra: extra))
        try gravar(raiz, "itens/inari/F61.json", item("F61", extra: #","pr":null,"andamento":{"feito":"","falta":""}"#))
        let itens = PastaDeItens(raiz: raiz).ler().itens
        let a = try #require(itens.first { $0.numero == "F60" })
        #expect(a.pr == 12)
        #expect(a.andamento?.feito == "x")
        #expect(a.andamento?.em != nil)
        #expect(a.entrega?.desfecho == "entregue")
        #expect(a.entrega?.proximos == ["depois"])
        #expect(a.entrega?.em != nil)
        let b = try #require(itens.first { $0.numero == "F61" })
        #expect(b.pr == nil)
        #expect(b.andamento == nil)
        #expect(b.entrega == nil)
    }

    @Test func leCustoPeloItem() throws {
        let raiz = try raizTemporaria()
        try gravar(raiz, "itens/inari/F60.json", item("F60"))
        try gravar(raiz, "custo/inari/F60.json", #"{"totais":{"equivalente":926667.9,"chamadas":48,"contextoMax":155602}}"#)
        let custo = try #require(PastaDeItens(raiz: raiz).ler().custos["inari/F60"])
        #expect(custo.chamadas == 48)
        #expect(custo.compactacoes == 0)
        #expect(custo.contextoMax == 155602)
        #expect(custo.equivalente == 926667.9)
    }

    @Test func leSessoesDoApp() throws {
        let raiz = try raizTemporaria()
        try gravar(raiz, "sessoes-do-app.json", #"""
        {"lidoEm":"2026-12-05T10:00:00-03:00","sessoes":[
         {"sessionId":"s1","title":"INA-F60 · aba","cwd":"/x/inari/.claude/worktrees/abc","isRunning":true,"prNumber":5,"prState":"OPEN","lastActivityAt":"2026-12-05T09:59:00-03:00","link":"claude://local/s1"},
         {"title":"sem id","cwd":"/x/y"},
         {"sessionId":"s2","cwd":"/x/inari/","link":"javascript:x"}]}
        """#)
        let app = PastaDeItens(raiz: raiz).ler().app
        #expect(app.lidoEm != nil)
        #expect(app.sessoes.count == 2)
        let s1 = try #require(app.sessoes.first { $0.id == "s1" })
        #expect(s1.projeto == "inari")
        #expect(s1.rodando)
        #expect(s1.pr == 5)
        #expect(s1.link?.absoluteString == "claude://local/s1")
        let s2 = try #require(app.sessoes.first { $0.id == "s2" })
        #expect(s2.titulo == "s2")
        #expect(s2.projeto == "inari")
        #expect(s2.link == nil)
    }

    @Test func projetoDaPastaReconheceWorktree() {
        #expect(projetoDaPasta("/a/inari/.claude/worktrees/x") == "inari")
        #expect(projetoDaPasta("/a/inari/") == "inari")
        #expect(projetoDaPasta("/u/Developer/worktrees/inari/clever-herschel-82365a") == "inari")
        #expect(projetoDaPasta(nil) == nil)
    }

    @Test func leAusente() throws {
        let raiz = try raizTemporaria()
        #expect(PastaDeItens(raiz: raiz).ler().ausente == nil)
        try gravar(raiz, "ausente.json", #"{"ligado":true,"desde":"2026-12-04T00:07:33-03:00","ate":null,"por":"barra"}"#)
        let ausente = try #require(PastaDeItens(raiz: raiz).ler().ausente)
        #expect(ausente.ligado)
        #expect(ausente.desde != nil)
        #expect(ausente.ate == nil)
        #expect(ausente.por == "barra")
    }

    @Test func existeSoComPastaDeItens() throws {
        let raiz = try raizTemporaria()
        #expect(!PastaDeItens(raiz: raiz).existe)
        try gravar(raiz, "itens/inari/F1.json", item("F1"))
        #expect(PastaDeItens(raiz: raiz).existe)
    }

    @Test func naoRelêArquivoQueNaoMudou() throws {
        let raiz = try raizTemporaria()
        let a = try gravar(raiz, "itens/inari/F1.json", item("F1", titulo: "AAA"))
        let b = try gravar(raiz, "itens/inari/F2.json", item("F2", titulo: "BBB"))
        let pasta = PastaDeItens(raiz: raiz)
        let antiga = Date(timeIntervalSince1970: 1_700_000_000)
        for u in [a, b] { try FileManager.default.setAttributes([.modificationDate: antiga], ofItemAtPath: u.path) }
        #expect(pasta.ler().itens.map(\.titulo).sorted() == ["AAA", "BBB"])
        // mesmo tamanho, mesma data: o cache vale e o título velho continua
        try Data(item("F1", titulo: "CCC").utf8).write(to: a)
        try FileManager.default.setAttributes([.modificationDate: antiga], ofItemAtPath: a.path)
        #expect(pasta.ler().itens.first { $0.numero == "F1" }?.titulo == "AAA")
        // data adiantada: relê só ele
        try FileManager.default.setAttributes([.modificationDate: antiga.addingTimeInterval(60)], ofItemAtPath: a.path)
        let lidos = pasta.ler().itens
        #expect(lidos.first { $0.numero == "F1" }?.titulo == "CCC")
        #expect(lidos.first { $0.numero == "F2" }?.titulo == "BBB")
    }

    @Test func releSoAppEAusenteSemTocarNosItens() throws {
        let raiz = try raizTemporaria()
        try gravar(raiz, "itens/inari/F1.json", item("F1", titulo: "AAA"))
        let pasta = PastaDeItens(raiz: raiz)
        let anterior = pasta.ler()
        try gravar(raiz, "itens/inari/F1.json", item("F1", titulo: "MUDOU"))
        try gravar(raiz, "ausente.json", #"{"ligado":true}"#)
        try gravar(raiz, "sessoes-do-app.json", #"{"sessoes":[{"sessionId":"local_a","title":"Uma"}]}"#)
        let nova = pasta.relerAppEAusente(anterior)
        #expect(nova.itens.map(\.titulo) == ["AAA"])
        #expect(nova.ausente?.ligado == true)
        #expect(nova.app.sessoes.map(\.titulo) == ["Uma"])
    }
}
