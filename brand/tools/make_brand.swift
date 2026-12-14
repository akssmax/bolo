// Renders every Bolo brand asset (SVG + PNG + PDF) into ~/bolo/brand.
// Run from anywhere: swift brand/tools/make_brand.swift   (or brand/tools/build.sh, which also builds the .icns)
//
// One source of truth: the mark and the wordmark are built here as CGPaths in a y-down space,
// then written both as SVG path data and drawn with CoreGraphics for the rasters.
import AppKit
import CoreGraphics
import CoreText

let brand = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
func out(_ rel: String) -> URL {
    let u = brand.appendingPathComponent(rel)
    try! FileManager.default.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
    return u
}

// MARK: - Palette (from design/project/Main.dc.html)
enum C {
    static let navy = "#13235e", deep = "#1d4f8f", sea = "#2a7fa8"
    static let orange = "#ff8a4c", teal = "#5fd6c8", violet = "#8f6bff", blue = "#0a84ff"
    static let ink = "#0b1433", white = "#ffffff", black = "#000000", mist = "#f4f7fc"
}
func cg(_ hex: String, _ a: CGFloat = 1) -> CGColor {
    var v: UInt64 = 0; Scanner(string: String(hex.dropFirst())).scanHexInt64(&v)
    return CGColor(srgbRed: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: a)
}

// MARK: - Paths and paint
func rr(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> CGPath {
    CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: min(r, w / 2), cornerHeight: min(r, h / 2), transform: nil)
}
func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) -> CGPath { CGPath(ellipseIn: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r), transform: nil) }
func moved(_ p: CGPath, _ dx: CGFloat, _ dy: CGFloat, _ s: CGFloat = 1) -> CGPath {
    var t = CGAffineTransform(translationX: dx, y: dy).scaledBy(x: s, y: s); return p.copy(using: &t)!
}
/// Continuous-corner tile (superellipse, n = 5), close to Apple's icon shape.
func squircle(_ r: CGRect, n: CGFloat = 5, steps: Int = 720) -> CGPath {
    let p = CGMutablePath(), a = r.width / 2, b = r.height / 2
    for i in 0..<steps {
        let t = CGFloat(i) / CGFloat(steps) * 2 * .pi, c = cos(t), s = sin(t)
        let pt = CGPoint(x: r.midX + a * copysign(pow(abs(c), 2 / n), c), y: r.midY + b * copysign(pow(abs(s), 2 / n), s))
        i == 0 ? p.move(to: pt) : p.addLine(to: pt)
    }
    p.closeSubpath(); return p
}

enum Paint {
    case solid(String, CGFloat)
    case linear([(CGFloat, String, CGFloat)], CGPoint, CGPoint)
    case radial([(CGFloat, String, CGFloat)], CGPoint, CGFloat)
}
struct El { var path: CGPath; var paint: Paint }

func n(_ v: CGFloat) -> String {
    var s = String(format: "%.2f", Double(v))
    while s.hasSuffix("0") { s.removeLast() }
    if s.hasSuffix(".") { s.removeLast() }
    return s == "-0" ? "0" : s
}
func svgD(_ p: CGPath) -> String {
    var s = ""
    p.applyWithBlock { e in
        let q = e.pointee.points
        switch e.pointee.type {
        case .moveToPoint: s += "M\(n(q[0].x)) \(n(q[0].y))"
        case .addLineToPoint: s += "L\(n(q[0].x)) \(n(q[0].y))"
        case .addQuadCurveToPoint: s += "Q\(n(q[0].x)) \(n(q[0].y)) \(n(q[1].x)) \(n(q[1].y))"
        case .addCurveToPoint: s += "C\(n(q[0].x)) \(n(q[0].y)) \(n(q[1].x)) \(n(q[1].y)) \(n(q[2].x)) \(n(q[2].y))"
        case .closeSubpath: s += "Z"
        @unknown default: break
        }
    }
    return s
}
func svgDoc(_ w: CGFloat, _ h: CGFloat, _ els: [El], title: String) -> String {
    var defs = "", body = "", gid = 0
    for el in els {
        var fill = ""
        switch el.paint {
        case let .solid(hex, a): fill = "fill=\"\(hex)\"" + (a < 1 ? " fill-opacity=\"\(n(a))\"" : "")
        case let .linear(stops, p0, p1):
            gid += 1
            defs += "<linearGradient id=\"g\(gid)\" gradientUnits=\"userSpaceOnUse\" x1=\"\(n(p0.x))\" y1=\"\(n(p0.y))\" x2=\"\(n(p1.x))\" y2=\"\(n(p1.y))\">"
            for (o, c, a) in stops { defs += "<stop offset=\"\(n(o))\" stop-color=\"\(c)\"" + (a < 1 ? " stop-opacity=\"\(n(a))\"" : "") + "/>" }
            defs += "</linearGradient>"; fill = "fill=\"url(#g\(gid))\""
        case let .radial(stops, c0, r):
            gid += 1
            defs += "<radialGradient id=\"g\(gid)\" gradientUnits=\"userSpaceOnUse\" cx=\"\(n(c0.x))\" cy=\"\(n(c0.y))\" r=\"\(n(r))\">"
            for (o, c, a) in stops { defs += "<stop offset=\"\(n(o))\" stop-color=\"\(c)\"" + (a < 1 ? " stop-opacity=\"\(n(a))\"" : "") + "/>" }
            defs += "</radialGradient>"; fill = "fill=\"url(#g\(gid))\""
        }
        body += "  <path \(fill) d=\"\(svgD(el.path))\"/>\n"
    }
    return """
    <svg xmlns="http://www.w3.org/2000/svg" width="\(n(w))" height="\(n(h))" viewBox="0 0 \(n(w)) \(n(h))" role="img" aria-label="\(title)">
      <title>\(title)</title>\(defs.isEmpty ? "" : "\n  <defs>\(defs)</defs>")
    \(body)</svg>

    """
}
func writeSVG(_ rel: String, _ w: CGFloat, _ h: CGFloat, _ els: [El], title: String = "Bolo") {
    try! svgDoc(w, h, els, title: title).write(to: out(rel), atomically: true, encoding: .utf8)
}

// MARK: - CoreGraphics helpers (all drawing in a y-down space)
let srgb = CGColorSpace(name: CGColorSpace.sRGB)!
func canvas(_ w: Int, _ h: Int) -> CGContext {
    let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: srgb,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.translateBy(x: 0, y: CGFloat(h)); c.scaleBy(x: 1, y: -1)
    c.interpolationQuality = .high; c.setShouldAntialias(true)
    return c
}
func grad(_ stops: [(CGFloat, String, CGFloat)]) -> CGGradient {
    CGGradient(colorsSpace: srgb, colors: stops.map { cg($0.1, $0.2) } as CFArray, locations: stops.map { $0.0 })!
}
func draw(_ c: CGContext, _ el: El) {
    switch el.paint {
    case let .solid(hex, a): c.addPath(el.path); c.setFillColor(cg(hex, a)); c.fillPath()
    case let .linear(stops, p0, p1):
        c.saveGState(); c.addPath(el.path); c.clip()
        c.drawLinearGradient(grad(stops), start: p0, end: p1, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        c.restoreGState()
    case let .radial(stops, c0, r):
        c.saveGState(); c.addPath(el.path); c.clip()
        c.drawRadialGradient(grad(stops), startCenter: c0, startRadius: 0, endCenter: c0, endRadius: r, options: [.drawsAfterEndLocation])
        c.restoreGState()
    }
}
func savePNG(_ img: CGImage, _ rel: String) {
    let rep = NSBitmapImageRep(cgImage: img)
    rep.size = NSSize(width: img.width, height: img.height)
    try! rep.representation(using: .png, properties: [:])!.write(to: out(rel))
}
/// Render `els` (in a w×h space) into a PNG at `scale`.
func renderPNG(_ rel: String, _ w: CGFloat, _ h: CGFloat, _ els: [El], scale: CGFloat) {
    let c = canvas(Int((w * scale).rounded()), Int((h * scale).rounded()))
    c.scaleBy(x: scale, y: scale)
    els.forEach { draw(c, $0) }
    savePNG(c.makeImage()!, rel)
}

// MARK: - Type: Manrope (SIL OFL 1.1), loaded from brand/fonts
let manropeDesc: CTFontDescriptor = {
    let d = try! Data(contentsOf: brand.appendingPathComponent("fonts/Manrope-Variable-latin.woff2"))
    return (CTFontManagerCreateFontDescriptorsFromData(d as CFData) as! [CTFontDescriptor])[0]
}()
func manrope(_ size: CGFloat, _ weight: CGFloat) -> CTFont {
    let wght = 0x77676874 // 'wght'
    let d = CTFontDescriptorCreateCopyWithVariation(manropeDesc, wght as CFNumber, weight)
    return CTFontCreateWithFontDescriptor(d, size, nil)
}
struct Text { var path: CGPath; var width: CGFloat; var cap: CGFloat }
/// Outlined text, baseline at y = 0, y-down. tracking is in ems.
func text(_ s: String, font: CTFont, tracking: CGFloat = 0) -> Text {
    let size = CTFontGetSize(font)
    let attr = NSAttributedString(string: s, attributes: [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTKernAttributeName as String): tracking * size])
    let line = CTLineCreateWithAttributedString(attr)
    let p = CGMutablePath()
    for run in CTLineGetGlyphRuns(line) as! [CTRun] {
        let rf = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
        let count = CTRunGetGlyphCount(run)
        var glyphs = [CGGlyph](repeating: 0, count: count), pos = [CGPoint](repeating: .zero, count: count)
        CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs); CTRunGetPositions(run, CFRange(location: 0, length: 0), &pos)
        for i in 0..<count {
            var t = CGAffineTransform(translationX: pos[i].x, y: 0).scaledBy(x: 1, y: -1)
            if let g = CTFontCreatePathForGlyph(rf, glyphs[i], &t) { p.addPath(g) }
        }
    }
    let w = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)) - (s.count > 0 ? tracking * size : 0)
    return Text(path: p, width: w, cap: CTFontGetCapHeight(font))
}
func fillText(_ c: CGContext, _ t: Text, x: CGFloat, baseline: CGFloat, _ hex: String, _ a: CGFloat = 1) {
    draw(c, El(path: moved(t.path, x, baseline), paint: .solid(hex, a)))
}

// MARK: - The mark: "Wave to caret" — three voice bars, then a text caret after them.
// Bar heights follow the menu-bar glyph in the mockups (4 : 10 : 6), all centred on one line.
//
// Caret variants (pick with BOLO_CARET=S|A|B|C|D, or change `defaultCaret`):
//   S  slab I (the first version)       A  thin macOS-style I-beam with curved, flared arms
//   B  plain rounded cursor bar         C  bar with tiny rounded top and bottom ticks
//   D  glowing cursor bar: orange glass with a soft warm halo on the tile
enum CaretStyle: String, CaseIterable { case slab = "S", ibeam = "A", bar = "B", ticked = "C", glow = "D" }
let defaultCaret: CaretStyle = .slab
var caretStyle: CaretStyle = CaretStyle(rawValue: ProcessInfo.processInfo.environment["BOLO_CARET"] ?? "") ?? defaultCaret

let barW: CGFloat = 11, barGap: CGFloat = 9, barHeights: [CGFloat] = [24, 58, 35]
/// Centre-line I-beam: a stem with arms that curve out from it at both ends, stroked at width `w`.
func ibeam(cx: CGFloat, top: CGFloat, h: CGFloat, w: CGFloat, reach: CGFloat, depth: CGFloat) -> CGPath {
    let p = CGMutablePath(), t = top + w / 2, b = top + h - w / 2
    p.move(to: CGPoint(x: cx - reach, y: t)); p.addQuadCurve(to: CGPoint(x: cx, y: t + depth), control: CGPoint(x: cx, y: t))
    p.move(to: CGPoint(x: cx + reach, y: t)); p.addQuadCurve(to: CGPoint(x: cx, y: t + depth), control: CGPoint(x: cx, y: t))
    p.move(to: CGPoint(x: cx, y: t + depth)); p.addLine(to: CGPoint(x: cx, y: b - depth))
    p.move(to: CGPoint(x: cx - reach, y: b)); p.addQuadCurve(to: CGPoint(x: cx, y: b - depth), control: CGPoint(x: cx, y: b))
    p.move(to: CGPoint(x: cx + reach, y: b)); p.addQuadCurve(to: CGPoint(x: cx, y: b - depth), control: CGPoint(x: cx, y: b))
    return p.copy(strokingWithWidth: w, lineCap: .round, lineJoin: .round, miterLimit: 4).union(CGMutablePath())
}
/// The caret for `style`: `x` is where its column starts, centred vertically on y = mid.
func caretShape(_ style: CaretStyle, x: CGFloat, mid: CGFloat, w: CGFloat, h: CGFloat, tick: CGFloat) -> CGPath {
    let top = mid - h / 2
    switch style {
    case .slab:
        let sw = w + 2 * tick * 1.07
        return rr(x + tick * 1.07, top, w, h, w / 2).union(rr(x, top, sw, tick, tick / 2)).union(rr(x, top + h - tick, sw, tick, tick / 2))
    case .ibeam:
        let reach = w * 1.6
        return ibeam(cx: x + reach + w / 2, top: top, h: h, w: w, reach: reach, depth: w * 1.4)
    case .bar, .glow:
        return rr(x, top, w, h, w / 2)
    case .ticked:
        return rr(x + tick, top, w, h, min(w, tick) / 2).union(rr(x, top, w + 2 * tick, tick, tick / 2)).union(rr(x, top + h - tick, w + 2 * tick, tick, tick / 2))
    }
}
struct Mark { var bars: CGPath; var caret: CGPath; var width: CGFloat; var height: CGFloat; var opticalDX: CGFloat; var glow: Bool }
/// Master geometry in units, normalised so the mark's box starts at (0, 0).
func buildMark(_ style: CaretStyle) -> Mark {
    var bars: CGPath = CGMutablePath()
    for (i, h) in barHeights.enumerated() { bars = bars.union(rr(CGFloat(i) * (barW + barGap), -h / 2, barW, h, barW / 2)) }
    let x = 3 * barW + 2 * barGap
    let caret: CGPath
    switch style {
    case .slab:   caret = caretShape(.slab, x: x + 5, mid: 0, w: barW, h: 70, tick: 7.5)
    case .ibeam:  caret = caretShape(.ibeam, x: x + 7, mid: 0, w: 6, h: 80, tick: 0)
    case .bar:    caret = caretShape(.bar, x: x + 15, mid: 0, w: 8, h: 80, tick: 0)
    case .ticked: caret = caretShape(.ticked, x: x + 11, mid: 0, w: 8, h: 80, tick: 4.5)
    case .glow:   caret = caretShape(.glow, x: x + 15, mid: 0, w: 9, h: 80, tick: 0)
    }
    let all = bars.union(caret), bb = all.boundingBoxOfPath
    let b = moved(bars, -bb.minX, -bb.minY), c = moved(caret, -bb.minX, -bb.minY), u = moved(all, -bb.minX, -bb.minY)
    // Optical centre: move half-way from the box centre towards the ink's centre of mass.
    var sx: CGFloat = 0, cnt: CGFloat = 0
    for i in 0..<160 { for j in 0..<120 {
        let p = CGPoint(x: bb.width * (CGFloat(i) + 0.5) / 160, y: bb.height * (CGFloat(j) + 0.5) / 120)
        if u.contains(p) { sx += p.x; cnt += 1 }
    } }
    return Mark(bars: b, caret: c, width: bb.width, height: bb.height, opticalDX: (bb.width / 2 - sx / cnt) * 0.5, glow: style == .glow)
}
var master: Mark { buildMark(caretStyle) }
/// (bars, caret), top-left of the mark's box at (x0, y0).
func mark(_ m: Mark, _ x0: CGFloat, _ y0: CGFloat) -> (CGPath, CGPath) { (moved(m.bars, x0, y0), moved(m.caret, x0, y0)) }
/// The mark fitted into a square box: width = fill × box, optically centred. Returns (bars, caret, bounds).
func markIn(box: CGFloat, fill: CGFloat, dx: CGFloat = 0, dy: CGFloat = 0, spec: Mark = master) -> (CGPath, CGPath, CGRect) {
    let k = box * fill / spec.width
    let r = CGRect(x: (box - spec.width * k) / 2 + dx + spec.opticalDX * k, y: (box - spec.height * k) / 2 + dy, width: spec.width * k, height: spec.height * k)
    let (b, c) = mark(spec, 0, 0)
    return (moved(b, r.minX, r.minY, k), moved(c, r.minX, r.minY, k), r)
}
/// Pixel-hinted marks for tiny sizes: integer bar positions and widths.
enum HintSize { case icon16, icon32, menubar, fav32 }
func hintedMark(_ size: HintSize, _ style: CaretStyle = caretStyle) -> (CGPath, CGPath) {
    // bar xs, bar width, bar heights, mid line, caret column x, caret width, caret height, tick
    let (xs, bw, hs, mid, cx, cw, ch, tick): ([CGFloat], CGFloat, [CGFloat], CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)
    switch (size, style) {
    case (.icon16, .slab): (xs, bw, hs, mid, cx, cw, ch, tick) = ([2, 5, 8], 2, [4, 8, 6], 8, 10, 2, 10, 1)
    case (.icon16, _):     (xs, bw, hs, mid, cx, cw, ch, tick) = ([2, 5, 8], 2, [4, 8, 6], 8, 11, 2, 12, 1)
    case (.icon32, .slab): (xs, bw, hs, mid, cx, cw, ch, tick) = ([5, 10, 15], 3, [8, 16, 10], 16, 19, 3, 20, 2)
    case (.icon32, _):     (xs, bw, hs, mid, cx, cw, ch, tick) = ([6, 11, 16], 3, [8, 16, 10], 16, 23, 2, 24, 1.5)
    case (.menubar, .slab): (xs, bw, hs, mid, cx, cw, ch, tick) = ([2, 6, 10], 2, [6, 12, 8], 9, 14, 2, 14, 2)
    case (.menubar, _):    (xs, bw, hs, mid, cx, cw, ch, tick) = ([3, 7, 11], 2, [6, 12, 8], 9, 15, 2, 16, 1)
    case (.fav32, .slab):  (xs, bw, hs, mid, cx, cw, ch, tick) = ([4, 9, 14], 3, [9, 18, 12], 16, 18, 3, 22, 3)
    case (.fav32, _):      (xs, bw, hs, mid, cx, cw, ch, tick) = ([4, 9, 14], 3, [9, 18, 12], 16, 21, 2, 26, 1.5)
    }
    var bars: CGPath = CGMutablePath()
    for (x, h) in zip(xs, hs) { bars = bars.union(rr(x, mid - h / 2, bw, h, bw / 2)) }
    let top = mid - ch / 2
    let caret: CGPath
    switch style {
    case .slab:
        caret = rr(cx + tick, top, cw, ch, 0).union(rr(cx, top, cw + 2 * tick, tick, tick / 2)).union(rr(cx, top + ch - tick, cw + 2 * tick, tick, tick / 2))
    case .ibeam where size == .icon16 || size == .menubar:
        // Too small for curves: a 1 px stem with 1 px arms (a tiny I-beam).
        let sx = cx + (size == .icon16 ? 1 : 1)
        caret = rr(sx, top, 1, ch, 0).union(rr(sx - 1, top, 3, 1, 0)).union(rr(sx - 1, top + ch - 1, 3, 1, 0))
    case .ibeam:
        caret = ibeam(cx: cx + cw / 2 + 1, top: top, h: ch, w: cw * 0.85, reach: cw * 1.4, depth: cw * 1.2)
    case .bar, .glow:
        caret = rr(cx + 1, top, cw, ch, cw / 2)
    case .ticked:
        caret = rr(cx + 1, top, cw, ch, 0).union(rr(cx + 1 - tick, top, cw + 2 * tick, tick, tick / 2)).union(rr(cx + 1 - tick, top + ch - tick, cw + 2 * tick, tick, tick / 2))
    }
    return (bars, caret)
}

// Concept 2 geometry: "Shirorekha" — a Devanagari headline with four waveform bars hanging from it.
struct MarkSpec {
    var barW: CGFloat, gap: CGFloat, headH: CGFloat, overhang: CGFloat
    var lengths: [CGFloat] // each bar's full length, measured from the top of the headline
    var width: CGFloat { 4 * barW + 3 * gap + 2 * overhang }
    var height: CGFloat { lengths.max()! }
}
let shiro = MarkSpec(barW: 11, gap: 8, headH: 11, overhang: 6, lengths: [33, 60, 44, 70])
func markPath(_ s: MarkSpec, _ x0: CGFloat, _ y0: CGFloat) -> CGPath {
    var p: CGPath = rr(x0, y0, s.width, s.headH, s.headH / 2)
    for (i, len) in s.lengths.enumerated() {
        let x = x0 + s.overhang + CGFloat(i) * (s.barW + s.gap)
        p = p.union(rr(x, y0, s.barW, len, s.barW / 2))
    }
    return p
}

// Brand paints across a bounding rect: cool gradient for the voice bars, warm orange for the caret.
func brandGrad(_ r: CGRect, onDark: Bool) -> Paint {
    onDark
        ? .linear([(0, C.teal, 1), (0.55, "#58a8ff", 1), (1, "#a58bff", 1)], CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY))
        : .linear([(0, C.sea, 1), (0.45, C.blue, 1), (1, C.violet, 1)], CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY))
}
func caretPaint(_ r: CGRect) -> Paint {
    .linear([(0, "#ffa86e", 1), (1, "#f2703a", 1)], CGPoint(x: r.midX, y: r.minY), CGPoint(x: r.midX, y: r.maxY))
}

// MARK: - Wallpaper (shared by the icon, the Icon Composer background and the social card)
func wallpaper(_ w: CGFloat, _ h: CGFloat, glow: CGFloat = 1) -> [El] {
    let all = CGPath(rect: CGRect(x: 0, y: 0, width: w, height: h), transform: nil), m = max(w, h)
    return [
        El(path: all, paint: .linear([(0, C.navy, 1), (0.55, C.deep, 1), (1, C.sea, 1)], CGPoint(x: w * 0.33, y: 0), CGPoint(x: w * 0.67, y: h))),
        El(path: all, paint: .radial([(0, C.orange, 0.62 * glow), (1, C.orange, 0)], CGPoint(x: w * 0.12, y: h * 0.96), m * 0.55)),
        El(path: all, paint: .radial([(0, C.teal, 0.55 * glow), (1, C.teal, 0)], CGPoint(x: w * 0.92, y: h * 0.06), m * 0.5)),
        El(path: all, paint: .radial([(0, C.violet, 0.5 * glow), (1, C.violet, 0)], CGPoint(x: w * 0.78, y: h * 1.0), m * 0.45)),
    ]
}


// MARK: - App icon (macOS 26 grid: 824×824 tile in a 1024 canvas)
enum Glass { case frost, ember }
/// One glass element. `k` = output px per drawing unit (shadow sizes ignore the CTM); `rim` is in drawing units.
func glassPart(_ c: CGContext, _ p: CGPath, _ r: CGRect, _ kind: Glass, k: CGFloat, detail: Bool, rim: CGFloat) {
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -16 * k), blur: 36 * k, color: cg("#06102e", detail ? 0.5 : 0.35))
    c.addPath(p); c.setFillColor(cg(C.white)); c.fillPath()
    c.restoreGState()
    let body: [(CGFloat, String, CGFloat)] = kind == .frost
        ? [(0, C.white, 1), (0.55, "#eef6ff", 1), (1, "#cfe4f6", 1)]
        : [(0, "#ffc499", 1), (0.5, C.orange, 1), (1, "#ec6534", 1)]
    draw(c, El(path: p, paint: .linear(body, CGPoint(x: r.midX, y: r.minY), CGPoint(x: r.midX, y: r.maxY))))
    guard detail else { return }
    c.saveGState(); c.addPath(p); c.clip()
    if kind == .frost {
        // Colour from the wallpaper glowing through the glass.
        for (hex, a, pt, rad) in [(C.teal, 0.30, CGPoint(x: r.maxX, y: r.minY), 0.7), (C.orange, 0.22, CGPoint(x: r.minX, y: r.maxY), 0.6), (C.violet, 0.26, CGPoint(x: r.midX, y: r.maxY), 0.5)] {
            c.drawRadialGradient(grad([(0, hex, a), (1, hex, 0)]), startCenter: pt, startRadius: 0, endCenter: pt, endRadius: r.width * rad, options: [])
        }
    }
    // Rim light, strongest along the top edge.
    c.addPath(p); c.setLineWidth(rim); c.replacePathWithStrokedPath(); c.clip()
    c.drawLinearGradient(grad([(0, C.white, 1), (0.3, C.white, kind == .frost ? 0.4 : 0.55), (1, C.white, 0.18)]),
                         start: CGPoint(x: r.midX, y: r.minY), end: CGPoint(x: r.midX, y: r.maxY), options: [])
    c.restoreGState()
}
func glassMark(_ c: CGContext, bars: CGPath, caret: CGPath, _ r: CGRect, k: CGFloat, detail: Bool, rim: CGFloat) {
    glassPart(c, bars, r, .frost, k: k, detail: detail, rim: rim)
    glassPart(c, caret, r, .ember, k: k, detail: detail, rim: rim)
}

let tileRect = CGRect(x: 100, y: 100, width: 824, height: 824)
func iconLarge(_ px: Int) -> CGImage {
    let c = canvas(px, px), k = CGFloat(px) / 1024
    c.scaleBy(x: k, y: k)
    let tile = squircle(tileRect)
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -10 * k), blur: 24 * k, color: cg(C.black, 0.32))
    c.addPath(tile); c.setFillColor(cg(C.navy)); c.fillPath()
    c.restoreGState()
    c.saveGState(); c.addPath(tile); c.clip()
    c.translateBy(x: tileRect.minX, y: tileRect.minY)
    wallpaper(824, 824).forEach { draw(c, $0) }
    draw(c, El(path: CGPath(rect: CGRect(x: 0, y: 0, width: 824, height: 824), transform: nil),
               paint: .linear([(0, C.white, 0.16), (0.45, C.white, 0)], .zero, CGPoint(x: 0, y: 824))))
    c.restoreGState()
    // Glass edge of the tile (inner half of a 6-unit stroke).
    c.saveGState(); c.addPath(tile); c.clip(); c.addPath(tile); c.setLineWidth(6); c.replacePathWithStrokedPath(); c.clip()
    c.drawLinearGradient(grad([(0, C.white, 0.45), (0.4, C.white, 0.06), (1, C.white, 0.14)]), start: CGPoint(x: 0, y: 100), end: CGPoint(x: 0, y: 924), options: [])
    c.restoreGState()
    let (b, cr, r) = markIn(box: 824, fill: 0.6)
    glassMark(c, bars: moved(b, 100, 100), caret: moved(cr, 100, 100), r.offsetBy(dx: 100, dy: 100), k: k, detail: px >= 128, rim: 7)
    return c.makeImage()!
}
// Hand-hinted tiny icons.
let hint16 = HintedMark(barXs: [2, 5, 8], barW: 2, heights: [4, 8, 6], stemX: 11, serifOut: 1, serifH: 1, caretH: 10, midY: 8)
let hint32 = HintedMark(barXs: [5, 10, 15], barW: 3, heights: [8, 16, 10], stemX: 21, serifOut: 2, serifH: 2, caretH: 20, midY: 16)
func iconSmall(_ px: Int, inset: CGFloat, _ h: HintedMark) -> CGImage {
    let c = canvas(px, px), P = CGFloat(px)
    let tr = CGRect(x: inset, y: inset, width: P - 2 * inset, height: P - 2 * inset), tile = squircle(tr)
    if px >= 32 {
        c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: -0.5), blur: 1, color: cg(C.black, 0.35))
        c.addPath(tile); c.setFillColor(cg(C.navy)); c.fillPath(); c.restoreGState()
    }
    c.saveGState(); c.addPath(tile); c.clip(); c.translateBy(x: tr.minX, y: tr.minY)
    wallpaper(tr.width, tr.height, glow: 0.7).forEach { draw(c, $0) }
    c.restoreGState()
    let (b, cr) = hinted(h)
    draw(c, El(path: b, paint: .solid(C.white, 1)))
    draw(c, El(path: cr, paint: .solid(C.orange, 1)))
    return c.makeImage()!
}
func icon(_ px: Int) -> CGImage {
    switch px {
    case 16: return iconSmall(16, inset: 1, hint16)
    case 32: return iconSmall(32, inset: 2.5, hint32)
    default: return iconLarge(px)
    }
}

// MARK: - Concepts
func conceptShirorekha() -> CGPath { moved(markPath(shiro, 0, 0), 12, 15) }
func conceptGlassB() -> CGPath {
    // A lowercase b: tall stem, round bowl, and a tiny waveform sitting in the counter.
    let ring = circle(58, 62, 28).subtracting(circle(58, 62, 15.5))
    var p: CGPath = rr(16, 8, 15, 82, 7.5).union(ring)
    p = p.union(rr(50.5, 57, 4, 10, 2)).union(rr(56, 53, 4, 18, 2)).union(rr(61.5, 57, 4, 10, 2))
    return p
}

// MARK: - Build everything
let (mBars, mCaret, mBox) = markIn(box: 100, fill: 0.8)

// 1. Concepts
writeSVG("concepts/1-wave-to-caret.svg", 100, 100, [El(path: mBars, paint: brandGrad(mBox, onDark: false)), El(path: mCaret, paint: caretPaint(mBox))], title: "Bolo concept 1: Wave to caret")
writeSVG("concepts/2-shirorekha.svg", 100, 100, [El(path: conceptShirorekha(), paint: brandGrad(CGRect(x: 12, y: 15, width: 76, height: 70), onDark: false))], title: "Bolo concept 2: Shirorekha")
writeSVG("concepts/3-glass-b.svg", 100, 100, [El(path: conceptGlassB(), paint: brandGrad(CGRect(x: 16, y: 8, width: 70, height: 82), onDark: false))], title: "Bolo concept 3: Glass b")
do {
    let W = 900, H = 420, sheet = canvas(W, H)
    draw(sheet, El(path: CGPath(rect: CGRect(x: 0, y: 0, width: W, height: H), transform: nil), paint: .solid(C.mist, 1)))
    let concepts: [[CGPath]] = [[mBars, mCaret], [conceptShirorekha()], [conceptGlassB()]]
    let names = ["1  Wave to caret (chosen)", "2  Shirorekha", "3  Glass b"]
    for (i, parts) in concepts.enumerated() {
        let ox = CGFloat(30 + i * 290)
        for (sz, y) in [(CGFloat(240), CGFloat(30)), (32, 300), (16, 308)] {
            let x = sz == 16 ? ox + 60 : ox
            let tr = CGRect(x: x, y: y, width: sz, height: sz)
            sheet.saveGState(); sheet.addPath(squircle(tr)); sheet.clip(); sheet.translateBy(x: x, y: y)
            wallpaper(sz, sz).forEach { draw(sheet, $0) }
            for (j, p) in parts.enumerated() {
                draw(sheet, El(path: moved(p, sz * 0.15, sz * 0.15, sz * 0.7 / 100), paint: .solid(j == 1 ? C.orange : C.white, 1)))
            }
            sheet.restoreGState()
        }
        fillText(sheet, text(names[i], font: manrope(18, 700)), x: ox, baseline: 395, C.ink)
    }
    savePNG(sheet.makeImage()!, "concepts/concepts-sheet.png")
}

// 2. Logo
let markVariants: [(String, Paint, Paint)] = [
    ("bolo-mark", brandGrad(mBox, onDark: false), caretPaint(mBox)),            // for light backgrounds
    ("bolo-mark-on-dark", brandGrad(mBox, onDark: true), caretPaint(mBox)),     // for dark backgrounds
    ("bolo-mark-black", .solid(C.black, 1), .solid(C.black, 1)),
    ("bolo-mark-white", .solid(C.white, 1), .solid(C.white, 1)),
]
for (name, bp, cp) in markVariants {
    let els = [El(path: mBars, paint: bp), El(path: mCaret, paint: cp)]
    writeSVG("logo/\(name).svg", 100, 100, els)
    renderPNG("logo/\(name).png", 100, 100, els, scale: 10.24)
}
// Lockup: the caret stands just before the word, like a cursor that has just typed "Bolo".
// It is 1.2× the cap height, centred on the caps, like a real text cursor.
let word = text("Bolo", font: manrope(100, 800), tracking: -0.02)
let capH = word.cap, mk = capH * 1.2 / master.height
let markW = master.width * mk, pad: CGFloat = 24, gapW = capH * 0.30
let lockW = pad * 2 + markW + gapW + word.width, lockH = pad * 2 + 100
let baseline = pad + (100 - capH) / 2 + capH
let lockBox = CGRect(x: pad, y: baseline - capH / 2 - master.height * mk / 2, width: markW, height: master.height * mk)
let (lb, lc) = mark(master, 0, 0)
let lockBars = moved(lb, lockBox.minX, lockBox.minY, mk), lockCaret = moved(lc, lockBox.minX, lockBox.minY, mk)
let wordPath = moved(word.path, pad + markW + gapW, baseline)
for (name, bp, cp, wordHex, bg) in [
    ("bolo-lockup-light", brandGrad(lockBox, onDark: false), caretPaint(lockBox), C.navy, C.white),
    ("bolo-lockup-dark", brandGrad(lockBox, onDark: true), caretPaint(lockBox), C.white, C.navy),
    ("bolo-lockup-black", Paint.solid(C.black, 1), Paint.solid(C.black, 1), C.black, C.white),
    ("bolo-lockup-white", Paint.solid(C.white, 1), Paint.solid(C.white, 1), C.white, C.navy),
] {
    let els = [El(path: lockBars, paint: bp), El(path: lockCaret, paint: cp), El(path: wordPath, paint: .solid(wordHex, 1))]
    writeSVG("logo/\(name).svg", lockW, lockH, els)
    renderPNG("logo/\(name).png", lockW, lockH, els, scale: 4)
    let bgEl = El(path: CGPath(rect: CGRect(x: 0, y: 0, width: lockW, height: lockH), transform: nil), paint: .solid(bg, 1))
    renderPNG("logo/preview/\(name)-on-bg.png", lockW, lockH, [bgEl] + els, scale: 2)
}
writeSVG("logo/bolo-wordmark-navy.svg", word.width + 2 * pad, lockH, [El(path: moved(word.path, pad, baseline), paint: .solid(C.navy, 1))])
writeSVG("logo/bolo-wordmark-white.svg", word.width + 2 * pad, lockH, [El(path: moved(word.path, pad, baseline), paint: .solid(C.white, 1))])

// 3. App icon
let master1024 = icon(1024)
savePNG(master1024, "AppIcon-1024.png")
var images: [[String: String]] = []
for pt in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(pt)x\(pt)\(scale == 2 ? "@2x" : "").png"
        savePNG(icon(pt * scale), "AppIcon.appiconset/\(name)")
        images.append(["idiom": "mac", "size": "\(pt)x\(pt)", "scale": "\(scale)x", "filename": name])
    }
}
try! JSONSerialization.data(withJSONObject: ["images": images, "info": ["author": "xcode", "version": 1]], options: [.prettyPrinted, .sortedKeys])
    .write(to: out("AppIcon.appiconset/Contents.json"))
// Icon Composer layers: full-bleed background + transparent foreground groups (Icon Composer adds the glass).
let bgEls = wallpaper(1024, 1024)
writeSVG("icon-composer/background.svg", 1024, 1024, bgEls, title: "Bolo icon background")
renderPNG("icon-composer/background.png", 1024, 1024, bgEls, scale: 1)
let (fb, fc, _) = markIn(box: 1024, fill: 0.6 * 824 / 1024)
for (name, els) in [("foreground-bars", [El(path: fb, paint: .solid(C.white, 1))]),
                    ("foreground-caret", [El(path: fc, paint: .solid(C.orange, 1))]),
                    ("foreground-mark", [El(path: fb, paint: .solid(C.white, 1)), El(path: fc, paint: .solid(C.orange, 1))])] {
    writeSVG("icon-composer/\(name).svg", 1024, 1024, els, title: "Bolo icon \(name)")
    renderPNG("icon-composer/\(name).png", 1024, 1024, els, scale: 1)
}

// 4. Menu-bar template icons: 22×18 pt canvas (idle and active share it, so the status item never changes width).
let mbW: CGFloat = 22, mbH: CGFloat = 18
let (mbB, mbC) = hinted(HintedMark(barXs: [2, 6, 10], barW: 2, heights: [6, 12, 8], stemX: 16, serifOut: 2, serifH: 2, caretH: 14, midY: 9))
let mbMark = mbB.union(mbC)
let mbActive: CGPath = rr(0, 0, mbW, mbH, 5).subtracting(mbMark)
for (name, path) in [("MenuBarIconTemplate", mbMark), ("MenuBarIconActiveTemplate", mbActive)] {
    let els = [El(path: path, paint: .solid(C.black, 1))]
    writeSVG("menubar/\(name).svg", mbW, mbH, els)
    renderPNG("menubar/\(name).png", mbW, mbH, els, scale: 1)
    renderPNG("menubar/\(name)@2x.png", mbW, mbH, els, scale: 2)
    var box = CGRect(x: 0, y: 0, width: mbW, height: mbH)
    let pdf = CGContext(out("menubar/\(name).pdf") as CFURL, mediaBox: &box, nil)!
    pdf.beginPDFPage(nil); pdf.translateBy(x: 0, y: mbH); pdf.scaleBy(x: 1, y: -1)
    pdf.addPath(path); pdf.setFillColor(cg(C.black)); pdf.fillPath()
    pdf.endPDFPage(); pdf.closePDF()
    // Ready-made imageset: vector PDF, template rendering.
    let set = "menubar/\(name.replacingOccurrences(of: "Template", with: "")).imageset"
    try? FileManager.default.removeItem(at: out(set))
    try! FileManager.default.createDirectory(at: out(set), withIntermediateDirectories: true)
    try! FileManager.default.copyItem(at: out("menubar/\(name).pdf"), to: out("\(set)/\(name).pdf"))
    let json: [String: Any] = ["images": [["idiom": "universal", "filename": "\(name).pdf"]],
                               "info": ["author": "xcode", "version": 1],
                               "properties": ["preserves-vector-representation": true, "template-rendering-intent": "template"]]
    try! JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys]).write(to: out("\(set)/Contents.json"))
}

// 5a. Favicons
do {
    let tile = rr(0, 0, 64, 64, 15)
    let (fb, fc, _) = markIn(box: 64, fill: 0.68)
    let els = [El(path: tile, paint: .linear([(0, C.navy, 1), (0.55, C.deep, 1), (1, C.sea, 1)], CGPoint(x: 20, y: 0), CGPoint(x: 44, y: 64))),
               El(path: tile, paint: .radial([(0, C.teal, 0.5), (1, C.teal, 0)], CGPoint(x: 60, y: 4), 36)),
               El(path: tile, paint: .radial([(0, C.orange, 0.4), (1, C.orange, 0)], CGPoint(x: 6, y: 62), 36)),
               El(path: fb, paint: .solid(C.white, 1)), El(path: fc, paint: .solid(C.orange, 1))]
    writeSVG("extras/favicon.svg", 64, 64, els)
    let f32 = canvas(32, 32), t32 = rr(0, 0, 32, 32, 7.5)
    f32.saveGState(); f32.addPath(t32); f32.clip(); wallpaper(32, 32, glow: 0.7).forEach { draw(f32, $0) }; f32.restoreGState()
    let (hb, hc) = hinted(HintedMark(barXs: [4, 9, 14], barW: 3, heights: [9, 18, 12], stemX: 21, serifOut: 3, serifH: 3, caretH: 22, midY: 16))
    draw(f32, El(path: hb, paint: .solid(C.white, 1))); draw(f32, El(path: hc, paint: .solid(C.orange, 1)))
    savePNG(f32.makeImage()!, "extras/favicon-32.png")
    // 180 px apple-touch-icon: full-bleed, opaque (iOS rounds it).
    let f180 = canvas(180, 180)
    wallpaper(180, 180).forEach { draw(f180, $0) }
    let (ab, ac, ar) = markIn(box: 180, fill: 0.62)
    glassMark(f180, bars: ab, caret: ac, ar, k: 0.25, detail: true, rim: 1.6)
    savePNG(f180.makeImage()!, "extras/apple-touch-icon-180.png")
}

// 5b. Social / GitHub preview, 1200×630
do {
    let W: CGFloat = 1200, H: CGFloat = 630, c = canvas(Int(W), Int(H))
    wallpaper(W, H).forEach { draw(c, $0) }
    let iconSize: CGFloat = 400
    c.saveGState(); c.translateBy(x: 70, y: (H - iconSize) / 2 + iconSize); c.scaleBy(x: 1, y: -1)
    c.draw(master1024, in: CGRect(x: 0, y: 0, width: iconSize, height: iconSize)); c.restoreGState()
    let x: CGFloat = 520
    let wm = text("Bolo", font: manrope(150, 800), tracking: -0.025)
    fillText(c, wm, x: x - 6, baseline: 262, C.white)
    let dev = text("बोलो", font: CTFontCreateWithName("KohinoorDevanagari-Semibold" as CFString, 30, nil))
    fillText(c, dev, x: x + wm.width + 24, baseline: 210, C.white, 0.8)
    fillText(c, text("Hindi for “speak”", font: manrope(22, 600)), x: x + wm.width + 24, baseline: 256, C.white, 0.6)
    fillText(c, text("Hold a key, speak, and polished", font: manrope(38, 600), tracking: -0.01), x: x, baseline: 344, C.white, 0.94)
    fillText(c, text("text appears in any app.", font: manrope(38, 600), tracking: -0.01), x: x, baseline: 394, C.white, 0.94)
    var cx = x
    for label in ["On-device", "Open source", "English · Hinglish"] {
        let t = text(label, font: manrope(23, 600))
        let chip = rr(cx, 442, t.width + 40, 48, 24)
        c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: -6), blur: 18, color: cg("#06102e", 0.3))
        c.addPath(chip); c.setFillColor(cg(C.white, 0.16)); c.fillPath(); c.restoreGState()
        draw(c, El(path: chip.copy(strokingWithWidth: 1.5, lineCap: .round, lineJoin: .round, miterLimit: 1), paint: .solid(C.white, 0.42)))
        fillText(c, t, x: cx + 20, baseline: 474, C.white)
        cx += t.width + 54
    }
    fillText(c, text("Voice dictation for macOS · US, British and Indian English", font: manrope(21, 500)), x: x, baseline: 548, C.white, 0.62)
    savePNG(c.makeImage()!, "extras/social-preview.png")
}

// 5c. DMG background, 660×400 pt (@1x and @2x). Finder icons: app at (165, 206), Applications at (495, 206), 128 pt.
func dmg(_ scale: CGFloat) -> CGImage {
    let W: CGFloat = 660, H: CGFloat = 400
    let c = canvas(Int(W * scale), Int(H * scale)); c.scaleBy(x: scale, y: scale)
    let all = CGPath(rect: CGRect(x: 0, y: 0, width: W, height: H), transform: nil)
    draw(c, El(path: all, paint: .linear([(0, "#f7f9fd", 1), (1, "#e9f0fa", 1)], .zero, CGPoint(x: 0, y: H))))
    draw(c, El(path: all, paint: .radial([(0, C.teal, 0.28), (1, C.teal, 0)], CGPoint(x: W * 0.95, y: 0), 320)))
    draw(c, El(path: all, paint: .radial([(0, C.orange, 0.2), (1, C.orange, 0)], CGPoint(x: 0, y: H), 330)))
    draw(c, El(path: all, paint: .radial([(0, C.violet, 0.18), (1, C.violet, 0)], CGPoint(x: W * 0.75, y: H * 1.05), 300)))
    let title = text("Drag Bolo into Applications", font: manrope(22, 700), tracking: -0.01)
    fillText(c, title, x: (W - title.width) / 2, baseline: 74, C.navy)
    let y: CGFloat = 206, x0: CGFloat = 262, x1: CGFloat = 398
    let shaft = CGMutablePath(); shaft.move(to: CGPoint(x: x0, y: y)); shaft.addLine(to: CGPoint(x: x1 - 6, y: y))
    let head = CGMutablePath(); head.move(to: CGPoint(x: x1 - 22, y: y - 17)); head.addLine(to: CGPoint(x: x1, y: y)); head.addLine(to: CGPoint(x: x1 - 22, y: y + 17))
    let arrow = shaft.copy(strokingWithWidth: 7, lineCap: .round, lineJoin: .round, miterLimit: 4)
        .union(head.copy(strokingWithWidth: 7, lineCap: .round, lineJoin: .round, miterLimit: 4))
    draw(c, El(path: arrow, paint: .linear([(0, C.blue, 0.55), (1, C.violet, 1)], CGPoint(x: x0, y: y), CGPoint(x: x1, y: y))))
    let foot = text("Then open Bolo, hold the key and speak.", font: manrope(14, 500))
    fillText(c, foot, x: (W - foot.width) / 2, baseline: 352, C.navy, 0.6)
    return c.makeImage()!
}
savePNG(dmg(1), "extras/dmg-background.png")
savePNG(dmg(2), "extras/dmg-background@2x.png")

print("Bolo brand assets written to \(brand.path)")
