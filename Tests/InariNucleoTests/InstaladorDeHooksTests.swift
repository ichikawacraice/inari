import Foundation
import Testing
@testable import InariNucleo

@Suite struct InstaladorDeHooksTests {
    let hook = "/Applications/Inari.app/Contents/MacOS/inari-hook"
    var instalador: InstaladorDeHooks { InstaladorDeHooks(caminhoDoHook: hook) }

    static let eventos = [
        "PermissionRequest", "PreToolUse", "Notification", "Stop",
        "StopFailure", "SessionStart", "SessionEnd", "UserPromptSubmit",
        "PostToolBatch",
    ]

    func objeto(_ dados: Data) throws -> NSDictionary {
        try #require(try JSONSerialization.jsonObject(with: dados) as? NSDictionary)
    }

    func json(_ texto: String) -> Data { Data(texto.utf8) }

    func pastaUnica() throws -> URL {
        let pasta = FileManager.default.temporaryDirectory
            .appendingPathComponent("inari-testes-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
        return pasta
    }

    let terceiros = """
    {"permissions":{"allow":["Bash(ls)"]},"statusLine":{"type":"command","command":"x"},
     "hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"/usr/bin/outro"}]}]}}
    """

    @Test func instalaEmArquivoAusente() throws {
        let saida = try objeto(instalador.comHooks(nil))
        #expect(Set(saida.allKeys as! [String]) == ["hooks"])
        let hooks = try #require(saida["hooks"] as? NSDictionary)
        #expect(Set(hooks.allKeys as! [String]) == Set(Self.eventos))
        let pre = try #require(hooks["PreToolUse"] as? [NSDictionary])
        let esperado: NSDictionary = [
            "matcher": "AskUserQuestion",
            "hooks": [["type": "command", "command": "\"\(hook)\"", "timeout": 130]],
        ]
        #expect(pre == [esperado])
        let stop = try #require(hooks["Stop"] as? [NSDictionary])
        let esperadoStop: NSDictionary = [
            "hooks": [["type": "command", "command": "\"\(hook)\"", "timeout": 5]],
        ]
        #expect(stop == [esperadoStop])
        let perm = try #require(hooks["PermissionRequest"] as? [NSDictionary])
        let h = try #require(perm.first?["hooks"] as? [NSDictionary])
        #expect(h.first?["timeout"] as? Int == 130)
    }

    @Test func jsonInvalidoNaoGrava() throws {
        let pasta = try pastaUnica()
        defer { try? FileManager.default.removeItem(at: pasta) }
        let arquivo = pasta.appendingPathComponent("settings.json")
        try Data("{".utf8).write(to: arquivo)
        #expect(throws: ErroDoInstalador.jsonInvalido) { try instalador.instalar(em: arquivo) }
        #expect(try Data(contentsOf: arquivo) == Data("{".utf8))
        #expect(try FileManager.default.contentsOfDirectory(atPath: pasta.path) == ["settings.json"])
    }

    @Test func raizQueNaoEObjetoEInvalida() {
        #expect(throws: ErroDoInstalador.jsonInvalido) { try instalador.comHooks(json("[1]")) }
        #expect(throws: ErroDoInstalador.jsonInvalido) { try instalador.semHooks(json("[1]")) }
    }

    @Test func preservaHooksDeTerceiros() throws {
        let saida = try objeto(instalador.comHooks(json(terceiros)))
        #expect(saida["permissions"] as? NSDictionary == ["allow": ["Bash(ls)"]])
        #expect(saida["statusLine"] != nil)
        let pre = try #require((saida["hooks"] as? NSDictionary)?["PreToolUse"] as? [NSDictionary])
        #expect(pre.count == 2)
        let primeiro = try #require((pre[0]["hooks"] as? [NSDictionary])?.first)
        #expect(primeiro["command"] as? String == "/usr/bin/outro")
        #expect(pre[1]["matcher"] as? String == "AskUserQuestion")
    }

    @Test func instalarDuasVezesEhIgualAUma() throws {
        let uma = try instalador.comHooks(json(terceiros))
        let duas = try instalador.comHooks(uma)
        #expect(try objeto(uma).isEqual(objeto(duas)))

        let pasta = try pastaUnica()
        defer { try? FileManager.default.removeItem(at: pasta) }
        let arquivo = pasta.appendingPathComponent("settings.json")
        try json(terceiros).write(to: arquivo)
        let backup = try instalador.instalar(em: arquivo)
        #expect(backup != nil)
        #expect(try instalador.instalar(em: arquivo) == nil)
    }

    @Test func caminhoNovoTrocaEntradasDoInari() throws {
        let uma = try instalador.comHooks(nil)
        let outro = InstaladorDeHooks(caminhoDoHook: "/novo/inari-hook")
        let saida = try objeto(outro.comHooks(uma))
        let stop = try #require((saida["hooks"] as? NSDictionary)?["Stop"] as? [NSDictionary])
        #expect(stop.count == 1)
        #expect(String(decoding: try outro.comHooks(uma), as: UTF8.self).contains("/novo/inari-hook"))
        #expect(!String(decoding: try outro.comHooks(uma), as: UTF8.self).contains("Applications"))
    }

    @Test func desinstalarDevolveOOriginal() throws {
        for original in [terceiros, "{\"permissions\":{}}", "{}"] {
            let ida = try instalador.comHooks(json(original))
            let volta = try instalador.semHooks(ida)
            #expect(try objeto(volta).isEqual(objeto(json(original))))
        }
    }

    @Test func removeSoOsDoInari() throws {
        let ida = try instalador.comHooks(json(terceiros))
        let volta = try objeto(instalador.semHooks(ida))
        let pre = try #require((volta["hooks"] as? NSDictionary)?["PreToolUse"] as? [NSDictionary])
        #expect(pre.count == 1)
        #expect(pre[0]["matcher"] as? String == "Bash")
    }

    @Test func caminhoComEspaco() throws {
        let i = InstaladorDeHooks(caminhoDoHook: "/Users/Fulano de Tal/inari-hook")
        let saida = String(decoding: try i.comHooks(nil), as: UTF8.self)
        #expect(saida.contains("\\\"/Users/Fulano de Tal/inari-hook\\\""))
    }

    @Test func estaInstalado() throws {
        #expect(!instalador.estaInstalado(nil))
        #expect(!instalador.estaInstalado(json(terceiros)))
        #expect(try instalador.estaInstalado(instalador.comHooks(nil)))
        #expect(!instalador.estaInstalado(json("{")))
    }

    @Test func desinstalarGravaBackupERemove() throws {
        let pasta = try pastaUnica()
        defer { try? FileManager.default.removeItem(at: pasta) }
        let arquivo = pasta.appendingPathComponent("settings.json")
        try instalador.comHooks(json(terceiros)).write(to: arquivo)
        let backup = try #require(try instalador.desinstalar(de: arquivo))
        #expect(backup.lastPathComponent.hasPrefix("settings.json.bak-inari-"))
        #expect(FileManager.default.fileExists(atPath: backup.path))
        #expect(try instalador.estaInstalado(Data(contentsOf: arquivo)) == false)
        #expect(try instalador.desinstalar(de: arquivo) == nil)
    }

    @Test func instalarEmArquivoAusenteCriaSemBackup() throws {
        let pasta = try pastaUnica()
        defer { try? FileManager.default.removeItem(at: pasta) }
        let arquivo = pasta.appendingPathComponent("settings.json")
        #expect(try instalador.instalar(em: arquivo) == nil)
        #expect(try instalador.estaInstalado(Data(contentsOf: arquivo)))
    }

    // MARK: Correções da revisão

    @Test func blocoMistoMantemTerceiro() throws {
        let misto = """
        {"hooks":{"Stop":[{"hooks":[
          {"type":"command","command":"/usr/bin/meu-som"},
          {"type":"command","command":"\\"\(hook)\\"","timeout":5}]}]}}
        """
        let volta = try objeto(instalador.semHooks(json(misto)))
        let stop = try #require((volta["hooks"] as? NSDictionary)?["Stop"] as? [NSDictionary])
        #expect(stop.count == 1)
        let itens = try #require(stop[0]["hooks"] as? [NSDictionary])
        #expect(itens == [["type": "command", "command": "/usr/bin/meu-som"]])
        let ida = try objeto(instalador.comHooks(json(misto)))
        let stop2 = try #require((ida["hooks"] as? NSDictionary)?["Stop"] as? [NSDictionary])
        #expect(stop2.count == 2)
        #expect((stop2[0]["hooks"] as? [NSDictionary])?.count == 1)
    }

    @Test func scriptParecidoNuncaETocado() throws {
        let parecido = """
        {"hooks":{"Stop":[{"hooks":[{"type":"command","command":"~/bin/inari-hook-log.sh"}]}]}}
        """
        let ida = try objeto(instalador.comHooks(json(parecido)))
        let stop = try #require((ida["hooks"] as? NSDictionary)?["Stop"] as? [NSDictionary])
        #expect(stop.count == 2)
        let volta = try objeto(instalador.semHooks(json(parecido)))
        #expect(volta.isEqual(try objeto(json(parecido))))
        #expect(try objeto(instalador.semHooks(instalador.comHooks(json(parecido)))).isEqual(objeto(json(parecido))))
    }

    @Test func symlinkContinuaSymlink() throws {
        let pasta = try pastaUnica()
        defer { try? FileManager.default.removeItem(at: pasta) }
        let real = pasta.appendingPathComponent("real")
        let dotfiles = pasta.appendingPathComponent("link")
        try FileManager.default.createDirectory(at: real, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: dotfiles, withIntermediateDirectories: true)
        let alvo = real.appendingPathComponent("settings.json")
        try json(terceiros).write(to: alvo)
        let link = dotfiles.appendingPathComponent("settings.json")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: alvo)
        let backup = try #require(try instalador.instalar(em: link))
        let destino = try? FileManager.default.destinationOfSymbolicLink(atPath: link.path)
        #expect(destino == alvo.path)
        #expect(try instalador.estaInstalado(Data(contentsOf: alvo)))
        #expect(backup.resolvingSymlinksInPath().deletingLastPathComponent().path
                == real.resolvingSymlinksInPath().path)
        #expect(try FileManager.default.contentsOfDirectory(atPath: dotfiles.path) == ["settings.json"])
    }

    @Test func naoSobraTemporarioEmErro() throws {
        let pasta = try pastaUnica()
        defer { try? FileManager.default.removeItem(at: pasta) }
        let arquivo = pasta.appendingPathComponent("settings.json")
        try json("{}").write(to: arquivo)
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: pasta.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: pasta.path) }
        #expect(throws: (any Error).self) { try instalador.instalar(em: arquivo) }
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: pasta.path)
        #expect(try FileManager.default.contentsOfDirectory(atPath: pasta.path) == ["settings.json"])
    }

    @Test func estaInstaladoExigeCaminhoAtual() throws {
        let outro = InstaladorDeHooks(caminhoDoHook: "/novo/inari-hook")
        let comOutro = try outro.comHooks(nil)
        #expect(!instalador.estaInstalado(comOutro))
        #expect(outro.estaInstalado(comOutro))
        let semMatcher = String(decoding: try instalador.comHooks(nil), as: UTF8.self)
            .replacingOccurrences(of: "\"AskUserQuestion\"", with: "\"Outro\"")
        #expect(!instalador.estaInstalado(json(semMatcher)))
    }

    @Test func estruturaInesperadaEInvalida() {
        #expect(throws: ErroDoInstalador.jsonInvalido) { try instalador.comHooks(json("{\"hooks\":[]}")) }
        #expect(throws: ErroDoInstalador.jsonInvalido) { try instalador.semHooks(json("{\"hooks\":\"x\"}")) }
        #expect(throws: ErroDoInstalador.jsonInvalido) { try instalador.comHooks(json("{\"hooks\":{\"Stop\":{}}}")) }
        #expect(throws: ErroDoInstalador.jsonInvalido) { try instalador.semHooks(json("{\"hooks\":{\"Stop\":1}}")) }
    }

    @Test func descreveOsEventosQueGrava() {
        let descricao = InstaladorDeHooks.eventosGravados
        #expect(descricao.map(\.nome) == Self.eventos)
        #expect(descricao.first { $0.nome == "PreToolUse" }?.matcher == "AskUserQuestion")
        #expect(descricao.first { $0.nome == "PermissionRequest" }?.timeout == 130)
    }

    @Test func caminhoDoHookSoExisteDentroDeUmApp() {
        let app = URL(fileURLWithPath: "/Applications/Inari.app", isDirectory: true)
        #expect(InstaladorDeHooks.caminhoDoHook(noApp: app) == "/Applications/Inari.app/Contents/Helpers/inari-hook")
        let solto = URL(fileURLWithPath: "/Users/x/inari/.build/debug", isDirectory: true)
        #expect(InstaladorDeHooks.caminhoDoHook(noApp: solto) == nil)
    }
}
