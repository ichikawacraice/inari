import Foundation
import Testing
@testable import InariNucleo

@Suite struct AvisosDasDonasTests {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)
    private var marcador: MarcadorDeAvisos { MarcadorDeAvisos(inicio: base, projetos: [:]) }

    private func item(
        _ numero: String = "F7", desfecho: String? = "entregue", resultado: String? = nil, pr: Int? = nil,
        em: TimeInterval = 10, projeto: String = "inari"
    ) -> ItemDoKit {
        ItemDoKit(
            id: "\(projeto)/\(numero)", projeto: projeto, numero: numero, sigla: "INA", titulo: "Título do \(numero)",
            etapa: "entregue", sessao: nil, pr: pr, historico: [], criadoEm: nil, atualizadoEm: nil, andamento: nil,
            entrega: desfecho.map {
                EntregaDoItem(
                    desfecho: $0, resultado: resultado, medido: nil, naoMedido: nil, proximos: [],
                    em: base.addingTimeInterval(em))
            })
    }

    private func pergunta(_ numero: String = "Q3", item: String? = "F7", em: TimeInterval = 10) -> PerguntaDoKit {
        PerguntaDoKit(
            projeto: "inari", numero: numero, sigla: "INA", titulo: "Qual cor?", caso: "", seNaoDecidir: nil,
            recomendacao: nil, item: item, sessao: nil, estado: .aberta, criadoEm: base.addingTimeInterval(em),
            arquivo: URL(filePath: "/tmp/\(numero).json"))
    }

    @Test func primeiraAberturaNaoAvisa() {
        let r = avisosDasDonas(itens: [item(em: -100)], perguntas: [pergunta(em: -100)], marcador: nil, agora: base)
        #expect(r.avisos.isEmpty)
        #expect(r.marcador == MarcadorDeAvisos(inicio: base, projetos: [:]))
    }

    @Test func entregaNovaAvisaComPR() {
        let r = avisosDasDonas(itens: [item(pr: 12)], perguntas: [], marcador: marcador, agora: base)
        #expect(r.avisos.map(\.titulo) == ["INA-F7 · 🟢 entregou · PR #12"])
        #expect(r.avisos.first?.corpo == "Título do F7")
        #expect(r.avisos.first?.destino == .entregues)
    }

    @Test func parcialSemPR() {
        let r = avisosDasDonas(itens: [item(desfecho: "parcial")], perguntas: [], marcador: marcador, agora: base)
        #expect(r.avisos.map(\.titulo) == ["INA-F7 · 🟢 entregou em parte"])
    }

    @Test func paradaComResultadoCurto() {
        let r = avisosDasDonas(
            itens: [item(desfecho: "parado", resultado: "Sem acesso ao banco\nDetalhe longo")], perguntas: [],
            marcador: marcador, agora: base)
        #expect(r.avisos.map(\.titulo) == ["INA-F7 · 🔴 parada · Sem acesso ao banco"])
    }

    /// A raposinha entrega um presente só quando o item foi entregue, inteiro ou em parte (INA-F92).
    @Test func soEntregaMarcaEntregou() {
        let desfechos = ["entregue", "parcial", "parado"]
        let r = desfechos.map {
            avisosDasDonas(itens: [item(desfecho: $0)], perguntas: [], marcador: marcador, agora: base).avisos.first?.entregou
        }
        #expect(r == [true, true, false])
        let pergunta = avisosDasDonas(itens: [], perguntas: [pergunta(item: "F7")], marcador: marcador, agora: base)
        #expect(pergunta.avisos.first?.entregou == false)
    }

    @Test func perguntaComItemAvisa() {
        let r = avisosDasDonas(itens: [], perguntas: [pergunta(item: "INA-F7")], marcador: marcador, agora: base)
        #expect(r.avisos.map(\.titulo) == ["INA-F7 · 🟡 aguarda · INA-Q3 Qual cor?"])
        #expect(r.avisos.first?.destino == .perguntas)
        let semSigla = avisosDasDonas(itens: [], perguntas: [pergunta(item: "F7")], marcador: marcador, agora: base)
        #expect(semSigla.avisos.map(\.titulo) == ["INA-F7 · 🟡 aguarda · INA-Q3 Qual cor?"])
    }

    @Test func perguntaSemItemAvisaPeloRotuloDaPergunta() {
        let r = avisosDasDonas(itens: [], perguntas: [pergunta(item: nil)], marcador: marcador, agora: base)
        #expect(r.avisos.map(\.titulo) == ["INA-Q3 · 🟡 aguarda · Qual cor?"])
        #expect(r.avisos.first?.destino == .perguntas)
    }

    @Test func naoRepete() {
        let primeira = avisosDasDonas(itens: [item()], perguntas: [pergunta()], marcador: marcador, agora: base)
        #expect(primeira.avisos.count == 2)
        let segunda = avisosDasDonas(itens: [item()], perguntas: [pergunta()], marcador: primeira.marcador, agora: base)
        #expect(segunda.avisos.isEmpty)
        let nova = avisosDasDonas(
            itens: [item(), item("F8", em: 20)], perguntas: [pergunta()], marcador: primeira.marcador, agora: base)
        #expect(nova.avisos.map(\.titulo) == ["INA-F8 · 🟢 entregou"])
    }

    @Test func tetoComResumo() {
        let itens = (1...7).map { item("F\($0)", em: TimeInterval($0)) }
        let r = avisosDasDonas(itens: itens, perguntas: [], marcador: marcador, agora: base)
        #expect(r.avisos.count == 6)
        #expect(r.avisos.prefix(5).map(\.titulo).first == "INA-F1 · 🟢 entregou")
        #expect(r.avisos.last?.id == "resumo")
        #expect(r.avisos.last?.titulo.contains("2") == true)
    }
}
