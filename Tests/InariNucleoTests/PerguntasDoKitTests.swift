import Foundation
import Testing
@testable import InariNucleo

@Suite struct PerguntasDoKitTests {
    private func raizTemporaria() throws -> URL {
        let raiz = FileManager.default.temporaryDirectory
            .appending(path: "inari-perguntas-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: raiz, withIntermediateDirectories: true)
        return raiz
    }

    private func gravar(_ raiz: URL, _ projeto: String, _ arquivo: String, _ texto: String) throws {
        let pasta = raiz.appending(path: "perguntas/\(projeto)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
        try Data(texto.utf8).write(to: pasta.appending(path: arquivo, directoryHint: .notDirectory))
    }

    private func arquivo(_ raiz: URL, _ projeto: String, _ nome: String) -> URL {
        raiz.appending(path: "perguntas/\(projeto)/\(nome)", directoryHint: .notDirectory)
    }

    private func pergunta(_ id: String, criadoEm: String? = nil, estado: String = "aberta") -> String {
        let data = criadoEm.map { #","criadoEm":"\#($0)""# } ?? ""
        return #"{"id":"\#(id)","titulo":"T","caso":"C","estado":"\#(estado)"\#(data)}"#
    }

    private let t0 = Date(timeIntervalSince1970: 1_796_000_000)

    @Test func leTolerante() throws {
        let raiz = try raizTemporaria()
        try gravar(raiz, "inari", "Q1.json", #"{"id":"Q1","titulo":"Um","caso":"Caso","seNaoDecidir":"Nada","recomendacao":"Sim","item":null,"sessao":"s","estado":"aberta","criadoEm":"2026-12-04T20:24:12.849Z","extra":{"a":[1]}}"#)
        try gravar(raiz, "inari", "Q2.json", #"{"id":"Q2","titulo":5,"estado":"aberta"}"#)
        try gravar(raiz, "inari", "Q3.json", "{")
        try gravar(raiz, "inari", "Q4.json.123.tmp", pergunta("Q4"))
        try gravar(raiz, "inari/arquivo", "Q9.json", pergunta("Q9"))
        try gravar(raiz, "inari", "notas.txt", "oi")
        try gravar(raiz, "inari", "Q5.json", pergunta("Q5", estado: "outro"))
        try gravar(raiz, ".oculta", "Q7.json", pergunta("Q7"))

        let lidas = PastaDePerguntas(raiz: raiz).ler().sorted { $0.numero < $1.numero }
        #expect(lidas.map(\.numero) == ["Q1", "Q2"])
        #expect(lidas[0].rotulo == "INA-Q1")
        #expect(lidas[0].titulo == "Um")
        #expect(lidas[0].seNaoDecidir == "Nada")
        #expect(lidas[0].item == nil)
        #expect(lidas[0].sessao == "s")
        #expect(lidas[0].criadoEm != nil)
        #expect(lidas[1].caso == "")
        #expect(lidas[1].titulo == "")
    }

    /// Contrato v1 do kit: só `aberta` se responde; sem `estado` não é pergunta que o Inari trate.
    @Test func semEstadoFicaFora() throws {
        let raiz = try raizTemporaria()
        try gravar(raiz, "inari", "Q1.json", #"{"id":"Q1","titulo":"T"}"#)
        try gravar(raiz, "inari", "Q2.json", #"{"id":"Q2","titulo":"T","estado":null}"#)
        #expect(PastaDePerguntas(raiz: raiz).ler().isEmpty)
    }

    @Test func responderGravaVia() throws {
        let raiz = try raizTemporaria()
        try gravar(raiz, "inari", "Q1.json", #"{"id":"Q1","titulo":"T","estado":"aberta"}"#)
        let pasta = PastaDePerguntas(raiz: raiz)
        #expect(try pasta.responder(try #require(pasta.ler().first), com: "x", agora: Date()) == .gravada)
        let json = try JSONOrdenado.ler(String(contentsOf: arquivo(raiz, "inari", "Q1.json"), encoding: .utf8))
        #expect(json["via"] == .texto("inari"))
    }

    @Test func siglaComoOKit() throws {
        #expect(siglaDoProjeto("inari", configuradas: [:]) == "INA")
        #expect(siglaDoProjeto("Izanagi", configuradas: [:]) == "IZA")
        #expect(siglaDoProjeto("ab", configuradas: [:]) == "ABX")
        #expect(siglaDoProjeto("site-editor-wake", configuradas: [:]) == "SIT")
        let cfg = ["inari": "INF", "x": "zz"]
        #expect(siglaDoProjeto("inari", configuradas: cfg) == "INF")
        #expect(siglaDoProjeto("x", configuradas: cfg) == "XXX")

        let raiz = try raizTemporaria()
        try Data(#"{"inari":"INF"}"#.utf8).write(to: raiz.appending(path: "siglas.json"))
        try gravar(raiz, "inari", "Q1.json", pergunta("Q1"))
        #expect(PastaDePerguntas(raiz: raiz).ler().first?.rotulo == "INF-Q1")
    }

    @Test func raizDoKitUsaAmbiente() {
        #expect(raizDoKit(ambiente: ["ICHIKAWA_HOME": "/tmp/kit"]).path == "/tmp/kit")
        #expect(raizDoKit(ambiente: ["ICHIKAWA_HOME": ""]).path.hasSuffix("/.claude/ichikawa"))
        #expect(raizDoKit(ambiente: [:]).path.hasSuffix("/.claude/ichikawa"))
    }

    @Test func raizInexistente() {
        let raiz = FileManager.default.temporaryDirectory
            .appending(path: "inari-nao-existe-\(UUID().uuidString)", directoryHint: .isDirectory)
        #expect(PastaDePerguntas(raiz: raiz).ler().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: raiz.path))
    }

    @Test func arquivoGrandeEIgnorado() throws {
        let raiz = try raizTemporaria()
        let grande = #"{"id":"Q1","titulo":"\#(String(repeating: "a", count: 300 * 1024))"}"#
        try gravar(raiz, "inari", "Q1.json", grande)
        #expect(PastaDePerguntas(raiz: raiz).ler().isEmpty)
    }

    @Test func agrupaEOrdena() throws {
        let raiz = try raizTemporaria()
        try gravar(raiz, "inari", "Q1.json", pergunta("Q1", criadoEm: "2026-12-04T10:00:00.000Z"))
        try gravar(raiz, "inari", "Q2.json", pergunta("Q2", criadoEm: "2026-12-04T09:00:00.000Z"))
        try gravar(raiz, "inari", "Q10.json", pergunta("Q10"))
        try gravar(raiz, "inari", "Q3.json", pergunta("Q3"))
        try gravar(raiz, "inari", "Q4.json", pergunta("Q4", estado: "respondida"))
        try gravar(raiz, "inari", "Q5.json", pergunta("Q5", estado: "descartada"))
        try gravar(raiz, "Izanagi", "Q900.json", pergunta("Q900", criadoEm: "2026-12-04T08:00:00.000Z"))

        let pasta = PastaDePerguntas(raiz: raiz)
        let abertas = pasta.abertas()
        #expect(abertas.count == 5)
        let grupos = agruparPorSigla(abertas)
        #expect(grupos.map(\.sigla) == ["IZA", "INA"])
        #expect(grupos[1].perguntas.map(\.numero) == ["Q2", "Q1", "Q3", "Q10"])
    }

    private func textoCheio() -> String {
        """
        {
          "id": "Q1",
          "extra": {"a": [1, 2]},
          "titulo": "T",
          "estado": "aberta",
          "resposta": null,
          "criadoEm": "2026-12-04T20:24:12.849Z",
          "atualizadoEm": "2026-12-04T20:24:12.849Z",
          "lida": true
        }
        """
    }

    @Test func responderPreservaCampos() throws {
        let raiz = try raizTemporaria()
        try gravar(raiz, "inari", "Q1.json", textoCheio())
        let pasta = PastaDePerguntas(raiz: raiz)
        let p = try #require(pasta.ler().first)
        let agora = Date(timeIntervalSince1970: 1_796_000_000)
        let iso = dataISOdoKit(agora)
        #expect(try pasta.responder(p, com: "Faça B", agora: agora) == .gravada)

        let url = arquivo(raiz, "inari", "Q1.json")
        let texto = try String(contentsOf: url, encoding: .utf8)
        let json = try JSONOrdenado.ler(texto)
        #expect(json["estado"] == .texto("respondida"))
        #expect(json["resposta"] == .texto("Faça B"))
        #expect(json["respondidaEm"] == .texto(iso))
        #expect(json["atualizadoEm"] == .texto(iso))
        #expect(json["lida"] == .booleano(false))
        #expect(json["extra"] == (try JSONOrdenado.ler(#"{"a":[1,2]}"#)))
        guard case let .objeto(pares) = json else { Issue.record("não é objeto"); return }
        #expect(pares.map(\.0) == ["id", "extra", "titulo", "estado", "resposta", "criadoEm", "atualizadoEm", "lida", "respondidaEm", "via"])
        #expect(texto.hasSuffix("\n}\n"))
        #expect(texto.contains("\n  \"id\": \"Q1\""))
        let sobras = try FileManager.default.contentsOfDirectory(atPath: url.deletingLastPathComponent().path)
        #expect(sobras.filter { $0.hasSuffix(".tmp") }.isEmpty)
    }

    @Test func dataISOTemMilissegundos() {
        #expect(dataISOdoKit(Date(timeIntervalSince1970: 1_796_000_000.188)).hasSuffix(".188Z"))
    }

    @Test func naoGravaSeJaRespondida() throws {
        let raiz = try raizTemporaria()
        try gravar(raiz, "inari", "Q1.json", textoCheio())
        let pasta = PastaDePerguntas(raiz: raiz)
        let p = try #require(pasta.ler().first)
        let url = arquivo(raiz, "inari", "Q1.json")
        try Data(textoCheio().replacingOccurrences(of: #""aberta""#, with: #""respondida""#).utf8).write(to: url)
        let antes = try Data(contentsOf: url)
        #expect(try pasta.responder(p, com: "x", agora: t0) == .jaNaoEstaAberta)
        #expect(try Data(contentsOf: url) == antes)
        try FileManager.default.removeItem(at: url)
        #expect(try pasta.responder(p, com: "x", agora: t0) == .sumiu)
        #expect(try pasta.dispensar(p, agora: t0) == .sumiu)
    }

    @Test func dispensar() throws {
        let raiz = try raizTemporaria()
        try gravar(raiz, "inari", "Q1.json", textoCheio())
        let pasta = PastaDePerguntas(raiz: raiz)
        let p = try #require(pasta.ler().first)
        #expect(try pasta.dispensar(p, agora: t0) == .gravada)
        let json = try JSONOrdenado.ler(String(contentsOf: arquivo(raiz, "inari", "Q1.json"), encoding: .utf8))
        #expect(json["estado"] == .texto("descartada"))
        #expect(json["atualizadoEm"] == .texto(dataISOdoKit(t0)))
        #expect(json["resposta"] == .nulo)
        #expect(json["lida"] == .booleano(true))
        #expect(json["respondidaEm"] == nil)
    }

    @Test func mantemPermissoes() throws {
        let raiz = try raizTemporaria()
        try gravar(raiz, "inari", "Q1.json", textoCheio())
        let url = arquivo(raiz, "inari", "Q1.json")
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        let pasta = PastaDePerguntas(raiz: raiz)
        _ = try pasta.responder(try #require(pasta.ler().first), com: "x", agora: t0)
        let modo = try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int
        #expect(modo == 0o600)
    }
}

@Suite struct AvisoDePerguntasTests {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    private func aviso(_ n: Int, _ s: TimeInterval) -> AvisoDePerguntas {
        AvisoDePerguntas(quantidade: n, ateQuando: t0.addingTimeInterval(s))
    }

    @Test func primeiraLeituraSoRegistra() {
        var r = RegraDoAvisoDePerguntas()
        r.contagem(1, agora: t0)
        #expect(r.aviso == nil)
        r.contagem(1, agora: t0.addingTimeInterval(1))
        #expect(r.aviso == nil)
        r.contagem(2, agora: t0.addingTimeInterval(2))
        #expect(r.aviso == aviso(2, 7))
        r.contagem(0, agora: t0.addingTimeInterval(3))
        #expect(r.aviso == nil)
    }

    /// Leitura inicial já feita, com `n` abertas.
    private func regra(com n: Int) -> RegraDoAvisoDePerguntas {
        var r = RegraDoAvisoDePerguntas()
        r.contagem(n, agora: t0)
        return r
    }

    @Test func subirMostraEDescerNao() {
        var r = regra(com: 2)
        r.contagem(1, agora: t0.addingTimeInterval(6))
        #expect(r.aviso == nil)
        r.contagem(3, agora: t0.addingTimeInterval(7))
        #expect(r.aviso == aviso(3, 12))
    }

    @Test func visivelTrocaON() {
        var r = regra(com: 0)
        r.contagem(1, agora: t0)
        r.contagem(2, agora: t0.addingTimeInterval(2))
        #expect(r.aviso == aviso(2, 7))
        r.contagem(1, agora: t0.addingTimeInterval(3))
        #expect(r.aviso == aviso(1, 7))
        r.contagem(0, agora: t0.addingTimeInterval(4))
        #expect(r.aviso == nil)
    }

    @Test func tempoAntesDoPrazoNaoEsconde() {
        var r = regra(com: 0)
        r.contagem(1, agora: t0)
        r.tempo(t0.addingTimeInterval(4.9))
        #expect(r.aviso == aviso(1, 5))
        r.tempo(t0.addingTimeInterval(5))
        #expect(r.aviso == nil)
    }

    @Test func texto() {
        #expect(textoDoAvisoDePerguntas(1) == "1 pergunta pendente")
        #expect(textoDoAvisoDePerguntas(4) == "4 perguntas pendentes")
    }

    @Test func seloSoComAbertasForaDoAviso() {
        #expect(seloDePerguntas(abertas: 2, disponivel: true, avisoNaTela: false) == 2)
        #expect(seloDePerguntas(abertas: 0, disponivel: true, avisoNaTela: false) == nil)
        #expect(seloDePerguntas(abertas: 2, disponivel: false, avisoNaTela: false) == nil)
        #expect(seloDePerguntas(abertas: 2, disponivel: true, avisoNaTela: true) == nil)
    }

    @Test func existeSoComAPasta() throws {
        let raiz = FileManager.default.temporaryDirectory
            .appending(path: "inari-perguntas-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: raiz, withIntermediateDirectories: true)
        let pasta = PastaDePerguntas(raiz: raiz)
        #expect(!pasta.existe)
        try FileManager.default.createDirectory(at: pasta.perguntas, withIntermediateDirectories: true)
        #expect(pasta.existe)
    }
}

/// Revisão INA-F36: reler só o arquivo que mudou (o kit nunca apaga pergunta; a pasta cresce sem parar).
@Suite struct CacheDePerguntasTests {
    @Test func naoRelemArquivoQueNaoMudou() throws {
        let raiz = FileManager.default.temporaryDirectory
            .appending(path: "inari-cache-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: raiz) }
        let pasta = raiz.appending(path: "perguntas/inari", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
        let url = pasta.appending(path: "Q1.json", directoryHint: .notDirectory)
        let data = Date(timeIntervalSince1970: 1_796_000_000)
        try Data(#"{"id":"Q1","titulo":"A","estado":"aberta"}"#.utf8).write(to: url)
        try FileManager.default.setAttributes([.modificationDate: data], ofItemAtPath: url.path)

        let leitor = PastaDePerguntas(raiz: raiz)
        #expect(leitor.ler().map(\.titulo) == ["A"])

        // Mesmo tamanho e mesma data: a leitura vem do cache, não do disco.
        try Data(#"{"id":"Q1","titulo":"B","estado":"aberta"}"#.utf8).write(to: url)
        try FileManager.default.setAttributes([.modificationDate: data], ofItemAtPath: url.path)
        #expect(leitor.ler().map(\.titulo) == ["A"])

        // Data nova: relê.
        try FileManager.default.setAttributes([.modificationDate: data.addingTimeInterval(1)], ofItemAtPath: url.path)
        #expect(leitor.ler().map(\.titulo) == ["B"])
    }
}

/// Revisão INA-F36: com a aba Perguntas, o cartão que o kit grava na caixa seria a mesma pergunta duas vezes.
@Suite struct CartoesDoKitTests {
    private func cartao(_ id: String, origem: String) -> CartaoDaCaixa {
        CartaoDaCaixa(id: id, origem: origem, titulo: "T", corpo: "", seNaoDecidir: nil, recomendacao: nil,
                      projeto: nil, resposta: .texto(padrao: nil), criadoEm: nil, expiraEm: nil)
    }

    @Test func escondeOsDoKitSoComAAba() {
        let lista = [cartao("INA-Q1", origem: origemDoKitNaCaixa), cartao("x", origem: "outro")]
        #expect(cartoesDaCaixaVisiveis(lista, abaDePerguntas: true).map(\.id) == ["x"])
        #expect(cartoesDaCaixaVisiveis(lista, abaDePerguntas: false).map(\.id) == ["INA-Q1", "x"])
    }
}
