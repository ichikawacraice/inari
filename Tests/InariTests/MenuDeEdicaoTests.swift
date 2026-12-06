import AppKit
import Testing
@testable import Inari

@MainActor
struct MenuDeEdicaoTests {
    /// O Inari roda como `.accessory`, sem barra de menus: sem estes atalhos no `mainMenu`, ⌘V e companhia
    /// não chegam a nenhum campo de texto da ilha (INA-F76).
    @Test func atalhosDeEdicaoChegamAoCampo() throws {
        let esperados: [(String, NSEvent.ModifierFlags, Selector)] = [
            ("v", .command, #selector(NSText.paste(_:))),
            ("c", .command, #selector(NSText.copy(_:))),
            ("x", .command, #selector(NSText.cut(_:))),
            ("a", .command, #selector(NSText.selectAll(_:))),
            ("z", .command, Selector(("undo:"))),
            ("z", [.command, .shift], Selector(("redo:"))),
        ]
        let app = NSApplication.shared
        instalarMenuDeEdicao(em: app)
        let itens = try #require(app.mainMenu).items.compactMap(\.submenu).flatMap(\.items)
        for (tecla, mods, acao) in esperados {
            let item = itens.first { $0.keyEquivalent == tecla && $0.keyEquivalentModifierMask == mods }
            #expect(item?.action == acao, "⌘\(tecla) \(mods)")
            #expect(item?.target == nil) // vai pela cadeia de respondedores até o campo com foco
        }
    }
}
