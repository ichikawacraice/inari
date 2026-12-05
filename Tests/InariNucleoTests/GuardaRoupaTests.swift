import Foundation
import Testing

@testable import InariNucleo

@Suite struct GuardaRoupaTests {
    private func calendario() -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return c
    }

    private func data(hora: Int) -> Date {
        calendario().date(from: DateComponents(year: 2026, month: 12, day: 4, hour: hora, minute: 30))!
    }

    @Test func sorteioNuncaRepeteOLookAtual() {
        let agora = data(hora: 14)
        for semente in 0..<200 {
            var g = GeradorFixo(semente: UInt64(semente))
            let a = GuardaRoupa.sortear(
                em: agora, atual: LookDoDia(acessorio: .fone, ate: agora), calendario: calendario(),
                fator: 1, usando: &g)
            #expect(a.acessorio != .fone)
            let b = GuardaRoupa.sortear(
                em: agora, atual: LookDoDia(acessorio: nil, ate: agora), calendario: calendario(),
                fator: 1, usando: &g)
            #expect(b.acessorio != nil)
        }
    }

    @Test func gorroSoDeNoite() {
        var g = GeradorFixo(semente: 7)
        var tarde = Set<Acessorio?>()
        var noite = Set<Acessorio?>()
        for _ in 0..<300 {
            tarde.insert(
                GuardaRoupa.sortear(
                    em: data(hora: 14), atual: nil, calendario: calendario(), fator: 1, usando: &g
                ).acessorio)
            noite.insert(
                GuardaRoupa.sortear(
                    em: data(hora: 23), atual: nil, calendario: calendario(), fator: 1, usando: &g
                ).acessorio)
        }
        #expect(!tarde.contains(.gorro))
        #expect(noite.contains(.gorro))
    }

    @Test func duracaoEntreDuasECincoHoras() {
        let agora = data(hora: 14)
        var g = GeradorFixo(semente: 3)
        for _ in 0..<200 {
            let l = GuardaRoupa.sortear(em: agora, atual: nil, calendario: calendario(), fator: 1, usando: &g)
            let d = l.ate.timeIntervalSince(agora)
            #expect(d >= 7200 && d <= 18000)
            let r = GuardaRoupa.sortear(em: agora, atual: nil, calendario: calendario(), fator: 10, usando: &g)
            let dr = r.ate.timeIntervalSince(agora)
            #expect(dr >= 720 && dr <= 1800)
        }
    }

    @Test func fatorMenorQueUmViraUm() {
        let agora = data(hora: 14)
        var g = GeradorFixo(semente: 5)
        for _ in 0..<50 {
            let l = GuardaRoupa.sortear(em: agora, atual: nil, calendario: calendario(), fator: 0.1, usando: &g)
            #expect(l.ate.timeIntervalSince(agora) <= 18000)
        }
    }

    @Test func vencidoNaHora() {
        let ate = Date(timeIntervalSince1970: 1_800_000_000)
        let l = LookDoDia(acessorio: .coroa, ate: ate)
        #expect(l.vencido(em: ate))
        #expect(!l.vencido(em: ate.addingTimeInterval(-1)))
    }

    @Test func arquivosDosAcessorios() {
        let esperado: [Acessorio: String] = [
            .fone: "fone-de-ouvido.png", .oculos: "oculos-de-leitura.png", .coroa: "coroa.png",
            .gorro: "gorro-de-dormir.png", .gorroDeNatal: "gorro-de-natal.png",
            .oculosEscuros: "oculos-escuros.png", .laco: "laco-na-orelha.png",
            .cachecol: "cachecol.png", .flor: "flor-na-orelha.png", .bone: "bone.png",
            .tiara: "tiara-de-estrelas.png", .chapeuDeBruxa: "chapeu-de-bruxa.png",
            .chapeuDeAniversario: "chapeu-de-aniversario.png", .foneDeGatinho: "fone-de-gatinho.png",
        ]
        #expect(Acessorio.allCases.count == 14)
        for (acessorio, arquivo) in esperado { #expect(acessorio.arquivo == arquivo) }
    }

    @Test func arquivoPorVista() {
        #expect(Acessorio.fone.arquivo(em: .perfilEsq) == "fone-de-ouvido-perfil-esq.png")
        #expect(Acessorio.coroa.arquivo(em: .costas) == "coroa-costas.png")
        #expect(Acessorio.bone.arquivo(em: .perfilDir) == nil)
        #expect(Acessorio.bone.arquivo(em: .tresQuartosEsq) == "bone.png")
        #expect(Acessorio.gorro.arquivo(em: .frente) == "gorro-de-dormir.png")
        #expect(Acessorio.fone.temTodasAsVistas)
        #expect(!Acessorio.foneDeGatinho.temTodasAsVistas)
    }

    @Test func foneDeGatinhoEhFone() {
        #expect(Acessorio.fone.ehFone)
        #expect(Acessorio.foneDeGatinho.ehFone)
        #expect(!Acessorio.oculos.ehFone)
    }

    @Test func sazonais() {
        func sortear(mes: Int, hora: Int) -> Set<Acessorio?> {
            let agora = calendario().date(
                from: DateComponents(year: 2026, month: mes, day: 15, hour: hora, minute: 0))!
            var g = GeradorFixo(semente: 11)
            var vistos = Set<Acessorio?>()
            for _ in 0..<2000 {
                vistos.insert(
                    GuardaRoupa.sortear(em: agora, atual: nil, calendario: calendario(), fator: 1, usando: &g)
                        .acessorio)
            }
            return vistos
        }
        let dezembro = sortear(mes: 12, hora: 12)
        #expect(dezembro.contains(.gorroDeNatal))
        #expect(!dezembro.contains(.chapeuDeBruxa))
        #expect(!dezembro.contains(.cachecol))
        let marco = sortear(mes: 3, hora: 12)
        for proibido in [Acessorio.gorroDeNatal, .chapeuDeBruxa, .cachecol, .gorro] {
            #expect(!marco.contains(proibido))
        }
        #expect(sortear(mes: 10, hora: 12).contains(.chapeuDeBruxa))
        #expect(sortear(mes: 7, hora: 12).contains(.cachecol))
        #expect(marco.contains(.bone))
    }

    @Test func gravarECarregarIdaEVolta() throws {
        let pasta = FileManager.default.temporaryDirectory
            .appendingPathComponent("guarda-roupa-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: pasta) }
        let url = pasta.appendingPathComponent("raposinha.json")
        #expect(GuardaRoupa.carregar(url) == nil)

        let look = LookDoDia(acessorio: .oculos, ate: Date(timeIntervalSince1970: 1_800_000_000))
        try GuardaRoupa.gravar(look, em: url)
        #expect(GuardaRoupa.carregar(url) == look)

        let vazio = LookDoDia(acessorio: nil, ate: Date(timeIntervalSince1970: 1_800_003_600))
        try GuardaRoupa.gravar(vazio, em: url)
        #expect(GuardaRoupa.carregar(url) == vazio)

        try Data("lixo{".utf8).write(to: url)
        #expect(GuardaRoupa.carregar(url) == nil)
    }
}
