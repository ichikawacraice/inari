import Foundation

/// Semana a partir daqui: a conta não serve de destino.
let semanaCheia = 95.0
/// O gatilho só rearma com a conta em uso abaixo de `limite - margemDeRearme`.
let margemDeRearme = 5.0

/// A conta salva, com leitura, que tem mais folga: menor % de 5 h (sem a janela = 0), depois menor % da semana,
/// depois o nome. Contas com semana ≥ 95% ficam fora.
public func contaComMaisFolga(_ linhas: [LinhaDeConta]) -> LinhaDeConta? {
    let candidatas = linhas.filter { l in
        guard l.podeTrocar, !l.semLeitura, let semana = l.usoSemana else { return false }
        return semana < semanaCheia
    }
    return candidatas.min { a, b in
        let (ca, cb) = (a.usoCincoHoras ?? 0, b.usoCincoHoras ?? 0)
        if ca != cb { return ca < cb }
        let (sa, sb) = (a.usoSemana ?? 0, b.usoSemana ?? 0)
        if sa != sb { return sa < sb }
        return a.nome.localizedStandardCompare(b.nome) == .orderedAscending
    }
}

/// O cartão "troca sugerida": a conta em uso passou do limite de 5 h; `destino` nil = nenhuma com folga.
public struct SugestaoDeTroca: Sendable, Equatable {
    public var contaEmUso: String
    public var nomeEmUso: String
    public var uso: Double
    public var destino: String?
    public var nomeDestino: String?
    public var usoDestino: Double?

    public init(
        contaEmUso: String, nomeEmUso: String, uso: Double, destino: String?, nomeDestino: String?, usoDestino: Double?
    ) {
        self.contaEmUso = contaEmUso
        self.nomeEmUso = nomeEmUso
        self.uso = uso
        self.destino = destino
        self.nomeDestino = nomeDestino
        self.usoDestino = usoDestino
    }

    public var texto: String {
        let base = "Conta \(nomeEmUso) está em \(Int(uso.rounded()))% (5 h)."
        guard let nomeDestino else { return base + " Nenhuma outra conta tem folga agora." }
        return base + " A conta \(nomeDestino) tem \(Int((usoDestino ?? 0).rounded()))%."
    }
}

/// Dispara uma vez quando a janela de 5 h da conta em uso cruza o limite (na subida). Rearma quando ela cai abaixo de
/// `limite - 5` ou quando a conta em uso muda.
public struct VigiaDeTroca: Sendable {
    private var armada = true
    private var ultimaConta: String?

    public init() {}

    public mutating func avaliar(_ linhas: [LinhaDeConta], limite: Double) -> SugestaoDeTroca? {
        guard let ativa = linhas.first(where: \.ativa), !ativa.semLeitura, let uso = ativa.usoCincoHoras else {
            return nil
        }
        if ativa.id != ultimaConta {
            ultimaConta = ativa.id
            armada = true
        }
        if uso < limite - margemDeRearme { armada = true }
        guard armada, uso >= limite else { return nil }
        armada = false
        let destino = contaComMaisFolga(linhas)
        return SugestaoDeTroca(
            contaEmUso: ativa.id, nomeEmUso: ativa.nome, uso: uso,
            destino: destino?.id, nomeDestino: destino?.nome, usoDestino: destino.map { $0.usoCincoHoras ?? 0 })
    }
}
