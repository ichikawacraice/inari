import Foundation
import Testing
@testable import InariNucleo

@Suite struct ReacaoTests {
    private let base = Date(timeIntervalSince1970: 1_000)

    @Test func semPendenciaRepousa() {
        var h = HumorDaRaposinha()
        h.pendenciasMudaram(para: 0)
        #expect(h.reacao == .repouso)
    }

    @Test func comPendenciaOuve() {
        var h = HumorDaRaposinha()
        h.pendenciasMudaram(para: 1)
        #expect(h.reacao == .ouvindo)
    }

    @Test func umCliqueFazGestoDeCarinho() {
        var h = HumorDaRaposinha()
        h.clique(em: base)
        #expect(Reacao.gestosDeCarinho.contains(h.reacao))
    }

    @Test func gestosDeCarinhoSaoOsProntos() {
        #expect(Reacao.gestosDeCarinho == [.abracarCoracao, .carinho, .comemoracao, .acenarOi, .comemorarComTrofeu])
    }

    @Test func cliqueAbracaOCoracaoNaMaiorParte() {
        var gerador = GeradorFixo(semente: 7)
        var h = HumorDaRaposinha()
        var gestos: [Reacao] = []
        for s in 0..<200 {
            h.clique(em: base.addingTimeInterval(Double(s) * 13), usando: &gerador)
            gestos.append(h.reacao)
            h.animacaoTerminou()
        }
        let fracao = Double(gestos.filter { $0 == .abracarCoracao }.count) / Double(gestos.count)
        #expect(fracao >= 0.30)
        #expect(zip(gestos, gestos.dropFirst()).allSatisfy { $0 != $1 })
    }

    @Test func abracoSoltaCoracao() {
        var gerador = GeradorFixo(semente: 3)
        var h = HumorDaRaposinha()
        var numeros: [Int] = []
        for s in 0..<60 {
            h.clique(em: base.addingTimeInterval(Double(s) * 13), usando: &gerador)
            if h.reacao == .abracarCoracao {
                #expect(h.efeito?.efeito == .coracao)
                numeros.append(h.efeito?.numero ?? 0)
            }
            h.animacaoTerminou()
        }
        #expect(numeros.count >= 2)
        #expect(zip(numeros, numeros.dropFirst()).allSatisfy { $0 < $1 })
    }

    @Test(arguments: 0..<200 as Range<UInt64>)
    func cliqueSorteiaGestoDeCarinhoSemRepetir(semente: UInt64) {
        var gerador = GeradorFixo(semente: semente)
        var h = HumorDaRaposinha()
        var gestos: [Reacao] = []
        for s in 0..<40 {
            h.clique(em: base.addingTimeInterval(Double(s) * 13), usando: &gerador)
            gestos.append(h.reacao)
            h.animacaoTerminou()
        }
        #expect(gestos.allSatisfy(Reacao.gestosDeCarinho.contains))
        #expect(zip(gestos, gestos.dropFirst()).allSatisfy { $0 != $1 })
        #expect(Set(gestos) == Set(Reacao.gestosDeCarinho))
    }

    @Test func seisCliquesNoMinutoResmunga() {
        var h = HumorDaRaposinha()
        for s in [0.0, 10, 20, 30, 40, 50] { h.clique(em: base.addingTimeInterval(s)) }
        #expect(h.reacao == .resmungo)
    }

    @Test func cliquesForaDoMinutoNaoResmungam() {
        var h = HumorDaRaposinha()
        for s in [0.0, 1, 2, 3, 4, 70, 71] {
            h.clique(em: base.addingTimeInterval(s))
            #expect(h.reacao != .resmungo)
            #expect(h.fimDaBirra == nil)
        }
    }

    @Test func tresCliquesRapidosNaoResmungam() {
        var h = HumorDaRaposinha()
        for ms in [0, 200, 400] { h.clique(em: base.addingTimeInterval(Double(ms) / 1000)) }
        #expect(Reacao.gestosDeCarinho.contains(h.reacao))
    }

    @Test func terminaEVoltaABase() {
        var h = HumorDaRaposinha()
        h.pendenciasMudaram(para: 2)
        h.clique(em: base)
        #expect(Reacao.gestosDeCarinho.contains(h.reacao))
        h.animacaoTerminou()
        #expect(h.reacao == .ouvindo)
    }

    // MARK: aba da ilha (INA-F71)

    @Test func abaMudouTocaACena() {
        var h = HumorDaRaposinha()
        h.abaMudou(para: .pensar)
        #expect(h.reacao == .pensar)
    }

    @Test func abaMudouSemCenaNaoMexe() {
        var h = HumorDaRaposinha()
        h.abaMudou(para: nil)
        #expect(h.reacao == .repouso)
    }

    @Test func abaMudouComPendenciaNaoMexe() {
        var h = HumorDaRaposinha()
        h.pendenciasMudaram(para: 1)
        h.abaMudou(para: .digitando)
        #expect(h.reacao == .ouvindo)
    }

    @Test func abaMudouNaBirraNaoMexe() {
        var h = HumorDaRaposinha()
        _ = cliquesDemais(&h, inicio: base)
        let antes = h.reacao
        h.abaMudou(para: .pensar)
        #expect(h.reacao == antes)
        h.animacaoTerminou()
        #expect(h.reacao == .brava)
    }

    @Test func abaMudouComLembreteAbertoNaoMexe() {
        var h = HumorDaRaposinha()
        h.lembretesMudaram(para: [.agua])
        let antes = h.reacao
        h.abaMudou(para: .pensar)
        #expect(h.reacao == antes)
    }

    @Test func cenaDaAbaVoltaParaABase() {
        var h = HumorDaRaposinha()
        h.abaMudou(para: .pensar)
        h.animacaoTerminou()
        #expect(h.reacao == .repouso)
    }

    // MARK: birra (INA-F28)

    /// Seis cliques rápidos a partir de `inicio`; devolve o instante do último.
    private func cliquesDemais(_ h: inout HumorDaRaposinha, inicio: Date) -> Date {
        for ms in [0, 200, 400, 600, 800, 1000] { h.clique(em: inicio.addingTimeInterval(Double(ms) / 1000)) }
        return inicio.addingTimeInterval(1.0)
    }

    @Test func cliquesDemaisResmungaEFicaBrava() {
        var h = HumorDaRaposinha()
        let fim = cliquesDemais(&h, inicio: base)
        #expect(h.reacao == .resmungo)
        #expect(h.fimDaBirra == fim.addingTimeInterval(HumorDaRaposinha.duracaoDaBirra))
        #expect(HumorDaRaposinha.duracaoDaBirra == 120)
        h.animacaoTerminou()
        #expect(h.reacao == .brava)
    }

    @Test func birraIgnoraClique() {
        var h = HumorDaRaposinha()
        let fim = cliquesDemais(&h, inicio: base)
        h.clique(em: fim.addingTimeInterval(0.1))
        #expect(h.reacao == .resmungo)
        h.animacaoTerminou()
        for s in [2.0, 2.1, 2.2, 60] { h.clique(em: fim.addingTimeInterval(s)) }
        #expect(h.reacao == .brava)
        #expect(h.fimDaBirra == fim.addingTimeInterval(120))
    }

    @Test func birraAcabaAosDoisMinutos() {
        var h = HumorDaRaposinha()
        h.pendenciasMudaram(para: 1)
        let fim = cliquesDemais(&h, inicio: base)
        h.animacaoTerminou()
        h.tempoPassou(em: fim.addingTimeInterval(119))
        #expect(h.reacao == .brava)
        h.tempoPassou(em: fim.addingTimeInterval(120))
        #expect(h.reacao == .ouvindo)
        #expect(h.fimDaBirra == nil)
        h.clique(em: fim.addingTimeInterval(121))
        #expect(Reacao.gestosDeCarinho.contains(h.reacao))
    }

    @Test func cliqueDepoisDosDoisMinutosAcabaABirraSemDespertar() {
        var h = HumorDaRaposinha()
        let fim = cliquesDemais(&h, inicio: base)
        h.animacaoTerminou()
        h.clique(em: fim.addingTimeInterval(120))
        #expect(h.fimDaBirra == nil)
        #expect(Reacao.gestosDeCarinho.contains(h.reacao))
    }

    @Test func eventoNaBirraTocaEVoltaABrava() {
        var h = HumorDaRaposinha()
        let fim = cliquesDemais(&h, inicio: base)
        h.animacaoTerminou()
        h.lembretesMudaram(para: [.agua])
        #expect(h.reacao == .beberAgua)
        h.animacaoTerminou()
        #expect(h.reacao == .brava)
        h.lembretesMudaram(para: [])
        h.lembreteConfirmado()
        #expect(h.reacao == .comemoracao)
        h.animacaoTerminou()
        #expect(h.reacao == .brava)
    }

    @Test func lembreteAbertoVoltaAoLacoQuandoABirraAcaba() {
        var h = HumorDaRaposinha()
        let fim = cliquesDemais(&h, inicio: base)
        h.animacaoTerminou()
        h.lembretesMudaram(para: [.alongar])
        h.animacaoTerminou()
        #expect(h.reacao == .brava)
        h.tempoPassou(em: fim.addingTimeInterval(120))
        #expect(h.reacao == .alongar)
    }

    @Test func eventoQueTerminaDepoisDaBirraVoltaABase() {
        var h = HumorDaRaposinha()
        let fim = cliquesDemais(&h, inicio: base)
        h.animacaoTerminou()
        h.lembretesMudaram(para: [.alongar])
        h.tempoPassou(em: fim.addingTimeInterval(120))
        #expect(h.reacao == .alongar)
        h.lembretesMudaram(para: [])
        #expect(h.reacao == .repouso)
    }

    @Test func bravaETristeUsamOLacoDoKit() {
        #expect(Reacao.brava.fontes == [
            FonteDeReacao(sequencia: "brava-em-repouso", acaoDe: "resmungo", poseDaAcao: 3),
            FonteDeReacao(sequencia: "resmungo", pose: 3),
            FonteDeReacao("07-resmungo.webp"),
        ])
        #expect(Reacao.triste.fontes == [
            FonteDeReacao(sequencia: "triste-em-repouso", acaoDe: "triste", poseDaAcao: 3),
            FonteDeReacao(sequencia: "triste", pose: 3),
            FonteDeReacao("04-triste.webp"),
        ])
    }

    @Test func piscadaEhUmTrechoSoDoArquivoAntigo() {
        #expect(Reacao.piscada.fontes[2] == FonteDeReacao("01-piscada.webp", trecho: 1...14))
        #expect(Reacao.olharDeLado.movimento == .lado)
        #expect(Reacao.olharPraCima.movimento == .cima)
        #expect(Reacao.olharPraCima.fontes.map(\.arquivo) == ["v13-repouso.png", "00-repouso.png"])
        #expect(Reacao.ouvindo.fontes.allSatisfy { $0.trecho == nil })
    }

    @Test func reacoesDoAppUsamOKit() {
        let esperadas: [(Reacao, String, String)] = [
            (.ouvindo, "ouvindo", "03-ouvindo.webp"), (.carinho, "carinho", "06-carinho.webp"),
            (.resmungo, "resmungo", "07-resmungo.webp"), (.comemoracao, "comemoracao", "02-comemoracao.webp"),
            (.beberAgua, "bebendo-agua", "09-beber-agua.webp"),
            (.alongar, "levantando-e-alongando", "10-levantar-e-alongar.webp"),
        ]
        for (reacao, nome, webp) in esperadas {
            #expect(reacao.fontes.count == 2, "\(reacao)")
            #expect(reacao.fontes[0].sequencia == nome, "\(reacao)")
            #expect(reacao.fontes[1].arquivo == webp, "\(reacao)")
            #expect(reacao.fontes[1].sequencia == nil, "\(reacao)")
        }
    }

    @Test func paradasDoKitPrimeiro() {
        // A pose da ação vem do catálogo (`TocadorDeReacao.parada(reacao:)`); aqui só o PNG antigo de reserva.
        #expect(Reacao.carinho.paradas == ["06-carinho.png"])
        #expect(Reacao.ouvindo.paradas == ["03-ouvindo.png"])
        #expect(Reacao.beberAgua.paradas == ["09-beber-agua.png"])
        #expect(Reacao.alongar.paradas == ["10-levantar-e-alongar.png"])
        #expect(Reacao.inclinarCabeca.paradas == ["v13-repouso.png", "00-repouso.png"])
    }

    @Test func inclinarEhMovimento() {
        #expect(Reacao.inclinarCabeca.movimento == .inclinar)
        #expect(Reacao.inclinarCabeca.fontes.map(\.arquivo) == ["v13-repouso.png", "00-repouso.png"])
        for r in Reacao.allCases {
            #expect(!r.fontes.contains { $0.trecho == 1...47 }, "\(r)")
        }
    }

    @Test func piscadaUsaASequenciaNovaInteira() {
        #expect(Reacao.piscada.fontes[0] == FonteDeReacao(sequencia: "piscada"))
        #expect(Reacao.piscada.fontes[1] == FonteDeReacao("v13-piscada.webp"))
        #expect(Reacao.piscada.fontes[2] == FonteDeReacao("01-piscada.webp", trecho: 1...14))
    }

    @Test func recorteSoNoWebPAntigo() {
        for r in Reacao.allCases {
            for f in r.fontes where f.trecho != nil {
                #expect(!f.arquivo.hasPrefix("v13-"), "\(r): \(f.arquivo)")
            }
        }
    }

    @Test func falaRepeteCiclosAteADuracaoAntiga() {
        #expect(Reacao.duracaoDaFalaAntiga == 10)
        #expect(Reacao.falando.fontes[0].ciclos(duracaoDoCiclo: 0.6) == 17)
        #expect(Reacao.falando.fontes[1].ciclos(duracaoDoCiclo: 10) == 1)
    }

    @Test func reduzirMovimentoUsaORepousoNovo() {
        for r in [Reacao.repouso, .piscada, .falando, .olharDeLado, .olharPraCima] {
            #expect(r.paradas.first == "v13-repouso.png", "\(r)")
        }
        #expect(Reacao.piscada.paradas == ["v13-repouso.png", "01-piscada.png"])
        #expect(Reacao.falando.paradas == ["v13-repouso.png", "05-falando.png"])
    }

    @Test func cotaPertoPoeTristeNaBaseSemPendencia() {
        var h = HumorDaRaposinha()
        h.cotaMudou(perto: true)
        h.animacaoTerminou()
        #expect(h.reacao == .triste)
        h.cotaMudou(perto: false)
        #expect(h.reacao == .repouso)
    }

    @Test func pendenciaVenceATristeza() {
        var h = HumorDaRaposinha()
        h.cotaMudou(perto: true)
        h.animacaoTerminou()
        h.pendenciasMudaram(para: 1)
        #expect(h.reacao == .ouvindo)
        h.cotaMudou(perto: true)
        #expect(h.reacao == .ouvindo)
        h.pendenciasMudaram(para: 0)
        #expect(h.reacao == .triste)
    }

    @Test func beberAguaUsaArquivoProprio() {
        #expect(Reacao.beberAgua.fontes[1] == FonteDeReacao("09-beber-agua.webp"))
        #expect(Reacao.beberAgua.paradas == ["09-beber-agua.png"])
    }

    @Test func alongarEhAnimacao() {
        #expect(Reacao.alongar.fontes[1] == FonteDeReacao("10-levantar-e-alongar.webp"))
        #expect(Reacao.alongar.paradas == ["10-levantar-e-alongar.png"])
    }

    // MARK: lembretes em laço (INA-F28)

    @Test func lembreteAbertoRepeteAteFechar() {
        var h = HumorDaRaposinha()
        h.pendenciasMudaram(para: 1)
        h.lembretesMudaram(para: [.agua])
        #expect(h.reacao == .beberAgua)
        let antes = h.toque
        h.animacaoTerminou()
        #expect(h.reacao == .beberAgua)
        #expect(h.toque != antes)
        h.lembretesMudaram(para: [])
        #expect(h.reacao == .ouvindo)
    }

    @Test func doisLembretesIntercalam() {
        var h = HumorDaRaposinha()
        h.lembretesMudaram(para: [.agua, .alongar])
        var vistas = [h.reacao]
        for _ in 0..<4 {
            h.animacaoTerminou()
            vistas.append(h.reacao)
        }
        #expect(vistas == [.alongar, .beberAgua, .alongar, .beberAgua, .alongar])
    }

    @Test func lembreteNovoTocaNaHora() {
        var h = HumorDaRaposinha()
        h.lembretesMudaram(para: [.agua])
        h.lembretesMudaram(para: [.agua, .alongar])
        #expect(h.reacao == .alongar)
        h.animacaoTerminou()
        #expect(h.reacao == .beberAgua)
    }

    @Test func confirmarComemoraESaiDoLembreteConfirmado() {
        var h = HumorDaRaposinha()
        h.lembretesMudaram(para: [.agua, .alongar])
        h.lembretesMudaram(para: [.alongar])
        h.lembreteConfirmado()
        #expect(h.reacao == .comemoracao)
        h.animacaoTerminou()
        #expect(h.reacao == .alongar)
        h.animacaoTerminou()
        #expect(h.reacao == .alongar)
        h.lembretesMudaram(para: [])
        h.lembreteConfirmado()
        h.animacaoTerminou()
        #expect(h.reacao == .repouso)
    }

    @Test func cliqueNoLembreteFazCarinhoEVoltaAoLembrete() {
        var h = HumorDaRaposinha()
        h.lembretesMudaram(para: [.agua])
        h.clique(em: base)
        #expect(Reacao.gestosDeCarinho.contains(h.reacao))
        h.animacaoTerminou()
        #expect(h.reacao == .beberAgua)
    }

    @Test func poseNovaUsaASequenciaDoKit() {
        let esperadas: [(Reacao, String)] = [
            (.digitando, "digitando"), (.ampulheta, "segurando-a-ampulheta"), (.dormindo, "dormindo"),
            (.impaciente, "impaciente-tamborilando"), (.assustada, "assustada"), (.surpresa, "surpresa"),
            (.acenarTchau, "acenando-tchau"), (.cansada, "cansada-suando"), (.resmungoFalando, "resmungo-falando"),
            (.escondendo, "escondendo"), (.trocarChapeu, "trocando-de-chapeu"), (.lendoNotinha, "lendo-a-notinha"),
            (.bocejo, "bocejo"), (.cocarOrelha, "cocando-a-orelha"), (.farejar, "farejando"), (.espiar, "espiando"),
            (.pensar, "pensando"), (.ouvirMusica, "ouvindo-musica"), (.acordar, "cochilando-e-acordando"),
        ]
        for (reacao, nome) in esperadas {
            #expect(reacao.fontes.first?.sequencia == nome, "\(reacao)")
            #expect(reacao.fontes.last == FonteDeReacao("v13-repouso.png"), "\(reacao)")
            #expect(reacao.paradas == ["v13-repouso.png", "00-repouso.png"], "\(reacao)")
        }
        #expect(Reacao.impaciente.fontes[0] == FonteDeReacao(sequencia: "impaciente-tamborilando", duracaoAlvo: 3))
        #expect(Reacao.ouvirMusica.fontes[0] == FonteDeReacao(sequencia: "ouvindo-musica", duracaoAlvo: 20))
    }

    @Test func andandoSoComPasso() {
        #expect(Reacao.andando(vista: .tresQuartosDir, passo: 0.18) == "andando-dir")
        #expect(Reacao.andando(vista: .tresQuartosEsq, passo: -0.18) == "andando-esq")
        #expect(Reacao.andando(vista: .tresQuartosDir, passo: 0) == nil)
        #expect(Reacao.andando(vista: .frente, passo: 0.1) == nil)
    }

    @Test func todaReacaoDaV18TemSequencia() throws {
        let pasta = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/Inari/Recursos/raposinha")
        let catalogo = try #require(CatalogoDoKit(url: pasta.appendingPathComponent("kit/sequencias.json")))
        let novas: [Reacao] = [
            .prMergeado, .testesFalharam, .cotaAcabando, .cotaAcabou, .cotaRenovou, .perguntaNova,
            .perguntaRespondida, .sessaoTravada, .shh, .entregandoPresente, .sendoArrastada, .pousando, .boaNoite,
            .avisando, .respondeu, .piscada,
        ]
        for r in novas {
            let nome = try #require(r.fontes.first?.sequencia, "\(r)")
            #expect(catalogo[nome] != nil, "\(r): \(nome)")
        }
        #expect(Reacao.prMergeado.fontes.first?.sequencia == "pr-mergeado")
        #expect(Reacao.boaNoite.fontes.first?.sequencia == "boa-noite")
        #expect(Reacao.boaNoite.encaixesDesenhados == [.topo])
    }

    @Test func posesV15TemSequencia() {
        let esperadas: [(Reacao, String)] = [
            (.trocarAcessorio, "trocando-de-acessorio"), (.pulinho, "pulinho"), (.abracarCoracao, "abracando-coracao"),
            (.admirar, "admirando"), (.dancinha, "dancinha"), (.espreguicar, "espreguicando"),
        ]
        for (reacao, nome) in esperadas {
            #expect(reacao.fontes.first?.sequencia == nome, "\(reacao)")
            #expect(reacao.paradas == ["v13-repouso.png", "00-repouso.png"], "\(reacao)")
        }
    }

    @Test func falasCurtasUsamAFalaNovaComAlvo() {
        #expect(Reacao.avisando.fontes[0] == FonteDeReacao(sequencia: "falando-com-voce"))
        #expect(Reacao.respondeu.fontes[0] == FonteDeReacao(sequencia: "pronto"))
        #expect(Reacao.avisando.fontes[1] == FonteDeReacao("v13-fala.webp", duracaoAlvo: 2))
        #expect(Reacao.respondeu.fontes[1] == FonteDeReacao("v13-fala.webp", duracaoAlvo: 3))
        for r in [Reacao.avisando, .respondeu] {
            #expect(r.fontes[2] == FonteDeReacao("05-falando.webp"))
            #expect(r.paradas == ["v13-repouso.png", "05-falando.png"])
        }
    }

    // MARK: todas as poses, cada uma na sua hora (INA-F24)

    private func t(_ s: Double) -> Date { base.addingTimeInterval(s) }

    /// Uma vez e volta: toca `esperada` e, ao terminar, `depois`.
    private func conferirUmaVez(_ h: inout HumorDaRaposinha, _ esperada: Reacao, depois: Reacao, _ rotulo: String) {
        #expect(h.reacao == esperada, "\(rotulo)")
        h.animacaoTerminou()
        #expect(h.reacao == depois, "\(rotulo)")
    }

    @Test func turnoSumiuTiraASessaoDoTrabalho() {
        var h = HumorDaRaposinha()
        h.sinal(.pedidoEnviado(sessao: "s1"), em: t(0))
        h.animacaoTerminou()
        #expect(h.reacao == .digitando)
        h.sinal(.turnoSumiu(sessao: "s1"), em: t(1))
        #expect(h.reacao == .repouso)
    }

    @Test func prioridadeDasBases() {
        var h = HumorDaRaposinha()
        h.cotaMudou(perto: true)
        h.animacaoTerminou()
        #expect(h.reacao == .triste)
        h.sinal(.pedidoEnviado(sessao: "a"), em: t(0))
        h.animacaoTerminou()
        #expect(h.reacao == .digitando)
        h.pendenciasMudaram(para: 1)
        #expect(h.reacao == .ouvindo)
        h.esperandoNoApp(true)
        #expect(h.reacao == .ampulheta)
        h.lembretesMudaram(para: [.agua])
        h.animacaoTerminou()
        #expect(h.reacao == .beberAgua)
        h.lembretesMudaram(para: [])
        #expect(h.reacao == .ampulheta)
        let fim = cliquesDemais(&h, inicio: t(1))
        h.animacaoTerminou()
        #expect(h.reacao == .brava)
        h.tempoPassou(em: fim.addingTimeInterval(120))
        #expect(h.reacao == .ampulheta)
        h.esperandoNoApp(false)
        #expect(h.reacao == .ouvindo)
        h.pendenciasMudaram(para: 0)
        #expect(h.reacao == .digitando)
        h.sinal(.falhou(sessao: "a"), em: t(200))
        #expect(h.reacao == .triste)
        h.cotaMudou(perto: false)
        #expect(h.reacao == .repouso)
    }

    @Test func eventoVoltaABaseAtual() {
        var h = HumorDaRaposinha()
        h.avisoChegou(.permissao, em: t(0))
        #expect(h.reacao == .avisando)
        h.pendenciasMudaram(para: 1)
        #expect(h.reacao == .avisando)
        h.animacaoTerminou()
        #expect(h.reacao == .ouvindo)
        h.operador(.aprovou, em: t(5))
        h.pendenciasMudaram(para: 0)
        #expect(h.reacao == .comemoracao)
        h.animacaoTerminou()
        #expect(h.reacao == .repouso)
    }

    @Test func dormeEAcorda() {
        var h = HumorDaRaposinha()
        h.sinal(.sessaoComecou(sessao: "a"), em: t(0))
        h.animacaoTerminou()
        h.tempoPassou(em: t(599))
        #expect(h.reacao == .repouso)
        #expect(HumorDaRaposinha.tempoParaDormir == 600)
        h.tempoPassou(em: t(600))
        #expect(h.reacao == .bocejo)
        h.animacaoTerminou()
        #expect(h.reacao == .dormindo)
        h.tempoPassou(em: t(5_000))
        #expect(h.reacao == .dormindo)
        // Evento de uma vez: acorda e, ao fim, toca o evento guardado e volta à base.
        h.avisoChegou(.sessaoSugerida, em: t(5_001))
        #expect(h.reacao == .acordar)
        h.animacaoTerminou()
        #expect(h.reacao == .surpresa)
        h.animacaoTerminou()
        #expect(h.reacao == .repouso)
        // Dormiu de novo; um evento que só muda a base acorda e vai para a base nova.
        h.tempoPassou(em: t(5_001 + 600))
        h.animacaoTerminou()
        #expect(h.reacao == .dormindo)
        h.pendenciasMudaram(para: 1)
        #expect(h.reacao == .acordar)
        h.animacaoTerminou()
        #expect(h.reacao == .ouvindo)
    }

    @Test func cliqueAcordaEToca() {
        var h = HumorDaRaposinha()
        h.tempoPassou(em: t(0))
        h.tempoPassou(em: t(600))
        h.animacaoTerminou()
        #expect(h.reacao == .dormindo)
        h.clique(em: t(601))
        #expect(h.reacao == .acordar)
        h.animacaoTerminou()
        #expect(Reacao.gestosDeCarinho.contains(h.reacao))
        h.animacaoTerminou()
        #expect(h.reacao == .repouso)
    }

    @Test func lembreteAcordaEVoltaAoLaco() {
        var h = HumorDaRaposinha()
        h.tempoPassou(em: t(0))
        h.tempoPassou(em: t(600))
        h.animacaoTerminou()
        h.lembretesMudaram(para: [.agua])
        #expect(h.reacao == .acordar)
        h.animacaoTerminou()
        #expect(h.reacao == .beberAgua)
    }

    @Test func atividadeAdiaOSono() {
        var h = HumorDaRaposinha()
        h.tempoPassou(em: t(0))
        h.clique(em: t(500))
        h.animacaoTerminou()
        h.tempoPassou(em: t(1_000))
        #expect(h.reacao == .repouso)
        h.tempoPassou(em: t(1_100))
        #expect(h.reacao == .bocejo)
    }

    @Test func ocupadaNaoDorme() {
        var h = HumorDaRaposinha()
        h.tempoPassou(em: t(0))
        h.cotaMudou(perto: true)
        h.animacaoTerminou()
        h.tempoPassou(em: t(700))
        #expect(h.reacao == .triste)
        h.cotaMudou(perto: false)
        h.tempoPassou(em: t(701))
        #expect(h.reacao == .repouso)
        h.tempoPassou(em: t(1_301))
        #expect(h.reacao == .bocejo)
    }

    @Test func trabalhandoPorSessao() {
        var h = HumorDaRaposinha()
        h.sinal(.pedidoEnviado(sessao: "a"), em: t(0))
        h.sinal(.pedidoEnviado(sessao: "a"), em: t(1))
        h.sinal(.pedidoEnviado(sessao: "b"), em: t(2))
        h.animacaoTerminou()
        #expect(h.reacao == .digitando)
        h.sinal(.respondeu(sessao: "a"), em: t(3))
        #expect(h.reacao == .respondeu)
        h.animacaoTerminou()
        #expect(h.reacao == .digitando)
        h.sinal(.falhou(sessao: "b"), em: t(4))
        #expect(h.reacao == .repouso)
        h.sinal(.sessaoTerminou(sessao: "desconhecida"), em: t(5))
        #expect(h.reacao == .acenarTchau)
        h.animacaoTerminou()
        #expect(h.reacao == .repouso)
        h.sinal(.pedidoEnviado(sessao: "c"), em: t(6))
        h.sinal(.sessaoTerminou(sessao: "c"), em: t(7))
        h.animacaoTerminou()
        #expect(h.reacao == .repouso)
    }

    @Test func cansadaSoAoPassarDeDoisParaTres() {
        var h = HumorDaRaposinha()
        h.sinal(.pedidoEnviado(sessao: "a"), em: t(0))
        h.sinal(.pedidoEnviado(sessao: "b"), em: t(1))
        #expect(h.reacao != .cansada)
        h.sinal(.pedidoEnviado(sessao: "c"), em: t(2))
        #expect(h.reacao == .cansada)
        h.animacaoTerminou()
        #expect(h.reacao == .digitando)
        h.sinal(.pedidoEnviado(sessao: "d"), em: t(3))
        #expect(h.reacao == .digitando)
        h.sinal(.pedidoEnviado(sessao: "c"), em: t(4))
        #expect(h.reacao == .digitando)
        for s in ["a", "b", "c"] { h.sinal(.falhou(sessao: s), em: t(5)) }
        #expect(h.reacao == .digitando)
        h.sinal(.pedidoEnviado(sessao: "e"), em: t(6))
        h.sinal(.pedidoEnviado(sessao: "f"), em: t(7))
        #expect(h.reacao == .cansada)
    }

    @Test func respostaComPendenciaSoTiraASessao() {
        var h = HumorDaRaposinha()
        h.sinal(.pedidoEnviado(sessao: "a"), em: t(0))
        h.animacaoTerminou()
        h.pendenciasMudaram(para: 1)
        h.sinal(.respondeu(sessao: "a"), em: t(1))
        #expect(h.reacao == .ouvindo)
        h.pendenciasMudaram(para: 0)
        #expect(h.reacao == .repouso)
    }

    @Test(arguments: [
        (Pendencia.Tipo.permissao, Reacao.avisando), (.pergunta, .avisando), (.sessaoParada, .impaciente),
        (.turnoFalhou, .assustada), (.sessaoSugerida, .surpresa),
    ])
    func avisoToca(tipo: Pendencia.Tipo, esperada: Reacao) {
        var h = HumorDaRaposinha()
        h.avisoChegou(tipo, em: t(0))
        conferirUmaVez(&h, esperada, depois: .repouso, "\(tipo)")
    }

    @Test func umaVezPorLinhaDaTabela() {
        var h = HumorDaRaposinha()
        h.sinal(.sessaoComecou(sessao: "a"), em: t(0))
        conferirUmaVez(&h, .acenarOi, depois: .repouso, "início")
        h.sinal(.sessaoTerminou(sessao: "a"), em: t(1))
        conferirUmaVez(&h, .acenarTchau, depois: .repouso, "fim")
        h.sinal(.respondeu(sessao: "a"), em: t(2))
        conferirUmaVez(&h, .respondeu, depois: .repouso, "Stop")
        h.operador(.aprovou, em: t(3))
        conferirUmaVez(&h, .comemoracao, depois: .repouso, "aprovar")
        h.operador(.negou, em: t(4))
        conferirUmaVez(&h, .resmungoFalando, depois: .repouso, "negar")
        h.operador(.dispensou, em: t(5))
        conferirUmaVez(&h, .escondendo, depois: .repouso, "dispensar")
        h.contaTrocou(em: t(6))
        conferirUmaVez(&h, .trocarChapeu, depois: .repouso, "conta")
        h.ilhaAbriu(comAvisos: true, em: t(7))
        conferirUmaVez(&h, .lendoNotinha, depois: .repouso, "ilha")
        h.ilhaAbriu(comAvisos: false, em: t(8))
        #expect(h.reacao == .repouso)
    }

    @Test func eventoNaBirraVoltaABrava() {
        var h = HumorDaRaposinha()
        let fim = cliquesDemais(&h, inicio: t(0))
        h.animacaoTerminou()
        h.avisoChegou(.turnoFalhou, em: fim.addingTimeInterval(1))
        #expect(h.reacao == .assustada)
        h.animacaoTerminou()
        #expect(h.reacao == .brava)
    }

    @Test func esperandoNoAppPoeAmpulheta() {
        var h = HumorDaRaposinha()
        h.esperandoNoApp(true)
        #expect(h.reacao == .ampulheta)
        h.esperandoNoApp(false)
        #expect(h.reacao == .repouso)
    }

    @Test func tocarDeNovoMudaOToque() {
        var h = HumorDaRaposinha()
        h.avisoChegou(.permissao, em: t(0))
        let primeiro = h.toque
        h.avisoChegou(.permissao, em: t(1))
        #expect(h.toque != primeiro)
    }

    /// A ilha abre sozinha logo depois do aviso: a fala do aviso não é cortada pela notinha (revisão, achado 1).
    @Test func ilhaAbrindoSozinhaNaoCortaOAviso() {
        var h = HumorDaRaposinha()
        h.pendenciasMudaram(para: 1)
        h.avisoChegou(.permissao, em: t(1))
        h.ilhaAbriu(comAvisos: true, em: t(1))
        #expect(h.reacao == .avisando)
        h.animacaoTerminou()
        h.ilhaAbriu(comAvisos: true, em: t(5))
        #expect(h.reacao == .lendoNotinha)
    }

    /// Esc no meio do turno: sem Stop, a sessão sai do "trabalhando" quando fica parada esperando (achado 2).
    @Test func sessaoParadaDeixaDeTrabalhar() {
        var h = HumorDaRaposinha()
        h.sinal(.pedidoEnviado(sessao: "a"), em: t(0))
        #expect(h.reacao == .digitando)
        h.sinal(.ficouParada(sessao: "a"), em: t(1))
        #expect(h.reacao == .repouso)
    }

    /// Laço do kit sem `duracaoAlvo` nunca termina: toda reação de roteiro em laço precisa de prazo.
    @Test func lacoDeRoteiroTerminaSozinho() throws {
        let pasta = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/Inari/Recursos/raposinha")
        let catalogo = try #require(CatalogoDoKit(url: pasta.appendingPathComponent("kit/sequencias.json")))
        for roteiro in CatalogoDeRoteiros.todos {
            for batida in roteiro.batidas {
                guard case .pose(let r) = batida, let fonte = r.fontes.first, let nome = fonte.sequencia,
                    let sequencia = catalogo[nome], sequencia.laco
                else { continue }
                #expect(fonte.duracaoAlvo != nil, "\(roteiro.id)/\(r)")
            }
        }
    }

    @Test func todoArquivoExiste() {
        let pasta = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/Inari/Recursos/raposinha")
        let catalogo = CatalogoDoKit(url: pasta.appendingPathComponent("kit/sequencias.json"))
        for r in Reacao.allCases {
            for fonte in r.fontes {
                if let nome = fonte.sequencia {
                    let sequencia = catalogo?[nome]
                    #expect(sequencia != nil, "\(nome)")
                    for q in (sequencia?.quadros ?? []) + (sequencia?.entrada?.quadros ?? []) {
                        let u = pasta.appendingPathComponent("kit/\(nome)/\(q)")
                        #expect(FileManager.default.fileExists(atPath: u.path), "\(nome)/\(q)")
                    }
                } else {
                    #expect(FileManager.default.fileExists(atPath: pasta.appendingPathComponent(fonte.arquivo).path), "\(fonte.arquivo)")
                }
            }
            for nome in r.paradas {
                #expect(FileManager.default.fileExists(atPath: pasta.appendingPathComponent(nome).path), "\(nome)")
            }
        }
    }
}

/// SplitMix64: sorteio repetível para o teste da agenda.
struct GeradorFixo: RandomNumberGenerator {
    private var estado: UInt64
    init(semente: UInt64) { estado = semente }
    mutating func next() -> UInt64 {
        estado &+= 0x9E37_79B9_7F4A_7C15
        var z = estado
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

@Suite struct CenasDeAbaTests {
    private static let catalogo = CatalogoDoKit(
        url: URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/Inari/Recursos/raposinha/kit/sequencias.json"))

    /// Laço do kit sem `duracaoAlvo` nunca chama `animacaoTerminou`: a raposinha ficaria presa na cena.
    @Test func cenaDeAbaTerminaSozinha() throws {
        let catalogo = try #require(Self.catalogo)
        for cena in Reacao.cenasDeAba {
            let fonte = try #require(cena.fontes.first, "\(cena)")
            let nome = try #require(fonte.sequencia, "\(cena)")
            let sequencia = try #require(catalogo[nome], "\(cena)")
            #expect(!sequencia.laco || fonte.duracaoAlvo != nil, "\(cena) fica presa no laço \(nome)")
        }
    }
}
