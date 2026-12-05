import AppKit
import SwiftUI
import Testing
@testable import Inari

/// A pílula "Para"/"Quando" desenha o valor escolhido, não só o prefixo (INA-F74). O estilo
/// `.borderlessButton` virava um botão do AppKit com o título do primeiro texto ("Para") e jogava fora o resto.
@MainActor
struct PilulaDeMenuTests {
    @Test func valorEscolhidoOcupaLugarNaPilula() {
        let curta = largura(PilulaDeMenu(prefixo: "Para", rotulo: "a") { Button("a") {} })
        let longa = largura(PilulaDeMenu(prefixo: "Para", rotulo: "INA-F74 · Agendar: campo Para") { Button("a") {} })
        #expect(longa > curta + 50, "a pílula com o valor longo (\(longa) pt) devia ser bem mais larga que a curta (\(curta) pt)")
    }

    private func largura(_ pilula: some View) -> CGFloat {
        let vista = NSHostingView(rootView: pilula)
        vista.layoutSubtreeIfNeeded()
        return vista.fittingSize.width
    }
}
