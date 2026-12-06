import Foundation

// Quem está pesando no computador: CPU e memória somadas por responsável (a sessão do Claude dona da árvore de
// processos, Docker, um app, o sistema). Porte de `orquestracao/lib/uso.mjs` do ichikawa-plugins. Lê só o `ps`;
// do ambiente de cada processo sai apenas o id `local_…` da sessão, o resto (há tokens nele) nunca é guardado.

// MARK: - Expressões regulares (copiadas de uso.mjs)

private struct Padrao: Sendable {
    private let re: NSRegularExpression

    init(_ padrao: String, ignorandoCaixa: Bool = false) {
        // Os padrões são constantes deste arquivo: inválido é erro de programação.
        re = try! NSRegularExpression(pattern: padrao, options: ignorandoCaixa ? [.caseInsensitive] : [])
    }

    func casa(_ s: String) -> Bool {
        re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil
    }

    /// Os grupos de captura da primeira ocorrência (`nil` no grupo que não participou).
    func grupos(_ s: String) -> [String?]? {
        guard let m = re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) else { return nil }
        return (1..<max(1, m.numberOfRanges)).map { i in
            let r = m.range(at: i)
            return r.location == NSNotFound ? nil : Range(r, in: s).map { String(s[$0]) }
        }
    }
}

private let variavelDaSessao = Padrao(#"(?:^|\s)CLAUDE_CODE_HOST_SESSION_ID=(local_[0-9a-f-]{8,64})(?=\s|$)"#)
private let linhaDoPS = Padrao(#"^\s*(\d+)\s+(\d+)\s+([\d.,]+)\s+(\d+)\s+(\S+)\s(.*)$"#)
private let linhaDoAmbiente = Padrao(#"^\s*(\d+)\s"#)
private let etime = Padrao(#"^(?:(\d+)-)?(?:(\d+):)?(\d+):(\d+)$"#)

private let appClaude = Padrao(#"/Claude\.app/Contents/(MacOS/Claude$|MacOS/Claude\s|Frameworks/|Helpers/chrome)"#)
private let appDoClaudeExato = Padrao(#"/Claude\.app/Contents/MacOS/Claude$"#)
private let docker = Padrao(#"/Docker\.app/|/com\.docker\.|(^|/)docker(-[\w-]+)?(\s|$)|/\.docker/"#)
private let maquinaVirtual = Padrao(#"Virtualization\.VirtualMachine|/qemu-system"#)
private let sistema = Padrao(
    #"^(/System/|/usr/(?!local/)|/sbin/|/bin/|/Library/Apple/|/Library/PrivilegedHelperTools/|/Library/Application Support/Apple/)"#)
private let daemon = Padrao(
    #"^(/System/|/usr/libexec/|/usr/sbin/|/sbin/|/Library/Apple/|/Library/PrivilegedHelperTools/)"#)
private let app = Padrao(#"/([^/]+)\.app/"#)
private let claudeCLI = Padrao(#"/claude-code/[^ ]*/claude(\s|$)|/\.local/bin/claude(\s|$)|(^|/)claude\s+--"#)
private let psDaColeta = Padrao(#"^(/bin/)?ps\s"#)
private let codigoNoTitulo = Padrao(#"^([A-Z][A-Z0-9]{1,6}-[A-Z]\d+)\b"#)

/// Os tipos de trabalho, do mais de fora para dentro: o `cargo test` que compila é teste, não build.
private let tipos: [(String, Padrao)] = [
    (
        "teste",
        Padrao(
            #"\b(vitest|jest|playwright|mocha|cypress|pytest|ava)\b|node(\s+[^\s]+)*\s+--test\b|\b(cargo|go|swift|deno|bun)\s+test\b|\b(npm|pnpm|yarn)\s+(run\s+)?test\b"#,
            ignorandoCaixa: true)
    ),
    (
        "dev server",
        Padrao(
            #"\bnext[ -]dev\b|next-server|\bnext\s+dev\b|\bvite(\s|$)(?!.*\bbuild\b)|webpack[- ]dev[- ]server|webpack\s+serve|nodemon|wrangler\s+dev|\b(astro|remix|nuxt|nuxi|svelte-kit|storybook|expo)\s+(dev|start)\b|\b(npm|pnpm|yarn|bun)\s+(run\s+)?(dev|start|serve)\b|\btsx\s+watch|\bfaststore\s+dev|\buvicorn\b|flask\s+run|rails\s+s(erver)?\b|php\s+-S"#,
            ignorandoCaixa: true)
    ),
    (
        "build",
        Padrao(
            #"\b(tsc|esbuild|rustc|swc|tsup|rollup|babel|xcodebuild|swift-frontend|clang|gcc|turbo|gradle|webpack)\b|\bcargo\s+(build|check|clippy)\b|\bnext\s+build\b|\bvite\s+build\b|\bgo\s+build\b|\b(npm|pnpm|yarn)\s+(run\s+)?build\b"#,
            ignorandoCaixa: true)
    ),
    ("docker", Padrao(#"(^|/)docker(\s|$)"#)),
]

private let tipoSessaoDoClaude = "sessão do Claude"
private let argsLidos = 400

// MARK: - Leitura do ps

public struct ProcessoLido: Sendable, Equatable {
    public let pid: Int32
    public let ppid: Int32
    public let cpu: Double
    public let rssKb: Int
    public let segundos: Int
    public let args: String

    public init(pid: Int32, ppid: Int32, cpu: Double, rssKb: Int, segundos: Int, args: String) {
        self.pid = pid
        self.ppid = ppid
        self.cpu = cpu
        self.rssKb = rssKb
        self.segundos = segundos
        self.args = args
    }
}

/// `[[dd-]hh:]mm:ss` → segundos; formato inválido → 0.
public func segundosDoEtime(_ s: String) -> Int {
    guard let g = etime.grupos(s.trimmingCharacters(in: .whitespacesAndNewlines)),
        let minutos = g[2].flatMap({ Int($0) }), let segundos = g[3].flatMap({ Int($0) })
    else { return 0 }
    let dias = g[0].flatMap { Int($0) } ?? 0
    let horas = g[1].flatMap { Int($0) } ?? 0
    return dias * 86_400 + horas * 3600 + minutos * 60 + segundos
}

/// A saída de `ps -A -o pid=,ppid=,pcpu=,rss=,etime=,args=`; linha que não se lê fica de fora.
public func lerTabelaDoPS(_ saida: String) -> [ProcessoLido] {
    saida.split(separator: "\n", omittingEmptySubsequences: true).compactMap { linha in
        guard let g = linhaDoPS.grupos(String(linha)), g.count == 6,
            let pid = g[0].flatMap({ Int32($0) }), let ppid = g[1].flatMap({ Int32($0) }),
            let rss = g[3].flatMap({ Int($0) })
        else { return nil }
        let cpu = g[2].flatMap { Double($0.replacingOccurrences(of: ",", with: ".")) } ?? 0
        let args = String((g[5] ?? "").prefix(argsLidos)).trimmingCharacters(in: .whitespaces)
        return ProcessoLido(
            pid: pid, ppid: ppid, cpu: cpu, rssKb: rss, segundos: segundosDoEtime(g[4] ?? ""), args: args)
    }
}

/// A sessão do ambiente de cada processo (`ps -E -o pid=,command= -p …`): pid → `local_…`. Só o id sai daqui;
/// pid sem a variável não entra.
public func lerSessoesDoAmbiente(_ saida: String) -> [Int32: String] {
    var mapa: [Int32: String] = [:]
    for linha in saida.split(separator: "\n") {
        let l = String(linha)
        guard let pid = linhaDoAmbiente.grupos(l)?.first.flatMap({ $0 }).flatMap({ Int32($0) }), pid != 0,
            let id = variavelDaSessao.grupos(l)?.first.flatMap({ $0 })
        else { continue }
        mapa[pid] = id
    }
    return mapa
}

// MARK: - Árvore de processos

private struct Arvore {
    let porPid: [Int32: ProcessoLido]
    let appClaude: Int32?

    init(_ linhas: [ProcessoLido]) {
        porPid = Dictionary(linhas.map { ($0.pid, $0) }, uniquingKeysWith: { _, novo in novo })
        appClaude = linhas.first { appDoClaudeExato.casa($0.args) }?.pid
    }

    private func sobe(_ p: ProcessoLido) -> ProcessoLido? {
        guard p.ppid > 1, p.ppid != appClaude else { return nil }
        return porPid[p.ppid]
    }

    func raizDe(_ pid: Int32) -> ProcessoLido? {
        guard var p = porPid[pid] else { return nil }
        var vistos: Set<Int32> = []
        while let pai = sobe(p), vistos.insert(p.pid).inserted { p = pai }
        return p
    }

    /// Os processos do caminho da raiz até `pid`, de fora para dentro.
    func caminho(_ pid: Int32) -> [ProcessoLido] {
        var c: [ProcessoLido] = []
        var atual = porPid[pid]
        var vistos: Set<Int32> = []
        while let p = atual, vistos.insert(p.pid).inserted {
            c.insert(p, at: 0)
            atual = sobe(p)
        }
        return c
    }
}

/// As raízes cujo ambiente vale ler: abaixo do app do Claude (sessões e servidores do preview) ou órfãs adotadas
/// pelo `launchd` fora de app e de sistema (o `nohup` de uma sessão). App aberto pelo Finder não herda a variável.
public func raizesParaLer(_ linhas: [ProcessoLido], pidProprio: Int32?) -> [Int32] {
    let arvore = Arvore(linhas)
    var vistas: Set<Int32> = []
    var raizes: [Int32] = []
    for p in linhas {
        guard let r = arvore.raizDe(p.pid), r.pid != pidProprio, !vistas.contains(r.pid) else { continue }
        if appClaude.casa(r.args) || docker.casa(r.args) || maquinaVirtual.casa(r.args) || daemon.casa(r.args) {
            continue
        }
        if r.ppid != arvore.appClaude, app.casa(r.args) { continue }
        vistas.insert(r.pid)
        raizes.append(r.pid)
    }
    return raizes
}

// MARK: - Agrupamento

public enum TipoDeGrupoDeUso: String, Sendable, Equatable {
    case sessao, app, docker, sistema, outro, inari
}

public struct TrabalhoNoGrupo: Sendable, Equatable {
    public let tipo: String
    public let cpu: Double
    public let segundos: Int
}

public struct GrupoDeUso: Sendable, Equatable, Identifiable {
    public let id: String
    public let tipo: TipoDeGrupoDeUso
    public let nome: String
    public let sessao: String?
    public let codigo: String?
    public let cpu: Double
    public let memoria: Int64
    public let processos: Int
    public let trabalhos: [TrabalhoNoGrupo]
    public let principal: TrabalhoNoGrupo?
}

public struct AmostraDeUso: Sendable, Equatable {
    public let em: Date
    public let cpu: Double
    public let memoria: Int64
    public let memoriaTotal: Int64
    public let grupos: [GrupoDeUso]
    public let erro: String?
}

private func nomeDoExecutavel(_ args: String) -> String {
    if maquinaVirtual.casa(args) { return tr("máquina virtual", "virtual machine") }
    if let nome = app.grupos(args)?.first.flatMap({ $0 }) { return nome }
    let primeiro = args.split(whereSeparator: \.isWhitespace).first.map(String.init) ?? ""
    let ultimo = primeiro.split(separator: "/").last.map(String.init) ?? primeiro
    return ultimo.isEmpty ? "?" : ultimo
}

private func tipoDeTrabalho(_ args: String) -> String? {
    tipos.first { $0.1.casa(args) }?.0
}

private struct GrupoEmMontagem {
    var id: String
    var tipo: TipoDeGrupoDeUso
    var nome: String
    var sessao: String?
    var codigo: String?
    var cpu = 0.0
    var memoria: Int64 = 0
    var processos = 0
    var trabalhos: [String: (cpu: Double, segundos: Int)] = [:]
    var principal: (nome: String, cpu: Double, segundos: Int)?
}

/// Agrupa os processos por responsável, do que mais usa CPU para o que menos (empate: memória).
/// `ambiente`: pid da raiz → `local_…`; `titulos`: id da sessão → título (do `sessoes-do-app.json`).
public func agruparUso(
    _ linhas: [ProcessoLido], ambiente: [Int32: String], titulos: [String: String], nucleos: Int,
    memoriaTotal: Int64, pidProprio: Int32?, em: Date
) -> AmostraDeUso {
    let arvore = Arvore(linhas)
    let haDocker = linhas.contains { docker.casa($0.args) }
    var grupos: [String: GrupoEmMontagem] = [:]
    var ordem: [String] = []
    var cpuTotal = 0.0
    var memoriaUsada: Int64 = 0

    func entrada(_ g: GrupoEmMontagem) -> String {
        if grupos[g.id] == nil {
            grupos[g.id] = g
            ordem.append(g.id)
        }
        return g.id
    }
    func simples(_ id: String, _ tipo: TipoDeGrupoDeUso, _ nome: String) -> String {
        entrada(GrupoEmMontagem(id: id, tipo: tipo, nome: nome))
    }

    for p in linhas {
        // A própria coleta (o `ps` que o Inari acabou de rodar) não conta.
        if let pidProprio, p.ppid == pidProprio, psDaColeta.casa(p.args) { continue }
        cpuTotal += p.cpu
        memoriaUsada += Int64(p.rssKb) * 1024
        let rota = arvore.caminho(p.pid)
        let r = arvore.raizDe(p.pid) ?? p
        let chave: String
        if let pidProprio, rota.contains(where: { $0.pid == pidProprio }) {
            chave = simples("inari", .inari, "Inari")
        } else if p.pid == arvore.appClaude || appClaude.casa(r.args) || r.pid == arvore.appClaude {
            chave = simples("app:Claude", .app, tr("App do Claude", "Claude app"))
        } else if docker.casa(r.args) || (docker.casa(p.args) && ambiente[r.pid] == nil) {
            chave = simples("docker", .docker, "Docker")
        } else if maquinaVirtual.casa(r.args) {
            chave = haDocker ? simples("docker", .docker, "Docker") : simples("vm", .app, tr("Máquina virtual", "Virtual machine"))
        } else if let id = ambiente[r.pid] {
            let titulo = titulos[id]
            let nome = titulo ?? tr("sessão \(String(id.dropFirst(6).prefix(8)))…", "session \(String(id.dropFirst(6).prefix(8)))…")
            chave = entrada(
                GrupoEmMontagem(
                    id: "sessao:\(id)", tipo: .sessao, nome: nome, sessao: id,
                    codigo: titulo.flatMap { codigoNoTitulo.grupos($0)?.first.flatMap { $0 } }))
        } else if sistema.casa(r.args) {
            chave = simples("sistema", .sistema, tr("Sistema (macOS)", "System (macOS)"))
        } else if let nome = app.grupos(r.args)?.first.flatMap({ $0 }) {
            chave = simples("app:\(nome)", .app, nome)
        } else {
            let nome = nomeDoExecutavel(r.args)
            chave = simples("outro:\(nome)", .outro, nome)
        }
        grupos[chave]!.cpu += p.cpu
        grupos[chave]!.memoria += Int64(p.rssKb) * 1024
        grupos[chave]!.processos += 1
        // O tipo vem do processo mais de fora que tem um (a sessão do Claude não conta: é a dona, não o trabalho).
        let tipo = rota.lazy.compactMap { tipoDeTrabalho($0.args) }.first
            ?? (claudeCLI.casa(p.args) ? tipoSessaoDoClaude : nil)
        if let tipo {
            var t = grupos[chave]!.trabalhos[tipo] ?? (cpu: 0, segundos: 0)
            t.cpu += p.cpu
            t.segundos = max(t.segundos, p.segundos)
            grupos[chave]!.trabalhos[tipo] = t
        }
        if grupos[chave]!.principal == nil || p.cpu > grupos[chave]!.principal!.cpu {
            grupos[chave]!.principal = (nomeDoExecutavel(p.args), p.cpu, p.segundos)
        }
    }

    let n = Double(max(1, nucleos))
    let prontos = ordem.compactMap { grupos[$0] }.map { g -> GrupoDeUso in
        var trabalhos = g.trabalhos.map { TrabalhoNoGrupo(tipo: $0.key, cpu: $0.value.cpu / n, segundos: $0.value.segundos) }
            .sorted { $0.cpu != $1.cpu ? $0.cpu > $1.cpu : $0.segundos > $1.segundos }
        if trabalhos.count > 1 { trabalhos.removeAll { $0.tipo == tipoSessaoDoClaude } }
        return GrupoDeUso(
            id: g.id, tipo: g.tipo, nome: g.nome, sessao: g.sessao, codigo: g.codigo, cpu: g.cpu / n,
            memoria: g.memoria, processos: g.processos, trabalhos: trabalhos,
            principal: g.principal.map { TrabalhoNoGrupo(tipo: $0.nome, cpu: $0.cpu / n, segundos: $0.segundos) })
    }
    .sorted { $0.cpu != $1.cpu ? $0.cpu > $1.cpu : $0.memoria > $1.memoria }
    return AmostraDeUso(
        em: em, cpu: cpuTotal / n, memoria: memoriaUsada, memoriaTotal: memoriaTotal, grupos: prontos, erro: nil)
}

// MARK: - Textos

/// O número formatado com ponto (`%.1f`) passa a usar a vírgula só em português.
private func separadorDecimal(_ n: String) -> String {
    IdiomaDoApp.vigente == .portugues ? n.replacingOccurrences(of: ".", with: ",") : n
}

/// "21,3 GB" a partir de 1 GB; abaixo, "512 MB".
public func textoDeBytes(_ b: Int64) -> String {
    let gb = Double(b) / 1_073_741_824
    if gb >= 1 { return separadorDecimal(String(format: "%.1f", gb)) + " GB" }
    return "\(Int((Double(b) / 1_048_576).rounded())) MB"
}

/// "4,2%" abaixo de 10, senão inteiro.
public func textoDePorcento(_ v: Double) -> String {
    if v < 10 { return separadorDecimal(String(format: "%.1f", v)) + "%" }
    return "\(Int(v.rounded()))%"
}

// MARK: - Coleta

/// A coleta com memória curta: `amostra()` roda o `ps` (no máximo uma vez a cada 4 s, e uma só em voo). O ambiente
/// de cada raiz é lido uma vez enquanto o pid mantiver o mesmo `args`.
public actor ColetaDeUso {
    private static let validade: TimeInterval = 4
    private static let prazoDoPS: Duration = .seconds(5)
    private static let ps = URL(fileURLWithPath: "/bin/ps")

    private let lerTitulos: @Sendable () -> [String: String]
    private let nucleos: Int
    private let memoriaTotal: Int64
    private let pidProprio: Int32
    private var ultima: AmostraDeUso?
    private var emVoo: Task<AmostraDeUso, Never>?
    private var ambiente: [Int32: (args: String, sessao: String?)] = [:]

    public init(
        lerTitulos: @escaping @Sendable () -> [String: String],
        nucleos: Int = ProcessInfo.processInfo.activeProcessorCount,
        memoriaTotal: Int64 = Int64(clamping: ProcessInfo.processInfo.physicalMemory),
        pidProprio: Int32 = ProcessInfo.processInfo.processIdentifier
    ) {
        self.lerTitulos = lerTitulos
        self.nucleos = nucleos
        self.memoriaTotal = memoriaTotal
        self.pidProprio = pidProprio
    }

    public func amostra() async -> AmostraDeUso {
        if let ultima, Date().timeIntervalSince(ultima.em) < Self.validade { return ultima }
        if let emVoo { return await emVoo.value }
        let tarefa = Task { await medir() }
        emVoo = tarefa
        let resultado = await tarefa.value
        ultima = resultado
        emVoo = nil
        return resultado
    }

    private func rodarPS(_ argumentos: [String]) async -> String? {
        let fim = await executarComPrazo(Self.ps, argumentos, prazo: Self.prazoDoPS)
        guard case .terminou(let status, let saida) = fim, status == 0 else { return nil }
        return String(decoding: saida, as: UTF8.self)
    }

    private func medir() async -> AmostraDeUso {
        guard let saida = await rodarPS(["-A", "-o", "pid=,ppid=,pcpu=,rss=,etime=,args="]) else {
            return AmostraDeUso(
                em: Date(), cpu: 0, memoria: 0, memoriaTotal: memoriaTotal, grupos: [],
                erro: tr("o ps não respondeu", "ps did not respond"))
        }
        let linhas = lerTabelaDoPS(saida)
        let vivos = Dictionary(linhas.map { ($0.pid, $0.args) }, uniquingKeysWith: { _, novo in novo })
        for (pid, v) in ambiente where vivos[pid] != v.args { ambiente[pid] = nil }
        let novas = raizesParaLer(linhas, pidProprio: pidProprio).filter { ambiente[$0] == nil }
        if !novas.isEmpty {
            // Processo que sumiu no meio fica sem dona.
            let lidas = await rodarPS(["-E", "-o", "pid=,command=", "-p", novas.map(String.init).joined(separator: ",")])
                .map(lerSessoesDoAmbiente) ?? [:]
            for pid in novas { ambiente[pid] = (vivos[pid] ?? "", lidas[pid]) }
        }
        let donas = ambiente.compactMapValues(\.sessao)
        return agruparUso(
            linhas, ambiente: donas, titulos: lerTitulos(), nucleos: nucleos, memoriaTotal: memoriaTotal,
            pidProprio: pidProprio, em: Date())
    }
}
