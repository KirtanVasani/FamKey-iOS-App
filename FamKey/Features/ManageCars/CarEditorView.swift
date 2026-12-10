import SwiftUI

struct CarEditorView: View {
    @Bindable var viewModel: CarEditorViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Car") {
                    TextField("Name, e.g. Honda City", text: $viewModel.name)
                        .textInputAutocapitalization(.words)
                    TextField("Number plate", text: $viewModel.plate)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                    Toggle("In service", isOn: $viewModel.isInService)
                }

                Section {
                    ForEach($viewModel.keys) { $key in
                        VStack(alignment: .leading, spacing: 8) {
                            TextField("Key name", text: $key.label)
                            if key.isNew {
                                Picker("Starts at", selection: $key.startingPlace) {
                                    ForEach(viewModel.places, id: \.self) { place in
                                        Text(place).tag(place)
                                    }
                                }
                            }
                        }
                    }
                    .onDelete { viewModel.removeKeys(at: $0) }

                    Button {
                        viewModel.addKey()
                    } label: {
                        Label("Add another key", systemImage: "plus.circle.fill")
                    }
                } header: {
                    Text("Keys")
                } footer: {
                    Text("Add one row per physical key, including duplicates. Swipe to remove.")
                }
            }
            .darkListStyle()
            .navigationTitle(viewModel.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task { await viewModel.save() }
                    }
                    .disabled(!viewModel.canSave)
                }
            }
            .onChange(of: viewModel.didSave) { _, saved in
                if saved { dismiss() }
            }
            .alert(
                viewModel.alert?.title ?? "",
                isPresented: Binding(
                    get: { viewModel.alert != nil },
                    set: { if !$0 { viewModel.alert = nil } }
                ),
                presenting: viewModel.alert
            ) { _ in
                Button("OK", role: .cancel) {}
            } message: { alert in
                Text(alert.message)
            }
        }
        .tint(Palette.accent)
        .interactiveDismissDisabled(viewModel.isSaving)
    }
}

#if DEBUG
#Preview("New") {
    CarEditorView(viewModel: CarEditorViewModel(householdID: DemoData.householdID, existing: nil, existingKeys: [], services: PreviewSupport.services()))
}

#Preview("Edit") {
    let state = DemoData.state()
    return CarEditorView(viewModel: CarEditorViewModel(
        householdID: DemoData.householdID,
        existing: state.cars[0],
        existingKeys: state.keys.filter { $0.carId == state.cars[0].id },
        services: PreviewSupport.services()
    ))
}
#endif
