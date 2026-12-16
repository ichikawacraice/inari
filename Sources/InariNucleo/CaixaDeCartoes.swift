import Foundation

/// Tamanho máximo de um arquivo de entrada da caixa; maior que isso é ignorado.
public let limiteDaEntradaDaCaixa = 64 * 1024

public enum FormaDaResposta: Sendable, Equatable {
    case texto(padrao: String?)
    case opcoes([String], padrao: String?)
    case aviso
}

public struct CartaoDaCaixa: Sendable, Equatable, Identifiable {
    public let id: String
    public let origem: String
    public let titulo: String
    public let corpo: String
    public let seNaoDecidir: String?
    public let recomendacao: String?
    public let projeto: String?
    public let resposta: FormaDaResposta
    public let criadoEm: Date?
    public let expiraEm: Date?

    public init(
        id: String, origem: String, titulo: String, corpo: String, seNaoDecidir: String?, recomendacao: String?,
        projeto: String?, resposta: FormaDaResposta, criadoEm: Date?, expiraEm: Date?
    ) {
        self.id = id
        self.origem = origem
        self.titulo = titulo
        self.corpo = corpo
        self.seNaoDecidir = seNaoDecidir
        self.recomendacao = recomendacao
        self.projeto = projeto
        self.resposta = resposta
        self.criadoEm = criadoEm
        self.expiraEm = expiraEm
    }
}

/// `[A-Za-z0-9._-]`, 1 a 128 caracteres, sem começar por `.`.
public func idSeguroDaCaixa(_ id: String) -> Bool {
    guard (1...128).contains(id.utf8.count), !id.hasPrefix(".") else { return false }
    return id.utf8.allSatisfy { b in
        (b >= 0x30 && b <= 0x39) || (b >= 0x41 && b <= 0x5A) || (b >= 0x61 && b <= 0x7A)
            || b == 0x2E || b == 0x5F || b == 0x2D
    }
}

/// O que o Enter do cartão responde; `nil` quando não há resposta padrão válida.
public func respostaDaRecomendacao(_ c: CartaoDaCaixa) -> String? {
    switch c.resposta {
    case .texto(let padrao):
        // Sessão do Orca sem recomendação na mensagem: não há o que "seguir".
        if padrao == nil, c.origem == origemDoOrca, c.recomendacao == nil { return nil }
        return padrao ?? respostaPadraoDoKit
    case .opcoes(let opcoes, let padrao):
        guard let padrao, opcoes.contains(padrao) else { return nil }
        return padrao
    case .aviso: return "Ciente"  // contrato com o kit, não muda com o idioma
    }
}

public struct CaixaDeCartoes: Sendable {
    public let raiz: URL
    public var entrada: URL { raiz.appending(path: "entrada", directoryHint: .isDirectory) }
    public var saida: URL { raiz.appending(path: "saida", directoryHint: .isDirectory) }

    public init(raiz: URL) { self.raiz = raiz }

    /// Cartões válidos da pasta `entrada/`, do mais antigo ao mais novo (sem data por último). Não cria nada.
    public func ler(agora: Date) -> [CartaoDaCaixa] {
        let fm = FileManager.default
        guard let nomes = try? fm.contentsOfDirectory(atPath: entrada.path) else { return [] }
        var cartoes: [CartaoDaCaixa] = []
        for nome in nomes.sorted() where !nome.hasPrefix(".") && nome.hasSuffix(".json") {
            let id = String(nome.dropLast(".json".count))
            guard idSeguroDaCaixa(id),
                let cartao = cartaoDoArquivo(entrada.appending(path: nome, directoryHint: .notDirectory)),
                cartao.id == id
            else { continue }
            if let expira = cartao.expiraEm, expira <= agora { continue }
            if fm.fileExists(atPath: saida.appending(path: nome, directoryHint: .notDirectory).path) { continue }
            cartoes.append(cartao)
        }
        return cartoes.enumerated().sorted { a, b in
            switch (a.element.criadoEm, b.element.criadoEm) {
            case let (x?, y?): return x != y ? x < y : a.offset < b.offset
            case (_?, nil): return true
            case (nil, _?): return false
            case (nil, nil): return a.offset < b.offset
            }
        }.map(\.element)
    }

    /// Grava `saida/<id>.json` (0600) com `versao`, `id`, `resposta` e `respondidoEm`.
    public func responder(_ c: CartaoDaCaixa, com resposta: String, agora: Date) throws {
        guard idSeguroDaCaixa(c.id) else {
            throw NSError(domain: "InariCaixa", code: 1, userInfo: [NSLocalizedDescriptionKey: "id inseguro"])
        }
        let formato = ISO8601DateFormatter()
        formato.timeZone = TimeZone(identifier: "America/Sao_Paulo")
        formato.formatOptions = [.withInternetDateTime]
        let objeto: [String: Any] = [
            "versao": 1, "id": c.id, "resposta": resposta, "respondidoEm": formato.string(from: agora),
        ]
        let dados = try JSONSerialization.data(withJSONObject: objeto, options: [.sortedKeys])
        criarPastaPrivada(saida)
        try escreverAtomico(
            saida.appending(path: "\(c.id).json", directoryHint: .notDirectory),
            String(decoding: dados, as: UTF8.self))
    }

    // MARK: - Leitura de um arquivo

    private struct Entrada: Decodable {
        struct Resposta: Decodable {
            let tipo: String
            let opcoes: [String]?
            let padrao: String?
        }
        let versao: Int
        let id: String
        let origem: String?
        let titulo: String
        let corpo: String?
        let seNaoDecidir: String?
        let recomendacao: String?
        let projeto: String?
        let resposta: Resposta
        let criadoEm: String?
        let expiraEm: String?
    }

    private func cartaoDoArquivo(_ url: URL) -> CartaoDaCaixa? {
        guard let tamanho = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size]) as? Int,
            tamanho <= limiteDaEntradaDaCaixa,
            let dados = try? Data(contentsOf: url), dados.count <= limiteDaEntradaDaCaixa,
            let e = try? JSONDecoder().decode(Entrada.self, from: dados),
            e.versao == 1, e.titulo.trimmingCharacters(in: .whitespacesAndNewlines) != "",
            let forma = forma(e.resposta)
        else { return nil }
        return CartaoDaCaixa(
            id: e.id, origem: e.origem ?? "", titulo: e.titulo, corpo: e.corpo ?? "",
            seNaoDecidir: e.seNaoDecidir, recomendacao: e.recomendacao, projeto: e.projeto, resposta: forma,
            criadoEm: data(e.criadoEm), expiraEm: data(e.expiraEm))
    }

    private func forma(_ r: Entrada.Resposta) -> FormaDaResposta? {
        switch r.tipo {
        case "texto": return .texto(padrao: r.padrao)
        case "aviso": return .aviso
        case "opcoes":
            guard let opcoes = r.opcoes, !opcoes.isEmpty,
                opcoes.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
            else { return nil }
            return .opcoes(opcoes, padrao: r.padrao)
        default: return nil
        }
    }

    private func data(_ texto: String?) -> Date? {
        guard let texto else { return nil }
        let simples = ISO8601DateFormatter()
        simples.formatOptions = [.withInternetDateTime]
        let comFracao = ISO8601DateFormatter()
        comFracao.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return simples.date(from: texto) ?? comFracao.date(from: texto)
    }
}
