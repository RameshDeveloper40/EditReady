import SwiftUI

enum InspectorMode: String, CaseIterable, Identifiable {
    case chat = "Chat"
    case transcript = "Transcript"
    case graphics = "Graphics"
    case color = "Color"
    case speed = "Speed"
    case audio = "Audio"

    var id: String { rawValue }
}

struct InspectorPanelView: View {
    let editorViewModel: EditorViewModel
    let chatViewModel: AgentChatViewModel

    @Binding var mode: InspectorMode

    var body: some View {
        VStack(spacing: 0) {
            Picker("Inspector Mode", selection: $mode) {
                ForEach(InspectorMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .accessibilityIdentifier("inspector.modePicker")
            .padding(10)
            Divider().overlay(ColorPalette.border)
            switch mode {
            case .chat:
                AgentChatPanelView(
                    viewModel: chatViewModel,
                    onAttachSelection: {
                        chatViewModel.attachReferences(editorViewModel.currentAgentReferences())
                    },
                    mentionCandidates: {
                        editorViewModel.agentMentionCandidates()
                    }
                )
            case .transcript:
                TranscriptPanelView(
                    viewModel: editorViewModel,
                    onAttachToAgent: { word in
                        chatViewModel.attachReferences([editorViewModel.agentReference(for: word)])
                    }
                )
            case .graphics:
                TitleInspectorView(editorViewModel: editorViewModel)
            case .color:
                ColorInspectorView(editorViewModel: editorViewModel)
            case .speed:
                SpeedInspectorView(editorViewModel: editorViewModel)
            case .audio:
                AudioInspectorView(editorViewModel: editorViewModel)
            }
        }
        .background(ColorPalette.sidebarBackground)
    }
}
