//
//  EmptyAppsView.swift
//  SoundMenu
//
//  Mensagem exibida no lugar da lista quando não há nenhum app aberto.
//

import AppKit

final class EmptyAppsView: NSView {
    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: AppVolumeRowView.width, height: 76))

        let title = NSTextField(labelWithString: "Nenhum app aberto")
        title.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .semibold)

        let message = NSTextField(labelWithString: "Abra um app para ajustar o volume dele aqui.")
        message.font = .systemFont(ofSize: 12)
        message.textColor = .secondaryLabelColor

        let stack = NSStackView(views: [title, message])
        stack.orientation = .vertical
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
