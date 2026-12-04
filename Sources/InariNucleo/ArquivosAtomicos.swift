import Foundation

/// Cria a pasta (e as de cima) com `0700`.
func criarPastaPrivada(_ dir: URL) {
    try? FileManager.default.createDirectory(
        at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
}

func renomearArquivo(_ de: URL, _ para: URL) throws {
    if rename(de.path, para.path) != 0 {
        let codigo = errno
        try? FileManager.default.removeItem(at: de)
        throw NSError(domain: NSPOSIXErrorDomain, code: Int(codigo))
    }
}

/// Temporário + `rename`; o arquivo fica 0600.
func escreverAtomico(_ caminho: URL, _ dados: String) throws {
    criarPastaPrivada(caminho.deletingLastPathComponent())
    let tmp = URL(fileURLWithPath: caminho.path + ".troca-tmp")
    try Data(dados.utf8).write(to: tmp)
    try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: tmp.path)
    try renomearArquivo(tmp, caminho)
}

/// Origem ausente apaga o destino; senão copia (clona no APFS) para temporário (0600, mesma data de modificação) e renomeia.
public func copiarArquivo(de origem: URL, para destino: URL) throws {
    let fm = FileManager.default
    guard fm.fileExists(atPath: origem.path) else {
        try? fm.removeItem(at: destino)
        return
    }
    criarPastaPrivada(destino.deletingLastPathComponent())
    let tmp = URL(fileURLWithPath: destino.path + ".troca-tmp")
    try? fm.removeItem(at: tmp)
    try fm.copyItem(at: origem, to: tmp)
    var atributos: [FileAttributeKey: Any] = [.posixPermissions: 0o600]
    if let d = try? fm.attributesOfItem(atPath: origem.path)[.modificationDate] as? Date {
        atributos[.modificationDate] = d
    }
    try fm.setAttributes(atributos, ofItemAtPath: tmp.path)
    try renomearArquivo(tmp, destino)
}
