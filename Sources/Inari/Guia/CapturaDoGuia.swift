import AppKit
import InariNucleo
import SwiftUI

/// `Inari --capturar-guia <pasta>` (INA-F95): grava um PNG por passo do guia, desenhado fora da tela, em
/// português, no tema claro e no estado de app limpo (sem hooks, sem permissões). Não precisa de gravação de tela.
/// Uso: `scripts/montar-app.sh && build/Inari.app/Contents/MacOS/Inari --capturar-guia docs/imagens/guia`.
@MainActor
enum CapturaDoGuia {
    private static let escala: CGFloat = 2

    static func capturar(em pasta: URL) -> Bool {
        IdiomaDoApp.atual.idioma = .portugues
        NSApp.appearance = NSAppearance(named: .aqua)
        try? FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
        // Arquivo que não existe: a `HooksView` mostra "Não instalados" e a lista de eventos.
        let semHooks = FileManager.default.temporaryDirectory.appending(path: "inari-guia-\(UUID().uuidString).json")
        let permissoes = PermissoesDoSistema(fixasEm: .naoPedida, acessibilidade: false)
        for passo in PassoDoGuia.allCases {
            let tela = GuiaView(
                atalho: .controleOpcaoI, permissoes: permissoes, arquivoDosHooks: semHooks, aoVivo: false,
                aoFechar: {}, passo: passo)
            guard let png = desenhar(ComIdioma { tela }) else { return false }
            let destino = pasta.appending(path: "\(passo.numero)-\(nome(de: passo)).png")
            do { try png.write(to: destino) } catch { return false }
            print(destino.path)
        }
        return true
    }

    private static func nome(de passo: PassoDoGuia) -> String {
        switch passo {
        case .boasVindas: "boas-vindas"
        case .hooks: "hooks"
        case .permissoes: "permissoes"
        case .basico: "basico"
        case .pronto: "pronto"
        }
    }

    private static func desenhar(_ tela: some View) -> Data? {
        let quadro = NSRect(origin: .zero, size: JanelaDoGuia.tamanho)
        let janela = NSWindow(contentRect: quadro, styleMask: [.titled], backing: .buffered, defer: false)
        janela.setFrameOrigin(NSPoint(x: -10_000, y: -10_000))
        let vista = NSHostingView(rootView: tela)
        vista.frame = quadro
        janela.contentView = vista
        janela.orderFrontRegardless()
        // Um respiro para o SwiftUI montar a tela e rodar o `onAppear` da `HooksView`.
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.5))
        vista.layoutSubtreeIfNeeded()
        let largura = Int(quadro.width * escala), altura = Int(quadro.height * escala)
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: largura, pixelsHigh: altura, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { return nil }
        rep.size = quadro.size
        vista.cacheDisplay(in: vista.bounds, to: rep)
        janela.orderOut(nil)
        return rep.representation(using: .png, properties: [:])
    }
}
