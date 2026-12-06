import Foundation
import InariNucleo
import SwiftUI
import Testing
@testable import Inari

/// Renderiza as telas reais da ilha com dados fictícios para o README (INA-F96).
/// Só roda com `INARI_VITRINE=<pasta de saída>`; sem a variável, sai sem fazer nada.
/// Regerar: `INARI_VITRINE="$PWD/docs/imagens/readme" swift test --filter VitrineDoReadme`.
@MainActor
struct VitrineDoReadmeTests {
    private static let pasta = ProcessInfo.processInfo.environment["INARI_VITRINE"]
    private static let larguraDoCartao: CGFloat = 520
    private static let escala: CGFloat = 2
    private static let pastaFicticia = "/Users/you/projects/my-app"

    @Test func ilhaComCartoes() throws {
        guard let pasta = Self.pasta else { return }
        let permissao = EventoDeHook(
            nome: "PermissionRequest", sessao: "a3f9c1", pasta: Self.pastaFicticia, ferramenta: "Bash",
            entrada: .objeto([
                "command": .texto("npm test -- --watch=false"),
                "description": .texto("Run the test suite"),
            ]))
        let opcoes: [ValorJSON] = [
            .objeto(["label": .texto("Postgres"), "description": .texto("Relational, already in the stack")]),
            .objeto(["label": .texto("SQLite"), "description": .texto("One file, no server")]),
        ]
        let pergunta = EventoDeHook(
            nome: "PreToolUse", sessao: "7be204", pasta: Self.pastaFicticia, ferramenta: "AskUserQuestion",
            entrada: .objeto([
                "questions": .lista([
                    .objeto([
                        "question": .texto("Which database should the API use?"),
                        "header": .texto("Database"),
                        "multiSelect": .booleano(false),
                        "options": .lista(opcoes),
                    ])
                ])
            ]))
        try IdiomaDoApp.$forcado.withValue(.ingles) {
            let vista = VStack(spacing: 10) {
                cartao(permissao, tipo: .permissao)
                cartao(pergunta, tipo: .pergunta)
            }
            .padding(14)
            .background(Color.black, in: UnevenRoundedRectangle(bottomLeadingRadius: 26, bottomTrailingRadius: 26))
            try salvar(vista, em: pasta, nome: "ilha-cartoes.png")
        }
    }

    @Test func pilula() throws {
        guard let pasta = Self.pasta else { return }
        let cota = CotaDaBarra(uso: 62, noLimite: false, texto: "62%", dica: "")
        let largura: CGFloat = 360
        try IdiomaDoApp.$forcado.withValue(.ingles) {
            let vista = DireitaDaPilula(
                titulo: "Allow Bash · my-app", avisos: 2, cota: cota, largura: largura, notch: 0,
                gatilho: 0, reduzirMovimento: true)
                .frame(width: largura, height: 32)
                .background(Color.black, in: UnevenRoundedRectangle(bottomLeadingRadius: 14, bottomTrailingRadius: 14))
            try salvar(vista, em: pasta, nome: "pilula.png")
        }
    }

    private func cartao(_ evento: EventoDeHook, tipo: Pendencia.Tipo) -> some View {
        let pendencia = Pendencia(
            id: UUID(), tipo: tipo, sessao: evento.sessao, sessaoDoApp: nil, pasta: evento.pasta,
            evento: evento, criadaEm: Date(), expiraEm: Date().addingTimeInterval(115))
        return CartaoView(pendencia: pendencia, aoAgir: { _, _ in })
            .frame(width: Self.larguraDoCartao)
    }

    private func salvar(_ vista: some View, em pasta: String, nome: String) throws {
        let renderizador = ImageRenderer(
            content: vista.environment(\.locale, Locale(identifier: "en")).environment(\.colorScheme, .dark))
        renderizador.scale = Self.escala
        let imagem = try #require(renderizador.nsImage)
        let tiff = try #require(imagem.tiffRepresentation)
        let dados = try #require(NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]))
        try FileManager.default.createDirectory(atPath: pasta, withIntermediateDirectories: true)
        try dados.write(to: URL(fileURLWithPath: pasta).appendingPathComponent(nome))
    }
}
