import SwiftUI
import CoreText

enum CafeType {
    // Bind the actual bundled face. Name-based lookup can resolve a fallback
    // when a SwiftUI control first lays out before app font registration.
    private static let face: CGFont = {
        guard let url = Bundle.main.url(forResource:"Itim-Regular",withExtension:"ttf",subdirectory:"Fonts"),
              let data = CGDataProvider(url:url as CFURL), let font = CGFont(data),
              font.postScriptName as String? == "Itim-Regular" else {
            preconditionFailure("Bundled Itim font is missing or invalid")
        }
        return font
    }()
    static func font(_ size: CGFloat) -> Font {
        Font(CTFontCreateWithGraphicsFont(face, size, nil, nil))
    }
}
