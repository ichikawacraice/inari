import Foundation

/// Liga os eventos do app (cota, perguntas) às reações da raposinha (INA-F92).
extension ModeloDoApp {
    func ligarReacoesAosEventos() {
        retomada.aoCotaAcabar = { [weak self] in self?.humor.cotaAcabou(em: Date()) }
        retomada.aoRetomar = { [weak self] in self?.humor.cotaRenovou(em: Date()) }
        perguntas.aoChegarPergunta = { [weak self] in self?.humor.perguntaChegou(em: Date()) }
        perguntas.aoResponder = { [weak self] in self?.humor.perguntaRespondida(em: Date()) }
    }
}
