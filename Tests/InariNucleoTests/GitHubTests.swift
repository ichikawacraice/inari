import Foundation
import Testing
@testable import InariNucleo

@Suite struct GitHubTests {
    private func dados(_ texto: String) -> Data { Data(texto.utf8) }

    private func thread(
        id: String = "1", motivo: String = "mention", atualizado: String = "2026-12-04T12:00:00Z",
        titulo: String = "Titulo", tipo: String = "PullRequest",
        url: String = "https://api.github.com/repos/o/r/pulls/12", repo: String = "o/r"
    ) -> String {
        """
        {"id":"\(id)","reason":"\(motivo)","updated_at":"\(atualizado)",
         "subject":{"title":"\(titulo)","type":"\(tipo)","url":"\(url)"},
         "repository":{"full_name":"\(repo)"}}
        """
    }

    // MARK: - Cabeçalhos

    @Test func interpretaCabecalhosEStatus() {
        let r = interpretarSaidaDoGh(dados("HTTP/2.0 200 OK\r\nX-Poll-Interval: 60\r\nETag: \"abc\"\r\n\r\n[]"))
        #expect(r?.status == 200)
        #expect(r?.cabecalhos["x-poll-interval"] == "60")
        #expect(r?.cabecalhos["etag"] == "\"abc\"")
        #expect(r?.corpo == dados("[]"))
    }

    @Test func interpreta304SemCorpo() {
        let r = interpretarSaidaDoGh(dados("HTTP/2.0 304 Not Modified\r\nETag: x\r\n\r\n"))
        #expect(r?.status == 304)
        #expect(r?.corpo.isEmpty == true)
    }

    /// Formato medido no gh 2.92: a linha de status termina em `\n`, os cabeçalhos em `\r\n`.
    @Test func interpretaSaidaRealDoGh() {
        let r200 = interpretarSaidaDoGh(dados("HTTP/2.0 200 OK\nEtag: \"e1\"\r\nX-Poll-Interval: 60\r\n\r\n[]"))
        #expect(r200?.status == 200)
        #expect(r200?.cabecalhos["etag"] == "\"e1\"")
        #expect(r200?.cabecalhos["x-poll-interval"] == "60")
        #expect(r200?.corpo == dados("[]"))
        let r304 = interpretarSaidaDoGh(dados("HTTP/2.0 304 Not Modified\nEtag: \"e1\"\r\n\r\n"))
        #expect(r304?.status == 304)
        #expect(r304?.corpo.isEmpty == true)
    }

    @Test func saidaSemLinhaHTTPDaNil() {
        #expect(interpretarSaidaDoGh(dados("To get started with GitHub CLI, please run: gh auth login")) == nil)
    }

    // MARK: - Filtro e link

    @Test func filtraMotivos() throws {
        let json = "["
            + [
                thread(id: "1", motivo: "mention"), thread(id: "2", motivo: "team_mention"),
                thread(id: "3", motivo: "review_requested"), thread(id: "4", motivo: "author"),
                thread(id: "5", motivo: "subscribed"),
            ].joined(separator: ",") + "]"
        let lista = try avisos(deJSON: dados(json))
        #expect(lista.map(\.motivo) == [.mencao, .mencaoDoTime, .pedidoDeRevisao, .autor])
        #expect(lista.map(\.id) == ["1", "2", "3", "4"])
        #expect(lista[0].atualizadoEm == Date(timeIntervalSince1970: 1_796_385_600))
    }

    @Test func rotulosDosMotivos() {
        #expect(MotivoDoGitHub.mencao.rotulo == "Menção")
        #expect(MotivoDoGitHub.mencaoDoTime.rotulo == "Menção ao time")
        #expect(MotivoDoGitHub.pedidoDeRevisao.rotulo == "Pedido de revisão")
        #expect(MotivoDoGitHub.autor.rotulo == "Atividade no que você abriu")
    }

    @Test func montaLinkDePullEIssue() {
        #expect(
            linkNoGitHub(repositorio: "o/r", tipo: "PullRequest", urlDaApi: "https://api.github.com/repos/o/r/pulls/12")
                == URL(string: "https://github.com/o/r/pull/12"))
        #expect(
            linkNoGitHub(repositorio: "o/r", tipo: "Issue", urlDaApi: "https://api.github.com/repos/o/r/issues/7")
                == URL(string: "https://github.com/o/r/issues/7"))
        #expect(
            linkNoGitHub(repositorio: "o/r", tipo: "Release", urlDaApi: "https://api.github.com/repos/o/r/releases/3")
                == URL(string: "https://github.com/o/r"))
    }

    @Test func recusaRepositorioMalformado() throws {
        for ruim in ["o/../x", "o r/x", "o/r/x", ".."] {
            #expect(linkNoGitHub(repositorio: ruim, tipo: "Issue", urlDaApi: nil) == nil)
            let json = "[" + thread(repo: ruim) + "]"
            #expect(try avisos(deJSON: dados(json)).isEmpty)
        }
        #expect(
            linkNoGitHub(repositorio: "o/r", tipo: "PullRequest", urlDaApi: "https://api.github.com/repos/o/r/pulls/12abc")
                == URL(string: "https://github.com/o/r"))
        // URL de outro repositório não vale para o número.
        #expect(
            linkNoGitHub(repositorio: "o/r", tipo: "PullRequest", urlDaApi: "https://api.github.com/repos/x/y/pulls/12")
                == URL(string: "https://github.com/o/r"))
    }

    @Test func threadComCampoFaltandoESoDescartada() throws {
        let json = "[{\"id\":\"9\",\"reason\":\"mention\"}," + thread(id: "2") + "]"
        #expect(try avisos(deJSON: dados(json)).map(\.id) == ["2"])
    }

    @Test func chaveDeVistoMudaComAtividade() throws {
        let a = try avisos(deJSON: dados("[" + thread(atualizado: "2026-12-04T12:00:00Z") + "]"))[0]
        let b = try avisos(deJSON: dados("[" + thread(atualizado: "2026-12-04T12:05:00Z") + "]"))[0]
        #expect(a.id == b.id)
        #expect(a.chaveDeVisto != b.chaveDeVisto)
    }

    @Test func jsonQueNaoELista() {
        #expect(throws: (any Error).self) { try avisos(deJSON: dados("{\"message\":\"Bad credentials\"}")) }
    }

    @Test func ajustesAntigosLigamGitHub() throws {
        let antigo = dados("{\"modo\":\"normal\",\"som\":false}")
        let ajustes = try JSONDecoder().decode(AjustesDoInari.self, from: antigo)
        #expect(ajustes.github == true)
        #expect(ajustes.som == false)
    }

    // MARK: - Poda dos dispensados

    @Test func podaGuardaOQueVeioEORecente() throws {
        let agora = try #require(ISO8601DateFormatter().date(from: "2026-12-04T12:00:00Z"))
        let lista = try avisos(deJSON: dados("[" + thread(atualizado: "2026-10-01T12:00:00Z") + "]"))
        let naLista = lista[0].chaveDeVisto
        let recente = "99@\(Int(agora.timeIntervalSince1970) - 86_400)"
        let velho = "98@\(Int(agora.timeIntervalSince1970) - 31 * 86_400)"
        let podados = podarVistos([naLista, recente, velho, "lixo"], lista: lista, agora: agora)
        #expect(podados == [naLista, recente])
    }
}
