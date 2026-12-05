import InariNucleo
import SwiftUI

/// Raiz de janela: passa o `locale` do idioma em uso às telas (datas, números) e redesenha na troca.
struct ComIdioma<Conteudo: View>: View {
    @ViewBuilder let conteudo: () -> Conteudo

    var body: some View {
        conteudo().environment(\.locale, IdiomaDoApp.atual.idioma.locale)
    }
}

enum AplicadorDeIdioma {
    /// Aplica a escolha dos Ajustes: o app troca na hora, e os textos do próprio macOS na próxima abertura.
    static func aplicar(_ preferencia: PreferenciaDeIdioma) {
        let idioma = preferencia.efetivo()
        IdiomaDoApp.atual.idioma = idioma
        if preferencia == .automatico {
            UserDefaults.standard.removeObject(forKey: chaveDoSistema)
        } else {
            UserDefaults.standard.set([idioma.codigo], forKey: chaveDoSistema)
        }
    }

    /// Antes de qualquer tela: lê a escolha gravada nos ajustes (`ModeloDoApp` grava em `inari.ajustes`).
    static func aplicarGravado() {
        let ajustes = UserDefaults.standard.data(forKey: "inari.ajustes")
            .flatMap { try? JSONDecoder().decode(AjustesDoInari.self, from: $0) } ?? AjustesDoInari()
        IdiomaDoApp.atual.idioma = ajustes.idioma.efetivo()
    }

    private static let chaveDoSistema = "AppleLanguages"
}
