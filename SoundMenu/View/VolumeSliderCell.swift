//
//  VolumeSliderCell.swift
//  SoundMenu
//
//  Slider com a barra na cor da marca. O `trackFillColor` padrão fica cinza em
//  janelas inativas, como a do menu, então a barra é desenhada aqui.
//

import AppKit

final class VolumeSliderCell: NSSliderCell {
    var fillColor: NSColor = .brand {
        didSet { controlView?.needsDisplay = true }
    }

    override func drawBar(inside rect: NSRect, flipped: Bool) {
        let track = NSRect(x: rect.minX, y: rect.midY - 2, width: rect.width, height: 4)
        NSColor.quaternaryLabelColor.setFill()
        NSBezierPath(roundedRect: track, xRadius: 2, yRadius: 2).fill()

        var filled = track
        filled.size.width = min(max(knobRect(flipped: flipped).midX - track.minX, 0), track.width)
        fillColor.setFill()
        NSBezierPath(roundedRect: filled, xRadius: 2, yRadius: 2).fill()
    }
}
