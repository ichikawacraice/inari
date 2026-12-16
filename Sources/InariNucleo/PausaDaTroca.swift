import Foundation

/// Quanto tempo o "Agora não" segura o cartão de troca sugerida.
public let duracaoDaPausaDaTroca: TimeInterval = 60 * 60
/// Maior cota (5 h ou semana) da conta em uso a partir da qual a pausa quebra antes da hora.
public let cotaQueQuebraAPausa = 98.0

/// O "Agora não" do cartão de troca (INA-F97): por produto, segura os dois gatilhos (limite e previsão) da conta em
/// uso por `duracaoDaPausaDaTroca`, ou até a maior cota dela chegar a `cotaQueQuebraAPausa`. Trocar de conta em uso
/// zera. Quando a pausa acaba, o cartão volta se ainda couber, mesmo sem gatilho novo (a vigia já disparou).
/// Dispensado já em 98 % ou mais, os 98 % não quebram a pausa: ela segura até a cota renovar e, se não havia
/// conta com folga, também até aparecer uma (voltar de hora em hora dizendo "nenhuma tem folga" só incomoda).
public struct PausaDaTroca: Codable, Sendable, Equatable {
    struct Recusa: Codable, Sendable, Equatable {
        var conta: String
        var em: Date
        /// A maior cota ao dispensar; `nil` em pausa gravada antes deste campo.
        var uso: Double?
        var semDestino: Bool?
    }

    private var porProduto: [Produto: Recusa] = [:]

    public init() {}

    public mutating func dispensar(_ s: SugestaoDeTroca, agora: Date) {
        porProduto[s.produto] = Recusa(conta: s.contaEmUso, em: agora, uso: s.uso, semDestino: s.destino == nil)
    }

    /// O cartão a mostrar para o produto: a `candidata` dos gatilhos, barrada durante a pausa.
    public mutating func filtrar(
        _ candidata: SugestaoDeTroca?, produto: Produto, linhas: [LinhaDeConta], limite: Double,
        previsao: PrevisaoDeFim?, agora: Date
    ) -> SugestaoDeTroca? {
        guard let recusa = porProduto[produto] else { return candidata }
        guard let ativa = linhas.first(where: { $0.produto == produto && $0.ativa }) else { return candidata }
        guard ativa.id == recusa.conta else {
            porProduto[produto] = nil
            return candidata
        }
        let maior = ativa.semLeitura ? nil : ativa.maiorCota?.uso
        var venceu = agora.timeIntervalSince(recusa.em) >= duracaoDaPausaDaTroca
        let quebrou: Bool
        if (recusa.uso ?? 0) >= cotaQueQuebraAPausa {
            let semDestino = recusa.semDestino == true
            quebrou = (maior.map { $0 < cotaQueQuebraAPausa } ?? false)
                || (semDestino && sugestaoPorLimite(linhas, produto: produto)?.destino != nil)
            if semDestino { venceu = false }
        } else {
            quebrou = (maior ?? 0) >= cotaQueQuebraAPausa
        }
        guard venceu || quebrou else { return nil }
        porProduto[produto] = nil
        if let candidata { return candidata }
        if let previsao, previsao.acabaEm.timeIntervalSince(agora) <= antecedenciaDoAviso,
           let s = sugestaoPorPrevisao(linhas, previsao: previsao, produto: produto) { return s }
        guard let maior, maior >= min(limite, cotaQueQuebraAPausa) else { return nil }
        return sugestaoPorLimite(linhas, produto: produto)
    }
}
