import AppKit
import Foundation
import SwiftUI
import Testing
@testable import EditReady

@Suite("Media pool view")
@MainActor
struct MediaPoolViewTests {
    private func makeView(
        assets: [MediaAsset] = [],
        selectedAssetID: UUID? = nil,
        thumbnails: [UUID: NSImage] = [:],
        isAssetInUse: @escaping (MediaAsset) -> Bool = { _ in false },
        onAdd: @escaping (MediaAsset) -> Void = { _ in },
        onTranscribe: @escaping (MediaAsset) -> Void = { _ in },
        onImport: @escaping () -> Void = {},
        onGenerate: @escaping () -> Void = {}
    ) -> MediaPoolView {
        MediaPoolView(
            assets: assets,
            selectedAssetID: selectedAssetID,
            thumbnails: thumbnails,
            isAssetInUse: isAssetInUse,
            onSelect: { _ in },
            onAdd: onAdd,
            onAddToAudio: { _ in },
            onTranscribe: onTranscribe,
            onReveal: { _ in },
            onRemove: { _ in },
            onImport: onImport,
            onGenerate: onGenerate
        )
    }

    private func render(_ view: MediaPoolView) {
        ViewHost.render(view, size: CGSize(width: 300, height: 700))
    }

    @Test func rendersEmptyPool() {
        render(makeView())
    }

    @Test func rendersVideoAndAudioAssets() {
        render(makeView(assets: [
            MediaAsset(name: "Interview", duration: 12, kind: .video),
            MediaAsset(name: "Music", duration: 3.5, kind: .audio)
        ]))
    }

    @Test func rendersSelectedAssetWithThumbnail() {
        let asset = MediaAsset(name: "B-Roll", duration: 5, kind: .video)
        render(makeView(
            assets: [asset],
            selectedAssetID: asset.id,
            thumbnails: [asset.id: NSImage(size: NSSize(width: 44, height: 28))]
        ))
    }

    @Test func rendersAssetInUse() {
        let asset = MediaAsset(name: "Locked", duration: 4, kind: .video)
        render(makeView(assets: [asset], isAssetInUse: { $0.id == asset.id }))
    }

    @Test func rendersManyAssets() {
        let assets = (0..<12).map { index in
            MediaAsset(
                name: "Clip \(index)",
                duration: Double(index),
                kind: index.isMultiple(of: 2) ? .video : .audio
            )
        }
        render(makeView(assets: assets))
    }

    @Test func rendersSelectedAudioAssetWithThumbnailInUse() {
        let asset = MediaAsset(name: "Score", duration: 8, kind: .audio)
        render(makeView(
            assets: [asset],
            selectedAssetID: asset.id,
            thumbnails: [asset.id: NSImage(size: NSSize(width: 44, height: 28))],
            isAssetInUse: { $0.id == asset.id }
        ))
    }

    @Test func rendersMixedAssetsWithPartialThumbnails() {
        let withThumbnail = MediaAsset(name: "Interview", duration: 12, kind: .video)
        let withoutThumbnail = MediaAsset(name: "B-Roll", duration: 4.5, kind: .video)
        let lockedAudio = MediaAsset(name: "Music", duration: 0, kind: .audio)
        render(makeView(
            assets: [withThumbnail, withoutThumbnail, lockedAudio],
            selectedAssetID: withoutThumbnail.id,
            thumbnails: [withThumbnail.id: NSImage(size: NSSize(width: 44, height: 28))],
            isAssetInUse: { $0.id == lockedAudio.id }
        ))
    }

}
