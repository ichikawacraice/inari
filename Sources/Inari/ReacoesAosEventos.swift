import Foundation

/// Liga os eventos do app (cota, perguntas, PRs do GitHub) às reações da raposinha (INA-F92, INA-F93).
extension ModeloDoApp {
    func ligarReacoesAosEventos() {
        retomada.aoCotaAcabar = { [weak self] in self?.humor.cotaAcabou(em: Date()) }
        retomada.aoRetomar = { [weak self] in self?.humor.cotaRenovou(em: Date()) }
        perguntas.aoChegarPergunta = { [weak self] in self?.humor.perguntaChegou(em: Date()) }
        perguntas.aoResponder = { [weak self] in self?.humor.perguntaRespondida(em: Date()) }
        github.aoEventoDePR = { [weak self] evento in
            switch evento {
            case .prIntegrado: self?.humor.prIntegrado(em: Date())
            case .ciFalhou: self?.humor.ciFalhou(em: Date())
            }
        }
    }
}
