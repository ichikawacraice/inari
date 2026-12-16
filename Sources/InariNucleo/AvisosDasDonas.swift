import Foundation

// Notificação do sistema quando uma dona entrega, para ou pergunta (INA-F91, decisão ICH-Q47).
// Regra pura: a leitura do kit e o marcador entram, os avisos e o marcador novo saem.

/// Maior instante já visto por projeto. `inicio` é a primeira abertura: projeto sem marca corta nele.
public struct MarcadorDeAvisos: Codable, Sendable, Equatable {
    public var inicio: Date
    public var projetos: [String: Date]

    public init(inicio: Date, projetos: [String: Date]) {
        self.inicio = inicio
        self.projetos = projetos
    }
}

/// Onde o clique na notificação leva: a seção Entregues da aba Sessões ou a aba Perguntas.
public enum DestinoDoAviso: String, Sendable { case entregues, perguntas, caixa }

public struct AvisoDeDona: Sendable, Equatable {
    public let id: String
    public let titulo: String
    public let corpo: String
    public let destino: DestinoDoAviso
    public let em: Date
    /// O item foi entregue, inteiro ou em parte (não parado nem pergunta): a raposinha entrega um presente (INA-F92).
    public var entregou = false
}

private let tamanhoDoResultadoCurto = 80

/// Avisos novos desde o marcador, em ordem de chegada. Sem marcador (primeira abertura) não avisa nada:
/// devolve o marcador nascido em `agora`. Acima de `teto`, os primeiros e um resumo.
public func avisosDasDonas(
    itens: [ItemDoKit], perguntas: [PerguntaDoKit], marcador: MarcadorDeAvisos?, agora: Date, teto: Int = 5
) -> (avisos: [AvisoDeDona], marcador: MarcadorDeAvisos) {
    guard var novo = marcador else { return ([], MarcadorDeAvisos(inicio: agora, projetos: [:])) }
    let antigo = novo
    func corte(_ projeto: String) -> Date { antigo.projetos[projeto] ?? antigo.inicio }
    func marcar(_ projeto: String, _ em: Date) {
        if em > (novo.projetos[projeto] ?? novo.inicio) { novo.projetos[projeto] = em }
    }

    var avisos: [AvisoDeDona] = []
    for item in itens {
        guard let entrega = item.entrega, let em = entrega.em, em > corte(item.projeto) else { continue }
        marcar(item.projeto, em)
        avisos.append(AvisoDeDona(
            id: "\(item.id)#\(dataISOdoKit(em))", titulo: tituloDaEntrega(item, entrega), corpo: item.titulo,
            destino: .entregues, em: em, entregou: entrega.desfecho != "parado"))
    }
    for pergunta in perguntas where pergunta.estado == .aberta {
        guard let em = pergunta.criadoEm, em > corte(pergunta.projeto) else { continue }
        marcar(pergunta.projeto, em)
        let aguarda = "🟡 \(tr("aguarda", "waiting"))"
        // Com item: o selo do item na frente; sem item (do operador com a orquestradora): o da pergunta.
        let titulo: String
        if let item = pergunta.item?.trimmingCharacters(in: .whitespaces), !item.isEmpty {
            let rotuloDoItem = item.contains("-") ? item : "\(pergunta.sigla)-\(item)"
            titulo = "\(rotuloDoItem) · \(aguarda) · \(pergunta.rotulo) \(pergunta.titulo)"
        } else {
            titulo = "\(pergunta.rotulo) · \(aguarda) · \(pergunta.titulo)"
        }
        avisos.append(AvisoDeDona(id: pergunta.id, titulo: titulo, corpo: pergunta.caso, destino: .perguntas, em: em))
    }
    avisos.sort { $0.em < $1.em }
    guard avisos.count > teto else { return (avisos, novo) }
    let resto = avisos.count - teto
    var cortados = Array(avisos.prefix(teto))
    cortados.append(AvisoDeDona(
        id: "resumo",
        titulo: tr("Inari · mais \(resto) novidades das donas", "Inari · \(resto) more updates from owner sessions"),
        corpo: tr("Veja na aba Sessões.", "See the Sessions tab."), destino: .entregues, em: avisos[teto].em))
    return (cortados, novo)
}

private func tituloDaEntrega(_ item: ItemDoKit, _ entrega: EntregaDoItem) -> String {
    let pr = item.pr.map { " · PR #\($0)" } ?? ""
    switch entrega.desfecho {
    case "parado":
        let curto = resultadoCurto(entrega.resultado)
        return "\(item.rotulo) · 🔴 \(tr("parada", "stopped"))" + (curto.map { " · \($0)" } ?? "")
    case "parcial":
        return "\(item.rotulo) · 🟢 \(tr("entregou em parte", "partly delivered"))\(pr)"
    default:
        return "\(item.rotulo) · 🟢 \(tr("entregou", "delivered"))\(pr)"
    }
}

/// Primeira linha não vazia, até `tamanhoDoResultadoCurto` caracteres com "…".
private func resultadoCurto(_ texto: String?) -> String? {
    guard let linha = texto?.split(whereSeparator: \.isNewline)
        .map({ $0.trimmingCharacters(in: .whitespaces) }).first(where: { !$0.isEmpty }) else { return nil }
    guard linha.count > tamanhoDoResultadoCurto else { return linha }
    return String(linha.prefix(tamanhoDoResultadoCurto - 1)) + "…"
}
