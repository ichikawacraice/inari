import Foundation

/// Regra de permissão do Claude Code (`Bash(swift test *)`), o que o "Sempre permitir" grava (INA-F48).
public struct RegraDePermissao: Codable, Sendable, Equatable {
    public var ferramenta: String
    /// `nil` = a ferramenta inteira (MCP).
    public var conteudo: String?

    public init(ferramenta: String, conteudo: String?) {
        self.ferramenta = ferramenta
        self.conteudo = conteudo
    }

    public var texto: String { conteudo.map { "\(ferramenta)(\($0))" } ?? ferramenta }
}

/// O que o "Sempre permitir" grava e se o operador deve ser avisado: `arriscada` quando o comando
/// ou a regra tocam algo destrutivo, de rede ou amplo demais (a regra continua oferecida, com aviso).
public struct RegraDeSempre: Sendable, Equatable {
    public var regras: [RegraDePermissao]
    public var arriscada: Bool

    public init(regras: [RegraDePermissao], arriscada: Bool) {
        self.regras = regras
        self.arriscada = arriscada
    }
}

/// Arquivo onde o Claude Code grava a regra (destino `localSettings`).
public let arquivoDaRegraSempre = ".claude/settings.local.json"

/// Regra mais estreita que serve para o "Sempre permitir", ou `nil` quando o botão não deve aparecer.
/// Sem regra confiável (sem sugestão, fora da pasta, `.claude`/`.git`/`.env*`, outra ferramenta): `nil`.
public func regraParaSempre(de evento: EventoDeHook, produto: Produto) -> RegraDeSempre? {
    guard produto == .claude, evento.nome == "PermissionRequest",
          let ferramenta = evento.ferramenta, ferramenta != "AskUserQuestion" else { return nil }
    if ferramenta.hasPrefix("mcp__") {
        return RegraDeSempre(regras: [RegraDePermissao(ferramenta: ferramenta, conteudo: nil)], arriscada: true)
    }
    switch ferramenta {
    case "Bash": return regraDeBash(evento)
    case "WebFetch": return regraDeWebFetch(evento)
    case "Edit", "Write", "MultiEdit", "NotebookEdit": return regraDeArquivo(evento, regra: "Edit")
    case "Read": return regraDeArquivo(evento, regra: "Read")
    default: return nil
    }
}

private func regraDeBash(_ evento: EventoDeHook) -> RegraDeSempre? {
    guard case .objeto(let entrada)? = evento.entrada,
          case .texto(let comando)? = entrada["command"],
          case .lista(let sugestoes)? = evento.sugestoes else { return nil }
    var regras: [RegraDePermissao] = []
    var arriscada = !comandoSeguro(comando)
    for sugestao in sugestoes {
        guard case .objeto(let s) = sugestao,
              case .texto("addRules")? = s["type"], case .texto("allow")? = s["behavior"],
              case .lista(let lista)? = s["rules"] else { continue }
        for item in lista {
            guard case .objeto(let r) = item, case .texto("Bash")? = r["toolName"],
                  case .texto(let conteudo)? = r["ruleContent"], !conteudo.isEmpty else { return nil }
            if !prefixoSeguro(conteudo) { arriscada = true }
            regras.append(RegraDePermissao(ferramenta: "Bash", conteudo: conteudo))
        }
    }
    return regras.isEmpty ? nil : RegraDeSempre(regras: regras, arriscada: arriscada)
}

private func regraDeWebFetch(_ evento: EventoDeHook) -> RegraDeSempre? {
    guard case .objeto(let entrada)? = evento.entrada, case .texto(let url)? = entrada["url"],
          let u = URL(string: url), let esquema = u.scheme?.lowercased(), esquema == "http" || esquema == "https",
          let host = u.host, !host.isEmpty else { return nil }
    return RegraDeSempre(regras: [RegraDePermissao(ferramenta: "WebFetch", conteudo: "domain:\(host)")], arriscada: true)
}

private func regraDeArquivo(_ evento: EventoDeHook, regra: String) -> RegraDeSempre? {
    guard case .objeto(let entrada)? = evento.entrada else { return nil }
    let caminho: String
    if case .texto(let c)? = entrada["file_path"] { caminho = c }
    else if case .texto(let c)? = entrada["notebook_path"] { caminho = c }
    else { return nil }
    let pasta = URL(fileURLWithPath: evento.pasta).standardized.path
    let arquivo = URL(fileURLWithPath: caminho).standardized.path
    guard arquivo.hasPrefix(pasta + "/") else { return nil }
    let componentes = arquivo.dropFirst(pasta.count + 1).split(separator: "/").map(String.init)
    guard let nome = componentes.last,
          !componentes.contains(where: { $0 == ".claude" || $0 == ".git" || $0.hasPrefix(".env") }) else { return nil }
    let relativa = componentes.dropLast().joined(separator: "/")
    let conteudo = relativa.isEmpty ? "/" + nome : "/" + relativa + "/**"
    return RegraDeSempre(regras: [RegraDePermissao(ferramenta: regra, conteudo: conteudo)], arriscada: false)
}

/// Regra de Bash sem curinga no meio, sem encadeamento e sem comando de risco.
func prefixoSeguro(_ conteudo: String) -> Bool {
    var resto = conteudo
    if resto.hasSuffix(":*") { resto.removeLast(2) }
    else if resto.hasSuffix(" *") { resto.removeLast(2) }
    let proibidos = Set("*?;&|<>$`(){}\n\r")
    guard !resto.isEmpty, !resto.contains(where: proibidos.contains) else { return false }
    return segmentoSeguro(resto.split(separator: " ").map(String.init))
}

/// Comando inteiro sem substituição, redirecionamento para arquivo ou trecho de risco.
func comandoSeguro(_ comando: String) -> Bool {
    guard !comando.contains("`"), !comando.contains("$(") else { return false }
    var limpo = comando
    for ruido in ["2>&1", ">&2", "2>/dev/null", ">/dev/null"] {
        limpo = limpo.replacingOccurrences(of: ruido, with: " ")
    }
    guard !limpo.contains(">") else { return false }
    let trechos = limpo
        .replacingOccurrences(of: "&&", with: "\n")
        .replacingOccurrences(of: "||", with: "\n")
        .components(separatedBy: CharacterSet(charactersIn: ";|&\n\r"))
    return trechos.allSatisfy { trecho in
        let palavras = trecho.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
        return palavras.isEmpty || segmentoSeguro(palavras)
    }
}

private let comandosProibidos: Set<String> = [
    "rm", "rmdir", "unlink", "shred", "truncate", "dd", "mkfs", "diskutil", "mv", "cp", "tee", "ln",
    "sudo", "su", "doas", "chmod", "chown", "chgrp", "kill", "pkill", "killall", "launchctl",
    "shutdown", "reboot", "halt", "curl", "wget", "ssh", "scp", "sftp", "rsync", "nc", "ncat",
    "telnet", "ftp", "open", "osascript", "defaults", "security", "xattr", "crontab", "eval", "exec",
    "source", ".", "sh", "bash", "zsh", "fish", "env", "xargs", "find", "python", "python2", "python3",
    "node", "deno", "ruby", "perl", "php", "npx", "pnpx", "bunx", "docker", "kubectl", "gcloud",
    "gsutil", "aws", "supabase", "vercel", "firebase", "terraform",
]

/// Um trecho de comando (palavras já separadas), sem o curinga final.
func segmentoSeguro(_ palavras: [String]) -> Bool {
    guard let primeira = palavras.first else { return false }
    let comando = primeira.split(separator: "/", omittingEmptySubsequences: true).last.map(String.init) ?? primeira
    guard !comandosProibidos.contains(comando) else { return false }
    let segunda = palavras.count > 1 ? palavras[1] : nil
    switch comando {
    case "git":
        return segunda.map { ["status", "diff", "log", "show", "add", "commit", "fetch", "blame", "grep",
                              "ls-files", "rev-parse", "describe", "shortlog"].contains($0) } ?? false
    case "gh":
        guard let segunda, ["pr", "run", "issue", "repo"].contains(segunda), palavras.count > 2 else { return false }
        return ["view", "list", "diff", "checks", "status", "watch"].contains(palavras[2])
    case "npm", "pnpm", "yarn", "bun":
        guard let segunda, ["test", "run", "lint", "build", "typecheck"].contains(segunda) else { return false }
        if segunda == "run" { return palavras.count > 2 && palavras[2] != "*" }
        return true
    default:
        return true
    }
}
