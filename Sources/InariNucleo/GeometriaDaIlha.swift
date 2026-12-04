import CoreGraphics

public enum ModoDaIlha: String, Codable, Sendable, CaseIterable { case compacto, normal }

/// Medidas da ilha por modo (valores do protótipo aprovado).
public struct MedidasDaIlha: Sendable, Equatable {
    public var largura, alturaMinima, raposinha, inicioDoConteudo, botao, linhaDeAviso,
               linhaDeConta, linhaDeAjuste, espacoEntreAvisos: CGFloat

    public init(
        largura: CGFloat, alturaMinima: CGFloat, raposinha: CGFloat, inicioDoConteudo: CGFloat,
        botao: CGFloat, linhaDeAviso: CGFloat, linhaDeConta: CGFloat, linhaDeAjuste: CGFloat,
        espacoEntreAvisos: CGFloat
    ) {
        self.largura = largura
        self.alturaMinima = alturaMinima
        self.raposinha = raposinha
        self.inicioDoConteudo = inicioDoConteudo
        self.botao = botao
        self.linhaDeAviso = linhaDeAviso
        self.linhaDeConta = linhaDeConta
        self.linhaDeAjuste = linhaDeAjuste
        self.espacoEntreAvisos = espacoEntreAvisos
    }

    public static func de(_ modo: ModoDaIlha) -> MedidasDaIlha {
        switch modo {
        case .normal:
            MedidasDaIlha(
                largura: 700, alturaMinima: 190, raposinha: 80, inicioDoConteudo: 128, botao: 28,
                linhaDeAviso: 0, linhaDeConta: 46, linhaDeAjuste: 42, espacoEntreAvisos: 8)
        case .compacto:
            MedidasDaIlha(
                largura: 620, alturaMinima: 140, raposinha: 56, inicioDoConteudo: 100, botao: 26,
                linhaDeAviso: 38, linhaDeConta: 34, linhaDeAjuste: 34, espacoEntreAvisos: 6)
        }
    }

    public static let larguraFechada: CGFloat = 300
    public static let larguraFechadaComAvisoECota: CGFloat = 340
    public static let alturaFechadaMinima: CGFloat = 32
    public static let alturaMaxima: CGFloat = 560
    public static let topo: CGFloat = 40
    public static let margemDoConteudo: CGFloat = 42
    public static let rodape: CGFloat = 12
}

/// Altura aberta para um conteúdo medido: clamp(42 + conteudo + 12, alturaMinima, 560).
public func alturaAberta(conteudo: CGFloat, modo: ModoDaIlha) -> CGFloat {
    let bruta = MedidasDaIlha.margemDoConteudo + conteudo + MedidasDaIlha.rodape
    return min(max(bruta, MedidasDaIlha.de(modo).alturaMinima), MedidasDaIlha.alturaMaxima)
}

/// max(32, notch).
public func alturaFechada(notch: CGFloat) -> CGFloat {
    max(MedidasDaIlha.alturaFechadaMinima, notch)
}

/// 340 quando a pílula mostra aviso e cota ao mesmo tempo; 300 nos outros casos.
public func larguraFechada(comAviso: Bool, comCota: Bool) -> CGFloat {
    comAviso && comCota ? MedidasDaIlha.larguraFechadaComAvisoECota : MedidasDaIlha.larguraFechada
}
