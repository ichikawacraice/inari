import Foundation
import InariNucleo
import SwiftUI
import Testing
@testable import Inari

@MainActor
struct PerguntaDoCodexTests {
    @Test(arguments: [
        "Você prefere A ou B?",
        "Antes de responder, confira se o Inari mostra a pergunta, o selo Codex, o texto, as opções e os botões. Escolha A se tudo apareceu ou B se faltou algo. Esta pergunta é longa o suficiente para reproduzir o corte no final do cartão, onde ficam as opções."
    ])
    func perguntaDoCodexCabeInteiraNaIlhaCompacta(_ titulo: String) async throws {
        // PostToolUse capturado no Codex Desktop, com identificadores e caminhos de exemplo.
        let json = #"""
        {
          "hook_event_name": "PostToolUse",
          "session_id": "sessao-teste",
          "turn_id": "turno-teste",
          "tool_use_id": "call_teste",
          "cwd": "/tmp/projeto",
          "transcript_path": "/tmp/sessao.jsonl",
          "permission_mode": "default",
          "model": "modelo-teste",
          "tool_name": "request_user_input_async",
          "tool_input": {"questions": [{"title": "\#(titulo)", "options": ["A", "B"]}]},
          "tool_response": "{\"accepted\":true}"
        }
        """#
        let evento = try JSONDecoder().decode(EventoDeHook.self, from: Data(json.utf8))
        let coordenador = Coordenador()
        let envelope = envelopeDoHook(
            evento: evento, argumentos: ["inari-hook", "codex"], ambiente: [:], id: UUID())
        #expect(await coordenador.receber(envelope) == .semDecisao)
        let pendencia = try #require(await coordenador.pendencias.first)
        #expect(cartao(de: pendencia).corpo.hasSuffix("\nA · B"))
        let cartao = CartaoView(pendencia: pendencia, modo: .compacto) { _, _ in }
            .frame(width: 380)
        let imagem = try #require(ImageRenderer(content: cartao).cgImage)
        #expect(imagem.height > Int(MedidasDaIlha.de(.compacto).linhaDeAviso),
                "A pergunta e as opções precisam de um cartão acima da altura da linha compacta.")
    }
}
