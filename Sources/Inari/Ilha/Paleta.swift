import SwiftUI

/// Cores da ilha (valores do desenho aprovado).
enum Paleta {
    static let laranja = Color(hex: 0xF47B20)
    static let preto = Color.black
    static let cartao = Color(hex: 0x161514)
    static let texto = Color(hex: 0xF5F5F4)
    static let secundario = Color(hex: 0xA8A29E)
    static let trilho = Color(hex: 0x2E2B28)
    static let contorno = Color(hex: 0x57534E)
    static let sobreLaranja = Color(hex: 0x141210)
    static let vermelho = Color(hex: 0xF87171)
    /// Cápsula da aba ativa no topo da ilha.
    static let capsulaDaAba = Color(hex: 0x262422)
    // Redesenho (INA-F71): laranja só para atenção e ação; brasa é o fundo do que espera você.
    /// Superfície acima do cartão: pílulas, chips, cartão em uso.
    static let elevada = Color(hex: 0x211F1D)
    static let bordaElevada = Color(hex: 0x3A3633)
    static let brasa = Color(hex: 0x2A1A0D)
    static let bordaBrasa = Color(hex: 0x5C3412)
    static let laranjaClaro = Color(hex: 0xFDBA74)
    /// Entregue.
    static let salvia = Color(hex: 0x86EFAC)
    static let textoSuave = Color(hex: 0xD6D3D1)
    /// Disco atrás da raposinha no palco.
    static let discoDoPalco = Color(hex: 0x141210)
}

extension Color {
    fileprivate init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255)
    }
}

/// Botão principal: cápsula cheia, texto 12 negrito. Compacto = altura 26.
struct BotaoCheio: ButtonStyle {
    let altura: CGFloat
    var fundo = Paleta.laranja
    var cor = Paleta.sobreLaranja

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(cor)
            .padding(.horizontal, altura <= 26 ? 11 : 14)
            .frame(height: altura)
            .background(fundo, in: Capsule())
            .modifier(EstadoDoBotao(pressionado: configuration.isPressed))
    }
}

/// Botão secundário: cápsula com contorno de 1,5, texto 12 semibold.
struct BotaoContorno: ButtonStyle {
    let altura: CGFloat
    var borda = Paleta.contorno
    var cor = Paleta.texto

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(cor)
            .padding(.horizontal, altura <= 26 ? 10 : 12)
            .frame(height: altura)
            .overlay(Capsule().strokeBorder(borda, lineWidth: 1.5))
            .contentShape(Capsule())
            .modifier(EstadoDoBotao(pressionado: configuration.isPressed))
    }
}

/// Apaga o botão desligado (o estilo próprio não herda o visual de `.disabled`) e escurece o pressionado.
private struct EstadoDoBotao: ViewModifier {
    let pressionado: Bool
    @Environment(\.isEnabled) private var habilitado

    func body(content: Content) -> some View {
        content.opacity(habilitado ? (pressionado ? 0.75 : 1) : 0.4)
    }
}
