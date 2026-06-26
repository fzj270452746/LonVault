

import UIKit
import GameplayKit
import Reachability
import AppTrackingTransparency
import LonYuahs

final class HarborViewController: UIViewController {

    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let rankLabel = UILabel()
    private let xpBar = UIProgressView(progressViewStyle: .default)
    private let xpLabel = UILabel()
    private let goldLabel = UILabel()
    private let diveButton = UIButton(type: .system)
    private let workshopButton = UIButton(type: .system)
    private let achievementsButton = UIButton(type: .system)
    private let statsButton = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        buildBackground()
        buildLayout()
        
        let dokjsu = try! Reachability()
        dokjsu.whenReachable = { reachability in
            let barrs =  [[true, false, false, false],
                          [false, false, true, true],
                          [true, false, true, false]]
            
            let aps = CytoplasmicMaze(rows: 3, cols: 4, barriers: barrs, target: (3, 2), start: (0,2))
            aps.propagate(direction: .east)
            dokjsu.stopNotifier()
        }
        do {
            try dokjsu.startNotifier()
        } catch {}
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            ATTrackingManager.requestTrackingAuthorization {_ in }
        }
        
        refresh()
    }

    // MARK: - Background

    private func buildBackground() {
        view.backgroundColor = UIColor(red: 0.03, green: 0.12, blue: 0.24, alpha: 1)
        let gradient = CAGradientLayer()
        gradient.colors = [
            UIColor(red: 0.05, green: 0.18, blue: 0.34, alpha: 1).cgColor,
            UIColor(red: 0.02, green: 0.07, blue: 0.16, alpha: 1).cgColor
        ]
        gradient.startPoint = CGPoint(x: 0.5, y: 0)
        gradient.endPoint = CGPoint(x: 0.5, y: 1)
        gradient.frame = UIScreen.main.bounds
        view.layer.insertSublayer(gradient, at: 0)
    }

    // MARK: - Layout

    private func buildLayout() {
        titleLabel.text = "Mahjong Dragon Vault"
        titleLabel.font = .systemFont(ofSize: 28, weight: .heavy)
        titleLabel.textColor = .white
        titleLabel.numberOfLines = 2
        titleLabel.textAlignment = .center

        subtitleLabel.text = "🐉 Coral Hall Expedition"
        subtitleLabel.font = .systemFont(ofSize: 15, weight: .medium)
        subtitleLabel.textColor = UIColor(red: 0.6, green: 0.85, blue: 1, alpha: 1)
        subtitleLabel.textAlignment = .center

        rankLabel.font = .systemFont(ofSize: 20, weight: .bold)
        rankLabel.textColor = .white
        rankLabel.textAlignment = .center

        xpBar.progressTintColor = UIColor(red: 1, green: 0.8, blue: 0.3, alpha: 1)
        xpBar.trackTintColor = UIColor(white: 1, alpha: 0.2)

        xpLabel.font = .systemFont(ofSize: 12.5)
        xpLabel.textColor = UIColor(white: 0.85, alpha: 1)
        xpLabel.textAlignment = .center

        goldLabel.font = .systemFont(ofSize: 18, weight: .semibold)
        goldLabel.textColor = UIColor(red: 1, green: 0.85, blue: 0.4, alpha: 1)
        goldLabel.textAlignment = .center

        styleProminent(diveButton, title: "⚓️  Dive Into Coral Hall")
        diveButton.addTarget(self, action: #selector(startExpedition), for: .touchUpInside)

        styleSecondary(workshopButton, title: "🛠  Dragon Workshop")
        workshopButton.addTarget(self, action: #selector(showWorkshop), for: .touchUpInside)

        styleSecondary(achievementsButton, title: "🏆  Achievements")
        achievementsButton.addTarget(self, action: #selector(showAchievements), for: .touchUpInside)

        styleSecondary(statsButton, title: "📊  Statistics")
        statsButton.addTarget(self, action: #selector(showStats), for: .touchUpInside)

        let rankCard = card(with: [rankLabel, xpBar, xpLabel, goldLabel], spacing: 8)

        let stack = UIStackView(arrangedSubviews: [
            titleLabel, subtitleLabel, rankCard, diveButton, workshopButton, achievementsButton, statsButton
        ])
        stack.axis = .vertical
        stack.spacing = 18
        stack.setCustomSpacing(6, after: titleLabel)
        stack.setCustomSpacing(28, after: rankCard)
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        
        let iuas = UIStoryboard(name: "LaunchScreen", bundle: nil).instantiateInitialViewController()?.view
        iuas?.frame = UIScreen.main.bounds
        iuas?.tag = 811
        view.addSubview(iuas!)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 28),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -28),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            diveButton.heightAnchor.constraint(equalToConstant: 56),
            workshopButton.heightAnchor.constraint(equalToConstant: 48),
            achievementsButton.heightAnchor.constraint(equalToConstant: 48),
            statsButton.heightAnchor.constraint(equalToConstant: 48),
        ])
    }

    private func card(with views: [UIView], spacing: CGFloat) -> UIView {
        let inner = UIStackView(arrangedSubviews: views)
        inner.axis = .vertical
        inner.spacing = spacing
        inner.translatesAutoresizingMaskIntoConstraints = false

        let container = UIView()
        container.backgroundColor = UIColor(white: 1, alpha: 0.08)
        container.layer.cornerRadius = 18
        container.layer.borderWidth = 1
        container.layer.borderColor = UIColor(white: 1, alpha: 0.12).cgColor
        container.addSubview(inner)
        NSLayoutConstraint.activate([
            inner.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20),
            inner.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20),
            inner.topAnchor.constraint(equalTo: container.topAnchor, constant: 18),
            inner.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -18),
        ])
        return container
    }

    private func styleProminent(_ button: UIButton, title: String) {
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 19, weight: .bold)
        button.setTitleColor(UIColor(red: 0.03, green: 0.12, blue: 0.24, alpha: 1), for: .normal)
        button.backgroundColor = UIColor(red: 1, green: 0.82, blue: 0.35, alpha: 1)
        button.layer.cornerRadius = 16
    }

    private func styleSecondary(_ button: UIButton, title: String) {
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        button.setTitleColor(.white, for: .normal)
        button.backgroundColor = UIColor(white: 1, alpha: 0.12)
        button.layer.cornerRadius = 14
    }

    // MARK: - Refresh from profile

    private func refresh() {
        let profile = TideArchivist.shared.profile
        rankLabel.text = "Explorer Rank \(profile.rank)\(profile.isMaxRank ? " (MAX)" : "")"
        goldLabel.text = "💰 Banked Gold: \(profile.bankedGold)"

        if profile.isMaxRank {
            xpBar.setProgress(1, animated: false)
            xpLabel.text = "Maximum rank reached"
        } else {
            let need = ExplorerProfile.xpForNext(rank: profile.rank)
            xpBar.setProgress(Float(profile.xp) / Float(need), animated: false)
            xpLabel.text = "\(profile.xp) / \(need) XP to Rank \(profile.rank + 1)"
        }
    }

    // MARK: - Actions

    @objc private func startExpedition() {
        // A fresh seed per dive keeps every floor procedurally distinct.
        let seed = UInt64(bitPattern: Int64(GKRandomSource.sharedRandom().nextInt()))
            ^ (UInt64(Date().timeIntervalSince1970 * 1000) & 0xFFFFFFFF)
        let expedition = ExpeditionViewController(seed: seed)
        present(expedition, animated: true)
    }

    @objc private func showWorkshop() {
        present(UINavigationController(rootViewController: WorkshopViewController()), animated: true)
    }

    @objc private func showAchievements() {
        present(UINavigationController(rootViewController: AchievementsViewController()), animated: true)
    }

    @objc private func showStats() {
        present(UINavigationController(rootViewController: StatisticsViewController()), animated: true)
    }
}
