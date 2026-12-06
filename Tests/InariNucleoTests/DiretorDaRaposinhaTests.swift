import Foundation
import Testing

@testable import InariNucleo

@Suite struct DiretorDaRaposinhaTests {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    private func contexto(_ i: Int, passo: TimeInterval = 10, hora: Int = 14, pecas: [Acessorio] = [], troca: Bool = false, mes: Int = 12, datas: Set<String> = []) -> ContextoDoDiretor {
        ContextoDoDiretor(agora: base.addingTimeInterval(Double(i) * passo), hora: hora, pecas: pecas, trocaPendente: troca, mes: mes, datas: datas)
    }

    @Test func nuncaRepeteEmSeguida() {
        var g = GeradorFixo(semente: 1)
        var d = DiretorDaRaposinha()
        let ids = (0..<500).map { d.escolher(contexto($0), usando: &g).id }
        #expect(zip(ids, ids.dropFirst()).allSatisfy { $0 != $1 })
    }

    @Test func cooldownRespeitado() {
        var g = GeradorFixo(semente: 2)
        var d = DiretorDaRaposinha()
        let instantes = (0..<500).compactMap { i in d.escolher(contexto(i), usando: &g).id == "espiadinha" ? i : nil }
        #expect(instantes.count >= 2)
        #expect(zip(instantes, instantes.dropFirst()).allSatisfy { ($1 - $0) * 10 >= 60 })
    }

    @Test func raraRespeitaIntervalo() {
        var g = GeradorFixo(semente: 3)
        var d = DiretorDaRaposinha()
        var raras: [Int] = []
        var epicas: [Int] = []
        for i in 0..<2000 {
            let r = d.escolher(contexto(i), usando: &g)
            if r.raridade == .rara { raras.append(i) }
            if r.raridade == .epica { epicas.append(i) }
        }
        #expect(!raras.isEmpty)
        #expect(zip(raras, raras.dropFirst()).allSatisfy { ($1 - $0) * 10 >= 360 })
        #expect(zip(epicas, epicas.dropFirst()).allSatisfy { ($1 - $0) * 10 >= 2400 })
    }

    @Test func trocaPendentePassaNaFrente() {
        var g = GeradorFixo(semente: 4)
        var d = DiretorDaRaposinha()
        #expect(d.escolher(contexto(0, troca: true), usando: &g).id == "troca-do-dia")
    }

    @Test func perfilECostasSoSemAcessorio() {
        var g = GeradorFixo(semente: 5)
        var d = DiretorDaRaposinha()
        for i in 0..<2000 {
            let r = d.escolher(contexto(i, pecas: [.oculos]), usando: &g)
            for b in r.batidas {
                if case .vista(let v, _, _) = b { #expect(Acessorio.oculos.arquivo(em: v) != nil, "\(r.id)") }
            }
        }
    }

    @Test func musicaPoeOFoneSoSemFone() {
        var g = GeradorFixo(semente: 6)
        var d = DiretorDaRaposinha()
        for i in 0..<2000 { #expect(d.escolher(contexto(i, pecas: [.fone]), usando: &g).id != "musica") }
        var g2 = GeradorFixo(semente: 6)
        var d2 = DiretorDaRaposinha()
        for i in 0..<2000 { #expect(d2.escolher(contexto(i), usando: &g2).id != "musica-de-fone") }
    }

    @Test func sonecaSoDeNoite() {
        var g = GeradorFixo(semente: 7)
        var d = DiretorDaRaposinha()
        for i in 0..<2000 { #expect(d.escolher(contexto(i, hora: 14), usando: &g).id != "soneca") }
        var g2 = GeradorFixo(semente: 7)
        var d2 = DiretorDaRaposinha()
        #expect((0..<2000).contains { d2.escolher(contexto($0, hora: 23), usando: &g2).id == "soneca" })
    }

    @Test func todoEfeitoTemRoteiro() {
        let usados = Set(CatalogoDeRoteiros.todos.flatMap(\.batidas).compactMap { b -> Efeito? in
            if case .efeito(let e) = b { return e } else { return nil }
        })
        #expect(Set(Efeito.allCases).subtracting(usados).isEmpty, "\(Set(Efeito.allCases).subtracting(usados))")
    }

    @Test func todoOlharDeLadoTemRoteiro() {
        let usados = Set(CatalogoDeRoteiros.todos.flatMap(\.batidas).compactMap { b -> Olhar? in
            if case .olhar(let o, _) = b { return o } else { return nil }
        })
        let faltam = Set(Olhar.allCases).subtracting(usados).subtracting([.centro])
        #expect(faltam.isEmpty, "\(faltam)")
    }

    @Test func seMexeParaOLadoTodaHora() {
        var g = GeradorFixo(semente: 7)
        var d = DiretorDaRaposinha()
        var vezes = 0
        for i in 0..<300 {
            let r = d.escolher(contexto(i, passo: 12), usando: &g)
            let anda = r.batidas.contains { b in
                if case .vista(_, _, let passo) = b { return passo != 0 } else { return false }
            }
            if anda { vezes += 1 }
        }
        // Uma hora de espera média de 12 s: ao menos 8 passinhos (um a cada ~7 min).
        #expect(vezes >= 8, "\(vezes)")
    }

    @Test func fatorEncurtaEsperaECooldown() {
        var g = GeradorFixo(semente: 8)
        let d = DiretorDaRaposinha(fator: 10)
        for _ in 0..<200 {
            let e = d.espera(usando: &g)
            #expect(e >= 0.6 && e <= 1.8, "\(e)")
        }
        let lento = DiretorDaRaposinha(fator: 0.1)
        let e = lento.espera(usando: &g)
        #expect(e >= 6 && e <= 18)
    }

    @Test func gestosCabemNaEsperaMinima() throws {
        let pasta = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/Inari/Recursos/raposinha")
        let catalogo = try #require(CatalogoDoKit(url: pasta.appendingPathComponent("kit/sequencias.json")))
        for roteiro in CatalogoDeRoteiros.todos where roteiro.raridade == .comum {
            for batida in roteiro.batidas {
                guard case .pose(let g) = batida, g != .ouvirMusica, g != .digitarSozinha else { continue }
                guard let nome = g.fontes.first?.sequencia, let sequencia = catalogo[nome] else { continue }
                let total = RitmoDoApp.roteiro(sequencia).reduce(0) { $0 + $1.duracao }
                #expect(total < DiretorDaRaposinha.esperaMinima, "\(roteiro.id)/\(g): \(total) s")
            }
        }
    }

    /// Desde a v1.8 toda peça tem as quatro vistas: a voltinha vale também com as peças da v1.7.
    @Test func voltinhaComPecasDaV17() {
        var g = GeradorFixo(semente: 9)
        var d = DiretorDaRaposinha(fator: 100)
        #expect((0..<2000).contains { d.escolher(contexto($0, passo: 1000, pecas: [.chapeuDePalha]), usando: &g).id == "voltinha" })
        var g2 = GeradorFixo(semente: 9)
        var d2 = DiretorDaRaposinha(fator: 100)
        #expect((0..<2000).contains { d2.escolher(contexto($0, passo: 1000, pecas: [.coroa]), usando: &g2).id == "voltinha" })
    }

    @Test func musicaNaoRodaComFoneDeGatinho() {
        var g = GeradorFixo(semente: 10)
        var d = DiretorDaRaposinha(fator: 100)
        var viuMusicaDeFone = false
        for i in 0..<2000 {
            let id = d.escolher(contexto(i, passo: 1000, pecas: [.foneDeGatinho]), usando: &g).id
            #expect(id != "musica")
            if id == "musica-de-fone" { viuMusicaDeFone = true }
        }
        #expect(viuMusicaDeFone)
    }

    @Test func cafezinhoSoDeManha() {
        var g = GeradorFixo(semente: 11)
        var d = DiretorDaRaposinha(fator: 100)
        for i in 0..<2000 { #expect(d.escolher(contexto(i, passo: 1000, hora: 15), usando: &g).id != "cafezinho") }
        var g2 = GeradorFixo(semente: 11)
        var d2 = DiretorDaRaposinha(fator: 100)
        #expect((0..<2000).contains { d2.escolher(contexto($0, passo: 1000, hora: 8), usando: &g2).id == "cafezinho" })
    }

    @Test func neveSoComAcessorioDeFrio() {
        var g = GeradorFixo(semente: 12)
        var d = DiretorDaRaposinha(fator: 100)
        for i in 0..<2000 { #expect(d.escolher(contexto(i, passo: 1000, pecas: [.oculos]), usando: &g).id != "neve") }
        var g2 = GeradorFixo(semente: 12)
        var d2 = DiretorDaRaposinha(fator: 100)
        #expect((0..<2000).contains { d2.escolher(contexto($0, passo: 1000, pecas: [.cachecol]), usando: &g2).id == "neve" })
    }

    @Test func catalogoTem69RoteirosComIdsUnicos() {
        #expect(CatalogoDeRoteiros.todos.count == 69)
        #expect(Set(CatalogoDeRoteiros.todos.map(\.id)).count == 69)
    }

    // Arte v1.8 (INA-F92)

    @Test func fogosSoNaData() {
        var g = GeradorFixo(semente: 92)
        var d = DiretorDaRaposinha(fator: 100)
        #expect((0..<3000).contains { d.escolher(contexto($0, passo: 1000, datas: ["ano-novo"]), usando: &g).id == "fogos" })
        var g2 = GeradorFixo(semente: 92)
        var d2 = DiretorDaRaposinha(fator: 100)
        for i in 0..<3000 {
            let id = d2.escolher(contexto(i, passo: 1000, datas: []), usando: &g2).id
            #expect(id != "fogos" && id != "baloes")
        }
    }

    // Arte v1.7 (INA-F85)

    @Test func todaReacaoDaV17TemRoteiro() {
        let novas: [Reacao] = [
            .felizEmRepouso, .corada, .apaixonada, .convencida, .linguaDeFora, .risada, .emocionada, .confusa,
            .assobiando, .pescandoDeSono, .tomandoCafe, .tomandoSorvete, .comendoCupNoodles, .disfarce,
            .tomandoBubbleTea, .comendoOnigiri, .soprandoBolhas, .lendoUmLivro, .regandoPlantinha, .tirandoSelfie,
            .comendoPipoca, .fazendoBolaDeChiclete, .investigando, .tocandoUkulele, .espirro, .mandandoBeijo,
        ]
        #expect(novas.count == 26)
        let usadas = Set(CatalogoDeRoteiros.todos.flatMap(\.batidas).compactMap { b -> Reacao? in
            if case .pose(let r) = b { return r } else { return nil }
        })
        #expect(Set(novas).subtracting(usadas).isEmpty, "\(Set(novas).subtracting(usadas))")
    }

    /// Ids de cada roteiro sorteado em 3000 escolhas, com uma hora por escolha ou fixa.
    private func ids(pecas: [Acessorio], hora: (Int) -> Int, mes: Int = 12, semente: UInt64 = 85) -> Set<String> {
        var g = GeradorFixo(semente: semente)
        var d = DiretorDaRaposinha(fator: 100)
        return Set((0..<3000).map { d.escolher(contexto($0, passo: 1000, hora: hora($0), pecas: pecas, mes: mes), usando: &g).id })
    }

    @Test func bocaOcupadaNaoComeNemBeija() {
        let proibidos: Set<String> = [
            "blee", "nao-fui-eu", "cafe-da-manha", "sorvete", "almoco", "onigiri", "bubble-tea", "bolhas", "pipoca",
            "chiclete", "beijo", "disfarce",
        ]
        let vistos = ids(pecas: [.pirulito], hora: { $0 % 24 })
        #expect(vistos.intersection(proibidos).isEmpty, "\(vistos.intersection(proibidos))")
        let livres = ids(pecas: [], hora: { $0 % 24 })
        #expect(proibidos.isSubset(of: livres), "\(proibidos.subtracting(livres))")
    }

    @Test func disfarceSoComRostoLivre() {
        let comOculos = ids(pecas: [.oculos], hora: { $0 % 24 })
        #expect(!comOculos.contains("disfarce") && !comOculos.contains("lupa") && !comOculos.contains("detetive"))
        let livre = ids(pecas: [], hora: { $0 % 24 })
        #expect(livre.contains("disfarce") && livre.contains("lupa") && livre.contains("detetive"))
    }

    @Test func comidaNaHoraCerta() {
        for h in [9, 20] { #expect(!ids(pecas: [], hora: { _ in h }).contains("almoco")) }
        #expect(ids(pecas: [], hora: { _ in 12 }).contains("almoco"))
        #expect(!ids(pecas: [], hora: { _ in 15 }).contains("cafe-da-manha"))
        #expect(ids(pecas: [], hora: { _ in 8 }).contains("cafe-da-manha"))
    }

    @Test func estacoes() {
        #expect(!ids(pecas: [], hora: { _ in 14 }, mes: 4).contains("sakura"))
        #expect(ids(pecas: [], hora: { _ in 14 }, mes: 10).contains("sakura"))
        #expect(!ids(pecas: [], hora: { _ in 14 }, mes: 10).contains("outono"))
        #expect(ids(pecas: [], hora: { _ in 14 }, mes: 4).contains("outono"))
    }

    @Test func gorroDePompomEProtetorDeOrelhaSaoDeFrio() {
        for peca in [Acessorio.gorroDePompom, .protetorDeOrelha] {
            #expect(ids(pecas: [peca], hora: { _ in 14 }).contains("neve"), "\(peca)")
        }
    }
}

@Suite struct DiretorComVariasPecasTests {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    private func contexto(_ i: Int, pecas: [Acessorio]) -> ContextoDoDiretor {
        ContextoDoDiretor(agora: base.addingTimeInterval(Double(i) * 1000), hora: 14, pecas: pecas, trocaPendente: false)
    }

    @Test func musicaERainhaNuncaComPecaNaCabeca() {
        var g = GeradorFixo(semente: 21)
        var d = DiretorDaRaposinha()
        for i in 0..<2000 {
            let id = d.escolher(contexto(i, pecas: [.gorroDeNatal, .oculos]), usando: &g).id
            #expect(id != "musica" && id != "rainha")
        }
    }

    @Test func voltinhaComQualquerLook() {
        var g = GeradorFixo(semente: 22)
        var d = DiretorDaRaposinha()
        #expect((0..<2000).contains { d.escolher(contexto($0, pecas: [.oculos, .lencoXadrez]), usando: &g).id == "voltinha" })
        var g2 = GeradorFixo(semente: 23)
        var d2 = DiretorDaRaposinha()
        #expect((0..<2000).contains { d2.escolher(contexto($0, pecas: [.coroa, .oculos]), usando: &g2).id == "voltinha" })
        var g3 = GeradorFixo(semente: 24)
        var d3 = DiretorDaRaposinha()
        #expect((0..<2000).contains { d3.escolher(contexto($0, pecas: [.bone, .cachecol]), usando: &g3).id == "voltinha" })
    }
}
