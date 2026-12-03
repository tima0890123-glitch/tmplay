import SwiftUI
import UIKit

enum AccentOption: String, CaseIterable, Identifiable {
    case lilac
    case violet
    case blue
    case teal
    case coral
    case green
    case mint
    case amber

    var id: String { rawValue }

    var title: String {
        switch self {
        case .lilac: "Lilac"
        case .violet: "Iris"
        case .blue: "Cobalt"
        case .teal: "Lagoon"
        case .coral: "Coral"
        case .green: "Sage"
        case .mint: "Light Green"
        case .amber: "Marigold"
        }
    }

    // Material 3 shifts accents to lighter tones in dark mode and darker tones in light mode.
    var color: Color {
        Color(uiColor: UIColor { traits in
            let hex: UInt32
            switch (self, traits.userInterfaceStyle == .dark) {
            case (.lilac, false): hex = 0x9275C8
            case (.lilac, true): hex = 0xD0BCFF
            case (.violet, false): hex = 0x6750A4
            case (.violet, true): hex = 0xD0BCFF
            case (.blue, false): hex = 0x315DA8
            case (.blue, true): hex = 0xB9D0FF
            case (.teal, false): hex = 0x176B68
            case (.teal, true): hex = 0xA7E6DC
            case (.coral, false): hex = 0xA44252
            case (.coral, true): hex = 0xFFC2CB
            case (.green, false): hex = 0x466B3B
            case (.green, true): hex = 0xC3E9B3
            case (.mint, false): hex = 0x5B824F
            case (.mint, true): hex = 0xC7E8B7
            case (.amber, false): hex = 0x845400
            case (.amber, true): hex = 0xFFDB9A
            }
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }

    var swatchColor: Color {
        switch self {
        case .lilac: Color(hex: 0xD0BCFF)
        case .violet: Color(hex: 0xB39DDB)
        case .blue: Color(hex: 0xB9D0FF)
        case .teal: Color(hex: 0xA7E6DC)
        case .coral: Color(hex: 0xFFC2CB)
        case .green: Color(hex: 0xC3E9B3)
        case .mint: Color(hex: 0xC7E8B7)
        case .amber: Color(hex: 0xFFDB9A)
        }
    }
}

struct TMWavyCircleShape: Shape {
    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) * 0.5 - 2.2
        let amplitude = min(radius * 0.07, 1.8)
        let samples = 720
        var path = Path()
        for index in 0...samples {
            let angle = 2 * Double.pi * Double(index) / Double(samples) - Double.pi / 2
            let radialWave = Double(amplitude) * sin(16 * angle)
            let r = Double(radius) + radialWave
            let point = CGPoint(
                x: center.x + CGFloat(r * cos(angle)),
                y: center.y + CGFloat(r * sin(angle))
            )
            if index == 0 { path.move(to: point) }
            else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

struct TMWavyCapsuleShape: Shape {
    func path(in rect: CGRect) -> Path {
        let bounds = rect.insetBy(dx: 1.8, dy: 1.8)
        let radius = min(bounds.height / 2, bounds.width / 2)
        let centerY = bounds.midY
        let leftTangent = bounds.minX + radius
        let rightTangent = bounds.maxX - radius
        let straightLength = max(0, rightTangent - leftTangent)
        let arcLength = Double.pi * Double(radius)
        let perimeter = 2 * Double(straightLength) + 2 * arcLength
        let samples = max(160, Int(perimeter * 1.8))
        let amplitude: CGFloat = 1.15
        var path = Path()

        for index in 0...samples {
            let distance = perimeter * Double(index) / Double(samples)
            let pointAndNormal: (CGPoint, CGVector)
            if distance < Double(straightLength) {
                let x = leftTangent + CGFloat(distance)
                pointAndNormal = (CGPoint(x: x, y: centerY - radius), CGVector(dx: 0, dy: -1))
            } else if distance < Double(straightLength) + arcLength {
                let angle = -Double.pi / 2 + (distance - Double(straightLength)) / Double(radius)
                let normal = CGVector(dx: cos(angle), dy: sin(angle))
                pointAndNormal = (
                    CGPoint(x: rightTangent + radius * normal.dx, y: centerY + radius * normal.dy),
                    normal
                )
            } else if distance < 2 * Double(straightLength) + arcLength {
                let local = distance - Double(straightLength) - arcLength
                pointAndNormal = (
                    CGPoint(x: rightTangent - CGFloat(local), y: centerY + radius),
                    CGVector(dx: 0, dy: 1)
                )
            } else {
                let local = distance - 2 * Double(straightLength) - arcLength
                let angle = Double.pi / 2 + local / Double(radius)
                let normal = CGVector(dx: cos(angle), dy: sin(angle))
                pointAndNormal = (
                    CGPoint(x: leftTangent + radius * normal.dx, y: centerY + radius * normal.dy),
                    normal
                )
            }
            let wave = amplitude * sin(2 * Double.pi * 8 * distance / perimeter)
            let point = CGPoint(
                x: pointAndNormal.0.x + CGFloat(wave) * pointAndNormal.1.dx,
                y: pointAndNormal.0.y + CGFloat(wave) * pointAndNormal.1.dy
            )
            if index == 0 { path.move(to: point) }
            else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

enum BackgroundPaletteOption: String, CaseIterable, Identifiable {
    case system
    case porcelain
    case lavender
    case lightGreen
    case black
    case midnight
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "System"
        case .porcelain: "Porcelain"
        case .lavender: "Lavender"
        case .lightGreen: "Light Green"
        case .black: "Black"
        case .midnight: "Midnight"
        case .custom: "Custom"
        }
    }

    var color: Color {
        switch self {
        case .system: Color.tmBackground
        case .porcelain: Color(hex: 0xFBF9FF)
        case .lavender: Color(hex: 0xF1ECFA)
        case .lightGreen: Color(hex: 0xEFF7E8)
        case .black: Color(hex: 0x000000)
        case .midnight: Color(hex: 0x10111C)
        case .custom:
            Color(hex: UInt32(UserDefaults.standard.string(forKey: "tmplay.customBackgroundHex") ?? "FBF9FF", radix: 16) ?? 0xFBF9FF)
        }
    }

    var appearance: SonicAppearance? {
        switch self {
        case .system, .custom: nil
        case .porcelain, .lavender, .lightGreen: .light
        case .black, .midnight: .dark
        }
    }

    static func appearance(forCustomHex hex: String) -> SonicAppearance {
        let value = UInt32(hex, radix: 16) ?? 0xFBF9FF
        let red = Double((value >> 16) & 0xFF) / 255
        let green = Double((value >> 8) & 0xFF) / 255
        let blue = Double(value & 0xFF) / 255
        let luminance = 0.2126 * red + 0.7152 * green + 0.0722 * blue
        return luminance < 0.48 ? .dark : .light
    }
}

struct ArtworkPalette {
    let accent: Color
    let soft: Color
    let deep: Color
    let accentName: String

    static let all: [ArtworkPalette] = [
        ArtworkPalette(accent: Color(hex: 0x6750A4), soft: Color(hex: 0xD7C8FF), deep: Color(hex: 0x35265E), accentName: "iris"),
        ArtworkPalette(accent: Color(hex: 0x176B68), soft: Color(hex: 0xA7E6DC), deep: Color(hex: 0x123D43), accentName: "lagoon"),
        ArtworkPalette(accent: Color(hex: 0xA44252), soft: Color(hex: 0xFFC2CB), deep: Color(hex: 0x5F2334), accentName: "coral"),
        ArtworkPalette(accent: Color(hex: 0x315DA8), soft: Color(hex: 0xB9D0FF), deep: Color(hex: 0x213A66), accentName: "cobalt"),
        ArtworkPalette(accent: Color(hex: 0x466B3B), soft: Color(hex: 0xC3E9B3), deep: Color(hex: 0x283F2A), accentName: "sage"),
        ArtworkPalette(accent: Color(hex: 0x845400), soft: Color(hex: 0xFFDB9A), deep: Color(hex: 0x523700), accentName: "marigold"),
        ArtworkPalette(accent: Color(hex: 0x72566F), soft: Color(hex: 0xF2C8E9), deep: Color(hex: 0x463044), accentName: "plum"),
        ArtworkPalette(accent: Color(hex: 0x496276), soft: Color(hex: 0xC5E7FF), deep: Color(hex: 0x263E4F), accentName: "mist")
    ]

    static func palette(for index: Int) -> ArtworkPalette {
        all[abs(index) % all.count]
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }

    static var tmBackground: Color {
        Color(uiColor: UIColor { traits in
            switch BackgroundPaletteOption(rawValue: UserDefaults.standard.string(forKey: "tmplay.backgroundPalette") ?? "system") ?? .system {
            case .system:
                return traits.userInterfaceStyle == .dark
                    ? UIColor(red: 0, green: 0, blue: 0, alpha: 1)
                    : UIColor(red: 0.972, green: 0.961, blue: 0.988, alpha: 1)
            case .porcelain: return UIColor(red: 0.984, green: 0.976, blue: 1, alpha: 1)
            case .lavender: return UIColor(red: 0.945, green: 0.925, blue: 0.98, alpha: 1)
            case .lightGreen: return UIColor(red: 0.937, green: 0.969, blue: 0.91, alpha: 1)
            case .black: return UIColor(red: 0, green: 0, blue: 0, alpha: 1)
            case .midnight: return UIColor(red: 0.063, green: 0.067, blue: 0.11, alpha: 1)
            case .custom:
                let value = UInt32(UserDefaults.standard.string(forKey: "tmplay.customBackgroundHex") ?? "FBF9FF", radix: 16) ?? 0xFBF9FF
                return UIColor(
                    red: CGFloat((value >> 16) & 0xFF) / 255,
                    green: CGFloat((value >> 8) & 0xFF) / 255,
                    blue: CGFloat(value & 0xFF) / 255,
                    alpha: 1
                )
            }
        })
    }

    static var tmSurface: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.112, green: 0.106, blue: 0.125, alpha: 1)
                : UIColor(red: 1, green: 0.996, blue: 1, alpha: 1)
        })
    }

    static var tmSurfaceVariant: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.19, green: 0.18, blue: 0.21, alpha: 1)
                : UIColor(red: 0.91, green: 0.89, blue: 0.93, alpha: 1)
        })
    }

    static var tmSurfaceContainerLow: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.10, green: 0.095, blue: 0.112, alpha: 1)
                : UIColor(red: 0.956, green: 0.945, blue: 0.973, alpha: 1)
        })
    }

    static var tmSurfaceContainerHigh: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.16, green: 0.15, blue: 0.18, alpha: 1)
                : UIColor(red: 0.925, green: 0.914, blue: 0.941, alpha: 1)
        })
    }

    static var tmOutlineVariant: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.29, green: 0.27, blue: 0.32, alpha: 1)
                : UIColor(red: 0.80, green: 0.78, blue: 0.83, alpha: 1)
        })
    }

    static var tmOnPrimary: Color { .white }

    var tmHexString: String? {
        let color = UIColor(self)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        guard color.getRed(&red, green: &green, blue: &blue, alpha: &alpha) else { return nil }
        return String(
            format: "%02X%02X%02X",
            Int((red * 255).rounded()),
            Int((green * 255).rounded()),
            Int((blue * 255).rounded())
        )
    }

    static var tmOnSurface: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.91, green: 0.89, blue: 0.93, alpha: 1)
                : UIColor(red: 0.12, green: 0.11, blue: 0.15, alpha: 1)
        })
    }

    static var tmMuted: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.73, green: 0.70, blue: 0.76, alpha: 1)
                : UIColor(red: 0.40, green: 0.38, blue: 0.44, alpha: 1)
        })
    }
}

private struct TMAccentKey: EnvironmentKey {
    static let defaultValue = AccentOption.lilac.color
}

extension EnvironmentValues {
    var tmAccent: Color {
        get { self[TMAccentKey.self] }
        set { self[TMAccentKey.self] = newValue }
    }
}
