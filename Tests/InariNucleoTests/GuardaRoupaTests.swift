import Foundation
import Testing

@testable import InariNucleo

@Suite struct GuardaRoupaTests {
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
        #expect(Acessorio.allCases.count == 85)
        for (acessorio, arquivo) in esperado { #expect(acessorio.arquivo == arquivo) }
    }

    @Test func arquivoPorVista() {
        #expect(Acessorio.fone.arquivo(em: .perfilEsq) == "fone-de-ouvido-perfil-esq.png")
        #expect(Acessorio.coroa.arquivo(em: .costas) == "coroa-costas.png")
        #expect(Acessorio.bone.arquivo(em: .perfilDir) == "bone-perfil-dir.png")
        #expect(Acessorio.chapeuDePalha.arquivo(em: .costas) == "chapeu-de-palha-costas.png")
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

    @Test func encaixeDeCadaAcessorio() {
        let tabela: [Encaixe: [Acessorio]] = [
            .topo: [.coroa, .gorro, .gorroDeNatal, .bone, .tiara, .chapeuDeBruxa, .chapeuDeAniversario,
                    .orelhasDeCoelho, .chapeuDePalha, .folhaDeKitsune, .chapeuDeSapinho, .chapeuDeMorango, .boina,
                    .chapeuDeCozinheiro, .chapeuDeDetetive, .cartolaDeMagico, .gorroDePompom, .chapeuDePescador,
                    .aureola, .chifrinhosDeDiabinho, .capaceteDeObra, .boneDeHelice, .capeloDeFormatura,
                    .coroaDeFlores, .chapeuPanama, .gorroDeProgramador, .gorrinhoDeSaci, .bandanaNaTesta],
            .olhos: [.oculos, .oculosEscuros, .oculosDeAnoNovo, .mascaraDeCarnaval, .oculosDeCoracao,
                     .oculosDeDisfarce, .oculos3d, .oculosDeNatacao, .oculosGatinho, .monoculo, .mascaraDeDormir,
                     .tapaOlhoDePirata, .oculosDeRealidadeVirtual, .curativoNaBochecha, .adesivosDeCoracao],
            .boca: [.pirulito, .palitinhoDeChocolate, .linguaDeSogra, .bolhaDeChiclete, .bigodePostico,
                    .rosaNaBoca, .trevoNaBoca, .dentinhosDeVampiro, .narizDePalhaco],
            .orelha: [.laco, .flor, .brincoDeArgola, .prendedorDeMorango, .prendedorDeEstrela, .penaNaOrelha,
                      .lapisAtrasDaOrelha, .folhinhaDeOutono, .cerejasNaOrelha, .sininhoNaOrelha, .cataVentoNaOrelha, .lacoVerdeEAmarelo,
                      .joaninhaNaOrelha, .pulseiraDaAmizade],
            .pescoco: [.cachecol, .serpentina, .lencoXadrez, .gravataBorboleta, .bandana, .colarHavaiano, .babador,
                       .gravata, .medalhaDeOuro, .colarDePerolas, .capaDeHeroi, .cracha, .colarDeCoracao, .coleiraComPlaquinha],
            .ouvidos: [.fone, .foneDeGatinho, .protetorDeOrelha, .headsetGamer, .foneRetro],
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

    @Test func encaixesDaV17() {
        #expect(Acessorio.pirulito.encaixe == .boca)
        #expect(Acessorio.headsetGamer.encaixe == .ouvidos)
        #expect(Acessorio.coroaDeFlores.encaixe == .topo)
        #expect(Acessorio.cracha.encaixe == .pescoco)
        #expect(Acessorio.sininhoNaOrelha.encaixe == .orelha)
        #expect(Acessorio.adesivosDeCoracao.encaixe == .olhos)
        #expect(Acessorio.oculos3d.arquivo == "oculos-3d.png")
        #expect(Encaixe.allCases.allSatisfy { e in Acessorio.allCases.contains { $0.encaixe == e } })
    }

    @Test func incompativeisDaV17() {
        let boca: [Acessorio] = [
            .pirulito, .palitinhoDeChocolate, .linguaDeSogra, .bolhaDeChiclete, .bigodePostico, .rosaNaBoca,
            .trevoNaBoca, .dentinhosDeVampiro,
        ]
        let doces: [Acessorio] = [.pirulito, .rosaNaBoca, .trevoNaBoca, .linguaDeSogra]
        var pares: [(Acessorio, Acessorio)] = boca.map { (.oculosDeDisfarce, $0) }
        pares += [Acessorio.gorroDeNatal, .gorro].flatMap { g in
            [Acessorio.prendedorDeEstrela, .cerejasNaOrelha, .penaNaOrelha].map { (g, $0) }
        }
        pares += [Acessorio.prendedorDeMorango, .prendedorDeEstrela, .lapisAtrasDaOrelha, .folhinhaDeOutono,
                  .sininhoNaOrelha].map { (.foneDeGatinho, $0) }
        pares += [Acessorio.curativoNaBochecha, .adesivosDeCoracao].flatMap { a in doces.map { (a, $0) } }
        pares += [Acessorio.pirulito, .trevoNaBoca, .linguaDeSogra].map { (.monoculo, $0) }
        pares += [Acessorio.oculosDeRealidadeVirtual, .tapaOlhoDePirata, .oculosDeNatacao, .oculosGatinho,
                  .mascaraDeDormir, .oculosDeCoracao, .oculos3d, .oculosDeAnoNovo].map { ($0, .palitinhoDeChocolate) }
        for (a, b) in pares {
            #expect(!RegrasDeEncaixe.combinam(a, b), "\(a) × \(b)")
            #expect(!RegrasDeEncaixe.combinam(b, a), "\(b) × \(a)")
        }
        let combinam: [(Acessorio, Acessorio)] = [
            (.fone, .oculosDeDisfarce), (.laco, .headsetGamer), (.cachecol, .pirulito),
            (.gorroDeNatal, .sininhoNaOrelha), (.oculosEscuros, .palitinhoDeChocolate),
        ]
        for (a, b) in combinam {
            #expect(RegrasDeEncaixe.combinam(a, b), "\(a) × \(b)")
            #expect(RegrasDeEncaixe.combinam(b, a), "\(b) × \(a)")
        }
    }

    @Test func foneDaV17() {
        #expect(Acessorio.headsetGamer.ehFone)
        #expect(Acessorio.foneRetro.ehFone)
        #expect(!Acessorio.protetorDeOrelha.ehFone)
    }

    @Test func encaixesDaV18() {
        #expect(Acessorio.narizDePalhaco.encaixe == .boca)
        #expect(Acessorio.chapeuPanama.encaixe == .topo)
        #expect(Acessorio.pulseiraDaAmizade.encaixe == .orelha)
        #expect(Acessorio.coleiraComPlaquinha.encaixe == .pescoco)
        #expect(Acessorio.lacoVerdeEAmarelo.arquivo == "laco-verde-e-amarelo.png")
        #expect(Acessorio.cataVentoNaOrelha.arquivo == "cata-vento-na-orelha.png")
    }

    @Test func incompativeisDaV18() {
        let pares: [(Acessorio, Acessorio)] =
            [Acessorio.cataVentoNaOrelha, .lacoVerdeEAmarelo, .joaninhaNaOrelha, .pulseiraDaAmizade]
                .map { (.foneDeGatinho, $0) }
            + [Acessorio.oculosDeDisfarce, .oculosDeRealidadeVirtual, .mascaraDeDormir].map { (.narizDePalhaco, $0) }
        for (a, b) in pares {
            #expect(!RegrasDeEncaixe.combinam(a, b), "\(a) × \(b)")
            #expect(!RegrasDeEncaixe.combinam(b, a), "\(b) × \(a)")
        }
        let combinam: [(Acessorio, Acessorio)] = [
            (.fone, .joaninhaNaOrelha), (.gorroDeNatal, .joaninhaNaOrelha), (.colarDeCoracao, .bolhaDeChiclete),
            (.oculosDeNatacao, .narizDePalhaco), (.gorrinhoDeSaci, .laco),
        ]
        for (a, b) in combinam {
            #expect(RegrasDeEncaixe.combinam(a, b), "\(a) × \(b)")
            #expect(RegrasDeEncaixe.combinam(b, a), "\(b) × \(a)")
        }
    }
}
