import Foundation

extension EditorViewModel {
    func libraryAudioURL(for item: MediaLibraryCatalogItem) throws -> URL {
        guard let cachesDirectory = FileManager.default.urls(
            for: .cachesDirectory,
            in: .userDomainMask
        ).first else {
            throw CocoaError(.fileNoSuchFile)
        }
        let directory = cachesDirectory.appendingPathComponent("EditReadyLibrary", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("\(item.title).wav")
        if FileManager.default.fileExists(atPath: url.path) {
            return url
        }
        let data = GenerateLibraryAudioUseCase().execute(item: item)
        try data.write(to: url, options: .atomic)
        return url
    }

    func insertLibraryItem(_ item: MediaLibraryCatalogItem) async -> AgentActionOutcome {
        do {
            let url = try libraryAudioURL(for: item)
            let imported = await importMedia(from: [url])
            guard imported.first != nil else {
                return .skipped("The library item could not be imported.")
            }
            return await addAudio(named: item.title)
        } catch {
            present(error)
            return .skipped("The library item could not be prepared.")
        }
    }
}
