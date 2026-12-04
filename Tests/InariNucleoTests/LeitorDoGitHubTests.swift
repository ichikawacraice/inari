import Foundation
import Testing
@testable import InariNucleo

private actor RodadorFalso: RodadorDeGh {
    private var fila: [SaidaDeProcesso?]
    private(set) var chamadas: [[String]] = []

    init(_ fila: [SaidaDeProcesso?]) { self.fila = fila }

    func rodar(_ argumentos: [String]) async -> SaidaDeProcesso? {
        chamadas.append(argumentos)
        return fila.isEmpty ? nil : fila.removeFirst()
    }
}

@Suite struct LeitorDoGitHubTests {
    private let umaThread = """
        [{"id":"1","reason":"mention","updated_at":"2026-12-04T12:00:00Z",
          "subject":{"title":"T","type":"Issue","url":"https://api.github.com/repos/o/r/issues/7"},
          "repository":{"full_name":"o/r"}}]
        """

    private func saida(_ status: Int32, _ texto: String) -> SaidaDeProcesso {
        SaidaDeProcesso(status: status, stdout: Data(texto.utf8))
    }

    private func http200(_ cabecalhos: String = "", corpo: String) -> SaidaDeProcesso {
        saida(0, "HTTP/2.0 200 OK\r\n\(cabecalhos)\r\n" + corpo)
    }

    @Test func semRodadorESemGh() async {
        #expect(await LeitorDoGitHub(rodador: nil).ler() == .semGh)
    }

    @Test func exit4EDeslogado() async {
        let leitor = LeitorDoGitHub(rodador: RodadorFalso([saida(4, "")]))
        #expect(await leitor.ler() == .deslogado)
    }

    @Test func primeiraLeituraTrazAvisos() async {
        let falso = RodadorFalso([http200(corpo: umaThread)])
        let leitura = await LeitorDoGitHub(rodador: falso).ler()
        guard case .novidades(let lista) = leitura else { Issue.record("esperava novidades: \(leitura)"); return }
        #expect(lista.count == 1)
        #expect(await falso.chamadas == [["api", "-i", "notifications?participating=true&per_page=50"]])
    }

    @Test func segundaLeituraMandaCondicionais() async {
        let falso = RodadorFalso([
            http200("ETag: \"e1\"\r\nLast-Modified: Fri, 04 Dec 2026 12:00:00 GMT\r\n", corpo: umaThread),
            saida(1, "HTTP/2.0 304 Not Modified\r\n\r\n"),
        ])
        let leitor = LeitorDoGitHub(rodador: falso)
        _ = await leitor.ler()
        _ = await leitor.ler()
        #expect(
            await falso.chamadas[1] == [
                "api", "-i", "notifications?participating=true&per_page=50",
                "-H", "If-None-Match: \"e1\"",
                "-H", "If-Modified-Since: Fri, 04 Dec 2026 12:00:00 GMT",
            ])
    }

    @Test func condicionaisSoAtualizamNo200() async {
        let falso = RodadorFalso([
            http200("ETag: \"e1\"\r\n", corpo: umaThread),
            saida(1, "HTTP/2.0 304 Not Modified\r\nETag: \"outro\"\r\n\r\n"),
            saida(1, "HTTP/2.0 304 Not Modified\r\n\r\n"),
        ])
        let leitor = LeitorDoGitHub(rodador: falso)
        _ = await leitor.ler()
        _ = await leitor.ler()
        _ = await leitor.ler()
        #expect(await falso.chamadas[2].contains("If-None-Match: \"e1\""))
    }

    @Test func status304ComExit1ESemMudanca() async {
        let leitor = LeitorDoGitHub(rodador: RodadorFalso([saida(1, "HTTP/2.0 304 Not Modified\r\n\r\n")]))
        #expect(await leitor.ler() == .semMudanca)
    }

    @Test func respeitaPollInterval() async {
        let a = LeitorDoGitHub(rodador: RodadorFalso([http200("X-Poll-Interval: 120\r\n", corpo: "[]")]))
        #expect(await a.intervalo == .seconds(60))
        _ = await a.ler()
        #expect(await a.intervalo == .seconds(120))
        let b = LeitorDoGitHub(rodador: RodadorFalso([http200("X-Poll-Interval: 5\r\n", corpo: "[]")]))
        _ = await b.ler()
        #expect(await b.intervalo == .seconds(60))
    }

    @Test func rodadorNilDaFalha() async {
        #expect(await LeitorDoGitHub(rodador: RodadorFalso([nil])).ler() == .falhou)
        #expect(await LeitorDoGitHub(rodador: RodadorFalso([saida(0, "lixo")])).ler() == .falhou)
        let nao = LeitorDoGitHub(rodador: RodadorFalso([saida(1, "HTTP/2.0 401 Unauthorized\r\n\r\n{}")]))
        #expect(await nao.ler() == .deslogado)
        // 403 é limite de uso ou SSO, não falta de login: tenta de novo.
        let limite = LeitorDoGitHub(rodador: RodadorFalso([saida(1, "HTTP/2.0 403 Forbidden\r\n\r\n{}")]))
        #expect(await limite.ler() == .falhou)
    }

    @Test func corpoQueNaoEListaDaFalha() async {
        let leitor = LeitorDoGitHub(rodador: RodadorFalso([http200(corpo: "{}")]))
        #expect(await leitor.ler() == .falhou)
    }

    @Test func executavelInexistente() async {
        let rodador = RodadorDeGhReal(executavel: URL(fileURLWithPath: "/nao/existe/gh"))
        #expect(await rodador.rodar(["--version"]) == nil)
    }

    @Test func rodadorRealCapturaSaidaEStatus() async {
        let rodador = RodadorDeGhReal(executavel: URL(fileURLWithPath: "/bin/echo"))
        let saida = await rodador.rodar(["oi"])
        #expect(saida?.status == 0)
        #expect(saida.map { String(decoding: $0.stdout, as: UTF8.self) } == "oi\n")
    }

    @Test func prazoEncerraOProcesso() async {
        let rodador = RodadorDeGhReal(executavel: URL(fileURLWithPath: "/bin/sleep"), prazo: .milliseconds(200))
        #expect(await rodador.rodar(["30"]) == nil)
    }

    @Test func localizaNoPath() throws {
        let pasta = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: pasta) }
        let gh = pasta.appendingPathComponent("gh")
        try Data("#!/bin/sh\n".utf8).write(to: gh)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: gh.path)
        #expect(localizarGh(caminhos: [], path: "/x:\(pasta.path)")?.path == gh.path)
        #expect(localizarGh(caminhos: [], path: "/x") == nil)
    }
}
