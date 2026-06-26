//
//  TileFaceArtist.swift
//  LonVault
//
//  Turns a mahjong face into a flat UIImage so SceneKit can paint it onto the
//  top of a tile box. No art assets — everything is system-font glyphs and
//  emoji drawn into a bitmap. This is the "UILabel -> UIImage -> SCNMaterial"
//  pipeline the design calls for, done with a graphics renderer for crispness.
//

import UIKit

/// Draws tile faces and the tile back into textures, with a small cache so we
/// are not re-rendering the same face on every reveal.
final class TileFaceArtist {

    static let shared = TileFaceArtist()
    private var cache: [String: UIImage] = [:]

    private let side: CGFloat = 256

    // MARK: - Public

    /// The face shown before a tile is revealed.
    func backTexture() -> UIImage {
        textured(key: "back") { ctx, rect in
            self.fillRoundedTile(in: rect, top: UIColor(red: 0.12, green: 0.30, blue: 0.45, alpha: 1.0),
                                 bottom: UIColor(red: 0.06, green: 0.18, blue: 0.30, alpha: 1.0))
            self.drawGlyph("🩵", in: rect, fontFraction: 0.34, dy: 0)
            self.drawBorder(in: rect, color: UIColor(white: 1, alpha: 0.18))
        }
    }

    /// The face shown once a normal tile is turned over, including the
    /// dragon-mark hazard hint along the bottom.
    func faceTexture(for tile: MahjongTile, hazardHint: Int) -> UIImage {
        let key = "face-\(tile.suit)-\(tile.value)-h\(hazardHint)"
        return textured(key: key) { ctx, rect in
            self.fillRoundedTile(in: rect, top: UIColor(white: 0.99, alpha: 1),
                                 bottom: UIColor(red: 0.93, green: 0.95, blue: 0.97, alpha: 1))
            self.drawGlyph(tile.glyph, in: rect, fontFraction: 0.46, dy: -rect.height * 0.08, color: self.tint(for: tile.suit))
            self.drawCaption(tile.caption, in: rect)
            if hazardHint > 0 {
                self.drawHazardMarks(hazardHint, in: rect)
            }
            self.drawBorder(in: rect, color: UIColor(white: 0, alpha: 0.10))
        }
    }

    /// A sealed chest face.
    func chestTexture(opened: Bool) -> UIImage {
        textured(key: opened ? "chest-open" : "chest") { ctx, rect in
            self.fillRoundedTile(in: rect, top: UIColor(red: 0.20, green: 0.14, blue: 0.06, alpha: 1),
                                 bottom: UIColor(red: 0.12, green: 0.08, blue: 0.03, alpha: 1))
            self.drawGlyph(opened ? "📭" : "📦", in: rect, fontFraction: 0.5, dy: -rect.height * 0.04)
            self.drawCaption(opened ? "Opened" : "Chest", in: rect, color: UIColor(white: 1, alpha: 0.85))
            self.drawBorder(in: rect, color: UIColor(red: 0.85, green: 0.7, blue: 0.3, alpha: 0.9))
        }
    }

    /// The hidden Dragon Vault entrance face.
    func vaultTexture() -> UIImage {
        textured(key: "vault") { ctx, rect in
            self.fillRoundedTile(in: rect, top: UIColor(red: 0.45, green: 0.10, blue: 0.12, alpha: 1),
                                 bottom: UIColor(red: 0.25, green: 0.04, blue: 0.06, alpha: 1))
            self.drawGlyph("🐉", in: rect, fontFraction: 0.5, dy: -rect.height * 0.04)
            self.drawCaption("Vault", in: rect, color: UIColor(red: 1, green: 0.85, blue: 0.4, alpha: 1))
            self.drawBorder(in: rect, color: UIColor(red: 1, green: 0.8, blue: 0.3, alpha: 1))
        }
    }

    /// The thin sides of the tile box.
    func edgeColor() -> UIColor {
        UIColor(red: 0.82, green: 0.86, blue: 0.90, alpha: 1)
    }

    // MARK: - Drawing primitives

    private func textured(key: String, _ draw: @escaping (CGContext, CGRect) -> Void) -> UIImage {
        if let cached = cache[key] { return cached }
        let size = CGSize(width: side, height: side)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { rendererContext in
            let ctx = rendererContext.cgContext
            let rect = CGRect(origin: .zero, size: size)
            draw(ctx, rect)
        }
        cache[key] = image
        return image
    }

    private func fillRoundedTile(in rect: CGRect, top: UIColor, bottom: UIColor) {
        let inset = rect.insetBy(dx: rect.width * 0.04, dy: rect.height * 0.04)
        let path = UIBezierPath(roundedRect: inset, cornerRadius: rect.width * 0.12)
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        ctx.saveGState()
        path.addClip()
        let colors = [top.cgColor, bottom.cgColor] as CFArray
        let space = CGColorSpaceCreateDeviceRGB()
        if let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0, 1]) {
            ctx.drawLinearGradient(gradient,
                                   start: CGPoint(x: inset.midX, y: inset.minY),
                                   end: CGPoint(x: inset.midX, y: inset.maxY),
                                   options: [])
        }
        ctx.restoreGState()
    }

    private func drawBorder(in rect: CGRect, color: UIColor) {
        let inset = rect.insetBy(dx: rect.width * 0.04, dy: rect.height * 0.04)
        let path = UIBezierPath(roundedRect: inset, cornerRadius: rect.width * 0.12)
        path.lineWidth = rect.width * 0.02
        color.setStroke()
        path.stroke()
    }

    private func drawGlyph(_ glyph: String, in rect: CGRect, fontFraction: CGFloat, dy: CGFloat, color: UIColor = .black) {
        let font = UIFont.systemFont(ofSize: rect.height * fontFraction)
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .paragraphStyle: style,
            .foregroundColor: color
        ]
        let text = glyph as NSString
        let textSize = text.size(withAttributes: attrs)
        let origin = CGPoint(x: rect.midX - textSize.width / 2,
                             y: rect.midY - textSize.height / 2 + dy)
        text.draw(at: origin, withAttributes: attrs)
    }

    private func drawCaption(_ caption: String, in rect: CGRect, color: UIColor = UIColor(white: 0.25, alpha: 1)) {
        let font = UIFont.systemFont(ofSize: rect.height * 0.085, weight: .semibold)
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .paragraphStyle: style,
            .foregroundColor: color
        ]
        let text = caption as NSString
        let textSize = text.size(withAttributes: attrs)
        text.draw(at: CGPoint(x: rect.midX - textSize.width / 2, y: rect.height * 0.62),
                  withAttributes: attrs)
    }

    /// The minesweeper hint, drawn as 1..N dragon marks instead of a digit.
    private func drawHazardMarks(_ count: Int, in rect: CGRect) {
        let shown = min(count, 8)
        let mark = "🐉"
        let font = UIFont.systemFont(ofSize: rect.height * 0.085)
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .paragraphStyle: style]
        let text = String(repeating: mark, count: shown) as NSString
        let textSize = text.size(withAttributes: attrs)
        let maxWidth = rect.width * 0.9
        if textSize.width <= maxWidth {
            text.draw(at: CGPoint(x: rect.midX - textSize.width / 2, y: rect.height * 0.80),
                      withAttributes: attrs)
        } else {
            // Fall back to "🐉xN" when too many to fit.
            let compact = "🐉×\(count)" as NSString
            let cs = compact.size(withAttributes: attrs)
            compact.draw(at: CGPoint(x: rect.midX - cs.width / 2, y: rect.height * 0.80),
                         withAttributes: attrs)
        }
    }

    private func tint(for suit: TileSuit) -> UIColor {
        switch suit {
        case .character: return UIColor(red: 0.10, green: 0.10, blue: 0.12, alpha: 1)
        case .bamboo:    return UIColor(red: 0.10, green: 0.45, blue: 0.20, alpha: 1)
        case .dot:       return UIColor(red: 0.55, green: 0.10, blue: 0.10, alpha: 1)
        case .wind:      return UIColor(red: 0.15, green: 0.25, blue: 0.55, alpha: 1)
        case .dragon:    return UIColor(red: 0.55, green: 0.10, blue: 0.12, alpha: 1)
        }
    }
}
