import Foundation

/// Para onde ela olha: imagem `olhar-*.png` em `kit/modelo/` (INA-F38).
public enum Olhar: String, Sendable, CaseIterable {
    case cima, cimaDireita = "cima-direita", direita, baixoDireita = "baixo-direita", baixo
    case baixoEsquerda = "baixo-esquerda", esquerda, cimaEsquerda = "cima-esquerda", centro

    public var arquivo: String { "olhar-\(rawValue).png" }
}

/// Em que posição do corpo ela aparece: imagem `vista-*.png` em `kit/modelo/`.
public enum Vista: String, Sendable, CaseIterable {
    case frente, tresQuartosEsq = "tres-quartos-esq", perfilEsq = "perfil-esq"
    case tresQuartosDir = "tres-quartos-dir", perfilDir = "perfil-dir", costas

    public var arquivo: String { "vista-\(rawValue).png" }
}

/// Efeito solto que aparece ao lado dela: PNG em `kit/acessorios/`.
public enum Efeito: String, Sendable, CaseIterable {
    case lampada, coracao, estrelinhas, confete
    case interrogacao = "ponto-de-interrogacao", exclamacao = "ponto-de-exclamacao"
    case nuvem = "nuvem-de-pensamento", sono = "tres-z-de-sono"
    case notas = "notas-musicais", cafe = "xicara-de-cafe", neve = "flocos-de-neve", borboleta
    case arcoIris = "arco-iris", brilho = "brilho-de-ideia"

    public var arquivo: String { "\(rawValue).png" }
}

/// Um passo do roteiro.
public enum Batida: Equatable, Sendable {
    /// Sequência do kit (espera terminar).
    case pose(Reacao)
    /// Troca a imagem pelo olhar e segura.
    case olhar(Olhar, segundos: TimeInterval)
    /// Vira e anda `passo` × largura (negativo = esquerda).
    case vista(Vista, segundos: TimeInterval, passo: Double)
    case pausa(TimeInterval)
    /// Não bloqueia.
    case efeito(Efeito)
    /// Acessório da cena (temporário); não bloqueia.
    case vestir(Acessorio)
    /// Tira o acessório da cena; não bloqueia.
    case tirar
    /// Aplica o look pendente; não bloqueia.
    case vestirDoDia
}

public enum Raridade: Sendable { case comum, rara, epica }

/// Situação que um roteiro exige para poder ser sorteado.
public enum Condicao: Sendable, Hashable {
    /// Look do dia com acessório.
    case comAcessorio
    /// Nenhum acessório visível.
    case semAcessorioNaCabeca
    /// Acessório visível que não é fone (de ouvido ou de gatinho).
    case semFone
    /// Acessório visível é fone (de ouvido ou de gatinho).
    case deFone
    /// Hora >= 22 ou < 6.
    case noite
    /// Hora >= 6 e < 11.
    case manha
    /// Acessório visível de frio: gorro, gorro de Natal ou cachecol.
    case deFrio
    /// Sem acessório, ou com um que tem arte em todas as vistas.
    case todasAsVistas
    case trocaPendente
}

public struct Roteiro: Sendable, Equatable {
    public let id: String
    public let batidas: [Batida]
    public let peso: Int
    public let raridade: Raridade
    public let cooldown: TimeInterval
    public let requer: Set<Condicao>

    init(
        _ id: String, _ batidas: [Batida], peso: Int, _ raridade: Raridade = .comum,
        cooldown: TimeInterval = 0, requer: Set<Condicao> = []
    ) {
        self.id = id
        self.batidas = batidas
        self.peso = peso
        self.raridade = raridade
        self.cooldown = cooldown
        self.requer = requer
    }
}

public enum CatalogoDeRoteiros {
    public static let todos: [Roteiro] = [
        Roteiro("piscadinha", [.pose(.piscada)], peso: 6),
        Roteiro("inclinar", [.pose(.inclinarCabeca)], peso: 2),
        Roteiro("espiadinha", [.olhar(.esquerda, segundos: 1.2), .olhar(.direita, segundos: 1.0)], peso: 3, cooldown: 60),
        Roteiro("nuvens", [.olhar(.cima, segundos: 1.4)], peso: 2, cooldown: 60),
        Roteiro("de-canto", [.olhar(.baixoDireita, segundos: 1.0), .olhar(.cimaEsquerda, segundos: 0.8)], peso: 1, cooldown: 120),
        Roteiro(
            "olhar-em-volta",
            [
                .olhar(.esquerda, segundos: 0.9), .olhar(.baixoEsquerda, segundos: 0.7),
                .olhar(.direita, segundos: 0.9), .olhar(.baixo, segundos: 0.6),
            ],
            peso: 3, cooldown: 90),
        Roteiro(
            "passinho-dir",
            [
                .vista(.tresQuartosDir, segundos: 0.9, passo: 0.18), .olhar(.baixoDireita, segundos: 1.2),
                .olhar(.esquerda, segundos: 0.8), .vista(.tresQuartosEsq, segundos: 0.8, passo: 0),
            ],
            peso: 2, cooldown: 180),
        Roteiro(
            "passinho-esq",
            [
                .vista(.tresQuartosEsq, segundos: 0.9, passo: -0.18), .olhar(.baixoEsquerda, segundos: 1.2),
                .olhar(.direita, segundos: 0.8), .vista(.tresQuartosDir, segundos: 0.8, passo: 0),
            ],
            peso: 2, cooldown: 180),
        Roteiro(
            "pensativa", [.efeito(.nuvem), .olhar(.cimaEsquerda, segundos: 1.4), .pose(.piscada)],
            peso: 1, cooldown: 600),
        Roteiro("bocejo", [.pose(.bocejo)], peso: 1, cooldown: 300),
        Roteiro("coceira", [.pose(.cocarOrelha)], peso: 2, cooldown: 180),
        Roteiro("farejar", [.pose(.farejar)], peso: 1, cooldown: 180),
        Roteiro("espiar", [.pose(.espiar)], peso: 1, cooldown: 180),
        Roteiro("notinha", [.pose(.lendoNotinha)], peso: 1, cooldown: 300),
        Roteiro("digitar", [.pose(.digitarSozinha)], peso: 1, cooldown: 600),
        Roteiro("soneca", [.efeito(.sono), .pose(.bocejo)], peso: 3, cooldown: 300, requer: [.noite]),
        Roteiro(
            "troca-do-dia",
            [.vestirDoDia, .pose(.trocarAcessorio), .efeito(.coracao), .pose(.piscada)],
            peso: 1, requer: [.trocaPendente]),
        Roteiro(
            "ideia", [.olhar(.cimaDireita, segundos: 0.8), .efeito(.lampada), .pausa(1.6), .pose(.piscada)],
            peso: 2, .rara, cooldown: 900),
        Roteiro("pensando", [.pose(.pensar)], peso: 1, .rara, cooldown: 900),
        Roteiro(
            "curiosa",
            [.olhar(.cimaEsquerda, segundos: 1.0), .efeito(.interrogacao), .pausa(1.2), .pose(.inclinarCabeca)],
            peso: 2, .rara, cooldown: 600),
        Roteiro("ue", [.efeito(.exclamacao), .pose(.surpresa)], peso: 1, .rara, cooldown: 900),
        Roteiro(
            "passeio",
            [.vista(.tresQuartosDir, segundos: 1.4, passo: 0.15), .vista(.tresQuartosEsq, segundos: 1.4, passo: -0.15)],
            peso: 2, .rara, cooldown: 600),
        Roteiro(
            "musica", [.vestir(.fone), .efeito(.notas), .pose(.ouvirMusica), .tirar],
            peso: 2, .rara, cooldown: 1200, requer: [.semAcessorioNaCabeca]),
        Roteiro("musica-de-fone", [.efeito(.notas), .pose(.dancinha)], peso: 2, .rara, cooldown: 1200, requer: [.deFone]),
        Roteiro(
            "vaidosa", [.pose(.admirar), .efeito(.coracao), .pose(.piscada)],
            peso: 2, .rara, cooldown: 1200, requer: [.comAcessorio]),
        Roteiro(
            "voltinha",
            [
                .vista(.tresQuartosEsq, segundos: 0.5, passo: 0), .vista(.perfilEsq, segundos: 0.6, passo: -0.1),
                .vista(.costas, segundos: 0.9, passo: 0), .vista(.perfilDir, segundos: 0.6, passo: 0.1),
                .vista(.tresQuartosDir, segundos: 0.5, passo: 0), .efeito(.estrelinhas),
            ],
            peso: 1, .epica, cooldown: 3600, requer: [.todasAsVistas]),
        Roteiro("festa", [.efeito(.confete), .pose(.comemoracao)], peso: 1, .epica, cooldown: 3600),
        Roteiro(
            "rainha", [.vestir(.coroa), .efeito(.estrelinhas), .pose(.piscada), .pausa(3), .tirar],
            peso: 1, .epica, cooldown: 3600, requer: [.semAcessorioNaCabeca]),
        Roteiro("espreguicar", [.pose(.espreguicar)], peso: 1, cooldown: 600),
        Roteiro(
            "cafezinho", [.efeito(.cafe), .olhar(.baixoDireita, segundos: 1.2), .pose(.piscada)],
            peso: 2, cooldown: 1800, requer: [.manha]),
        Roteiro("alegria", [.pose(.pulinho)], peso: 1, .rara, cooldown: 900),
        Roteiro("abraco", [.pose(.abracarCoracao)], peso: 1, .rara, cooldown: 1200),
        Roteiro("dancinha", [.efeito(.notas), .pose(.dancinha)], peso: 1, .rara, cooldown: 1200, requer: [.semFone]),
        Roteiro(
            "borboleta", [.efeito(.borboleta), .olhar(.cimaEsquerda, segundos: 1.4), .pose(.surpresa)],
            peso: 1, .rara, cooldown: 1200),
        Roteiro(
            "neve", [.olhar(.cima, segundos: 1.2), .efeito(.neve), .pose(.piscada)],
            peso: 2, .rara, cooldown: 900, requer: [.deFrio]),
        Roteiro(
            "plim", [.olhar(.cima, segundos: 0.6), .efeito(.brilho), .pose(.pulinho)],
            peso: 1, .rara, cooldown: 1200),
        Roteiro(
            "arco-iris", [.olhar(.cima, segundos: 1.0), .efeito(.arcoIris), .pausa(1.2), .pose(.pulinho)],
            peso: 1, .epica, cooldown: 3600),
    ]
}
