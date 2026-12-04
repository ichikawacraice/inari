import CoreGraphics
import Foundation
import InariNucleo
import Testing

@Suite struct SequenciasDoKitTests {
    private static let pasta = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/Inari/Recursos/raposinha/v13")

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

    @Test func ritmoSemAcao() {
        conferir(RitmoDoApp.duracoes(sequencia([120, 120, 300])), [0.25, 1.4, 0.9])
        conferir(RitmoDoApp.duracoes(sequencia([120, 120, 120, 300])), [0.25, 0.7, 0.7, 0.9])
    }

    @Test func ritmoDeLaco() {
        conferir(RitmoDoApp.duracoes(sequencia([120, 120, 300], laco: true)), [0.3, 0.3, 0.75])
    }

    @Test func ritmoComAcao() {
        let d = RitmoDoApp.duracoes(sequencia(Array(repeating: 80, count: 8), acao: [3, 4]))
        conferir(d, [0.08, 0.08, 0.08, 0.7, 0.7, 0.08, 0.08, 0.08])
    }

    @Test func catalogoReal() throws {
        let catalogo = try #require(CatalogoDoKit(url: Self.pasta.appendingPathComponent("sequencias.json")))
        for nome in Self.nomes {
            let s = try #require(catalogo[nome], "\(nome)")
            #expect(s.quadros.count == s.duracoesMs.count)
            for q in s.quadros {
                let arquivo = Self.pasta.appendingPathComponent(nome).appendingPathComponent(q)
                #expect(FileManager.default.fileExists(atPath: arquivo.path), "\(nome)/\(q)")
            }
        }
        #expect(catalogo["ouvindo"]?.laco == true)
        #expect(catalogo["carinho"]?.laco == false)
        #expect(catalogo["nao-existe"] == nil)
    }

    @Test func catalogoSemArquivoEhNil() {
        #expect(CatalogoDoKit(url: Self.pasta.appendingPathComponent("nao-existe.json")) == nil)
    }

    @Test func quadrosPNGLeTodos() throws {
        let fonte = try #require(QuadrosPNG(
            pasta: Self.pasta.appendingPathComponent("carinho"),
            quadros: ["01.png", "02.png", "03.png"], duracoes: [0.25, 1.4, 0.9]
        ))
        #expect(fonte.quantidade == 3)
        for esperada in [0.25, 1.4, 0.9] {
            let q = try #require(fonte.proximo())
            #expect(q.imagem.width == 320)
            #expect(q.duracao == esperada)
        }
        #expect(fonte.proximo() == nil)
    }

    @Test func quadrosPNGSemArquivoEhNil() {
        let pasta = Self.pasta.appendingPathComponent("carinho")
        #expect(QuadrosPNG(pasta: pasta, quadros: ["01.png", "99.png"], duracoes: [1, 1]) == nil)
        #expect(QuadrosPNG(pasta: pasta, quadros: ["01.png"], duracoes: [1, 1]) == nil)
    }
}
