import Foundation
import Testing
@testable import InariNucleo

@Suite struct AutenticacaoDoCodexTests {
    static func jwt(_ payload: String) -> String {
        let b64 = Data(payload.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return "x.\(b64).y"
    }

    static let tokenDeAcesso = jwt(#"{"exp":1797194213,"client_id":"app_x"}"#)
    static let tokenDeIdentidade = jwt(#"{"email":"a@b.co"}"#)

    static func auth(conta: String = "0b8f2c1e-1111-2222-3333-444455556666", acesso: String = tokenDeAcesso, extra: String = "") -> Data {
        Data(#"{"auth_mode":"chatgpt","OPENAI_API_KEY":null,\#(extra)"tokens":{"id_token":"\#(tokenDeIdentidade)","access_token":"\#(acesso)","refresh_token":"rt-antigo","account_id":"\#(conta)"},"last_refresh":"2026-12-03T20:36:52.948705Z"}"#.utf8)
    }

    @Test func leOLogin() throws {
        let login = try #require(lerLoginDoCodex(Self.auth()))
        #expect(login.conta == "0b8f2c1e-1111-2222-3333-444455556666")
        #expect(login.accessToken == Self.tokenDeAcesso)
        #expect(login.refreshToken == "rt-antigo")
        #expect(login.expiraEm == Date(timeIntervalSince1970: 1797194213))
        #expect(login.email == "a@b.co")
    }

    @Test func recusaAccountIdInseguro() {
        #expect(lerLoginDoCodex(Self.auth(conta: "../x")) == nil)
        #expect(lerLoginDoCodex(Self.auth(conta: "a/b")) == nil)
        #expect(lerLoginDoCodex(Self.auth(conta: String(repeating: "a", count: 65))) == nil)
    }

    @Test func recusaSemAccessToken() {
        #expect(lerLoginDoCodex(Self.auth(acesso: "")) == nil)
        #expect(lerLoginDoCodex(Data(#"{"auth_mode":"chatgpt"}"#.utf8)) == nil)
        #expect(lerLoginDoCodex(Data("[1]".utf8)) == nil)
        #expect(lerLoginDoCodex(Data("lixo".utf8)) == nil)
    }

    @Test func descriptionNaoMostraOToken() throws {
        let login = try #require(lerLoginDoCodex(Self.auth()))
        for texto in [String(describing: login), String(reflecting: login)] {
            #expect(!texto.contains(Self.tokenDeAcesso))
            #expect(!texto.contains("rt-antigo"))
            #expect(texto == "LoginDoCodex(conta: 0b8f2c1e-1111-2222-3333-444455556666)")
        }
    }

    static let cinco = #"{"used_percent":0,"limit_window_seconds":18000,"reset_after_seconds":18000,"reset_at":1796435347}"#
    static let semana = #"{"used_percent":16,"limit_window_seconds":604800,"reset_after_seconds":517512,"reset_at":1796934859}"#

    static func corpo(primaria: String, secundaria: String) -> Data {
        Data(#"{"plan_type":"plus","rate_limit":{"allowed":true,"limit_reached":false,"primary_window":\#(primaria),"secondary_window":\#(secundaria)},"credits":{"has_credits":false}}"#.utf8)
    }

    @Test func cotaPeloTamanhoDaJanela() throws {
        let normal = try #require(cotaDoCodex(Self.corpo(primaria: Self.cinco, secundaria: Self.semana)))
        #expect(normal.semana.uso == 16)
        #expect(normal.semana.renovaEm == Date(timeIntervalSince1970: 1796934859))
        #expect(normal.cincoHoras?.uso == 0)
        let invertida = try #require(cotaDoCodex(Self.corpo(primaria: Self.semana, secundaria: Self.cinco)))
        #expect(invertida.semana.uso == 16)
        #expect(invertida.cincoHoras?.uso == 0)
    }

    @Test func semSemanaOuComUsoTortoDevolveNil() throws {
        #expect(cotaDoCodex(Self.corpo(primaria: Self.cinco, secundaria: "null")) == nil)
        #expect(cotaDoCodex(Self.corpo(primaria: Self.cinco, secundaria: Self.cinco)) == nil)
        let torta = Self.semana.replacingOccurrences(of: #""used_percent":16"#, with: #""used_percent":"x""#)
        #expect(cotaDoCodex(Self.corpo(primaria: Self.cinco, secundaria: torta)) == nil)
        let cincoTorta = Self.cinco.replacingOccurrences(of: #""used_percent":0"#, with: #""used_percent":"x""#)
        #expect(cotaDoCodex(Self.corpo(primaria: cincoTorta, secundaria: Self.semana)) == nil)
        #expect(cotaDoCodex(Data("lixo".utf8)) == nil)
    }

    @Test func cincoHorasAusenteFicaNil() throws {
        let c = try #require(cotaDoCodex(Self.corpo(primaria: "null", secundaria: Self.semana)))
        #expect(c.cincoHoras == nil)
        #expect(c.semana.uso == 16)
    }

    @Test func resetAtDecimalEAceito() throws {
        let decimal = Self.semana.replacingOccurrences(of: "1796934859", with: "1796934859.5")
        let c = try #require(cotaDoCodex(Self.corpo(primaria: Self.cinco, secundaria: decimal)))
        #expect(c.semana.renovaEm == Date(timeIntervalSince1970: 1796934859.5))
    }

    @Test func renovacaoTrocaSoOsTokens() throws {
        let original = Self.auth(extra: #""foo":1,"#)
        let resposta = Data(#"{"access_token":"novo-a","refresh_token":"novo-r","id_token":"novo-i","token_type":"Bearer"}"#.utf8)
        let agora = Date(timeIntervalSince1970: 1796000000.25)
        let saida = try #require(aplicarRenovacao(original, resposta: resposta, agora: agora))
        let json = try JSONOrdenado.ler(String(decoding: saida, as: UTF8.self))
        let tokens = try #require(json["tokens"])
        #expect(tokens["access_token"]?.comoTexto == "novo-a")
        #expect(tokens["refresh_token"]?.comoTexto == "novo-r")
        #expect(tokens["id_token"]?.comoTexto == "novo-i")
        #expect(tokens["account_id"]?.comoTexto == "0b8f2c1e-1111-2222-3333-444455556666")
        #expect(json["foo"]?.comoNumero == 1)
        #expect(json["auth_mode"]?.comoTexto == "chatgpt")
        #expect(json["last_refresh"]?.comoTexto == "2026-11-30T00:53:20.250Z")
    }

    @Test func renovacaoSemIdTokenMantemOAntigo() throws {
        let resposta = Data(#"{"access_token":"novo-a","refresh_token":"novo-r"}"#.utf8)
        let saida = try #require(aplicarRenovacao(Self.auth(), resposta: resposta, agora: Date()))
        let json = try JSONOrdenado.ler(String(decoding: saida, as: UTF8.self))
        #expect(json["tokens"]?["id_token"]?.comoTexto == Self.tokenDeIdentidade)
    }

    @Test func renovacaoIncompletaOuTortaDevolveNil() {
        let agora = Date()
        #expect(aplicarRenovacao(Self.auth(), resposta: Data(#"{"access_token":"a"}"#.utf8), agora: agora) == nil)
        #expect(aplicarRenovacao(Self.auth(), resposta: Data(#"{"access_token":"a","refresh_token":""}"#.utf8), agora: agora) == nil)
        #expect(aplicarRenovacao(Self.auth(), resposta: Data("nao e json".utf8), agora: agora) == nil)
        #expect(aplicarRenovacao(Data("lixo".utf8), resposta: Data(#"{"access_token":"a","refresh_token":"b"}"#.utf8), agora: agora) == nil)
        #expect(aplicarRenovacao(Data(#"{"a":1}"#.utf8), resposta: Data(#"{"access_token":"a","refresh_token":"b"}"#.utf8), agora: agora) == nil)
    }

    @Test func enderecosFixos() {
        #expect(EnderecosDoCodex.uso.absoluteString == "https://chatgpt.com/backend-api/wham/usage")
        #expect(EnderecosDoCodex.token.absoluteString == "https://auth.openai.com/oauth/token")
    }
}
