// Gera o AppIcon.icns do Inari: raposinha em repouso sobre o "squircle" preto da ilha.
// Uso: swift scripts/icone/gerar-icone.swift <arte.png> <saida.icns>
import AppKit
import Foundation

let lado: CGFloat = 1024
let corpo: CGFloat = 824 // grade de ícone do macOS: 100 pt de margem em volta
let raio: CGFloat = 185
// A raposinha ocupa ~87% da largura do corpo e a base dela encosta na borda de baixo.
// Medidas da arte (1024 × 1024): pixels opacos de x 123 a 851 e de y 116 a 814 (a partir do topo).
let esquerdaDaArte: CGFloat = 123
let direitaDaArte: CGFloat = 851
let baseDaArte: CGFloat = 815 // primeira linha abaixo da raposinha, a partir do topo
let larguraDesejada: CGFloat = corpo * 0.87
let escalaDaArte: CGFloat = larguraDesejada / (direitaDaArte - esquerdaDaArte + 1)

let argumentos = CommandLine.arguments
guard argumentos.count == 3, let arte = NSImage(contentsOfFile: argumentos[1]) else {
    FileHandle.standardError.write(Data("uso: gerar-icone.swift <arte.png> <saida.icns>\n".utf8))
    exit(2)
}
let saida = URL(fileURLWithPath: argumentos[2])

func desenhar(em tamanho: Int) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: tamanho, pixelsHigh: tamanho, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let escala = CGFloat(tamanho) / lado
    let transformacao = NSAffineTransform()
    transformacao.scale(by: escala)
    transformacao.concat()

    let margem = (lado - corpo) / 2
    let caixa = NSRect(x: margem, y: margem, width: corpo, height: corpo)
    let forma = NSBezierPath(roundedRect: caixa, xRadius: raio, yRadius: raio)

    let sombra = NSShadow()
    sombra.shadowColor = NSColor.black.withAlphaComponent(0.35)
    sombra.shadowBlurRadius = 20
    sombra.shadowOffset = NSSize(width: 0, height: -8)
    NSGraphicsContext.saveGraphicsState()
    sombra.set()
    NSColor.black.setFill()
    forma.fill()
    NSGraphicsContext.restoreGraphicsState()

    let fundo = NSGradient(
        starting: NSColor(srgbRed: 0x2A / 255, green: 0x27 / 255, blue: 0x25 / 255, alpha: 1),
        ending: NSColor(srgbRed: 0x0B / 255, green: 0x0A / 255, blue: 0x0A / 255, alpha: 1))!
    fundo.draw(in: forma, angle: -90)

    NSGraphicsContext.saveGraphicsState()
    forma.addClip()
    let ladoDaArte = lado * escalaDaArte
    let centroDaArteX = (esquerdaDaArte + direitaDaArte + 1) / 2 * escalaDaArte
    let destino = NSRect(
        x: lado / 2 - centroDaArteX, y: margem - (lado - baseDaArte) * escalaDaArte,
        width: ladoDaArte, height: ladoDaArte)
    arte.draw(in: destino, from: .zero, operation: .sourceOver, fraction: 1)
    NSGraphicsContext.restoreGraphicsState()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let pasta = FileManager.default.temporaryDirectory.appendingPathComponent("Inari-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: pasta) }

for base in [16, 32, 128, 256, 512] {
    try desenhar(em: base).write(to: pasta.appendingPathComponent("icon_\(base)x\(base).png"))
    try desenhar(em: base * 2).write(to: pasta.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", pasta.path, "-o", saida.path]
try iconutil.run()
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else { exit(iconutil.terminationStatus) }
print(saida.path)
