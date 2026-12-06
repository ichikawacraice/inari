import Foundation

/// Depois de qualquer mudança no que está sob o cursor, cliques são ignorados por este tempo,
/// para o segundo clique de um clique duplo não cair no cartão que subiu ou trocou.
public let travaDeClique: TimeInterval = 0.5

/// Verdadeiro quando o clique pode virar decisão.
public func aceitaClique(agora: Date, ultimaMudanca: Date?) -> Bool {
    guard let ultimaMudanca else { return true }
    return agora.timeIntervalSince(ultimaMudanca) >= travaDeClique
}

/// O que o agente lê quando o operador descarta a proposta de sessão no pedido de permissão.
public let mensagemDeDescarte = "O operador descartou esta sugestão de sessão no Inari; não a proponha de novo."

/// Decisão que o botão entrega ao coordenador; `nil` quando o botão não decide nada.
public func decisao(para acao: Acao, em p: Pendencia, escolhas: [String: [String]] = [:]) -> Decisao? {
    switch acao {
    case .permitir: .permitir
    case .permitirSempre:
        regraParaSempre(de: p.evento, produto: p.produto).map { .permitirSempre(regras: $0.regras) } ?? .permitir
    case .negar: .negar(mensagem: "Negado pelo operador no Inari")
    case .responder: .responder(respostas: respostas(de: escolhas))
    // Quem espera resposta é solto e o aviso nativo assume; aviso (sessão parada) fica na caixa.
    // Sessão sugerida sai da caixa: o cartão está na conversa do app, e sair é o retorno visível
    // mesmo com a sessão já na frente, quando o deep link não muda nada (INA-F22).
    case .abrirNoClaude: p.expiraEm != nil || p.tipo == .sessaoSugerida ? .semDecisao : nil
    // No pedido de permissão (INA-F20), descartar nega: nenhum cartão nasce no app.
    case .descartarSugestao where p.tipo == .permissao: .negar(mensagem: mensagemDeDescarte)
    case .dispensar, .criarSessao, .fazerAqui, .descartarSugestao: .semDecisao
    }
}

/// O que o cartão mostra no lugar dos botões depois do clique.
public struct Desfecho: Sendable, Equatable {
    public var rotulo: String

    /// Recuo quando o botão do cartão não foi achado no app.
    public static var naoAchouNoApp: Desfecho {
        Desfecho(rotulo: tr("Não achei o botão; abri a sessão", "Could not find the button; opened the session"))
    }

    /// Resposta enviada à sessão pelo campo do cartão (INA-F56).
    public static var enviado: Desfecho { Desfecho(rotulo: tr("Enviado", "Sent")) }
    /// Resposta pela ilha a caminho da sessão (INA-F56); o cartão fica segurado até o resultado.
    public static var enviando: Desfecho { Desfecho(rotulo: tr("Enviando…", "Sending…")) }

    private init(rotulo: String) {
        self.rotulo = rotulo
    }

    public init(_ acao: Acao) {
        rotulo = switch acao {
        case .permitir: tr("Permitido", "Allowed")
        case .permitirSempre: tr("Sempre permitido", "Always allowed")
        case .negar: tr("Negado", "Denied")
        case .responder: tr("Respondido", "Answered")
        case .abrirNoClaude: tr("Aberto no Claude", "Opened in Claude")
        case .dispensar: tr("Dispensado", "Dismissed")
        case .criarSessao: tr("Sessão criada", "Session created")
        case .fazerAqui: tr("Feito aqui", "Done here")
        case .descartarSugestao: tr("Descartada", "Discarded")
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

    /// Segura o cartão `id` com `desfecho` até `soltar`: fica no lugar mesmo saindo da lista e o `limpar` não o tira.
    /// Id fora da caixa ou já decidido: nada.
    public mutating func segurar(_ id: UUID, _ desfecho: Desfecho, agora: Date) {
        guard decididos[id] == nil, itens.contains(where: { $0.id == id }) else { return }
        decididos[id] = (desfecho, .distantFuture)
        recompor(agora: agora)
    }

    /// Solta o cartão segurado: com `desfecho`, ele sai `permanencia` depois; sem, volta aos botões (se ainda estiver na lista).
    public mutating func soltar(_ id: UUID, _ desfecho: Desfecho?, agora: Date) {
        guard decididos[id] != nil else { return }
        decididos[id] = desfecho.map { ($0, agora) }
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

/// Intervalo mínimo entre dois anúncios ao VoiceOver; chegadas mais próximas ficam em silêncio (INA-F89).
public let intervaloEntreAnuncios: TimeInterval = 3

/// O que o VoiceOver fala quando chega pedido: só o tipo, nunca o conteúdo (comando, pasta).
/// `nil` quando nada deve ser dito: nenhum tipo novo que peça decisão (permissão, pergunta, pedido no app),
/// modo reunião, ou último anúncio a menos de `intervaloEntreAnuncios`.
/// `esperando` conta os pedidos abertos desses três tipos; com mais de um, diz a contagem.
public func anuncioDeChegada(
    novos: [Pendencia.Tipo], esperando: Int, emReuniao: Bool, ultimoAnuncio: Date?, agora: Date
) -> String? {
    guard !emReuniao else { return nil }
    if let ultimoAnuncio, agora.timeIntervalSince(ultimoAnuncio) < intervaloEntreAnuncios { return nil }
    guard let tipo = novos.first(where: { $0 == .permissao || $0 == .pedidoNoApp || $0 == .pergunta }) else {
        return nil
    }
    if esperando > 1 {
        return tr("Inari: \(esperando) pedidos esperando", "Inari: \(esperando) requests waiting")
    }
    return tipo == .pergunta
        ? tr("Inari: pergunta do Claude", "Inari: question from Claude")
        : tr("Inari: pedido de permissão", "Inari: permission request")
}
