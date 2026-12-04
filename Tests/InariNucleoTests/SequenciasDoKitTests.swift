import CoreGraphics
import Foundation
import InariNucleo
import Testing

@Suite struct SequenciasDoKitTests {
    private static let pasta = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/Inari/Recursos/raposinha/kit")

    private static let nomes = [
        "ouvindo", "carinho", "resmungo", "comemoracao", "triste", "bebendo-agua", "levantando-e-alongando",
    ]

    private func conferir(_ obtido: [TimeInterval], _ esperado: [TimeInterval], _ onde: String = "") {
        #expect(obtido.count == esperado.count, "\(onde) \(obtido)")
        for (a, b) in zip(obtido, esperado) { #expect(abs(a - b) < 1e-9, "\(onde) \(obtido)") }
    }

    private func sequencia(_ ms: [Int], laco: Bool = false, acao: [Int]? = nil) -> SequenciaDoKit {
        SequenciaDoKit(
            quadros: ms.indices.map { String(format: "%02d.png", $0 + 1) },
            duracoesMs: ms, laco: laco, acao: acao
        )
    }

    private func indices(_ r: [(quadro: Int, duracao: TimeInterval)]) -> [Int] { r.map(\.quadro) }

    @Test func roteiroSustentaATrechoDaAcao() {
        let r = RitmoDoApp.roteiro(sequencia(Array(repeating: 80, count: 12), acao: [5, 7]))
        #expect(indices(r) == [0, 1, 2, 3, 4, 5, 6, 7, 6, 5, 6, 7, 6, 5, 6, 7, 6, 5, 6, 7, 6, 5, 6, 7, 8, 9, 10, 11])
        conferir(r.map(\.duracao), Array(repeating: 0.08, count: 28))
        #expect(abs(r.reduce(0) { $0 + $1.duracao } - 2.24) < 1e-9)
    }

    @Test func roteiroDeLacoLongoNoTempoDoKit() {
        let r = RitmoDoApp.roteiro(sequencia(Array(repeating: 80, count: 8), laco: true))
        #expect(indices(r) == Array(0..<8))
        conferir(r.map(\.duracao), Array(repeating: 0.08, count: 8))
    }

    @Test func roteiroDeLacoCurto() {
        let r = RitmoDoApp.roteiro(sequencia([120, 120, 300], laco: true))
        #expect(indices(r) == [0, 1, 2])
        conferir(r.map(\.duracao), [0.3, 0.3, 0.75])
    }

    @Test func roteiroSemAcao() {
        conferir(RitmoDoApp.roteiro(sequencia([120, 120, 300])).map(\.duracao), [0.25, 1.4, 0.9])
        let r = RitmoDoApp.roteiro(sequencia([120, 120, 120, 300]))
        #expect(indices(r) == [0, 1, 2, 3])
        conferir(r.map(\.duracao), [0.25, 0.7, 0.7, 0.9])
    }

    @Test func paradaEhOMeioDaAcao() throws {
        let catalogo = try #require(CatalogoDoKit(url: Self.pasta.appendingPathComponent("sequencias.json")))
        #expect(RitmoDoApp.quadroParado(try #require(catalogo["carinho"])) == 6)
        #expect(RitmoDoApp.quadroParado(try #require(catalogo["ouvindo"])) == 0)
        #expect(RitmoDoApp.quadroParado(sequencia([100, 100, 100, 100])) == 2)
    }

    @Test func catalogoRealV14() throws {
        let catalogo = try #require(CatalogoDoKit(url: Self.pasta.appendingPathComponent("sequencias.json")))
        for nome in Self.nomes {
            let s = try #require(catalogo[nome], "\(nome)")
            #expect(s.quadros.count == s.duracoesMs.count)
            if let e = s.entrada { #expect(e.quadros.count == e.duracoesMs.count) }
            for q in s.quadros + (s.entrada?.quadros ?? []) {
                let arquivo = Self.pasta.appendingPathComponent(nome).appendingPathComponent(q)
                #expect(FileManager.default.fileExists(atPath: arquivo.path), "\(nome)/\(q)")
            }
        }
        #expect(catalogo["ouvindo"]?.laco == true)
        #expect(catalogo["carinho"]?.laco == false)
        #expect(catalogo["carinho"]?.quadros.count == 12)
        #expect(catalogo["carinho"]?.acao == [5, 7])
        #expect(catalogo["ouvindo"]?.entrada?.quadros.count == 4)
        #expect(Self.nomes.allSatisfy { catalogo[$0] != nil })
        #expect(catalogo["nao-existe"] == nil)
    }

    @Test func catalogoRealV15() throws {
        let catalogo = try #require(CatalogoDoKit(url: Self.pasta.appendingPathComponent("sequencias.json")))
        let esperado = [
            "trocando-de-acessorio": 6, "pulinho": 6, "abracando-coracao": 6,
            "admirando": 5, "dancinha": 8, "espreguicando": 6,
        ]
        for (nome, quadros) in esperado {
            let s = try #require(catalogo[nome], "\(nome)")
            #expect(s.quadros.count == quadros, "\(nome)")
            #expect(s.duracoesMs.count == quadros, "\(nome)")
            #expect(s.laco == false, "\(nome)")
            for q in s.quadros {
                let arquivo = Self.pasta.appendingPathComponent(nome).appendingPathComponent(q)
                #expect(FileManager.default.fileExists(atPath: arquivo.path), "\(nome)/\(q)")
            }
        }
    }

    @Test func catalogoSemArquivoEhNil() {
        #expect(CatalogoDoKit(url: Self.pasta.appendingPathComponent("nao-existe.json")) == nil)
    }

    @Test func quadrosPNGLeTodos() throws {
        let fonte = try #require(QuadrosPNG(
            pasta: Self.pasta.appendingPathComponent("carinho"),
            roteiro: [("01.png", 0.25), ("02.png", 1.4), ("03.png", 0.9)]
        ))
        #expect(fonte.quantidade == 3)
        for esperada in [0.25, 1.4, 0.9] {
            let q = try #require(fonte.proximo())
            #expect(q.imagem.width == 320)
            #expect(q.duracao == esperada)
        }
        #expect(fonte.proximo() == nil)
    }

    @Test func quadrosPNGRepeteSemRedecodificar() throws {
        let fonte = try #require(QuadrosPNG(
            pasta: Self.pasta.appendingPathComponent("carinho"),
            roteiro: [("01.png", 0.1), ("01.png", 0.2), ("01.png", 0.3)]
        ))
        #expect(fonte.quantidade == 3)
        for esperada in [0.1, 0.2, 0.3] {
            #expect(try #require(fonte.proximo()).duracao == esperada)
        }
        #expect(fonte.proximo() == nil)
    }

    @Test func quadrosPNGSemArquivoEhNil() {
        let pasta = Self.pasta.appendingPathComponent("carinho")
        #expect(QuadrosPNG(pasta: pasta, roteiro: [("01.png", 1), ("99.png", 1)]) == nil)
        #expect(QuadrosPNG(pasta: pasta, roteiro: []) == nil)
    }
}
