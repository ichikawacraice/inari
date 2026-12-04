import Foundation

// Funções puras sobre o login do Codex. Código de segredo: nenhum token
// aparece em `description`, erro, log ou `print`.

public enum EnderecosDoCodex {
    public static let uso = URL(string: "https://chatgpt.com/backend-api/wham/usage")!
    public static let token = URL(string: "https://auth.openai.com/oauth/token")!
    public static let clientId = "app_EMoamEEZ73f0CkXaXp7hrann"
}

public struct LoginDoCodex: Sendable, Equatable, CustomStringConvertible, CustomDebugStringConvertible {
    public var conta: String
    public var accessToken: String
    public var refreshToken: String?
    public var expiraEm: Date?
    public var email: String?

    public init(conta: String, accessToken: String, refreshToken: String? = nil, expiraEm: Date? = nil, email: String? = nil) {
        self.conta = conta
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.expiraEm = expiraEm
        self.email = email
    }

    public var description: String { "LoginDoCodex(conta: \(conta))" }
    public var debugDescription: String { description }
}

private func textoDe(_ dados: Data) -> String? {
    String(data: dados, encoding: .utf8)
}

private func numeroFinitoDe(_ valor: JSONOrdenado?) -> Double? {
    guard let n = valor?.comoNumero, n.isFinite else { return nil }
    return n
}

/// Payload de um JWT (base64url, sem conferir assinatura).
private func payloadDoJWT(_ jwt: String?) -> JSONOrdenado? {
    guard let jwt else { return nil }
    let partes = jwt.split(separator: ".", omittingEmptySubsequences: false)
    guard partes.count == 3 else { return nil }
    var b64 = partes[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
    while b64.count % 4 != 0 { b64 += "=" }
    guard let bytes = Data(base64Encoded: b64), let texto = textoDe(bytes),
          let json = try? JSONOrdenado.ler(texto), case .objeto = json else { return nil }
    return json
}

public func lerLoginDoCodex(_ dados: Data) -> LoginDoCodex? {
    guard let texto = textoDe(dados), let raiz = try? JSONOrdenado.ler(texto),
          case .objeto = raiz, let tokens = raiz["tokens"], case .objeto = tokens,
          let conta = tokens["account_id"]?.comoTexto,
          conta.count <= 64, LojaDeContas.idSeguro(conta),
          let acesso = tokens["access_token"]?.comoTexto, !acesso.isEmpty
    else { return nil }
    let refresh = tokens["refresh_token"]?.comoTexto
    let expira = numeroFinitoDe(payloadDoJWT(acesso)?["exp"]).map { Date(timeIntervalSince1970: $0) }
    let email = emailValido(payloadDoJWT(tokens["id_token"]?.comoTexto)?["email"]?.comoTexto)
    return LoginDoCodex(
        conta: conta,
        accessToken: acesso,
        refreshToken: (refresh?.isEmpty ?? true) ? nil : refresh,
        expiraEm: expira,
        email: email
    )
}

public func cotaDoCodex(_ corpo: Data) -> (cincoHoras: Janela?, semana: Janela)? {
    guard let texto = textoDe(corpo), let raiz = try? JSONOrdenado.ler(texto),
          let limite = raiz["rate_limit"], case .objeto = limite else { return nil }
    var cinco: Janela?
    var semana: Janela?
    for chave in ["primary_window", "secondary_window"] {
        guard let janela = limite[chave], case .objeto = janela else { continue }
        guard let segundos = numeroFinitoDe(janela["limit_window_seconds"]) else { continue }
        guard segundos == 604800 || segundos == 18000 else { continue }
        guard let uso = numeroFinitoDe(janela["used_percent"]) else { return nil }
        let renova = numeroFinitoDe(janela["reset_at"]).map { Date(timeIntervalSince1970: $0) }
        let valor = Janela(uso: uso, renovaEm: renova)
        if segundos == 604800 { semana = valor } else { cinco = valor }
    }
    guard let semana else { return nil }
    return (cinco, semana)
}

public func aplicarRenovacao(_ auth: Data, resposta: Data, agora: Date) -> Data? {
    guard let textoResposta = textoDe(resposta), let novo = try? JSONOrdenado.ler(textoResposta),
          case .objeto = novo,
          let acesso = novo["access_token"]?.comoTexto, !acesso.isEmpty,
          let refresh = novo["refresh_token"]?.comoTexto, !refresh.isEmpty,
          let textoAuth = textoDe(auth), var raiz = try? JSONOrdenado.ler(textoAuth),
          case .objeto = raiz, var tokens = raiz["tokens"], case .objeto = tokens
    else { return nil }
    tokens.definir("access_token", .texto(acesso))
    tokens.definir("refresh_token", .texto(refresh))
    if let idToken = novo["id_token"]?.comoTexto, !idToken.isEmpty {
        tokens.definir("id_token", .texto(idToken))
    }
    raiz.definir("tokens", tokens)
    let formato = ISO8601DateFormatter()
    formato.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    formato.timeZone = TimeZone(identifier: "UTC")
    raiz.definir("last_refresh", .texto(formato.string(from: agora)))
    return Data(raiz.texto(recuo: .espacos(2)).utf8)
}
