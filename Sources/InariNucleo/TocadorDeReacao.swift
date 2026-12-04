import CoreGraphics
import Foundation

/// Abre e toca as fontes de uma `Reacao`; a vista só desenha o que `mostrar` recebe.
@MainActor public enum TocadorDeReacao {
    public struct Aberta {
        public let fonte: FonteDeReacao
        public let quadros: any FonteDeQuadros
        /// Repete ciclos até a Task ser cancelada (a sequência do kit marca `laco`).
        public let laco: Bool
        /// Sequência PNG: a vista dissolve entre os quadros.
        public let suave: Bool
        let reabrir: () -> (any FonteDeQuadros)?
    }

    /// Primeira fonte que resolve e decodifica. Fonte de sequência sem catálogo, pasta ou PNG passa para a próxima.
    public static func abrir(_ fontes: [FonteDeReacao], url: (String) -> URL?, catalogo: CatalogoDoKit?) -> Aberta? {
        for fonte in fontes {
            if let nome = fonte.sequencia {
                guard let sequencia = catalogo?[nome], let pasta = url("v13/\(nome)") else { continue }
                let duracoes = RitmoDoApp.duracoes(sequencia)
                let quadros = sequencia.quadros
                guard let png = QuadrosPNG(pasta: pasta, quadros: quadros, duracoes: duracoes) else { continue }
                return Aberta(
                    fonte: fonte, quadros: png, laco: sequencia.laco, suave: true,
                    reabrir: { QuadrosPNG(pasta: pasta, quadros: quadros, duracoes: duracoes) }
                )
            }
            if let u = url(fonte.arquivo), let animacao = AnimacaoWebP(url: u) {
                return Aberta(fonte: fonte, quadros: animacao, laco: false, suave: false, reabrir: { AnimacaoWebP(url: u) })
            }
        }
        return nil
    }

    /// Primeiro quadro da primeira imagem parada que decodifica.
    public static func parada(_ nomes: [String], url: (String) -> URL?) -> CGImage? {
        for nome in nomes {
            if let u = url(nome), let imagem = AnimacaoWebP(url: u)?.proximo()?.imagem { return imagem }
        }
        return nil
    }

    /// Toca `fonte.ciclos(...)` ciclos inteiros (ou, em laço, até cancelar), com prazo contínuo (desconta o tempo de compor).
    /// Devolve false se a Task foi cancelada (sem terminar), true ao fim.
    public static func tocar(_ aberta: Aberta, mostrar: (CGImage) -> Void) async -> Bool {
        if aberta.quadros.quantidade <= 1 {
            if let q = aberta.quadros.proximo() { mostrar(q.imagem) }
            return !Task.isCancelled
        }
        let trecho = aberta.fonte.trecho ?? 0...Int.max
        var prazo = ContinuousClock.now
        var animacao = aberta.quadros
        var ciclos = 1
        var feitos = 0
        var duracaoDoCiclo: TimeInterval = 0
        while aberta.laco || feitos < ciclos {
            // Trecho: compõe sem mostrar os quadros de antes (cada um é retalho do anterior).
            for _ in 0..<trecho.lowerBound { _ = animacao.proximo() }
            var indice = trecho.lowerBound
            var duracaoDoCicloAtual: TimeInterval = 0
            while indice <= trecho.upperBound, let q = animacao.proximo() {
                indice += 1
                mostrar(q.imagem)
                duracaoDoCicloAtual += q.duracao
                prazo += .seconds(q.duracao)
                try? await Task.sleep(until: prazo, clock: .continuous)
                if Task.isCancelled { return false }
            }
            feitos += 1
            if feitos == 1, !aberta.laco {
                duracaoDoCiclo = duracaoDoCicloAtual
                ciclos = aberta.fonte.ciclos(duracaoDoCiclo: duracaoDoCiclo)
            }
            if aberta.laco || feitos < ciclos {
                guard let nova = aberta.reabrir() else { break }
                animacao = nova
            }
        }
        return !Task.isCancelled
    }
}
