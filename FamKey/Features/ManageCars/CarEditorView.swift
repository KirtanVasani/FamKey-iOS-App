import SwiftUI

/// Add or edit a vehicle: its type, company and model. Each physical key gets its own card: main or spare, and where it's kept.
struct CarEditorView: View {
    @Bindable var viewModel: CarEditorViewModel
    @Environment(\.dismiss) private var dismiss
    /// The key that asked for a new place, while the "New place" prompt is open.
    @State private var placeRequestKeyID: String?
    @State private var newPlaceName = ""
    @State private var isConfirmingDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    kindPicker
                } header: {
                    Text("Type")
                }

                Section {
                    LabeledContent("Company") {
                        TextField(viewModel.kind.examples.company, text: $viewModel.make)
                            .textInputAutocapitalization(.words)
                            .multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Model") {
                        TextField(viewModel.kind.examples.model, text: $viewModel.model)
                            .textInputAutocapitalization(.words)
                            .multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Number plate") {
                        TextField("Optional", text: $viewModel.plate)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Nickname") {
                        TextField("Optional, e.g. Dad's \(viewModel.kind.examples.model)", text: $viewModel.nickname)
                            .textInputAutocapitalization(.words)
                            .multilineTextAlignment(.trailing)
                    }
                    Toggle("In service", isOn: $viewModel.isInService)
                } header: {
                    Text("Details")
                } footer: {
                    if !viewModel.displayName.isEmpty {
                        Text("Your family will see it as \u{201C}\(viewModel.displayName)\u{201D}.")
                    }
                }

                ForEach($viewModel.keys) { $key in
                    Section {
                        Picker("Type", selection: $key.kind) {
                            ForEach(KeyKind.allCases) { kind in
                                Text(kind.title).tag(kind)
                            }
                        }
                        .pickerStyle(.segmented)
                        .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))

                        if key.isNew {
                            placeMenu(for: $key)
                        } else if let location = key.currentLocation {
                            LabeledContent("Right now", value: location)
                        }
                    } header: {
                        keyHeader(key)
                    }
                }

                Section {
                    Button {
                        viewModel.addKey()
                    } label: {
                        Label("Add another key", systemImage: "plus.circle.fill")
                    }
                } footer: {
                    Text("Add one key for each physical key, including duplicates. The main key is the one used every day; the rest are spares. A vehicle needs at least one key.")
                }

                if !viewModel.isNew {
                    Section {
                        Button(role: .destructive) {
                            isConfirmingDelete = true
                        } label: {
                            Label("Delete Vehicle", systemImage: "trash")
                                .foregroundStyle(Palette.destructive)
                        }
                        .disabled(viewModel.isSaving)
                    }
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
            .confirmationDialog(
                "Delete \(viewModel.displayName.isEmpty ? "this vehicle" : viewModel.displayName)?",
                isPresented: $isConfirmingDelete,
                titleVisibility: .visible
            ) {
                Button("Delete Vehicle", role: .destructive) {
                    Task { await viewModel.deleteCar() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Its keys and reservations are removed too. This can't be undone.")
            }
            .onChange(of: viewModel.didSave) { _, saved in
                if saved { dismiss() }
            }
            .alert("New place", isPresented: Binding(
                get: { placeRequestKeyID != nil },
                set: { if !$0 { placeRequestKeyID = nil } }
            )) {
                TextField("e.g. Hook by the door", text: $newPlaceName)
                    .textInputAutocapitalization(.sentences)
                Button("Add") {
                    let keyID = placeRequestKeyID ?? ""
                    let name = newPlaceName
                    Task { await viewModel.addPlace(name, for: keyID) }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Where does your family leave keys? Everyone will see this place.")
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

    /// Big tappable tiles: car, scooter, motorcycle, bicycle, other.
    private var kindPicker: some View {
        HStack(spacing: 8) {
            ForEach(VehicleKind.allCases) { kind in
                let selected = viewModel.kind == kind
                Button {
                    viewModel.kind = kind
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: kind.symbol)
                            .font(.title3)
                            .frame(height: 26)
                        Text(kind.title)
                            .font(.caption2.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .foregroundStyle(selected ? Palette.onAccent : Palette.text)
                    .background(selected ? Palette.accent : Palette.surfaceRaised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(kind.title)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .listRowInsets(EdgeInsets(top: 10, leading: 10, bottom: 10, trailing: 10))
    }

    private func keyHeader(_ key: KeyDraft) -> some View {
        HStack {
            Label(viewModel.heading(for: key), systemImage: "key.fill")
            Spacer()
            if viewModel.keys.count > 1 {
                Button(role: .destructive) {
                    withAnimation { viewModel.removeKey(key) }
                } label: {
                    Text("Remove")
                        .font(.footnote.weight(.semibold))
                        .textCase(nil)
                }
                .foregroundStyle(Palette.destructive)
                .accessibilityLabel("Remove \(viewModel.heading(for: key))")
            }
        }
    }

    /// "Kept at" with the family's places, plus a way to add a new one without leaving the screen.
    private func placeMenu(for key: Binding<KeyDraft>) -> some View {
        Menu {
            Picker("Kept at", selection: key.place) {
                ForEach(viewModel.places, id: \.self) { place in
                    Text(place).tag(place)
                }
            }
            Divider()
            Button {
                newPlaceName = ""
                placeRequestKeyID = key.wrappedValue.id
            } label: {
                Label("Add a new place…", systemImage: "plus")
            }
        } label: {
            HStack {
                Text("Kept at")
                    .foregroundStyle(Palette.text)
                Spacer()
                Text(key.wrappedValue.place.isEmpty ? "Choose a place" : key.wrappedValue.place)
                    .foregroundStyle(key.wrappedValue.place.isEmpty ? Palette.warning : Palette.textMuted)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.footnote)
                    .foregroundStyle(Palette.textFaint)
            }
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Kept at, \(key.wrappedValue.place.isEmpty ? "not chosen" : key.wrappedValue.place)")
    }
}

#if DEBUG
#Preview("New") {
    CarEditorView(viewModel: CarEditorViewModel(
        householdID: DemoData.householdID, existing: nil, existingKeys: [],
        services: PreviewSupport.services(), places: DemoData.household.keyPlaces
    ))
}

#Preview("New, no places yet") {
    CarEditorView(viewModel: CarEditorViewModel(
        householdID: DemoData.householdID, existing: nil, existingKeys: [],
        services: PreviewSupport.services(), places: []
    ))
}

#Preview("Edit") {
    let state = DemoData.state()
    return CarEditorView(viewModel: CarEditorViewModel(
        householdID: DemoData.householdID,
        existing: state.cars[0],
        existingKeys: state.keys.filter { $0.carId == state.cars[0].id },
        services: PreviewSupport.services(),
        places: DemoData.household.keyPlaces
    ))
}
#endif
