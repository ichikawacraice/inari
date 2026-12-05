import Foundation
import Testing
@testable import InariNucleo

@Suite struct ResumoDoTurnoTests {
    /// Fala real da orquestradora, anonimizada: tabela, links para sessões, crases e negrito.
    @Test func tabelaLinksECrasesSomemDoResumo() {
        let texto = """
            O sino laranja entrou na `develop` (PR #55, **F46**). Ele aparece no seu app quando a próxima prova devolver o app. Depois disso abri três donas.

            | Item | O quê |
            |---|---|
            | [F51](#local_6f7f3d3a) | Aviso de sessão travada. |
            | [F52](#local_4258e320) | Resumo no cartão. |
            """
        let r = resumirTurno(texto)
        #expect(r.resumo == "O sino laranja entrou na develop (PR #55, F46). Ele aparece no seu app quando a próxima prova devolver o app.")
        #expect(r.pergunta == nil)
        #expect(r.legivel.contains("F51 · Aviso de sessão travada."))
        #expect(!r.legivel.contains("|---"))
    }

    @Test func perguntaNoFimViraDestaque() {
        let texto = "Corrigi o corte da sombra e o gate passou. Falta só a prova no app.\n\nPosso abrir o PR agora?"
        let r = resumirTurno(texto)
        #expect(r.resumo == "Corrigi o corte da sombra e o gate passou. Falta só a prova no app.")
        #expect(r.pergunta == "Posso abrir o PR agora?")
    }

    @Test func mensagemQueEhSoAPerguntaNaoRepete() {
        let r = resumirTurno("Quer que eu **mergeie** o PR?")
        #expect(r.pergunta == "Quer que eu mergeie o PR?")
        #expect(r.resumo.isEmpty)
    }

    @Test func perguntaNoMeioNaoEhDestaque() {
        let r = resumirTurno("Por que caiu? Porque o hook expirou. Já reiniciei o app.")
        #expect(r.pergunta == nil)
    }

    @Test func introducaoComCodigoNaoDeixaResumoVazio() {
        let texto = "Primeira linha da saída:\n\n```\nswift-driver version: 1.120.5\n```"
        let r = resumirTurno(texto)
        #expect(r.resumo == "Primeira linha da saída: swift-driver version: 1.120.5")
        #expect(r.legivel == "Primeira linha da saída:\n\nswift-driver version: 1.120.5")
    }

    @Test func listaETituloViramFrases() {
        let texto = "## Feito\n\n- Testes verdes.\n- Build ok.\n\nNada mais."
        #expect(resumirTurno(texto).resumo == "Testes verdes. Build ok.")
    }

    @Test func textoLongoCortaComReticencias() {
        let frase = String(repeating: "palavra ", count: 60) + "fim."
        let r = resumirTurno(frase)
        #expect(r.resumo.count <= 240)
        #expect(r.resumo.hasSuffix("…"))
    }

    // MARK: - Transcript

    @Test func ultimaFalaDoPrincipalIgnoraFerramentaESubagente() throws {
        let linhas = [
            #"{"type":"assistant","message":{"content":[{"type":"text","text":"antiga"}]}}"#,
            #"{"type":"user","message":{"content":"oi"}}"#,
            #"{"type":"assistant","message":{"content":[{"type":"thinking","thinking":"x"},{"type":"text","text":"Pronto. "},{"type":"text","text":"Tudo verde."}]}}"#,
            #"{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Bash"}]}}"#,
            #"{"type":"assistant","isSidechain":true,"message":{"content":[{"type":"text","text":"do subagente"}]}}"#,
            "linha quebrada",
        ]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("f52-\(UUID().uuidString).jsonl")
        try linhas.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(ultimaMensagemDoTranscript(url.path) == "Pronto. Tudo verde.")
    }

    /// O turno novo só usou ferramentas: a fala do turno anterior não vale para ele.
    @Test func falaDeTurnoAnteriorNaoConta() throws {
        let linhas = [
            #"{"type":"assistant","message":{"content":[{"type":"text","text":"antiga"}]}}"#,
            #"{"type":"user","message":{"content":"oi"}}"#,
            #"{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Bash"}]}}"#,
            #"{"type":"user","message":{"content":[{"type":"tool_result","content":"ok"}]}}"#,
        ]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("f52-\(UUID().uuidString).jsonl")
        try linhas.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(ultimaMensagemDoTranscript(url.path) == nil)
    }

    @Test func transcriptAusenteDaNil() {
        #expect(ultimaMensagemDoTranscript(nil) == nil)
        #expect(ultimaMensagemDoTranscript("/nao/existe.jsonl") == nil)
    }
}
