import SwiftUI

struct SpeechCleanupReviewView: View {
    let viewModel: EditorViewModel
    let plan: SpeechCleanupPlan

    @Environment(\.dismiss) private var dismiss
    @State private var selectedIDs: Set<UUID>
    @State private var isApplying = false

    init(viewModel: EditorViewModel, plan: SpeechCleanupPlan) {
        self.viewModel = viewModel
        self.plan = plan
        _selectedIDs = State(initialValue: Set(plan.items.map(\.id)))
    }

    private var selectedItems: [SpeechCleanupItem] {
        plan.items.filter { selectedIDs.contains($0.id) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(SpeechCleanupKind.allCases) { kind in
                        section(for: kind)
                    }
                }
                .padding(.vertical, 2)
            }
            footer
        }
        .padding(18)
        .frame(width: 540, height: 460)
        .background(ColorPalette.panelBackground)
    }

    private var header: some View {
        HStack {
            Label("Clean Speech", systemImage: "wand.and.stars")
                .font(Typography.heading())
                .foregroundStyle(ColorPalette.textPrimary)
            Spacer()
            Button("Done") {
                viewModel.cancelSpeechCleanup()
                dismiss()
            }
            .buttonStyle(EditorButtonStyle())
            .accessibilityIdentifier("speechCleanup.done")
        }
    }

    @ViewBuilder
    private func section(for kind: SpeechCleanupKind) -> some View {
        let items = plan.items(of: kind)
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(kind.title)
                        .font(Typography.caption())
                        .foregroundStyle(ColorPalette.textSecondary)
                    Text("\(items.count)")
                        .font(Typography.caption())
                        .foregroundStyle(ColorPalette.textSecondary.opacity(0.8))
                    Spacer()
                    Button(selectedIDs.isSuperset(of: items.map(\.id)) ? "Deselect All" : "Select All") {
                        toggle(items)
                    }
                    .buttonStyle(EditorButtonStyle())
                    .font(Typography.caption())
                }
                ForEach(items) { item in
                    itemRow(item)
                }
            }
        }
    }

    private func itemRow(_ item: SpeechCleanupItem) -> some View {
        Toggle(isOn: binding(for: item.id)) {
            HStack(spacing: 8) {
                Text(item.label)
                    .font(Typography.body())
                    .foregroundStyle(ColorPalette.textPrimary)
                    .lineLimit(1)
                Spacer()
                Text(String(format: "%.1fs", item.range.duration))
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary)
                Text(item.range.start.shortClockLabel)
                    .font(Typography.caption())
                    .foregroundStyle(ColorPalette.textSecondary.opacity(0.8))
            }
        }
        .toggleStyle(.checkbox)
        .accessibilityIdentifier("speechCleanup.item.\(item.id.uuidString)")
    }

    private var footer: some View {
        HStack {
            Text(String(format: "%d selected · saves %.1fs", selectedIDs.count, selectedItems.reduce(0) { $0 + $1.range.duration }))
                .font(Typography.caption())
                .foregroundStyle(ColorPalette.textSecondary)
            Spacer()
            Button("Cancel") {
                viewModel.cancelSpeechCleanup()
                dismiss()
            }
            .buttonStyle(EditorButtonStyle())
            Button("Apply") {
                isApplying = true
                Task {
                    await viewModel.applySpeechCleanup(itemIDs: selectedIDs)
                    isApplying = false
                    dismiss()
                }
            }
            .buttonStyle(EditorButtonStyle())
            .disabled(selectedIDs.isEmpty || isApplying)
            .accessibilityIdentifier("speechCleanup.apply")
        }
    }

    private func binding(for id: UUID) -> Binding<Bool> {
        Binding(
            get: { selectedIDs.contains(id) },
            set: { isSelected in
                if isSelected {
                    selectedIDs.insert(id)
                } else {
                    selectedIDs.remove(id)
                }
            }
        )
    }

    private func toggle(_ items: [SpeechCleanupItem]) {
        let ids = items.map(\.id)
        if selectedIDs.isSuperset(of: ids) {
            selectedIDs.subtract(ids)
        } else {
            selectedIDs.formUnion(ids)
        }
    }
}
