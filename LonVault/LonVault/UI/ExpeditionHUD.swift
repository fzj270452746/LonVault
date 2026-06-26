//
//  ExpeditionHUD.swift
//  LonVault
//
//  The overlay that floats above the SceneKit board during a run: hearts,
//  gold, keys, reveal progress, the relics collected so far, and a withdraw
//  button. Pure presentation — it is handed values and renders them.
//

import UIKit

protocol ExpeditionHUDDelegate: AnyObject {
    func hudDidTapWithdraw()
}

final class ExpeditionHUD: UIView {

    weak var delegate: ExpeditionHUDDelegate?

    private let heartsLabel = UILabel()
    private let goldLabel = UILabel()
    private let keysLabel = UILabel()
    private let progressLabel = UILabel()
    private let progressBar = UIProgressView(progressViewStyle: .default)
    private let relicStack = UIStackView()
    private let vaultBadge = UILabel()
    private let withdrawButton = UIButton(type: .system)

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        buildLayout()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func buildLayout() {
        // --- Top status pills ---
        for label in [heartsLabel, goldLabel, keysLabel] {
            label.font = .systemFont(ofSize: 17, weight: .semibold)
            label.textColor = .white
        }

        let statusRow = UIStackView(arrangedSubviews: [heartsLabel, spacer(), goldLabel, keysLabel])
        statusRow.axis = .horizontal
        statusRow.spacing = 14
        statusRow.alignment = .center

        let statusBackdrop = pillBackdrop()
        statusBackdrop.translatesAutoresizingMaskIntoConstraints = false
        statusRow.translatesAutoresizingMaskIntoConstraints = false
        statusBackdrop.addSubview(statusRow)
        NSLayoutConstraint.activate([
            statusRow.leadingAnchor.constraint(equalTo: statusBackdrop.leadingAnchor, constant: 16),
            statusRow.trailingAnchor.constraint(equalTo: statusBackdrop.trailingAnchor, constant: -16),
            statusRow.topAnchor.constraint(equalTo: statusBackdrop.topAnchor, constant: 8),
            statusRow.bottomAnchor.constraint(equalTo: statusBackdrop.bottomAnchor, constant: -8),
        ])

        // --- Progress ---
        progressLabel.font = .systemFont(ofSize: 12.5, weight: .medium)
        progressLabel.textColor = UIColor(white: 0.9, alpha: 1)
        progressBar.progressTintColor = UIColor(red: 0.3, green: 0.8, blue: 0.95, alpha: 1)
        progressBar.trackTintColor = UIColor(white: 1, alpha: 0.2)

        vaultBadge.font = .systemFont(ofSize: 12.5, weight: .bold)
        vaultBadge.textColor = UIColor(red: 1, green: 0.85, blue: 0.4, alpha: 1)
        vaultBadge.text = ""

        let progressRow = UIStackView(arrangedSubviews: [progressLabel, spacer(), vaultBadge])
        progressRow.axis = .horizontal

        // --- Relics ---
        relicStack.axis = .horizontal
        relicStack.spacing = 4
        relicStack.alignment = .center

        // --- Withdraw ---
        withdrawButton.setTitle("Withdraw", for: .normal)
        withdrawButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        withdrawButton.setTitleColor(.white, for: .normal)
        withdrawButton.backgroundColor = UIColor(white: 1, alpha: 0.16)
        withdrawButton.contentEdgeInsets = UIEdgeInsets(top: 6, left: 14, bottom: 6, right: 14)
        withdrawButton.layer.cornerRadius = 12
        withdrawButton.addTarget(self, action: #selector(withdrawTapped), for: .touchUpInside)

        let relicRow = UIStackView(arrangedSubviews: [relicStack, spacer(), withdrawButton])
        relicRow.axis = .horizontal
        relicRow.alignment = .center

        let column = UIStackView(arrangedSubviews: [statusBackdrop, progressBar, progressRow, relicRow])
        column.axis = .vertical
        column.spacing = 8
        column.translatesAutoresizingMaskIntoConstraints = false
        addSubview(column)

        NSLayoutConstraint.activate([
            column.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            column.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            column.topAnchor.constraint(equalTo: topAnchor),
            column.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    private func pillBackdrop() -> UIView {
        let v = UIView()
        v.backgroundColor = UIColor(white: 0.05, alpha: 0.55)
        v.layer.cornerRadius = 16
        return v
    }

    private func spacer() -> UIView {
        let v = UIView()
        v.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return v
    }

    // MARK: - Render

    func render(hearts: Int, maxHearts: Int, gold: Int, keys: Int,
                progress: Double, vaultAvailable: Bool, relics: [Relic]) {
        let full = String(repeating: "❤️", count: max(0, hearts))
        let empty = String(repeating: "🖤", count: max(0, maxHearts - hearts))
        heartsLabel.text = full + empty
        goldLabel.text = "💰 \(gold)"
        keysLabel.text = "🗝️ \(keys)"

        progressBar.setProgress(Float(progress), animated: true)
        progressLabel.text = "Explored \(Int(progress * 100))%"
        vaultBadge.text = vaultAvailable ? "🐉 Vault Open!" : "Vault: 70% + 🗝️×3"

        // Rebuild relic icons.
        relicStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for relic in relics.prefix(12) {
            let label = UILabel()
            label.text = relic.icon
            label.font = .systemFont(ofSize: 20)
            relicStack.addArrangedSubview(label)
        }
    }

    @objc private func withdrawTapped() {
        delegate?.hudDidTapWithdraw()
    }
}
