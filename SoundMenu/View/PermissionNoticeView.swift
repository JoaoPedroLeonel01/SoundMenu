//
//  PermissionNoticeView.swift
//  SoundMenu
//
//  Aviso exibido no menu quando falta a permissão de gravação de áudio do sistema.
//

import AppKit

final class PermissionNoticeView: NSView {
    var onOpenSettings: (() -> Void)?

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: AppVolumeRowView.width, height: 134))

        let icon = NSImageView()
        icon.image = NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: "Aviso")
        icon.symbolConfiguration = .init(pointSize: 16, weight: .regular)
        icon.contentTintColor = .warning

        let title = NSTextField(labelWithString: "Falta a permissão de áudio")
        title.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .semibold)

        let message = NSTextField(wrappingLabelWithString: "Ative o SoundMenu nos Ajustes para mudar o volume de cada app. Ele não grava nem envia o seu áudio.")
        message.font = .systemFont(ofSize: 12)
        message.isSelectable = false

        let button = FilledButton(title: "Abrir Ajustes", target: self, action: #selector(openSettings))

        for view in [icon, title, message, button] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            icon.centerXAnchor.constraint(equalTo: leadingAnchor, constant: 30),
            icon.centerYAnchor.constraint(equalTo: title.centerYAnchor),
            title.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 50),
            title.topAnchor.constraint(equalTo: topAnchor, constant: 14),
            message.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            message.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -22),
            message.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 3),
            button.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            button.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -14),
            button.widthAnchor.constraint(equalToConstant: 104),
            button.heightAnchor.constraint(equalToConstant: 26),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // Desenhado aqui (e não via layer) para a cor acompanhar o tema claro ou escuro.
    override func draw(_ dirtyRect: NSRect) {
        NSColor.warningBackground.setFill()
        NSBezierPath(roundedRect: bounds.insetBy(dx: 10, dy: 4), xRadius: 9, yRadius: 9).fill()
    }

    @objc private func openSettings() {
        onOpenSettings?()
    }
}

/// Botão preenchido com a cor da marca. O `bezelColor` padrão perde a cor em janelas inativas, como a do menu.
private final class FilledButton: NSButton {
    override func draw(_ dirtyRect: NSRect) {
        NSColor.brandButton.withSystemEffect(isHighlighted ? .pressed : .none).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 7, yRadius: 7).fill()

        let text = NSAttributedString(string: title, attributes: [
            .font: NSFont.systemFont(ofSize: 12, weight: .semibold),
            .foregroundColor: NSColor.white,
        ])
        let size = text.size()
        text.draw(at: NSPoint(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2))
    }
}
