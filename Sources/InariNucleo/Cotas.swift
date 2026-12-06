import Foundation

public struct Janela: Sendable, Equatable, Codable {
    /// De 0 a 100: o que vem de fora é limitado a esse intervalo (não finito vira 0).
    public var uso: Double
    public var renovaEm: Date?

    public init(uso: Double, renovaEm: Date? = nil) {
        self.uso = uso.isFinite ? min(max(uso, 0), 100) : 0
        self.renovaEm = renovaEm
    }

    private enum CodingKeys: String, CodingKey {
        case uso, renovaEm
    }

    public init(from decoder: Decoder) throws {
        let recipiente = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            uso: try recipiente.decode(Double.self, forKey: .uso),
            renovaEm: try recipiente.decodeIfPresent(Date.self, forKey: .renovaEm))
    }
}

public enum ErroDeCota: String, Sendable, Codable {
    case venceu, limite, rede, formato

    /// Passa sozinho na próxima leitura: o último uso bom continua valendo na tela.
    public static func passageiro(_ erro: ErroDeCota) -> Bool {
        erro == .limite || erro == .rede
    }
}

/// A cota de uma conta. O erro não apaga o último uso bom: `cincoHoras`, `semana` e `lidaEm` ficam da última leitura certa.
/// `tentarDepois` só existe na memória (não vai ao cache).
public struct Cota: Sendable, Equatable, Codable {
    /// `nil` = plano sem janela de 5 h.
    public var cincoHoras: Janela?
    public var semana: Janela?
    public var lidaEm: Date?
    public var erro: ErroDeCota?
    public var email: String?
    public var tentarDepois: Date?

    public init(
        cincoHoras: Janela? = nil, semana: Janela? = nil, lidaEm: Date? = nil,
        erro: ErroDeCota? = nil, email: String? = nil, tentarDepois: Date? = nil
    ) {
        self.cincoHoras = cincoHoras
        self.semana = semana
        self.lidaEm = lidaEm
        self.erro = erro
        self.email = email
        self.tentarDepois = tentarDepois
    }

    private enum CodingKeys: String, CodingKey {
        case cincoHoras, semana, lidaEm, erro, email
    }
}

/// Um e-mail plausível: até 254 caracteres, um `@`, sem espaço nem caractere de controle.
func emailValido(_ valor: Any?) -> String? {
    guard let texto = valor as? String, texto.count <= 254 else { return nil }
    let partes = texto.split(separator: "@", omittingEmptySubsequences: false)
    guard partes.count == 2, !partes[0].isEmpty, !partes[1].isEmpty else { return nil }
    let proibido = texto.unicodeScalars.contains { $0.properties.isWhitespace || $0.properties.generalCategory == .control }
    return proibido ? nil : texto
}

private func numeroFinito(_ valor: Any?) -> Double? {
    guard let n = valor as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID(), n.doubleValue.isFinite else { return nil }
    return n.doubleValue
}

private func horario(_ valor: Any?) -> Date? {
    guard let texto = valor as? String else { return nil }
    let com = ISO8601DateFormatter()
    com.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let data = com.date(from: texto) { return data }
    let sem = ISO8601DateFormatter()
    sem.formatOptions = [.withInternetDateTime]
    return sem.date(from: texto)
}

/// O corpo de `/api/oauth/usage` → as janelas, ou `nil` se `seven_day.utilization` não é número.
/// `five_hour` nulo, ausente ou com `utilization` nulo = plano sem janela de 5 h; `utilization` não numérico (inclusive texto) = formato.
public func cotaDoCorpo(_ corpo: Data, lidaEm: Date) -> (cincoHoras: Janela?, semana: Janela)? {
    guard let raiz = (try? JSONSerialization.jsonObject(with: corpo)) as? [String: Any],
          let s = raiz["seven_day"] as? [String: Any],
          let usoSemana = numeroFinito(s["utilization"])
    else { return nil }
    var cinco: Janela?
    switch raiz["five_hour"] {
    case nil, is NSNull:
        break
    case let f as [String: Any]:
        if f["utilization"] is NSNull { break }
        guard let uso = numeroFinito(f["utilization"]) else { return nil }
        cinco = Janela(uso: uso, renovaEm: horario(f["resets_at"]))
    default:
        return nil
    }
    return (cinco, Janela(uso: usoSemana, renovaEm: horario(s["resets_at"])))
}
