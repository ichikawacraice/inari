import Foundation

/// O cofre da versão atual do ajudante mais os ajudantes de outras versões ainda instalados (INA-F39).
/// Sem chave no atual, a chave de um outro é lida, gravada no atual e só então o item e o binário velhos somem:
/// subir ou descer a versão do `inari-cofre` não pede permissão de novo. Se gravar no atual falha, este embrulho não
/// apaga os velhos; mas o ajudante atual apaga os itens das outras contas em todo `guardar`, mesmo quando falha.
public struct CofreComMigracao: CofreDaChave {
    let atual: any CofreDaChave
    let outros: [any CofreDaChave]
    let limparOutros: @Sendable () -> Void

    public init(atual: any CofreDaChave, outros: [any CofreDaChave], limparOutros: @escaping @Sendable () -> Void) {
        self.atual = atual
        self.outros = outros
        self.limparOutros = limparOutros
    }

    public func ler() async -> ChaveDoApp? {
        if let chave = await atual.ler() {
            if !outros.isEmpty { await apagarOsOutros(mantendo: chave) }
            return chave
        }
        for outro in outros {
            guard let chave = await outro.ler() else { continue }
            await migrar(chave) // mesmo se falhar: a chave já está na memória
            return chave
        }
        return nil
    }

    @discardableResult public func guardar(_ chave: ChaveDoApp) async -> Bool {
        outros.isEmpty ? await atual.guardar(chave) : await migrar(chave)
    }

    public func apagar() async {
        await atual.apagar()
        if outros.isEmpty { return }
        for outro in outros { await outro.apagar() }
        limparOutros()
    }

    /// Grava no atual, apaga os itens velhos, confere que o atual sobreviveu e limpa os binários velhos.
    @discardableResult private func migrar(_ chave: ChaveDoApp) async -> Bool {
        guard await atual.guardar(chave) else { return false }
        return await apagarOsOutros(mantendo: chave)
    }

    /// Apaga os itens velhos, confere que o atual sobreviveu (regravando se sumiu) e limpa os binários velhos. Não
    /// regrava à toa: o ajudante apaga o próprio item antes de gravar.
    @discardableResult private func apagarOsOutros(mantendo chave: ChaveDoApp) async -> Bool {
        for outro in outros { await outro.apagar() }
        // O ajudante velho (v1) apaga "as outras" contas, inclusive o item do atual: relê e regrava se sumiu.
        if let conferida = await atual.ler() {
            conferida.descartar()
        } else if await !atual.guardar(chave) {
            return false
        }
        limparOutros()
        return true
    }
}
