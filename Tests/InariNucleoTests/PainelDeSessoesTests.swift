import Foundation
import Testing
@testable import InariNucleo

@Suite struct PainelDeSessoesTests {
    private let agora = Date(timeIntervalSince1970: 1_800_000_000)

    private func antes(_ s: TimeInterval) -> Date { agora.addingTimeInterval(-s) }

    private func item(
        _ numero: String = "F60", projeto: String = "inari", sigla: String = "INA", titulo: String = "T",
        etapa: String? = "execucao", sessao: String? = "S1", pr: Int? = nil,
        historico: [MarcoDeEtapa] = [], criadoEm: Date? = nil, atualizadoEm: Date? = nil,
        entrega: EntregaDoItem? = nil
    ) -> ItemDoKit {
        ItemDoKit(
            id: "\(projeto)/\(numero)", projeto: projeto, numero: numero, sigla: sigla, titulo: titulo,
            etapa: etapa, sessao: sessao, pr: pr, historico: historico, criadoEm: criadoEm,
            atualizadoEm: atualizadoEm, andamento: nil, entrega: entrega)
    }

    private func sessao(
        _ id: String = "S1", titulo: String = "x", projeto: String? = "inari", arquivada: Bool = false,
        rodando: Bool = false, pr: Int? = nil, prEstado: String? = nil, ultima: Date? = nil, link: String? = nil
    ) -> SessaoDoApp {
        SessaoDoApp(
            id: id, titulo: titulo, projeto: projeto, arquivada: arquivada, rodando: rodando, pr: pr,
            prEstado: prEstado, ultimaAtividade: ultima, link: link.flatMap(URL.init(string:)))
    }

    private func pergunta(item: String?, projeto: String = "inari", sessao: String? = nil) -> PerguntaDoKit {
        PerguntaDoKit(
            projeto: projeto, numero: "Q1", sigla: "INA", titulo: "P", caso: "c", seNaoDecidir: nil,
            recomendacao: nil, item: item, sessao: sessao, estado: .aberta, criadoEm: nil,
            arquivo: URL(filePath: "/tmp/x"))
    }

    private func leitura(
        itens: [ItemDoKit], sessoes: [SessaoDoApp] = [], lidoEm: Date? = nil,
        perguntas: [PerguntaDoKit] = [], projetos: [String] = ["inari"]
    ) -> LeituraDoKit {
        LeituraDoKit(
            itens: itens, custos: [:], app: SessoesDoApp(lidoEm: lidoEm, sessoes: sessoes), ausente: nil,
            perguntas: perguntas, projetos: projetos)
    }

    private func entrega(em: Date) -> EntregaDoItem {
        EntregaDoItem(desfecho: "ok", resultado: nil, medido: nil, naoMedido: nil, proximos: [], em: em)
    }

    @Test func esteiraMarcaFeitoAgoraFalta() {
        #expect(esteira("revisao").map(\.passo) == [.feito, .feito, .agora, .falta, .falta])
        #expect(esteira(nil).map(\.passo) == [.agora, .falta, .falta, .falta, .falta])
        #expect(esteira("revisao").map(\.nome) == ["planejamento", "execução", "revisão", "PR", "entregue"])
    }

    @Test func duracaoLegivelArredondaParaBaixo() {
        #expect(duracaoLegivel(30) == "menos de 1 min")
        #expect(duracaoLegivel(7 * 60 + 59) == "7 min")
        #expect(duracaoLegivel(3600) == "1 h")
        #expect(duracaoLegivel(3900) == "1 h 5 min")
        #expect(duracaoLegivel(86_400) == "1 d")
        #expect(duracaoLegivel(93_600) == "1 d 2 h")
    }

    @Test func etapaQueVoltaSoma() {
        let h = [
            MarcoDeEtapa(etapa: "execucao", em: antes(20 * 60)),
            MarcoDeEtapa(etapa: "revisao", em: antes(10 * 60)),
            MarcoDeEtapa(etapa: "execucao", em: antes(5 * 60)),
        ]
        let t = temposDasEtapas(item(historico: h, criadoEm: antes(30 * 60)), agora: agora)
        #expect(t.semRegistro == false)
        #expect(t.etapas == [
            TempoDeEtapa(etapa: "execucao", segundos: 15 * 60, atual: true),
            TempoDeEtapa(etapa: "revisao", segundos: 5 * 60, atual: false),
        ])
        #expect(abs((t.total ?? 0) - 1800) < 0.001)
    }

    @Test func semMarcosEhSemRegistro() {
        let t = temposDasEtapas(item(criadoEm: antes(600)), agora: agora)
        #expect(t.semRegistro)
        #expect(t.etapas.isEmpty)
        #expect(t.total == 600)
    }

    @Test func perguntaAbertaVenceTudo() {
        let r = estadoDoItem(
            item(), sessao: sessao(rodando: false, ultima: antes(7200)), perguntas: [pergunta(item: "F60")],
            fresca: true, agora: agora)
        #expect(r.estado == .esperando)
    }

    @Test func semDonaDevolveNil() {
        let r = estadoDoItem(item(sessao: nil), sessao: nil, perguntas: [], fresca: true, agora: agora)
        #expect(r.estado == nil)
    }

    @Test func donaArquivadaComPRMergeadoFaltaFechar() {
        let s = sessao(arquivada: true, pr: 12, prEstado: "MERGED")
        let r = estadoDoItem(item(), sessao: s, perguntas: [], fresca: true, agora: agora)
        #expect(r.estado == .faltaFechar)
        #expect(r.motivo == "A dona foi arquivada com o PR #12 mergeado, sem gravar a entrega.")
        let r2 = estadoDoItem(item(), sessao: sessao(arquivada: true), perguntas: [], fresca: true, agora: agora)
        #expect(r2.estado == .parada)
        #expect(r2.motivo == "A dona foi arquivada sem gravar a entrega.")
        let r3 = estadoDoItem(item(), sessao: nil, perguntas: [], fresca: true, agora: agora)
        #expect(r3.motivo == "A sessão dona não está aberta no app.")
    }

    @Test func semStatusFrescoNaoPara() {
        let p = montarPainel(
            leitura(itens: [item(etapa: "pr")], sessoes: [], lidoEm: antes(600)), agora: agora)
        #expect(p.fresca == false)
        #expect(p.grupos.first?.sessoes.first?.estado == .noPR)
    }

    @Test func quietaHaMaisDe30MinPara() {
        let r = estadoDoItem(
            item(), sessao: sessao(rodando: false, ultima: antes(31 * 60)), perguntas: [], fresca: true, agora: agora)
        #expect(r.estado == .parada)
        #expect(r.motivo == "Sem movimento: a dona terminou o turno sem entregar.")
        let ok = estadoDoItem(
            item(etapa: "revisao"), sessao: sessao(rodando: false, ultima: antes(60)), perguntas: [], fresca: true, agora: agora)
        #expect(ok.estado == .revisando)
    }

    @Test func achaDonaPeloTitulo() {
        let sessoes = [
            sessao("A", titulo: "INA-F600 · y", link: "claude://errada"),
            sessao("B", titulo: "ina-f60 · x", link: "claude://certa"),
        ]
        let p = montarPainel(
            leitura(itens: [item(sessao: "desconhecido")], sessoes: sessoes, lidoEm: antes(10)), agora: agora)
        #expect(p.grupos.first?.sessoes.first?.link?.absoluteString == "claude://certa")
        // a sessão que é dona não vira "outra"; a que não casa vira.
        #expect(p.grupos.first?.outras.map(\.id) == ["A"])
    }

    @Test func perguntaCasaPorNumeroOuRotulo() {
        let p = montarPainel(
            leitura(
                itens: [item()], sessoes: [sessao()], lidoEm: antes(10),
                perguntas: [pergunta(item: "INA-F60"), pergunta(item: "F60"), pergunta(item: "F61"),
                            pergunta(item: "F60", projeto: "outro")]),
            agora: agora)
        #expect(p.grupos.first?.sessoes.first?.perguntas.count == 2)
        #expect(p.grupos.first?.sessoes.first?.estado == .esperando)
    }

    @Test func entreguesDosUltimos30DiasDoMaisRecente() {
        let dia: TimeInterval = 86_400
        let itens = [
            item("F1", etapa: "feito", entrega: entrega(em: antes(3 * dia))),
            item("F2", etapa: "feito", entrega: entrega(em: antes(1 * dia))),
            item("F3", etapa: "feito", entrega: entrega(em: antes(40 * dia))),
        ]
        let p = montarPainel(leitura(itens: itens), agora: agora)
        #expect(p.entregues.map(\.numero) == ["F2", "F1"])
        #expect(p.grupos.isEmpty)
    }

    @Test func semDonaVaiParaFila() {
        let p = montarPainel(leitura(itens: [item("F9", sessao: nil), item("F2", sessao: nil)]), agora: agora)
        #expect(p.grupos.isEmpty)
        #expect(p.fila.map(\.numero) == ["F2", "F9"])
        #expect(p.emAndamento == 0)
    }

    @Test func grupoMaisUrgenteSobe() {
        let itens = [
            item("F1", projeto: "alfa", sigla: "ALF", sessao: "A1"),
            item("F2", projeto: "beta", sigla: "BET", sessao: "B1"),
        ]
        let sessoes = [sessao("A1", projeto: "alfa", rodando: true), sessao("B1", projeto: "beta", rodando: true)]
        let p = montarPainel(
            leitura(
                itens: itens, sessoes: sessoes, lidoEm: antes(10),
                perguntas: [pergunta(item: "F2", projeto: "beta")], projetos: ["alfa", "beta"]),
            agora: agora)
        #expect(p.grupos.map(\.projeto) == ["beta", "alfa"])
        #expect(p.emAndamento == 2)
    }

    @Test func outrasDeQualquerProjeto() {
        let sessoes = [
            sessao("O1", projeto: "inari", ultima: antes(100)),
            sessao("O2", projeto: "inari", ultima: antes(10)),
            sessao("S1", projeto: "site"),
            sessao("O4", projeto: "inari", arquivada: true),
            sessao("A1", projeto: "site", arquivada: true),
        ]
        let p = montarPainel(leitura(itens: [], sessoes: sessoes, lidoEm: antes(1)), agora: agora)
        #expect(p.grupos.map(\.id) == ["inari", "site"])
        #expect(p.grupos[0].outras.map(\.id) == ["O2", "O1"])
        #expect(p.grupos[1].outras.map(\.id) == ["S1"])
    }

    @Test func semKitMostraSessoesPorProjeto() {
        let sessoes = [
            sessao("A", projeto: "inari"), sessao("B", projeto: "Izanagi"), sessao("C", projeto: "inari"),
        ]
        let p = montarPainel(leitura(itens: [], sessoes: sessoes, lidoEm: antes(1)), agora: agora)
        #expect(p.grupos.map(\.projeto) == ["inari", "Izanagi"])
        #expect(p.grupos[0].outras.count == 2)
        #expect(p.fila.isEmpty)
    }

    @Test func projetoSemCaixaJunta() {
        let p = montarPainel(
            leitura(
                itens: [item("F1", projeto: "izanagi", sessao: "D1")],
                sessoes: [sessao("D1", projeto: "izanagi"), sessao("O1", projeto: "Izanagi")], lidoEm: antes(1)),
            agora: agora)
        #expect(p.grupos.count == 1)
        #expect(p.grupos[0].id == "izanagi")
        #expect(p.grupos[0].sessoes.count == 1)
        #expect(p.grupos[0].outras.map(\.id) == ["O1"])
    }

    @Test func filaUnicaDeTodosOsProjetos() {
        let itens = [
            item("F2", projeto: "beta", sessao: nil),
            item("F9", projeto: "alfa", sessao: nil),
            item("F3", projeto: "alfa", sessao: nil),
        ]
        let p = montarPainel(leitura(itens: itens), agora: agora)
        #expect(p.fila.map(\.id) == ["alfa/F3", "alfa/F9", "beta/F2"])
        #expect(p.grupos.isEmpty)
    }

    @Test func sessaoSemPastaVaiParaSemPasta() {
        let p = montarPainel(
            leitura(itens: [], sessoes: [sessao("X", projeto: nil)], lidoEm: antes(1)), agora: agora)
        #expect(p.grupos.count == 1)
        #expect(p.grupos[0].projeto == tr("Sem pasta", "No folder"))
        #expect(p.grupos[0].outras.map(\.id) == ["X"])
    }

    @Test func outraSoRodaComStatusFresco() {
        let sessoes = [sessao("O1", rodando: true)]
        let velha = montarPainel(leitura(itens: [], sessoes: sessoes, lidoEm: antes(3600)), agora: agora)
        #expect(velha.grupos[0].outras.map(\.rodando) == [false])
        let fresca = montarPainel(leitura(itens: [], sessoes: sessoes, lidoEm: antes(1)), agora: agora)
        #expect(fresca.grupos[0].outras.map(\.rodando) == [true])
    }

    @Test func prEstadoSoQuandoOPRDaSessaoEOMesmo() {
        let s = sessao(pr: 5, prEstado: "OPEN")
        let a = montarPainel(leitura(itens: [item(pr: 5)], sessoes: [s], lidoEm: antes(1)), agora: agora)
        #expect(a.grupos[0].sessoes[0].prEstado == "OPEN")
        let b = montarPainel(leitura(itens: [item(pr: 6)], sessoes: [s], lidoEm: antes(1)), agora: agora)
        #expect(b.grupos[0].sessoes[0].pr == 6)
        #expect(b.grupos[0].sessoes[0].prEstado == nil)
    }

    @Test func painelVazio() {
        #expect(PainelDeSessoes.vazio.grupos.isEmpty)
        #expect(PainelDeSessoes.vazio.fresca == false)
        #expect(PainelDeSessoes.vazio.ausente == nil)
    }

    @Test func custoAbreviado() {
        #expect(abreviarTokens(50_500_000) == "50,5 M")
        #expect(abreviarTokens(926_667.9) == "927k")
        #expect(abreviarTokens(850_000) == "850k")
        #expect(abreviarTokens(1_234_000) == "1,2 M")
        #expect(abreviarTokens(999_400) == "999k")
        let c = CustoDoItem(equivalente: 926_000, chamadas: 48, compactacoes: 0, contextoMax: 156_000)
        #expect(textoDoCusto(c) == "926k tokens-equivalentes · 48 chamadas · 0 compactações · contexto máx. 156k")
    }
    /// `agora` é 05:00 em São Paulo: 1 h e 2 h antes ainda é hoje; 6 h antes já é ontem.
    @Test func entreguesHojeContaSoODia() {
        var sp = Calendar(identifier: .gregorian)
        sp.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        let itens = [
            item("F1", etapa: "feito", entrega: entrega(em: antes(3600))),
            item("F2", etapa: "feito", atualizadoEm: antes(2 * 3600),
                 entrega: EntregaDoItem(desfecho: "ok", resultado: nil, medido: nil, naoMedido: nil, proximos: [], em: nil)),
            item("F3", etapa: "feito", entrega: entrega(em: antes(6 * 3600))),
            item("F4", etapa: "feito", entrega: EntregaDoItem(desfecho: "ok", resultado: nil, medido: nil, naoMedido: nil, proximos: [], em: nil)),
        ]
        #expect(entreguesHoje(itens, agora: agora, calendario: sp) == 2)
    }
}
