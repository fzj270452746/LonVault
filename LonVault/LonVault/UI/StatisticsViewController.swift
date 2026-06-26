//
//  StatisticsViewController.swift
//  LonVault
//
//  The lifetime ledger: tiles revealed, treasures found, trap escapes, the
//  longest single expedition, and a quiet reset for testing. Read-only over
//  the persisted profile, save for the reset action.
//

import UIKit

final class StatisticsViewController: UIViewController, UITableViewDataSource {

    private let tableView = UITableView(frame: .zero, style: .insetGrouped)

    private struct Row { let label: String; let value: String }
    private var rows: [Row] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Statistics"
        view.backgroundColor = UIColor(red: 0.04, green: 0.10, blue: 0.20, alpha: 1)

        navigationItem.leftBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done, target: self, action: #selector(close))
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "Reset", style: .plain, target: self, action: #selector(resetTapped))
        navigationItem.rightBarButtonItem?.tintColor = UIColor(red: 1, green: 0.5, blue: 0.5, alpha: 1)

        tableView.dataSource = self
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

    private func reload() {
        let p = TideArchivist.shared.profile
        rows = [
            Row(label: "Explorer Rank", value: "\(p.rank)"),
            Row(label: "Banked Gold", value: "\(p.bankedGold)"),
            Row(label: "Expeditions Run", value: "\(p.stats.expeditionsRun)"),
            Row(label: "Tiles Revealed", value: "\(p.stats.tilesRevealed)"),
            Row(label: "Treasures Found", value: "\(p.stats.treasuresFound)"),
            Row(label: "Vaults Claimed", value: "\(p.stats.vaultsClaimed)"),
            Row(label: "Trap Escapes", value: "\(p.stats.trapEscapes)"),
            Row(label: "Longest Expedition", value: "\(p.stats.longestExpedition) tiles"),
        ]
        tableView.reloadData()
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        rows.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        let row = rows[indexPath.row]
        var config = cell.defaultContentConfiguration()
        config.text = row.label
        config.secondaryText = row.value
        config.textProperties.color = .white
        config.secondaryTextProperties.color = UIColor(red: 1, green: 0.85, blue: 0.4, alpha: 1)
        config.prefersSideBySideTextAndSecondaryText = true
        cell.contentConfiguration = config
        cell.backgroundColor = UIColor(white: 1, alpha: 0.08)
        cell.selectionStyle = .none
        return cell
    }

    @objc private func close() { dismiss(animated: true) }

    @objc private func resetTapped() {
        let alert = UIAlertController(title: "Reset Progress?",
                                      message: "This erases your rank, gold, achievements and statistics. It cannot be undone.",
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Reset Everything", style: .destructive) { [weak self] _ in
            TideArchivist.shared.resetProgress()
            self?.reload()
        })
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }
}
