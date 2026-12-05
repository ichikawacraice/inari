import AppKit
import InariNucleo
import SwiftUI

/// Lembrete raro de apoio, só na aba Ajustes da ilha (INA-F58). Vazio no resto do tempo e no modo reunião.
struct LembreteDeApoioView: View {
    @Bindable var modelo: ModeloDoApp
    let altura: CGFloat
    @State private var visivel = false

    private static let ladoDaRaposinha: CGFloat = 72
    /// No quadro do kit a xícara é pequena e encosta na orelha: aqui ela cresce para o lado da bochecha.
    private static let escalaDaXicara: CGFloat = 2.2
    private static let apoioDaXicara = UnitPoint(x: 0.75, y: 0.15)
    /// A raposinha e a xícara dividem o mesmo quadro do kit.
    private static let camadas: [NSImage] = ["kit/modelo/olhar-centro.png", "kit/acessorios/\(Efeito.cafe.arquivo)"]
        .compactMap { Bundle.module.resourceURL?.appendingPathComponent("Recursos/raposinha/\($0)") }
        .compactMap { NSImage(contentsOf: $0) }

    var body: some View {
        // Contêiner que existe mesmo vazio: num `Group` vazio o `onAppear` não dispara.
        VStack(spacing: 0) {
            if visivel && modelo.reuniao == nil {
                cartao.padding(.bottom, 8)
            }
        }
        .onAppear(perform: avaliar)
    }

    private var cartao: some View {
        HStack(spacing: 10) {
            ZStack {
                ForEach(Self.camadas.indices, id: \.self) { indice in
                    Image(nsImage: Self.camadas[indice]).resizable().scaledToFit()
                        .scaleEffect(indice == 0 ? 1 : Self.escalaDaXicara, anchor: Self.apoioDaXicara)
                }
            }
            .frame(width: Self.ladoDaRaposinha, height: Self.ladoDaRaposinha)
            .accessibilityHidden(true)
            Text(tr("Gostando do Inari? Um cafezinho ajuda o projeto.", "Enjoying Inari? A coffee helps the project."))
                .font(.system(size: 13))
                .foregroundStyle(Paleta.texto)
            Spacer(minLength: 4)
            Button(tr("Agora não", "Not now")) { visivel = false }
                .buttonStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(Paleta.secundario)
            Button(tr("Ver como apoiar", "How to support")) {
                visivel = false
                SelecaoDeConfiguracao.compartilhada.secao = SecaoDeConfiguracao.apoie.id
                modelo.abrirConfiguracoes()
            }
            .buttonStyle(BotaoContorno(altura: altura, borda: Paleta.laranja))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 14))
    }

    private func avaliar() {
        let agora = Date()
        let decisao = LembreteDeApoio.decidir(
            ligado: modelo.ajustes.lembrarDeApoiar, ultimo: modelo.ajustes.ultimoLembreteDeApoio,
            agora: agora, emReuniao: modelo.reuniao != nil)
        guard decisao != .nada else { return }
        // Marca ao aparecer: fechar sem responder também conta o mês.
        modelo.ajustes.ultimoLembreteDeApoio = agora
        visivel = decisao == .mostrar
    }
}
