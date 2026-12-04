import CoreGraphics
import Foundation
import InariNucleo
import Testing

@MainActor @Suite struct TocadorDeReacaoTests {
    private static let pasta = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/Inari/Recursos/raposinha")

    private static func url(_ nome: String) -> URL? {
        let u = pasta.appendingPathComponent(nome)
        return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }

    @Test func piscadaNovaMostraCincoQuadros() async throws {
        let aberta = try #require(TocadorDeReacao.abrir(Reacao.piscada.fontes, url: Self.url))
        #expect(aberta.fonte.arquivo == "v13-piscada.webp")
        var quadros = 0
        let terminou = await TocadorDeReacao.tocar(aberta) { _ in quadros += 1 }
        #expect(terminou)
        #expect(quadros == 5)
    }

    @Test func reservaUsaORecorteAntigo() async throws {
        let fontes = [FonteDeReacao("nao-existe.webp"), FonteDeReacao("01-piscada.webp", trecho: 1...14)]
        let aberta = try #require(TocadorDeReacao.abrir(fontes, url: Self.url))
        #expect(aberta.fonte == fontes[1])
        var quadros = 0
        let terminou = await TocadorDeReacao.tocar(aberta) { _ in quadros += 1 }
        #expect(terminou)
        #expect(quadros == 14)
    }

    @Test func canceladoParaSemTerminar() async throws {
        let aberta = try #require(TocadorDeReacao.abrir(Reacao.falando.fontes, url: Self.url))
        #expect(aberta.fonte.arquivo == "v13-fala.webp")
        var quadros = 0
        var tarefa: Task<Bool, Never>?
        tarefa = Task { @MainActor in
            await TocadorDeReacao.tocar(aberta) { _ in
                quadros += 1
                if quadros == 1 { tarefa?.cancel() }
            }
        }
        let terminou = await tarefa?.value
        #expect(terminou == false)
        #expect(quadros < 85)
    }

    @Test func paradaPulaOQueNaoDecodifica() throws {
        let imagem = try #require(TocadorDeReacao.parada(["nao-existe.png", "v13-repouso.png"], url: Self.url))
        #expect(imagem.width == 1024)
        #expect(imagem.height == 1024)
    }
}
