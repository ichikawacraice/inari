import Foundation

/// Filho do grupo de sugestões na árvore de Acessibilidade do app do Claude.
public struct NoDoApp: Sendable, Equatable {
    public var papel: String
    public var titulo: String

    public init(papel: String, titulo: String) {
        self.papel = papel
        self.titulo = titulo
    }
}

/// Botão do cartão nativo "tarefa sugerida" que o Inari sabe apertar.
public enum BotaoDoApp: Sendable, Equatable {
    case criarSessao, fazerAqui, descartar

    public init?(_ acao: Acao) {
        switch acao {
        case .criarSessao: self = .criarSessao
        case .fazerAqui: self = .fazerAqui
        case .descartarSugestao: self = .descartar
        default: return nil
        }
    }
}

/// Título do grupo de Acessibilidade que reúne os cartões (`1 tarefa sugerida`, `N tarefas sugeridas`).
public let tituloDoGrupoDeSugestoes = #"^\d+ tarefas? sugeridas?$"#

/// Índice do botão do cartão de `titulo` entre os `filhos` do grupo; `nil` se não há exatamente um alvo
/// (cartão resolvido, ausente ou com título repetido).
public func localizarBotao(_ botao: BotaoDoApp, titulo: String, em filhos: [NoDoApp]) -> Int? {
    let rotulo = switch botao {
    case .criarSessao: "Criar sessão"
    case .fazerAqui: "Fazer aqui"
    case .descartar: "Descartar sugestão \(titulo)"
    }
    var dentro = false
    var alvos: [Int] = []
    for (i, no) in filhos.enumerated() {
        if no.papel == "AXPopUpButton", no.titulo != "Opções" {
            dentro = no.titulo == titulo
        } else if dentro, no.papel == "AXButton", no.titulo == rotulo {
            alvos.append(i)
        }
    }
    return alvos.count == 1 ? alvos[0] : nil
}
