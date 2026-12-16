import Foundation

// Leitura dos arquivos do kit que a aba Sessões mostra: itens, custo, sessões do app e ausente.
// Só lê; nada aqui grava em `<raiz>/`.

public struct MarcoDeEtapa: Sendable, Equatable {
    public let etapa: String
    public let em: Date
}

public struct AndamentoDoItem: Sendable, Equatable {
    public let feito: String?
    public let falta: String?
    public let em: Date?
}

public struct EntregaDoItem: Sendable, Equatable {
    public let desfecho: String
    public let resultado: String?
    public let medido: String?
    public let naoMedido: String?
    public let proximos: [String]
    public let em: Date?
}

public struct ItemDoKit: Sendable, Equatable, Identifiable {
    public let id: String
    public let projeto: String
    public let numero: String
    public let sigla: String
    public var rotulo: String { "\(sigla)-\(numero)" }
    public let titulo: String
    public let etapa: String?
    public let sessao: String?
    public let pr: Int?
    public let historico: [MarcoDeEtapa]
    public let criadoEm: Date?
    public let atualizadoEm: Date?
    public let andamento: AndamentoDoItem?
    public let entrega: EntregaDoItem?
}

public struct CustoDoItem: Sendable, Equatable {
    public let equivalente: Double
    public let chamadas: Int
    public let compactacoes: Int
    public let contextoMax: Int
}

public struct SessaoDoApp: Sendable, Equatable {
    public let id: String
    public let titulo: String
    public let projeto: String?
    public let arquivada: Bool
    public let rodando: Bool
    public let pr: Int?
    public let prEstado: String?
    public let ultimaAtividade: Date?
    public let link: URL?
}

public struct SessoesDoApp: Sendable, Equatable {
    public let lidoEm: Date?
    public let sessoes: [SessaoDoApp]

    public static let nenhuma = SessoesDoApp(lidoEm: nil, sessoes: [])
}

public struct ModoAusente: Sendable, Equatable {
    public let ligado: Bool
    public let desde: Date?
    public let ate: Date?
    public let por: String?
}

public struct LeituraDoKit: Sendable, Equatable {
    public let itens: [ItemDoKit]
    /// Chave: `ItemDoKit.id`.
    public let custos: [String: CustoDoItem]
    public let app: SessoesDoApp
    public let ausente: ModoAusente?
    /// Só as abertas.
    public let perguntas: [PerguntaDoKit]
    public let projetos: [String]
}

/// `…/<repo>/.claude/worktrees/<n>` e `…/worktrees/<repo>/<n>` contam como o repositório; senão, o último
/// componente. Sem barra final.
public func projetoDaPasta(_ cwd: String?) -> String? {
    guard var partes = cwd?.split(separator: "/", omittingEmptySubsequences: true).map(String.init),
          !partes.isEmpty else { return nil }
    if partes.count >= 4, partes[partes.count - 2] == "worktrees", partes[partes.count - 3] == ".claude" {
        partes.removeLast(3)
    } else if partes.count >= 3, partes[partes.count - 3] == "worktrees" {
        partes.removeLast()
    }
    return partes.last
}

/// Leitura já feita por caminho, valendo enquanto data de modificação e tamanho não mudam.
final class CacheDeArquivos<Valor: Sendable>: @unchecked Sendable {
    private struct Entrada {
        let data: Date
        let tamanho: Int
        let valor: Valor?
    }

    private let trava = NSLock()
    private var entradas: [String: Entrada] = [:]

    func procurar(_ chave: String, data: Date, tamanho: Int) -> Valor?? {
        trava.withLock {
            guard let e = entradas[chave], e.data == data, e.tamanho == tamanho else { return nil }
            return .some(e.valor)
        }
    }

    func guardar(_ chave: String, data: Date, tamanho: Int, valor: Valor?) {
        trava.withLock { entradas[chave] = Entrada(data: data, tamanho: tamanho, valor: valor) }
    }

    func manter(_ chaves: Set<String>) {
        trava.withLock { entradas = entradas.filter { chaves.contains($0.key) } }
    }
}

public struct PastaDeItens: Sendable {
    public let raiz: URL
    public var itens: URL { raiz.appending(path: "itens", directoryHint: .isDirectory) }

    private let cacheDeItens = CacheDeArquivos<ItemDoKit>()
    private let cacheDeCustos = CacheDeArquivos<CustoDoItem>()
    private let perguntas: PastaDePerguntas

    public init(raiz: URL) {
        self.raiz = raiz
        self.perguntas = PastaDePerguntas(raiz: raiz)
    }

    /// `itens/` existe e é pasta: sem ela a aba Sessões some.
    public var existe: Bool { Self.ehPasta(itens) }

    private static func ehPasta(_ url: URL) -> Bool {
        var ehPasta: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &ehPasta) && ehPasta.boolValue
    }

    private static func ehArquivoDeItem(_ n: String) -> Bool {
        guard n.hasPrefix("F"), n.hasSuffix(".json") else { return false }
        let miolo = n.dropFirst().dropLast(5)
        return !miolo.isEmpty && miolo.utf8.allSatisfy { $0 >= 0x30 && $0 <= 0x39 }
    }

    public func ler() -> LeituraDoKit {
        let siglas = perguntas.siglasConfiguradas()
        let fm = FileManager.default
        let nomes = ((try? fm.contentsOfDirectory(atPath: itens.path)) ?? []).sorted()
        let projetos = nomes.filter {
            PastaDePerguntas.nomeDePastaValido($0)
                && Self.ehPasta(itens.appending(path: $0, directoryHint: .isDirectory))
        }
        var lidos: [ItemDoKit] = []
        var custos: [String: CustoDoItem] = [:]
        var vistosItens: Set<String> = []
        var vistosCustos: Set<String> = []
        for projeto in projetos {
            let sigla = siglaDoProjeto(projeto, configuradas: siglas)
            let pasta = itens.appending(path: projeto, directoryHint: .isDirectory)
            let arquivos = ((try? fm.contentsOfDirectory(atPath: pasta.path)) ?? []).sorted()
            for nome in arquivos where Self.ehArquivoDeItem(nome) {
                let numero = String(nome.dropLast(5))
                let url = pasta.appending(path: nome, directoryHint: .notDirectory)
                let chave = "\(sigla)|\(url.path)"
                vistosItens.insert(chave)
                if let item = Self.comCache(cacheDeItens, chave, url, {
                    Self.item($0, projeto: projeto, numero: numero, sigla: sigla)
                }) { lidos.append(item) }

                let urlCusto = raiz.appending(path: "custo/\(projeto)/\(nome)", directoryHint: .notDirectory)
                vistosCustos.insert(urlCusto.path)
                if let c = Self.comCache(cacheDeCustos, urlCusto.path, urlCusto, Self.custo) {
                    custos["\(projeto)/\(numero)"] = c
                }
            }
        }
        cacheDeItens.manter(vistosItens)
        cacheDeCustos.manter(vistosCustos)
        return LeituraDoKit(
            itens: lidos, custos: custos, app: lerApp(), ausente: lerAusente(),
            perguntas: perguntas.abertas(), projetos: projetos)
    }

    /// Releitura leve para quando só `sessoes-do-app.json` ou `ausente.json` mudou (a barra grava o primeiro
    /// a cada poucos segundos): os itens, custos e perguntas vêm da leitura anterior.
    public func relerAppEAusente(_ anterior: LeituraDoKit) -> LeituraDoKit {
        LeituraDoKit(
            itens: anterior.itens, custos: anterior.custos, app: lerApp(), ausente: lerAusente(),
            perguntas: anterior.perguntas, projetos: anterior.projetos)
    }

    /// Só reabre o arquivo se a data ou o tamanho mudou desde a última leitura.
    private static func comCache<V: Sendable>(
        _ cache: CacheDeArquivos<V>, _ chave: String, _ url: URL, _ ler: (JSONOrdenado) -> V?
    ) -> V? {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let data = attrs[.modificationDate] as? Date else { return nil }
        let tamanho = attrs[.size] as? Int ?? 0
        if let achado = cache.procurar(chave, data: data, tamanho: tamanho) { return achado }
        let valor = PastaDePerguntas.lerJSON(url).flatMap(ler)
        cache.guardar(chave, data: data, tamanho: tamanho, valor: valor)
        return valor
    }

    // MARK: Interpretação

    private static func data(_ j: JSONOrdenado?) -> Date? { j?.comoTexto.flatMap(lerDataDoKit) }

    private static func inteiroPositivo(_ j: JSONOrdenado?) -> Int? {
        guard let n = j?.comoNumero, n > 0, n == n.rounded(), n < 1e12 else { return nil }
        return Int(n)
    }

    private static func inteiro(_ j: JSONOrdenado?) -> Int {
        guard let n = j?.comoNumero, n.isFinite, abs(n) < 1e15 else { return 0 }
        return Int(n)
    }

    private static func vazioViraNil(_ s: String?) -> String? {
        guard let s, !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return s
    }

    private static func item(_ json: JSONOrdenado, projeto: String, numero: String, sigla: String) -> ItemDoKit {
        var historico: [MarcoDeEtapa] = []
        if case let .lista(marcos)? = json["historico"] {
            for m in marcos {
                if let etapa = m["etapa"]?.comoTexto, let em = data(m["em"]) {
                    historico.append(MarcoDeEtapa(etapa: etapa, em: em))
                }
            }
        }
        var andamento: AndamentoDoItem?
        if let a = json["andamento"] {
            let feito = vazioViraNil(a["feito"]?.comoTexto), falta = vazioViraNil(a["falta"]?.comoTexto)
            if feito != nil || falta != nil { andamento = AndamentoDoItem(feito: feito, falta: falta, em: data(a["em"])) }
        }
        var entrega: EntregaDoItem?
        if let e = json["entrega"], let desfecho = e["desfecho"]?.comoTexto {
            var proximos: [String] = []
            if case let .lista(l)? = e["proximos"] { proximos = l.compactMap { $0.comoTexto } }
            entrega = EntregaDoItem(
                desfecho: desfecho, resultado: e["resultado"]?.comoTexto, medido: e["medido"]?.comoTexto,
                naoMedido: e["naoMedido"]?.comoTexto, proximos: proximos, em: data(e["em"]))
        }
        return ItemDoKit(
            id: "\(projeto)/\(numero)", projeto: projeto, numero: numero, sigla: sigla,
            titulo: json["titulo"]?.comoTexto ?? "", etapa: json["etapa"]?.comoTexto,
            sessao: json["sessao"]?.comoTexto, pr: inteiroPositivo(json["pr"]), historico: historico,
            criadoEm: data(json["criadoEm"]), atualizadoEm: data(json["atualizadoEm"]),
            andamento: andamento, entrega: entrega)
    }

    private static func custo(_ json: JSONOrdenado) -> CustoDoItem? {
        guard let t = json["totais"] else { return nil }
        return CustoDoItem(
            equivalente: t["equivalente"]?.comoNumero ?? 0, chamadas: inteiro(t["chamadas"]),
            compactacoes: inteiro(t["compactacoes"]), contextoMax: inteiro(t["contextoMax"]))
    }

    private func lerApp() -> SessoesDoApp {
        let vazio = SessoesDoApp(lidoEm: nil, sessoes: [])
        guard let json = PastaDePerguntas.lerJSON(raiz.appending(path: "sessoes-do-app.json", directoryHint: .notDirectory))
        else { return vazio }
        var sessoes: [SessaoDoApp] = []
        if case let .lista(lista)? = json["sessoes"] {
            for s in lista {
                guard let id = s["sessionId"]?.comoTexto, !id.isEmpty else { continue }
                let titulo = Self.vazioViraNil(s["title"]?.comoTexto) ?? id
                let origem = s["originCwd"]?.comoTexto ?? s["cwd"]?.comoTexto
                var link: URL?
                if let l = s["link"]?.comoTexto,
                   l.range(of: #"^claude://[\w./-]+$"#, options: .regularExpression) != nil { link = URL(string: l) }
                var arquivada = false, rodando = false
                if case let .booleano(b)? = s["isArchived"] { arquivada = b }
                if case let .booleano(b)? = s["isRunning"] { rodando = b }
                sessoes.append(SessaoDoApp(
                    id: id, titulo: titulo, projeto: projetoDaPasta(origem), arquivada: arquivada,
                    rodando: rodando, pr: Self.inteiroPositivo(s["prNumber"]), prEstado: s["prState"]?.comoTexto,
                    ultimaAtividade: Self.data(s["lastActivityAt"]), link: link))
            }
        }
        return SessoesDoApp(lidoEm: Self.data(json["lidoEm"]), sessoes: sessoes)
    }

    private func lerAusente() -> ModoAusente? {
        guard let json = PastaDePerguntas.lerJSON(raiz.appending(path: "ausente.json", directoryHint: .notDirectory))
        else { return nil }
        var ligado = false
        if case let .booleano(b)? = json["ligado"] { ligado = b }
        return ModoAusente(
            ligado: ligado, desde: Self.data(json["desde"]), ate: Self.data(json["ate"]), por: json["por"]?.comoTexto)
    }
}
