//
//  ExpeditionViewController.swift
//  LonVault
//
//  Hosts a single run: the SceneKit board underneath, the HUD on top, the
//  toast banner for moment-to-moment feedback, and the alerts for chests,
//  the vault, victory and defeat. It wires the navigator's callbacks to the
//  scene and the overlay, and banks rewards into the profile when the run ends.
//

import UIKit
import SceneKit

final class ExpeditionViewController: UIViewController, ExpeditionHUDDelegate {

    private let navigator: CoralNavigator
    private let watcher: AbyssWatcher
    private let hud = ExpeditionHUD()
    private let toast = ToastBanner()

    private var sceneView: SCNView?
    private var pendingChestSpot: GridSpot?
    private var didEnd = false

    // Achievements unlocked this run (deferred to bank time so we don't
    // double-fire the same banner).
    private var earnedAchievements: Set<Achievement> = []

    init(seed: UInt64) {
        let profile = TideArchivist.shared.profile
        self.navigator = CoralNavigator(seed: seed, profile: profile)
        self.watcher = AbyssWatcher(columns: navigator.floor.columns, rows: navigator.floor.rows)
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .fullScreen

        // The navigator has now consumed any provisions bought at the workshop.
        // Clear them from the saved profile so they apply to this dive only and
        // can't be reused on the next one.
        if !profile.provisions.isEmpty {
            TideArchivist.shared.update { $0.provisions = PendingProvisions() }
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.02, green: 0.08, blue: 0.16, alpha: 1)
        buildScene()
        buildHUD()
        wireNavigator()
        refreshHUD()
        revealCompassChests()
    }

    // MARK: - Build

    private func buildScene() {
        let scn = watcher.makeView(frame: view.bounds, floor: navigator.floor)
        scn.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scn)
        NSLayoutConstraint.activate([
            scn.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scn.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scn.topAnchor.constraint(equalTo: view.topAnchor),
            scn.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        self.sceneView = scn

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        scn.addGestureRecognizer(tap)
    }

    private func buildHUD() {
        hud.delegate = self
        view.addSubview(hud)
        NSLayoutConstraint.activate([
            hud.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hud.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            hud.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
        ])
    }

    private func wireNavigator() {
        navigator.onStateChange = { [weak self] in self?.refreshHUD() }
        navigator.onVaultBecameAvailable = { [weak self] in self?.announceVault() }
        navigator.onAchievement = { [weak self] achievement in
            self?.earnedAchievements.insert(achievement)
        }
    }

    // MARK: - Tap handling

    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        guard !didEnd, let scn = sceneView else { return }
        let point = gesture.location(in: scn)
        guard let spot = watcher.spot(at: point, in: scn) else { return }
        let cell = navigator.floor.cell(at: spot)

        // Tapping a revealed sealed chest tries to open it.
        if cell.isRevealed && cell.isSealedChest {
            promptOpenChest(at: spot)
            return
        }
        // Tapping the revealed, available vault enters it.
        if cell.isRevealed && cell.furniture == .dragonVault {
            if navigator.isVaultAvailable {
                promptEnterVault(at: spot)
            } else {
                toast.show(icon: "🐉", title: "Sealed", detail: "Reveal 70% and hold 3 keys to enter.", in: view)
            }
            return
        }
        guard !cell.isRevealed else { return }

        if let outcome = navigator.reveal(at: spot) {
            watcher.flip(cell)
            present(outcome, at: spot)
        }
    }

    // MARK: - Outcome presentation

    private func present(_ outcome: RevealOutcome, at spot: GridSpot) {
        switch outcome {
        case .gold(let g):
            if g > 0 { toast.show(icon: "💰", title: "+\(g) Gold", detail: "A character tile pays out.", in: view) }
        case .key(let k):
            toast.show(icon: "🗝️", title: "+\(k) Key", detail: "A dragon key for the chests.", in: view)
        case .trap(let damage, let blocked):
            if blocked {
                toast.show(icon: "🛡️", title: "Trap Blocked", detail: "Your ward held firm.", in: view)
            } else {
                toast.show(icon: "💥", title: "-\(damage) Heart", detail: "A trap snaps shut.", in: view)
                shakeScene()
            }
            checkDefeat()
        case .windEvent(let omen), .dragonEvent(let omen):
            handleOmen(omen, at: spot)
        case .foundChest:
            toast.show(icon: "📦", title: "Ancient Chest", detail: "Tap it again to open with a key.", in: view)
        case .foundVaultEntrance:
            toast.show(icon: "🐉", title: "Vault Entrance", detail: navigator.isVaultAvailable ? "Tap to enter!" : "Sealed until 70% + 3 keys.", in: view)
            if navigator.isVaultAvailable { watcher.highlight(spot, color: UIColor(red: 1, green: 0.8, blue: 0.3, alpha: 1)) }
        case .quiet:
            break
        }
    }

    private func handleOmen(_ omen: Omen, at spot: GridSpot) {
        let icon = omen.isRare ? "🐉" : "🌀"
        toast.show(icon: icon, title: omen.title, detail: omen.detail, in: view)

        // Vision omens turn up the surrounding squares.
        if case .revealNeighbours = omen.effect {
            let changed = navigator.revealNeighbours(of: spot)
            for s in changed { watcher.paint(navigator.floor.cell(at: s)) }
        }
        checkDefeat()
    }

    // MARK: - Chest / Vault flows

    private func promptOpenChest(at spot: GridSpot) {
        guard navigator.keys > 0 else {
            toast.show(icon: "🗝️", title: "No Keys", detail: "Find a bamboo tile first.", in: view)
            return
        }
        let alert = UIAlertController(title: "Ancient Chest",
                                      message: "Spend 1 dragon key to open it?",
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Open (🗝️ -1)", style: .default) { [weak self] _ in
            self?.openChest(at: spot)
        })
        alert.addAction(UIAlertAction(title: "Not yet", style: .cancel))
        present(alert, animated: true)
    }

    private func openChest(at spot: GridSpot) {
        let result = navigator.openChest(at: spot)
        watcher.paint(navigator.floor.cell(at: spot))
        switch result {
        case .needKey:
            toast.show(icon: "🗝️", title: "No Keys", detail: "Find a bamboo tile first.", in: view)
        case .gold(let g):
            watcher.celebrate(at: spot)
            toast.show(icon: "💰", title: "+\(g) Gold", detail: "The chest spills coins.", in: view)
        case .relic(let relic):
            watcher.celebrate(at: spot)
            showRelicAward(relic)
        case .healed(let h):
            toast.show(icon: "❤️", title: "+\(h) Heart", detail: "A healing tonic inside.", in: view)
        }
    }

    private func promptEnterVault(at spot: GridSpot) {
        let alert = UIAlertController(title: "🐉 Dragon Vault",
                                      message: "The hidden treasure of Coral Hall. Claim it?",
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Claim Treasure", style: .default) { [weak self] _ in
            self?.claimVault(at: spot)
        })
        alert.addAction(UIAlertAction(title: "Wait", style: .cancel))
        present(alert, animated: true)
    }

    private func claimVault(at spot: GridSpot) {
        let haul = navigator.claimVault()
        watcher.celebrate(at: spot)
        endRun(.vaultClaimed, headline: "💎 Vault Claimed!",
               body: "You hauled \(haul.gold) gold and the \(haul.relic.icon) \(haul.relic.rawValue) from the Dragon Vault.")
    }

    private func showRelicAward(_ relic: Relic) {
        let alert = UIAlertController(title: "\(relic.icon) \(relic.rawValue)",
                                      message: relic.blurb,
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Take it", style: .default))
        present(alert, animated: true)
    }

    // MARK: - Pearl Compass / vault hint

    private func revealCompassChests() {
        guard navigator.hasPearlCompass else { return }
        for spot in navigator.floor.chestSpots {
            watcher.highlight(spot, color: UIColor(red: 0.3, green: 0.9, blue: 1, alpha: 1))
        }
    }

    private func announceVault() {
        toast.show(icon: "🐉", title: "Vault Awakens", detail: "The Dragon Vault entrance can now be opened.", in: view)
        watcher.highlight(navigator.floor.vaultSpot, color: UIColor(red: 1, green: 0.8, blue: 0.3, alpha: 1))
    }

    // MARK: - HUD

    private func refreshHUD() {
        hud.render(hearts: navigator.hearts,
                   maxHearts: navigator.maxHearts,
                   gold: navigator.gold,
                   keys: navigator.keys,
                   progress: navigator.revealProgress,
                   vaultAvailable: navigator.isVaultAvailable,
                   relics: navigator.relics)
    }

    // MARK: - Defeat / withdraw

    private func checkDefeat() {
        if navigator.hearts <= 0 && !didEnd {
            endRun(.drowned, headline: "🪦 Lost to the Deep",
                   body: "Your hearts ran out. You banked \(navigator.gold) gold before the currents took you.")
        }
    }

    func hudDidTapWithdraw() {
        guard !didEnd else { return }
        let alert = UIAlertController(title: "Withdraw?",
                                      message: "Leave Coral Hall and bank your \(navigator.gold) gold?",
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Withdraw", style: .default) { [weak self] _ in
            guard let self = self else { return }
            self.navigator.withdraw()
            self.endRun(.withdrew, headline: "🌊 Withdrew Safely",
                        body: "You surfaced with \(self.navigator.gold) gold.")
        })
        alert.addAction(UIAlertAction(title: "Keep Exploring", style: .cancel))
        present(alert, animated: true)
    }

    // MARK: - Ending + banking

    private func endRun(_ ending: ExpeditionEnding, headline: String, body: String) {
        guard !didEnd else { return }
        didEnd = true

        let xpGained = bankRewards(ending: ending)

        let alert = UIAlertController(title: headline, message: body + "\n\n+\(xpGained) XP", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Return to Harbor", style: .default) { [weak self] _ in
            self?.dismiss(animated: true)
        })
        present(alert, animated: true)
    }

    /// Fold this run's results into the persisted profile. Returns XP gained.
    @discardableResult
    private func bankRewards(ending: ExpeditionEnding) -> Int {
        var profile = TideArchivist.shared.profile
        let revealed = navigator.revealedCount
        let treasures = navigator.relics.count

        // XP: exploration + gold + a vault bonus.
        var xp = revealed * 3 + navigator.gold / 10
        if ending == .vaultClaimed { xp += 200 }

        profile.bankedGold += navigator.gold
        profile.stats.tilesRevealed += revealed
        profile.stats.treasuresFound += treasures
        profile.stats.trapEscapes += navigator.trapEscapes
        profile.stats.expeditionsRun += 1
        profile.stats.longestExpedition = max(profile.stats.longestExpedition, revealed)
        if ending == .vaultClaimed { profile.stats.vaultsClaimed += 1 }
        for achievement in earnedAchievements { profile.unlocked.insert(achievement) }
        profile.award(xp: xp)

        TideArchivist.shared.commit(profile)
        return xp
    }

    // MARK: - Feedback

    private func shakeScene() {
        guard let scn = sceneView else { return }
        let animation = CAKeyframeAnimation(keyPath: "position.x")
        animation.values = [0, -8, 8, -6, 6, -3, 3, 0].map { scn.center.x + CGFloat($0) }
        animation.duration = 0.3
        scn.layer.add(animation, forKey: "shake")
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
    }

    override var prefersStatusBarHidden: Bool { true }
}
