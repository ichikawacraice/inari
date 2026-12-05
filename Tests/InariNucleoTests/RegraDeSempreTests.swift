import Foundation
import Testing
@testable import InariNucleo

@Suite struct RegraDeSempreTests {
    func bash(_ comando: String, regra: String?, pasta: String = "/p") -> EventoDeHook {
        let sugestoes: ValorJSON? = regra.map {
            .lista([.objeto([
                "type": .texto("addRules"),
                "rules": .lista([.objeto(["toolName": .texto("Bash"), "ruleContent": .texto($0)])]),
                "behavior": .texto("allow"),
                "destination": .texto("localSettings"),
            ])])
        }
        return EventoDeHook(
            nome: "PermissionRequest", sessao: "s", pasta: pasta, ferramenta: "Bash",
            entrada: .objeto(["command": .texto(comando)]), sugestoes: sugestoes)
    }

    func arquivo(_ ferramenta: String, _ caminho: String, pasta: String = "/p", chave: String = "file_path") -> EventoDeHook {
        EventoDeHook(
            nome: "PermissionRequest", sessao: "s", pasta: pasta, ferramenta: ferramenta,
            entrada: .objeto([chave: .texto(caminho)]))
    }

    @Test func bashComSugestao() throws {
        let e = bash("swift test --help | head -1", regra: "swift test *")
        let sempre = try #require(regraParaSempre(de: e, produto: .claude))
        let regras = sempre.regras
        #expect(sempre.arriscada == false)
        #expect(regras == [RegraDePermissao(ferramenta: "Bash", conteudo: "swift test *")])
        #expect(regras[0].texto == "Bash(swift test *)")
    }

    @Test func bashSemSugestao() {
        #expect(regraParaSempre(de: bash("swift test", regra: nil), produto: .claude) == nil)
        var e = bash("swift test", regra: nil)
        e.sugestoes = .lista([.objeto(["type": .texto("setMode"), "mode": .texto("acceptEdits"), "destination": .texto("session")])])
        #expect(regraParaSempre(de: e, produto: .claude) == nil)
    }

    @Test func destrutivosComAviso() {
        let tabela: [(String, String)] = [
            ("rm -rf .build", "rm -rf *"),
            ("git push origin x", "git push *"),
            ("curl https://x", "curl *"),
            ("swift build && rm -rf .build", "swift build *"),
            ("git status > saida.txt", "git status *"),
            ("echo $(whoami)", "echo *"),
            ("npx foo", "npx foo"),
            ("git log", "git *"),
            ("FOO=1 rm x", "git status *"), ("command rm x", "git status *"), ("builtin rm x", "git status *"),
            ("\\rm x", "git status *"), ("'rm' x", "git status *"), ("\"rm\" x", "git status *"),
            ("(rm -rf x)", "git status *"), ("{ rm -rf x; }", "git status *"), ("! rm x", "git status *"),
            ("if true; then rm x; fi", "git status *"), ("nohup rm x", "git status *"), ("time rm x", "git status *"),
            ("timeout 5 rm x", "git status *"), ("nice rm x", "git status *"), ("caffeinate rm x", "git status *"),
            ("watch rm x", "git status *"), ("xcrun rm x", "git status *"), ("cat <(curl x)", "git status *"),
            ("awk 'BEGIN{system(\"rm x\")}'", "git status *"), ("sed -i s/a/b/ f", "git status *"),
            ("pip install x", "git status *"), ("brew uninstall x", "git status *"),
            ("FOO=1 rm x", "FOO=1 rm *"), ("\\rm x", "\\rm *"), ("command rm x", "command rm *"),
            ("timeout 5 x", "timeout *"), ("nohup x", "nohup *"),
        ]
        for (comando, regra) in tabela {
            #expect(regraParaSempre(de: bash(comando, regra: regra), produto: .claude)?.arriscada == true, "\(comando) | \(regra)")
        }
    }

    @Test func segurosComBotao() {
        let tabela: [(String, String)] = [
            ("git status --short", "git status *"),
            ("swift test 2>&1 | tail -5", "swift test *"),
            ("gh pr view 49", "gh pr view *"),
            ("npm run lint", "npm run lint *"),
        ]
        for (comando, regra) in tabela {
            #expect(regraParaSempre(de: bash(comando, regra: regra), produto: .claude)?.arriscada == false, "\(comando) | \(regra)")
        }
    }

    @Test func codexNuncaOferece() {
        let e = bash("swift test --help | head -1", regra: "swift test *")
        #expect(regraParaSempre(de: e, produto: .codex) == nil)
    }

    @Test func arquivoNoProjeto() {
        #expect(regraParaSempre(de: arquivo("Write", "/p/notas/a.txt"), produto: .claude)?.arriscada == false)
        #expect(regraParaSempre(de: arquivo("Write", "/p/notas/a.txt"), produto: .claude)?.regras
            == [RegraDePermissao(ferramenta: "Edit", conteudo: "/notas/**")])
        #expect(regraParaSempre(de: arquivo("Edit", "/p/a.txt"), produto: .claude)?.regras
            == [RegraDePermissao(ferramenta: "Edit", conteudo: "/a.txt")])
        #expect(regraParaSempre(de: arquivo("Read", "/p/src/x.swift"), produto: .claude)?.regras
            == [RegraDePermissao(ferramenta: "Read", conteudo: "/src/**")])
        #expect(regraParaSempre(de: arquivo("NotebookEdit", "/p/n/a.ipynb", chave: "notebook_path"), produto: .claude)?.regras
            == [RegraDePermissao(ferramenta: "Edit", conteudo: "/n/**")])
    }

    @Test func arquivoProibido() {
        for caminho in ["/p/.claude/settings.local.json", "/p/.git/config", "/p/.env.local", "/outra/a.txt", "/p/../q/a.txt"] {
            #expect(regraParaSempre(de: arquivo("Write", caminho), produto: .claude) == nil, "\(caminho)")
        }
    }

    @Test func arquivoComCuringaNoCaminho() {
        for caminho in ["/p/*/a.txt", "/p/x/**/a", "/p/a[b]/c", "/p/a?/c", "/p/{a,b}/c", "/p/a\\b/c"] {
            #expect(regraParaSempre(de: arquivo("Write", caminho), produto: .claude) == nil, "\(caminho)")
        }
    }

    @Test func arquivoMaiusculasEProibidosExtras() {
        for caminho in ["/p/.Claude/settings.json", "/p/.GIT/config", "/p/.ENV", "/p/.mcp.json", "/p/.husky/pre-commit",
                        "/p/.gitconfig", "/p/.gitmodules", "/p/.vscode/tasks.json"] {
            #expect(regraParaSempre(de: arquivo("Write", caminho), produto: .claude) == nil, "\(caminho)")
        }
        #expect(regraParaSempre(de: arquivo("Write", "/P/a.txt"), produto: .claude)?.regras
            == [RegraDePermissao(ferramenta: "Edit", conteudo: "/a.txt")])
    }

    @Test func arquivoComSymlinkParaFora() throws {
        let fm = FileManager.default
        let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("inari-sym-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: tmp) }
        let proj = tmp.appendingPathComponent("proj"), fora = tmp.appendingPathComponent("fora")
        try fm.createDirectory(at: proj.appendingPathComponent("sub"), withIntermediateDirectories: true)
        try fm.createDirectory(at: fora, withIntermediateDirectories: true)
        try fm.createSymbolicLink(at: proj.appendingPathComponent("link"), withDestinationURL: fora)
        #expect(regraParaSempre(de: arquivo("Write", proj.path + "/link/a.txt", pasta: proj.path), produto: .claude) == nil)
        #expect(regraParaSempre(de: arquivo("Write", proj.path + "/sub/a.txt", pasta: proj.path), produto: .claude)?.regras
            == [RegraDePermissao(ferramenta: "Edit", conteudo: "/sub/**")])
    }

    @Test func regraBashVazia() {
        for regra in ["*", ":*", " *", " "] {
            #expect(regraParaSempre(de: bash("ls", regra: regra), produto: .claude) == nil, "'\(regra)'")
        }
    }

    @Test func startSessionSemBotao() {
        var e = bash("x", regra: nil)
        e.ferramenta = "mcp__claude-cowork__start_session"
        #expect(regraParaSempre(de: e, produto: .claude) == nil)
    }

    @Test func mcpEWebFetchComAviso() {
        var e = bash("x", regra: nil)
        e.ferramenta = "mcp__x__y"
        let mcp = regraParaSempre(de: e, produto: .claude)
        #expect(mcp?.regras == [RegraDePermissao(ferramenta: "mcp__x__y", conteudo: nil)])
        #expect(mcp?.arriscada == true)
        #expect(mcp?.regras[0].texto == "mcp__x__y")
        e.ferramenta = "WebFetch"
        e.entrada = .objeto(["url": .texto("https://docs.swift.org/a")])
        let web = regraParaSempre(de: e, produto: .claude)
        #expect(web?.regras == [RegraDePermissao(ferramenta: "WebFetch", conteudo: "domain:docs.swift.org")])
        #expect(web?.arriscada == true)
        e.entrada = .objeto(["url": .texto("ftp://x.org/a")])
        #expect(regraParaSempre(de: e, produto: .claude) == nil)
        e.ferramenta = "WebSearch"
        #expect(regraParaSempre(de: e, produto: .claude) == nil)
    }

    @Test func decodificaSugestoes() throws {
        let json = #"{"session_id":"s","cwd":"/p","hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"command":"swift test"},"permission_suggestions":[{"type":"addRules","rules":[{"toolName":"Bash","ruleContent":"swift test *"}],"behavior":"allow","destination":"localSettings"}]}"#
        let e = try JSONDecoder().decode(EventoDeHook.self, from: Data(json.utf8))
        #expect(e.sugestoes != nil)
        #expect(regraParaSempre(de: e, produto: .claude)?.regras == [RegraDePermissao(ferramenta: "Bash", conteudo: "swift test *")])
    }
}
