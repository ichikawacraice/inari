import Foundation
import Testing
@testable import InariNucleo

private func pendencia(
    _ tipo: Pendencia.Tipo, ferramenta: String? = nil, pasta: String = "/x/inari", solto: Bool = false
) -> Pendencia {
    Pendencia(
        id: UUID(), tipo: tipo, sessao: "s1", sessaoDoApp: nil, pasta: pasta,
        evento: EventoDeHook(
            nome: "PermissionRequest", sessao: "s1", pasta: pasta, ferramenta: ferramenta,
            entrada: nil, ultimaMensagem: nil),
        criadaEm: Date(), expiraEm: nil, soltoNoApp: solto)
}

private func cartaoDaCaixa(_ titulo: String, projeto: String?) -> CartaoDaCaixa {
    CartaoDaCaixa(
        id: "x", origem: "", titulo: titulo, corpo: "", seNaoDecidir: nil, recomendacao: nil, projeto: projeto,
        resposta: .aviso, criadoEm: nil, expiraEm: nil)
}

private let aviso = AvisoDoGitHub(
    id: "g", motivo: .mencao, titulo: "Revisar PR", repositorio: "o/r",
    link: URL(string: "https://github.com/o/r/pull/1")!, atualizadoEm: Date())

private func titulo(
    _ pendencias: [Pendencia] = [], sessao: @escaping (Pendencia) -> String? = { _ in nil },
    caixa: [CartaoDaCaixa] = [], respondidos: Set<String> = [], troca: Bool = false,
    github: [AvisoDoGitHub] = [], lembretes: [TipoDeLembrete] = [], desfechos: Set<UUID> = []
) -> String? {
    tituloDaPilula(
        temSugestao: troca, lembretes: lembretes, caixa: caixa, respondidos: respondidos,
        itens: pendencias.map { Caixa.Item(pendencia: $0, desfecho: desfechos.contains($0.id) ? Desfecho(.permitir) : nil) },
        github: github, tituloDaSessao: sessao)
}

@Suite struct TituloDaPilulaTests {
    @Test func nadaDaNil() {
        #expect(titulo() == nil)
    }

    @Test func permissaoVivaUsaNomeCurtoEDeOnde() {
        let p = pendencia(.permissao, ferramenta: "mcp__ccd_session__start_session")
        #expect(titulo([p], sessao: { _ in "Izanagi" }) == "Permitir start_session · Izanagi")
        #expect(titulo([pendencia(.permissao, ferramenta: "Bash")]) == "Permitir Bash · inari")
        #expect(titulo([pendencia(.permissao)]) == "Permitir ferramenta · inari")
    }

    @Test func formatosPorTipo() {
        #expect(titulo([pendencia(.permissao, ferramenta: "Bash", solto: true)]) == "Permitir Bash no app · inari")
        #expect(titulo([pendencia(.pergunta)]) == "Pergunta · inari")
        #expect(titulo([pendencia(.pergunta, solto: true)]) == "Pergunta no app · inari")
        #expect(titulo([pendencia(.sessaoParada)]) == "Esperando você · inari")
        #expect(titulo([pendencia(.turnoFalhou)]) == "O turno falhou · inari")
    }

    @Test func outrosCartoes() {
        #expect(titulo(caixa: [cartaoDaCaixa("Seguir?", projeto: "kit")]) == "Seguir? · kit")
        #expect(titulo(caixa: [cartaoDaCaixa("Seguir?", projeto: nil)]) == "Seguir?")
        #expect(titulo(troca: true) == "Trocar de conta")
        #expect(titulo(github: [aviso]) == "Revisar PR · o/r")
        #expect(titulo(lembretes: [.agua]) == "Hora da água")
    }

    @Test func ordemSegueOCartaoDoTopo() {
        let viva = pendencia(.permissao, ferramenta: "Bash")
        let caixa = [cartaoDaCaixa("Seguir?", projeto: "kit")]
        #expect(titulo([viva], lembretes: [.agua]) == "Hora da água")
        #expect(titulo([viva], caixa: caixa, github: [aviso]) == "Seguir? · kit")
        #expect(titulo([viva], caixa: caixa, respondidos: ["x"], github: [aviso]) == "Permitir Bash · inari")
        #expect(titulo([viva], github: [aviso]) == "Permitir Bash · inari")
        #expect(titulo([viva], troca: true, lembretes: [.agua]) == "Trocar de conta")
    }

    @Test func itemComDesfechoEPulado() {
        let decidida = pendencia(.permissao, ferramenta: "Bash", pasta: "/x/a")
        let viva = pendencia(.pergunta, pasta: "/x/b")
        #expect(titulo([decidida, viva], desfechos: [decidida.id]) == "Pergunta · b")
        #expect(titulo([decidida], desfechos: [decidida.id]) == nil)
    }

    @Test func duasVivasMostraAMaisAntiga() {
        let a = pendencia(.permissao, ferramenta: "Bash", pasta: "/x/a")
        let b = pendencia(.permissao, ferramenta: "Edit", pasta: "/x/b")
        #expect(titulo([a, b]) == "Permitir Bash · a")
    }

    @Test func sessaoSugeridaMostraOTituloDaProposta() {
        let entrada: ValorJSON = .objeto(["title": .texto("Migrar o cofre"), "initiation": .texto("offer")])
        let p = Pendencia(
            id: UUID(), tipo: .sessaoSugerida, sessao: "s1", sessaoDoApp: nil, pasta: "/x/inari",
            evento: EventoDeHook(
                nome: "PreToolUse", sessao: "s1", pasta: "/x/inari",
                ferramenta: "mcp__ccd_session__start_session", entrada: entrada),
            criadaEm: Date(), expiraEm: nil)
        #expect(titulo([p], sessao: { _ in "Outra coisa" }) == "Sessão sugerida · Migrar o cofre")
    }

    @Test func encomendaEsperandoATarefaMostraOTitulo() {
        let entrada: ValorJSON = .objeto(["title": .texto("Migrar o cofre"), "initiation": .texto("own_initiative")])
        var p = Pendencia(
            id: UUID(), tipo: .sessaoSugerida, sessao: "s1", sessaoDoApp: nil, pasta: "/x/inari",
            evento: EventoDeHook(
                nome: "PermissionRequest", sessao: "s1", pasta: "/x/inari",
                ferramenta: "mcp__ccd_session__start_session", entrada: entrada),
            criadaEm: Date(), expiraEm: nil)
        p.encomenda = .criarSessao
        #expect(titulo([p]) == "Sessão sugerida · Migrar o cofre")
    }
}
