//
//  WorkshopViewController.swift
//  LonVault
//
//  The Dragon Workshop — where banked gold finally has somewhere to go. Two
//  ledgers in one screen:
//
//    • Permanent upgrades — Reinforced Hull, Golden Ledger, Lucky Charm. Each
//      level raises a starting bonus for every future dive and climbs in price.
//    • Dive provisions — keys, hearts and shields bought for the very next run,
//      consumed by the navigator when the dive begins.
//
//  Tap a row to buy one. Purchases debit banked gold immediately and persist
//  through the archivist, closing the gold loop the rest of the game opens.
//

import UIKit

final class WorkshopViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {

    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let goldBanner = UILabel()

    // MARK: - Row model

    /// What a tapped row tries to buy.
    private enum Purchase {
        case upgradeHeart, upgradeGold, upgradeLuck
        case provisionKey, provisionHeart, provisionShield
    }

    private struct Item {
        let icon: String
        let title: String
        let detail: String
        let trailing: String   // price, "MAX", or owned count
        let purchase: Purchase
        let enabled: Bool      // false => maxed or unaffordable, row dimmed
    }

    private var upgradeItems: [Item] = []
    private var provisionItems: [Item] = []

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Dragon Workshop"
        view.backgroundColor = UIColor(red: 0.04, green: 0.10, blue: 0.20, alpha: 1)

        navigationItem.leftBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done, target: self, action: #selector(close))

        goldBanner.font = .systemFont(ofSize: 17, weight: .bold)
        goldBanner.textColor = UIColor(red: 1, green: 0.85, blue: 0.4, alpha: 1)
        goldBanner.textAlignment = .center

        tableView.dataSource = self
        tableView.delegate = self
        tableView.backgroundColor = .clear
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        reload()
    }

    // MARK: - Rebuild rows from the profile

    private func reload() {
        let p = TideArchivist.shared.profile
        let gold = p.bankedGold
        goldBanner.text = "💰 Banked Gold: \(gold)"

        // --- Permanent upgrades ---
        let heartCost = ExplorerProfile.upgradeCost(owned: p.upgrades.heart, base: 200, cap: WorkshopUpgrades.heartCap)
        let goldCost  = ExplorerProfile.upgradeCost(owned: p.upgrades.gold,  base: 250, cap: WorkshopUpgrades.goldCap)
        let luckCost  = ExplorerProfile.upgradeCost(owned: p.upgrades.luck,  base: 300, cap: WorkshopUpgrades.luckCap)

        upgradeItems = [
            upgradeItem(icon: "🛡️", name: "Reinforced Hull",
                        owned: p.upgrades.heart, cap: WorkshopUpgrades.heartCap,
                        effect: "+1 starting heart each level",
                        cost: heartCost, gold: gold, purchase: .upgradeHeart),
            upgradeItem(icon: "📜", name: "Golden Ledger",
                        owned: p.upgrades.gold, cap: WorkshopUpgrades.goldCap,
                        effect: "+5% gold earned each level",
                        cost: goldCost, gold: gold, purchase: .upgradeGold),
            upgradeItem(icon: "🍀", name: "Lucky Charm",
                        owned: p.upgrades.luck, cap: WorkshopUpgrades.luckCap,
                        effect: "+4% chest relic chance each level",
                        cost: luckCost, gold: gold, purchase: .upgradeLuck),
        ]

        // --- Dive provisions ---
        provisionItems = [
            provisionItem(icon: "🔑", name: "Dragon Key",
                          effect: "Start the next dive holding it",
                          owned: p.provisions.keys, price: ExplorerProfile.ProvisionPrice.key,
                          gold: gold, purchase: .provisionKey),
            provisionItem(icon: "❤️", name: "Spare Heart",
                          effect: "Extra heart for the next dive only",
                          owned: p.provisions.hearts, price: ExplorerProfile.ProvisionPrice.heart,
                          gold: gold, purchase: .provisionHeart),
            provisionItem(icon: "🌀", name: "Guardian Ward",
                          effect: "Blocks one trap on the next dive",
                          owned: p.provisions.shields, price: ExplorerProfile.ProvisionPrice.shield,
                          gold: gold, purchase: .provisionShield),
        ]

        tableView.reloadData()
    }

    private func upgradeItem(icon: String, name: String, owned: Int, cap: Int,
                             effect: String, cost: Int?, gold: Int, purchase: Purchase) -> Item {
        let detail = "Lv \(owned)/\(cap)  ·  \(effect)"
        if let cost = cost {
            return Item(icon: icon, title: name, detail: detail,
                        trailing: "💰 \(cost)", purchase: purchase, enabled: gold >= cost)
        }
        return Item(icon: icon, title: name, detail: detail,
                    trailing: "MAX", purchase: purchase, enabled: false)
    }

    private func provisionItem(icon: String, name: String, effect: String,
                               owned: Int, price: Int, gold: Int, purchase: Purchase) -> Item {
        let detail = owned > 0 ? "Ready: \(owned)  ·  \(effect)" : effect
        return Item(icon: icon, title: name, detail: detail,
                    trailing: "💰 \(price)", purchase: purchase, enabled: gold >= price)
    }

    // MARK: - Buying

    private func buy(_ purchase: Purchase) {
        let p = TideArchivist.shared.profile

        switch purchase {
        case .upgradeHeart:
            attemptUpgrade(owned: p.upgrades.heart, base: 200, cap: WorkshopUpgrades.heartCap) {
                $0.upgrades.heart += 1
            }
        case .upgradeGold:
            attemptUpgrade(owned: p.upgrades.gold, base: 250, cap: WorkshopUpgrades.goldCap) {
                $0.upgrades.gold += 1
            }
        case .upgradeLuck:
            attemptUpgrade(owned: p.upgrades.luck, base: 300, cap: WorkshopUpgrades.luckCap) {
                $0.upgrades.luck += 1
            }
        case .provisionKey:
            attemptProvision(price: ExplorerProfile.ProvisionPrice.key) { $0.provisions.keys += 1 }
        case .provisionHeart:
            attemptProvision(price: ExplorerProfile.ProvisionPrice.heart) { $0.provisions.hearts += 1 }
        case .provisionShield:
            attemptProvision(price: ExplorerProfile.ProvisionPrice.shield) { $0.provisions.shields += 1 }
        }
    }

    private func attemptUpgrade(owned: Int, base: Int, cap: Int,
                                apply: @escaping (inout ExplorerProfile) -> Void) {
        guard let cost = ExplorerProfile.upgradeCost(owned: owned, base: base, cap: cap) else { return }
        spend(cost, apply: apply)
    }

    private func attemptProvision(price: Int, apply: @escaping (inout ExplorerProfile) -> Void) {
        spend(price, apply: apply)
    }

    /// Debit `cost` and apply the change, or warn if the gold isn't there.
    private func spend(_ cost: Int, apply: @escaping (inout ExplorerProfile) -> Void) {
        guard TideArchivist.shared.profile.bankedGold >= cost else {
            notEnoughGold(cost)
            return
        }
        TideArchivist.shared.update {
            $0.bankedGold -= cost
            apply(&$0)
        }
        reload()
    }

    private func notEnoughGold(_ cost: Int) {
        let alert = UIAlertController(
            title: "Not Enough Gold",
            message: "This costs \(cost) gold. Dive into Coral Hall to earn more.",
            preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    // MARK: - UITableViewDataSource

    func numberOfSections(in tableView: UITableView) -> Int { 2 }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == 0 ? upgradeItems.count : provisionItems.count
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 0 ? "Permanent Upgrades" : "Dive Provisions (next run only)"
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        // Float the live gold total above the first section.
        guard section == 0 else { return nil }
        let container = UIView()
        container.addSubview(goldBanner)
        goldBanner.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            goldBanner.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            goldBanner.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
            goldBanner.topAnchor.constraint(equalTo: container.topAnchor, constant: 4),
            goldBanner.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -8),
        ])
        return container
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        section == 0 ? 44 : UITableView.automaticDimension
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        let item = indexPath.section == 0 ? upgradeItems[indexPath.row] : provisionItems[indexPath.row]

        var config = cell.defaultContentConfiguration()
        config.text = "\(item.icon)  \(item.title)"
        config.secondaryText = item.detail
        config.textProperties.color = item.enabled ? .white : UIColor(white: 1, alpha: 0.45)
        config.secondaryTextProperties.color = UIColor(white: 0.8, alpha: item.enabled ? 1 : 0.5)
        cell.contentConfiguration = config

        // Trailing price/MAX badge.
        let badge = UILabel()
        badge.text = item.trailing
        badge.font = .systemFont(ofSize: 15, weight: .semibold)
        badge.textColor = item.trailing == "MAX"
            ? UIColor(white: 1, alpha: 0.5)
            : (item.enabled ? UIColor(red: 1, green: 0.85, blue: 0.4, alpha: 1)
                            : UIColor(red: 1, green: 0.6, blue: 0.4, alpha: 0.6))
        badge.sizeToFit()
        cell.accessoryView = badge

        cell.backgroundColor = UIColor(white: 1, alpha: 0.08)
        cell.selectionStyle = item.enabled ? .default : .none
        return cell
    }

    // MARK: - UITableViewDelegate

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let item = indexPath.section == 0 ? upgradeItems[indexPath.row] : provisionItems[indexPath.row]
        buy(item.purchase)
    }

    @objc private func close() { dismiss(animated: true) }
}
