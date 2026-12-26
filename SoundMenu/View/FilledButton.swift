//
//  FilledButton.swift
//  SoundMenu
//

import AppKit

/// Botão preenchido com a cor da marca. O `bezelColor` padrão perde a cor em janelas inativas, como a do menu.
final class FilledButton: NSButton {
    override func draw(_ dirtyRect: NSRect) {
        let color = NSColor.brandButton.withSystemEffect(isHighlighted ? .pressed : .none)
        color.withAlphaComponent(isEnabled ? 1 : 0.5).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 7, yRadius: 7).fill()

        let text = NSAttributedString(string: title, attributes: [
            .font: NSFont.systemFont(ofSize: bounds.height > 30 ? 14 : 12, weight: .semibold),
            .foregroundColor: NSColor.white,
        ])
        let size = text.size()
        text.draw(at: NSPoint(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2))
    }
}
