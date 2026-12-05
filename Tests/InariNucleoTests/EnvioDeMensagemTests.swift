import Foundation
import Testing
@testable import InariNucleo

@Suite struct EnvioDeMensagemTests {
    private let uuid = "0a1b2c3d-4e5f-6789-abcd-ef0123456789"
    private var sessao: String { "local_\(uuid)" }

    @Test func linkSoDeSessaoValida() {
        #expect(linkSeguroDaSessao(sessao) == URL(string: "claude://claude.ai/epitaxy/\(sessao)"))
        #expect(linkSeguroDaSessao("local_../x") == nil)
        #expect(linkSeguroDaSessao("abc") == nil)
        #expect(linkSeguroDaSessao("") == nil)
        #expect(linkSeguroDaSessao("local_\(uuid)/x") == nil)
        #expect(linkSeguroDaSessao("local_\(uuid)\n") == nil)
    }

    @Test func urlDaMesmaSessaoServe() {
        #expect(mostraSessao(urlDaTela: "https://claude.ai/epitaxy/\(sessao)", sessaoDoApp: sessao))
    }

    @Test func urlDeOutraSessaoNaoServe() {
        let outra = "local_0a1b2c3d-4e5f-6789-abcd-ef0123456780"
        #expect(!mostraSessao(urlDaTela: "https://claude.ai/epitaxy/\(outra)", sessaoDoApp: sessao))
        #expect(!mostraSessao(urlDaTela: "https://claude.ai/epitaxy/\(sessao)0", sessaoDoApp: sessao))
        #expect(!mostraSessao(urlDaTela: "https://claude.ai/epitaxy/\(sessao)", sessaoDoApp: outra))
        #expect(!mostraSessao(urlDaTela: "https://evil.com/epitaxy/\(sessao)", sessaoDoApp: sessao))
        #expect(!mostraSessao(urlDaTela: "http://claude.ai/epitaxy/\(sessao)", sessaoDoApp: sessao))
        #expect(!mostraSessao(urlDaTela: "https://claude.ai/epitaxy/\(sessao)", sessaoDoApp: "abc"))
        #expect(!mostraSessao(urlDaTela: "lixo", sessaoDoApp: sessao))
    }

    @Test func rascunhoNaoEscreve() {
        #expect(campoVazio("\n"))
        #expect(campoVazio(" \n "))
        #expect(campoVazio(""))
        #expect(!campoVazio("oi"))
    }

    @Test func voltaSoParaConversa() {
        #expect(linkDeVolta(urlDaTela: "https://claude.ai/epitaxy/\(sessao)") == URL(string: "claude://claude.ai/epitaxy/\(sessao)"))
        #expect(linkDeVolta(urlDaTela: "https://claude.ai/new") == nil)
        #expect(linkDeVolta(urlDaTela: "https://evil.com/epitaxy/\(sessao)") == nil)
        #expect(linkDeVolta(urlDaTela: "https://claude.ai/epitaxy/local_x") == nil)
    }

    @Test func constantesDoCampo() {
        #expect(tituloDoCampoDeMensagem == "Prompt")
        #expect(titulosDoBotaoEnviar == ["Enviar", "Send"])
    }
}
