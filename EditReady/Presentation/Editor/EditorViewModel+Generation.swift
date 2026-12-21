import Foundation

extension EditorViewModel {
    var generationProviderNames: [String] {
        generationProviders.availableProviderNames(for: generation.capability)
    }

    var hasGenerationProvider: Bool {
        generationProviders.hasProviders(for: generation.capability)
    }

    var canStartGeneration: Bool {
        !generation.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && hasGenerationProvider
            && generationTask == nil
            && generation.pendingApproval == nil
    }

    func prepareGeneration() async {
        do {
            generation.configuration = try generationConfigurationStore.load()
            generation.savedSpeechScript = try await loadSpeechScriptUseCase.execute()
            let autoAllowed = try await generationApprovalRepository.loadAutoAllowedCapabilities()
            generation.approvalPolicy = GenerationApprovalPolicy(autoAllowedCapabilities: autoAllowed)
            rebuildGenerationProviders()
        } catch {
            generation.errorMessage = error.localizedDescription
        }
    }

    func selectGenerationCapability(_ capability: GenerationCapability) {
        generation.capability = capability
        generation.selectedProviderName = generationProviders.availableProviderNames(for: capability).first
        if capability == .speech,
           generation.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           let savedScript = generation.savedSpeechScript {
            generation.prompt = savedScript
        }
    }

    func saveGenerationSettings() async {
        do {
            try generationConfigurationStore.saveAPIKey(generation.configuration.apiKey)
            try generationConfigurationStore.saveEndpoint(generation.configuration.baseURL ?? "")
            try generationConfigurationStore.saveServiceName(generation.configuration.serviceName ?? "")
            for capability in GenerationCapability.allCases {
                try generationConfigurationStore.saveModelID(
                    generation.configuration.modelIDs[capability] ?? "",
                    for: capability
                )
            }
            rebuildGenerationProviders()
            generation.isShowingSettings = false
            generation.errorMessage = nil
        } catch {
            generation.errorMessage = error.localizedDescription
        }
    }

    func startGeneration() {
        guard generationTask == nil, generation.pendingApproval == nil else { return }
        let prompt = generation.prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else {
            generation.errorMessage = "Describe what you want to generate first."
            return
        }
        guard hasGenerationProvider else {
            generation.errorMessage = "Configure your generation agent endpoint in settings first."
            return
        }
        let capability = generation.capability
        let providerName = generation.selectedProviderName
        guard generation.approvalPolicy.requiresApproval(for: capability) else {
            submitGeneration(prompt: prompt, capability: capability, providerName: providerName)
            return
        }
        generation.pendingApproval = GenerationApprovalRequest(
            capability: capability,
            prompt: prompt,
            providerName: providerName
        )
    }

    func approvePendingGeneration(allowAlways: Bool) async {
        guard let request = generation.pendingApproval, generationTask == nil else { return }
        generation.pendingApproval = nil
        submitGeneration(
            prompt: request.prompt,
            capability: request.capability,
            providerName: request.providerName
        )
        if allowAlways {
            generation.approvalPolicy.setAutoAllowed(true, for: request.capability)
            await saveGenerationApproval()
        }
    }

    func cancelPendingGeneration() {
        generation.pendingApproval = nil
    }

    func setGenerationAutoAllowed(_ allowed: Bool, for capability: GenerationCapability) async {
        applyGenerationAutoAllow(allowed, for: capability)
        await saveGenerationApproval()
    }

    func applyGenerationAutoAllow(_ allowed: Bool, for capability: GenerationCapability) {
        generation.approvalPolicy.setAutoAllowed(allowed, for: capability)
    }

    func saveGenerationApproval() async {
        do {
            try await generationApprovalRepository.saveAutoAllowedCapabilities(
                generation.approvalPolicy.autoAllowedCapabilities
            )
        } catch {
            generation.errorMessage = error.localizedDescription
        }
    }

    func isGenerationAutoAllowed(_ capability: GenerationCapability) -> Bool {
        generation.approvalPolicy.isAutoAllowed(capability)
    }

    private func submitGeneration(
        prompt: String,
        capability: GenerationCapability,
        providerName: String?
    ) {
        generation.phase = .running(capability)
        generation.errorMessage = nil
        generationTask = Task { [weak self] in
            await self?.runGeneration(prompt: prompt, capability: capability, providerName: providerName)
        }
    }

    func cancelGeneration() {
        generationTask?.cancel()
    }

    private func runGeneration(
        prompt: String,
        capability: GenerationCapability,
        providerName: String?
    ) async {
        defer { generationTask = nil }
        do {
            let artifact = try await generateArtifact(
                prompt: prompt,
                capability: capability,
                providerName: providerName
            )
            try Task.checkCancellation()
            await importGeneratedArtifact(artifact)
        } catch is CancellationError {
            generation.phase = .cancelled
        } catch {
            generation.phase = .failed(error.localizedDescription)
            present(error)
        }
    }

    private func generateArtifact(
        prompt: String,
        capability: GenerationCapability,
        providerName: String?
    ) async throws -> GenerationArtifact {
        switch capability {
        case .video:
            return try await generationProviders
                .videoProvider(named: providerName)
                .generateVideo(VideoGenerationRequest(prompt: prompt))
        case .image:
            return try await generationProviders
                .imageProvider(named: providerName)
                .generateImage(ImageGenerationRequest(prompt: prompt))
        case .music:
            return try await generationProviders
                .musicProvider(named: providerName)
                .generateMusic(MusicGenerationRequest(prompt: prompt))
        case .speech:
            let voice = generation.voiceIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
            return try await generationProviders
                .speechProvider(named: providerName)
                .generateSpeech(SpeechGenerationRequest(text: prompt, voiceIdentifier: voice.isEmpty ? nil : voice))
        }
    }

    private func importGeneratedArtifact(_ artifact: GenerationArtifact) async {
        let importURL: URL
        if artifact.capability == .image {
            do {
                importURL = try await stillImageMaterializer.materialize(imageURL: artifact.fileURL, duration: 5)
            } catch {
                generation.phase = .failed(error.localizedDescription)
                present(error)
                return
            }
        } else {
            importURL = artifact.fileURL
        }
        let importedAssets = await importMedia(from: [importURL])
        guard let asset = importedAssets.first else {
            generation.phase = .failed("The generated media could not be imported.")
            return
        }
        switch artifact.capability {
        case .video, .image:
            await addAssetToTimeline(asset)
        case .music, .speech:
            await addAudioAssetToTimeline(asset)
        }
        if artifact.capability == .speech {
            generation.savedSpeechScript = generation.prompt
            do {
                try await saveSpeechScriptUseCase.execute(generation.prompt)
            } catch {
                present(error)
            }
        }
        let isPlaced = timeline.clips.contains { $0.assetID == asset.id }
            || timeline.allAudioClips.contains { $0.assetID == asset.id }
        generation.phase = isPlaced
            ? .finished(asset.name)
            : .failed("Generated media was added to the media pool but could not be placed on the timeline.")
    }

    private func rebuildGenerationProviders() {
        generationProviders = generationProviderFactory.makeRegistry(configuration: generation.configuration)
        let names = generationProviders.availableProviderNames(for: generation.capability)
        if let selected = generation.selectedProviderName, names.contains(selected) {
            return
        }
        generation.selectedProviderName = names.first
    }
}
