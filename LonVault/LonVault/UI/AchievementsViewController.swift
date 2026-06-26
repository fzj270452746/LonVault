//
//  AchievementsViewController.swift
//  LonVault
//
//  A simple list of the four expedition achievements, showing which the
//  explorer has earned. Read-only; reads straight from the persisted profile.
//

import UIKit

final class AchievementsViewController: UIViewController, UITableViewDataSource {

    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let achievements = Achievement.allCases

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Achievements"
        view.backgroundColor = UIColor(red: 0.04, green: 0.10, blue: 0.20, alpha: 1)

        navigationItem.leftBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done, target: self, action: #selector(close))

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
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        achievements.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        let achievement = achievements[indexPath.row]
        let earned = TideArchivist.shared.profile.unlocked.contains(achievement)

        var config = cell.defaultContentConfiguration()
        config.text = "\(achievement.icon)  \(achievement.rawValue)"
        config.secondaryText = achievement.detail
        config.textProperties.color = earned ? .white : UIColor(white: 0.55, alpha: 1)
        config.secondaryTextProperties.color = UIColor(white: 0.7, alpha: 1)
        cell.contentConfiguration = config

        cell.backgroundColor = UIColor(white: 1, alpha: earned ? 0.10 : 0.04)
        cell.accessoryType = earned ? .checkmark : .none
        cell.selectionStyle = .none
        return cell
    }

    @objc private func close() { dismiss(animated: true) }
}
