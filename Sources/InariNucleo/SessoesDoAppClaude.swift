import Foundation

/// Lê as sessões direto do app Claude (`claude-code-sessions/<conta>/<org>/local_*.json`), sem depender do kit.
/// Só lê: nada é gravado.
public struct LeitorDeSessoesDoAppClaude: Sendable {
    private struct Lida: Sendable {
        let sessao: SessaoDoApp
        let cliSessionId: String?
        let carimbo: Double
    }

    public let raiz: URL
    public let transcritos: URL
    private let cache = CacheDeArquivos<Lida>()
    private let cacheDeCauda = CacheDeArquivos<Bool>()
    private let indice = IndiceDeTranscritos()

    /// - Parameters:
    ///   - raiz: `claude-code-sessions` do app.
    ///   - transcritos: `~/.claude/projects`.
    public init(raiz: URL, transcritos: URL) {
        self.raiz = raiz
        self.transcritos = transcritos
    }

    public var existe: Bool {
        var pasta: ObjCBool = false
        return FileManager.default.fileExists(atPath: raiz.path, isDirectory: &pasta) && pasta.boolValue
    }

    public func ler(conta: String?, agora: Date) -> SessoesDoApp {
        guard existe else { return SessoesDoApp(lidoEm: nil, sessoes: []) }
        var vistos: Set<String> = []
        var melhores: [String: Lida] = [:]
        // Data e tamanho vêm na listagem (uma chamada por pasta): um `stat` por arquivo custava ~1 s em 5 mil entradas.
        let chaves: [URLResourceKey] = [.contentModificationDateKey, .fileSizeKey]
        for pasta in pastasDeOrg(conta: conta) {
            let urls = (try? FileManager.default.contentsOfDirectory(at: pasta, includingPropertiesForKeys: chaves)) ?? []
            for url in urls where url.lastPathComponent.hasPrefix("local_") && url.pathExtension == "json" {
                guard let valores = try? url.resourceValues(forKeys: Set(chaves)),
                      let data = valores.contentModificationDate else { continue }
                vistos.insert(url.path)
                guard let lida = lerComCache(url, data: data, tamanho: valores.fileSize ?? 0) else { continue }
                if let atual = melhores[lida.sessao.id], atual.carimbo >= lida.carimbo { continue }
                melhores[lida.sessao.id] = lida
            }
        }
        cache.manter(vistos)

        let vivas = Set(melhores.values.filter { !$0.sessao.arquivada }.compactMap(\.cliSessionId))
        let andamento = turnosAbertos(vivas, agora: agora)
        let sessoes = melhores.values.map { l -> SessaoDoApp in
            let s = l.sessao
            let rodando = !s.arquivada && (l.cliSessionId.map(andamento.contains) ?? false)
            return SessaoDoApp(
                id: s.id, titulo: s.titulo, projeto: s.projeto, arquivada: s.arquivada, rodando: rodando,
                pr: s.pr, prEstado: s.prEstado, ultimaAtividade: s.ultimaAtividade, link: s.link)
        }.sorted { $0.id < $1.id }
        return SessoesDoApp(lidoEm: agora, sessoes: sessoes)
    }

    /// Dos ids do CLI pedidos, os de transcrito (`<transcritos>/<pasta>/<id>.jsonl`) mexido há até 30 min com o turno
    /// aberto. Só abre o transcrito das sessões vivas: varrer todos custaria segundos a cada releitura. O caminho vem do
    /// índice (um `stat` por sessão viva, não um por pasta); a cauda lida fica em cache por caminho, data e tamanho.
    private func turnosAbertos(_ clis: Set<String>, agora: Date) -> Set<String> {
        guard !clis.isEmpty else { return [] }
        var remontou = indice.remontarSePreciso(clis, transcritos: transcritos, agora: agora)
        while true {
            var abertos: Set<String> = []
            var sumiu = false
            for cli in clis {
                guard let arquivo = indice.url(cli) else { continue }
                // `attributesOfItem`, não `resourceValues`: a URL do índice vive entre leituras e guardaria a data velha.
                guard let atributos = try? FileManager.default.attributesOfItem(atPath: arquivo.path),
                      let data = atributos[.modificationDate] as? Date else { sumiu = true; continue }
                guard agora.timeIntervalSince(data) <= ListaDeConversas.emAndamentoEm else { continue }
                let tamanho = (atributos[.size] as? NSNumber)?.intValue ?? 0
                let aberto: Bool
                if let achado = cacheDeCauda.procurar(arquivo.path, data: data, tamanho: tamanho), let valor = achado {
                    aberto = valor
                } else {
                    aberto = ListaDeConversas.turnoAberto(ListaDeConversas.lerCauda(arquivo, 256 * 1024))
                    cacheDeCauda.guardar(arquivo.path, data: data, tamanho: tamanho, valor: aberto)
                }
                if aberto { abertos.insert(cli) }
            }
            // Um caminho do índice sumiu: remonta já, uma vez por leitura.
            if sumiu && !remontou {
                indice.remontar(transcritos: transcritos, agora: agora)
                remontou = true
                continue
            }
            return abertos
        }
    }

    private func pastasDeOrg(conta: String?) -> [URL] {
        let fm = FileManager.default
        func subpastas(_ dir: URL) -> [URL] {
            ((try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.isDirectoryKey])) ?? [])
                .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
        }
        if let conta {
            let dir = raiz.appendingPathComponent(conta, isDirectory: true)
            var pasta: ObjCBool = false
            if fm.fileExists(atPath: dir.path, isDirectory: &pasta), pasta.boolValue { return subpastas(dir) }
        }
        return subpastas(raiz).flatMap(subpastas)
    }

    private func lerComCache(_ url: URL, data: Date, tamanho: Int) -> Lida? {
        if let achado = cache.procurar(url.path, data: data, tamanho: tamanho) { return achado }
        let valor = tamanho <= Self.limiteDeBytes ? Self.lerObjeto(url).flatMap(Self.interpretar) : nil
        cache.guardar(url.path, data: data, tamanho: tamanho, valor: valor)
        return valor
    }

    /// As entradas do app passam de 1 MiB (a mediana é ~165 KiB): o limite só barra arquivo absurdo.
    static let limiteDeBytes = 16 * 1024 * 1024

    /// `JSONSerialization`, não `JSONOrdenado`: aqui não se regrava nada, e a primeira leitura passa por centenas de MiB.
    private static func lerObjeto(_ url: URL) -> [String: Any]? {
        guard let dados = try? Data(contentsOf: url) else { return nil }
        return (try? JSONSerialization.jsonObject(with: dados)) as? [String: Any]
    }

    private static func numero(_ v: Any?) -> Double {
        guard let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return 0 }
        let d = n.doubleValue
        guard d.isFinite, d > 0, d < 1e15 else { return 0 }
        return d
    }

    private static func texto(_ v: Any?) -> String? { v as? String }

    private static func interpretar(_ json: [String: Any]) -> Lida? {
        guard let id = texto(json["sessionId"]), !id.isEmpty else { return nil }
        let titulo = texto(json["title"])
        let origem = texto(json["originCwd"]) ?? texto(json["cwd"])
        var arquivada = false
        if let n = json["isArchived"] as? NSNumber, CFGetTypeID(n) == CFBooleanGetTypeID() { arquivada = n.boolValue }

        var pr: Int?
        var prEstado: String?
        for p in (json["prs"] as? [[String: Any]]) ?? [] {
            let n = numero(p["prNumber"])
            guard n > 0, n == n.rounded(), n < 1e12 else { continue }
            pr = Int(n)
            prEstado = texto(p["state"])
        }

        var link: URL?
        if id.range(of: #"^local_[A-Za-z0-9-]+$"#, options: .regularExpression) != nil {
            link = URL(string: "claude://claude.ai/epitaxy/\(id)")
        }
        let atividade = numero(json["lastActivityAt"])
        let carimbo = max(atividade, numero(json["archiveSetAtMs"]))
        let vazio = titulo?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true
        let sessao = SessaoDoApp(
            id: id, titulo: vazio ? id : titulo!, projeto: projetoDaPasta(origem), arquivada: arquivada,
            rodando: false, pr: pr, prEstado: prEstado,
            ultimaAtividade: atividade > 0 ? Date(timeIntervalSince1970: atividade / 1000) : nil, link: link)
        return Lida(sessao: sessao, cliSessionId: texto(json["cliSessionId"]), carimbo: carimbo)
    }
}

/// Índice id do CLI -> transcrito (`<transcritos>/<pasta>/<id>.jsonl`). Montar lista as subpastas e os nomes de cada uma,
/// sem `stat`. Id repetido em duas pastas: fica o primeiro listado (não custa outro `stat` por arquivo). Classe
/// compartilhada de propósito: o leitor é `Sendable` e copiado entre tasks.
final class IndiceDeTranscritos: @unchecked Sendable {
    /// Com cli vivo ausente do índice, só remonta se a última montagem tem pelo menos isto.
    static let remontagemMinima: TimeInterval = 60

    private let trava = NSLock()
    private var urls: [String: URL] = [:]
    private var montadoEm: Date?

    func url(_ cli: String) -> URL? { trava.withLock { urls[cli] } }

    /// Remonta se nunca montou, ou se falta algum cli vivo e a última montagem é de `remontagemMinima` atrás ou mais.
    /// Devolve se remontou.
    @discardableResult
    func remontarSePreciso(_ clis: Set<String>, transcritos: URL, agora: Date) -> Bool {
        let precisa = trava.withLock { () -> Bool in
            guard let montado = montadoEm else { return true }
            return clis.contains { urls[$0] == nil } && agora.timeIntervalSince(montado) >= Self.remontagemMinima
        }
        if precisa { remontar(transcritos: transcritos, agora: agora) }
        return precisa
    }

    func remontar(transcritos: URL, agora: Date) {
        let fm = FileManager.default
        var novo: [String: URL] = [:]
        let pastas = (try? fm.contentsOfDirectory(at: transcritos, includingPropertiesForKeys: nil)) ?? []
        for pasta in pastas {
            for url in (try? fm.contentsOfDirectory(at: pasta, includingPropertiesForKeys: nil)) ?? []
            where url.pathExtension == "jsonl" {
                let id = url.deletingPathExtension().lastPathComponent
                if novo[id] == nil { novo[id] = url }
            }
        }
        trava.withLock {
            urls = novo
            montadoEm = agora
        }
    }
}

/// Junta as sessões lidas do app com as do kit: com o arquivo do kit fresco, o que ele traz vence (`rodando`, PR) e o que
/// só ele traz entra; velho, é ignorado. O projeto fica o lido do app (o kit só sabe a pasta do worktree).
public func unirSessoes(proprias: SessoesDoApp, doKit: SessoesDoApp, agora: Date) -> SessoesDoApp {
    let lidoEm = proprias.lidoEm ?? doKit.lidoEm
    let fresco = doKit.lidoEm.map { agora.timeIntervalSince($0) <= leituraFrescaSegundos } ?? false
    guard fresco else { return SessoesDoApp(lidoEm: lidoEm, sessoes: proprias.sessoes) }
    var sessoes = proprias.sessoes
    for s in doKit.sessoes {
        guard let i = sessoes.firstIndex(where: { $0.id == s.id }) else { sessoes.append(s); continue }
        sessoes[i] = SessaoDoApp(
            id: s.id, titulo: s.titulo, projeto: sessoes[i].projeto ?? s.projeto, arquivada: s.arquivada,
            rodando: s.rodando, pr: s.pr, prEstado: s.prEstado, ultimaAtividade: s.ultimaAtividade, link: s.link)
    }
    return SessoesDoApp(lidoEm: lidoEm, sessoes: sessoes)
}

extension LeituraDoKit {
    /// A mesma leitura com outras sessões do app (as unidas por `unirSessoes`).
    public func comApp(_ app: SessoesDoApp) -> LeituraDoKit {
        LeituraDoKit(
            itens: itens, custos: custos, app: app, ausente: ausente, perguntas: perguntas, projetos: projetos)
    }
}
