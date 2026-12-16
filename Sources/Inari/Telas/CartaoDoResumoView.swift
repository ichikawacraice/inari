import AppKit
import InariNucleo
import SwiftUI

/// Para onde cada bloco do "Bom dia" leva.
enum DestinoDoResumo {
    case calendario, github, sessoes, entregas, contas
}

/// O cartão "Bom dia": reuniões, PRs, Orca, entregas do kit e cota, um bloco por fonte ligada e com algo a mostrar.
struct CartaoDoResumoView: View {
    let resumo: ResumoDaManha
    /// Última mudança da lista sob o cursor; dentro da trava de 500 ms o clique é ignorado.
    let mudouEm: Date?
    let aoIr: (DestinoDoResumo) -> Void
    let aoDispensar: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(tr("Bom dia", "Good morning")).font(.system(size: 13, weight: .bold)).foregroundStyle(Paleta.texto)
                .accessibilityAddTraits(.isHeader)
            if resumo.vazio {
                Text(tr("Nada marcado nem esperando você.", "Nothing scheduled or waiting on you."))
                    .font(.system(size: 12)).foregroundStyle(Paleta.secundario)
            }
            if !resumo.reunioes.isEmpty {
                bloco(tr("Reuniões de hoje", "Today's meetings"), .calendario) {
                    ForEach(Array(resumo.reunioes.enumerated()), id: \.offset) { _, r in
                        linha("\(r.hora)  \(r.titulo.isEmpty ? tr("(sem título)", "(no title)") : r.titulo)")
                    }
                }
            }
            if !resumo.prs.isEmpty {
                bloco(tr("PRs esperando você (\(resumo.prs.count))", "PRs waiting on you (\(resumo.prs.count))"), .github) {
                    ForEach(Array(resumo.prs.prefix(3).enumerated()), id: \.offset) { _, t in linha(t) }
                }
            }
            if let orca = resumo.orca {
                bloco(tr("Orca", "Orca"), .sessoes) {
                    linha(tr(
                        "\(orca.terminadas) sessões terminaram · \(orca.perguntas) perguntas abertas",
                        "\(orca.terminadas) sessions finished · \(orca.perguntas) open questions"))
                }
            }
            if !resumo.entregas.isEmpty {
                bloco(tr("Entregas desde ontem (\(resumo.entregas.count))", "Delivered since yesterday (\(resumo.entregas.count))"), .entregas) {
                    ForEach(Array(resumo.entregas.prefix(3).enumerated()), id: \.offset) { _, t in linha(t) }
                }
            }
            if let cota = resumo.cota {
                bloco(tr("Cota", "Quota"), .contas) {
                    linha(tr(
                        "5 h: \(porcento(cota.cincoHoras)) · semana: \(porcento(cota.semana))",
                        "5 h: \(porcento(cota.cincoHoras)) · week: \(porcento(cota.semana))"))
                }
            }
            Button(tr("Dispensar", "Dismiss")) { agir(aoDispensar) }
                .buttonStyle(BotaoContorno(altura: 26))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Paleta.cartao, in: RoundedRectangle(cornerRadius: 12))
    }

    private func porcento(_ uso: Double?) -> String { uso.map { "\(Int($0.rounded()))%" } ?? "—" }

    private func linha(_ texto: String) -> some View {
        Text(texto).font(.system(size: 12)).foregroundStyle(Paleta.texto).lineLimit(1).truncationMode(.tail)
    }

    /// Um bloco clicável inteiro: título e linhas; leva ao destino.
    private func bloco(_ titulo: String, _ destino: DestinoDoResumo, @ViewBuilder _ conteudo: () -> some View) -> some View {
        Button { agir { aoIr(destino) } } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(titulo).font(.system(size: 11)).foregroundStyle(Paleta.secundario)
                conteudo()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    private func agir(_ acao: () -> Void) {
        guard aceitaClique(agora: Date(), ultimaMudanca: mudouEm) else { return }
        acao()
    }
}
