import Foundation

/// Quem sabe criar uma sessão nova no app do Claude, na pasta pedida (o app implementa pela Acessibilidade).
public protocol CriaSessao: Sendable {
    func criar(_ texto: String, naPasta pasta: String) async -> ResultadoDoEnvio
}

public let linkDeSessaoNova = URL(string: "claude://code/new?source=desktop_action")!
public let urlDaTelaDeSessaoNova = "https://claude.ai/epitaxy"
public let prefixoDoSeletorDePasta = "Pasta: "

/// `home` no começo vira `~`: `/Users/x/Dev/inari` → `~/Dev/inari`; a própria `home` → `~`.
public func abreviarPasta(_ pasta: String, home: String) -> String {
    let base = home.count > 1 && home.hasSuffix("/") ? String(home.dropLast()) : home
    guard !base.isEmpty, base != "/" else { return pasta }
    if pasta == base { return "~" }
    if pasta.hasPrefix(base + "/") { return "~" + pasta.dropFirst(base.count) }
    return pasta
}

/// O título que o seletor de pasta mostra: `Pasta: ~/Developer/Projects/inari`.
public func tituloDoSeletorDePasta(_ pasta: String, home: String) -> String {
    prefixoDoSeletorDePasta + abreviarPasta(pasta, home: home)
}

/// Índice do item do menu de pastas recentes que é esta pasta. O app mostra o nome da pasta e, quando o
/// nome se repete, `nome pasta-de-cima`. Só devolve com exatamente um candidato; ambíguo ou ausente → `nil`.
public func itemDaPasta(_ pasta: String, em titulos: [String], home: String) -> Int? {
    let url = URL(fileURLWithPath: pasta)
    let nome = url.lastPathComponent
    guard !nome.isEmpty, nome != "/" else { return nil }
    let pai = abreviarPasta(url.deletingLastPathComponent().path, home: home)
    let comPai = titulos.indices.filter { titulos[$0] == "\(nome) \(pai)" }
    if comPai.count == 1 { return comPai[0] }
    if comPai.count > 1 { return nil }
    let iguais = titulos.indices.filter { titulos[$0] == nome }
    let parecidos = titulos.contains { $0.hasPrefix(nome + " ") }
    return iguais.count == 1 && !parecidos ? iguais[0] : nil
}

public struct SessaoRecente: Sendable, Equatable, Identifiable {
    public var sessaoDoApp: String
    public var titulo: String
    public var pasta: String
    public var ultimaAtividade: Date
    public var id: String { sessaoDoApp }

    public init(sessaoDoApp: String, titulo: String, pasta: String, ultimaAtividade: Date) {
        self.sessaoDoApp = sessaoDoApp
        self.titulo = titulo
        self.pasta = pasta
        self.ultimaAtividade = ultimaAtividade
    }
}

/// As sessões não arquivadas do app, lidas (só leitura) de `raiz/<conta>/<org>/local_*.json`, da mais recente
/// para a mais antiga. A troca de conta copia a entrada: a de `lastActivityAt` maior vale.
public func sessoesRecentes(em raiz: URL, limite: Int = 20) -> [SessaoRecente] {
    var porId: [String: SessaoRecente] = [:]
    for conta in subpastasDe(raiz) {
        for org in subpastasDe(conta) {
            let arquivos = (try? FileManager.default.contentsOfDirectory(
                at: org, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
            for arquivo in arquivos where arquivo.pathExtension == "json" && arquivo.lastPathComponent.hasPrefix("local_") {
                guard let lida = lerSessaoRecente(arquivo) else { continue }
                if let atual = porId[lida.sessaoDoApp], atual.ultimaAtividade >= lida.ultimaAtividade { continue }
                porId[lida.sessaoDoApp] = lida
            }
        }
    }
    let ordenadas = porId.values.sorted {
        $0.ultimaAtividade != $1.ultimaAtividade ? $0.ultimaAtividade > $1.ultimaAtividade : $0.sessaoDoApp < $1.sessaoDoApp
    }
    return Array(ordenadas.prefix(max(0, limite)))
}

/// As pastas das sessões, sem repetir, na ordem.
public func pastasRecentes(_ sessoes: [SessaoRecente]) -> [String] {
    var vistas = Set<String>()
    return sessoes.map(\.pasta).filter { vistas.insert($0).inserted }
}

private func subpastasDe(_ dir: URL) -> [URL] {
    let itens = (try? FileManager.default.contentsOfDirectory(
        at: dir, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])) ?? []
    return itens.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
}

private func lerSessaoRecente(_ caminho: URL) -> SessaoRecente? {
    guard let dados = try? Data(contentsOf: caminho),
        let obj = try? JSONSerialization.jsonObject(with: dados) as? [String: Any],
        (obj["isArchived"] as? Bool) != true,
        let id = obj["sessionId"] as? String, linkSeguroDaSessao(id) != nil,
        let bruto = obj["title"] as? String,
        let pasta = (obj["originCwd"] as? String) ?? (obj["cwd"] as? String), !pasta.isEmpty
    else { return nil }
    let titulo = bruto.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !titulo.isEmpty else { return nil }
    let ms = (obj["lastActivityAt"] as? NSNumber)?.doubleValue ?? 0
    return SessaoRecente(sessaoDoApp: id, titulo: titulo, pasta: pasta, ultimaAtividade: Date(timeIntervalSince1970: ms / 1000))
}
