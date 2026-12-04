import Foundation

/// O título que a barra lateral do app mostra para uma sessão do Code, lido (só leitura) de
/// `claude-code-sessions/<conta>/<organização>/<sessaoDoApp>.json`, chave `title`.
/// A troca de conta copia a entrada: com cópias em mais de uma conta, vale a de `titleSetAtMs` maior.
/// Id inseguro, arquivo ausente ou formato desconhecido → `nil` (o cartão usa a reserva `projeto · id`).
public func tituloDaSessao(_ sessaoDoApp: String?, em raiz: URL) -> String? {
    guard let sessaoDoApp, idDeSessaoSeguro(sessaoDoApp) else { return nil }
    let arquivo = sessaoDoApp + ".json"
    var melhor: (titulo: String, quando: Double)?
    for conta in subpastas(raiz) {
        for org in subpastas(conta) {
            guard let lido = lerTitulo(org.appendingPathComponent(arquivo)) else { continue }
            if melhor == nil || lido.quando > melhor!.quando { melhor = lido }
        }
    }
    return melhor?.titulo
}

/// Só letras, dígitos, `-` e `_`: nada de `/` ou `..` que leve o caminho para fora da pasta.
private func idDeSessaoSeguro(_ id: String) -> Bool {
    !id.isEmpty && id.count <= 100
        && id.unicodeScalars.allSatisfy { CharacterSet.alphanumerics.contains($0) || $0 == "-" || $0 == "_" }
        && id.allSatisfy(\.isASCII)
}

private func subpastas(_ dir: URL) -> [URL] {
    let itens = (try? FileManager.default.contentsOfDirectory(
        at: dir, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])) ?? []
    return itens.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
}

private func lerTitulo(_ caminho: URL) -> (titulo: String, quando: Double)? {
    guard let dados = try? Data(contentsOf: caminho),
        let obj = try? JSONSerialization.jsonObject(with: dados) as? [String: Any],
        let bruto = obj["title"] as? String
    else { return nil }
    let titulo = bruto.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !titulo.isEmpty else { return nil }
    return (titulo, (obj["titleSetAtMs"] as? NSNumber)?.doubleValue ?? 0)
}
