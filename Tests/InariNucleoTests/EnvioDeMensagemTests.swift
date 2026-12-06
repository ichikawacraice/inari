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

    private actor BaseContadora: EnviaMensagem {
        private var emCurso = 0
        private(set) var maximo = 0

        func enviar(_ texto: String, para sessaoDoApp: String) async -> ResultadoDoEnvio {
            emCurso += 1
            maximo = max(maximo, emCurso)
            try? await Task.sleep(for: .milliseconds(20))
            emCurso -= 1
            return .enviou
        }
    }

    @Test func envioEmSerieNaoSobrepoe() async {
        let base = BaseContadora()
        let serie = EnvioEmSerie(base)
        async let a = serie.enviar("um", para: sessao)
        async let b = serie.enviar("dois", para: sessao)
        let (ra, rb) = await (a, b)
        #expect(ra == .enviou)
        #expect(rb == .enviou)
        #expect(await base.maximo == 1)
    }

    /// Base cujo primeiro envio fica preso até `soltar()`; conta os envios feitos.
    private actor BasePresa: EnviaMensagem {
        private(set) var enviados: [String] = []
        private var preso: CheckedContinuation<Void, Never>?
        private(set) var solto = false
        private var avisoDeEntrada: AsyncStream<Void>.Continuation?

        func avisarEntrada(_ c: AsyncStream<Void>.Continuation) { avisoDeEntrada = c }
        func soltar() {
            solto = true
            preso?.resume()
            preso = nil
        }

        func enviar(_ texto: String, para sessaoDoApp: String) async -> ResultadoDoEnvio {
            enviados.append(texto)
            avisoDeEntrada?.yield()
            if enviados.count == 1, !solto { await withCheckedContinuation { preso = $0 } }
            return .enviou
        }
    }

    /// A2-5: a retomada desligada enquanto um envio esperava a fila ainda mandava a mensagem. A condição vale
    /// na saída da fila, logo antes do envio.
    @Test func envioNaFilaNaoSaiSeACondicaoCaiu() async {
        let base = BasePresa()
        let (entradas, aviso) = AsyncStream.makeStream(of: Void.self)
        await base.avisarEntrada(aviso)
        let serie = EnvioEmSerie(base)
        async let primeiro = serie.enviar("manual", para: sessao)
        for await _ in entradas { break } // o primeiro já está no envio, preso
        // A condição vale enquanto o primeiro está preso e cai quando ele sai: conferida na entrada da fila daria
        // verdadeiro, na saída dá falso.
        async let segundo = serie.enviar("retomada", para: sessao, se: { await !base.solto })
        // Só dá tempo de uma conferência na entrada aparecer; o conserto passa com ou sem esta espera.
        try? await Task.sleep(for: .milliseconds(200))
        await base.soltar()
        #expect(await primeiro == .enviou)
        #expect(await segundo == nil)
        #expect(await base.enviados == ["manual"])
    }

    @Test func mensagensDoEnvio() {
        #expect(mensagemDoEnvio(.enviou) == nil)
        #expect(mensagemDoEnvio(.semPermissao) == "Sem permissão de Acessibilidade: responda no app.")
        #expect(mensagemDoEnvio(.rascunho) == "Há um rascunho na sessão: responda no app.")
        #expect(mensagemDoEnvio(.ocupado) == "Você estava digitando no Claude: tente de novo.")
        #expect(mensagemDoEnvio(.naoAchou) == "Não achei a sessão no app: responda por lá.")
        #expect(mensagemDoEnvio(.sessaoInvalida) == "Esta sessão não aceita resposta pela ilha.")
    }
}
