// Draws the front-screen clock as raw RGB565 strips, high byte first. The phone joins one of each: time + day + date + battery = 128x160.
import AppKit
let out = CommandLine.arguments[1], W = 128
let teal = NSColor(red: 0.27, green: 0.82, blue: 0.78, alpha: 1), grey = NSColor(white: 0.72, alpha: 1)
func strip(_ name: String, _ h: Int, _ draw: () -> Void) {
    let c = CGContext(data: nil, width: W, height: h, bitsPerComponent: 8, bytesPerRow: W*4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.setFillColor(.black); c.fill(CGRect(x: 0, y: 0, width: W, height: h))
    NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false); draw(); c.flush()
    let p = c.data!.assumingMemoryBound(to: UInt8.self); var d = Data(capacity: W*h*2)
    for i in 0..<W*h { let v = UInt16(p[i*4]>>3)<<11 | UInt16(p[i*4+1]>>2)<<5 | UInt16(p[i*4+2]>>3); d.append(UInt8(v >> 8)); d.append(UInt8(v & 255)) }
    try! d.write(to: URL(fileURLWithPath: out + "/" + name))
}
func text(_ s: String, _ font: String, _ size: CGFloat, _ color: NSColor, _ y: CGFloat) {
    let a = NSAttributedString(string: s, attributes: [.font: NSFont(name: font, size: size)!, .foregroundColor: color])
    a.draw(at: NSPoint(x: (CGFloat(W) - a.size().width)/2, y: y))
}
for h in 0..<24 { for m in 0..<60 where h < 12 {
    strip(String(format: "t%02d%02d", h, m), 92) { text(String(format: "%d:%02d", h == 0 ? 12 : h, m), "DINCondensed-Bold", 76, .white, -8) } } }
for (i, d) in ["Monday","Tuesday","Wednesday","Thursday","Friday","Saturday","Sunday"].enumerated() { strip("w\(i+1)", 22) { text(d, "DINAlternate-Bold", 18, teal, 0) } }
let mon = ["January","February","March","April","May","June","July","August","September","October","November","December"], days = [31,29,31,30,31,30,31,31,30,31,30,31]
for m in 0..<12 { for d in 1...days[m] { strip(String(format: "d%02d%02d", m+1, d), 22) { text("\(d) \(mon[m])", "DINAlternate-Bold", 15, grey, 2) } } }
for b in 0...100 { strip("b\(b)", 24) {
    let r = NSRect(x: 24, y: 8, width: 80, height: 6); NSColor(white: 0.2, alpha: 1).setFill(); NSBezierPath(roundedRect: r, xRadius: 3, yRadius: 3).fill()
    (b <= 15 ? NSColor(red: 1, green: 0.3, blue: 0.25, alpha: 1) : teal).setFill()
    NSBezierPath(roundedRect: NSRect(x: 24, y: 8, width: max(6, CGFloat(b)*0.8), height: 6), xRadius: 3, yRadius: 3).fill() } }
// preview
if CommandLine.arguments.count > 2 {
    var raw = Data(); for f in ["t0530","w6","d1226","b39"] { raw.append(try! Data(contentsOf: URL(fileURLWithPath: out + "/" + f))) }
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: W, pixelsHigh: 160, bitsPerSample: 8, samplesPerPixel: 3, hasAlpha: false, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: W*3, bitsPerPixel: 24)!
    for i in 0..<W*160 { let v = Int(raw[i*2])<<8 | Int(raw[i*2+1]); rep.bitmapData![i*3] = UInt8((v>>11)*255/31); rep.bitmapData![i*3+1] = UInt8(((v>>5)&63)*255/63); rep.bitmapData![i*3+2] = UInt8((v&31)*255/31) }
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[2])); print("frame bytes", raw.count)
}
