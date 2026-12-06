import Foundation
import InariNucleo
import Observation

/// Liga a `RetomadaPorCota` ao app: eventos, cotas, troca de conta, disco, relógio e envio (INA-F47).
@MainActor @Observable
final class ModeloDeRetomada {
    static var mensagem: String { tr("A cota voltou. Continue de onde parou.", "The quota is back. Continue where you left off.") }

    /// A contagem aberta no cartão.
    private(set) var contagem: ContagemDeRetomada?
    /// O que o cartão diz por 6 s depois dos envios.
    private(set) var resultado: String?
    /// Última mudança de `contagem` ou `resultado`: entra na trava de clique.
    private(set) var mudouEm = Date.distantPast
    /// Chamado quando uma contagem nova abre (a ilha abre).
    @ObservationIgnored var aoAbrirContagem: (() -> Void)?
    /// Chega um `StopFailure` de cota do Claude (INA-F92).
    @ObservationIgnored var aoCotaAcabar: (() -> Void)?
    /// A retomada mandou ao menos uma sessão continuar (INA-F92).
    @ObservationIgnored var aoRetomar: (() -> Void)?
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
        nucleo = RetomadaPorCota(estado: ler())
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
        // Mesma regra de `RetomadaPorCota.registrar`: parada por cota do Claude; vale com a retomada desligada.
        if e.evento.nome == "StopFailure", e.evento.erro == "rate_limit", e.produtoEfetivo == .claude { aoCotaAcabar?() }
        // Desligado, não registra parada nova (a saída de uma parada antiga ainda conta).
        if e.evento.nome == "StopFailure", !ligado() { return }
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

    /// O que aconteceu com cada sessão do lote.
    enum Desfecho: Equatable {
        /// A transcrição já não termina no erro de limite: o operador retomou (talvez com o Inari fechado).
        case jaSeguia
        case envio(ResultadoDoEnvio)
        /// O ajuste foi desligado antes de a vez dela chegar: não mandou (conta como "sem retomar").
        case desligado
    }

    /// Em série, uma sessão por vez; a lista já foi gravada sem elas (nunca duas vezes).
    /// Antes de cada envio, confere na transcrição que a sessão ainda está parada no limite, e o ajuste é
    /// conferido de novo na saída da fila de envio: desligado no meio do lote, o resto não sai (A2-5).
    private func enviar(_ sessoes: [ParadaPorCota]) {
        enviando = true
        resultado = tr("Retomando…", "Resuming…")
        mudouEm = Date()
        let enviador = enviador
        let aindaLigado: @Sendable () async -> Bool = { [weak self] in
            await MainActor.run { self?.ligado() ?? false }
        }
        Task { [weak self] in
            var desfechos: [Desfecho] = []
            for s in sessoes {
                guard await aindaLigado() else {
                    desfechos.append(.desligado)
                    continue
                }
                guard await Self.aindaParada(s) else {
                    desfechos.append(.jaSeguia)
                    continue
                }
                let r = await enviador.enviar(Self.mensagem, para: s.sessaoDoApp, se: aindaLigado)
                desfechos.append(r.map { .envio($0) } ?? .desligado)
            }
            self?.terminou(desfechos)
        }
    }

    /// Tamanho do fim da transcrição lido para a conferência.
    private nonisolated static let fimDaTranscricao: UInt64 = 256 * 1024

    /// Sem transcrição legível, não manda: na dúvida, não escreve.
    private nonisolated static func aindaParada(_ s: ParadaPorCota) async -> Bool {
        guard let caminho = s.transcricao else { return false }
        return await Task.detached(priority: .utility) {
            guard let arquivo = FileHandle(forReadingAtPath: caminho) else { return false }
            defer { try? arquivo.close() }
            guard let fim = try? arquivo.seekToEnd() else { return false }
            try? arquivo.seek(toOffset: fim > Self.fimDaTranscricao ? fim - Self.fimDaTranscricao : 0)
            guard let dados = try? arquivo.readToEnd() else { return false }
            return transcricaoAindaParadaPorCota(String(decoding: dados, as: UTF8.self))
        }.value
    }

    private func terminou(_ resultados: [Desfecho]) {
        enviando = false
        if resultados.contains(.envio(.enviou)) { aoRetomar?() }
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

    static func textoDoResultado(_ desfechos: [Desfecho]) -> String {
        func sessoes(_ n: Int) -> String {
            tr("\(n) \(n == 1 ? "sessão" : "sessões")", "\(n) \(n == 1 ? "session" : "sessions")")
        }
        if desfechos.contains(.envio(.semPermissao)) { return tr("Sem permissão de Acessibilidade: retome à mão.", "No Accessibility permission: resume by hand.") }
        let enviadas = desfechos.filter { $0 == .envio(.enviou) }.count
        let seguiam = desfechos.filter { $0 == .jaSeguia }.count
        let falhas = desfechos.count - enviadas - seguiam
        var partes: [String] = []
        if enviadas > 0 || (seguiam == 0 && falhas == 0) { partes.append(tr("Retomei \(sessoes(enviadas))", "Resumed \(sessoes(enviadas))")) }
        if seguiam > 0 { partes.append(tr("\(seguiam) já \(seguiam == 1 ? "seguia" : "seguiam")", "\(seguiam) already running")) }
        if falhas > 0 { partes.append(tr("\(sessoes(falhas)) sem retomar: abra e mande continuar", "\(sessoes(falhas)) not resumed: open and tell it to continue")) }
        return partes.joined(separator: "; ") + "."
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

    private func ler() -> EstadoDaRetomada {
        EstadoDaRetomada.carregar(arquivo)
    }

    /// Temporário 0600 + `rename`. Erro de gravação é ignorado: a lista segue na memória.
    private func gravar() {
        let dados = nucleo.estado.codificar()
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
