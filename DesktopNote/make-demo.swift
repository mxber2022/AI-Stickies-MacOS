// Draws the animated product demo for the README and writes DesktopNote/demo.gif
// Run:  swift DesktopNote/make-demo.swift   (from the repo root; needs ffmpeg: brew install ffmpeg)
//
// It's a drawn re-creation of the app (same fonts, frosted glass, Siri-style border and layout) on a
// made-up wallpaper with example notes, so no real notes or screen recording are needed.

import AppKit
import CoreImage

let W: CGFloat = 960, H: CGFloat = 600      // demo size in points
let SCALE: CGFloat = 2                      // drawn at 2x, scaled down by ffmpeg for smooth edges
let FPS = 15.0, DURATION = 14.5
let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!

func hex(_ v: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
            blue: CGFloat(v & 0xFF) / 255, alpha: a)
}
func clamp(_ x: CGFloat) -> CGFloat { min(max(x, 0), 1) }
func ease(_ x: CGFloat) -> CGFloat { let c = clamp(x); return c * c * (3 - 2 * c) }
/// 0 before a, 1 after b, eased in between.
func seg(_ t: Double, _ a: Double, _ b: Double) -> CGFloat { ease(CGFloat((t - a) / (b - a))) }
func mix(_ a: CGPoint, _ b: CGPoint, _ p: CGFloat) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * p, y: a.y + (b.y - a.y) * p) }

// MARK: Canvas (top-left origin, like the screen)

func makeContext() -> CGContext {
    let ctx = CGContext(data: nil, width: Int(W * SCALE), height: Int(H * SCALE), bitsPerComponent: 8, bytesPerRow: 0,
                        space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.translateBy(x: 0, y: H * SCALE)
    ctx.scaleBy(x: SCALE, y: -SCALE)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
    return ctx
}
func drawImage(_ img: NSImage, in r: NSRect, alpha: CGFloat = 1) {
    img.draw(in: r, from: .zero, operation: .sourceOver, fraction: alpha, respectFlipped: true, hints: nil)
}
func text(_ s: String, _ r: NSRect, font: NSFont, color: NSColor, shadow: NSShadow? = nil, align: NSTextAlignment = .left,
          lineSpacing: CGFloat = 0) {
    let p = NSMutableParagraphStyle()
    p.alignment = align
    p.lineSpacing = lineSpacing
    var a: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: p]
    if let sh = shadow { a[.shadow] = sh }
    NSAttributedString(string: s, attributes: a).draw(with: r, options: [.usesLineFragmentOrigin])
}
func textHeight(_ s: String, width: CGFloat, font: NSFont, lineSpacing: CGFloat = 0) -> CGFloat {
    let p = NSMutableParagraphStyle()
    p.lineSpacing = lineSpacing
    return ceil(NSAttributedString(string: s, attributes: [.font: font, .paragraphStyle: p])
        .boundingRect(with: NSSize(width: width, height: 10_000), options: [.usesLineFragmentOrigin]).height)
}
func symbol(_ name: String, center: CGPoint, size: CGFloat, color: NSColor = .white, alpha: CGFloat = 1,
            weight: NSFont.Weight = .regular) {
    guard let img = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
        .withSymbolConfiguration(.init(pointSize: size, weight: weight)) else { return }
    let tinted = NSImage(size: img.size, flipped: false) { r in
        img.draw(in: r); color.withAlphaComponent(1).set(); r.fill(using: .sourceAtop); return true
    }
    drawImage(tinted, in: NSRect(x: center.x - img.size.width / 2, y: center.y - img.size.height / 2,
                                 width: img.size.width, height: img.size.height), alpha: alpha)
}

// MARK: Wallpaper (made up: soft colour blobs) and its blurred copy for the frosted glass

func render(_ draw: (CGContext) -> Void) -> CGImage {
    let ctx = makeContext()
    draw(ctx)
    return ctx.makeImage()!
}
let wallpaper = render { ctx in
    let base = CGGradient(colorsSpace: sRGB, colors: [hex(0x101736).cgColor, hex(0x2A1650).cgColor] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(base, start: .zero, end: CGPoint(x: W * 0.4, y: H),
                           options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    let blobs: [(CGFloat, CGFloat, CGFloat, UInt32, CGFloat)] = [
        (180, 140, 420, 0x3D7BFF, 0.55), (830, 500, 460, 0xFF5FA2, 0.45), (720, 60, 320, 0x2EC4B6, 0.35),
        (120, 580, 300, 0xFF9F43, 0.30), (520, 330, 260, 0x8E5CFF, 0.35)]
    for (x, y, r, c, a) in blobs {
        let g = CGGradient(colorsSpace: sRGB, colors: [hex(c, a).cgColor, hex(c, 0).cgColor] as CFArray, locations: [0, 1])!
        ctx.drawRadialGradient(g, startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y),
                               endRadius: r, options: [])
    }
}
let blurred: CGImage = {
    let ci = CIImage(cgImage: wallpaper)
    let out = ci.clampedToExtent().applyingGaussianBlur(sigma: 28 * Double(SCALE)).cropped(to: ci.extent)
    return CIContext().createCGImage(out, from: ci.extent)!
}()
let wallpaperImg = NSImage(cgImage: wallpaper, size: NSSize(width: W, height: H))
let blurredImg = NSImage(cgImage: blurred, size: NSSize(width: W, height: H))
let canvas = NSRect(x: 0, y: 0, width: W, height: H)

/// Frosted glass: the blurred wallpaper behind the shape, darkened like the app's dark style.
func frosted(_ path: NSBezierPath, tint: CGFloat) {
    NSGraphicsContext.saveGraphicsState()
    path.addClip()
    drawImage(blurredImg, in: canvas)
    NSColor(white: 0.04, alpha: tint).setFill()
    path.fill()
    NSGraphicsContext.restoreGraphicsState()
}

// MARK: Pieces of the app

let ink = NSColor.white
let handwriting = NSFont(name: "Noteworthy-Light", size: 19) ?? .systemFont(ofSize: 19)
let inkShadow: NSShadow = {
    let s = NSShadow()
    s.shadowColor = NSColor.black.withAlphaComponent(0.6)
    s.shadowBlurRadius = 3
    s.shadowOffset = NSSize(width: 0, height: 1)
    return s
}()

func menuBar() {
    let r = NSRect(x: 0, y: 0, width: W, height: 24)
    frosted(NSBezierPath(rect: r), tint: 0.25)
    let f = NSFont.systemFont(ofSize: 13), bold = NSFont.systemFont(ofSize: 13, weight: .bold)
    text("Finder", NSRect(x: 16, y: 3, width: 80, height: 18), font: bold, color: ink)
    var x: CGFloat = 76
    for m in ["File", "Edit", "View", "Go", "Window", "Help"] {
        text(m, NSRect(x: x, y: 3, width: 80, height: 18), font: f, color: ink.withAlphaComponent(0.92))
        x += m.size(withAttributes: [.font: f]).width + 20
    }
    text("Mon 30 Nov  9:41", NSRect(x: W - 136, y: 3, width: 124, height: 18), font: f, color: ink, align: .right)
    symbol("wifi", center: CGPoint(x: W - 156, y: 12), size: 13)
    symbol("battery.75percent", center: CGPoint(x: W - 188, y: 12), size: 14)
    symbol("note.text", center: CGPoint(x: W - 222, y: 12), size: 14)      // AI Stickies' menu bar icon
}

struct StickerLook {
    var frame: NSRect
    var text: String
    var chrome: CGFloat = 0          // 0…1: the controls that appear when you click a sticker
    var reminder: String? = nil
    var ring: CGFloat = 0            // 0…1: orange glow when its reminder goes off
}

func sticker(_ s: StickerLook) {
    let f = s.frame
    let path = NSBezierPath(roundedRect: f, xRadius: 8, yRadius: 8)
    frosted(path, tint: 0.22)
    NSColor.white.withAlphaComponent(0.08).setStroke()
    path.lineWidth = 1
    path.stroke()
    text(s.text, NSRect(x: f.minX + 25, y: f.minY + 30, width: f.width - 40, height: f.height - 40),
         font: handwriting, color: ink, shadow: inkShadow)
    if let r = s.reminder {
        let small = NSFont.systemFont(ofSize: 11, weight: .medium)
        let w = r.size(withAttributes: [.font: small]).width + 18
        symbol("bell.fill", center: CGPoint(x: f.midX - w / 2 + 6, y: f.maxY - 10), size: 9, alpha: 0.7)
        text(r, NSRect(x: f.midX - w / 2 + 16, y: f.maxY - 17, width: w, height: 14), font: small, color: ink.withAlphaComponent(0.7))
    }
    if s.chrome > 0 {
        let a = s.chrome
        NSColor.white.withAlphaComponent(0.35 * a).setFill()
        NSBezierPath(roundedRect: NSRect(x: f.midX - 20, y: f.minY + 10.5, width: 40, height: 5), xRadius: 2.5, yRadius: 2.5).fill()
        let y = f.minY + 13
        symbol("plus", center: CGPoint(x: f.minX + 22, y: y), size: 13, alpha: 0.5 * a)
        symbol("bell", center: CGPoint(x: f.minX + 50, y: y), size: 13, alpha: 0.5 * a)
        symbol("sparkles", center: CGPoint(x: f.minX + 78, y: y), size: 13, alpha: 0.5 * a)
        symbol("textformat.size", center: CGPoint(x: f.maxX - 50, y: y), size: 13, alpha: 0.5 * a)
        symbol("xmark", center: CGPoint(x: f.maxX - 22, y: y), size: 13, alpha: 0.5 * a)
        NSColor.white.withAlphaComponent(0.3 * a).setStroke()
        for i in 1...3 {
            let o = CGFloat(i) * 4, p = NSBezierPath()
            p.move(to: NSPoint(x: f.maxX - o - 6, y: f.maxY - 6))
            p.line(to: NSPoint(x: f.maxX - 6, y: f.maxY - o - 6))
            p.lineWidth = 1.2
            p.stroke()
        }
    }
    if s.ring > 0 {
        NSGraphicsContext.saveGraphicsState()
        let glow = NSShadow()
        glow.shadowColor = hex(0xFF9500, 0.9 * s.ring)
        glow.shadowBlurRadius = 14
        glow.set()
        hex(0xFF9500, s.ring).setStroke()
        path.lineWidth = 2.5
        path.stroke()
        NSGraphicsContext.restoreGraphicsState()
    }
}

// The rainbow wheel for the Siri-style border, drawn once from thin coloured wedges, then rotated each frame.
let siriColors: [NSColor] = [0x2E7BFF, 0x8E5CFF, 0xFF4FD8, 0xFF8A3D, 0xFFD23F, 0x3DD9FF, 0x2E7BFF].map { hex(UInt32($0)) }
let wheelRadius: CGFloat = 300
let siriWheel: NSImage = {
    let d = wheelRadius * 2
    return NSImage(size: NSSize(width: d, height: d), flipped: false) { _ in
        let n = 360, c = CGPoint(x: wheelRadius, y: wheelRadius)
        for i in 0..<n {
            let f = CGFloat(i) / CGFloat(n) * CGFloat(siriColors.count - 1)
            let k = Int(f), col = siriColors[k].blended(withFraction: f - CGFloat(k), of: siriColors[min(k + 1, siriColors.count - 1)])!
            let a0 = CGFloat(i) / CGFloat(n) * 360, a1 = CGFloat(i + 1) / CGFloat(n) * 360 + 0.6   // tiny overlap hides seams
            let w = NSBezierPath()
            w.move(to: c)
            w.appendArc(withCenter: c, radius: wheelRadius * 1.5, startAngle: a0, endAngle: a1)
            w.close()
            col.setFill()
            w.fill()
        }
        return true
    }
}()

struct ChatLook {
    var frame: NSRect
    var appear: CGFloat
    var messages: [(String, String)]   // (who, text)
    var lastAlpha: CGFloat = 1         // fade-in of the newest message
    var thinking = false
    var typed = ""
    var caret = false
    var angle: CGFloat = 0
    var glow: CGFloat = 1              // brighter while thinking
}

func chat(_ c: ChatLook, _ ctx: CGContext) {
    guard c.appear > 0 else { return }
    let f = c.frame
    ctx.saveGState()
    ctx.setAlpha(c.appear)
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    let s = 0.96 + 0.04 * c.appear                       // opens with a small zoom
    ctx.translateBy(x: f.midX, y: f.midY); ctx.scaleBy(x: s, y: s); ctx.translateBy(x: -f.midX, y: -f.midY)

    let path = NSBezierPath(roundedRect: f, xRadius: 10, yRadius: 10)
    NSGraphicsContext.saveGraphicsState()                // window shadow
    let sh = NSShadow()
    sh.shadowColor = NSColor.black.withAlphaComponent(0.45)
    sh.shadowBlurRadius = 28
    sh.shadowOffset = NSSize(width: 0, height: 10)
    sh.set()
    NSColor.black.withAlphaComponent(0.3).setFill()
    path.fill()
    NSGraphicsContext.restoreGraphicsState()
    frosted(path, tint: 0.42)

    // Header
    text("✨ Claude", NSRect(x: f.minX + 14, y: f.minY + 9, width: 150, height: 18),
         font: .systemFont(ofSize: 12.5, weight: .semibold), color: ink.withAlphaComponent(0.85))
    symbol("square.and.pencil", center: CGPoint(x: f.maxX - 47, y: f.minY + 17), size: 13, alpha: 0.55)
    symbol("xmark", center: CGPoint(x: f.maxX - 20, y: f.minY + 17), size: 13, alpha: 0.55)

    // Conversation
    let body = NSFont.systemFont(ofSize: 13.5), label = NSFont.systemFont(ofSize: 11, weight: .semibold)
    let tx = f.minX + 19, tw = f.width - 38
    var y = f.minY + 42
    if c.messages.isEmpty && !c.thinking {
        text("Ask me anything. I can see what's written on this sticker, and I'll remember this conversation.",
             NSRect(x: tx, y: y, width: tw, height: 80), font: body, color: ink.withAlphaComponent(0.5), lineSpacing: 2)
    }
    var lines = c.messages
    if c.thinking { lines.append(("Claude", "thinking…")) }
    for (i, (who, msg)) in lines.enumerated() {
        let a: CGFloat = (i == lines.count - 1 && !c.thinking) ? c.lastAlpha : 1
        if i > 0 { y += 14 }
        text(who, NSRect(x: tx, y: y, width: tw, height: 16), font: label, color: ink.withAlphaComponent(0.5 * a))
        y += 17
        let color = msg == "thinking…" ? ink.withAlphaComponent(0.45) : ink.withAlphaComponent(a)
        let h = textHeight(msg, width: tw, font: body, lineSpacing: 2)
        text(msg, NSRect(x: tx, y: y, width: tw, height: h + 4), font: body, color: color, lineSpacing: 2)
        y += h
    }

    // Typing box
    let box = NSRect(x: f.minX + 10, y: f.maxY - 44, width: f.width - 20, height: 34)
    let bp = NSBezierPath(roundedRect: box, xRadius: 9, yRadius: 9)
    NSColor.white.withAlphaComponent(0.07).setFill(); bp.fill()
    NSColor.white.withAlphaComponent(0.15).setStroke(); bp.lineWidth = 1; bp.stroke()
    let input = NSFont.systemFont(ofSize: 13)
    if c.typed.isEmpty {
        text("Ask Claude…", NSRect(x: box.minX + 10, y: box.minY + 8, width: 250, height: 18), font: input, color: ink.withAlphaComponent(0.4))
    } else {
        text(c.typed, NSRect(x: box.minX + 10, y: box.minY + 8, width: 270, height: 18), font: input, color: ink)
    }
    if c.caret {
        let cx = box.minX + 10 + (c.typed.isEmpty ? 0 : c.typed.size(withAttributes: [.font: input]).width) + 1
        NSColor.white.setFill()
        NSRect(x: cx, y: box.minY + 9, width: 1.2, height: 16).fill()
    }
    symbol("arrow.up.circle.fill", center: CGPoint(x: box.maxX - 16, y: box.midY), size: 16, alpha: 0.8)

    // Siri-style border: sharp rainbow line plus softer glows inside, slowly turning.
    let cg = CGPath(roundedRect: f, cornerWidth: 10, cornerHeight: 10, transform: nil)
    // Sharp line on the edge, then many faint, widening rings so the glow fades smoothly inwards.
    let rings: [(CGFloat, CGFloat)] = [(3, 1)] + (1...12).map { (CGFloat($0) * 3.5, 0.045) }
    for (width, alpha) in rings {
        ctx.saveGState()
        ctx.addPath(cg); ctx.clip()
        ctx.addPath(cg); ctx.setLineWidth(width); ctx.replacePathWithStrokedPath(); ctx.clip()
        ctx.translateBy(x: f.midX, y: f.midY)
        ctx.rotate(by: c.angle)
        drawImage(siriWheel, in: NSRect(x: -wheelRadius, y: -wheelRadius, width: wheelRadius * 2, height: wheelRadius * 2),
                  alpha: min(1, alpha * (width > 3 ? c.glow : 1)))
        ctx.restoreGState()
    }
    ctx.endTransparencyLayer()
    ctx.restoreGState()
}

let appIcon: NSImage? = {
    let here = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
    return NSImage(contentsOf: here.appendingPathComponent("icon-preview.png"))
}()

func notification(progress p: CGFloat, title: String, body: String) {
    guard p > 0 else { return }
    let r = NSRect(x: W - 352 + (1 - p) * 380, y: 34, width: 340, height: 66)
    let path = NSBezierPath(roundedRect: r, xRadius: 16, yRadius: 16)
    NSGraphicsContext.saveGraphicsState()
    let sh = NSShadow()
    sh.shadowColor = NSColor.black.withAlphaComponent(0.35)
    sh.shadowBlurRadius = 20
    sh.shadowOffset = NSSize(width: 0, height: 6)
    sh.set()
    NSColor.black.withAlphaComponent(0.3).setFill(); path.fill()
    NSGraphicsContext.restoreGraphicsState()
    frosted(path, tint: 0.45)
    NSColor.white.withAlphaComponent(0.12).setStroke(); path.lineWidth = 1; path.stroke()
    if let icon = appIcon { drawImage(icon, in: NSRect(x: r.minX + 10, y: r.minY + 11, width: 44, height: 44)) }
    text(title, NSRect(x: r.minX + 62, y: r.minY + 14, width: 220, height: 18), font: .systemFont(ofSize: 13, weight: .semibold), color: ink)
    text("now", NSRect(x: r.maxX - 60, y: r.minY + 14, width: 48, height: 18), font: .systemFont(ofSize: 12),
         color: ink.withAlphaComponent(0.55), align: .right)
    text(body, NSRect(x: r.minX + 62, y: r.minY + 33, width: 260, height: 18), font: .systemFont(ofSize: 13), color: ink.withAlphaComponent(0.85))
}

/// The standard macOS arrow pointer (black with a white outline), tip at p.
func cursor(at p: CGPoint) {
    let pts: [(CGFloat, CGFloat)] = [(0, 0), (0, 17), (4.2, 13.2), (6.9, 19.3), (9.6, 18.1), (7, 12.2), (12.4, 12.2)]
    let a = NSBezierPath()
    a.move(to: NSPoint(x: p.x + pts[0].0, y: p.y + pts[0].1))
    for (x, y) in pts.dropFirst() { a.line(to: NSPoint(x: p.x + x, y: p.y + y)) }
    a.close()
    a.lineJoinStyle = .round
    NSGraphicsContext.saveGraphicsState()
    let sh = NSShadow()
    sh.shadowColor = NSColor.black.withAlphaComponent(0.35)
    sh.shadowBlurRadius = 3
    sh.shadowOffset = NSSize(width: 0, height: 1.5)
    sh.set()
    NSColor.white.setStroke(); a.lineWidth = 2.4; a.stroke()
    NSGraphicsContext.restoreGraphicsState()
    NSColor.black.setFill(); a.fill()
}
func clickRing(at p: CGPoint, progress k: CGFloat) {
    guard k > 0, k < 1 else { return }
    let r = 6 + 16 * k
    NSColor.white.withAlphaComponent(0.6 * (1 - k)).setStroke()
    let c = NSBezierPath(ovalIn: NSRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
    c.lineWidth = 2
    c.stroke()
}

// MARK: The story

let groceries = NSRect(x: 90, y: 110, width: 300, height: 200)
let callMum = NSRect(x: 90, y: 344, width: 250, height: 150)
let sunday = NSRect(x: 772, y: 128, width: 160, height: 132)
let chatFrame = NSRect(x: groceries.maxX + 8, y: groceries.minY, width: 330, height: 420)   // beside the sticker, like the app
let question = "What can I cook with this?"
let answer = """
Spinach & feta omelette 🍳
• Whisk 3 eggs with a splash of milk
• Wilt the spinach in a pan
• Pour in the eggs, crumble the feta on top
• Fold, and serve with toast
About 10 minutes.
"""

let sparkleButton = CGPoint(x: groceries.minX + 78, y: groceries.minY + 13)
let inputSpot = CGPoint(x: chatFrame.minX + 120, y: chatFrame.maxY - 27)
// Where the pointer is over time (seconds → position).
let path: [(Double, CGPoint)] = [
    (0.0, CGPoint(x: 690, y: 470)), (0.4, CGPoint(x: 690, y: 470)), (1.1, CGPoint(x: 260, y: 230)),
    (1.5, CGPoint(x: 260, y: 230)), (2.1, sparkleButton), (2.6, sparkleButton), (3.2, inputSpot), (99, inputSpot)]
let clicks: [(Double, CGPoint)] = [(1.15, CGPoint(x: 260, y: 230)), (2.15, sparkleButton), (3.25, inputSpot)]
let typeStart = 3.5, typeEnd = 5.7, sendAt = 6.0, answerAt = 8.2, ringAt = 10.4, fadeAt = 14.0

func pointer(_ t: Double) -> CGPoint {
    for i in 0..<(path.count - 1) where t <= path[i + 1].0 {
        let (a, pa) = path[i], (b, pb) = path[i + 1]
        return mix(pa, pb, seg(t, a, b))
    }
    return path.last!.1
}

/// Angle of the rainbow border: one turn every 6 s, 3.5× faster while Claude is thinking.
func borderAngle(_ t: Double) -> CGFloat {
    let turn = 2 * Double.pi / 6
    let fast = max(0, min(t, answerAt) - sendAt)
    return CGFloat(-(turn * t + 2.5 * turn * fast))
}

func frame(_ t: Double, _ ctx: CGContext) {
    drawImage(wallpaperImg, in: canvas)
    menuBar()

    let pulse = t >= ringAt ? CGFloat(0.55 + 0.45 * sin((t - ringAt) * 2 * .pi / 0.9)) * seg(t, ringAt, ringAt + 0.3) : 0
    sticker(StickerLook(frame: sunday, text: "Sunday 🏃\n10k run\nmeal prep"))
    sticker(StickerLook(frame: callMum, text: "Call Mum 📞\nbook the dentist", reminder: "Today, 18:00", ring: pulse))
    // Clicking the sticker shows its controls; they fade again once you click into the chat.
    let chrome = seg(t, 1.15, 1.3) * (1 - seg(t, 3.25, 3.4))
    sticker(StickerLook(frame: groceries, text: "Groceries\nspinach, eggs\nfeta, milk\nbread", chrome: chrome))

    var look = ChatLook(frame: chatFrame, appear: seg(t, 2.15, 2.45), messages: [])
    look.angle = borderAngle(t)
    if t < sendAt {
        let n = Int(Double(question.count) * Double(clamp(CGFloat((t - typeStart) / (typeEnd - typeStart)))))
        look.typed = String(question.prefix(n))
        look.caret = t >= 3.25 && (t >= typeStart && t <= typeEnd + 0.1 || Int(t * 2) % 2 == 0)
    } else {
        look.messages = [("You", question)]
        look.caret = Int(t * 2) % 2 == 0
        if t < answerAt {
            look.thinking = true
            look.glow = 1.75
        } else {
            look.messages.append(("Claude", answer))
            look.lastAlpha = seg(t, answerAt, answerAt + 0.3)
        }
    }
    chat(look, ctx)

    notification(progress: seg(t, ringAt, ringAt + 0.35), title: "Sticker reminder", body: "Call Mum 📞")

    let p = pointer(t)
    for (ct, cp) in clicks { clickRing(at: cp, progress: CGFloat((t - ct) / 0.4)) }
    cursor(at: p)
}

// MARK: Render frames, then make the GIF with ffmpeg

let fm = FileManager.default
let here = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
let frames = fm.temporaryDirectory.appendingPathComponent("ai-stickies-demo")
try? fm.removeItem(at: frames)
try! fm.createDirectory(at: frames, withIntermediateDirectories: true)

func png(_ img: CGImage, _ url: URL) {
    try! NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])!.write(to: url)
}
let first = render { frame(0, $0) }
let total = Int(DURATION * FPS)
for i in 0..<total {
    let t = Double(i) / FPS
    let img = render { ctx in
        frame(t, ctx)
        // Fade back to the opening frame so the loop is seamless.
        let k = seg(t, fadeAt - 0.5, DURATION)
        if k > 0 { drawImage(NSImage(cgImage: first, size: NSSize(width: W, height: H)), in: canvas, alpha: k) }
    }
    png(img, frames.appendingPathComponent(String(format: "f%04d.png", i)))
}
print("Rendered \(total) frames")

let ffmpeg = ["/opt/homebrew/bin/ffmpeg", "/usr/local/bin/ffmpeg"].first { fm.isExecutableFile(atPath: $0) }
guard let ff = ffmpeg else { print("ffmpeg not found (brew install ffmpeg); frames are in \(frames.path)"); exit(1) }
let out = here.appendingPathComponent("demo.gif")
let p = Process()
p.executableURL = URL(fileURLWithPath: ff)
p.arguments = ["-y", "-loglevel", "error", "-framerate", String(FPS), "-i", frames.appendingPathComponent("f%04d.png").path,
               // Ordered (bayer) dithering keeps unchanged areas identical between frames, so the GIF stays small.
               "-vf", "scale=\(Int(W)):-1:flags=lanczos,split[a][b];[a]palettegen=stats_mode=full:max_colors=256[p];[b][p]paletteuse=dither=bayer:bayer_scale=2:diff_mode=rectangle",
               "-loop", "0", out.path]
try! p.run()
p.waitUntilExit()
try? fm.removeItem(at: frames)
print(p.terminationStatus == 0 ? "Wrote \(out.path)" : "ffmpeg failed")
