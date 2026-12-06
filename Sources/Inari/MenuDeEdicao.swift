import AppKit
import InariNucleo

/// O Inari é `.accessory` (sem Dock e sem barra de menus visível), mas o AppKit só entrega ⌘V, ⌘C, ⌘X, ⌘A,
/// ⌘Z e ⇧⌘Z aos campos de texto pelos atalhos do `mainMenu`. Sem ele, colar não funciona em nenhum campo da
/// ilha nem das Configurações (INA-F76). O menu não aparece: só serve de rota para os atalhos.
@MainActor
func instalarMenuDeEdicao(em app: NSApplication) {
    let edicao = NSMenu(title: tr("Editar", "Edit"))
    func item(_ titulo: String, _ acao: Selector, _ tecla: String, _ mods: NSEvent.ModifierFlags = .command) {
        let i = NSMenuItem(title: titulo, action: acao, keyEquivalent: tecla)
        i.keyEquivalentModifierMask = mods
        edicao.addItem(i)
    }
    item(tr("Desfazer", "Undo"), Selector(("undo:")), "z")
    item(tr("Refazer", "Redo"), Selector(("redo:")), "z", [.command, .shift])
    edicao.addItem(NSMenuItem.separator())
    item(tr("Recortar", "Cut"), #selector(NSText.cut(_:)), "x")
    item(tr("Copiar", "Copy"), #selector(NSText.copy(_:)), "c")
    item(tr("Colar", "Paste"), #selector(NSText.paste(_:)), "v")
    item(tr("Selecionar tudo", "Select All"), #selector(NSText.selectAll(_:)), "a")

    // O primeiro item do `mainMenu` é sempre o menu do app: o Editar vem depois dele.
    let principal = NSMenu()
    principal.addItem(NSMenuItem(title: "Inari", action: nil, keyEquivalent: ""))
    let raiz = NSMenuItem(title: edicao.title, action: nil, keyEquivalent: "")
    raiz.submenu = edicao
    principal.addItem(raiz)
    app.mainMenu = principal
}
