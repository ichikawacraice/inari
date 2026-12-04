import Foundation

/// Depois de qualquer mudança no que está sob o cursor, cliques são ignorados por este tempo,
/// para o segundo clique de um clique duplo não cair no cartão que subiu ou trocou.
public let travaDeClique: TimeInterval = 0.5

/// Verdadeiro quando o clique pode virar decisão.
public func aceitaClique(agora: Date, ultimaMudanca: Date?) -> Bool {
    guard let ultimaMudanca else { return true }
    return agora.timeIntervalSince(ultimaMudanca) >= travaDeClique
}

/// Decisão que o botão entrega ao coordenador; `nil` quando o botão não decide nada.
public func decisao(para acao: Acao, em p: Pendencia, escolhas: [String: [String]] = [:]) -> Decisao? {
    switch acao {
    case .permitir: .permitir
    case .negar: .negar(mensagem: "Negado pelo operador no Inari")
    case .responder: .responder(respostas: respostas(de: escolhas))
    // Quem espera resposta é solto e o aviso nativo assume; aviso (sessão parada) fica na caixa.
    case .abrirNoClaude: p.expiraEm != nil ? .semDecisao : nil
    case .dispensar: .semDecisao
    }
}

/// O que o cartão mostra no lugar dos botões depois do clique.
public struct Desfecho: Sendable, Equatable {
    public var rotulo: String

    public init(_ acao: Acao) {
        rotulo = switch acao {
        case .permitir: "Permitido"
        case .negar: "Negado"
        case .responder: "Respondido"
        case .abrirNoClaude: "Aberto no Claude"
        case .dispensar: "Dispensado"
        }
    }
}

/// Lista que o painel desenha: as pendências do coordenador mais os cartões recém-decididos,
/// que ficam no lugar por `permanencia` antes de sair. Guarda a hora da última mudança para a trava.
public struct Caixa: Sendable {
    public struct Item: Identifiable, Sendable, Equatable {
        public var pendencia: Pendencia
        /// Preenchido quando o operador já decidiu: o cartão fica sem botões.
        public var desfecho: Desfecho?
        public var id: UUID { pendencia.id }
    }

    public static let permanencia: TimeInterval = 1

    public private(set) var itens: [Item] = []
    public private(set) var ultimaMudanca: Date?
    private var lista: [Pendencia] = []
    private var decididos: [UUID: (desfecho: Desfecho, em: Date)] = [:]

    public init() {}

    /// Nova lista do coordenador.
    public mutating func receber(_ lista: [Pendencia], agora: Date) {
        self.lista = lista
        recompor(agora: agora)
    }

    /// O operador decidiu o cartão `id`. Id fora da caixa ou já decidido: nada.
    public mutating func decidido(_ id: UUID, _ desfecho: Desfecho, agora: Date) {
        guard decididos[id] == nil, itens.contains(where: { $0.id == id }) else { return }
        decididos[id] = (desfecho, agora)
        recompor(agora: agora)
    }

    /// Tira os decididos há `permanencia` ou mais.
    public mutating func limpar(agora: Date) {
        decididos = decididos.filter { agora.timeIntervalSince($0.value.em) < Self.permanencia }
        recompor(agora: agora)
    }

    public func aceitaClique(agora: Date) -> Bool {
        InariNucleo.aceitaClique(agora: agora, ultimaMudanca: ultimaMudanca)
    }

    private mutating func recompor(agora: Date) {
        let atuais = Dictionary(lista.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var novos: [Item] = []
        for item in itens {
            if let d = decididos[item.id] {
                novos.append(Item(pendencia: atuais[item.id] ?? item.pendencia, desfecho: d.desfecho))
            } else if let p = atuais[item.id] {
                novos.append(Item(pendencia: p, desfecho: nil))
            }
        }
        let presentes = Set(novos.map(\.id))
        for p in lista where !presentes.contains(p.id) {
            novos.append(Item(pendencia: p, desfecho: decididos[p.id]?.desfecho))
        }
        let visiveis = Set(novos.map(\.id))
        decididos = decididos.filter { visiveis.contains($0.key) }
        if novos != itens {
            itens = novos
            ultimaMudanca = agora
        }
    }
}

/// Qual cartão o balão mostra. Pedido aberto (permissão, pergunta) nunca é trocado por outro:
/// os que chegam viram "+N no painel".
public struct EstadoDoBalao: Sendable {
    public enum Efeito: Sendable, Equatable {
        case nada
        case esconder
        /// Mostrar (ou redesenhar) `pendencia`; `outras` = quantas mais estão no painel.
        case mostrar(Pendencia, outras: Int)
    }

    public private(set) var mostrado: UUID?
    public private(set) var ultimaMudanca: Date?
    private var outras = 0
    private var conhecidas: Set<UUID>

    public init(conhecidas: Set<UUID> = []) {
        self.conhecidas = conhecidas
    }

    /// O balão saiu da tela (tempo, clique no ícone, decisão).
    public mutating func esconder() {
        mostrado = nil
        outras = 0
    }

    public mutating func reagir(a lista: [Pendencia], painelVisivel: Bool, agora: Date) -> Efeito {
        let nova = lista.last { !conhecidas.contains($0.id) }
        conhecidas = Set(lista.map(\.id))
        let atual = mostrado.flatMap { id in lista.first { $0.id == id } }
        let alvo: Pendencia?
        if let atual, atual.tipo == .permissao || atual.tipo == .pergunta {
            alvo = atual
        } else if let nova, !painelVisivel {
            alvo = nova
        } else {
            alvo = atual
        }
        guard let alvo else {
            if mostrado == nil { return .nada }
            esconder()
            return .esconder
        }
        let n = max(lista.count - 1, 0)
        if alvo.id == mostrado, n == outras { return .nada }
        mostrado = alvo.id
        outras = n
        ultimaMudanca = agora
        return .mostrar(alvo, outras: n)
    }
}

/// Lembra os avisos já vistos para saber quando chega um novo.
public struct ChegadaDeAvisos: Sendable {
    private var conhecidos: Set<UUID>

    public init(conhecidos: Set<UUID> = []) {
        self.conhecidos = conhecidos
    }

    /// Verdadeiro quando `lista` tem id que nunca foi visto. Atualiza os conhecidos.
    public mutating func chegou(_ lista: [UUID]) -> Bool {
        let novos = Set(lista).subtracting(conhecidos)
        conhecidos.formUnion(novos)
        return !novos.isEmpty
    }
}
