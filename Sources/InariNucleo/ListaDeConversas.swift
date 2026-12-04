import Foundation

/// Uma conversa que o app parou no meio do turno ao fechar e que a troca marcou para retomar.
public struct ConversaCortada: Sendable, Equatable {
    public var caminho: URL
    public var titulo: String
    public var pasta: String
}

/// A lista de conversas do Code que o app mostra por conta
/// (`claude-code-sessions/<conta>/<organização>/local_<id>.json`).
/// O conteúdo das conversas é um só (`~/.claude/projects`); tornar uma conversa visível noutra conta é copiar a entrada dela.
/// Port de `troca/conversas.mjs` do ichikawa-plugins.
public struct ListaDeConversas: Sendable {
    public let raiz: URL
    public let projetos: URL
    public let dados: URL

    /// - Parameters:
    ///   - raiz: `claude-code-sessions` do app.
    ///   - projetos: `~/.claude/projects`.
    ///   - dados: pasta de logins (guarda `lista.json` e `lista-reserva/`).
    public init(raiz: URL, projetos: URL, dados: URL) {
        self.raiz = raiz
        self.projetos = projetos
        self.dados = dados
    }

    /// As chaves da marca que o app põe nas conversas que parou no meio do turno ao fechar.
    public static let chavesDeCorte = ["interruptedByQuitAt", "interruptedUnseenResume", "interruptedAwaitingPerson"]
    /// Um transcrito escrito há menos que isso pode ser de uma conversa em andamento.
    public static let emAndamentoEm: TimeInterval = 30 * 60

    // MARK: Leitura básica

    private static func subpastas(_ dir: URL) -> [String] {
        let itens = (try? FileManager.default.contentsOfDirectory(
            at: dir, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
        return itens.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
            .map(\.lastPathComponent).sorted()
    }

    /// Nomes dos arquivos (não pastas); `nil` se a pasta não pôde ser lida.
    private static func arquivos(_ dir: URL) -> [String]? {
        guard let itens = try? FileManager.default.contentsOfDirectory(
            at: dir, includingPropertiesForKeys: [.isDirectoryKey]) else { return nil }
        return itens.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) != true }
            .map(\.lastPathComponent).sorted()
    }

    private static func mesmaPasta(_ a: URL, _ b: URL) -> Bool {
        a.standardizedFileURL.path.lowercased() == b.standardizedFileURL.path.lowercased()
    }

    private static func ehEntrada(_ nome: String) -> Bool { nome.hasPrefix("local_") && nome.hasSuffix(".json") }

    private struct Entrada {
        var caminho: URL
        var nome: String
        var texto: String
        var obj: JSONOrdenado
        var cli: String
        var atividade: Double
    }

    private static func lerEntrada(_ caminho: URL) throws -> Entrada {
        let texto = try String(contentsOf: caminho, encoding: .utf8)
        let obj = try JSONOrdenado.ler(texto)
        guard case .objeto = obj else { throw ErroDeJSON.naoEObjeto }
        return Entrada(
            caminho: caminho, nome: caminho.lastPathComponent, texto: texto, obj: obj,
            cli: obj["cliSessionId"]?.comoTexto ?? "",
            atividade: finito(obj["lastActivityAt"]?.comoNumero))
    }

    private static func finito(_ n: Double?) -> Double {
        guard let n, n.isFinite else { return 0 }
        return n
    }

    /// Só os campos de que a varredura precisa; o conteúdo é descartado.
    private struct Resumo {
        var caminho: URL
        var nome: String
        var cli: String
        var atividade: Double
        var corte: Double?
        var mtimeMs: Int64 = 0

        var identidade: String { cli.isEmpty ? "arquivo:\(nome)" : "cli:\(cli)" }
        var idLocal: String {
            var n = nome
            if n.hasPrefix("local_") { n.removeFirst("local_".count) }
            if n.hasSuffix(".json") { n.removeLast(".json".count) }
            return n
        }
    }

    private static func lerResumo(_ caminho: URL) throws -> Resumo {
        let e = try lerEntrada(caminho)
        return Resumo(
            caminho: caminho, nome: e.nome, cli: e.cli, atividade: e.atividade,
            corte: e.obj["interruptedByQuitAt"]?.comoNumero)
    }

    private static func mtimeMs(_ url: URL) -> Int64? {
        guard let d = try? FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate] as? Date else { return nil }
        return Int64(floor(d.timeIntervalSince1970 * 1000))
    }

    private static func milissegundos(_ data: Date) -> Int64 { Int64(floor(data.timeIntervalSince1970 * 1000)) }

    // MARK: Gravação

    private static func criarPasta(_ dir: URL) {
        try? FileManager.default.createDirectory(
            at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    }

    /// Temporário + `rename`; o arquivo fica 0600.
    private static func escreverAtomico(_ caminho: URL, _ dados: String) throws {
        criarPasta(caminho.deletingLastPathComponent())
        let tmp = URL(fileURLWithPath: caminho.path + ".troca-tmp")
        try Data(dados.utf8).write(to: tmp)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: tmp.path)
        try renomear(tmp, caminho)
    }

    private static func renomear(_ de: URL, _ para: URL) throws {
        if rename(de.path, para.path) != 0 {
            let codigo = errno
            try? FileManager.default.removeItem(at: de)
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(codigo))
        }
    }

    /// Origem ausente apaga o destino; senão copia para temporário (0600, mesma data de modificação) e renomeia.
    private static func copiarArquivo(_ origem: URL, _ destino: URL) throws {
        let fm = FileManager.default
        guard fm.fileExists(atPath: origem.path) else {
            try? fm.removeItem(at: destino)
            return
        }
        criarPasta(destino.deletingLastPathComponent())
        let tmp = URL(fileURLWithPath: destino.path + ".troca-tmp")
        try? fm.removeItem(at: tmp)
        try fm.copyItem(at: origem, to: tmp)
        var atributos: [FileAttributeKey: Any] = [.posixPermissions: 0o600]
        if let d = try? fm.attributesOfItem(atPath: origem.path)[.modificationDate] as? Date {
            atributos[.modificationDate] = d
        }
        try fm.setAttributes(atributos, ofItemAtPath: tmp.path)
        try renomear(tmp, destino)
    }

    /// Grava a entrada no recuo em que ela veio; sem pista, tabulação.
    private static func gravarEntrada(_ caminho: URL, _ obj: JSONOrdenado, textoOriginal: String) throws {
        let recuo = JSONOrdenado.detectarRecuo(textoOriginal)
        try escreverAtomico(caminho, obj.texto(recuo: recuo))
    }

    // MARK: Organizações

    /// As pastas de organização que a conta tem em `raiz/<conta>/`.
    public func organizacoes(da conta: String) -> [String] {
        Self.subpastas(raiz.appendingPathComponent(conta))
    }

    // MARK: Sincronizar

    private struct Marca {
        var ms: Double
        var texto: String
    }

    /// A hora da marca de apagada (ms): o número do arquivo; vazia ou ilegível conta como agora.
    private static func lerMarca(_ caminho: URL, agora: Double) -> Marca {
        let texto = ((try? String(contentsOf: caminho, encoding: .utf8)) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !texto.isEmpty, let n = Double(texto), n.isFinite, n > 0 { return Marca(ms: n, texto: texto) }
        return Marca(ms: agora, texto: "")
    }

    /// Move o arquivo para `dir/<nome>`; nome já usado ganha sufixo (`local_x.1.json`), nunca se sobrescreve.
    private static func guardarNaReserva(_ caminho: URL, _ dir: URL, _ nome: String) throws {
        criarPasta(dir)
        let fm = FileManager.default
        var base = nome
        var ext = ""
        if let ponto = nome.lastIndex(of: "."), ponto != nome.startIndex {
            base = String(nome[..<ponto])
            ext = String(nome[ponto...])
        }
        var destino = dir.appendingPathComponent(nome)
        var i = 1
        while fm.fileExists(atPath: destino.path) {
            destino = dir.appendingPathComponent("\(base).\(i)\(ext)")
            i += 1
        }
        try fm.moveItem(at: caminho, to: destino)
    }

    /// Deixa a lista de `raiz/<conta>/<org>/` como espelho da união das outras contas, conversa por conversa (cliSessionId):
    /// - copia o que falta; nunca a apagada (`deleted_<id>`, também pelo cliSessionId);
    /// - a entrada de origem substitui a do destino quando o ARQUIVO dela é mais novo (mtime: pega arquivar e renomear, que
    ///   não mudam o lastActivityAt) e o texto é diferente; a cópia leva o mtime da origem, então a volta não reescreve;
    /// - se o destino usa outro nome de arquivo para a mesma conversa, é nele que se grava (com o sessionId dele);
    /// - a apagada em outra conta sai do destino (se o lastActivityAt dela ≤ a hora da marca) para `reserva/<conta>/<org>/`, e
    ///   o destino ganha a marca; sem `reserva` nada sai. O que só existe no destino fica.
    /// Só a lista: o conteúdo das conversas nunca é tocado.
    public func sincronizar(conta: String, org: String, reserva: URL?) -> (gravadas: Int, removidas: Int) {
        let alvo = raiz.appendingPathComponent(conta).appendingPathComponent(org)
        let agora = Date().timeIntervalSince1970 * 1000
        var marcas: [String: Marca] = [:]
        var todas: [Resumo] = []
        var fontes: [Resumo] = []
        var alvos: [String: Resumo] = [:]
        var alvosProtegidos: Set<String> = []
        var porIdentidade: [String: String] = [:]

        for c in Self.subpastas(raiz) {
            for o in Self.subpastas(raiz.appendingPathComponent(c)) {
                let dir = raiz.appendingPathComponent(c).appendingPathComponent(o)
                let nomes = Self.arquivos(dir)
                let ehAlvo = Self.mesmaPasta(dir, alvo)
                guard let nomes else {
                    // Sem ler a pasta de destino, importar poderia sobrescrever entradas dela.
                    if ehAlvo { return (0, 0) }
                    continue
                }
                for nome in nomes {
                    if nome.hasPrefix("deleted_") {
                        let id = String(nome.dropFirst("deleted_".count))
                        let m = Self.lerMarca(dir.appendingPathComponent(nome), agora: agora)
                        if marcas[id] == nil || m.ms > marcas[id]!.ms { marcas[id] = m }
                        continue
                    }
                    guard Self.ehEntrada(nome) else { continue }
                    let caminho = dir.appendingPathComponent(nome)
                    guard var e = try? Self.lerResumo(caminho), let mt = Self.mtimeMs(caminho) else {
                        if ehAlvo { alvosProtegidos.insert(nome) }
                        continue
                    }
                    e.mtimeMs = mt
                    todas.append(e)
                    if ehAlvo {
                        alvos[nome] = e
                        porIdentidade[e.identidade] = nome
                    } else {
                        fontes.append(e)
                    }
                }
            }
        }
        // Uma marca de apagada pode citar outro alias local da mesma conversa.
        var marcasCli: [String: Marca] = [:]
        for e in todas {
            if let m = marcas[e.idLocal], !e.cli.isEmpty, marcasCli[e.cli] == nil || m.ms > marcasCli[e.cli]!.ms {
                marcasCli[e.cli] = m
            }
        }
        func marcaDe(_ e: Resumo) -> Marca? {
            let a = marcas[e.idLocal]
            let b = e.cli.isEmpty ? nil : marcasCli[e.cli]
            if let a, let b { return a.ms >= b.ms ? a : b }
            return a ?? b
        }

        Self.criarPasta(alvo)
        var removidas = 0
        for nome in alvos.keys.sorted() {
            guard let e = alvos[nome], let m = marcaDe(e) else { continue }
            if e.atividade > m.ms { continue } // usada depois de apagada: fica
            removidas += 1
            guard let reserva else { continue } // sem pasta de reserva, fica na lista
            do {
                try Self.guardarNaReserva(e.caminho, reserva.appendingPathComponent(conta).appendingPathComponent(org), nome)
                try Self.escreverAtomico(
                    alvo.appendingPathComponent("deleted_\(e.idLocal)"),
                    m.texto.isEmpty ? String(Int64(agora)) : m.texto)
            } catch { continue }
            alvos[nome] = nil
            if porIdentidade[e.identidade] == nome { porIdentidade[e.identidade] = nil }
        }

        // De cada conversa vale a origem de arquivo mais novo.
        var melhores: [String: Resumo] = [:]
        for s in fontes where marcaDe(s) == nil {
            if let atual = melhores[s.identidade],
               !(s.mtimeMs > atual.mtimeMs || (s.mtimeMs == atual.mtimeMs && s.atividade > atual.atividade)) { continue }
            melhores[s.identidade] = s
        }
        let ordem = melhores.values.sorted { $0.mtimeMs != $1.mtimeMs ? $0.mtimeMs > $1.mtimeMs : $0.nome < $1.nome }

        var gravadas = 0
        for s in ordem {
            let existente = porIdentidade[s.identidade]
            let nomeAlvo = existente ?? s.nome // a mesma conversa com outro nome de arquivo: grava no que o destino já usa
            if alvosProtegidos.contains(nomeAlvo) { continue }
            let velho = alvos[nomeAlvo]
            let caminhoAlvo = alvo.appendingPathComponent(nomeAlvo)
            let mesmoNome = nomeAlvo == s.nome
            var cheios: (fonte: Entrada, destino: Entrada)?
            if let velho {
                if s.mtimeMs <= velho.mtimeMs { continue }
                guard let f = try? Self.lerEntrada(s.caminho), let d = try? Self.lerEntrada(velho.caminho) else { continue }
                cheios = (f, d)
                let igual = mesmoNome
                    ? f.texto == d.texto
                    : Self.comSessionId(f.obj, de: d.obj).texto(recuo: .compacto) == d.obj.texto(recuo: .compacto)
                if igual { continue }
            }
            do {
                if let cheios, !mesmoNome {
                    try Self.gravarEntrada(
                        caminhoAlvo, Self.comSessionId(cheios.fonte.obj, de: cheios.destino.obj),
                        textoOriginal: cheios.destino.texto)
                } else {
                    try Self.copiarArquivo(s.caminho, caminhoAlvo)
                }
                // O destino fica com a data da origem: sem isso a cópia pareceria mais nova e cada troca a reescreveria.
                if let d = try? FileManager.default.attributesOfItem(atPath: s.caminho.path)[.modificationDate] as? Date {
                    try FileManager.default.setAttributes([.modificationDate: d], ofItemAtPath: caminhoAlvo.path)
                }
            } catch { continue }
            var novo = s
            novo.caminho = caminhoAlvo
            novo.nome = nomeAlvo
            novo.mtimeMs = Self.mtimeMs(caminhoAlvo) ?? s.mtimeMs
            gravadas += 1
            if let velho, velho.cli != s.cli, porIdentidade[velho.identidade] == nomeAlvo {
                porIdentidade[velho.identidade] = nil
            }
            alvos[nomeAlvo] = novo
            porIdentidade[novo.identidade] = nomeAlvo
        }
        return (gravadas, removidas)
    }

    /// `{...fonte, sessionId: destino.sessionId}`; sem `sessionId` no destino, a chave some (como o `undefined` do JS).
    private static func comSessionId(_ fonte: JSONOrdenado, de destino: JSONOrdenado) -> JSONOrdenado {
        var f = fonte
        if let s = destino["sessionId"] { f.definir("sessionId", s) } else { f.remover("sessionId") }
        return f
    }

    // MARK: Quantas faltam

    /// Quantas conversas faltam na lista da conta, só pelo nome dos arquivos. Falta = `local_<id>.json` de qualquer pasta
    /// (de qualquer conta) que não está na pasta da conta e não tem `deleted_<id>` em nenhuma. O número é o da pasta mais
    /// incompleta da conta, não a soma. Conta sem pasta de organização: falta a lista toda.
    public func faltamPeloNome(conta: String) -> Int {
        var apagadas: Set<String> = []
        var todas: Set<String> = []
        var daConta: [String: Set<String>] = [:]
        for c in Self.subpastas(raiz) {
            for o in Self.subpastas(raiz.appendingPathComponent(c)) {
                let nomes = Self.arquivos(raiz.appendingPathComponent(c).appendingPathComponent(o)) ?? []
                var ids: Set<String> = []
                for n in nomes {
                    if n.hasPrefix("deleted_") { apagadas.insert(String(n.dropFirst("deleted_".count))); continue }
                    if Self.ehEntrada(n) {
                        let id = String(n.dropFirst("local_".count).dropLast(".json".count))
                        ids.insert(id)
                        todas.insert(id)
                    }
                }
                if c == conta { daConta[o] = ids }
            }
        }
        let lista = todas.subtracting(apagadas)
        guard !daConta.isEmpty else { return lista.count }
        return daConta.values.map { lista.subtracting($0).count }.max() ?? 0
    }

    // MARK: Resíduo

    private var arquivoDaLista: URL { dados.appendingPathComponent("lista.json") }

    private func lerRegistroDaLista() -> JSONOrdenado {
        guard let texto = try? String(contentsOf: arquivoDaLista, encoding: .utf8),
              let o = try? JSONOrdenado.ler(texto), case .objeto = o else { return .objeto([]) }
        return o
    }

    /// Grava o resíduo da conta em `lista.json` (sem segredo, escrita atômica, 2 espaços), preservando as outras contas.
    public func gravarResiduo(conta: String, residuo: Int, agora: Date) throws {
        var r = lerRegistroDaLista()
        r.definir(conta, .objeto([
            ("residuo", .numero(String(residuo))),
            ("em", .texto(Self.iso(agora))),
        ]))
        Self.criarPasta(dados)
        try Self.escreverAtomico(arquivoDaLista, r.texto(recuo: .espacos(2)))
    }

    /// Igual ao `Date.toISOString()` do JS: `1970-01-01T00:00:00.000Z`.
    private static func iso(_ data: Date) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.string(from: data)
    }

    // MARK: Copiar

    /// Deixa a lista de conversas de cada pasta de organização da conta de destino igual à das outras contas. Sem saber qual
    /// organização o app abre, todas recebem a lista. `orgsAlternativas` (as da conta que sai) valem se a de destino ainda não
    /// tem pasta: é palpite. O resíduo (`faltamPeloNome` + `gravarResiduo`) fica por conta de quem chama.
    public func copiar(para conta: String, orgsAlternativas: [String]) -> (copiadas: Int, removidas: Int) {
        let proprias = organizacoes(da: conta)
        let orgs = proprias.isEmpty ? orgsAlternativas : proprias
        let reserva = dados.appendingPathComponent("lista-reserva")
        var copiadas = 0
        var removidas = 0
        for org in orgs {
            let r = sincronizar(conta: conta, org: org, reserva: reserva)
            copiadas += r.gravadas
            removidas += r.removidas
        }
        return (copiadas, removidas)
    }

    // MARK: Turno aberto e em andamento

    private static func verdadeiro(_ v: JSONOrdenado?) -> Bool {
        switch v {
        case nil, .nulo?: return false
        case let .booleano(b)?: return b
        case let .numero(t)?: return (Double(t) ?? 0) != 0 && Double(t)?.isNaN != true
        case let .texto(t)?: return !t.isEmpty
        default: return true
        }
    }

    /// O turno está aberto enquanto o Claude ainda tem de responder um prompt ou resultado de ferramenta, ou chamou uma ferramenta.
    public static func turnoAberto(_ cauda: String) -> Bool {
        for linha in cauda.split(separator: "\n", omittingEmptySubsequences: false).reversed() {
            guard let e = try? JSONOrdenado.ler(String(linha)), case .objeto = e else { continue }
            if verdadeiro(e["isSidechain"]) { continue }
            let mensagem = e["message"]
            switch e["type"]?.comoTexto {
            case "assistant":
                guard let parou = mensagem?["stop_reason"]?.comoTexto else {
                    // Sem `stop_reason` (ou nulo) o turno está aberto; um valor que não é texto também não é um fim.
                    return true
                }
                return !["end_turn", "stop_sequence", "max_tokens", "refusal"].contains(parou)
            case "user":
                let conteudo = mensagem?["content"] ?? .nulo
                return !conteudo.texto(recuo: .compacto).contains("[Request interrupted by user")
            default:
                continue
            }
        }
        return false
    }

    private static func lerCauda(_ caminho: URL, _ n: Int) -> String {
        guard let h = try? FileHandle(forReadingFrom: caminho) else { return "" }
        defer { try? h.close() }
        guard let tam = try? h.seekToEnd() else { return "" }
        let ini = tam > UInt64(n) ? tam - UInt64(n) : 0
        guard (try? h.seek(toOffset: ini)) != nil, let dados = try? h.readToEnd() else { return "" }
        return String(decoding: dados, as: UTF8.self)
    }

    /// Os ids de sessão do CLI das conversas com turno aberto, pelos transcritos de `projetos/<pasta>/<id>.jsonl`
    /// mexidos nos últimos 30 min (lê só os últimos 256 KiB de cada).
    public func emAndamento(agora: Date) -> Set<String> {
        var andamento: Set<String> = []
        for pasta in Self.subpastas(projetos) {
            let dir = projetos.appendingPathComponent(pasta)
            for n in Self.arquivos(dir) ?? [] where n.hasSuffix(".jsonl") {
                let p = dir.appendingPathComponent(n)
                guard let d = try? FileManager.default.attributesOfItem(atPath: p.path)[.modificationDate] as? Date else { continue }
                if agora.timeIntervalSince(d) > Self.emAndamentoEm { continue }
                if Self.turnoAberto(Self.lerCauda(p, 256 * 1024)) { andamento.insert(String(n.dropLast(".jsonl".count))) }
            }
        }
        return andamento
    }

    // MARK: Retomada

    /// Tira a marca de corte de uma entrada, para o app deixar a conversa em paz.
    private static func limparMarca(_ caminho: URL) throws {
        var e = try lerEntrada(caminho)
        for k in chavesDeCorte { e.obj.remover(k) }
        try gravarEntrada(caminho, e.obj, textoOriginal: e.texto)
    }

    /// As chaves da marca de corte que o app gravou numa entrada, ou `nil` quando o arquivo não pôde ser lido. `nil` e lista
    /// vazia dizem coisas diferentes: vazia é "li a entrada e ela não tinha marca", `nil` é "não li".
    private static func lerChavesDeCorte(_ caminho: URL) -> [(String, JSONOrdenado)]? {
        guard let m = try? lerEntrada(caminho) else { return nil }
        return chavesDeCorte.compactMap { k in m.obj[k].map { (k, $0) } }
    }

    private static func tituloEPasta(_ obj: JSONOrdenado) -> (titulo: String, pasta: String) {
        let origem = obj["originCwd"]?.comoTexto ?? ""
        let cwd = !origem.isEmpty ? origem : (obj["cwd"]?.comoTexto ?? "")
        var aparado = Substring(cwd)
        while aparado.hasSuffix("/") { aparado.removeLast() }
        let pasta = cwd.isEmpty ? "" : String(aparado.split(separator: "/", omittingEmptySubsequences: false).last ?? "")
        let titulo = obj["title"]?.comoTexto ?? ""
        return (titulo.isEmpty ? pasta : titulo, pasta)
    }

    /// Põe a marca das conversas paradas no meio do turno pelo fechamento (`desde`, em ms no JSON) nas entradas da conta de
    /// destino, que é onde o app a procura ao abrir: as que o app marcou sozinho e as de `andamento`. `orgs` são as pastas
    /// de organização da conta (sem saber qual o app vai abrir, todas recebem a marca). Marca deixada na cópia de outra conta
    /// continuaria a conversa uma segunda vez numa troca futura, então sai de lá. Conversa que a conta não vê mantém a marca.
    /// Devolve as conversas cortadas, uma por conversa.
    public func marcarRetomada(conta: String, orgs: [String], desde: Date, andamento: Set<String>) -> [ConversaCortada] {
        let desdeMs = Self.milissegundos(desde)
        let alvos = orgs.filter { !$0.isEmpty }.map { raiz.appendingPathComponent(conta).appendingPathComponent($0) }
        var marcadas: [String: [Resumo]] = [:]
        var ordemMarcadas: [String] = []
        var noAlvo: [String: [Resumo]] = [:]
        for c in Self.subpastas(raiz) {
            for o in Self.subpastas(raiz.appendingPathComponent(c)) {
                let dir = raiz.appendingPathComponent(c).appendingPathComponent(o)
                let ehAlvo = alvos.contains { Self.mesmaPasta(dir, $0) }
                for n in Self.arquivos(dir) ?? [] where Self.ehEntrada(n) {
                    guard let e = try? Self.lerResumo(dir.appendingPathComponent(n)), !e.cli.isEmpty else { continue }
                    if ehAlvo { noAlvo[e.cli, default: []].append(e) }
                    if let corte = e.corte, corte >= Double(desdeMs) {
                        if marcadas[e.cli] == nil { ordemMarcadas.append(e.cli) }
                        marcadas[e.cli, default: []].append(e)
                    }
                }
            }
        }
        for cli in andamento.sorted() where marcadas[cli] == nil {
            marcadas[cli] = []
            ordemMarcadas.append(cli)
        }
        var cortadas: [ConversaCortada] = []
        for cli in ordemMarcadas {
            let fontes = marcadas[cli] ?? []
            guard let dsts = noAlvo[cli], !dsts.isEmpty else { continue }
            // A marca que o app gravou (a fonte mais recente) vale para todas as cópias de destino; só ela é relida.
            var modelo: Resumo?
            for f in fontes where modelo == nil || (f.corte ?? 0) > (modelo?.corte ?? 0) { modelo = f }
            let chaves = modelo.flatMap { Self.lerChavesDeCorte($0.caminho) }
            for dst in dsts {
                if let modelo, modelo.caminho == dst.caminho { continue }
                guard var d = try? Self.lerEntrada(dst.caminho) else { continue }
                if let chaves {
                    for (k, v) in chaves { d.obj.definir(k, v) }
                } else {
                    d.obj.definir("interruptedByQuitAt", .numero(String(desdeMs)))
                    d.obj.definir("interruptedAwaitingPerson", .booleano(false))
                }
                try? Self.gravarEntrada(dst.caminho, d.obj, textoOriginal: d.texto)
            }
            for src in fontes where !dsts.contains(where: { $0.caminho == src.caminho }) {
                try? Self.limparMarca(src.caminho)
            }
            let obj = (try? Self.lerEntrada(dsts[0].caminho).obj) ?? .objeto([])
            let (titulo, pasta) = Self.tituloEPasta(obj)
            cortadas.append(ConversaCortada(caminho: dsts[0].caminho, titulo: titulo, pasta: pasta))
        }
        return cortadas.sorted { $0.titulo < $1.titulo }
    }

    // MARK: Títulos

    /// Título (`title`, senão a última pasta de `originCwd`/`cwd`) das entradas da conta com esses `cliSessionId`, ordenados.
    /// Uma entrada por conversa (`cliSessionId`, igual em várias organizações): duas conversas com o mesmo título aparecem as duas.
    public func titulos(conta: String, cli: Set<String>) -> [String] {
        guard !cli.isEmpty else { return [] }
        var porConversa: [String: String] = [:]
        for o in organizacoes(da: conta) {
            let dir = raiz.appendingPathComponent(conta).appendingPathComponent(o)
            for n in Self.arquivos(dir) ?? [] where Self.ehEntrada(n) {
                guard let e = try? Self.lerEntrada(dir.appendingPathComponent(n)),
                      !e.cli.isEmpty, cli.contains(e.cli), porConversa[e.cli] == nil else { continue }
                let titulo = Self.tituloEPasta(e.obj).titulo
                if !titulo.isEmpty { porConversa[e.cli] = titulo }
            }
        }
        return porConversa.values.sorted()
    }
}
