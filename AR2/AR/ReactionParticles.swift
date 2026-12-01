//
//  ReactionParticles.swift
//  AR2
//

import RealityKit
import UIKit
import os

/// Tekstur partikel bergambar (emoji) untuk efek jurus. Digambar dari kode saat pertama dipakai,
/// lalu disimpan, jadi tidak ada aset gambar baru.
enum ReactionParticles {
    private static var cache: [String: TextureResource] = [:]
    private static let side: CGFloat = 64

    static func texture(for symbol: String) -> TextureResource? {
        if let cached = cache[symbol] { return cached }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            let text = NSAttributedString(string: symbol, attributes: [.font: UIFont.systemFont(ofSize: side * 0.8)])
            let size = text.size()
            text.draw(at: CGPoint(x: (side - size.width) / 2, y: (side - size.height) / 2))
        }
        guard let cgImage = image.cgImage else { return nil }
        do {
            let texture = try TextureResource(image: cgImage, options: .init(semantic: .color))
            cache[symbol] = texture
            return texture
        } catch {
            Logger.ar.error("Gagal membuat tekstur partikel '\(symbol)': \(error.localizedDescription)")
            return nil
        }
    }
}
