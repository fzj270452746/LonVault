//
//  AbyssWatcher.swift
//  LonVault
//
//  Builds and tends the 2.5D underwater scene: a tilted camera, an ocean
//  backdrop plane, rising bubbles, and the 8x10 grid of mahjong boxes. It
//  knows how to flip a tile, light up the vault, and translate a screen tap
//  into a grid spot. It holds no game rules — it only renders what the
//  navigator tells it.
//

import SceneKit
import UIKit

/// Owns the SCNScene and the per-cell tile nodes.
final class AbyssWatcher {

    let scene = SCNScene()
    private(set) var sceneView: SCNView?

    private let columns: Int
    private let rows: Int

    // Layout constants in scene units.
    private let tileSize: CGFloat = 1.0
    // A tighter gap lets each tile own more of the board footprint, so the
    // painted face reads larger without widening the overall grid.
    private let tileGap: CGFloat = 0.06
    private let tileThickness: CGFloat = 0.12

    /// Maps a grid spot to the box node so we can flip it later.
    private var tileNodes: [GridSpot: SCNNode] = [:]

    private let artist = TileFaceArtist.shared
    private var floor: VaultFloor?

    init(columns: Int, rows: Int) {
        self.columns = columns
        self.rows = rows
    }

    // MARK: - Build

    /// Construct the full scene for a floor and hand back a configured view.
    func makeView(frame: CGRect, floor: VaultFloor) -> SCNView {
        self.floor = floor
        scene.background.contents = oceanBackdropColors()

        buildLighting()
        buildCamera()
        buildOceanFloorPlane()
        buildBubbles()
        buildTiles(for: floor)

        let view = SCNView(frame: frame)
        view.scene = scene
        view.backgroundColor = UIColor(red: 0.02, green: 0.10, blue: 0.20, alpha: 1)
        view.allowsCameraControl = false
        view.antialiasingMode = .multisampling2X
        view.isJitteringEnabled = true
        view.autoenablesDefaultLighting = false
        self.sceneView = view
        return view
    }

    // MARK: - Camera (fixed 45°-ish tilt -> 2.5D)

    private func buildCamera() {
        let camera = SCNCamera()
        camera.fieldOfView = 48
        // Lock the field of view to the horizontal axis. On a tall portrait
        // phone the default constrains it vertically, which squeezes the
        // horizontal view and clips the outer columns. Pinning it horizontally
        // guarantees the full 8-tile width fits; the taller screen then has
        // ample room for the foreshortened depth. A tighter 48° angle lets the
        // board fill more of the screen width so each tile face reads larger,
        // while still leaving a small safety margin on the nearest row.
        camera.projectionDirection = .horizontal
        camera.zNear = 0.1
        camera.zFar = 200
        if #available(iOS 13.0, *) {
            camera.wantsHDR = false
        }

        let node = SCNNode()
        node.camera = camera

        // Centre of the board in world space.
        let boardWidth = CGFloat(columns) * (tileSize + tileGap)
        let boardDepth = CGFloat(rows) * (tileSize + tileGap)
        let cx = Float(boardWidth) / 2 - Float(tileSize + tileGap) / 2
        let cz = Float(boardDepth) / 2 - Float(tileSize + tileGap) / 2

        // Lift the camera up and pull it back, then tilt down ~36°.
        node.position = SCNVector3(cx, Float(boardDepth) * 0.95, cz + Float(boardDepth) * 0.78)
        node.eulerAngles = SCNVector3(-Float.pi / 5, 0, 0)
        scene.rootNode.addChildNode(node)
    }

    // MARK: - Lighting

    private func buildLighting() {
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.color = UIColor(white: 0.55, alpha: 1)
        scene.rootNode.addChildNode(ambient)

        let key = SCNNode()
        key.light = SCNLight()
        key.light?.type = .directional
        key.light?.color = UIColor(white: 0.9, alpha: 1)
        key.eulerAngles = SCNVector3(-Float.pi / 3, Float.pi / 6, 0)
        scene.rootNode.addChildNode(key)
    }

    // MARK: - Layer 1: ocean backdrop plane

    private func buildOceanFloorPlane() {
        let plane = SCNPlane(width: CGFloat(columns) * 6, height: CGFloat(rows) * 6)
        plane.firstMaterial?.diffuse.contents = oceanBackdropColors()
        plane.firstMaterial?.isDoubleSided = true
        let node = SCNNode(geometry: plane)
        node.eulerAngles = SCNVector3(-Float.pi / 2, 0, 0)
        node.position = SCNVector3(Float(columns) / 2, -2.0, Float(rows) / 2)
        scene.rootNode.addChildNode(node)
    }

    private func oceanBackdropColors() -> UIColor {
        UIColor(red: 0.04, green: 0.16, blue: 0.30, alpha: 1)
    }

    // MARK: - Layer 2: floating bubbles

    private func buildBubbles() {
        let system = SCNParticleSystem()
        system.birthRate = 18
        system.particleLifeSpan = 6
        system.particleVelocity = 2.2
        system.particleVelocityVariation = 1.0
        system.spreadingAngle = 12
        system.particleSize = 0.10
        system.particleSizeVariation = 0.08
        system.emitterShape = SCNPlane(width: CGFloat(columns) * 1.6, height: CGFloat(rows) * 1.6)
        system.particleColor = UIColor(white: 1.0, alpha: 0.35)
        system.blendMode = .additive
        system.isLightingEnabled = false
        system.emissionDuration = 1
        system.loops = true

        let emitter = SCNNode()
        emitter.position = SCNVector3(Float(columns) / 2, -1.5, Float(rows) / 2)
        emitter.eulerAngles = SCNVector3(-Float.pi / 2, 0, 0)
        emitter.addParticleSystem(system)
        scene.rootNode.addChildNode(emitter)
    }

    // MARK: - Layer 3: the mahjong grid

    private func buildTiles(for floor: VaultFloor) {
        let backImage = artist.backTexture()
        for c in 0..<columns {
            for r in 0..<rows {
                let spot = GridSpot(column: c, row: r)
                let node = makeTileNode(backImage: backImage)
                node.position = worldPosition(for: spot)
                node.name = "tile-\(c)-\(r)"
                scene.rootNode.addChildNode(node)
                tileNodes[spot] = node
            }
        }
    }

    private func makeTileNode(backImage: UIImage) -> SCNNode {
        let box = SCNBox(width: tileSize, height: tileThickness, length: tileSize, chamferRadius: 0.04)

        let face = SCNMaterial();  face.diffuse.contents = backImage      // top (+Y)
        let bottom = SCNMaterial(); bottom.diffuse.contents = artist.edgeColor()
        let edge = SCNMaterial();  edge.diffuse.contents = artist.edgeColor()

        // SCNBox material order: +Z, +X, -Z, -X, +Y(top), -Y(bottom)
        box.materials = [edge, edge, edge, edge, face, bottom]

        return SCNNode(geometry: box)
    }

    private func worldPosition(for spot: GridSpot) -> SCNVector3 {
        let step = Float(tileSize + tileGap)
        return SCNVector3(Float(spot.column) * step, 0, Float(spot.row) * step)
    }

    // MARK: - Reveal animation

    /// Flip a tile to show the correct face for its current cell state.
    func flip(_ cell: VaultCell) {
        guard let node = tileNodes[cell.spot], let box = node.geometry as? SCNBox else { return }

        let image = faceImage(for: cell)

        // A quick lift + spin reads as turning the tile over.
        let lift = SCNAction.moveBy(x: 0, y: 0.5, z: 0, duration: 0.12)
        let spin = SCNAction.rotateBy(x: .pi, y: 0, z: 0, duration: 0.18)
        let drop = SCNAction.moveBy(x: 0, y: -0.5, z: 0, duration: 0.12)

        let swap = SCNAction.run { _ in
            self.applyFace(image, to: box)
        }
        // Swap mid-flip so the new face appears as it turns.
        let group = SCNAction.sequence([lift, SCNAction.group([spin, SCNAction.sequence([SCNAction.wait(duration: 0.05), swap])]), drop])
        node.runAction(group)
    }

    /// Re-skin a tile immediately, no animation (used for vision reveals).
    func paint(_ cell: VaultCell) {
        guard let node = tileNodes[cell.spot], let box = node.geometry as? SCNBox else { return }
        applyFace(faceImage(for: cell), to: box)
    }

    /// Write the face image onto both the top (+Y) and bottom (-Y) faces.
    ///
    /// A revealed tile is flipped by rotating the box π about X, which turns
    /// the original top face away from the camera and brings the bottom face
    /// up. By painting both faces, whichever one ends up facing the camera —
    /// flipped or not — shows the correct artwork. The hidden face is never
    /// visible, so there is no downside to skinning it too.
    private func applyFace(_ image: UIImage, to box: SCNBox) {
        guard box.materials.count > 5 else { return }
        box.materials[4].diffuse.contents = image   // +Y top
        box.materials[5].diffuse.contents = image   // -Y bottom
    }

    private func faceImage(for cell: VaultCell) -> UIImage {
        switch cell.furniture {
        case .chest:        return artist.chestTexture(opened: cell.isOpened)
        case .dragonVault:  return artist.vaultTexture()
        case .none:         return artist.faceTexture(for: cell.tile, hazardHint: cell.nearbyHazards)
        }
    }

    // MARK: - Highlights

    /// Pulse a glow under a spot — used for the vault entrance and Pearl Compass.
    func highlight(_ spot: GridSpot, color: UIColor) {
        guard let node = tileNodes[spot] else { return }
        node.geometry?.firstMaterial?.emission.contents = color
        let pulse = SCNAction.sequence([
            SCNAction.customAction(duration: 0.6) { n, t in
                let a = 0.2 + 0.5 * Float(sin(Double(t) * .pi * 2))
                n.geometry?.firstMaterial?.emission.intensity = CGFloat(max(0, a))
            }
        ])
        node.runAction(SCNAction.repeatForever(pulse))
    }

    // MARK: - Tap -> grid spot

    /// Resolve a tap point in the SCNView into a grid spot, if it hit a tile.
    func spot(at point: CGPoint, in view: SCNView) -> GridSpot? {
        let hits = view.hitTest(point, options: [SCNHitTestOption.searchMode: SCNHitTestSearchMode.closest.rawValue])
        for hit in hits {
            var node: SCNNode? = hit.node
            while let current = node {
                if let name = current.name, name.hasPrefix("tile-") {
                    let parts = name.split(separator: "-")
                    if parts.count == 3, let c = Int(parts[1]), let r = Int(parts[2]) {
                        return GridSpot(column: c, row: r)
                    }
                }
                node = current.parent
            }
        }
        return nil
    }

    /// Burst of treasure particles at a spot (chest / vault).
    func celebrate(at spot: GridSpot) {
        guard let node = tileNodes[spot] else { return }
        let burst = SCNParticleSystem()
        burst.birthRate = 400
        burst.emissionDuration = 0.2
        burst.particleLifeSpan = 1.0
        burst.particleVelocity = 3
        burst.particleVelocityVariation = 2
        burst.spreadingAngle = 180
        burst.particleSize = 0.08
        burst.particleColor = UIColor(red: 1, green: 0.85, blue: 0.3, alpha: 1)
        burst.blendMode = .additive
        burst.birthDirection = .random
        burst.loops = false
        burst.isLightingEnabled = false
        let emitter = SCNNode()
        emitter.position = SCNVector3(node.position.x, 0.6, node.position.z)
        emitter.addParticleSystem(burst)
        scene.rootNode.addChildNode(emitter)
        emitter.runAction(SCNAction.sequence([SCNAction.wait(duration: 1.4), SCNAction.removeFromParentNode()]))
    }
}
