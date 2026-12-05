import Foundation
import InariNucleo
import Observation

/// Liga a `RetomadaPorCota` ao app: eventos, cotas, troca de conta, disco, relógio e envio (INA-F47).
@MainActor @Observable
final class ModeloDeRetomada {
    static let mensagem = "A cota voltou. Continue de onde parou."

    /// A contagem aberta no cartão.
    private(set) var contagem: ContagemDeRetomada?
    /// O que o cartão diz por 6 s depois dos envios.
    private(set) var resultado: String?
    /// Última mudança de `contagem` ou `resultado`: entra na trava de clique.
    private(set) var mudouEm = Date.distantPast
    /// Chamado quando uma contagem nova abre (a ilha abre).
    @ObservationIgnored var aoAbrirContagem: (() -> Void)?
    /// Ajuste "Retomar sessões quando a cota voltar".
    @ObservationIgnored var ligado: @MainActor () -> Bool

    @ObservationIgnored private let enviador: any EnviaMensagem
    @ObservationIgnored private let arquivo: URL
    @ObservationIgnored private var nucleo = RetomadaPorCota()
    @ObservationIgnored private var contaTrocouEm: Date?
    @ObservationIgnored private var ultimaCota: Cota?
    @ObservationIgnored private var enviando = false
    @ObservationIgnored private var relogio: Task<Void, Never>?
    @ObservationIgnored private var limpeza: Task<Void, Never>?

    init(enviador: any EnviaMensagem, arquivo: URL, ligado: @escaping @MainActor () -> Bool) {
        self.enviador = enviador
        self.arquivo = arquivo
        self.ligado = ligado
    }

    func iniciar() {
        guard relogio == nil else { return }
        nucleo = RetomadaPorCota(paradas: ler())
        relogio = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                self?.passo(agora: Date())
            }
        }
    }

    func parar() {
        relogio?.cancel()
        relogio = nil
        limpeza?.cancel()
    }

    func receber(_ e: Envelope) {
        aplicar(nucleo.registrar(e, agora: Date()))
    }

    func contaTrocou() {
        contaTrocouEm = Date()
    }

    func cotasMudaram(_ cota: Cota?) {
        ultimaCota = cota
    }

    func cancelar() {
        guard nucleo.contagem != nil else { return }
        nucleo.cancelar()
        aplicar(true)
    }

    // MARK: - Relógio

    private func passo(agora: Date) {
        guard ligado() else {
            cancelar()
            return
        }
        guard !enviando else { return }
        let tinha = nucleo.contagem != nil
        var mudou = nucleo.avaliar(cotaDaContaAtiva: ultimaCota, contaTrocouEm: contaTrocouEm, agora: agora)
        let abriu = !tinha && nucleo.contagem != nil
        let sessoes = nucleo.concluir(agora: agora)
        if sessoes != nil { mudou = true }
        aplicar(mudou)
        if abriu { aoAbrirContagem?() }
        if let sessoes { enviar(sessoes) }
    }

    /// Em série, uma sessão por vez; a lista já foi gravada sem elas (nunca duas vezes).
    private func enviar(_ sessoes: [ParadaPorCota]) {
        enviando = true
        let enviador = enviador
        Task { [weak self] in
            var resultados: [ResultadoDoEnvio] = []
            for s in sessoes {
                resultados.append(await enviador.enviar(Self.mensagem, para: s.sessaoDoApp))
            }
            self?.terminou(resultados)
        }
    }

    private func terminou(_ resultados: [ResultadoDoEnvio]) {
        enviando = false
        resultado = Self.textoDoResultado(resultados)
        mudouEm = Date()
        limpeza?.cancel()
        limpeza = Task { [weak self] in
            try? await Task.sleep(for: .seconds(6))
            guard !Task.isCancelled, let self else { return }
            self.resultado = nil
            self.mudouEm = Date()
        }
    }

    static func textoDoResultado(_ resultados: [ResultadoDoEnvio]) -> String {
        let n = resultados.count
        let enviadas = resultados.filter { $0 == .enviou }.count
        if enviadas == n { return "Retomei \(n) \(n == 1 ? "sessão" : "sessões")." }
        if resultados.contains(.semPermissao) { return "Sem permissão de Acessibilidade: retome à mão." }
        return "Retomei \(enviadas) de \(n) sessões; \(n - enviadas) não achei."
    }

    // MARK: - Disco

    private func aplicar(_ mudou: Bool) {
        guard mudou else { return }
        if contagem != nucleo.contagem {
            contagem = nucleo.contagem
            mudouEm = Date()
        }
        gravar()
    }

    private func ler() -> [ParadaPorCota] {
        guard let dados = try? Data(contentsOf: arquivo) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([ParadaPorCota].self, from: dados)) ?? []
    }

    /// Temporário 0600 + `rename`. Erro de gravação é ignorado: a lista segue na memória.
    private func gravar() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let dados = try? encoder.encode(nucleo.paradas) else { return }
        let fm = FileManager.default
        try? fm.createDirectory(
            at: arquivo.deletingLastPathComponent(), withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        let tmp = URL(fileURLWithPath: arquivo.path + ".tmp")
        do {
            try dados.write(to: tmp)
            try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: tmp.path)
            if rename(tmp.path, arquivo.path) != 0 { try? fm.removeItem(at: tmp) }
        } catch {
            try? fm.removeItem(at: tmp)
        }
    }
}
