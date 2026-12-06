import Foundation

public enum CIDoPR: Sendable, Equatable { case passou, falhou, pendente, nenhum }

public enum SituacaoDoPR: Sendable, Equatable { case aberto(CIDoPR), integrado }

/// Situação dos PRs do operador numa leitura. Chave = `id` do nó GraphQL.
public struct RetratoDosPRs: Sendable, Equatable {
    public var situacoes: [String: SituacaoDoPR]

    public init(_ situacoes: [String: SituacaoDoPR]) { self.situacoes = situacoes }
}

public enum EventoDePR: Sendable, Equatable { case ciFalhou, prIntegrado }

private struct RespostaDePRs: Decodable {
    struct Lista<No: Decodable>: Decodable { var nodes: [No?]? }
    struct Aberto: Decodable {
        struct Commits: Decodable {
            struct No: Decodable {
                struct Commit: Decodable {
                    struct Rollup: Decodable { var state: String? }
                    var statusCheckRollup: Rollup?
                }
                var commit: Commit?
            }
            var nodes: [No?]?
        }
        var id: String?
        var commits: Commits?
    }
    struct Integrado: Decodable { var id: String? }
    struct Viewer: Decodable {
        var abertos: Lista<Aberto>?
        var integrados: Lista<Integrado>?
    }
    struct Dados: Decodable { var viewer: Viewer? }
    var data: Dados?
}

private func ci(doEstado estado: String?) -> CIDoPR {
    switch estado {
    case "SUCCESS": .passou
    case "FAILURE", "ERROR": .falhou
    case "PENDING", "EXPECTED": .pendente
    default: .nenhum
    }
}

/// `nil` se o JSON não for válido ou não trouxer `data.viewer`. PR sem `id` é ignorado; integrado vence se o id
/// vier nas duas listas.
public func retratoDosPRs(deJSON dados: Data) -> RetratoDosPRs? {
    guard let resposta = try? JSONDecoder().decode(RespostaDePRs.self, from: dados),
          let viewer = resposta.data?.viewer else { return nil }
    var situacoes: [String: SituacaoDoPR] = [:]
    for pr in (viewer.abertos?.nodes ?? []).compactMap({ $0 }) {
        guard let id = pr.id else { continue }
        let estado = pr.commits?.nodes?.compactMap { $0 }.first?.commit?.statusCheckRollup?.state
        situacoes[id] = .aberto(ci(doEstado: estado))
    }
    for pr in (viewer.integrados?.nodes ?? []).compactMap({ $0 }) {
        guard let id = pr.id else { continue }
        situacoes[id] = .integrado
    }
    return RetratoDosPRs(situacoes)
}

/// Compara cada leitura com a anterior. A primeira leitura (ou a seguinte a `esquecer`) não dispara nada.
public struct VigiaDePRs: Sendable {
    private var anterior: RetratoDosPRs?

    public init() {}

    public mutating func ver(_ agora: RetratoDosPRs) -> [EventoDePR] {
        defer { anterior = agora }
        guard let anterior else { return [] }
        var eventos: [EventoDePR] = []
        let falhou = agora.situacoes.contains { id, situacao in
            guard case .aberto(.falhou) = situacao, case .aberto(let antes)? = anterior.situacoes[id] else { return false }
            return antes != .falhou
        }
        if falhou { eventos.append(.ciFalhou) }
        let integrou = agora.situacoes.contains { id, situacao in
            guard situacao == .integrado, case .aberto? = anterior.situacoes[id] else { return false }
            return true
        }
        if integrou { eventos.append(.prIntegrado) }
        return eventos
    }

    public mutating func esquecer() { anterior = nil }
}

/// Uma consulta GraphQL por ciclo, pelo `gh`. `nil` = não deu para ler (sem `gh`, falha ou JSON ruim).
public actor LeitorDePRs {
    private let rodador: (any RodadorDeGh)?

    static let consulta = """
        query { viewer {
          abertos: pullRequests(states: OPEN, first: 30, orderBy: {field: UPDATED_AT, direction: DESC}) {
            nodes { id commits(last: 1) { nodes { commit { statusCheckRollup { state } } } } } }
          integrados: pullRequests(states: MERGED, first: 10, orderBy: {field: UPDATED_AT, direction: DESC}) {
            nodes { id } }
        } }
        """

    public init(rodador: (any RodadorDeGh)?) { self.rodador = rodador }

    public func ler() async -> RetratoDosPRs? {
        guard let rodador,
              let saida = await rodador.rodar(["api", "graphql", "-f", "query=\(Self.consulta)"]),
              saida.status == 0 else { return nil }
        return retratoDosPRs(deJSON: saida.stdout)
    }
}
