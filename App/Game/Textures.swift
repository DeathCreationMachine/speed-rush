import UIKit

/// Procedural textures drawn once with Core Graphics (no external art needed for road, sky, glow, particles).
@MainActor
enum Textures {
    static let radialGlow: UIImage = radial(size: 128, inner: UIColor(white: 1, alpha: 0.9), outer: UIColor(white: 1, alpha: 0))
    static let particle: UIImage = radial(size: 64, inner: UIColor(white: 1, alpha: 1), outer: UIColor(white: 1, alpha: 0))
    static let spark: UIImage = {
        let s = CGSize(width: 16, height: 64)
        return UIGraphicsImageRenderer(size: s).image { ctx in
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(white: 1, alpha: 0).cgColor, UIColor.white.cgColor, UIColor(white: 1, alpha: 0).cgColor] as CFArray, locations: [0, 0.5, 1])!
            ctx.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: s.height), options: [])
        }
    }()

    static func radial(size: CGFloat, inner: UIColor, outer: UIColor) -> UIImage {
        let s = CGSize(width: size, height: size)
        return UIGraphicsImageRenderer(size: s).image { ctx in
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [inner.cgColor, outer.cgColor] as CFArray, locations: [0, 1])!
            ctx.cgContext.drawRadialGradient(g, startCenter: CGPoint(x: size / 2, y: size / 2), startRadius: 0, endCenter: CGPoint(x: size / 2, y: size / 2), endRadius: size / 2, options: [])
        }
    }

    /// Equirectangular sky (horizon at the vertical centre) with optional sun glow, stars and a far silhouette band.
    static func sky(top: UIColor, horizon: UIColor, bottom: UIColor, sun: UIColor? = nil, sunY: CGFloat = 0.42, stars: Bool = false,
                    far: UIColor? = nil, farHaze: UIColor? = nil, jagged: CGFloat = 0.6, skyline: Bool = false) -> UIImage {
        let base = skyGradient(top: top, horizon: horizon, bottom: bottom, sun: sun, sunY: sunY, stars: stars)
        guard let far, let farHaze else { return base }
        let size = CGSize(width: 1024, height: 512)
        let band = silhouette(color: far, haze: farHaze, jagged: jagged, skyline: skyline, seed: skyline ? 7 : 3)
        return UIGraphicsImageRenderer(size: size).image { _ in
            base.draw(in: CGRect(origin: .zero, size: size))
            // band sits on the horizon line, ~10 degrees tall
            band.draw(in: CGRect(x: 0, y: size.height * 0.5 - 30, width: size.width, height: 34))
            // fill just below the horizon so there is no gap under the silhouettes
            far.setFill(); UIRectFill(CGRect(x: 0, y: size.height * 0.5 + 3, width: size.width, height: size.height * 0.5))
        }
    }

    static func skyGradient(top: UIColor, horizon: UIColor, bottom: UIColor, sun: UIColor?, sunY: CGFloat, stars: Bool) -> UIImage {
        let s = CGSize(width: 64, height: 512)
        return UIGraphicsImageRenderer(size: s).image { ctx in
            let c = ctx.cgContext
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [top.cgColor, horizon.cgColor, bottom.cgColor] as CFArray, locations: [0, 0.5, 1])!
            c.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: s.height), options: [])
            if let sun {
                let y = s.height * sunY
                let sg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [sun.withAlphaComponent(0.9).cgColor, sun.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1])!
                c.drawRadialGradient(sg, startCenter: CGPoint(x: 32, y: y), startRadius: 0, endCenter: CGPoint(x: 32, y: y), endRadius: 70, options: [])
            }
            if stars {
                var rng = SystemRandomNumberGenerator()
                for _ in 0..<60 {
                    let x = CGFloat.random(in: 0..<64, using: &rng), y = CGFloat.random(in: 0..<200, using: &rng)
                    c.setFillColor(UIColor(white: 1, alpha: CGFloat.random(in: 0.2...0.7, using: &rng)).cgColor)
                    c.fill(CGRect(x: x, y: y, width: 1, height: 1))
                }
            }
        }
    }

    /// Asphalt with lane markings. Covers 24 m of road (two 12 m dash cycles); width = road width.
    static func road(lanes: Int, wet: Bool, tint: UIColor, lineColor: UIColor = .white) -> UIImage {
        let w: CGFloat = 512, h: CGFloat = 512
        return UIGraphicsImageRenderer(size: CGSize(width: w, height: h)).image { ctx in
            let c = ctx.cgContext
            tint.setFill(); c.fill(CGRect(x: 0, y: 0, width: w, height: h))
            var rng = SeededNoise(seed: 11)
            for _ in 0..<5000 {
                let x = rng.next() * w, y = rng.next() * h
                let v = rng.next()
                c.setFillColor(UIColor(white: v > 0.5 ? 1 : 0, alpha: 0.05 + 0.05 * rng.next()).cgColor)
                c.fill(CGRect(x: x, y: y, width: 2, height: 2))
            }
            // tyre wear bands in each lane
            let shoulder = w * (1.5 / 17.4)
            let laneW = (w - 2 * shoulder) / CGFloat(lanes)
            for i in 0..<lanes {
                for off in [0.3, 0.7] {
                    let x = shoulder + laneW * (CGFloat(i) + CGFloat(off))
                    c.setFillColor(UIColor(white: 0, alpha: wet ? 0.10 : 0.07).cgColor)
                    c.fill(CGRect(x: x - 9, y: 0, width: 18, height: h))
                }
            }
            // shoulders slightly lighter
            c.setFillColor(UIColor(white: 1, alpha: 0.035).cgColor)
            c.fill(CGRect(x: 0, y: 0, width: shoulder, height: h)); c.fill(CGRect(x: w - shoulder, y: 0, width: shoulder, height: h))
            // solid edge lines
            lineColor.withAlphaComponent(0.92).setFill()
            c.fill(CGRect(x: shoulder - 7, y: 0, width: 7, height: h))
            c.fill(CGRect(x: w - shoulder, y: 0, width: 7, height: h))
            // dashed lane lines: 6 m dash / 6 m gap => 2 cycles over 24 m
            for i in 1..<lanes {
                let x = shoulder + laneW * CGFloat(i)
                for k in 0..<2 {
                    let y0 = h * CGFloat(k) / 2
                    c.fill(CGRect(x: x - 4, y: y0, width: 8, height: h / 4))
                }
            }
        }
    }

    static func ground(base: UIColor, speck: UIColor, density: Int = 2500, stripes: Bool = false) -> UIImage {
        let w: CGFloat = 256
        return UIGraphicsImageRenderer(size: CGSize(width: w, height: w)).image { ctx in
            let c = ctx.cgContext
            base.setFill(); c.fill(CGRect(x: 0, y: 0, width: w, height: w))
            var rng = SeededNoise(seed: 5)
            for _ in 0..<density {
                let x = rng.next() * w, y = rng.next() * w, r = 1 + rng.next() * 3
                c.setFillColor(speck.withAlphaComponent(0.08 + 0.18 * rng.next()).cgColor)
                c.fillEllipse(in: CGRect(x: x, y: y, width: r, height: r))
            }
            if stripes {
                c.setFillColor(UIColor(white: 1, alpha: 0.05).cgColor)
                for i in stride(from: 0, to: Int(w), by: 32) { c.fill(CGRect(x: 0, y: CGFloat(i), width: w, height: 10)) }
            }
        }
    }

    /// Guard rail face with posts every 4 m (texture spans 8 m).
    static let rail: UIImage = {
        let w: CGFloat = 64, h: CGFloat = 256
        return UIGraphicsImageRenderer(size: CGSize(width: w, height: h)).image { ctx in
            let c = ctx.cgContext
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(white: 0.85, alpha: 1).cgColor, UIColor(white: 0.55, alpha: 1).cgColor, UIColor(white: 0.8, alpha: 1).cgColor] as CFArray, locations: [0, 0.5, 1])!
            c.drawLinearGradient(g, start: .zero, end: CGPoint(x: w, y: 0), options: [])
            c.setFillColor(UIColor(white: 0.25, alpha: 1).cgColor)
            for k in 0..<2 { c.fill(CGRect(x: 0, y: h * CGFloat(k) / 2, width: w, height: 10)) }
        }
    }()

    /// Night skyscraper facade with lit windows (neon city).
    static func windows(lit: UIColor, base: UIColor, seed: UInt64) -> UIImage {
        let w: CGFloat = 128, h: CGFloat = 256
        return UIGraphicsImageRenderer(size: CGSize(width: w, height: h)).image { ctx in
            let c = ctx.cgContext
            base.setFill(); c.fill(CGRect(x: 0, y: 0, width: w, height: h))
            var rng = SeededNoise(seed: seed)
            for row in 0..<24 { for col in 0..<8 {
                let on = rng.next() > 0.45
                c.setFillColor((on ? lit.withAlphaComponent(0.55 + 0.45 * rng.next()) : UIColor(white: 0.05, alpha: 1)).cgColor)
                c.fill(CGRect(x: CGFloat(col) * 16 + 3, y: CGFloat(row) * 10.6 + 2, width: 10, height: 6))
            } }
        }
    }

    /// Distant mountain / skyline silhouette strip for the far backdrop.
    static func silhouette(color: UIColor, haze: UIColor, jagged: CGFloat, skyline: Bool, seed: UInt64) -> UIImage {
        let w: CGFloat = 1024, h: CGFloat = 256
        return UIGraphicsImageRenderer(size: CGSize(width: w, height: h)).image { ctx in
            let c = ctx.cgContext
            var rng = SeededNoise(seed: seed)
            for layer in 0..<2 {
                let path = UIBezierPath()
                path.move(to: CGPoint(x: 0, y: h))
                var x: CGFloat = 0
                var y = h * (layer == 0 ? 0.35 : 0.55)
                while x <= w {
                    if skyline {
                        let bw = 14 + rng.next() * 40
                        let top = h * (0.15 + rng.next() * (layer == 0 ? 0.45 : 0.35)) + CGFloat(layer) * 40
                        path.addLine(to: CGPoint(x: x, y: top)); path.addLine(to: CGPoint(x: x + bw, y: top))
                        x += bw
                    } else {
                        y = max(h * 0.08, min(h * 0.8, y + (rng.next() - 0.5) * jagged * 60))
                        path.addLine(to: CGPoint(x: x, y: y + CGFloat(layer) * 30))
                        x += 8 + rng.next() * 18
                    }
                }
                path.addLine(to: CGPoint(x: w, y: h)); path.close()
                c.setFillColor((layer == 0 ? haze : color).cgColor)
                c.addPath(path.cgPath); c.fillPath()
            }
        }
    }
}

struct SeededNoise {
    var s: UInt64
    init(seed: UInt64) { s = seed &* 0x9E3779B97F4A7C15 | 1 }
    mutating func next() -> CGFloat {
        s ^= s << 13; s ^= s >> 7; s ^= s << 17
        return CGFloat(s % 10_000) / 10_000
    }
}
