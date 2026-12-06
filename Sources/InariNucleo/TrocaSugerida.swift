import Foundation

/// Maior cota (5 h ou semana) a partir daqui: a conta não serve de destino. É o vermelho da pílula.
let cotaCheia = CotaDaBarra.limiar
/// O gatilho só rearma com a conta em uso abaixo de `limite - margemDeRearme`.
let margemDeRearme = 5.0

/// A conta salva, com leitura, que tem mais folga: menor das maiores cotas (5 h ou semana; sem a janela de 5 h, só a
/// semana), depois a semana que renova antes, depois o nome. Contas com a maior cota ≥ 90% ficam fora.
public func contaComMaisFolga(_ linhas: [LinhaDeConta]) -> LinhaDeConta? {
    let candidatas: [(linha: LinhaDeConta, maior: Double)] = linhas.compactMap { l in
        guard l.podeTrocar, !l.semLeitura, l.usoSemana != nil, let maior = l.maiorCota, maior.uso < cotaCheia else {
            return nil
        }
        return (l, maior.uso)
    }
    return candidatas.min { a, b in
        if a.maior != b.maior { return a.maior < b.maior }
        let (ra, rb) = (a.linha.semanaRenovaEm ?? .distantFuture, b.linha.semanaRenovaEm ?? .distantFuture)
        if ra != rb { return ra < rb }
        return a.linha.nome.localizedStandardCompare(b.linha.nome) == .orderedAscending
    }?.linha
}

/// O cartão "troca sugerida": a maior cota da conta em uso passou do limite; `destino` nil = nenhuma com folga.
/// `janela` e `janelaDestino` são `"5 h"` ou `"semana"`: a maior cota de cada conta.
public struct SugestaoDeTroca: Sendable, Equatable {
    public var contaEmUso: String
    public var nomeEmUso: String
    public var uso: Double
    public var janela: String
    public var destino: String?
    public var nomeDestino: String?
    public var usoDestino: Double?
    public var janelaDestino: String?
    public var produto: Produto
    /// Quando a cota de 5 h acaba no ritmo atual; `nil` = o cartão é do limite.
    public var previsao: PrevisaoDeFim? = nil

    public init(
        contaEmUso: String, nomeEmUso: String, uso: Double, janela: String, destino: String?, nomeDestino: String?,
        usoDestino: Double?, janelaDestino: String?, produto: Produto = .claude,
        previsao: PrevisaoDeFim? = nil
    ) {
        self.contaEmUso = contaEmUso
        self.nomeEmUso = nomeEmUso
        self.uso = uso
        self.janela = janela
        self.destino = destino
        self.nomeDestino = nomeDestino
        self.usoDestino = usoDestino
        self.janelaDestino = janelaDestino
        self.produto = produto
        self.previsao = previsao
    }

    public var titulo: String {
        previsao == nil ? tr("Cota perto do limite", "Quota near the limit") : tr("A cota vai acabar", "Quota is running out")
    }

    public var texto: String { texto(fuso: .current) }

    func texto(fuso: TimeZone) -> String {
        let prefixo = produto == .codex ? "Codex · " : ""
        let base: String
        if let previsao {
            let acaba = horaCurta(previsao.acabaEm, fuso: fuso)
            let renova = horaCurta(previsao.renovaEm, fuso: fuso)
            base = prefixo + tr(
                "No ritmo atual, a cota de \(nomeEmUso) acaba às \(acaba) (renova às \(renova)).",
                "At the current pace, \(nomeEmUso)'s quota runs out at \(acaba) (resets at \(renova)).")
        } else {
            let pct = Int(uso.rounded())
            base = prefixo + tr(
                "Conta \(nomeEmUso) está em \(pct)% (\(rotuloDaJanela(janela))).",
                "Account \(nomeEmUso) is at \(pct)% (\(rotuloDaJanela(janela))).")
        }
        guard let nomeDestino else {
            return base + tr(" Nenhuma outra conta tem folga agora.", " No other account has room right now.")
        }
        let rotulo = janelaDestino.map { " (\(rotuloDaJanela($0)))" } ?? ""
        let pctDestino = Int((usoDestino ?? 0).rounded())
        return base + tr(
            " A conta \(nomeDestino) tem \(pctDestino)%\(rotulo).",
            " Account \(nomeDestino) is at \(pctDestino)%\(rotulo).")
    }
}

/// A janela vem como `"5 h"` ou `"semana"` (rótulo da cota); só a segunda muda de idioma.
public func rotuloDaJanela(_ janela: String) -> String {
    janela == "semana" ? tr("semana", "week") : janela
}

/// Dispara uma vez quando a maior cota (5 h ou semana) da conta em uso cruza o limite (na subida). Rearma quando ela
/// cai abaixo de `limite - 5` ou quando a conta em uso muda.
public struct VigiaDeTroca: Sendable {
    private var armada = true
    private var ultimaConta: String?

    public init() {}

    public mutating func avaliar(
        _ todas: [LinhaDeConta], limite: Double, produto: Produto = .claude
    ) -> SugestaoDeTroca? {
        let linhas = todas.filter { $0.produto == produto }
        guard let ativa = linhas.first(where: \.ativa), !ativa.semLeitura, let maior = ativa.maiorCota else {
            return nil
        }
        if ativa.id != ultimaConta {
            ultimaConta = ativa.id
            armada = true
        }
        if maior.uso < limite - margemDeRearme { armada = true }
        guard armada, maior.uso >= limite else { return nil }
        armada = false
        return sugestaoPorLimite(linhas, produto: produto)
    }
}

/// O cartão do limite para a conta em uso do produto, sem conferir o limite; `nil` sem conta em uso lida.
func sugestaoPorLimite(_ todas: [LinhaDeConta], produto: Produto) -> SugestaoDeTroca? {
    let linhas = todas.filter { $0.produto == produto }
    guard let ativa = linhas.first(where: \.ativa), !ativa.semLeitura, let maior = ativa.maiorCota else { return nil }
    let destino = contaComMaisFolga(linhas)
    let maiorDestino = destino?.maiorCota
    return SugestaoDeTroca(
        contaEmUso: ativa.id, nomeEmUso: ativa.nome, uso: maior.uso, janela: maior.rotulo,
        destino: destino?.id, nomeDestino: destino?.nome, usoDestino: maiorDestino?.uso,
        janelaDestino: maiorDestino?.rotulo, produto: produto)
}
