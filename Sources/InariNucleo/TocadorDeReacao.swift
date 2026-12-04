import CoreGraphics
import Foundation

/// Abre e toca as fontes de uma `Reacao`; a vista só desenha o que `mostrar` recebe.
@MainActor public enum TocadorDeReacao {
    public typealias Aberta = (fonte: FonteDeReacao, url: URL, animacao: AnimacaoWebP)

    /// Primeira fonte cujo arquivo resolve e decodifica.
    public static func abrir(_ fontes: [FonteDeReacao], url: (String) -> URL?) -> Aberta? {
        for fonte in fontes {
            if let u = url(fonte.arquivo), let animacao = AnimacaoWebP(url: u) {
                return (fonte, u, animacao)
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

    /// Toca `fonte.ciclos(...)` ciclos inteiros, com prazo contínuo (desconta o tempo de compor).
    /// Devolve false se a Task foi cancelada (sem terminar), true ao fim.
    public static func tocar(_ aberta: Aberta, mostrar: (CGImage) -> Void) async -> Bool {
        if aberta.animacao.quantidade <= 1 {
            if let q = aberta.animacao.proximo() { mostrar(q.imagem) }
            return !Task.isCancelled
        }
        let trecho = aberta.fonte.trecho ?? 0...Int.max
        var prazo = ContinuousClock.now
        var animacao = aberta.animacao
        var ciclos = 1
        var feitos = 0
        var duracaoDoCiclo: TimeInterval = 0
        while feitos < ciclos {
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
            if feitos == 1 {
                duracaoDoCiclo = duracaoDoCicloAtual
                ciclos = aberta.fonte.ciclos(duracaoDoCiclo: duracaoDoCiclo)
            }
            if feitos < ciclos {
                guard let nova = AnimacaoWebP(url: aberta.url) else { break }
                animacao = nova
            }
        }
        return !Task.isCancelled
    }
}
