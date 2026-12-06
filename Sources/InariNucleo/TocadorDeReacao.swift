import CoreGraphics
import Foundation

/// Abre e toca as fontes de uma `Reacao`; a vista só desenha o que `mostrar` recebe.
@MainActor public enum TocadorDeReacao {
    public struct Aberta {
        public let fonte: FonteDeReacao
        public let quadros: any FonteDeQuadros
        /// Repete ciclos até a Task ser cancelada (a sequência do kit marca `laco`); com `duracaoAlvo` na fonte, para ao atingir o alvo.
        public let laco: Bool
        /// Sequência PNG: a vista dissolve entre os quadros.
        public let suave: Bool
        let reabrir: () -> (any FonteDeQuadros)?

        /// A mesma fonte começando no ciclo, sem a entrada (o laço que volta à vista, INA-F88).
        public func semEntrada() -> Aberta {
            Aberta(fonte: fonte, quadros: reabrir() ?? quadros, laco: laco, suave: suave, reabrir: reabrir)
        }
    }

    /// Quadros de uma volta guardados em memória: as voltas seguintes não reabrem nem decodificam de novo (INA-F88).
    private final class QuadrosGravados: FonteDeQuadros {
        private let gravados: [(imagem: CGImage, duracao: TimeInterval)]
        private var indice = 0
        init(_ gravados: [(imagem: CGImage, duracao: TimeInterval)]) { self.gravados = gravados }
        var todos: [(imagem: CGImage, duracao: TimeInterval)] { gravados }
        var quantidade: Int { gravados.count }
        func proximo() -> (imagem: CGImage, duracao: TimeInterval)? {
            guard indice < gravados.count else { return nil }
            defer { indice += 1 }
            return gravados[indice]
        }
    }

    /// Acima disto a volta não fica em memória (um quadro de 320 px tem ~400 KB).
    static let limiteDeQuadrosGravados = 48

    /// Menos quadros que isto: a vista dissolve entre eles (com mais, 120 ms de dissolve borraria quadros de 80 ms).
    static let quadrosParaDissolver = 6

    /// Primeira fonte que resolve e decodifica. Fonte de sequência sem catálogo, pasta ou PNG passa para a próxima.
    /// Laço com `entrada`: a primeira fonte é entrada + ciclo; `reabrir` devolve só o ciclo.
    public static func abrir(_ fontes: [FonteDeReacao], url: (String) -> URL?, catalogo: CatalogoDoKit?) -> Aberta? {
        for fonte in fontes {
            if let nome = fonte.sequencia, let nomeDaAcao = fonte.acaoDe, let pose = fonte.poseDaAcao {
                // Repouso vivo: laço e ação são subpastas de `kit`, então os arquivos levam o prefixo da sequência.
                guard let laco = catalogo?[nome], let acao = catalogo?[nomeDaAcao], let pasta = url("kit"),
                      let vivo = RitmoDoApp.repousoComAcao(
                          laco: laco, nomeDoLaco: nome, acao: acao, nomeDaAcao: nomeDaAcao, pose: pose
                      ),
                      let png = QuadrosPNG(pasta: pasta, roteiro: vivo.ida + vivo.ciclo)
                else { continue }
                return Aberta(
                    fonte: fonte, quadros: png, laco: true, suave: false,
                    reabrir: { QuadrosPNG(pasta: pasta, roteiro: vivo.ciclo) }
                )
            }
            if let nome = fonte.sequencia {
                guard let sequencia = catalogo?[nome], let pasta = url("kit/\(nome)") else { continue }
                if let pose = fonte.pose, let vivo = RitmoDoApp.sustentado(sequencia, pose: pose) {
                    let arquivos = { (passos: [(quadro: Int, duracao: TimeInterval)]) in
                        passos.map { (arquivo: sequencia.quadros[$0.quadro], duracao: $0.duracao) }
                    }
                    guard vivo.ciclo.allSatisfy({ sequencia.quadros.indices.contains($0.quadro) }),
                          let png = QuadrosPNG(pasta: pasta, roteiro: arquivos(vivo.ida + vivo.ciclo))
                    else { continue }
                    return Aberta(
                        fonte: fonte, quadros: png, laco: true, suave: false,
                        reabrir: { QuadrosPNG(pasta: pasta, roteiro: arquivos(vivo.ciclo)) }
                    )
                }
                let ciclo = RitmoDoApp.roteiro(sequencia).compactMap { passo -> (arquivo: String, duracao: TimeInterval)? in
                    sequencia.quadros.indices.contains(passo.quadro) ? (sequencia.quadros[passo.quadro], passo.duracao) : nil
                }
                var primeiro = ciclo
                if sequencia.laco, let entrada = sequencia.entrada, entrada.quadros.count == entrada.duracoesMs.count {
                    primeiro = zip(entrada.quadros, entrada.duracoesMs).map { ($0, Double($1) / 1000) } + ciclo
                }
                guard let png = QuadrosPNG(pasta: pasta, roteiro: primeiro) else { continue }
                return Aberta(
                    fonte: fonte, quadros: png, laco: sequencia.laco,
                    suave: sequencia.quadros.count < quadrosParaDissolver,
                    reabrir: { QuadrosPNG(pasta: pasta, roteiro: ciclo) }
                )
            }
            if let u = url(fonte.arquivo), let animacao = AnimacaoWebP(url: u) {
                return Aberta(fonte: fonte, quadros: animacao, laco: false, suave: false, reabrir: { AnimacaoWebP(url: u) })
            }
        }
        return nil
    }

    /// Imagem parada de Reduzir Movimento: a pose da ação no catálogo (`RitmoDoApp.quadroParado`),
    /// depois as `paradas` da reação.
    public static func parada(reacao: Reacao, url: (String) -> URL?, catalogo: CatalogoDoKit?) -> CGImage? {
        for fonte in reacao.fontes {
            guard let nome = fonte.sequencia, let sequencia = catalogo?[nome], let pasta = url("kit/\(nome)") else { continue }
            let i = RitmoDoApp.quadroParado(sequencia, pose: fonte.pose)
            guard sequencia.quadros.indices.contains(i) else { continue }
            let arquivo = pasta.appendingPathComponent(sequencia.quadros[i])
            if let imagem = AnimacaoWebP(url: arquivo)?.proximo()?.imagem { return imagem }
        }
        return parada(reacao.paradas, url: url)
    }

    /// Primeiro quadro da primeira imagem parada que decodifica.
    public static func parada(_ nomes: [String], url: (String) -> URL?) -> CGImage? {
        for nome in nomes {
            if let u = url(nome), let imagem = AnimacaoWebP(url: u)?.proximo()?.imagem { return imagem }
        }
        return nil
    }

    /// Toca `fonte.ciclos(...)` ciclos inteiros, com prazo contínuo (desconta o tempo de compor).
    /// Laço sem `duracaoAlvo` repete até cancelar; com alvo, ciclos inteiros até o total (entrada incluída) chegar ao alvo.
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
        var total: TimeInterval = 0
        // A volta reaberta é gravada; as seguintes tocam a gravação (mesmas imagens, sem pular o trecho).
        var gravando: [(imagem: CGImage, duracao: TimeInterval)]?
        var gravada: QuadrosGravados?
        func faltaCiclo() -> Bool {
            guard aberta.laco else { return feitos < ciclos }
            guard let alvo = aberta.fonte.duracaoAlvo else { return true }
            return feitos == 0 || total < alvo
        }
        while faltaCiclo() {
            // Trecho: compõe sem mostrar os quadros de antes (cada um é retalho do anterior).
            if gravada == nil { for _ in 0..<trecho.lowerBound { _ = animacao.proximo() } }
            var indice = gravada == nil ? trecho.lowerBound : 0
            let limite = gravada == nil ? trecho.upperBound : Int.max
            var duracaoDoCicloAtual: TimeInterval = 0
            while indice <= limite, let q = animacao.proximo() {
                indice += 1
                gravando?.append(q)
                mostrar(q.imagem)
                duracaoDoCicloAtual += q.duracao
                prazo += .seconds(q.duracao)
                try? await Task.sleep(until: prazo, clock: .continuous)
                if Task.isCancelled { return false }
            }
            feitos += 1
            total += duracaoDoCicloAtual
            if feitos == 1, !aberta.laco {
                duracaoDoCiclo = duracaoDoCicloAtual
                ciclos = aberta.fonte.ciclos(duracaoDoCiclo: duracaoDoCiclo)
            }
            if let g = gravando {
                gravando = nil
                gravada = QuadrosGravados(g)
            }
            if faltaCiclo() {
                if let gravada {
                    animacao = QuadrosGravados(gravada.todos)
                    continue
                }
                guard let nova = aberta.reabrir() else { break }
                animacao = nova
                if nova.quantidade <= limiteDeQuadrosGravados { gravando = [] }
            }
        }
        return !Task.isCancelled
    }
}
