import Foundation

public struct SaidaDeProcesso: Sendable {
    public var status: Int32
    public var stdout: Data

    public init(status: Int32, stdout: Data) {
        self.status = status
        self.stdout = stdout
    }
}

/// `nil` = não rodou (sem `gh` ou prazo estourado).
public protocol RodadorDeGh: Sendable {
    func rodar(_ argumentos: [String]) async -> SaidaDeProcesso?
}

/// Roda o `gh` sem shell e com prazo. O stderr vai para `/dev/null` e o token nunca passa por aqui:
/// quem tem o login é o próprio `gh`.
public struct RodadorDeGhReal: RodadorDeGh {
    let executavel: URL
    let prazo: Duration

    public init(executavel: URL, prazo: Duration = .seconds(20)) {
        self.executavel = executavel
        self.prazo = prazo
    }

    /// Pelo executor comum: o prazo vale até o fim da leitura, mesmo com um `gh` do `PATH` que deixe um filho
    /// segurando a saída (A2-4); cancelar a tarefa mata o processo.
    public func rodar(_ argumentos: [String]) async -> SaidaDeProcesso? {
        var ambiente = ProcessInfo.processInfo.environment
        ambiente["GH_PROMPT_DISABLED"] = "1"
        ambiente["GH_NO_UPDATE_NOTIFIER"] = "1"
        ambiente["NO_COLOR"] = "1"
        guard case let .terminou(status, saida) = await executarComPrazo(
            executavel, argumentos, ambiente: ambiente, prazo: prazo)
        else { return nil }
        return SaidaDeProcesso(status: status, stdout: saida)
    }
}

/// Procura o `gh` nos caminhos conhecidos e depois no `PATH`.
public func localizarGh(
    caminhos: [String] = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh"],
    path: String? = ProcessInfo.processInfo.environment["PATH"]
) -> URL? {
    let doPath = (path ?? "").split(separator: ":").map { "\($0)/gh" }
    return (caminhos + doPath)
        .first { FileManager.default.isExecutableFile(atPath: $0) }
        .map { URL(fileURLWithPath: $0) }
}

public enum LeituraDoGitHub: Sendable, Equatable {
    case novidades([AvisoDoGitHub]), semMudanca, semGh, deslogado, falhou
}

public actor LeitorDoGitHub {
    private let rodador: (any RodadorDeGh)?
    private var etag: String?
    private var ultimaModificacao: String?
    private var segundos = 60

    /// Só as conversas de que a pessoa participa (menção, revisão, autoria): o resto não empurra estas para fora
    /// da página. Na URL, porque `-f` faria o `gh` mandar POST.
    static let caminho = "notifications?participating=true&per_page=50"

    public init(rodador: (any RodadorDeGh)?) { self.rodador = rodador }

    /// `max(X-Poll-Interval, 60 s)`; começa em 60 s.
    public var intervalo: Duration { .seconds(segundos) }

    public func ler() async -> LeituraDoGitHub {
        guard let rodador else { return .semGh }
        var argumentos = ["api", "-i", Self.caminho]
        if let etag { argumentos += ["-H", "If-None-Match: \(etag)"] }
        if let ultimaModificacao { argumentos += ["-H", "If-Modified-Since: \(ultimaModificacao)"] }
        guard let saida = await rodador.rodar(argumentos) else { return .falhou }
        guard let resposta = interpretarSaidaDoGh(saida.stdout) else {
            return saida.status == 4 ? .deslogado : .falhou
        }
        if let pedido = resposta.cabecalhos["x-poll-interval"].flatMap({ Int($0) }) {
            segundos = max(pedido, 60)
        }
        switch resposta.status {
        case 200:
            guard let lista = try? avisos(deJSON: resposta.corpo) else { return .falhou }
            etag = resposta.cabecalhos["etag"]
            ultimaModificacao = resposta.cabecalhos["last-modified"]
            return .novidades(lista)
        case 304: return .semMudanca
        case 401: return .deslogado
        default: return .falhou
        }
    }
}
