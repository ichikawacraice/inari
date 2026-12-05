import Foundation
import Testing
@testable import InariNucleo

@Suite struct IdiomaTests {
    @Test func sistemaEmPortuguesEscolhePortugues() {
        #expect(Idioma.doSistema(["pt-BR"]) == .portugues)
        #expect(Idioma.doSistema(["pt-PT"]) == .portugues)
    }

    @Test func sistemaEmInglesOuOutroEscolheIngles() {
        #expect(Idioma.doSistema(["en-US"]) == .ingles)
        #expect(Idioma.doSistema(["fr-FR"]) == .ingles)
        #expect(Idioma.doSistema([]) == .ingles)
    }

    @Test func primeiraLinguaConhecidaVence() {
        #expect(Idioma.doSistema(["fr-FR", "pt-BR"]) == .portugues)
        #expect(Idioma.doSistema(["de", "en-GB", "pt-BR"]) == .ingles)
    }

    @Test func escolhaNosAjustesVenceOSistema() {
        #expect(PreferenciaDeIdioma.ingles.efetivo(preferidos: ["pt-BR"]) == .ingles)
        #expect(PreferenciaDeIdioma.portugues.efetivo(preferidos: ["en-US"]) == .portugues)
        #expect(PreferenciaDeIdioma.automatico.efetivo(preferidos: ["en-US"]) == .ingles)
        #expect(PreferenciaDeIdioma.automatico.efetivo(preferidos: ["pt-BR"]) == .portugues)
    }

    @Test func escolhaPersisteNosAjustes() throws {
        var ajustes = AjustesDoInari()
        ajustes.idioma = .ingles
        let dados = try JSONEncoder().encode(ajustes)
        #expect(try JSONDecoder().decode(AjustesDoInari.self, from: dados).idioma == .ingles)
    }

    @Test func ajustesAntigosSemIdiomaFicamAutomatico() throws {
        let ajustes = try JSONDecoder().decode(AjustesDoInari.self, from: Data(#"{"som": false}"#.utf8))
        #expect(ajustes.idioma == .automatico)
        #expect(ajustes.som == false)
    }

    @Test func trSegueOIdiomaForcado() {
        #expect(IdiomaDoApp.$forcado.withValue(.ingles) { tr("Olá", "Hello") } == "Hello")
        #expect(IdiomaDoApp.$forcado.withValue(.portugues) { tr("Olá", "Hello") } == "Olá")
    }

    @Test func cartaoSaiEmIngles() {
        let p = Pendencia(
            id: UUID(), tipo: .permissao, sessao: "s1", sessaoDoApp: nil, pasta: "/Users/x/proj",
            evento: EventoDeHook(
                nome: "PermissionRequest", sessao: "s1", pasta: "/Users/x/proj", ferramenta: "Bash",
                entrada: .objeto(["command": .texto("swift test")]), ultimaMensagem: nil),
            criadaEm: Date(), expiraEm: nil, soltoNoApp: true, produto: .claude)
        let ingles = IdiomaDoApp.$forcado.withValue(.ingles) { cartao(de: p) }
        #expect(ingles.titulo == "Run command")
        #expect(ingles.nota == "Waiting for you in the Claude app")
        let portugues = IdiomaDoApp.$forcado.withValue(.portugues) { cartao(de: p) }
        #expect(portugues.titulo == "Rodar comando")
        #expect(portugues.nota == "Esperando você no app do Claude")
    }

    @Test func sessaoSaiEmIngles() {
        let ingles = IdiomaDoApp.$forcado.withValue(.ingles) {
            (
                EstadoDaSessao.esperando.rotulo, esteira("execucao").map(\.nome), duracaoLegivel(3900),
                duracaoLegivel(30), abreviarTokens(50_500_000), textoDePorcento(4.2), textoDeBytes(Int64(21.3 * 1024 * 1024 * 1024))
            )
        }
        #expect(ingles.0 == "waiting for you")
        #expect(ingles.1 == ["planning", "execution", "review", "PR", "delivered"])
        #expect(ingles.2 == "1 h 5 min")
        #expect(ingles.3 == "less than 1 min")
        #expect(ingles.4 == "50.5 M")
        #expect(ingles.5 == "4.2%")
        #expect(ingles.6 == "21.3 GB")
        #expect(EstadoDaSessao.esperando.rotulo == "esperando você")
        #expect(esteira("execucao").map(\.nome).first == "planejamento")
        #expect(abreviarTokens(50_500_000) == "50,5 M")
    }

    /// O valor gravado no arquivo do kit é contrato (docs/contratos.md): não muda com o idioma.
    @Test func respostaGravadaNoKitFicaEmPortugues() {
        IdiomaDoApp.$forcado.withValue(.ingles) {
            #expect(respostaPadraoDoKit == "Sim, siga a recomendação.")
            let aviso = CartaoDaCaixa(
                id: "a", origem: "", titulo: "t", corpo: "", seNaoDecidir: nil, recomendacao: nil,
                projeto: nil, resposta: .aviso, criadoEm: nil, expiraEm: nil)
            #expect(respostaDaRecomendacao(aviso) == "Ciente")
        }
    }

    /// Sistema em francês: a reserva do pacote (textos do próprio macOS) é a mesma do app, inglês.
    @Test func reservaDoPacoteEIngles() throws {
        let raiz = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let dados = try Data(contentsOf: raiz.appending(path: "scripts/Info.plist"))
        let plist = try #require(try PropertyListSerialization.propertyList(from: dados, format: nil) as? [String: Any])
        #expect(plist["CFBundleDevelopmentRegion"] as? String == "en")
    }

    /// A janela da cota é chave ("semana") até a hora de mostrar: trocar o idioma não mistura línguas no cartão.
    @Test func janelaDaCotaFicaChave() {
        let linha = LinhaDeConta(
            id: "a", nome: "A", ativa: true, podeTrocar: false, cincoHoras: "", semana: "",
            leitura: "", semLeitura: false, usoCincoHoras: 10, usoSemana: 90)
        #expect(IdiomaDoApp.$forcado.withValue(.ingles) { linha.maiorCota?.rotulo } == "semana")
        #expect(IdiomaDoApp.$forcado.withValue(.ingles) { rotuloDaJanela("semana") } == "week")
    }

    /// Inglês com hora de 24 h, como o resto do app.
    @Test func localeDoInglesUsa24h() {
        #expect(Idioma.ingles.locale.hourCycle == .zeroToTwentyThree)
        #expect(Idioma.ingles.locale.language.languageCode == .english)
    }

    /// As etapas do kit chegam como chave ("execucao") e saem com o nome da esteira.
    @Test func nomeDaEtapaTraduz() {
        #expect(IdiomaDoApp.$forcado.withValue(.ingles) { nomeDaEtapa("execucao") } == "execution")
        #expect(IdiomaDoApp.$forcado.withValue(.portugues) { nomeDaEtapa("execucao") } == "execução")
        #expect(nomeDaEtapa("outra") == "outra")
    }
}
