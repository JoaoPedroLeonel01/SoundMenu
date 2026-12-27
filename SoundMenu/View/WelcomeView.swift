//
//  WelcomeView.swift
//  SoundMenu
//
//  Conteúdo da primeira abertura: o que o app faz e por que o macOS vai pedir a permissão de áudio.
//

import AppKit

final class WelcomeView: NSView {
    var onContinue: (() -> Void)?
    var onAnswered: (() -> Void)?

    private let button = FilledButton(title: "Continuar", target: nil, action: nil)

    init(appIcon: NSImage?) {
        super.init(frame: NSRect(x: 0, y: 0, width: 460, height: 510))

        let icon = NSImageView()
        icon.image = appIcon
        icon.imageScaling = .scaleProportionallyUpOrDown

        let title = NSTextField(labelWithString: "Boas-vindas ao SoundMenu")
        title.font = .systemFont(ofSize: 24, weight: .bold)

        let subtitle = NSTextField(labelWithString: "O volume de cada app, direto na barra de menus.")
        subtitle.font = .systemFont(ofSize: 14)
        subtitle.textColor = .secondaryLabelColor

        let rows = NSStackView(views: [
            Self.row(symbol: "slider.horizontal.3", title: "Um volume para cada app",
                     text: "Baixe a música sem baixar a chamada, ou silencie só o navegador."),
            Self.row(symbol: "waveform", title: "O macOS vai pedir uma permissão",
                     text: "Para mudar o volume de um app, o SoundMenu precisa receber o som dele. O sistema chama isso de gravação de áudio."),
            Self.row(symbol: "lock.fill", title: "Seu áudio não sai do Mac",
                     text: "O som é ajustado na hora. Nada é gravado nem enviado."),
        ])
        rows.orientation = .vertical
        rows.alignment = .leading
        rows.spacing = 18

        button.target = self
        button.action = #selector(continueClicked)
        button.keyEquivalent = "\r"

        for view in [icon, title, subtitle, rows, button] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            icon.topAnchor.constraint(equalTo: topAnchor, constant: 32),
            icon.centerXAnchor.constraint(equalTo: centerXAnchor),
            icon.widthAnchor.constraint(equalToConstant: 88),
            icon.heightAnchor.constraint(equalToConstant: 88),
            title.topAnchor.constraint(equalTo: icon.bottomAnchor, constant: 10),
            title.centerXAnchor.constraint(equalTo: centerXAnchor),
            subtitle.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 4),
            subtitle.centerXAnchor.constraint(equalTo: centerXAnchor),
            rows.topAnchor.constraint(equalTo: subtitle.bottomAnchor, constant: 26),
            rows.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 44),
            rows.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -44),
            button.centerXAnchor.constraint(equalTo: centerXAnchor),
            button.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -28),
            button.widthAnchor.constraint(equalToConstant: 200),
            button.heightAnchor.constraint(equalToConstant: 34),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Depois de "Continuar" o pedido do sistema aparece, e o botão passa a confirmar a resposta.
    @objc private func continueClicked() {
        button.title = "Já respondi"
        button.action = #selector(answeredClicked)
        button.needsDisplay = true
        onContinue?()
    }

    @objc private func answeredClicked() {
        button.isEnabled = false
        onAnswered?()
    }

    private static func row(symbol: String, title: String, text: String) -> NSView {
        let icon = NSImageView()
        icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        icon.symbolConfiguration = .init(pointSize: 18, weight: .medium)
        icon.contentTintColor = .brand

        let titleLabel = NSTextField(labelWithString: title)
        titleLabel.font = .systemFont(ofSize: 13, weight: .semibold)

        let textLabel = NSTextField(wrappingLabelWithString: text)
        textLabel.font = .systemFont(ofSize: 13)
        textLabel.textColor = .secondaryLabelColor
        textLabel.isSelectable = false

        let row = NSView()
        for view in [icon, titleLabel, textLabel] {
            view.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(view)
        }
        NSLayoutConstraint.activate([
            row.widthAnchor.constraint(equalToConstant: 372),
            icon.centerXAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
            icon.topAnchor.constraint(equalTo: row.topAnchor, constant: 4),
            titleLabel.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 42),
            titleLabel.topAnchor.constraint(equalTo: row.topAnchor),
            textLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            textLabel.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            textLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            textLabel.bottomAnchor.constraint(equalTo: row.bottomAnchor),
        ])
        return row
    }
}
