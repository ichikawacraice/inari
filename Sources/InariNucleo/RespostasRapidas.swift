import Foundation

private let primeirasPalavrasDeSimNao: Set<String> = [
    "posso", "pode", "podemos", "devo", "sigo", "seguimos", "sigamos", "quer", "querem", "faço", "mergeio",
    "abro", "mando", "continuo", "prossigo", "aplico", "confirma", "confirmo", "rodo", "subo", "publico",
    "crio", "apago", "removo", "fecho", "deixo", "mantenho", "troco",
]

/// Começos de pergunta de sim/não em inglês (INA-F90): a fala do Claude pode vir nos dois idiomas.
private let comecosDeSimNaoEmIngles: [String] = [
    "should i", "shall i", "can i", "may i", "could i", "do you want", "would you like", "want me to",
    "ok to", "okay to", "is it ok", "is it okay", "go ahead", "proceed", "continue", "ready to",
]

/// Respostas rápidas do cartão "Esperando você" (INA-F56), deduzidas da fala e da pergunta final.
/// Letras em linhas (A, B, C, D) valem primeiro; depois "A ou B" na pergunta; depois sim/não.
/// Sem pergunta, ou sem padrão claro, devolve `[]`.
public func respostasRapidas(fala: String, pergunta: String?) -> [String] {
    guard let pergunta, !pergunta.isEmpty else { return [] }
    let letras = letrasDeOpcao(em: fala)
    if letras.count >= 2 { return letras }
    if temTokenSolto("A", em: pergunta), temTokenSolto("B", em: pergunta), (pergunta.contains(" ou ") || pergunta.contains(" or ")) {
        return ["A", "B"]
    }
    let minuscula = pergunta.lowercased()
    if minuscula.contains("(sim/não)") || minuscula.contains("(s/n)")
        || minuscula.contains("(yes/no)") || minuscula.contains("(y/n)") { return simENao() }
    guard !pergunta.contains(" ou "), !pergunta.contains(" or ") else { return [] }
    let comeco = minuscula.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    if comecosDeSimNaoEmIngles.contains(where: { comeco.hasPrefix($0) }) { return simENao() }
    if let primeira = pergunta.split(whereSeparator: \.isWhitespace).first,
        primeirasPalavrasDeSimNao.contains(
            primeira.lowercased().trimmingCharacters(in: .punctuationCharacters))
    {
        return simENao()
    }
    return []
}

/// Linhas "A) x", "(B) x", "C. x", "D: x" ou "A - x" (com marcador de lista e `**` opcionais), em sequência a partir de A.
private func letrasDeOpcao(em fala: String) -> [String] {
    var esperada: UInt8 = 65  // "A"
    var achadas: [String] = []
    for linha in fala.split(whereSeparator: \.isNewline) {
        guard esperada <= 68, let letra = letraDaOpcao(String(linha)), letra == esperada else { continue }
        achadas.append(String(UnicodeScalar(letra)))
        esperada += 1
    }
    return achadas
}

private func letraDaOpcao(_ linha: String) -> UInt8? {
    var t = linha.replacingOccurrences(of: "**", with: "").trimmingCharacters(in: .whitespaces)
    if let m = t.firstMatch(of: /^(?:[-*•]|\d+\.)\s+/) { t = String(t[m.range.upperBound...]) }
    guard let m = t.wholeMatch(of: /\(?([A-D])(?:\)|\.|:|\s-)\s*(\S.*)/) else { return nil }
    return m.1.utf8.first
}

private func temTokenSolto(_ token: String, em texto: String) -> Bool {
    texto.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).contains { $0 == token }
}

/// Rótulo e texto enviado ao Claude: os dois seguem o idioma do app.
private func simENao() -> [String] { [tr("Sim", "Yes"), tr("Não", "No")] }
