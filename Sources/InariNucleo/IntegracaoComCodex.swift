import Foundation

/// Onde o Codex guarda seus arquivos: `CODEX_HOME` (quando não vazio) ou `~/.codex`.
public enum PastaDoCodex {
    public static func raiz(ambiente: [String: String] = ProcessInfo.processInfo.environment) -> URL {
        if let casa = ambiente["CODEX_HOME"], !casa.isEmpty {
            return URL(fileURLWithPath: casa, isDirectory: true)
        }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex", isDirectory: true)
    }

    public static var hooks: URL { raiz().appendingPathComponent("hooks.json") }
    public static var indiceDeSessoes: URL { raiz().appendingPathComponent("session_index.jsonl") }
}

/// Título da conversa no Codex: `thread_name` da última linha do índice com este `id`.
/// Arquivo ausente, linha inválida ou nome vazio são ignorados.
public func tituloDaSessaoDoCodex(_ id: String, indice: URL) -> String? {
    guard !id.isEmpty, let dados = try? Data(contentsOf: indice) else { return nil }
    var titulo: String?
    for linha in String(decoding: dados, as: UTF8.self).split(whereSeparator: \.isNewline) {
        guard let objeto = try? JSONSerialization.jsonObject(with: Data(linha.utf8)) as? [String: Any],
            objeto["id"] as? String == id, let nome = objeto["thread_name"] as? String, !nome.isEmpty
        else { continue }
        titulo = nome
    }
    return titulo
}

/// Cópia fixa do `inari-hook` para o `hooks.json` do Codex (INA-F41). O Codex só roda hook em que o operador
/// confiou, e a confiança vale pelo texto do comando: apontar para o `.app` pediria nova confiança a cada build
/// em outro lugar. O caminho fica fixo; o conteúdo acompanha o app que abriu por último.
public enum HookFixo {
    /// `~/Library/Application Support/Inari/hook/`
    public static var pastaPadrao: URL { Caminhos.pastaDeDados.appending(path: "hook", directoryHint: .isDirectory) }

    public static func caminho(pasta: URL = pastaPadrao) -> URL {
        pasta.appending(path: "inari-hook", directoryHint: .notDirectory)
    }

    /// Copia `origem` para o caminho fixo quando falta ou difere (troca atômica, `0755`). Com `soSeExistir`,
    /// só atualiza a cópia já instalada. Devolve o caminho fixo, ou `nil` se não há cópia ou ela falhou.
    @discardableResult
    public static func atualizar(origem: URL, pasta: URL = pastaPadrao, soSeExistir: Bool = false) -> URL? {
        let gestor = FileManager.default
        let destino = caminho(pasta: pasta)
        let existe = gestor.fileExists(atPath: destino.path)
        if soSeExistir && !existe { return nil }
        guard let novo = try? Data(contentsOf: origem) else { return nil }
        if existe, (try? Data(contentsOf: destino)) == novo { return destino }
        let temporario = pasta.appending(path: ".\(UUID().uuidString).tmp", directoryHint: .notDirectory)
        do {
            try gestor.createDirectory(at: pasta, withIntermediateDirectories: true)
            try gestor.copyItem(at: origem, to: temporario)
            try gestor.setAttributes([.posixPermissions: 0o755], ofItemAtPath: temporario.path)
        } catch {
            try? gestor.removeItem(at: temporario)
            return nil
        }
        // `rename` troca o arquivo de uma vez: um Codex rodando o hook antigo não vê arquivo pela metade.
        guard rename(temporario.path, destino.path) == 0 else {
            try? gestor.removeItem(at: temporario)
            return nil
        }
        return destino
    }
}
