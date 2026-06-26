//
//  ToastBanner.swift
//  LonVault
//
//  A small self-dismissing banner used to narrate the moment-to-moment events
//  of an expedition — gold found, a key taken, an omen drawn — without
//  blocking play the way an alert would.
//

import UIKit

final class ToastBanner: UIView {

    private let iconLabel = UILabel()
    private let titleLabel = UILabel()
    private let detailLabel = UILabel()

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = UIColor(white: 0.05, alpha: 0.88)
        layer.cornerRadius = 14
        layer.borderWidth = 1
        layer.borderColor = UIColor(white: 1, alpha: 0.15).cgColor

        iconLabel.font = .systemFont(ofSize: 30)
        iconLabel.setContentHuggingPriority(.required, for: .horizontal)

        titleLabel.font = .systemFont(ofSize: 15, weight: .bold)
        titleLabel.textColor = .white

        detailLabel.font = .systemFont(ofSize: 12.5)
        detailLabel.textColor = UIColor(white: 0.82, alpha: 1)
        detailLabel.numberOfLines = 2

        let textStack = UIStackView(arrangedSubviews: [titleLabel, detailLabel])
        textStack.axis = .vertical
        textStack.spacing = 2

        let row = UIStackView(arrangedSubviews: [iconLabel, textStack])
        row.axis = .horizontal
        row.spacing = 10
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)

        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            row.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func show(icon: String, title: String, detail: String, in host: UIView) {
        iconLabel.text = icon
        titleLabel.text = title
        detailLabel.text = detail

        if superview == nil {
            host.addSubview(self)
            NSLayoutConstraint.activate([
                leadingAnchor.constraint(greaterThanOrEqualTo: host.leadingAnchor, constant: 20),
                trailingAnchor.constraint(lessThanOrEqualTo: host.trailingAnchor, constant: -20),
                centerXAnchor.constraint(equalTo: host.centerXAnchor),
                bottomAnchor.constraint(equalTo: host.safeAreaLayoutGuide.bottomAnchor, constant: -24),
                widthAnchor.constraint(lessThanOrEqualToConstant: 360),
            ])
        }
        host.bringSubviewToFront(self)

        layer.removeAllAnimations()
        alpha = 0
        transform = CGAffineTransform(translationX: 0, y: 16)
        UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseOut]) {
            self.alpha = 1
            self.transform = .identity
        }
        UIView.animate(withDuration: 0.3, delay: 1.7, options: [.curveEaseIn]) {
            self.alpha = 0
            self.transform = CGAffineTransform(translationX: 0, y: 16)
        }
    }
}
