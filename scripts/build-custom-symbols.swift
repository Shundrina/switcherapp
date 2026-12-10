// Будує власні символи Switcher (Symbol Image Set) з начерків у design/custom-icons.
//
// Запуск з кореня репозиторію (лише macOS 13+, бо потрібні булеві операції CGPath):
//
//   mkdir -p "$TMPDIR/symbols-mc"
//   swiftc -O -module-cache-path "$TMPDIR/symbols-mc" scripts/build-custom-symbols.swift -o "$TMPDIR/build-custom-symbols"
//   "$TMPDIR/build-custom-symbols" [тека-начерків] [каталог-ресурсів]
//
// `-module-cache-path` потрібен у пісочниці Claude Code: стандартний кеш модулів у /var/folders там
// недоступний на запис. Компілювати, а не запускати через `swift scripts/...`, — так само через пісочницю.
//
// На вході — design/custom-icons/{donut,kettle,tooth,broom}.svg (за замовчуванням): полотно 200×200,
// лінії товщиною 10,5 (`stroke`), заливки (`fill`), кола, групи з `translate(...)` / `rotate(...)`,
// маска з колами (укус пончика). Підтримано лише те, що є в цих начерках: абсолютні команди
// M L H V C Q A Z, дуги з rx == ry без повороту.
//
// На виході — Switcher/Assets.xcassets/custom.<назва>.symbolset/ (за замовчуванням): SVG у шаблоні
// SF Symbols v.2.0 (групи Notes, Guides, Symbols, лише варіант Regular-M) і Contents.json. Лінії
// перетворено на контури (`copy(strokingWithWidth:)`), усі частини злито в один контур (`union`),
// маску віднято (`subtracting`). Масштаб 0,83: лінія 10,5 стає 8,7 одиниці шаблону — як у системних
// символів Regular на 100 pt. Символ відцентровано посередині між базовою лінією й лінією великих літер.
//
// Перевірити результат: actool має скомпілювати каталог без попереджень, а модульний тест
// SwitchIconImageTests/customSymbolIsInAssetCatalog — побачити символи (`isSymbolImage`).

import CoreGraphics
import Foundation

// MARK: - Розбір SVG-path

func parsePath(_ d: String) -> CGMutablePath {
    var tokens: [String] = []
    var current = ""
    for ch in d {
        if ch.isLetter {
            if !current.isEmpty { tokens.append(current); current = "" }
            tokens.append(String(ch))
        } else if ch == " " || ch == "," || ch == "\n" || ch == "\t" {
            if !current.isEmpty { tokens.append(current); current = "" }
        } else if ch == "-" && !current.isEmpty {
            tokens.append(current); current = "-"
        } else {
            current.append(ch)
        }
    }
    if !current.isEmpty { tokens.append(current) }

    let path = CGMutablePath()
    var i = 0
    var command = ""
    var point = CGPoint.zero
    func number() -> CGFloat {
        defer { i += 1 }
        guard let value = Double(tokens[i]) else { fatalError("Не число: \(tokens[i])") }
        return CGFloat(value)
    }
    while i < tokens.count {
        if tokens[i].first!.isLetter { command = tokens[i]; i += 1 }
        switch command {
        case "M":
            point = CGPoint(x: number(), y: number()); path.move(to: point); command = "L"
        case "L":
            point = CGPoint(x: number(), y: number()); path.addLine(to: point)
        case "H":
            point = CGPoint(x: number(), y: point.y); path.addLine(to: point)
        case "V":
            point = CGPoint(x: point.x, y: number()); path.addLine(to: point)
        case "C":
            let c1 = CGPoint(x: number(), y: number()), c2 = CGPoint(x: number(), y: number())
            point = CGPoint(x: number(), y: number())
            path.addCurve(to: point, control1: c1, control2: c2)
        case "Q":
            let c = CGPoint(x: number(), y: number())
            point = CGPoint(x: number(), y: number())
            path.addQuadCurve(to: point, control: c)
        case "A":
            let rx = number(); _ = number(); _ = number()
            let large = number() != 0, sweep = number() != 0
            let end = CGPoint(x: number(), y: number())
            addArc(to: path, from: point, to: end, radius: rx, large: large, sweep: sweep)
            point = end
        case "Z":
            path.closeSubpath(); command = ""
        default:
            fatalError("Непідтримана команда «\(command)»")
        }
    }
    return path
}

/// Дуга SVG (rx == ry, без повороту): центр за SVG 1.1, додаток F.6.5. У системі з віссю y донизу
/// `sweep` = 1 — це зростання кута, тобто `clockwise: false` для CGPath.
func addArc(to path: CGMutablePath, from start: CGPoint, to end: CGPoint, radius: CGFloat, large: Bool, sweep: Bool) {
    let x1 = (start.x - end.x) / 2, y1 = (start.y - end.y) / 2
    var r = radius
    let lambda = (x1 * x1 + y1 * y1) / (r * r)
    if lambda > 1 { r *= sqrt(lambda) }
    let numerator = max(0, r * r * r * r - r * r * y1 * y1 - r * r * x1 * x1)
    var coefficient = sqrt(numerator / (r * r * y1 * y1 + r * r * x1 * x1))
    if large == sweep { coefficient = -coefficient }
    let center = CGPoint(x: coefficient * y1 + (start.x + end.x) / 2, y: -coefficient * x1 + (start.y + end.y) / 2)
    path.addArc(center: center, radius: r,
                startAngle: atan2(start.y - center.y, start.x - center.x),
                endAngle: atan2(end.y - center.y, end.x - center.x),
                clockwise: !sweep)
}

/// `translate(x y)` і `rotate(a cx cy)` у порядку SVG: найправіше перетворення діє першим.
func parseTransform(_ text: String?) -> CGAffineTransform {
    guard let text else { return .identity }
    var result = CGAffineTransform.identity
    let pattern = try! NSRegularExpression(pattern: #"(translate|rotate)\(([^)]*)\)"#)
    let matches = pattern.matches(in: text, range: NSRange(text.startIndex..., in: text))
    for match in matches.reversed() {
        let name = String(text[Range(match.range(at: 1), in: text)!])
        let args = text[Range(match.range(at: 2), in: text)!]
            .split(whereSeparator: { $0 == " " || $0 == "," }).compactMap { Double($0) }.map { CGFloat($0) }
        let step: CGAffineTransform
        switch name {
        case "translate":
            step = CGAffineTransform(translationX: args[0], y: args.count > 1 ? args[1] : 0)
        default:
            let (cx, cy) = args.count == 3 ? (args[1], args[2]) : (0, 0)
            step = CGAffineTransform(translationX: -cx, y: -cy)
                .concatenating(CGAffineTransform(rotationAngle: args[0] * .pi / 180))
                .concatenating(CGAffineTransform(translationX: cx, y: cy))
        }
        result = result.concatenating(step)
    }
    return result
}

func circle(_ attributes: [String: String]) -> CGPath {
    let cx = CGFloat(Double(attributes["cx"]!)!), cy = CGFloat(Double(attributes["cy"]!)!)
    let r = CGFloat(Double(attributes["r"]!)!)
    return CGPath(ellipseIn: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r), transform: nil)
}

// MARK: - Начерк → один контур

/// Читає начерк і зливає всі його частини в один контур (у координатах полотна 200×200).
final class SketchReader: NSObject, XMLParserDelegate {
    private var styles: [[String: String]] = [[:]]
    private var transforms: [CGAffineTransform] = [.identity]
    private var masks: [String: CGPath] = [:]
    private var currentMask: String?
    private var parts: [CGPath] = []

    static func glyph(from url: URL) -> CGPath {
        let reader = SketchReader()
        let parser = XMLParser(contentsOf: url)!
        parser.delegate = reader
        guard parser.parse(), !reader.parts.isEmpty else { fatalError("Не вдалося прочитати \(url.path)") }
        return reader.parts.dropFirst().reduce(reader.parts[0]) { $0.union($1) }
    }

    func parser(_ parser: XMLParser, didStartElement element: String, namespaceURI: String?,
                qualifiedName: String?, attributes: [String: String]) {
        var style = styles.last!
        for key in ["fill", "stroke", "stroke-width", "stroke-linecap", "stroke-linejoin", "fill-rule", "mask"] {
            if let value = attributes[key] { style[key] = value }
        }
        let transform = parseTransform(attributes["transform"]).concatenating(transforms.last!)

        switch element {
        case "mask":
            currentMask = attributes["id"]
        case "circle":
            if let mask = currentMask {
                // У масці чорне коло — те, що вирізається.
                if attributes["fill"] == "#000" {
                    masks[mask] = masks[mask].map { $0.union(circle(attributes)) } ?? circle(attributes)
                }
            } else {
                add(circle(attributes), transform: transform, style: style, isCircle: true)
            }
        case "path":
            let path = CGMutablePath()
            path.addPath(parsePath(attributes["d"]!), transform: transform)
            add(path, transform: .identity, style: style, isCircle: false)
        default:
            break
        }
        styles.append(style)
        transforms.append(transform)
    }

    func parser(_ parser: XMLParser, didEndElement element: String, namespaceURI: String?, qualifiedName: String?) {
        if element == "mask" { currentMask = nil }
        styles.removeLast()
        transforms.removeLast()
    }

    private func add(_ path: CGPath, transform: CGAffineTransform, style: [String: String], isCircle: Bool) {
        var shape: CGPath
        if style["fill"] == "none" {
            let cap: CGLineCap = switch style["stroke-linecap"] {
            case "round": .round
            case "square": .square
            default: .butt
            }
            let join: CGLineJoin = switch style["stroke-linejoin"] {
            case "round": .round
            case "bevel": .bevel
            default: .miter
            }
            let width = CGFloat(Double(style["stroke-width"] ?? "1")!)
            shape = path.copy(strokingWithWidth: width, lineCap: cap, lineJoin: join, miterLimit: 10)
                .normalized(using: .winding)
        } else if isCircle {
            shape = path
        } else {
            shape = path.normalized(using: style["fill-rule"] == "evenodd" ? .evenOdd : .winding)
        }
        // mask="url(#id)"
        if let mask = style["mask"], mask.hasPrefix("url(#"), mask.hasSuffix(")"),
           let cut = masks[String(mask.dropFirst(5).dropLast())] {
            shape = shape.subtracting(cut)
        }
        if transform != .identity {
            let moved = CGMutablePath(); moved.addPath(shape, transform: transform); shape = moved
        }
        parts.append(shape)
    }
}

// MARK: - Шаблон SF Symbols

/// Одиниць шаблону на піксель начерку: лінія 10,5 → 8,7 (як у SF Regular на 100 pt).
let scale: CGFloat = 0.83
let capHeight: CGFloat = 70.459
let sidebearing: CGFloat = 5
/// Центр стовпця Regular у шаблоні.
let regularColumnX: CGFloat = 1449.84

func format(_ value: CGFloat) -> String {
    var text = String(format: "%.3f", Double(value))
    while text.hasSuffix("0") { text.removeLast() }
    if text.hasSuffix(".") { text.removeLast() }
    return text == "-0" ? "0" : text
}

func svgPathData(_ path: CGPath) -> String {
    var out = ""
    path.applyWithBlock { element in
        let points = element.pointee.points
        func p(_ i: Int) -> String { "\(format(points[i].x)) \(format(points[i].y))" }
        switch element.pointee.type {
        case .moveToPoint: out += "M" + p(0)
        case .addLineToPoint: out += "L" + p(0)
        case .addQuadCurveToPoint: out += "Q" + p(0) + " " + p(1)
        case .addCurveToPoint: out += "C" + p(0) + " " + p(1) + " " + p(2)
        case .closeSubpath: out += "Z"
        @unknown default: break
        }
    }
    return out
}

func template(name: String, glyph: CGPath) -> String {
    let box = glyph.boundingBoxOfPath
    let transform = CGAffineTransform(translationX: -box.midX, y: -box.midY)
        .concatenating(CGAffineTransform(scaleX: scale, y: scale))
        .concatenating(CGAffineTransform(translationX: sidebearing + box.width * scale / 2, y: -capHeight / 2))
    let placed = CGMutablePath()
    placed.addPath(glyph, transform: transform)
    let width = box.width * scale + 2 * sidebearing
    let left = regularColumnX - width / 2
    let right = left + width
    print("\(name): \(format(box.width * scale)) × \(format(box.height * scale)) одиниць, лінія \(format(10.5 * scale))")

    let guide = "fill:none;stroke:#27AAE1;opacity:1;stroke-width:0.5;"
    let margin = "fill:none;stroke:#00AEEF;stroke-width:0.5;opacity:1.0;"
    let text = "stroke:none;fill:black;font-family:sans-serif;font-size:13;"
    return """
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd">
    <!-- Власний символ Switcher «\(name)»: контури з начерку design/custom-icons (лінії перетворено на контури). -->
    <svg version="1.1" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="3300" height="2200">
     <g id="Notes">
      <rect height="2200" id="artboard" style="fill:white;opacity:1" width="3300" x="0" y="0"/>
      <line style="fill:none;stroke:black;opacity:1;stroke-width:0.5;" x1="263" x2="3036" y1="292" y2="292"/>
      <text style="\(text)font-weight:bold;" transform="matrix(1 0 0 1 263 322)">Weight/Scale Variations</text>
      <text style="\(text)text-anchor:middle;" transform="matrix(1 0 0 1 1449.84 322)">Regular</text>
      <text style="\(text)" transform="matrix(1 0 0 1 263 1156)">Medium</text>
      <text id="template-version" style="\(text)text-anchor:end;" transform="matrix(1 0 0 1 3036 1933)">Template v.2.0</text>
      <text style="\(text)text-anchor:end;" transform="matrix(1 0 0 1 3036 1951)">Requires Xcode 12 or greater</text>
      <text id="descriptive-name" style="\(text)text-anchor:end;" transform="matrix(1 0 0 1 3036 1969)">Generated from \(name)</text>
      <text style="\(text)text-anchor:end;" transform="matrix(1 0 0 1 3036 1987)">Typeset at 100 points</text>
     </g>
     <g id="Guides">
      <line id="Baseline-S" style="\(guide)" x1="263" x2="3036" y1="696" y2="696"/>
      <line id="Capline-S" style="\(guide)" x1="263" x2="3036" y1="625.541" y2="625.541"/>
      <line id="Baseline-M" style="\(guide)" x1="263" x2="3036" y1="1126" y2="1126"/>
      <line id="Capline-M" style="\(guide)" x1="263" x2="3036" y1="1055.54" y2="1055.54"/>
      <line id="Baseline-L" style="\(guide)" x1="263" x2="3036" y1="1556" y2="1556"/>
      <line id="Capline-L" style="\(guide)" x1="263" x2="3036" y1="1485.54" y2="1485.54"/>
      <line id="left-margin-Regular-M" style="\(margin)" x1="\(format(left))" x2="\(format(left))" y1="1030.79" y2="1150.12"/>
      <line id="right-margin-Regular-M" style="\(margin)" x1="\(format(right))" x2="\(format(right))" y1="1030.79" y2="1150.12"/>
     </g>
     <g id="Symbols">
      <g id="Regular-M" transform="matrix(1 0 0 1 \(format(left)) 1126)">
       <path d="\(svgPathData(placed))"/>
      </g>
     </g>
    </svg>

    """
}

func contents(_ name: String) -> String {
    """
    {
      "info" : {
        "author" : "xcode",
        "version" : 1
      },
      "symbols" : [
        {
          "filename" : "\(name).svg",
          "idiom" : "universal"
        }
      ]
    }

    """
}

// MARK: - Запуск

let arguments = CommandLine.arguments
let sketches = URL(fileURLWithPath: arguments.count > 1 ? arguments[1] : "design/custom-icons")
let catalog = URL(fileURLWithPath: arguments.count > 2 ? arguments[2] : "Switcher/Assets.xcassets")

for sketch in ["donut", "kettle", "tooth", "broom"] {
    let name = "custom.\(sketch)"
    let glyph = SketchReader.glyph(from: sketches.appendingPathComponent("\(sketch).svg"))
    let folder = catalog.appendingPathComponent("\(name).symbolset")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    // Без `atomically`: у пісочниці тимчасова тека для атомарного запису недоступна.
    try template(name: name, glyph: glyph)
        .write(to: folder.appendingPathComponent("\(name).svg"), atomically: false, encoding: .utf8)
    try contents(name).write(to: folder.appendingPathComponent("Contents.json"), atomically: false, encoding: .utf8)
}
