import Foundation
import Testing
@testable import InariNucleo

private func pendencia(
    _ tipo: Pendencia.Tipo, nome: String = "PermissionRequest", ferramenta: String? = nil,
    entrada: ValorJSON? = nil, ultimaMensagem: String? = nil, sessaoDoApp: String? = nil,
    sessao: String = "s1", soltoNoApp: Bool = false, produto: Produto = .claude
) -> Pendencia {
    Pendencia(
        id: UUID(), tipo: tipo, sessao: sessao, sessaoDoApp: sessaoDoApp, pasta: "/Users/x/proj",
        evento: EventoDeHook(
            nome: nome, sessao: sessao, pasta: "/Users/x/proj", ferramenta: ferramenta,
            entrada: entrada, ultimaMensagem: ultimaMensagem),
        criadaEm: Date(), expiraEm: nil, soltoNoApp: soltoNoApp, produto: produto)
}

@Suite struct ModeloDeCartaoTests {
    private func comSugestao(_ comando: String, regra: String?, soltoNoApp: Bool = false) -> Pendencia {
        var p = pendencia(.permissao, ferramenta: "Bash", entrada: .objeto(["command": .texto(comando)]), soltoNoApp: soltoNoApp)
        p.evento.sugestoes = regra.map {
            .lista([.objeto([
                "type": .texto("addRules"),
                "rules": .lista([.objeto(["toolName": .texto("Bash"), "ruleContent": .texto($0)])]),
                "behavior": .texto("allow"),
                "destination": .texto("localSettings"),
            ])])
        }
        return p
    }

    @Test func cartaoDeSessaoTravada() {
        var p = pendencia(.sessaoTravada, nome: "PostToolUse", ferramenta: "Bash")
        p.motivoDoTravamento = .semProgresso(minutos: 10)
        let c = cartao(de: p, tituloDaSessao: "Migrar o cofre")
        #expect(c.titulo == "Sessão travada?")
        #expect(c.cabecalho == "Migrar o cofre")
        #expect(c.corpo == "Nenhum passo novo há 10 min.")
        #expect(c.acoes == [.abrirNoClaude, .dispensar])
    }

    @Test func permissaoComSempre() {
        let c = cartao(de: comSugestao("swift test --help", regra: "swift test *"))
        #expect(c.acoes == [.permitir, .negar, .permitirSempre, .abrirNoClaude])
        #expect(c.regraSempre == "Sempre permitir grava Bash(swift test *) em .claude/settings.local.json — vale no projeto inteiro, em todos os worktrees")
        #expect(c.regraSempreArriscada == false)
    }

    @Test func permissaoComSempreArriscado() {
        let c = cartao(de: comSugestao("git push origin x", regra: "git push *"))
        #expect(c.acoes.contains(.permitirSempre))
        #expect(c.regraSempreArriscada == true)
    }

    @Test func permissaoSemSempre() {
        let c = cartao(de: comSugestao("swift test", regra: nil))
        #expect(c.acoes == [.permitir, .negar, .abrirNoClaude])
        #expect(c.regraSempre == nil)
        let solto = cartao(de: comSugestao("swift test --help", regra: "swift test *", soltoNoApp: true))
        #expect(!solto.acoes.contains(.permitirSempre))
        #expect(solto.regraSempre == nil)
    }

    @Test func cartaoDoCodexTemLinkEProduto() {
        let c = cartao(de: pendencia(.permissao, ferramenta: "Bash", entrada: .objeto(["command": .texto("ls")]), sessao: "019e1c44-0d65-7162-9a1b-3c4d5e6f7a8b", produto: .codex))
        #expect(c.produto == .codex)
        #expect(c.link == URL(string: "codex://threads/019e1c44-0d65-7162-9a1b-3c4d5e6f7a8b"))
        // UUIDv7: o começo é o relógio (igual em toda sessão de ~4,6 h); o fim é aleatório.
        #expect(c.cabecalho == "proj · 6f7a8b")
    }

    @Test func cartaoSoltoDoCodexDizCodex() {
        let c = cartao(de: pendencia(.permissao, ferramenta: "Bash", soltoNoApp: true, produto: .codex))
        #expect(c.nota == "Esperando você no app do Codex")
    }

    /// A pergunta do Codex só se responde no app: o cartão mostra o texto e as opções, sem Responder.
    @Test func perguntaDoCodexMostraTextoEOpcoes() {
        let entrada: ValorJSON = .objeto(["questions": .lista([.objeto(["title": .texto("A ou B?"), "options": .lista([.texto("A"), .texto("B")])])])])
        let c = cartao(de: pendencia(.pergunta, nome: "PostToolUse", ferramenta: "request_user_input_async", entrada: entrada, produto: .codex))
        #expect(c.titulo == "Pergunta")
        #expect(c.corpoCompleto == "A ou B?\nA · B")
        #expect(c.perguntas.isEmpty)
        #expect(c.acoes == [.abrirNoClaude, .dispensar])
    }

    @Test func cartaoDoClaudeSegueIgual() {
        let c = cartao(de: pendencia(.permissao, ferramenta: "Bash", sessaoDoApp: "local_abc"))
        #expect(c.produto == .claude)
        #expect(c.link == URL(string: "claude://claude.ai/epitaxy/local_abc"))
    }

    @Test func cartaoDePermissaoMostraOComando() {
        let c = cartao(de: pendencia(.permissao, ferramenta: "Bash", entrada: .objeto(["command": .texto("git push")])))
        #expect(c.cabecalho == "proj · s1")
        #expect(c.titulo == "Rodar comando")
        #expect(c.corpo == "git push")
        #expect(c.corpoCompleto == "git push")
        #expect(c.acoes == [.permitir, .negar, .abrirNoClaude])
    }

    @Test func permissaoDeIniciarSessaoMostraTituloEModelo() {
        let titulo = "INA-F13 · Sessão sugerida vira cartão na ilha"
        let com = cartao(de: pendencia(.permissao, ferramenta: "mcp__ccd_session__start_session", entrada: .objeto([
            "title": .texto(titulo), "model": .texto("claude-opus-5-5"), "effort": .texto("medium"),
            "background": .texto("contexto longo"),
        ])))
        #expect(com.titulo == "Iniciar sessão")
        #expect(com.corpo == "\(titulo)\nOpus 5.5 · esforço médio")
        #expect(com.corpoCompleto.hasPrefix(com.corpo + "\n\n"))
        #expect(com.corpoCompleto.contains("contexto longo"))
        let sem = cartao(de: pendencia(.permissao, ferramenta: "mcp__ccd_session__start_session", entrada: .objeto([
            "title": .texto("X"),
        ])))
        #expect(sem.corpo == "X\nmodelo padrão")
        #expect(nomeLegivelDoModelo("claude-fable-5-2") == "Fable 5.2")
        #expect(nomeLegivelDoModelo("claude-sonnet-4-5-20250929") == "Sonnet 4.5")
        #expect(nomeLegivelDoModelo("gpt-x") == "gpt-x")
    }

    @Test func pedidoSoltoSoAbreOuDispensa() {
        let entrada: ValorJSON = .objeto(["command": .texto("git push")])
        let vivo = cartao(de: pendencia(.permissao, ferramenta: "Bash", entrada: entrada))
        let solto = cartao(de: pendencia(.permissao, ferramenta: "Bash", entrada: entrada, soltoNoApp: true))
        #expect(solto.acoes == [.abrirNoClaude, .dispensar])
        #expect(solto.nota == "Esperando você no app do Claude")
        #expect(solto.titulo == vivo.titulo)
        #expect(vivo.nota == nil)
        let pergunta = cartao(de: pendencia(
            .pergunta, nome: "PreToolUse", ferramenta: "AskUserQuestion",
            entrada: .objeto(["questions": .lista([.objeto(["question": .texto("Qual?")])])]), soltoNoApp: true))
        #expect(pergunta.acoes == [.abrirNoClaude, .dispensar])
        #expect(pergunta.perguntas.isEmpty)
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
        #expect(com.destaque == nil)
    }

    /// INA-F52: resumo limpo, a pergunta final em destaque e o texto legível no "Ver tudo".
    @Test func sessaoParadaResumeEDestacaAPergunta() {
        let fala = "Corrigi o **corte** da sombra em `IlhaView`. O gate passou.\n\n```\nswift test\n```\n\nPosso abrir o PR?"
        let c = cartao(de: pendencia(.sessaoParada, nome: "Notification", ultimaMensagem: fala))
        #expect(c.corpo == "Corrigi o corte da sombra em IlhaView. O gate passou.")
        #expect(c.destaque == "Posso abrir o PR?")
        #expect(c.corpoCompleto == "Corrigi o **corte** da sombra em `IlhaView`. O gate passou.\n\nswift test\n\nPosso abrir o PR?")
    }

    /// INA-F56: só a sessão do Claude com id de app válido aceita resposta; as rápidas vêm da fala.
    @Test func sessaoParadaAceitaRespostaSoNoClaudeComIdValido() {
        let id = "local_0a1b2c3d-4e5f-6789-abcd-ef0123456789"
        let fala = "Terminei.\n\nPosso mergear?"
        let c = cartao(de: pendencia(.sessaoParada, nome: "Stop", ultimaMensagem: fala, sessaoDoApp: id))
        #expect(c.aceitaResposta)
        #expect(c.respostasRapidas == ["Sim", "Não"])
        let semFala = cartao(de: pendencia(.sessaoParada, nome: "Stop", sessaoDoApp: id))
        #expect(semFala.aceitaResposta && semFala.respostasRapidas.isEmpty)
        let codex = cartao(de: pendencia(
            .sessaoParada, nome: "Stop", ultimaMensagem: fala, sessaoDoApp: "local_abc", produto: .codex))
        #expect(!codex.aceitaResposta && codex.respostasRapidas.isEmpty)
        let semApp = cartao(de: pendencia(.sessaoParada, nome: "Stop", ultimaMensagem: fala))
        #expect(!semApp.aceitaResposta && semApp.respostasRapidas.isEmpty)
        #expect(Desfecho.enviado.rotulo == "Enviado")
    }

    @Test func cartaoDeSessaoSugerida() {
        let entrada: ValorJSON = .objeto(["title": .texto("Migrar o cofre"), "initiation": .texto("offer")])
        let c = cartao(de: pendencia(
            .sessaoSugerida, nome: "PreToolUse", ferramenta: "mcp__ccd_session__start_session", entrada: entrada))
        #expect(c.titulo == "Sessão sugerida")
        #expect(c.corpo == "Migrar o cofre")
        #expect(c.acoes == [.abrirNoClaude, .dispensar])
    }

    @Test func cartaoDePedidoNoApp() {
        let c = cartao(de: pendencia(
            .pedidoNoApp, nome: "PreToolUse", ferramenta: "mcp__computer-use__request_full_control", entrada: .objeto([:])))
        #expect(c.titulo == "Pedido esperando no app Claude")
        #expect(c.corpo == "Assumir o controle da tela")
        #expect(c.acoes == [.abrirNoClaude, .dispensar])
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

    @Test func variasLinhasCurtasOferecemVerTudo() {
        let dez = (1...10).map { "echo \($0)" }.joined(separator: "\n")
        let c = cartao(de: pendencia(.permissao, ferramenta: "Bash", entrada: .objeto(["command": .texto(dez)])))
        #expect(c.corpo != c.corpoCompleto)
        #expect(c.corpo.split(whereSeparator: \.isNewline).count <= 6)
        #expect(c.corpo.hasSuffix("…"))
        #expect(c.corpoCompleto == dez)
        let seis = (1...6).map { "echo \($0)" }.joined(separator: "\n")
        let s = cartao(de: pendencia(.permissao, ferramenta: "Bash", entrada: .objeto(["command": .texto(seis)])))
        #expect(s.corpo == s.corpoCompleto)
    }

    @Test func cabecalhoTemPastaESessao() {
        let app = cartao(de: pendencia(
            .permissao, ferramenta: "Bash", entrada: .objeto(["command": .texto("git push")]),
            sessaoDoApp: "local_4b640684-aaaa", sessao: "9f8e7d6c-bbbb"))
        #expect(app.cabecalho == "proj · 4b6406")
        #expect(app.dica.contains("/Users/x/proj"))
        #expect(app.dica.contains("local_4b640684-aaaa"))
        let terminal = cartao(de: pendencia(
            .permissao, ferramenta: "Bash", entrada: .objeto(["command": .texto("git push")]), sessao: "9f8e7d6c-bbbb"))
        #expect(terminal.cabecalho == "proj · 9f8e7d")
        #expect(terminal.dica.contains("9f8e7d6c-bbbb"))
        // Duas sessões no mesmo projeto pedindo o mesmo comando não ficam iguais.
        #expect(app.cabecalho != terminal.cabecalho)
    }

    @Test func cabecalhoMostraOTituloDaSessaoQuandoHa() {
        let p = pendencia(
            .permissao, ferramenta: "Bash", entrada: .objeto(["command": .texto("git push")]),
            sessaoDoApp: "local_993c7e00-aaaa")
        #expect(cartao(de: p, tituloDaSessao: "INA-F9 · Ilha na tela certa").cabecalho == "INA-F9 · Ilha na tela certa")
        // O id segue na dica, para quem precisa dele.
        #expect(cartao(de: p, tituloDaSessao: "INA-F9 · Ilha na tela certa").dica.contains("local_993c7e00-aaaa"))
        #expect(cartao(de: p, tituloDaSessao: nil).cabecalho == "proj · 993c7e")
    }

    @Test func editarEEscreverMostramOConteudo() {
        let w = cartao(de: pendencia(.permissao, ferramenta: "Write", entrada: .objeto([
            "file_path": .texto("/a/b.swift"), "content": .texto("let x = 1"),
        ])))
        #expect(w.corpo == "/a/b.swift")
        #expect(w.corpoCompleto != w.corpo)
        #expect(w.corpoCompleto.contains("/a/b.swift"))
        #expect(w.corpoCompleto.contains("let x = 1"))

        let e = cartao(de: pendencia(.permissao, ferramenta: "Edit", entrada: .objeto([
            "file_path": .texto("/a/b.swift"), "old_string": .texto("velho"), "new_string": .texto("novo"),
        ])))
        #expect(e.corpo == "/a/b.swift")
        #expect(e.corpoCompleto.contains("velho"))
        #expect(e.corpoCompleto.contains("novo"))
        #expect(e.corpoCompleto.range(of: "velho")!.lowerBound < e.corpoCompleto.range(of: "novo")!.lowerBound)

        let m = cartao(de: pendencia(.permissao, ferramenta: "MultiEdit", entrada: .objeto([
            "file_path": .texto("/a/b.swift"),
            "edits": .lista([
                .objeto(["old_string": .texto("um"), "new_string": .texto("dois")]),
                .objeto(["old_string": .texto("tres"), "new_string": .texto("quatro")]),
            ]),
        ])))
        #expect(m.corpo == "/a/b.swift")
        for t in ["um", "dois", "tres", "quatro"] { #expect(m.corpoCompleto.contains(t)) }
    }

    @Test func multiplaEscolhaJunta() {
        #expect(respostas(de: ["Q": ["A", "B"]]) == ["Q": "A, B"])
    }

    private func sugerida(initiation: String, nome: String, resposta: ValorJSON?) -> Pendencia {
        Pendencia(
            id: UUID(), tipo: .sessaoSugerida, sessao: "s1", sessaoDoApp: "local_abc123", pasta: "/Users/x/proj",
            evento: EventoDeHook(
                nome: nome, sessao: "s1", pasta: "/Users/x/proj", ferramenta: "mcp__ccd_session__start_session",
                entrada: .objeto(["title": .texto("Migrar o cofre"), "initiation": .texto(initiation)]),
                resposta: resposta),
            criadaEm: Date(), expiraEm: nil)
    }

    private var respostaComTarefa: ValorJSON {
        .lista([.objeto(["type": .texto("text"), "text": .texto("Proposed \"x\" (task_id: task_ab12). Waits 7 days.")])])
    }

    @Test func ownInitiativeComAcessibilidadeGanhaBotoesDoApp() {
        let p = sugerida(initiation: "own_initiative", nome: "PostToolUse", resposta: respostaComTarefa)
        let c = cartao(de: p, apertaNoClaude: true)
        #expect(c.acoes == [.criarSessao, .fazerAqui, .descartarSugestao, .abrirNoClaude])
    }

    @Test func semAcessibilidadeFicaComoHoje() {
        let p = sugerida(initiation: "own_initiative", nome: "PostToolUse", resposta: respostaComTarefa)
        #expect(cartao(de: p).acoes == [.abrirNoClaude, .dispensar])
    }

    @Test func ofertaNaoGanhaBotoesDoApp() {
        let p = sugerida(initiation: "offer", nome: "PreToolUse", resposta: nil)
        #expect(cartao(de: p, apertaNoClaude: true).acoes == [.abrirNoClaude, .dispensar])
    }

    @Test func acoesDoAppNaoDecidemETemDesfecho() {
        let p = sugerida(initiation: "own_initiative", nome: "PostToolUse", resposta: respostaComTarefa)
        for a in [Acao.criarSessao, .fazerAqui, .descartarSugestao] { #expect(decisao(para: a, em: p) == .semDecisao) }
        #expect(Desfecho(.criarSessao).rotulo == "Sessão criada")
        #expect(Desfecho(.fazerAqui).rotulo == "Feito aqui")
        #expect(Desfecho(.descartarSugestao).rotulo == "Descartada")
        #expect(Desfecho.naoAchouNoApp.rotulo == "Não achei o botão; abri a sessão")
    }

    // MARK: - INA-F20

    private func pedidoProprio(initiation: String = "own_initiative", solto: Bool = false) -> Pendencia {
        Pendencia(
            id: UUID(), tipo: .permissao, sessao: "s1", sessaoDoApp: "local_abc123", pasta: "/Users/x/proj",
            evento: EventoDeHook(
                nome: "PermissionRequest", sessao: "s1", pasta: "/Users/x/proj",
                ferramenta: "mcp__ccd_session__start_session",
                entrada: .objeto(["title": .texto("Migrar o cofre"), "initiation": .texto(initiation)])),
            criadaEm: Date(), expiraEm: solto ? nil : Date().addingTimeInterval(100), soltoNoApp: solto)
    }

    @Test func permissaoPropriaComAcessibilidadeViraSessaoSugerida() {
        let c = cartao(de: pedidoProprio(), apertaNoClaude: true)
        #expect(c.titulo == "Sessão sugerida")
        #expect(c.corpo == "Migrar o cofre")
        // O "Ver tudo" mostra o que a sessão vai rodar antes do clique que já a cria (revisão INA-F20).
        #expect(c.corpoCompleto.contains("modelo padrão"))
        #expect(c.corpoCompleto.contains("own_initiative"))
        #expect(c.acoes == [.criarSessao, .fazerAqui, .descartarSugestao, .abrirNoClaude])
    }

    @Test func permissaoPropriaSemAcessibilidadeOuSoltaFicaComoHoje() {
        // start_session nunca ganha "Sempre permitir": a regra apagaria o cartão "Sessão sugerida" (INA-F20/F48).
        #expect(cartao(de: pedidoProprio()).acoes == [.permitir, .negar, .abrirNoClaude])
        #expect(cartao(de: pedidoProprio(solto: true), apertaNoClaude: true).acoes == [.abrirNoClaude, .dispensar])
    }

    @Test func permissaoDeOfferFicaComoHoje() {
        let c = cartao(de: pedidoProprio(initiation: "offer"), apertaNoClaude: true)
        #expect(c.titulo == "Iniciar sessão")
        #expect(c.acoes == [.permitir, .negar, .abrirNoClaude])
    }

    @Test func encomendaEsperandoATarefaSoDispensa() {
        var p = pedidoProprio()
        p.tipo = .sessaoSugerida
        p.expiraEm = nil
        p.encomenda = .criarSessao
        #expect(cartao(de: p, apertaNoClaude: true).acoes == [.dispensar])
    }

    @Test func encomendadoNaoTemBotoes() {
        var p = sugerida(initiation: "own_initiative", nome: "PostToolUse", resposta: respostaComTarefa)
        p.encomenda = .fazerAqui
        let c = cartao(de: p, apertaNoClaude: true)
        #expect(c.acoes.isEmpty)
        #expect(c.corpo == "Migrar o cofre")
        #expect(c.nota == "Aprovado; o Inari está concluindo a ação no app do Claude…")
    }

    @Test func descartarNaPermissaoNega() {
        #expect(decisao(para: .descartarSugestao, em: pedidoProprio()) == .negar(mensagem: mensagemDeDescarte))
        #expect(mensagemDeDescarte.contains("descartou"))
    }
}
