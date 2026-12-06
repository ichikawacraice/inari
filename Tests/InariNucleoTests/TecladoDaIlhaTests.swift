import Foundation
import Testing
@testable import InariNucleo

private let t0 = Date(timeIntervalSince1970: 1_000)

private func item(_ tipo: Pendencia.Tipo, desfecho: Desfecho? = nil) -> Caixa.Item {
    let espera = tipo == .permissao || tipo == .pergunta
    let pendencia = Pendencia(
        id: UUID(), tipo: tipo, sessao: "s1", sessaoDoApp: nil, pasta: "/x/proj",
        evento: EventoDeHook(nome: "PermissionRequest", sessao: "s1", pasta: "/x/proj"),
        criadaEm: t0, expiraEm: espera ? t0.addingTimeInterval(115) : nil)
    return Caixa.Item(pendencia: pendencia, desfecho: desfecho)
}

private func cartaoDaCaixa(_ id: String) -> CartaoDaCaixa {
    CartaoDaCaixa(
        id: id, origem: "", titulo: "t", corpo: "", seNaoDecidir: nil, recomendacao: nil, projeto: nil,
        resposta: .texto(padrao: nil), criadoEm: nil, expiraEm: nil)
}

private func aviso(_ id: String) -> AvisoDoGitHub {
    AvisoDoGitHub(
        id: id, motivo: .mencao, titulo: "t", repositorio: "o/r",
        link: URL(string: "https://github.com/o/r/pull/1")!, atualizadoEm: t0)
}

private func topo(
    sugestao: Bool = false, lembretes: [TipoDeLembrete] = [], caixa: [CartaoDaCaixa] = [],
    respondidos: Set<String> = [], itens: [Caixa.Item] = [], github: [AvisoDoGitHub] = []
) -> CartaoDoTopo? {
    cartaoDoTopo(
        temSugestao: sugestao, lembretes: lembretes, caixa: caixa, respondidos: respondidos,
        itens: itens, github: github)
}

@Suite struct TecladoDaIlhaTests {
    @Test func ordemDoTopo() {
        #expect(topo(sugestao: true, lembretes: [.agua]) == .troca)
        #expect(topo(lembretes: [.agua], caixa: [cartaoDaCaixa("a")]) == .lembrete(.agua))
        #expect(topo(caixa: [cartaoDaCaixa("a"), cartaoDaCaixa("b")], respondidos: ["a"])
            == .caixa(id: "b", temRecomendacao: true))
        let aberto = item(.sessaoParada)
        let decidido = item(.permissao, desfecho: Desfecho(.permitir))
        #expect(topo(itens: [decidido, aberto], github: [aviso("g")])
            == .pendencia(id: aberto.id, acoes: [.abrirNoClaude, .dispensar]))
        #expect(topo(itens: [decidido], github: [aviso("g")]) == .github(id: "g"))
        #expect(topo() == nil)
    }

    @Test func permissaoEnterPermiteEscNega() {
        let id = UUID()
        let t = CartaoDoTopo.pendencia(id: id, acoes: [.permitir, .negar, .abrirNoClaude])
        #expect(gesto(para: .enter, em: t) == .agir(.permitir, pendencia: id))
        #expect(gesto(para: .esc, em: t) == .agir(.negar, pendencia: id))
    }

    @Test func perguntaNaoDecidePeloTeclado() {
        let t = CartaoDoTopo.pendencia(id: UUID(), acoes: [.responder, .abrirNoClaude])
        #expect(gesto(para: .enter, em: t) == .nada)
        #expect(gesto(para: .esc, em: t) == .fecharIlha)
    }

    @Test func avisoDeSessaoAbreEDispensa() {
        let id = UUID()
        let t = CartaoDoTopo.pendencia(id: id, acoes: [.abrirNoClaude, .dispensar])
        #expect(gesto(para: .enter, em: t) == .agir(.abrirNoClaude, pendencia: id))
        #expect(gesto(para: .esc, em: t) == .agir(.dispensar, pendencia: id))
    }

    @Test func caixaSemRecomendacao() {
        let sem = CartaoDoTopo.caixa(id: "c", temRecomendacao: false)
        #expect(gesto(para: .enter, em: sem) == .nada)
        #expect(gesto(para: .esc, em: sem) == .fecharIlha)
        let com = CartaoDoTopo.caixa(id: "c", temRecomendacao: true)
        #expect(gesto(para: .enter, em: com) == .aceitarRecomendacao(id: "c"))
        #expect(gesto(para: .esc, em: com) == .fecharIlha)
    }

    @Test func semCartao() {
        #expect(gesto(para: .enter, em: nil) == .nada)
        #expect(gesto(para: .esc, em: nil) == .fecharIlha)
    }

    @Test func trocaLembreteGitHub() {
        #expect(gesto(para: .enter, em: .troca) == .trocar)
        #expect(gesto(para: .esc, em: .troca) == .dispensarTroca)
        #expect(gesto(para: .enter, em: .lembrete(.alongar)) == .confirmarLembrete(.alongar))
        #expect(gesto(para: .esc, em: .lembrete(.alongar)) == .adiarLembrete(.alongar))
        #expect(gesto(para: .enter, em: .github(id: "g")) == .abrirGitHub(id: "g"))
        #expect(gesto(para: .esc, em: .github(id: "g")) == .dispensarGitHub(id: "g"))
    }

    @Test func controleComFocoNaoDecide() {
        let id = UUID()
        let topos: [CartaoDoTopo] = [
            .pendencia(id: id, acoes: [.permitir, .negar, .abrirNoClaude]), .troca, .github(id: "g"),
        ]
        for t in topos {
            #expect(gesto(para: .enter, em: t, controleComFoco: true) == .repassar)
            #expect(gesto(para: .esc, em: t, controleComFoco: true) == .fecharIlha)
        }
        #expect(gesto(para: .enter, em: nil, controleComFoco: true) == .repassar)
        #expect(gesto(para: .esc, em: nil, controleComFoco: true) == .fecharIlha)
    }

    @Test func rotulosDoAtalho() {
        #expect(AtalhoDaIlha.controleOpcaoI.rotulo == "⌃⌥I")
        #expect(AtalhoDaIlha.controleOpcaoI.codigoDaTecla == 34)
        #expect(AtalhoDaIlha.controleOpcaoI.modificadores == 0x1800)
        #expect(AtalhoDaIlha.controleOpcaoEspaco.codigoDaTecla == 49)
        #expect(AtalhoDaIlha.controleOpcaoComandoI.modificadores == 0x1900)
        #expect(AtalhoDaIlha.desligado.codigoDaTecla == nil)
    }
}
