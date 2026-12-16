import Foundation
import Testing
@testable import InariNucleo

@Suite struct ResumoDaManhaTests {
    /// 2026-12-15 09:00 em São Paulo (12:00 UTC).
    private let agora = ISO8601DateFormatter().date(from: "2026-12-15T12:00:00Z")!

    private func horas(_ h: Double) -> Date { agora.addingTimeInterval(h * 3600) }

    private func item(_ numero: String, entregueEm: Date?) -> ItemDoKit {
        ItemDoKit(
            id: numero, projeto: "inari", numero: numero, sigla: "INA", titulo: "Item \(numero)", etapa: nil, sessao: nil,
            pr: nil, historico: [], criadoEm: nil, atualizadoEm: nil, andamento: nil,
            entrega: entregueEm.map { EntregaDoItem(desfecho: "ok", resultado: nil, medido: nil, naoMedido: nil, proximos: [], em: $0) })
    }

    private func agente(_ id: String, estado: String, em: Date) -> AgenteDoOrca {
        AgenteDoOrca(
            orcaSessionId: id, kind: "chat", agent: nil, state: estado, title: nil, workspace: nil, repo: nil,
            lastAssistantMessage: nil, updatedAt: em.timeIntervalSince1970 * 1000)
    }

    @Test func montaCadaBlocoComOQueImporta() {
        let eventos = (0..<7).map { i in
            EventoDoCalendario(id: "e\(i)", titulo: "R\(i)", inicio: horas(Double(i) - 2), fim: horas(Double(i) - 1.5))
        }
        let pr = AvisoDoGitHub(id: "1", motivo: .pedidoDeRevisao, titulo: "Revisar isto", repositorio: "r", link: URL(string: "https://github.com")!, atualizadoEm: agora)
        let mencao = AvisoDoGitHub(id: "2", motivo: .mencao, titulo: "Menção", repositorio: "r", link: URL(string: "https://github.com")!, atualizadoEm: agora)
        var conta = LinhaDeConta(id: "a", nome: "A", ativa: true, podeTrocar: false, cincoHoras: "", semana: "", leitura: "", semLeitura: false)
        conta.usoCincoHoras = 40
        let r = montarResumoDaManha(
            agora: agora, reunioes: eventos, github: [pr, mencao],
            agentesDoOrca: [agente("a", estado: "done", em: horas(-30)), agente("b", estado: "done", em: horas(-40)), agente("c", estado: "working", em: agora)],
            perguntasDoOrca: 2,
            entregues: [item("1", entregueEm: horas(-20)), item("2", entregueEm: horas(-50)), item("3", entregueEm: nil)],
            conta: conta)
        // As que já acabaram saem; ficam as próximas 5, com a hora de São Paulo.
        #expect(r.reunioes.map(\.titulo) == ["R2", "R3", "R4", "R5", "R6"])
        #expect(r.reunioes.first?.hora == "09:00")
        #expect(r.prs == ["Revisar isto"])
        // Ontem começa à meia-noite de 14/12 em São Paulo: 30 h antes entra, 40 h antes não.
        #expect(r.orca?.terminadas == 1 && r.orca?.perguntas == 2)
        #expect(r.entregas == ["INA-1 Item 1"])
        #expect(r.cota?.cincoHoras == 40 && r.cota?.semana == nil)
    }

    @Test func fonteDesligadaOuVaziaSome() {
        let r = montarResumoDaManha(
            agora: agora, reunioes: nil, github: [], agentesDoOrca: [agente("a", estado: "working", em: agora)],
            perguntasDoOrca: 0, entregues: nil,
            conta: LinhaDeConta(id: "a", nome: "A", ativa: true, podeTrocar: false, cincoHoras: "", semana: "", leitura: "", semLeitura: true))
        #expect(r.vazio)
    }

    @Test func umaVezPorDiaDepoisDaHoraMinima() {
        let hoje = diaDoResumo(agora)
        #expect(hoje == "2026-12-15")
        #expect(deveMostrarResumo(agora: agora, ultimoDia: "2026-12-14", horaMinima: 6, ligado: true))
        #expect(!deveMostrarResumo(agora: agora, ultimoDia: hoje, horaMinima: 6, ligado: true))
        #expect(!deveMostrarResumo(agora: agora, ultimoDia: nil, horaMinima: 10, ligado: true))
        #expect(!deveMostrarResumo(agora: agora, ultimoDia: nil, horaMinima: 6, ligado: false))
        // 01:00 UTC de 16/12 ainda é 15/12 em São Paulo.
        #expect(diaDoResumo(ISO8601DateFormatter().date(from: "2026-12-16T01:00:00Z")!) == "2026-12-15")
    }

    @Test func singularEPluralNosDoisIdiomas() {
        IdiomaDoApp.$forcado.withValue(.portugues) {
            #expect(tituloDasReunioesDoResumo(1) == "1 reunião hoje")
            #expect(tituloDosPRsDoResumo(2) == "2 PRs esperando você")
            #expect(tituloDasEntregasDoResumo(1) == "1 entrega desde ontem")
            #expect(linhaDoOrcaNoResumo(terminadas: 1, perguntas: 0) == "1 sessão terminou · 0 perguntas abertas")
        }
        IdiomaDoApp.$forcado.withValue(.ingles) {
            #expect(tituloDosPRsDoResumo(1) == "1 PR waiting on you")
            #expect(tituloDasEntregasDoResumo(3) == "3 deliveries since yesterday")
            #expect(linhaDoOrcaNoResumo(terminadas: 2, perguntas: 1) == "2 sessions finished · 1 open question")
        }
    }
}
