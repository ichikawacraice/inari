import CoreGraphics
import Foundation
import Testing
@testable import InariNucleo

@Suite struct LeitorDeReuniaoTests {
    @Test func indicadorDoWindowServerAcende() {
        let janelas: [[String: Any]] = [[
            kCGWindowOwnerName as String: "Window Server",
            kCGWindowName as String: "StatusIndicator",
        ]]
        #expect(LeitorDeReuniao.indicadorAceso(janelas))
    }

    @Test func outrasJanelasNaoAcendem() {
        let menubar: [[String: Any]] = [[
            kCGWindowOwnerName as String: "Window Server",
            kCGWindowName as String: "Menubar",
        ]]
        let zoom: [[String: Any]] = [[
            kCGWindowOwnerName as String: "Zoom",
            kCGWindowName as String: "StatusIndicator",
        ]]
        let semNome: [[String: Any]] = [[kCGWindowOwnerName as String: "Window Server"]]
        #expect(!LeitorDeReuniao.indicadorAceso(menubar))
        #expect(!LeitorDeReuniao.indicadorAceso(zoom))
        #expect(!LeitorDeReuniao.indicadorAceso(semNome))
        #expect(!LeitorDeReuniao.indicadorAceso([]))
    }

    @Test func lerNaoTrava() {
        _ = LeitorDeReuniao.ler(ignorando: [])
    }
}
