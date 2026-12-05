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
}
