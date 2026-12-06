import Foundation
import Testing

@testable import InariNucleo

@Suite struct GuardaRoupaTests {
    private let todas = Set(Acessorio.allCases)

    private func calendario() -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return c
    }

    private func data(hora: Int) -> Date {
        calendario().date(from: DateComponents(year: 2027, month: 3, day: 15, hour: hora, minute: 30))!
    }

    @Test func sorteioNuncaRepeteOLookAtual() {
        let agora = data(hora: 14)
        for semente in 0..<200 {
            var g = GeradorFixo(semente: UInt64(semente))
            let a = GuardaRoupa.sortear(
                em: agora, atual: LookDoDia(acessorio: .fone, ate: agora), calendario: calendario(),
                disponiveis: todas, fator: 1, usando: &g)
            #expect(a.pecas != [.fone])
            let b = GuardaRoupa.sortear(
                em: agora, atual: LookDoDia(acessorio: nil, ate: agora), calendario: calendario(),
                disponiveis: todas, fator: 1, usando: &g)
            #expect(!b.pecas.isEmpty)
        }
    }

    @Test func gorroSoDeNoite() {
        var g = GeradorFixo(semente: 7)
        var tarde = Set<Acessorio>()
        var noite = Set<Acessorio>()
        for _ in 0..<300 {
            tarde.formUnion(
                GuardaRoupa.sortear(
                    em: data(hora: 14), atual: nil, calendario: calendario(), disponiveis: todas, fator: 1, usando: &g
                ).pecas)
            noite.formUnion(
                GuardaRoupa.sortear(
                    em: data(hora: 23), atual: nil, calendario: calendario(), disponiveis: todas, fator: 1, usando: &g
                ).pecas)
        }
        #expect(!tarde.contains(.gorro))
        #expect(noite.contains(.gorro))
    }

    @Test func duracaoEntreDuasECincoHoras() {
        let agora = data(hora: 14)
        var g = GeradorFixo(semente: 3)
        for _ in 0..<200 {
            let l = GuardaRoupa.sortear(em: agora, atual: nil, calendario: calendario(), disponiveis: todas, fator: 1, usando: &g)
            let d = l.ate.timeIntervalSince(agora)
            #expect(d >= 7200 && d <= 18000)
            let r = GuardaRoupa.sortear(em: agora, atual: nil, calendario: calendario(), disponiveis: todas, fator: 10, usando: &g)
            let dr = r.ate.timeIntervalSince(agora)
            #expect(dr >= 720 && dr <= 1800)
        }
    }

    @Test func fatorMenorQueUmViraUm() {
        let agora = data(hora: 14)
        var g = GeradorFixo(semente: 5)
        for _ in 0..<50 {
            let l = GuardaRoupa.sortear(em: agora, atual: nil, calendario: calendario(), disponiveis: todas, fator: 0.1, usando: &g)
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
            .oculosDeAnoNovo: "oculos-de-ano-novo.png", .mascaraDeCarnaval: "mascara-de-carnaval.png",
            .serpentina: "serpentina.png", .orelhasDeCoelho: "orelhas-de-coelho.png",
            .chapeuDePalha: "chapeu-de-palha.png", .lencoXadrez: "lenco-xadrez.png",
            .oculosDeCoracao: "oculos-de-coracao.png",
        ]
        #expect(Acessorio.allCases.count == 21)
        for (acessorio, arquivo) in esperado { #expect(acessorio.arquivo == arquivo) }
    }

    @Test func arquivoPorVista() {
        #expect(Acessorio.fone.arquivo(em: .perfilEsq) == "fone-de-ouvido-perfil-esq.png")
        #expect(Acessorio.coroa.arquivo(em: .costas) == "coroa-costas.png")
        #expect(Acessorio.bone.arquivo(em: .perfilDir) == "bone-perfil-dir.png")
        #expect(Acessorio.chapeuDePalha.arquivo(em: .costas) == nil)
        #expect(Acessorio.chapeuDePalha.arquivo(em: .tresQuartosDir) == "chapeu-de-palha.png")
        #expect(Acessorio.bone.arquivo(em: .tresQuartosEsq) == "bone.png")
        #expect(Acessorio.gorro.arquivo(em: .frente) == "gorro-de-dormir.png")
        #expect(Acessorio.fone.temTodasAsVistas)
        #expect(Acessorio.foneDeGatinho.temTodasAsVistas)
    }

    @Test func foneDeGatinhoEhFone() {
        #expect(Acessorio.fone.ehFone)
        #expect(Acessorio.foneDeGatinho.ehFone)
        #expect(!Acessorio.oculos.ehFone)
    }

    private func dia(_ ano: Int, _ mes: Int, _ dia: Int, hora: Int) -> Date {
        calendario().date(from: DateComponents(year: ano, month: mes, day: dia, hour: hora, minute: 0))!
    }

    @Test func lookSempreValido() {
        for mes in 1...12 {
            for hora in [3, 14] {
                let agora = dia(2027, mes, 15, hora: hora)
                var g = GeradorFixo(semente: UInt64(mes * 100 + hora))
                var atual = LookDoDia(pecas: [], ate: agora)
                for _ in 0..<300 {
                    let l = GuardaRoupa.sortear(
                        em: agora, atual: atual, calendario: calendario(), disponiveis: todas, fator: 1,
                        usando: &g)
                    #expect(RegrasDeEncaixe.valido(l.pecas))
                    #expect(l.pecas.allSatisfy(todas.contains))
                    #expect(l.pecas != atual.pecas)
                    atual = l
                }
            }
        }
    }

    @Test func dezembroSempreComGorroDeNatal() {
        let agora = dia(2026, 12, 10, hora: 14)
        var g = GeradorFixo(semente: 21)
        var atual = LookDoDia(pecas: [], ate: agora)
        var maisDeUma = false, cachecol = false, oculos = false
        for _ in 0..<500 {
            let l = GuardaRoupa.sortear(
                em: agora, atual: atual, calendario: calendario(), disponiveis: todas, fator: 1, usando: &g)
            #expect(l.pecas.contains(.gorroDeNatal))
            #expect(l.pecas != atual.pecas)
            if l.pecas.count > 1 { maisDeUma = true }
            if l.pecas.contains(.cachecol) { cachecol = true }
            if l.pecas.contains(.oculos) { oculos = true }
            atual = l
        }
        #expect(maisDeUma && cachecol && oculos)
    }

    @Test func dataSemArteCaiNoComum() {
        let agora = dia(2026, 12, 10, hora: 14)
        let sem = todas.subtracting([.gorroDeNatal])
        var g = GeradorFixo(semente: 4)
        for _ in 0..<300 {
            let l = GuardaRoupa.sortear(
                em: agora, atual: nil, calendario: calendario(), disponiveis: sem, fator: 1, usando: &g)
            #expect(!l.pecas.contains(.gorroDeNatal))
        }
    }

    @Test func foraDeDataSemPecasDeData() {
        let agora = dia(2027, 3, 15, hora: 14)
        let proibidas: Set<Acessorio> = [
            .gorroDeNatal, .chapeuDeBruxa, .cachecol, .gorro, .oculosDeAnoNovo, .mascaraDeCarnaval,
            .serpentina, .orelhasDeCoelho, .chapeuDePalha, .lencoXadrez, .oculosDeCoracao,
        ]
        var g = GeradorFixo(semente: 11)
        var vistas = Set<Acessorio>()
        var maisDeUma = false
        for _ in 0..<2000 {
            let l = GuardaRoupa.sortear(
                em: agora, atual: nil, calendario: calendario(), disponiveis: todas, fator: 1, usando: &g)
            #expect(Set(l.pecas).isDisjoint(with: proibidas))
            vistas.formUnion(l.pecas)
            if l.pecas.count > 1 { maisDeUma = true }
        }
        #expect(vistas.contains(.bone))
        #expect(maisDeUma)
    }

    @Test func soComArte() {
        let disponiveis: Set<Acessorio> = [.fone, .oculos, .bone]
        var g = GeradorFixo(semente: 8)
        for _ in 0..<500 {
            let l = GuardaRoupa.sortear(
                em: dia(2027, 3, 15, hora: 14), atual: nil, calendario: calendario(),
                disponiveis: disponiveis, fator: 1, usando: &g)
            #expect(Set(l.pecas).isSubset(of: disponiveis))
        }
    }

    @Test func poolVazioNaoTrava() {
        var g = GeradorFixo(semente: 2)
        let l = GuardaRoupa.sortear(
            em: dia(2027, 3, 15, hora: 14), atual: LookDoDia(pecas: [], ate: Date()),
            calendario: calendario(), disponiveis: [], fator: 1, usando: &g)
        #expect(l.pecas.isEmpty)
    }

    @Test func sorteioEstavel() {
        let agora = dia(2026, 12, 10, hora: 14)
        var g1 = GeradorFixo(semente: 99)
        var g2 = GeradorFixo(semente: 99)
        let a = GuardaRoupa.sortear(
            em: agora, atual: nil, calendario: calendario(), disponiveis: todas, fator: 1, usando: &g1)
        let b = GuardaRoupa.sortear(
            em: agora, atual: nil, calendario: calendario(), disponiveis: todas, fator: 1, usando: &g2)
        #expect(a == b)
    }

    @Test func namoradosComPecaDaData() {
        let agora = dia(2027, 6, 12, hora: 14)
        var g = GeradorFixo(semente: 6)
        var atual: LookDoDia?
        for _ in 0..<300 {
            let l = GuardaRoupa.sortear(
                em: agora, atual: atual, calendario: calendario(), disponiveis: todas, fator: 1, usando: &g)
            #expect(l.pecas.contains(.oculosDeCoracao))
            atual = l
        }
    }

    @Test func encaixeDeCadaAcessorio() {
        let tabela: [Encaixe: [Acessorio]] = [
            .topo: [.coroa, .gorro, .gorroDeNatal, .bone, .tiara, .chapeuDeBruxa, .chapeuDeAniversario,
                    .orelhasDeCoelho, .chapeuDePalha],
            .olhos: [.oculos, .oculosEscuros, .oculosDeAnoNovo, .mascaraDeCarnaval, .oculosDeCoracao],
            .orelha: [.laco, .flor],
            .pescoco: [.cachecol, .serpentina, .lencoXadrez],
            .ouvidos: [.fone, .foneDeGatinho],
        ]
        var vistos = 0
        for (encaixe, pecas) in tabela {
            for peca in pecas { #expect(peca.encaixe == encaixe); vistos += 1 }
        }
        #expect(vistos == Acessorio.allCases.count)
        #expect(Encaixe.allCases == [.pescoco, .boca, .olhos, .ouvidos, .topo, .orelha])
    }

    @Test func regrasDeEncaixe() {
        #expect(RegrasDeEncaixe.combinam(.gorroDeNatal, .oculos))
        #expect(RegrasDeEncaixe.combinam(.chapeuDeBruxa, .cachecol))
        #expect(RegrasDeEncaixe.combinam(.fone, .laco))
        #expect(!RegrasDeEncaixe.combinam(.oculos, .oculosEscuros))
        #expect(!RegrasDeEncaixe.combinam(.fone, .bone))
        #expect(!RegrasDeEncaixe.combinam(.gorroDeNatal, .flor))
        #expect(!RegrasDeEncaixe.combinam(.flor, .gorro))
        #expect(!RegrasDeEncaixe.combinam(.laco, .foneDeGatinho))
        for a in Acessorio.allCases {
            #expect(!RegrasDeEncaixe.combinam(a, a))
            for b in Acessorio.allCases {
                #expect(RegrasDeEncaixe.combinam(a, b) == RegrasDeEncaixe.combinam(b, a))
            }
        }
        #expect(RegrasDeEncaixe.valido([]))
        #expect(RegrasDeEncaixe.valido([.oculos, .coroa]))
        #expect(RegrasDeEncaixe.valido([.oculos, .coroa, .laco]))
        #expect(!RegrasDeEncaixe.valido([.oculos, .coroa, .laco, .cachecol]))
        #expect(!RegrasDeEncaixe.valido([.fone, .bone]))
    }

    @Test func quantidadeFavorecePoucas() {
        let agora = dia(2026, 3, 10, hora: 14)
        var g = GeradorFixo(semente: 42)
        var contagem = [0, 0, 0, 0]
        let total = 3000
        for _ in 0..<total {
            let l = GuardaRoupa.sortear(
                em: agora, atual: nil, calendario: calendario(), disponiveis: todas, fator: 1, usando: &g)
            #expect(l.pecas.count <= 3)
            #expect(RegrasDeEncaixe.valido(l.pecas))
            if l.pecas.count <= 3 { contagem[l.pecas.count] += 1 }
        }
        let fr = contagem.map { Double($0) / Double(total) }
        #expect((0.20...0.40).contains(fr[0]))
        #expect((0.30...0.50).contains(fr[1]))
        #expect((0.12...0.28).contains(fr[2]))
        #expect((0.04...0.16).contains(fr[3]))
    }

    @Test func lookVazioNaoRepeteVazio() {
        let agora = dia(2026, 3, 10, hora: 14)
        var g = GeradorFixo(semente: 17)
        let vazio = LookDoDia(pecas: [], ate: agora)
        for _ in 0..<500 {
            let l = GuardaRoupa.sortear(
                em: agora, atual: vazio, calendario: calendario(), disponiveis: todas, fator: 1, usando: &g)
            #expect(!l.pecas.isEmpty)
        }
    }

    @Test func naDataAte3ComAPecaDaData() {
        let agora = dia(2026, 12, 15, hora: 14)
        var g = GeradorFixo(semente: 33)
        var tamanhos = Set<Int>()
        for _ in 0..<1000 {
            let l = GuardaRoupa.sortear(
                em: agora, atual: nil, calendario: calendario(), disponiveis: todas, fator: 1, usando: &g)
            #expect(l.pecas.contains(.gorroDeNatal))
            #expect((1...3).contains(l.pecas.count))
            #expect(RegrasDeEncaixe.valido(l.pecas))
            tamanhos.insert(l.pecas.count)
        }
        #expect(tamanhos == [1, 2, 3])
    }

    @Test func vestindoTiraOQueNaoCombina() {
        #expect(RegrasDeEncaixe.vestindo(.fone, sobre: [.gorroDeNatal, .oculos]) == [.oculos, .fone])
        #expect(
            RegrasDeEncaixe.vestindo(.coroa, sobre: [.cachecol, .oculos]) == [.cachecol, .oculos, .coroa])
        #expect(RegrasDeEncaixe.ordenado([.coroa, .laco, .oculos]) == [.oculos, .coroa, .laco])
    }

    @Test func lookAntigoAbre() throws {
        func ler(_ json: String) throws -> LookDoDia {
            let d = JSONDecoder()
            d.dateDecodingStrategy = .iso8601
            return try d.decode(LookDoDia.self, from: Data(json.utf8))
        }
        #expect(try ler(#"{"acessorio":"fone","ate":"2027-01-01T00:00:00Z"}"#).pecas == [.fone])
        #expect(try ler(#"{"ate":"2027-01-01T00:00:00Z"}"#).pecas == [])
        #expect(try ler(#"{"pecas":["gorroDeNatal","oculos"],"ate":"2027-01-01T00:00:00Z"}"#).pecas == [.oculos, .gorroDeNatal])
    }

    @Test func gravarECarregarComVariasPecas() throws {
        let pasta = FileManager.default.temporaryDirectory
            .appendingPathComponent("guarda-roupa-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: pasta) }
        let url = pasta.appendingPathComponent("raposinha.json")
        let look = LookDoDia(pecas: [.gorroDeNatal, .oculos], ate: Date(timeIntervalSince1970: 1_800_000_000))
        #expect(look.pecas == [.oculos, .gorroDeNatal])
        try GuardaRoupa.gravar(look, em: url)
        let lido = GuardaRoupa.carregar(url)
        #expect(lido == look)
        #expect(lido?.pecas == [.oculos, .gorroDeNatal])
        let texto = String(decoding: try Data(contentsOf: url), as: UTF8.self)
        #expect(!texto.contains("\"acessorio\""))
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
