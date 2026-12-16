import Foundation

/// O que o Inari lê no Mac (Ajustes → Conexões). Só Claude Code e Codex instalam algo: hooks.
public enum FonteDoInari: String, CaseIterable, Sendable {
    case orca, claudeCode, codex, kit, github, musica, calendario
}

/// O que existe neste Mac. GitHub, música e calendário não se detectam aqui (o `gh`, o app de música e
/// a permissão do Calendário têm estado próprio).
public struct ConexoesDetectadas: Equatable, Sendable {
    public var orca: Bool
    public var claudeCode: Bool
    public var codex: Bool
    public var kit: Bool

    public init(orca: Bool, claudeCode: Bool, codex: Bool, kit: Bool) {
        self.orca = orca
        self.claudeCode = claudeCode
        self.codex = codex
        self.kit = kit
    }

    /// Orca pelo `orca`; Claude Code por `~/.claude`; Codex por `~/.codex` (ou `CODEX_HOME`); kit pela pasta `perguntas/` em `raizDoKit()` (a mesma regra que mostra a aba Perguntas).
    public static func lerDoMac(ambiente: [String: String] = ProcessInfo.processInfo.environment) -> ConexoesDetectadas {
        let casa = FileManager.default.homeDirectoryForCurrentUser
        return ConexoesDetectadas(
            orca: localizarOrca(path: ambiente["PATH"]) != nil,
            claudeCode: pastaExiste(casa.appending(path: ".claude", directoryHint: .isDirectory)),
            codex: pastaExiste(PastaDoCodex.raiz(ambiente: ambiente)),
            kit: pastaExiste(PastaDePerguntas(raiz: raizDoKit(ambiente: ambiente)).perguntas))
    }
}

private func pastaExiste(_ url: URL) -> Bool {
    var pasta: ObjCBool = false
    return FileManager.default.fileExists(atPath: url.path, isDirectory: &pasta) && pasta.boolValue
}

/// O que vale sugerir ligar: detectado e ainda desligado. Com o Orca ligado, os hooks do Claude Code e do
/// Codex só servem a sessões fora dele, então não são sugeridos (o operador ainda pode instalar).
public func conexoesASugerir(
    _ d: ConexoesDetectadas, orcaLigado: Bool, hooksDoClaude: Bool, hooksDoCodex: Bool
) -> [FonteDoInari] {
    let orcaCobre = d.orca && orcaLigado
    var lista: [FonteDoInari] = []
    if d.orca && !orcaLigado { lista.append(.orca) }
    if d.claudeCode && !hooksDoClaude && !orcaCobre { lista.append(.claudeCode) }
    if d.codex && !hooksDoCodex && !orcaCobre { lista.append(.codex) }
    return lista
}

/// O hook roda num terminal ou chat do Orca (medido no Orca 1.4.308): terminais com os hooks de status do Orca
/// recebem `ORCA_AGENT_HOOK_PORT`; chats recebem `ORCA_STRUCTURED_SESSION=1`. O Orca já mostra essas sessões.
public func hookDentroDoOrca(_ ambiente: [String: String]) -> Bool {
    !(ambiente["ORCA_AGENT_HOOK_PORT"] ?? "").isEmpty || ambiente["ORCA_STRUCTURED_SESSION"] == "1"
}
