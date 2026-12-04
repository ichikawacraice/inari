import Testing
@testable import InariNucleo

private func no(_ papel: String, _ titulo: String = "") -> NoDoApp { NoDoApp(papel: papel, titulo: titulo) }

/// Filhos de um cartão pendente, na ordem medida no app.
private func cartaoPendente(_ t: String) -> [NoDoApp] {
    [
        no("AXPopUpButton", t), no("AXButton", "Descartar sugestão \(t)"), no("AXPopUpButton", "Opções"),
        no("AXButton", "Fazer aqui"), no("AXButton", "Criar sessão"),
    ]
}

@Suite struct CartaoDoAppTests {
    private let doisCartoes = cartaoPendente("A") + cartaoPendente("B") + [no("AXButton", "Iniciar todas"), no("AXStaticText", "x")]

    @Test func achaOBotaoDoCartaoCerto() {
        #expect(localizarBotao(.fazerAqui, titulo: "B", em: doisCartoes) == 8)
        #expect(localizarBotao(.criarSessao, titulo: "A", em: doisCartoes) == 4)
        #expect(localizarBotao(.descartar, titulo: "A", em: doisCartoes) == 1)
    }

    @Test func tituloRepetidoNaoAcha() {
        let filhos = cartaoPendente("A") + cartaoPendente("A")
        #expect(localizarBotao(.criarSessao, titulo: "A", em: filhos) == nil)
    }

    @Test func cartaoResolvidoNaoAcha() {
        let filhos = [no("AXStaticText", "A"), no("AXStaticText", "Descartada")] + cartaoPendente("B")
        #expect(localizarBotao(.criarSessao, titulo: "A", em: filhos) == nil)
        #expect(localizarBotao(.criarSessao, titulo: "B", em: filhos) == 6)
    }

    @Test func tituloQueNaoExisteNaoAcha() {
        #expect(localizarBotao(.fazerAqui, titulo: "Z", em: doisCartoes) == nil)
    }

    @Test func regexDoGrupo() {
        #expect("1 tarefa sugerida".firstMatch(of: try! Regex(tituloDoGrupoDeSugestoes)) != nil)
        #expect("3 tarefas sugeridas".firstMatch(of: try! Regex(tituloDoGrupoDeSugestoes)) != nil)
        #expect("Tarefa sugerida".firstMatch(of: try! Regex(tituloDoGrupoDeSugestoes)) == nil)
    }

    @Test func botaoVemDaAcao() {
        #expect(BotaoDoApp(.criarSessao) == .criarSessao)
        #expect(BotaoDoApp(.fazerAqui) == .fazerAqui)
        #expect(BotaoDoApp(.descartarSugestao) == .descartar)
        #expect(BotaoDoApp(.dispensar) == nil)
    }
}
