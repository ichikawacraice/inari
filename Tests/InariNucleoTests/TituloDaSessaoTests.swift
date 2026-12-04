import Foundation
import Testing
@testable import InariNucleo

@Suite struct TituloDaSessaoTests {
    private let raiz: URL = FileManager.default.temporaryDirectory
        .appendingPathComponent("titulo-da-sessao-\(UUID().uuidString)")

    private func gravar(_ conteudo: String, conta: String = "conta", org: String = "org", id: String = "local_abc-123") {
        let pasta = raiz.appendingPathComponent(conta).appendingPathComponent(org)
        try! FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
        try! conteudo.write(to: pasta.appendingPathComponent("\(id).json"), atomically: true, encoding: .utf8)
    }

    @Test func achaOTituloDaBarraLateral() {
        gravar(#"{"sessionId":"local_abc-123","title":"INA-F9 · Ilha na tela certa","titleSetAtMs":1}"#)
        #expect(tituloDaSessao("local_abc-123", em: raiz) == "INA-F9 · Ilha na tela certa")
    }

    @Test func duasCopiasFicaComOTituloMaisNovo() {
        gravar(#"{"title":"antigo","titleSetAtMs":100}"#, conta: "a")
        gravar(#"{"title":"novo","titleSetAtMs":200}"#, conta: "b")
        gravar(#"{"title":"sem data"}"#, conta: "c")
        #expect(tituloDaSessao("local_abc-123", em: raiz) == "novo")
    }

    @Test func idInseguroOuAusenteNaoLeNada() {
        gravar(#"{"title":"x"}"#, id: "local_abc-123")
        #expect(tituloDaSessao(nil, em: raiz) == nil)
        #expect(tituloDaSessao("", em: raiz) == nil)
        #expect(tituloDaSessao("local_../conta/org/local_abc-123", em: raiz) == nil)
        #expect(tituloDaSessao("local_a/b", em: raiz) == nil)
        #expect(tituloDaSessao("local_nao-existe", em: raiz) == nil)
    }

    @Test func tituloInvalidoViraNil() {
        for (i, conteudo) in [#"{"title":"   "}"#, #"{"title":42}"#, #"{"outra":"x"}"#, "{quebrado", #"["title"]"#]
            .enumerated()
        {
            gravar(conteudo, id: "local_caso\(i)")
            #expect(tituloDaSessao("local_caso\(i)", em: raiz) == nil, "caso \(i)")
        }
    }

    @Test func tituloTemEspacosAparados() {
        gravar(#"{"title":"  Foto da rodada \n"}"#)
        #expect(tituloDaSessao("local_abc-123", em: raiz) == "Foto da rodada")
    }
}
