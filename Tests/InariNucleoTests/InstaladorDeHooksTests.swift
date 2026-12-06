import Foundation
import Testing
@testable import InariNucleo

@Suite struct InstaladorDeHooksTests {
    let hook = "/Applications/Inari.app/Contents/MacOS/inari-hook"
    var instalador: InstaladorDeHooks { InstaladorDeHooks(caminhoDoHook: hook) }

    static let eventos = [
        "PermissionRequest", "PreToolUse", "Notification", "Stop",
        "StopFailure", "SessionStart", "SessionEnd", "UserPromptSubmit",
        "PostToolBatch", "PostToolUse", "PostToolUseFailure",
    ]

    /// Instalação de antes do INA-F13: os 9 eventos antigos.
    func instalacaoAntiga() -> Data {
        func bloco(_ matcher: String?, _ timeout: Int) -> [String: Any] {
            var b: [String: Any] = ["hooks": [["type": "command", "command": "\"\(hook)\"", "timeout": timeout]]]
            if let matcher { b["matcher"] = matcher }
            return b
        }
        let hooks: [String: Any] = [
            "PermissionRequest": [bloco(nil, 130)],
            "PreToolUse": [bloco("AskUserQuestion", 130)],
            "Notification": [bloco(nil, 5)], "Stop": [bloco(nil, 5)], "StopFailure": [bloco(nil, 5)],
            "SessionStart": [bloco(nil, 5)], "SessionEnd": [bloco(nil, 5)],
            "UserPromptSubmit": [bloco(nil, 5)], "PostToolBatch": [bloco(nil, 5)],
        ]
        return try! JSONSerialization.data(withJSONObject: ["hooks": hooks])
    }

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
        // Toda ferramenta, uma entrada só (INA-F51): a pergunta e a sessão sugerida vêm por ela.
        let esperado: NSDictionary = [
            "hooks": [["type": "command", "command": "\"\(hook)\"", "timeout": 130]],
        ]
        #expect(pre == [esperado])
        for nome in ["PostToolUse", "PostToolUseFailure"] {
            let pos = try #require(hooks[nome] as? [NSDictionary])
            let esperadoPos: NSDictionary = [
                "hooks": [["type": "command", "command": "\"\(hook)\"", "timeout": 5]],
            ]
            #expect(pos == [esperadoPos])
        }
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
        #expect(pre.last?["matcher"] == nil)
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
        // Hooks de antes do INA-F51 (sem o PostToolUseFailure) não contam como instalados.
        let semFalha = String(decoding: try instalador.comHooks(nil), as: UTF8.self)
            .replacingOccurrences(of: "\"PostToolUseFailure\"", with: "\"Outro\"")
        #expect(!instalador.estaInstalado(json(semFalha)))
    }

    @Test func estruturaInesperadaEInvalida() {
        #expect(throws: ErroDoInstalador.jsonInvalido) { try instalador.comHooks(json("{\"hooks\":[]}")) }
        #expect(throws: ErroDoInstalador.jsonInvalido) { try instalador.semHooks(json("{\"hooks\":\"x\"}")) }
        #expect(throws: ErroDoInstalador.jsonInvalido) { try instalador.comHooks(json("{\"hooks\":{\"Stop\":{}}}")) }
        #expect(throws: ErroDoInstalador.jsonInvalido) { try instalador.semHooks(json("{\"hooks\":{\"Stop\":1}}")) }
    }

    @Test func duasEntradasDoMesmoEventoConvivem() throws {
        let uma = try instalador.comHooks(json(terceiros))
        let pre = try #require((try objeto(uma)["hooks"] as? NSDictionary)?["PreToolUse"] as? [NSDictionary])
        #expect(pre.compactMap { $0["matcher"] as? String } == ["Bash"])
        #expect(pre.count == 2)
        for bloco in pre.dropFirst() {
            let itens = try #require(bloco["hooks"] as? [NSDictionary])
            #expect(itens.first?["command"] as? String == "\"\(hook)\"")
        }
        #expect(try objeto(instalador.comHooks(uma)).isEqual(objeto(uma)))
        #expect(try objeto(instalador.semHooks(uma)).isEqual(objeto(json(terceiros))))
    }

    @Test func instalacaoAntigaNaoContaComoInstalada() throws {
        let antiga = instalacaoAntiga()
        #expect(!instalador.estaInstalado(antiga))
        let comTerceiro = try objeto(antiga).mutableCopy() as! NSMutableDictionary
        let hooksAntigos = try #require(comTerceiro["hooks"] as? NSDictionary).mutableCopy() as! NSMutableDictionary
        let terceiro: NSDictionary = ["matcher": "Bash", "hooks": [["type": "command", "command": "/usr/bin/outro"]]]
        hooksAntigos["PreToolUse"] = [terceiro] + (hooksAntigos["PreToolUse"] as! [Any])
        comTerceiro["hooks"] = hooksAntigos
        let dados = try JSONSerialization.data(withJSONObject: comTerceiro)
        let novo = try instalador.comHooks(dados)
        #expect(instalador.estaInstalado(novo))
        let hooks = try #require(try objeto(novo)["hooks"] as? NSDictionary)
        let pre = try #require(hooks["PreToolUse"] as? [NSDictionary])
        #expect(pre.compactMap { $0["matcher"] as? String } == ["Bash"])
        #expect(pre.count == 2)
        let pos = try #require(hooks["PostToolUse"] as? [NSDictionary])
        #expect(pos.count == 1 && pos[0]["matcher"] == nil)
        #expect(InstaladorDeHooks.eventosGravados.count == 11)
    }

    @Test func descreveOsEventosQueGrava() {
        let descricao = InstaladorDeHooks.eventosGravados
        #expect(descricao.map(\.nome) == Self.eventos)
        #expect(descricao.allSatisfy { $0.matcher == nil })
        #expect(descricao.first { $0.nome == "PreToolUse" }?.timeout == 130)
        #expect(descricao.first { $0.nome == "PermissionRequest" }?.timeout == 130)
        #expect(Set(descricao).count == descricao.count)
    }

    // MARK: Codex (INA-F41)

    var instaladorCodex: InstaladorDeHooks { InstaladorDeHooks(caminhoDoHook: "/x/inari-hook", produto: .codex) }

    @Test func codexInstalaOitoEventosComArgumento() throws {
        let saida = try objeto(instaladorCodex.comHooks(nil))
        let hooks = try #require(saida["hooks"] as? NSDictionary)
        let esperados: [(String, Int)] = [
            ("PermissionRequest", 130), ("PreToolUse", 5), ("Stop", 5), ("Interrupt", 3), ("UserPromptSubmit", 5),
            ("SessionStart", 5), ("SessionEnd", 3), ("PostToolUse", 5),
        ]
        #expect(Set(hooks.allKeys as! [String]) == Set(esperados.map(\.0)))
        #expect(InstaladorDeHooks.eventosGravados(para: .codex).map(\.nome) == esperados.map(\.0))
        #expect(InstaladorDeHooks.eventosGravados(para: .codex).map(\.timeout) == esperados.map(\.1))
        for (nome, timeout) in esperados {
            let lista = try #require(hooks[nome] as? [NSDictionary])
            #expect(lista.count == 1)
            #expect(lista[0]["matcher"] == nil)
            let item = try #require((lista[0]["hooks"] as? [NSDictionary])?.first)
            #expect(item["command"] as? String == "\"/x/inari-hook\" codex")
            #expect(item["timeout"] as? Int == timeout)
        }
        #expect(instaladorCodex.estaInstalado(try instaladorCodex.comHooks(nil)))
    }

    @Test func codexPreservaHooksDeTerceiros() throws {
        let outro = """
        {"hooks":{"Stop":[{"hooks":[{"type":"command","command":"/usr/bin/outro"}]}]}}
        """
        let ida = try objeto(instaladorCodex.comHooks(json(outro)))
        let stop = try #require((ida["hooks"] as? NSDictionary)?["Stop"] as? [NSDictionary])
        #expect(stop.count == 2)
        let volta = try instaladorCodex.semHooks(instaladorCodex.comHooks(json(outro)))
        #expect(try objeto(volta).isEqual(objeto(json(outro))))
    }

    @Test func codexEstaInstaladoSoComArgumento() throws {
        let doClaude = InstaladorDeHooks(caminhoDoHook: "/x/inari-hook")
        let hooksClaude = try doClaude.comHooks(nil)
        #expect(!instaladorCodex.estaInstalado(hooksClaude))
        // Mesmos eventos do Codex, mas com o comando do Claude (sem argumento).
        let semArgumento = String(decoding: try instaladorCodex.comHooks(nil), as: UTF8.self)
            .replacingOccurrences(of: " codex\"", with: "\"")
        #expect(!instaladorCodex.estaInstalado(json(semArgumento)))
        #expect(!doClaude.estaInstalado(try instaladorCodex.comHooks(nil)))
    }

    @Test func codexNaoMexeNosEventosSoDoClaude() throws {
        let comClaude = try InstaladorDeHooks(caminhoDoHook: "/x/inari-hook").comHooks(nil)
        let saida = try objeto(instaladorCodex.comHooks(comClaude))
        let hooks = try #require(saida["hooks"] as? NSDictionary)
        #expect(hooks["Notification"] != nil)
        let stop = try #require(hooks["Stop"] as? [NSDictionary])
        #expect(stop.count == 1)
        let item = try #require((stop[0]["hooks"] as? [NSDictionary])?.first)
        #expect(item["command"] as? String == "\"/x/inari-hook\" codex")
    }

    @Test func caminhoDoHookSoExisteDentroDeUmApp() {
        let app = URL(fileURLWithPath: "/Applications/Inari.app", isDirectory: true)
        #expect(InstaladorDeHooks.caminhoDoHook(noApp: app) == "/Applications/Inari.app/Contents/Helpers/inari-hook")
        let solto = URL(fileURLWithPath: "/Users/x/inari/.build/debug", isDirectory: true)
        #expect(InstaladorDeHooks.caminhoDoHook(noApp: solto) == nil)
    }

    @Test func temHooksDoInari() throws {
        let dados = try InstaladorDeHooks(caminhoDoHook: "/a/Inari.app/Contents/Helpers/inari-hook").comHooks(nil)
        #expect(InstaladorDeHooks.temHooksDoInari(dados))
        #expect(InstaladorDeHooks.temHooksDoInari(try instalador.comHooks(nil)))
        let outro = Data(#"{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"outro"}]}]}}"#.utf8)
        #expect(!InstaladorDeHooks.temHooksDoInari(outro))
        #expect(!InstaladorDeHooks.temHooksDoInari(nil))
        #expect(!InstaladorDeHooks.temHooksDoInari(Data("x".utf8)))
    }
}
