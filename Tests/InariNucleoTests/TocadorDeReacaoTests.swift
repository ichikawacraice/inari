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
        let aberta = try #require(TocadorDeReacao.abrir(Reacao.piscada.fontes, url: Self.url, catalogo: nil))
        #expect(aberta.fonte.arquivo == "v13-piscada.webp")
        var quadros = 0
        let terminou = await TocadorDeReacao.tocar(aberta) { _ in quadros += 1 }
        #expect(terminou)
        #expect(quadros == 5)
    }

    @Test func reservaUsaORecorteAntigo() async throws {
        let fontes = [FonteDeReacao("nao-existe.webp"), FonteDeReacao("01-piscada.webp", trecho: 1...14)]
        let aberta = try #require(TocadorDeReacao.abrir(fontes, url: Self.url, catalogo: nil))
        #expect(aberta.fonte == fontes[1])
        var quadros = 0
        let terminou = await TocadorDeReacao.tocar(aberta) { _ in quadros += 1 }
        #expect(terminou)
        #expect(quadros == 14)
    }

    @Test func canceladoParaSemTerminar() async throws {
        let aberta = try #require(TocadorDeReacao.abrir(Reacao.falando.fontes, url: Self.url, catalogo: nil))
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

    private static let catalogo = CatalogoDoKit(url: pasta.appendingPathComponent("kit/sequencias.json"))

    @Test func sequenciaDoKitTocaComRitmoDoApp() throws {
        let catalogo = try #require(Self.catalogo)
        let aberta = try #require(TocadorDeReacao.abrir(Reacao.resmungo.fontes, url: Self.url, catalogo: catalogo))
        #expect(aberta.fonte.sequencia == "resmungo")
        #expect(!aberta.laco)
        let esperado = RitmoDoApp.roteiro(try #require(catalogo["resmungo"]))
        #expect(abs(esperado.reduce(0) { $0 + $1.duracao } - 2.24) < 1e-9)
        var soma: TimeInterval = 0
        var quadros = 0
        while let q = aberta.quadros.proximo() { soma += q.duracao; quadros += 1 }
        #expect(quadros == 28)
        #expect(abs(soma - 2.24) < 1e-9)
    }

    /// Brava (birra) e triste (cota perto) ficam no ar sem prazo: laço vivo do kit com a ação de vez em quando.
    @Test func estadosSustentadosFicamVivosEmLaco() throws {
        let catalogo = try #require(Self.catalogo)
        for (reacao, nomeDoLaco, nomeDaAcao) in [
            (Reacao.brava, "brava-em-repouso", "resmungo"), (.triste, "triste-em-repouso", "triste"),
        ] {
            let aberta = try #require(TocadorDeReacao.abrir(reacao.fontes, url: Self.url, catalogo: catalogo))
            #expect(aberta.fonte.sequencia == nomeDoLaco, "\(reacao)")
            #expect(aberta.laco, "\(reacao)")
            let laco = try #require(catalogo[nomeDoLaco])
            let acao = try #require(catalogo[nomeDaAcao])
            let (ida, ciclo) = try #require(RitmoDoApp.repousoComAcao(
                laco: laco, nomeDoLaco: nomeDoLaco, acao: acao, nomeDaAcao: nomeDaAcao, pose: 3
            ))
            #expect(ida.map(\.arquivo) == ["01.png", "02.png", "03.png"].map { "\(nomeDaAcao)/\($0)" }, "\(reacao)")
            let n = laco.quadros.count
            let passosDoLaco = n * RitmoDoApp.lacosEntreAcoes
            let doLaco = ciclo.prefix(passosDoLaco)
            let esperados = (0..<RitmoDoApp.lacosEntreAcoes).flatMap { _ in
                laco.quadros.indices.map { "\(nomeDoLaco)/\(laco.quadros[$0])" }
            }
            #expect(doLaco.map(\.arquivo) == esperados, "\(reacao)")
            let duracoes = (0..<RitmoDoApp.lacosEntreAcoes).flatMap { _ in laco.duracoesMs.map { Double($0) / 1000 } }
            #expect(doLaco.map(\.duracao) == duracoes, "\(reacao)")
            let resto = ciclo.dropFirst(passosDoLaco).map(\.arquivo)
            #expect(resto.contains("\(nomeDaAcao)/08.png"), "\(reacao)")
            #expect(ciclo.last?.arquivo == "\(nomeDaAcao)/05.png", "\(reacao)")
            #expect(aberta.quadros.quantidade == ida.count + ciclo.count, "\(reacao)")
        }
    }

    @Test func repousoSemAcaoCaiNoSustentado() throws {
        let real = try #require(Self.catalogo)
        let semLaco = CatalogoDoKit(["resmungo": try #require(real["resmungo"])])
        let aberta = try #require(TocadorDeReacao.abrir(Reacao.brava.fontes, url: Self.url, catalogo: semLaco))
        #expect(aberta.fonte == FonteDeReacao(sequencia: "resmungo", pose: 3))
        let semKit = try #require(TocadorDeReacao.abrir(
            Reacao.brava.fontes, url: { $0 == "kit" || $0 == "kit/resmungo" ? nil : Self.url($0) }, catalogo: real
        ))
        #expect(semKit.fonte.arquivo == "07-resmungo.webp")
    }

    @Test func paradaDoSustentadoEhOQuadroUmDoLaco() throws {
        let catalogo = try #require(Self.catalogo)
        let parada = try #require(TocadorDeReacao.parada(reacao: .brava, url: Self.url, catalogo: catalogo))
        let pose = try #require(
            AnimacaoWebP(url: Self.pasta.appendingPathComponent("kit/brava-em-repouso/01.png"))?.proximo()?.imagem
        )
        #expect(parada.dataProvider?.data as Data? == pose.dataProvider?.data as Data?)
    }

    @Test func semDissolveComMuitosQuadros() throws {
        let catalogo = try #require(Self.catalogo)
        let longa = try #require(TocadorDeReacao.abrir(Reacao.carinho.fontes, url: Self.url, catalogo: catalogo))
        #expect(!longa.suave)
        let curta = SequenciaDoKit(
            quadros: ["01.png", "02.png", "03.png"], duracoesMs: [120, 120, 300], laco: false
        )
        let pequeno = CatalogoDoKit(["carinho": curta])
        let aberta = try #require(TocadorDeReacao.abrir(Reacao.carinho.fontes, url: Self.url, catalogo: pequeno))
        #expect(aberta.suave)
        #expect(aberta.quadros.quantidade == 3)
    }

    @Test func semCatalogoCaiNaReserva() throws {
        let aberta = try #require(TocadorDeReacao.abrir(Reacao.triste.fontes, url: Self.url, catalogo: nil))
        #expect(aberta.fonte.arquivo == "04-triste.webp")
        #expect(!aberta.suave)
        #expect(!aberta.laco)
    }

    @Test func entradaSoNoPrimeiroCiclo() async throws {
        let catalogo = try #require(Self.catalogo)
        let aberta = try #require(TocadorDeReacao.abrir(Reacao.ouvindo.fontes, url: Self.url, catalogo: catalogo))
        #expect(aberta.laco)
        #expect(!aberta.suave)
        #expect(aberta.quadros.quantidade == 12)
        let outra = try #require(TocadorDeReacao.abrir(Reacao.ouvindo.fontes, url: Self.url, catalogo: catalogo))
        let primeiras = (0..<4).compactMap { _ in outra.quadros.proximo()?.duracao }
        #expect(primeiras == [0.06, 0.07, 0.075, 0.075])
        var imagens: [CGImage] = []
        var tarefa: Task<Bool, Never>?
        tarefa = Task { @MainActor in
            await TocadorDeReacao.tocar(aberta) { imagem in
                imagens.append(imagem)
                if imagens.count == 13 { tarefa?.cancel() }
            }
        }
        let terminou = await tarefa?.value
        #expect(terminou == false)
        #expect(imagens.count == 13)
        // O 13º quadro é o 1º do laço (igual ao 5º, que fecha a entrada), não a entrada outra vez.
        func bytes(_ i: CGImage) -> Data? { i.dataProvider?.data as Data? }
        #expect(bytes(imagens[12]) == bytes(imagens[4]))
        #expect(bytes(imagens[12]) != bytes(imagens[0]))
    }

    @Test func paradaDoKitEhAPoseDaAcao() throws {
        let catalogo = try #require(Self.catalogo)
        let imagem = try #require(TocadorDeReacao.parada(reacao: .carinho, url: Self.url, catalogo: catalogo))
        let arquivo = try #require(Self.url("kit/carinho/07.png"))
        let esperada = try #require(AnimacaoWebP(url: arquivo)?.proximo()?.imagem)
        #expect(imagem.width == 320)
        #expect(imagem.dataProvider?.data as Data? == esperada.dataProvider?.data as Data?)
    }

    @Test func paradaSemCatalogoUsaOPNGAntigo() throws {
        let imagem = try #require(TocadorDeReacao.parada(reacao: .carinho, url: Self.url, catalogo: nil))
        #expect(imagem.width != 320)
    }

    @Test func paradaDoKitPorSubpasta() throws {
        let catalogo = try #require(Self.catalogo)
        let imagem = try #require(TocadorDeReacao.parada(reacao: .ouvindo, url: Self.url, catalogo: catalogo))
        #expect(imagem.width == 320)
    }

    @Test func todaReacaoTemArte() throws {
        let catalogo = try #require(Self.catalogo)
        for r in Reacao.allCases {
            let aberta = TocadorDeReacao.abrir(r.fontes, url: Self.url, catalogo: catalogo)
            #expect(aberta != nil, "\(r)")
            #expect(TocadorDeReacao.parada(reacao: r, url: Self.url, catalogo: catalogo) != nil, "parada \(r)")
        }
    }

    @Test func poseNovaSemCatalogoCaiNaImagemParadaDoRepouso() throws {
        for r in [Reacao.digitando, .dormindo, .bocejo, .acordar, .ouvirMusica] {
            let aberta = try #require(TocadorDeReacao.abrir(r.fontes, url: Self.url, catalogo: nil), "\(r)")
            #expect(aberta.fonte.arquivo == "v13-repouso.png", "\(r)")
        }
    }

    @Test func lacoComAlvoTermina() async throws {
        let catalogo = try #require(Self.catalogo)
        let fonte = FonteDeReacao(sequencia: "ouvindo", duracaoAlvo: 1)
        let aberta = try #require(TocadorDeReacao.abrir([fonte], url: Self.url, catalogo: catalogo))
        #expect(aberta.laco)
        var quadros = 0
        let terminou = await TocadorDeReacao.tocar(aberta) { _ in quadros += 1 }
        #expect(terminou)
        // Entrada (4 quadros) + ciclos inteiros de 8 quadros (0,64 s) até passar de 1 s: 2 ciclos.
        #expect(quadros == 4 + 8 + 8)
    }

    /// As voltas do laço reusam os quadros da segunda (INA-F88): sem reabrir nem decodificar a cada volta.
    @Test func voltasDoLacoReusamOsMesmosQuadros() async throws {
        let catalogo = try #require(Self.catalogo)
        let aberta = try #require(TocadorDeReacao.abrir(Reacao.ouvindo.fontes, url: Self.url, catalogo: catalogo))
        var imagens: [CGImage] = []
        var tarefa: Task<Bool, Never>?
        tarefa = Task { @MainActor in
            await TocadorDeReacao.tocar(aberta) { imagem in
                imagens.append(imagem)
                if imagens.count == 4 + 8 * 3 { tarefa?.cancel() }
            }
        }
        _ = await tarefa?.value
        // Entrada (4) + três voltas de 8: a terceira volta são as mesmas imagens da segunda.
        for i in 0..<8 { #expect(imagens[12 + 8 + i] === imagens[12 + i]) }
    }

    /// Ao voltar à vista, o laço segue do ciclo, sem tocar a entrada de novo (INA-F88).
    @Test func semEntradaComecaNoCiclo() throws {
        let catalogo = try #require(Self.catalogo)
        let aberta = try #require(TocadorDeReacao.abrir(Reacao.ouvindo.fontes, url: Self.url, catalogo: catalogo))
        #expect(aberta.quadros.quantidade == 12)
        #expect(aberta.semEntrada().quadros.quantidade == 8)
    }

    @Test func paradaPulaOQueNaoDecodifica() throws {
        let imagem = try #require(TocadorDeReacao.parada(["nao-existe.png", "v13-repouso.png"], url: Self.url))
        #expect(imagem.width == 1024)
        #expect(imagem.height == 1024)
    }
}
