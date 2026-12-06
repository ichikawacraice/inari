import Foundation
import Testing
@testable import InariNucleo

@Suite struct AnuncioDeChegadaTests {
    private let agora = Date(timeIntervalSince1970: 1_000_000)

    private func anuncio(
        _ novos: [Pendencia.Tipo], esperando: Int = 1, emReuniao: Bool = false, ultimo: Date? = nil
    ) -> String? {
        IdiomaDoApp.$forcado.withValue(.portugues) {
            anuncioDeChegada(novos: novos, esperando: esperando, emReuniao: emReuniao, ultimoAnuncio: ultimo, agora: agora)
        }
    }

    @Test func permissaoDizSoOTipo() {
        #expect(anuncio([.permissao]) == "Inari: pedido de permissão")
    }

    @Test func perguntaDizSoOTipo() {
        #expect(anuncio([.pergunta]) == "Inari: pergunta do Claude")
    }

    @Test func pedidoNoAppUsaOTextoDePermissao() {
        #expect(anuncio([.pedidoNoApp]) == "Inari: pedido de permissão")
    }

    @Test func variosEsperandoDizAContagem() {
        #expect(anuncio([.permissao], esperando: 3) == "Inari: 3 pedidos esperando")
    }

    @Test func ingles() {
        let texto = IdiomaDoApp.$forcado.withValue(.ingles) {
            anuncioDeChegada(novos: [.pergunta], esperando: 1, emReuniao: false, ultimoAnuncio: nil, agora: agora)
        }
        #expect(texto == "Inari: question from Claude")
    }

    @Test func outrosTiposNaoAnunciam() {
        #expect(anuncio([.sessaoParada]) == nil)
        #expect(anuncio([.turnoFalhou]) == nil)
        #expect(anuncio([.sessaoSugerida, .sessaoTravada]) == nil)
        #expect(anuncio([]) == nil)
    }

    @Test func modoReuniaoNaoAnuncia() {
        #expect(anuncio([.permissao], emReuniao: true) == nil)
    }

    @Test func intervaloMinimoEntreAnuncios() {
        #expect(anuncio([.permissao], ultimo: agora.addingTimeInterval(-2)) == nil)
        #expect(anuncio([.permissao], ultimo: agora.addingTimeInterval(-intervaloEntreAnuncios)) == "Inari: pedido de permissão")
    }

    @Test func naoVazaOConteudoDoPedido() {
        let texto = anuncio([.permissao]) ?? ""
        #expect(texto.count < 40)
    }
}
