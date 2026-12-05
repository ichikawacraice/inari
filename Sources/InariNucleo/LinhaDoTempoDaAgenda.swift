import Foundation

/// O dia de um cabeçalho da agenda. `outro` guarda o início do dia.
public enum DiaDaAgenda: Equatable, Sendable {
    case hoje, amanha, outro(Date)
}

public enum LinhaDaAgenda: Equatable, Sendable, Identifiable {
    case dia(DiaDaAgenda)
    case marcoDaCota(Date)
    case pedido(PedidoAgendado)

    public var id: String {
        switch self {
        case .dia(.hoje): return "dia:hoje"
        case .dia(.amanha): return "dia:amanha"
        case .dia(.outro(let d)): return "dia:" + String(Int(d.timeIntervalSince1970))
        case .marcoDaCota: return "cota"
        case .pedido(let p): return p.id.uuidString
        }
    }
}

/// Os pedidos e o marco da cota em ordem de hora, com um cabeçalho antes de cada dia.
/// O primeiro cabeçalho é sempre "hoje"; o que já passou (de dia anterior) fica sob "hoje".
public func linhasDaAgenda(
    _ pedidos: [PedidoAgendado], renovacaoDaCota: Date?, agora: Date, calendario: Calendar
) -> [LinhaDaAgenda] {
    var eventos: [(alvo: Date, marco: Bool, linha: LinhaDaAgenda)] = pedidos.map { ($0.quando.alvo, false, .pedido($0)) }
    if let cota = renovacaoDaCota, cota >= agora { eventos.append((cota, true, .marcoDaCota(cota))) }
    guard !eventos.isEmpty else { return [] }
    eventos.sort { a, b in a.alvo != b.alvo ? a.alvo < b.alvo : (a.marco && !b.marco) }

    let hoje = calendario.startOfDay(for: agora)
    func dia(_ alvo: Date) -> DiaDaAgenda {
        let inicio = calendario.startOfDay(for: alvo)
        let dias = calendario.dateComponents([.day], from: hoje, to: inicio).day ?? 0
        if dias <= 0 { return .hoje }
        return dias == 1 ? .amanha : .outro(inicio)
    }

    var saida: [LinhaDaAgenda] = [.dia(.hoje)]
    var atual = DiaDaAgenda.hoje
    for e in eventos {
        let d = dia(e.alvo)
        if d != atual {
            saida.append(.dia(d))
            atual = d
        }
        saida.append(e.linha)
    }
    return saida
}

public enum AtalhoDeHora: Equatable, Sendable {
    case emUmaHora(Date), hojeAs22(Date), amanhaAs9(Date)
}

/// Atalhos de hora do agendamento: daqui a uma hora (múltiplo de 5 min), hoje 22:00 (se antes das 21:00), amanhã 09:00.
public func atalhosDeHora(agora: Date, calendario: Calendar) -> [AtalhoDeHora] {
    var atalhos: [AtalhoDeHora] = []
    let passo: TimeInterval = 300
    let umaHora = ((agora.timeIntervalSince1970 + 3600) / passo).rounded(.up) * passo
    atalhos.append(.emUmaHora(Date(timeIntervalSince1970: umaHora)))
    if let as21 = calendario.date(bySettingHour: 21, minute: 0, second: 0, of: agora), agora < as21,
        let as22 = calendario.date(bySettingHour: 22, minute: 0, second: 0, of: agora)
    {
        atalhos.append(.hojeAs22(as22))
    }
    if let amanha = calendario.date(byAdding: .day, value: 1, to: agora),
        let as9 = calendario.date(bySettingHour: 9, minute: 0, second: 0, of: amanha)
    {
        atalhos.append(.amanhaAs9(as9))
    }
    return atalhos
}
