import CoreGraphics
import Foundation
import ImageIO

/// Qualquer coisa que entrega quadros em ordem (WebP animado, quadros PNG do kit).
public protocol FonteDeQuadros: AnyObject {
    var quantidade: Int { get }
    func proximo() -> (imagem: CGImage, duracao: TimeInterval)?
}

/// Transição do repouso para o laço (toca uma vez, antes do primeiro ciclo).
public struct EntradaDoKit: Decodable, Equatable, Sendable {
    public let quadros: [String]
    public let duracoesMs: [Int]

    public init(quadros: [String], duracoesMs: [Int]) {
        self.quadros = quadros
        self.duracoesMs = duracoesMs
    }
}

/// Uma sequência do kit, como o script `importar-sequencias-do-kit.sh` a grava em `kit/sequencias.json`.
public struct SequenciaDoKit: Decodable, Equatable, Sendable {
    public let quadros: [String]
    public let duracoesMs: [Int]
    public let laco: Bool
    /// Trecho de ação `[i, j]`, índices 0-based inclusive.
    public let acao: [Int]?
    public let entrada: EntradaDoKit?

    public init(quadros: [String], duracoesMs: [Int], laco: Bool, acao: [Int]? = nil, entrada: EntradaDoKit? = nil) {
        self.quadros = quadros
        self.duracoesMs = duracoesMs
        self.laco = laco
        self.acao = acao
        self.entrada = entrada
    }
}

public struct CatalogoDoKit: Sendable {
    private let sequencias: [String: SequenciaDoKit]

    /// Lê `sequencias.json`; nil se faltar ou não decodificar.
    public init?(url: URL) {
        guard let dados = try? Data(contentsOf: url),
              let lidas = try? JSONDecoder().decode([String: SequenciaDoKit].self, from: dados)
        else { return nil }
        sequencias = lidas
    }

    public init(_ sequencias: [String: SequenciaDoKit]) {
        self.sequencias = sequencias
    }

    public subscript(nome: String) -> SequenciaDoKit? { sequencias[nome] }
}

/// O ritmo calmo aprovado na prévia: o kit entrega a pose, o app decide quanto ela fica na tela.
public enum RitmoDoApp {
    static let primeiro: TimeInterval = 0.25
    static let meio: TimeInterval = 1.4
    static let ultimo: TimeInterval = 0.9
    static let fatorDeLaco: Double = 2.5
    /// Laços com menos quadros que isto ganham o fator; os longos tocam no tempo do kit.
    static let lacoCurto = 6
    public static let sustentacao: TimeInterval = 1.4
    /// Quanto a pose de um estado sustentado fica no ar (o corpo vivo respira por baixo) antes de repetir a ação.
    public static let pausaDaPose: TimeInterval = 2.5

    /// Laço vivo de um estado sem prazo: `ida` (0..<pose) uma vez; o `ciclo` segura a pose por `pausaDaPose`,
    /// vai até a ação, alterna nela até `sustentacao` e volta para perto da pose. Nil sem `acao` depois da pose.
    public static func sustentado(_ s: SequenciaDoKit, pose: Int) -> (
        ida: [(quadro: Int, duracao: TimeInterval)], ciclo: [(quadro: Int, duracao: TimeInterval)]
    )? {
        let manifesto = s.duracoesMs.map { Double($0) / 1000 }
        guard let acao = s.acao, acao.count == 2, pose >= 0, pose < acao[0], acao[0] <= acao[1],
              manifesto.indices.contains(acao[1])
        else { return nil }
        let (a, b) = (acao[0], acao[1])
        let passo = { (i: Int) in (quadro: i, duracao: manifesto[i]) }
        var acoes = Array(a...b)
        var soma = acoes.reduce(0) { $0 + manifesto[$1] }
        if b > a {
            let volta = Array((a..<b).reversed()) + Array((a + 1)...b)
            while soma < sustentacao {
                acoes += volta
                soma += volta.reduce(0) { $0 + manifesto[$1] }
            }
        }
        let aproximar = Array((pose + 1)..<a)
        var ciclo = [(quadro: pose, duracao: pausaDaPose)]
        ciclo += (aproximar + acoes + Array((pose + 1)..<b).reversed()).map(passo)
        return ((0..<pose).map(passo), ciclo)
    }

    /// Quantos laços do repouso vivo (brava, triste) passam entre uma ação e outra.
    public static let lacosEntreAcoes = 3

    /// Repouso vivo de um estado sem prazo com arte própria: a `ida` é a da ação (`sustentado`); o `ciclo` repete o
    /// laço `lacosEntreAcoes` vezes e faz a ação (sem a pausa na pose, que o laço já cobre). Os arquivos levam a
    /// subpasta da sequência (`"brava-em-repouso/01.png"`), para tocar da pasta `kit`.
    /// Nil se `laco` não é laço, a ação não tem `sustentado` na pose ou algum índice não existe no catálogo.
    public static func repousoComAcao(
        laco: SequenciaDoKit, nomeDoLaco: String, acao: SequenciaDoKit, nomeDaAcao: String, pose: Int
    ) -> (ida: [(arquivo: String, duracao: TimeInterval)], ciclo: [(arquivo: String, duracao: TimeInterval)])? {
        guard laco.laco, let vivo = sustentado(acao, pose: pose),
              (vivo.ida + vivo.ciclo).allSatisfy({ acao.quadros.indices.contains($0.quadro) })
        else { return nil }
        let doLaco = roteiro(laco)
        guard doLaco.allSatisfy({ laco.quadros.indices.contains($0.quadro) }) else { return nil }
        let voltas = doLaco.map { (arquivo: "\(nomeDoLaco)/\(laco.quadros[$0.quadro])", duracao: $0.duracao) }
        let daAcao = { (passos: ArraySlice<(quadro: Int, duracao: TimeInterval)>) in
            passos.map { (arquivo: "\(nomeDaAcao)/\(acao.quadros[$0.quadro])", duracao: $0.duracao) }
        }
        return (
            daAcao(vivo.ida[...]),
            Array((0..<lacosEntreAcoes).map { _ in voltas }.joined()) + daAcao(vivo.ciclo.dropFirst())
        )
    }

    /// (índice em quadros, duração). Laço: um ciclo. Ação com `acao`: ida + sustentação alternada + volta.
    /// Sem `acao`: a regra antiga (0,25 / meio divide 1,4 / 0,9). Laço < 6 quadros: ×2,5.
    public static func roteiro(_ s: SequenciaDoKit) -> [(quadro: Int, duracao: TimeInterval)] {
        let manifesto = s.duracoesMs.map { Double($0) / 1000 }
        let n = manifesto.count
        if s.laco {
            let fator = n < lacoCurto ? fatorDeLaco : 1
            return manifesto.enumerated().map { ($0.offset, $0.element * fator) }
        }
        if let acao = s.acao, acao.count == 2, acao[0] <= acao[1], manifesto.indices.contains(acao[0]),
           manifesto.indices.contains(acao[1])
        {
            let (a, b) = (acao[0], acao[1])
            var indices = Array(0...b)
            // A sustentação conta só o trecho da ação (a ida e a volta ficam de fora).
            var soma = (a...b).reduce(0) { $0 + manifesto[$1] }
            if b > a {
                // Repete b-1…a, a+1…b (sem duplicar as pontas) até sustentar o tempo mínimo.
                let volta = Array((a..<b).reversed()) + Array((a + 1)...b)
                while soma < sustentacao {
                    indices += volta
                    soma += volta.reduce(0) { $0 + manifesto[$1] }
                }
            }
            indices += Array((b + 1)..<max(n, b + 1))
            var r = indices.map { (quadro: $0, duracao: manifesto[$0]) }
            if b == a, soma < sustentacao, let i = r.firstIndex(where: { $0.quadro == a }) {
                r[i].duracao += sustentacao - soma
            }
            return r
        }
        let d: [TimeInterval]
        switch n {
        case 0: d = []
        case 1: d = [ultimo]
        case 2: d = [primeiro, ultimo]
        default:
            let parte = meio / Double(n - 2)
            d = [primeiro] + Array(repeating: parte, count: n - 2) + [ultimo]
        }
        return d.enumerated().map { ($0.offset, $0.element) }
    }

    /// Índice do quadro parado para Reduzir Movimento: meio do trecho `acao`; laço → 0; sem `acao` → n/2.
    public static func quadroParado(_ s: SequenciaDoKit, pose: Int? = nil) -> Int {
        if let pose, s.quadros.indices.contains(pose) { return pose }
        if s.laco { return 0 }
        if let acao = s.acao, acao.count == 2, acao[0] <= acao[1], s.quadros.indices.contains(acao[1]) {
            return (acao[0] + acao[1]) / 2
        }
        return s.quadros.count / 2
    }
}

/// Quadros PNG de uma pasta, decodificados de uma vez por arquivo (são 3 a 12 imagens de 320 px);
/// o roteiro pode repetir o mesmo arquivo sem decodificar de novo.
public final class QuadrosPNG: FonteDeQuadros {
    private let imagens: [CGImage]
    private let duracoes: [TimeInterval]
    private var indice = 0

    /// nil se o roteiro for vazio ou algum PNG faltar/não decodificar (para cair na reserva).
    public init?(pasta: URL, roteiro: [(arquivo: String, duracao: TimeInterval)]) {
        guard !roteiro.isEmpty else { return nil }
        var lidas: [String: CGImage] = [:]
        var sequencia: [CGImage] = []
        for passo in roteiro {
            if let imagem = lidas[passo.arquivo] {
                sequencia.append(imagem)
                continue
            }
            let url = pasta.appendingPathComponent(passo.arquivo)
            guard let fonte = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let imagem = CGImageSourceCreateImageAtIndex(fonte, 0, nil)
            else { return nil }
            lidas[passo.arquivo] = imagem
            sequencia.append(imagem)
        }
        imagens = sequencia
        duracoes = roteiro.map(\.duracao)
    }

    public var quantidade: Int { imagens.count }

    public func proximo() -> (imagem: CGImage, duracao: TimeInterval)? {
        guard indice < imagens.count else { return nil }
        defer { indice += 1 }
        return (imagens[indice], duracoes[indice])
    }
}
