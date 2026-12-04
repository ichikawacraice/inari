import Foundation
import Testing

@testable import InariNucleo

@Suite struct DiretorDaRaposinhaTests {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    private func contexto(_ i: Int, passo: TimeInterval = 10, hora: Int = 14, acessorio: Acessorio? = nil, troca: Bool = false) -> ContextoDoDiretor {
        ContextoDoDiretor(agora: base.addingTimeInterval(Double(i) * passo), hora: hora, acessorio: acessorio, trocaPendente: troca)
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
            let r = d.escolher(contexto(i, acessorio: .oculos), usando: &g)
            for b in r.batidas {
                if case .vista(let v, _, _) = b { #expect(v.mostraAcessorio, "\(r.id)") }
            }
        }
    }

    @Test func musicaPoeOFoneSoSemFone() {
        var g = GeradorFixo(semente: 6)
        var d = DiretorDaRaposinha()
        for i in 0..<2000 { #expect(d.escolher(contexto(i, acessorio: .fone), usando: &g).id != "musica") }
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

    @Test func catalogoTem24RoteirosComIdsUnicos() {
        #expect(CatalogoDeRoteiros.todos.count == 24)
        #expect(Set(CatalogoDeRoteiros.todos.map(\.id)).count == 24)
    }
}
