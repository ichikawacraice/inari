import Foundation
import Testing
@testable import InariNucleo

private func pendencia(
    _ tipo: Pendencia.Tipo, nome: String = "PermissionRequest", ferramenta: String? = nil,
    entrada: ValorJSON? = nil, ultimaMensagem: String? = nil, sessaoDoApp: String? = nil
) -> Pendencia {
    Pendencia(
        id: UUID(), tipo: tipo, sessao: "s1", sessaoDoApp: sessaoDoApp, pasta: "/Users/x/proj",
        evento: EventoDeHook(
            nome: nome, sessao: "s1", pasta: "/Users/x/proj", ferramenta: ferramenta,
            entrada: entrada, ultimaMensagem: ultimaMensagem),
        criadaEm: Date(), expiraEm: nil)
}

@Suite struct ModeloDeCartaoTests {
    @Test func cartaoDePermissaoMostraOComando() {
        let c = cartao(de: pendencia(.permissao, ferramenta: "Bash", entrada: .objeto(["command": .texto("git push")])))
        #expect(c.cabecalho == "proj")
        #expect(c.titulo == "Rodar comando")
        #expect(c.corpo == "git push")
        #expect(c.corpoCompleto == "git push")
        #expect(c.acoes == [.permitir, .negar, .abrirNoClaude])
    }

    @Test func comandoLongoNaoSePerde() {
        let longo = String(repeating: "a", count: 2000)
        let c = cartao(de: pendencia(.permissao, ferramenta: "Bash", entrada: .objeto(["command": .texto(longo)])))
        #expect(c.corpo.count <= 240)
        #expect(c.corpo.hasSuffix("…"))
        #expect(c.corpoCompleto == longo)
        #expect(c.acoes.contains(.permitir))
    }

    @Test func ferramentaSemComando() {
        let e = cartao(de: pendencia(.permissao, ferramenta: "Edit", entrada: .objeto(["file_path": .texto("/a/b.swift")])))
        #expect(e.titulo == "Editar arquivo")
        #expect(e.corpo == "/a/b.swift")
        let w = cartao(de: pendencia(.permissao, ferramenta: "WebFetch", entrada: .objeto(["url": .texto("https://x.dev")])))
        #expect(w.titulo == "Abrir página")
        #expect(w.corpo == "https://x.dev")

        let d = cartao(de: pendencia(.permissao, ferramenta: "Foo", entrada: .objeto(["b": .numero(1), "a": .texto("x")])))
        #expect(d.titulo == "Foo")
        #expect(d.corpoCompleto.contains("\"a\" : \"x\""))
        #expect(d.corpoCompleto.range(of: "\"a\"")!.lowerBound < d.corpoCompleto.range(of: "\"b\"")!.lowerBound)
        #expect(d.corpo == d.corpoCompleto)
    }

    @Test func cartaoDePergunta() {
        func q(_ t: String, _ multi: Bool) -> ValorJSON {
            .objeto([
                "question": .texto(t), "header": .texto("H"), "multiSelect": .booleano(multi),
                "options": .lista([
                    .objeto(["label": .texto("A"), "description": .texto("a")]),
                    .objeto(["label": .texto("B"), "description": .texto("b")]),
                ]),
            ])
        }
        let c = cartao(de: pendencia(
            .pergunta, nome: "PreToolUse", ferramenta: "AskUserQuestion",
            entrada: .objeto(["questions": .lista([q("Q1", false), q("Q2", true)])])))
        #expect(c.perguntas.count == 2)
        #expect(c.perguntas[0] == Pergunta(texto: "Q1", opcoes: ["A", "B"], multipla: false))
        #expect(c.perguntas[1].multipla)
        #expect(c.acoes == [.responder, .abrirNoClaude])
    }

    @Test func cartaoDeSessaoParada() {
        let sem = cartao(de: pendencia(.sessaoParada, nome: "Stop"))
        #expect(sem.titulo == "Esperando você")
        #expect(sem.corpo == "A sessão terminou o turno.")
        #expect(sem.acoes == [.abrirNoClaude, .dispensar])
        let longa = String(repeating: "z", count: 500)
        let com = cartao(de: pendencia(.sessaoParada, nome: "Stop", ultimaMensagem: longa))
        #expect(com.corpo.count == 240 && com.corpo.hasSuffix("…"))
        #expect(com.corpoCompleto == longa)
    }

    @Test func cartaoDeTurnoFalhou() {
        let c = cartao(de: pendencia(.turnoFalhou, nome: "StopFailure"))
        #expect(c.titulo == "O turno falhou")
        #expect(c.acoes == [.abrirNoClaude, .dispensar])
    }

    @Test func linkSoParaIdLocal() {
        #expect(linkDaSessao("local_abc") == URL(string: "claude://claude.ai/epitaxy/local_abc"))
        #expect(linkDaSessao(nil) == nil)
        #expect(linkDaSessao("abc") == nil)
        #expect(cartao(de: pendencia(.sessaoParada, nome: "Stop", sessaoDoApp: "local_abc")).link != nil)
    }

    @Test func multiplaEscolhaJunta() {
        #expect(respostas(de: ["Q": ["A", "B"]]) == ["Q": "A, B"])
    }
}
