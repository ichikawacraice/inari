import Foundation
import Testing
@testable import InariNucleo

private let t0 = Date(timeIntervalSince1970: 1_000)

private func p(_ tipo: Pendencia.Tipo = .permissao, sessao: String = "s1", expira: Bool? = nil) -> Pendencia {
    let espera = expira ?? (tipo == .permissao || tipo == .pergunta)
    return Pendencia(
        id: UUID(), tipo: tipo, sessao: sessao, sessaoDoApp: nil, pasta: "/x/proj",
        evento: EventoDeHook(nome: "PermissionRequest", sessao: sessao, pasta: "/x/proj"),
        criadaEm: t0, expiraEm: espera ? t0.addingTimeInterval(115) : nil)
}

@Suite struct TravaDeCliqueTests {
    @Test func semMudancaDecide() {
        #expect(aceitaClique(agora: t0, ultimaMudanca: nil))
    }

    @Test func cliqueAteMeioSegundoDepoisDeMudancaNaoDecide() {
        #expect(!aceitaClique(agora: t0, ultimaMudanca: t0))
        #expect(!aceitaClique(agora: t0.addingTimeInterval(0.499), ultimaMudanca: t0))
    }

    @Test func depoisDeMeioSegundoDecide() {
        #expect(aceitaClique(agora: t0.addingTimeInterval(0.5), ultimaMudanca: t0))
        #expect(aceitaClique(agora: t0.addingTimeInterval(2), ultimaMudanca: t0))
    }
}

@Suite struct DecisaoDaAcaoTests {
    @Test func botoesViramDecisao() {
        let perm = p(.permissao)
        #expect(decisao(para: .permitir, em: perm) == .permitir)
        #expect(decisao(para: .negar, em: perm) == .negar(mensagem: "Negado pelo operador no Inari"))
        #expect(decisao(para: .responder, em: p(.pergunta), escolhas: ["Q": ["A", "B"]])
            == .responder(respostas: ["Q": "A, B"]))
        #expect(decisao(para: .dispensar, em: p(.sessaoParada)) == .semDecisao)
    }

    @Test func abrirNoClaudeSoLiberaQuemEspera() {
        // Pedido que espera resposta: o Inari solta e o aviso nativo assume.
        #expect(decisao(para: .abrirNoClaude, em: p(.permissao)) == .semDecisao)
        // Aviso (sessão parada): só abre o app, o cartão fica.
        #expect(decisao(para: .abrirNoClaude, em: p(.sessaoParada)) == nil)
    }

    @Test func desfechoTemRotulo() {
        #expect(Desfecho(.permitir).rotulo == "Permitido")
        #expect(Desfecho(.negar).rotulo == "Negado")
        #expect(Desfecho(.responder).rotulo == "Respondido")
    }
}

@Suite struct CaixaTests {
    @Test func mudancaNaListaArmaATrava() {
        var caixa = Caixa()
        let a = p(), b = p()
        caixa.receber([a, b], agora: t0)
        #expect(caixa.ultimaMudanca == t0)
        #expect(!caixa.aceitaClique(agora: t0.addingTimeInterval(0.2)))
        #expect(caixa.aceitaClique(agora: t0.addingTimeInterval(0.6)))
        // Mesma lista de novo: nada mudou, a trava não rearma.
        caixa.receber([a, b], agora: t0.addingTimeInterval(1))
        #expect(caixa.ultimaMudanca == t0)
    }

    @Test func cartaoDecididoFicaNoLugarESaiDepoisDeUmSegundo() {
        var caixa = Caixa()
        let a = p(), b = p()
        caixa.receber([a, b], agora: t0)
        let clique = t0.addingTimeInterval(5)
        caixa.decidido(a.id, Desfecho(.permitir), agora: clique)
        #expect(caixa.itens.map(\.id) == [a.id, b.id])
        #expect(caixa.itens[0].desfecho == Desfecho(.permitir))
        // O coordenador tira A da lista; A continua no lugar, sem botões, e B não sobe.
        caixa.receber([b], agora: clique.addingTimeInterval(0.05))
        #expect(caixa.itens.map(\.id) == [a.id, b.id])
        #expect(caixa.itens[0].desfecho != nil)
        // Segundo clique do clique duplo: ainda na trava.
        #expect(!caixa.aceitaClique(agora: clique.addingTimeInterval(0.3)))
        // Antes de 1 s, A fica.
        caixa.limpar(agora: clique.addingTimeInterval(0.9))
        #expect(caixa.itens.map(\.id) == [a.id, b.id])
        // Depois de 1 s, A sai e B sobe: trava de novo.
        let saida = clique.addingTimeInterval(1)
        caixa.limpar(agora: saida)
        #expect(caixa.itens.map(\.id) == [b.id])
        #expect(caixa.itens[0].desfecho == nil)
        #expect(!caixa.aceitaClique(agora: saida.addingTimeInterval(0.4)))
        #expect(caixa.aceitaClique(agora: saida.addingTimeInterval(0.5)))
    }

    @Test func cartaoQueSomeSozinhoArmaATrava() {
        var caixa = Caixa()
        let a = p(), b = p()
        caixa.receber([a, b], agora: t0)
        // A expirou (ou o hook caiu): B sobe para o lugar de A.
        let some = t0.addingTimeInterval(10)
        caixa.receber([b], agora: some)
        #expect(caixa.itens.map(\.id) == [b.id])
        #expect(!caixa.aceitaClique(agora: some.addingTimeInterval(0.1)))
    }

    @Test func novoVaiParaOFim() {
        var caixa = Caixa()
        let a = p(), b = p(), c = p()
        caixa.receber([a, b], agora: t0)
        caixa.decidido(a.id, Desfecho(.negar), agora: t0)
        caixa.receber([b, c], agora: t0)
        #expect(caixa.itens.map(\.id) == [a.id, b.id, c.id])
    }

    @Test func decididoDesconhecidoNaoFazNada() {
        var caixa = Caixa()
        let a = p()
        caixa.receber([a], agora: t0)
        caixa.decidido(UUID(), Desfecho(.permitir), agora: t0.addingTimeInterval(3))
        #expect(caixa.itens.map(\.desfecho) == [nil])
        #expect(caixa.ultimaMudanca == t0)
    }
}

@Suite struct EstadoDoBalaoTests {
    @Test func mostraANovaComPainelFechado() {
        var balao = EstadoDoBalao()
        let a = p()
        #expect(balao.reagir(a: [a], painelVisivel: false, agora: t0) == .mostrar(a, outras: 0))
        #expect(balao.mostrado == a.id)
        #expect(balao.ultimaMudanca == t0)
    }

    @Test func painelAbertoNaoMostra() {
        var balao = EstadoDoBalao()
        #expect(balao.reagir(a: [p()], painelVisivel: true, agora: t0) == .nada)
    }

    @Test func naoTrocaPermissaoAbertaPorOutra() {
        var balao = EstadoDoBalao()
        let a = p(), b = p()
        _ = balao.reagir(a: [a], painelVisivel: false, agora: t0)
        let chega = t0.addingTimeInterval(3)
        // B chega com A aberto: o balão continua em A e conta B.
        #expect(balao.reagir(a: [a, b], painelVisivel: false, agora: chega) == .mostrar(a, outras: 1))
        #expect(balao.mostrado == a.id)
        // O conteúdo mudou ("+1 no painel"): trava de novo.
        #expect(!aceitaClique(agora: chega.addingTimeInterval(0.2), ultimaMudanca: balao.ultimaMudanca))
    }

    @Test func perguntaAbertaTambemNaoETrocada() {
        var balao = EstadoDoBalao()
        let a = p(.pergunta), b = p()
        _ = balao.reagir(a: [a], painelVisivel: false, agora: t0)
        #expect(balao.reagir(a: [a, b], painelVisivel: false, agora: t0) == .mostrar(a, outras: 1))
    }

    @Test func avisoDaLugarAoPedidoNovoComTrava() {
        var balao = EstadoDoBalao()
        let aviso = p(.sessaoParada), b = p()
        _ = balao.reagir(a: [aviso], painelVisivel: false, agora: t0)
        let chega = t0.addingTimeInterval(3)
        #expect(balao.reagir(a: [aviso, b], painelVisivel: false, agora: chega) == .mostrar(b, outras: 1))
        #expect(balao.ultimaMudanca == chega)
    }

    @Test func mostradoQueSomeEsconde() {
        var balao = EstadoDoBalao()
        let a = p(), b = p()
        _ = balao.reagir(a: [a], painelVisivel: false, agora: t0)
        _ = balao.reagir(a: [a, b], painelVisivel: false, agora: t0)
        // A sumiu (expirou); B já era conhecida: o balão sai em vez de pôr B sob o cursor.
        #expect(balao.reagir(a: [b], painelVisivel: false, agora: t0) == .esconder)
        #expect(balao.mostrado == nil)
    }

    @Test func mesmaListaNaoRedesenha() {
        var balao = EstadoDoBalao()
        let a = p()
        _ = balao.reagir(a: [a], painelVisivel: false, agora: t0)
        #expect(balao.reagir(a: [a], painelVisivel: false, agora: t0.addingTimeInterval(1)) == .nada)
        #expect(balao.ultimaMudanca == t0)
    }

    @Test func comecaSabendoAsQueJaExistiam() {
        let a = p()
        var balao = EstadoDoBalao(conhecidas: [a.id])
        #expect(balao.reagir(a: [a], painelVisivel: false, agora: t0) == .nada)
    }
}

@Suite struct ChegadaDeAvisosTests {
    @Test func soIdNuncaVistoConta() {
        let a = UUID(), b = UUID()
        var chegada = ChegadaDeAvisos()
        let primeira = chegada.chegou([a])
        let repetida = chegada.chegou([a])
        let comNovo = chegada.chegou([a, b])
        let soB = chegada.chegou([b])
        let voltou = chegada.chegou([a])
        #expect(primeira)
        #expect(!repetida)
        #expect(comNovo)
        #expect(!soB)
        #expect(!voltou)
    }
}
