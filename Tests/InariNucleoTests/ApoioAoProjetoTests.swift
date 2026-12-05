import Foundation
import Testing

@testable import InariNucleo

@Suite struct ApoioAoProjetoTests {
    @Test func crcSegueOValorDeConferenciaDoCCITT() {
        #expect(PixCopiaECola.crc16("123456789") == 0x29B1)
    }

    /// Exemplo do Manual de Padrões para Iniciação do Pix (Banco Central).
    @Test func montaOPayloadDeReferenciaDoBancoCentral() {
        let payload = PixCopiaECola.montar(
            chave: "123e4567-e12b-12d1-a456-426655440000", nome: "Fulano de Tal", cidade: "BRASILIA")
        #expect(
            payload
                == "00020126580014br.gov.bcb.pix0136123e4567-e12b-12d1-a456-4266554400005204000053039865802BR5913Fulano de Tal6008BRASILIA62070503***63041D3D"
        )
    }

    @Test func oPixDoInariNaoTemValorEFechaComOCrcDoCorpo() {
        // O mesmo que está no README; sem o campo 54 (valor).
        #expect(
            ApoioAoProjeto.pixCopiaECola
                == "00020126580014br.gov.bcb.pix0136958e7deb-7a3b-4ebe-a67d-814492f398b75204000053039865802BR5905INARI6009SAO PAULO62070503***6304B6AD"
        )
    }

    @Test func lembreteComecaAContarEDepoisApareceNoMaximoACadaTrintaDias() {
        let agora = Date(timeIntervalSince1970: 1_800_000_000)
        let dia: TimeInterval = 86_400
        func decidir(_ ultimo: Date?, ligado: Bool = true, reuniao: Bool = false) -> LembreteDeApoio.Decisao {
            LembreteDeApoio.decidir(ligado: ligado, ultimo: ultimo, agora: agora, emReuniao: reuniao)
        }
        #expect(decidir(Date?.none) == .comecarAContar)
        #expect(decidir(agora - 29 * dia) == .nada)
        #expect(decidir(agora - 30 * dia) == .mostrar)
        #expect(decidir(agora - 60 * dia, ligado: false) == .nada)
        #expect(decidir(agora - 60 * dia, reuniao: true) == .nada)
    }
}
