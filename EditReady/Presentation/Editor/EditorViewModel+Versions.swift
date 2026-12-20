import Foundation

extension EditorViewModel {
    var manualVersions: [TimelineVersion] {
        versions.filter { $0.kind == .manual }
    }

    var automaticVersions: [TimelineVersion] {
        versions.filter { $0.kind == .automatic }
    }

    func loadVersions() async {
        do {
            let loadedVersions = try await timelineVersionRepository.loadVersions()
            editVersions { $0 = loadedVersions }
            rememberAutomaticSnapshot(newestAutomaticVersion?.timeline)
        } catch {
            present(error)
        }
    }

    func createCheckpoint(named proposedName: String) async {
        let name: String
        do {
            name = try CreateCheckpointUseCase().execute(proposedName: proposedName)
        } catch {
            presentNotice(error.localizedDescription)
            return
        }
        let checkpoint = TimelineVersion(name: name, kind: .manual, timeline: timeline)
        do {
            try await timelineVersionRepository.save(checkpoint)
            editVersions { $0.insert(checkpoint, at: 0) }
        } catch {
            present(error)
        }
    }

    func restore(version: TimelineVersion) async {
        await recordAutomaticVersion(protecting: version.id)
        recordHistory()
        editTimeline { $0 = version.timeline }
        rememberAutomaticSnapshot(version.timeline)
        await persistAndRefresh()
    }

    func deleteVersion(id: UUID) async {
        do {
            try await timelineVersionRepository.delete(versionID: id)
            editVersions { $0.removeAll { $0.id == id } }
        } catch {
            present(error)
        }
    }

    func recordAutomaticVersionIfNeeded() async {
        guard !isTimelineAtAutomaticSnapshot() else { return }
        await recordAutomaticVersion(protecting: nil)
    }

    private var newestAutomaticVersion: TimelineVersion? {
        automaticVersions.max { $0.createdAt < $1.createdAt }
    }

    private func recordAutomaticVersion(protecting protectedVersionID: UUID?) async {
        let snapshot = timeline
        let automaticVersion = TimelineVersion(kind: .automatic, timeline: snapshot)
        do {
            try await timelineVersionRepository.save(automaticVersion)
            rememberAutomaticSnapshot(snapshot)
            editVersions { $0.insert(automaticVersion, at: 0) }
            let prunedIDs = PruneAutomaticVersionsUseCase()
                .execute(versions: versions)
                .filter { $0 != protectedVersionID }
            for versionID in prunedIDs {
                try await timelineVersionRepository.delete(versionID: versionID)
                editVersions { $0.removeAll { $0.id == versionID } }
            }
        } catch {
            present(error)
        }
    }
}
