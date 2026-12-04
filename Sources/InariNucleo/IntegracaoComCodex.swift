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
