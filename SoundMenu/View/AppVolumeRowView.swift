//
//  AppVolumeRowView.swift
//  SoundMenu
//
//  Linha do menu para um app: ícone, nome, slider e botão de mudo.
//  A view não conhece o model; ela só repassa as ações para o delegate (controller).
//

import AppKit

protocol AppVolumeRowViewDelegate: AnyObject {
    func rowView(_ rowView: AppVolumeRowView, didChangeVolume volume: Float)
    func rowViewDidToggleMute(_ rowView: AppVolumeRowView)
    func rowViewDidRequestRetry(_ rowView: AppVolumeRowView)
}

final class AppVolumeRowView: NSView {
    enum Style {
        /// App tocando: duas linhas, com porcentagem e slider largo.
        case large
        /// App parado: uma linha só, com slider curto.
        case compact
    }

    enum Control {
        case available
        /// Sem permissão de áudio: a linha aparece apagada.
        case disabled
        /// O tap não pôde ser criado: no lugar do slider aparece o botão "Tentar".
        case failed
    }

    static let width: CGFloat = 320

    let bundleID: String
    weak var delegate: AppVolumeRowViewDelegate?

    private let name: String
    private let style: Style
    private let iconView = NSImageView()
    private let nameLabel = NSTextField(labelWithString: "")
    private let playingIndicator = NSImageView()
    private let percentLabel = NSTextField(labelWithString: "")
    private let muteButton = NSButton()
    private let slider = NSSlider()
    private let sliderCell = VolumeSliderCell()
    private let failureLabel = NSTextField(labelWithString: "Sem controle: toca em 100%")
    private let warningIcon = NSImageView()
    private let retryButton = NSButton()

    init(bundleID: String, name: String, icon: NSImage?, style: Style) {
        self.bundleID = bundleID
        self.name = name
        self.style = style
        super.init(frame: NSRect(x: 0, y: 0, width: Self.width, height: style == .large ? 56 : 32))
        nameLabel.stringValue = name
        iconView.image = icon
        setUpViews()
        setUpLayout()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(volume: Float, isMuted: Bool, control: Control) {
        let isFailed = control == .failed
        let isDisabled = control == .disabled
        let isDimmed = isDisabled || (isMuted && !isFailed)

        iconView.alphaValue = isDisabled ? 0.5 : 1
        nameLabel.textColor = isDimmed ? .secondaryLabelColor : .labelColor
        playingIndicator.isHidden = style == .compact || isFailed
        playingIndicator.contentTintColor = isMuted ? .tertiaryLabelColor : .brand

        slider.isHidden = isFailed
        slider.isEnabled = !isDisabled
        slider.floatValue = volume
        sliderCell.fillColor = isDimmed ? .tertiaryLabelColor : .brand

        percentLabel.isHidden = style == .compact || isFailed
        percentLabel.stringValue = isMuted ? "Mudo" : "\(Int((volume * 100).rounded()))%"
        percentLabel.textColor = isDraggingSlider ? .brand : .secondaryLabelColor

        muteButton.isHidden = isFailed
        muteButton.isEnabled = !isDisabled
        muteButton.image = NSImage(systemSymbolName: speakerSymbol(volume: volume, isMuted: isMuted), accessibilityDescription: nil)
        muteButton.contentTintColor = isMuted && !isDisabled ? .brand : .secondaryLabelColor
        muteButton.setAccessibilityLabel(isMuted ? "Ativar som de \(name)" : "Silenciar \(name)")

        failureLabel.isHidden = style == .compact || !isFailed
        warningIcon.isHidden = !isFailed
        retryButton.isHidden = !isFailed
    }

    private func speakerSymbol(volume: Float, isMuted: Bool) -> String {
        if isMuted || volume == 0 { return "speaker.slash.fill" }
        if volume < 0.34 { return "speaker.wave.1.fill" }
        if volume < 0.67 { return "speaker.wave.2.fill" }
        return "speaker.wave.3.fill"
    }

    /// Verdadeiro só durante o arraste: a última ação do slider chega com o evento de soltar o botão.
    private var isDraggingSlider = false

    // MARK: - Ações

    @objc private func sliderChanged(_ sender: NSSlider) {
        let event = NSApp.currentEvent?.type
        isDraggingSlider = event == .leftMouseDown || event == .leftMouseDragged
        delegate?.rowView(self, didChangeVolume: sender.floatValue)
    }

    @objc private func muteClicked(_ sender: NSButton) {
        delegate?.rowViewDidToggleMute(self)
    }

    @objc private func retryClicked(_ sender: NSButton) {
        delegate?.rowViewDidRequestRetry(self)
    }

    // MARK: - Aparência

    private func setUpViews() {
        iconView.imageScaling = .scaleProportionallyUpOrDown

        nameLabel.font = .systemFont(ofSize: NSFont.systemFontSize, weight: style == .large ? .medium : .regular)
        nameLabel.lineBreakMode = .byTruncatingTail
        nameLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        playingIndicator.image = NSImage(systemSymbolName: "waveform", accessibilityDescription: "Tocando")
        playingIndicator.symbolConfiguration = .init(pointSize: 10, weight: .semibold)

        percentLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        percentLabel.alignment = .right

        muteButton.isBordered = false
        muteButton.imagePosition = .imageOnly
        muteButton.imageScaling = .scaleProportionallyDown
        muteButton.target = self
        muteButton.action = #selector(muteClicked(_:))

        slider.cell = sliderCell // Antes das outras propriedades: elas ficam guardadas na cell.
        slider.minValue = 0
        slider.maxValue = 1
        slider.isContinuous = true
        slider.controlSize = .small
        slider.target = self
        slider.action = #selector(sliderChanged(_:))
        slider.setAccessibilityLabel("Volume de \(name)")

        failureLabel.font = .systemFont(ofSize: 12)
        failureLabel.textColor = .secondaryLabelColor

        warningIcon.image = NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: "Sem controle: toca em 100%")
        warningIcon.contentTintColor = .warning
        warningIcon.toolTip = failureLabel.stringValue

        retryButton.isBordered = false
        retryButton.attributedTitle = NSAttributedString(string: "Tentar", attributes: [
            .font: NSFont.systemFont(ofSize: 12, weight: .semibold),
            .foregroundColor: NSColor.brand,
        ])
        retryButton.target = self
        retryButton.action = #selector(retryClicked(_:))
        retryButton.setAccessibilityLabel("Tentar controlar \(name) de novo")

        for view in [iconView, nameLabel, playingIndicator, percentLabel, muteButton, slider, failureLabel, warningIcon, retryButton] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
    }

    // MARK: - Layout

    private func setUpLayout() {
        let iconSize: CGFloat = style == .large ? 32 : 20
        let right = trailingAnchor

        NSLayoutConstraint.activate([
            iconView.centerXAnchor.constraint(equalTo: leadingAnchor, constant: 30),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: iconSize),
            iconView.heightAnchor.constraint(equalToConstant: iconSize),

            nameLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 58),
            playingIndicator.leadingAnchor.constraint(equalTo: nameLabel.trailingAnchor, constant: 6),
            playingIndicator.centerYAnchor.constraint(equalTo: nameLabel.centerYAnchor),

            percentLabel.trailingAnchor.constraint(equalTo: right, constant: -14),
            percentLabel.centerYAnchor.constraint(equalTo: nameLabel.centerYAnchor),
            percentLabel.widthAnchor.constraint(equalToConstant: 44),

            muteButton.centerXAnchor.constraint(equalTo: right, constant: -22),
            muteButton.centerYAnchor.constraint(equalTo: slider.centerYAnchor),
            muteButton.widthAnchor.constraint(equalToConstant: 20),
            muteButton.heightAnchor.constraint(equalToConstant: 18),

            slider.trailingAnchor.constraint(equalTo: right, constant: -48),
            retryButton.trailingAnchor.constraint(equalTo: right, constant: -14),
            warningIcon.widthAnchor.constraint(equalToConstant: 16),
            warningIcon.heightAnchor.constraint(equalToConstant: 16),
            failureLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            failureLabel.centerYAnchor.constraint(equalTo: slider.centerYAnchor),
            retryButton.centerYAnchor.constraint(equalTo: slider.centerYAnchor),
        ])

        switch style {
        case .large:
            NSLayoutConstraint.activate([
                nameLabel.centerYAnchor.constraint(equalTo: topAnchor, constant: 17),
                playingIndicator.trailingAnchor.constraint(lessThanOrEqualTo: percentLabel.leadingAnchor, constant: -8),
                slider.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
                slider.centerYAnchor.constraint(equalTo: topAnchor, constant: 38),
                warningIcon.trailingAnchor.constraint(equalTo: right, constant: -14),
                warningIcon.centerYAnchor.constraint(equalTo: nameLabel.centerYAnchor),
            ])
        case .compact:
            NSLayoutConstraint.activate([
                nameLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
                nameLabel.trailingAnchor.constraint(lessThanOrEqualTo: slider.leadingAnchor, constant: -8),
                slider.centerYAnchor.constraint(equalTo: centerYAnchor),
                slider.widthAnchor.constraint(equalToConstant: 90),
                warningIcon.trailingAnchor.constraint(equalTo: retryButton.leadingAnchor, constant: -6),
                warningIcon.centerYAnchor.constraint(equalTo: centerYAnchor),
            ])
        }
    }
}
