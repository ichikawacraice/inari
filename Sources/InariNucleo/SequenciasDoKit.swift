import CoreGraphics
import Foundation
import ImageIO

/// Qualquer coisa que entrega quadros em ordem (WebP animado, quadros PNG do kit).
public protocol FonteDeQuadros: AnyObject {
    var quantidade: Int { get }
    func proximo() -> (imagem: CGImage, duracao: TimeInterval)?
}

/// Uma sequência do kit, como o script `importar-sequencias-do-kit.sh` a grava em `v13/sequencias.json`.
public struct SequenciaDoKit: Decodable, Equatable, Sendable {
    public let quadros: [String]
    public let duracoesMs: [Int]
    public let laco: Bool
    /// Trecho de ação `[i, j]`, índices 0-based inclusive.
    public let acao: [Int]?

    public init(quadros: [String], duracoesMs: [Int], laco: Bool, acao: [Int]? = nil) {
        self.quadros = quadros
        self.duracoesMs = duracoesMs
        self.laco = laco
        self.acao = acao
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
    static let acaoMinima: TimeInterval = 1.4

    public static func duracoes(_ s: SequenciaDoKit) -> [TimeInterval] {
        let manifesto = s.duracoesMs.map { Double($0) / 1000 }
        if s.laco { return manifesto.map { $0 * fatorDeLaco } }
        if let acao = s.acao, acao.count == 2, acao[0] <= acao[1], manifesto.indices.contains(acao[0]),
           manifesto.indices.contains(acao[1])
        {
            let faixa = acao[0]...acao[1]
            var d = manifesto
            let soma = faixa.reduce(0) { $0 + manifesto[$1] }
            if soma < acaoMinima {
                for i in faixa { d[i] = acaoMinima / Double(faixa.count) }
            }
            return d
        }
        switch manifesto.count {
        case 0: return []
        case 1: return [ultimo]
        case 2: return [primeiro, ultimo]
        default:
            let parte = meio / Double(manifesto.count - 2)
            return [primeiro] + Array(repeating: parte, count: manifesto.count - 2) + [ultimo]
        }
    }
}

/// Quadros PNG de uma pasta, decodificados de uma vez (são 3 a 12 imagens de 320 px).
public final class QuadrosPNG: FonteDeQuadros {
    private let imagens: [CGImage]
    private let duracoes: [TimeInterval]
    private var indice = 0

    /// nil se algum PNG faltar ou não decodificar (para cair na reserva).
    public init?(pasta: URL, quadros: [String], duracoes: [TimeInterval]) {
        guard !quadros.isEmpty, quadros.count == duracoes.count else { return nil }
        var lidas: [CGImage] = []
        for nome in quadros {
            let url = pasta.appendingPathComponent(nome)
            guard let fonte = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let imagem = CGImageSourceCreateImageAtIndex(fonte, 0, nil)
            else { return nil }
            lidas.append(imagem)
        }
        imagens = lidas
        self.duracoes = duracoes
    }

    public var quantidade: Int { imagens.count }

    public func proximo() -> (imagem: CGImage, duracao: TimeInterval)? {
        guard indice < imagens.count else { return nil }
        defer { indice += 1 }
        return (imagens[indice], duracoes[indice])
    }
}
