import InariNucleo
import SwiftUI

/// Aba Uso da ilha (INA-F73): CPU e memória do computador e os grupos que mais pesam.
struct UsoDoComputadorView: View {
    let modelo: ModeloDeUso

    private var cabecalho: String {
        guard let u = modelo.amostra, u.erro == nil else { return tr("Uso do computador", "Computer usage") }
        return tr(
            "Uso do computador · CPU \(textoDePorcento(u.cpu)) · memória \(textoDeBytes(u.memoria)) de \(textoDeBytes(u.memoriaTotal))",
            "Computer usage · CPU \(textoDePorcento(u.cpu)) · memory \(textoDeBytes(u.memoria)) of \(textoDeBytes(u.memoriaTotal))")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(cabecalho).font(.system(size: 12)).foregroundStyle(Paleta.secundario).lineLimit(1)
            conteudo
        }
        .padding(.horizontal, 12)
    }

    @ViewBuilder private var conteudo: some View {
        if let u = modelo.amostra {
            if let erro = u.erro {
                Text(tr("Não deu para ler os processos: \(erro)", "Could not read the processes: \(erro)")).font(.system(size: 12)).foregroundStyle(Paleta.laranja)
            } else {
                let maior = max(u.grupos.map(\.cpu).max() ?? 0, 1)
                let mostrados = Array(u.grupos.prefix(8))
                ForEach(mostrados) { g in linha(g, maior: maior) }
                if u.grupos.count > 8 {
                    Text((u.grupos.count - 8 == 1 ? tr("mais 1 grupo", "1 more group") : tr("mais \(u.grupos.count - 8) grupos", "\(u.grupos.count - 8) more groups"))).font(.system(size: 11)).foregroundStyle(Paleta.secundario)
                }
            }
        } else {
            Text(tr("Medindo…", "Measuring…")).font(.system(size: 12)).foregroundStyle(Paleta.secundario)
        }
    }

    private func linha(_ g: GrupoDeUso, maior: Double) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                Text(g.codigo.map { "\($0) · \(g.nome)" } ?? g.nome).font(.system(size: 12)).foregroundStyle(Paleta.texto)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text("\(textoDePorcento(g.cpu)) · \(textoDeBytes(g.memoria))")
                    .font(.system(size: 11)).foregroundStyle(Paleta.secundario)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Paleta.preto)
                    Capsule().fill(Paleta.laranja).frame(width: max(2, geo.size.width * min(1, g.cpu / maior)))
                }
            }
            .frame(height: 4)
            if let t = trabalhos(g) {
                Text(t).font(.system(size: 11)).foregroundStyle(Paleta.secundario).lineLimit(2)
            }
        }
    }

    private func trabalhos(_ g: GrupoDeUso) -> String? {
        let lista = g.trabalhos.isEmpty ? (g.principal.map { [$0] } ?? []) : g.trabalhos
        guard !lista.isEmpty else { return nil }
        return lista.map { tr("\(rotuloDoTipo($0.tipo)) há \(duracaoLegivel(TimeInterval($0.segundos)))", "\(rotuloDoTipo($0.tipo)) \(duracaoLegivel(TimeInterval($0.segundos))) ago") }.joined(separator: " · ")
    }
}

/// O tipo de trabalho é uma chave do núcleo (comparada lá); o rótulo se traduz aqui, na hora de desenhar.
private func rotuloDoTipo(_ tipo: String) -> String {
    switch tipo {
    case "teste": tr("teste", "test")
    case "sessão do Claude": tr("sessão do Claude", "Claude session")
    case "dev server": tr("servidor de desenvolvimento", "dev server")
    case "build": tr("compilação", "build")
    case "docker": "Docker"
    default: tipo
    }
}
