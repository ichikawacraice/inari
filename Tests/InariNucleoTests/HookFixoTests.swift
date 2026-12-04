import Foundation
import Testing
@testable import InariNucleo

/// O `hooks.json` do Codex aponta para uma cópia fixa do `inari-hook`: a confiança (`/hooks`) vale pelo texto do
/// comando, então o caminho não pode mudar a cada build (INA-F41).
@Suite struct HookFixoTests {
    private let raiz: URL = FileManager.default.temporaryDirectory
        .appending(path: "hook-fixo-\(UUID().uuidString)", directoryHint: .isDirectory)

    private func origem(_ conteudo: String) throws -> URL {
        try FileManager.default.createDirectory(at: raiz, withIntermediateDirectories: true)
        let url = raiz.appending(path: "origem-\(UUID().uuidString)", directoryHint: .notDirectory)
        try Data(conteudo.utf8).write(to: url)
        return url
    }

    private var pasta: URL { raiz.appending(path: "hook", directoryHint: .isDirectory) }

    @Test func copiaQuandoFaltaNoCaminhoFixo() throws {
        let destino = try #require(HookFixo.atualizar(origem: try origem("v1"), pasta: pasta))
        #expect(destino == HookFixo.caminho(pasta: pasta))
        #expect(destino.lastPathComponent == "inari-hook")
        #expect(try String(contentsOf: destino, encoding: .utf8) == "v1")
        #expect(FileManager.default.isExecutableFile(atPath: destino.path))
    }

    @Test func buildNovoTrocaOConteudoEMantemOCaminho() throws {
        let primeiro = try #require(HookFixo.atualizar(origem: try origem("v1"), pasta: pasta))
        let segundo = try #require(HookFixo.atualizar(origem: try origem("v2"), pasta: pasta))
        #expect(primeiro == segundo)
        #expect(try String(contentsOf: segundo, encoding: .utf8) == "v2")
    }

    @Test func soSeExistirNaoCriaACopia() throws {
        #expect(HookFixo.atualizar(origem: try origem("v1"), pasta: pasta, soSeExistir: true) == nil)
        #expect(!FileManager.default.fileExists(atPath: HookFixo.caminho(pasta: pasta).path))
    }

    @Test func soSeExistirAtualizaAJaInstalada() throws {
        _ = HookFixo.atualizar(origem: try origem("v1"), pasta: pasta)
        let destino = try #require(HookFixo.atualizar(origem: try origem("v2"), pasta: pasta, soSeExistir: true))
        #expect(try String(contentsOf: destino, encoding: .utf8) == "v2")
    }

    @Test func origemAusenteDevolveNil() {
        #expect(HookFixo.atualizar(origem: raiz.appending(path: "nao-existe"), pasta: pasta) == nil)
    }
}
