import Foundation

/// Quando uma data comemorativa vale.
public enum PeriodoDaData: Sendable, Equatable {
    case mes(Int)  // o mês inteiro
    case dias(mes: Int, de: Int, ate: Int)  // dias do mês, inclusive
    case pascoa(de: Int, ate: Int)  // dias relativos ao Domingo de Páscoa, inclusive
}

public struct DataComemorativa: Sendable {
    public let id: String
    public let nome: String

    /// O nome que a Lojinha mostra: `nome` fica em português (é dado do calendário), este segue o idioma do app.
    public var nomeLegivel: String {
        switch id {
        case "natal": tr("Natal", "Christmas")
        case "ano-novo": tr("Ano-Novo", "New Year")
        case "carnaval": tr("Carnaval", "Brazilian Carnival")
        case "pascoa": tr("Páscoa", "Easter")
        case "festa-junina": tr("Festa Junina", "Festa Junina (Brazilian June Festival)")
        case "dia-dos-namorados": tr("Dia dos Namorados", "Brazilian Valentine’s Day")
        default: nome
        }
    }
    public let prioridade: Int
    public let periodo: PeriodoDaData
    /// A peça da data: uma delas, sempre.
    public let pecas: [Acessorio]
    /// Favoritas para a segunda peça.
    public let extras: [Acessorio]

    public init(
        id: String, nome: String, prioridade: Int, periodo: PeriodoDaData,
        pecas: [Acessorio], extras: [Acessorio]
    ) {
        self.id = id
        self.nome = nome
        self.prioridade = prioridade
        self.periodo = periodo
        self.pecas = pecas
        self.extras = extras
    }
}

public enum CalendarioDeDatas {
    public static let todas: [DataComemorativa] = [
        DataComemorativa(
            id: "natal", nome: "Natal", prioridade: 1, periodo: .mes(12),
            pecas: [.gorroDeNatal], extras: [.cachecol]),
        DataComemorativa(
            id: "halloween", nome: "Halloween", prioridade: 1, periodo: .mes(10),
            pecas: [.chapeuDeBruxa], extras: []),
        DataComemorativa(
            id: "ano-novo", nome: "Ano-Novo", prioridade: 2, periodo: .dias(mes: 1, de: 1, ate: 7),
            pecas: [.oculosDeAnoNovo, .chapeuDeAniversario],
            extras: [.oculosDeAnoNovo, .chapeuDeAniversario]),
        DataComemorativa(
            id: "carnaval", nome: "Carnaval", prioridade: 2, periodo: .pascoa(de: -50, ate: -46),
            pecas: [.mascaraDeCarnaval], extras: [.serpentina]),
        DataComemorativa(
            id: "pascoa", nome: "Páscoa", prioridade: 2, periodo: .pascoa(de: -7, ate: 0),
            pecas: [.orelhasDeCoelho], extras: []),
        DataComemorativa(
            id: "festa-junina", nome: "Festa Junina", prioridade: 1, periodo: .mes(6),
            pecas: [.chapeuDePalha], extras: [.lencoXadrez]),
        DataComemorativa(
            id: "dia-dos-namorados", nome: "Dia dos Namorados", prioridade: 3,
            periodo: .dias(mes: 6, de: 12, ate: 12),
            pecas: [.oculosDeCoracao], extras: [.chapeuDePalha, .lencoXadrez]),
    ]

    /// Domingo de Páscoa (gregoriano, algoritmo de Meeus/Jones/Butcher).
    public static func pascoa(ano: Int) -> (mes: Int, dia: Int) {
        let a = ano % 19
        let b = ano / 100
        let c = ano % 100
        let d = b / 4
        let e = b % 4
        let f = (b + 8) / 25
        let g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30
        let i = c / 4
        let k = c % 4
        let l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let mes = (h + l - 7 * m + 114) / 31
        let dia = (h + l - 7 * m + 114) % 31 + 1
        return (mes, dia)
    }

    /// As datas da tabela são gregorianas: o calendário do sistema (hebraico, islâmico…) só empresta o fuso.
    private static func gregoriano(_ c: Calendar) -> Calendar {
        var g = Calendar(identifier: .gregorian)
        g.timeZone = c.timeZone
        return g
    }

    /// Compara dias do calendário dado (ano, mês, dia), nunca instantes.
    public static func contem(_ periodo: PeriodoDaData, _ dia: Date, calendario: Calendar) -> Bool {
        let calendario = gregoriano(calendario)
        let partes = calendario.dateComponents([.year, .month, .day], from: dia)
        guard let ano = partes.year, let mes = partes.month, let d = partes.day else { return false }
        switch periodo {
        case .mes(let m):
            return mes == m
        case .dias(let m, let de, let ate):
            return mes == m && d >= de && d <= ate
        case .pascoa(let de, let ate):
            let p = pascoa(ano: ano)
            guard
                let domingo = calendario.date(
                    from: DateComponents(year: ano, month: p.mes, day: p.dia)),
                let diferenca = calendario.dateComponents(
                    [.day], from: calendario.startOfDay(for: domingo), to: calendario.startOfDay(for: dia)
                ).day
            else { return false }
            return diferenca >= de && diferenca <= ate
        }
    }

    /// A de maior prioridade que vale no dia e tem ao menos uma peça em `disponiveis`; empate, a primeira da tabela.
    public static func ativa(
        em dia: Date, calendario: Calendar, disponiveis: Set<Acessorio>,
        datas: [DataComemorativa] = todas
    ) -> DataComemorativa? {
        var melhor: DataComemorativa?
        for data in datas
        where contem(data.periodo, dia, calendario: calendario)
            && data.pecas.contains(where: disponiveis.contains)
        {
            if melhor == nil || data.prioridade > melhor!.prioridade { melhor = data }
        }
        return melhor
    }
}
