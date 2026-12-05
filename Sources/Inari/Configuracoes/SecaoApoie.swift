import AppKit
import CoreImage.CIFilterBuiltins
import InariNucleo
import SwiftUI

extension SecaoDeConfiguracao {
    static let apoie = SecaoDeConfiguracao(
        id: "apoie", titulo: tr("Apoie o Inari", "Support Inari"), icone: "heart", ordem: 80
    ) { modelo in AnyView(SecaoApoieView(modelo: modelo)) }
}

private struct SecaoApoieView: View {
    @Bindable var modelo: ModeloDoApp

    private static let ladoDoQR: CGFloat = 180
    private static let qr = qrCode(de: ApoioAoProjeto.pixCopiaECola)

    var body: some View {
        Form {
            Section {
                Button(tr("Apoiar no GitHub Sponsors", "Sponsor on GitHub")) { NSWorkspace.shared.open(ApoioAoProjeto.sponsors) }
            } header: {
                Text(tr(
                    "O Inari é feito com carinho. Se ele ajuda o seu dia, um apoio ajuda o projeto.",
                    "Inari is made with care. If it helps your day, your support helps the project."))
            }
            Section("Pix") {
                if let qr = Self.qr {
                    Image(nsImage: qr)
                        .interpolation(.none)
                        .resizable()
                        .frame(width: Self.ladoDoQR, height: Self.ladoDoQR)
                        // Margem branca: sem ela o leitor falha no tema escuro.
                        .padding(12)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 8))
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel(tr("QR Code do Pix; o valor é você quem escolhe", "Pix QR code; you choose the amount"))
                }
                LabeledContent(tr("Chave aleatória", "Random key")) {
                    Text(ApoioAoProjeto.chavePix)
                        .font(.system(.body, design: .monospaced))
                        .textSelection(.enabled)
                }
                HStack {
                    BotaoDeCopiar(titulo: tr("Copiar chave", "Copy key"), texto: ApoioAoProjeto.chavePix)
                    BotaoDeCopiar(titulo: tr("Copiar Pix copia e cola", "Copy Pix copy and paste"), texto: ApoioAoProjeto.pixCopiaECola)
                }
            }
            Section {
                Toggle(tr("Lembrar de vez em quando", "Remind me once in a while"), isOn: $modelo.ajustes.lembrarDeApoiar)
            } footer: {
                Text(tr(
                    "No máximo uma vez por mês, só na aba Ajustes da ilha.",
                    "At most once a month, only in the island's Settings tab."))
            }
        }
        .formStyle(.grouped)
    }

    private static func qrCode(de texto: String) -> NSImage? {
        let filtro = CIFilter.qrCodeGenerator()
        filtro.message = Data(texto.utf8)
        filtro.correctionLevel = "M"
        guard let saida = filtro.outputImage,
            let imagem = CIContext().createCGImage(saida, from: saida.extent)
        else { return nil }
        return NSImage(cgImage: imagem, size: saida.extent.size)
    }
}

/// Copia e confirma no próprio botão.
private struct BotaoDeCopiar: View {
    let titulo: String
    let texto: String
    @State private var copiado = false

    var body: some View {
        Button(copiado ? tr("Copiado", "Copied") : titulo) {
            NSPasteboard.general.clearContents()
            copiado = NSPasteboard.general.setString(texto, forType: .string)
        }
        .task(id: copiado) {
            guard copiado else { return }
            try? await Task.sleep(for: .seconds(2))
            copiado = false
        }
    }
}
