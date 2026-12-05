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
                largura: 700, alturaMinima: 236, raposinha: 100, inicioDoConteudo: 148, botao: 28,
                linhaDeAviso: 0, linhaDeConta: 46, linhaDeAjuste: 42, espacoEntreAvisos: 8)
        case .compacto:
            MedidasDaIlha(
                largura: 620, alturaMinima: 184, raposinha: 68, inicioDoConteudo: 112, botao: 26,
                linhaDeAviso: 38, linhaDeConta: 34, linhaDeAjuste: 34, espacoEntreAvisos: 6)
        }
    }

    public static let larguraFechada: CGFloat = 300
    public static let larguraFechadaComAvisoECota: CGFloat = 340
    public static let larguraFechadaMaxima: CGFloat = 640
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

/// Altura da rolagem do conteúdo da ilha aberta: o que sobra de `alturaAberta` sem a margem e o rodapé.
/// Vem do conteúdo medido, não da altura que a forma desenha: esta anima atrasada (INA-F33), e uma
/// rolagem mais baixa que o conteúdo mostra a barra de rolagem e empurra o conteúdo (INA-F37).
public func alturaDaRolagem(conteudo: CGFloat, modo: ModoDaIlha) -> CGFloat {
    max(0, alturaAberta(conteudo: conteudo, modo: modo) - MedidasDaIlha.margemDoConteudo - MedidasDaIlha.rodape)
}

/// max(32, notch).
public func alturaFechada(notch: CGFloat) -> CGFloat {
    max(MedidasDaIlha.alturaFechadaMinima, notch)
}

/// 300 com até um elemento na faixa direita (aviso, cota, selo de perguntas); +40 por elemento além do primeiro
/// (aviso e cota: 340; os três: 380). A música tocando e o uso do computador contam como mais um elemento cada.
public func larguraFechada(
    comAviso: Bool, comCota: Bool, comSelo: Bool = false, comMusica: Bool = false,
    comUso: Bool = false
) -> CGFloat {
    let elementos = [comAviso, comCota, comSelo, comMusica, comUso].filter { $0 }.count
    let acrescimo = MedidasDaIlha.larguraFechadaComAvisoECota - MedidasDaIlha.larguraFechada
    return MedidasDaIlha.larguraFechada + CGFloat(max(0, elementos - 1)) * acrescimo
}

private enum MedidasDoTitulo {
    static let porCaractere: CGFloat = 6.5
    static let inicioSemNotch: CGFloat = 46
    static let folgaDoNotch: CGFloat = 8
    static let direitaBase: CGFloat = 14
    static let direitaDoAviso: CGFloat = 34
    static let direitaDaCota: CGFloat = 66
    static let direitaDoSelo: CGFloat = 34
}

/// Espaço fixo do letreiro da música na pílula fechada: capa mini, folga e a janela do texto que rola.
public enum MedidasDoLetreiro {
    public static let capa: CGFloat = 16
    public static let folga: CGFloat = 6
    public static let janela: CGFloat = 118
    public static var largura: CGFloat { capa + folga + janela }
    /// O que o letreiro soma à faixa direita (largura + o espaçamento da faixa).
    public static var naFaixa: CGFloat { largura + 10 }
    /// O que as barrinhas (modo reunião) somam à faixa direita.
    public static let barrinhasNaFaixa: CGFloat = 26
}

/// Espaço fixo do texto de uso do computador (CPU e memória) na pílula fechada.
public enum MedidasDoUsoNaPilula {
    public static let largura: CGFloat = 116
    /// O que o uso soma à faixa direita (largura + o espaçamento da faixa).
    public static var naFaixa: CGFloat { largura + 10 }
}

/// Largura da pílula com o título: cresce com os caracteres, nunca abaixo da largura sem título nem acima de 640.
/// Com notch, o título fica à direita dele e a pílula cresce simétrica. `direitaDaMusica` é o que a música
/// ocupa na faixa direita: o letreiro (`MedidasDoLetreiro.naFaixa`) ou as barrinhas.
public func larguraFechada(
    comAviso: Bool, comCota: Bool, comSelo: Bool = false, comMusica: Bool = false, comUso: Bool = false,
    direitaDaMusica: CGFloat = MedidasDoLetreiro.barrinhasNaFaixa, caracteresDoTitulo: Int, notch: CGFloat
) -> CGFloat {
    let base = larguraFechada(comAviso: comAviso, comCota: comCota, comSelo: comSelo, comMusica: comMusica, comUso: comUso)
    guard caracteresDoTitulo > 0 || comMusica || comUso else { return base }
    let texto = CGFloat(caracteresDoTitulo) * MedidasDoTitulo.porCaractere
    let direita = MedidasDoTitulo.direitaBase + (comAviso ? MedidasDoTitulo.direitaDoAviso : 0)
        + (comCota ? MedidasDoTitulo.direitaDaCota : 0)
        + (comSelo ? MedidasDoTitulo.direitaDoSelo : 0)
        + (comMusica ? direitaDaMusica : 0)
        + (comUso ? MedidasDoUsoNaPilula.naFaixa : 0)
    let bruta = notch > 0
        ? 2 * (notch / 2 + MedidasDoTitulo.folgaDoNotch + texto + direita)
        : MedidasDoTitulo.inicioSemNotch + texto + direita
    return min(max(base, bruta.rounded(.up)), MedidasDaIlha.larguraFechadaMaxima)
}

/// Onde o título começa, da borda esquerda da pílula: 46 sem notch; logo à direita do notch com ele.
public func inicioDoTituloFechado(largura: CGFloat, notch: CGFloat) -> CGFloat {
    notch > 0 ? largura / 2 + notch / 2 + MedidasDoTitulo.folgaDoNotch : MedidasDoTitulo.inicioSemNotch
}
