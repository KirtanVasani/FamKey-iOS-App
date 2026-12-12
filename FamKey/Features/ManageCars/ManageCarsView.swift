import SwiftUI

struct ManageCarsView: View {
    @State private var viewModel: ManageCarsViewModel
    @State private var placePendingDelete: String?
    /// The place being renamed, while the "Rename place" prompt is open.
    @State private var placeBeingRenamed: String?
    @State private var renamedPlaceName = ""
    @State private var isAddingPlace = false
    @State private var newPlaceName = ""

    init(viewModel: ManageCarsViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        content
            .screenBackground()
            .navigationTitle("Vehicles & Key Places")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        viewModel.addTapped()
                    } label: {
                        Label("Add Vehicle", systemImage: "plus")
                    }
                }
            }
            .task { await viewModel.observe() }
            .sheet(item: $viewModel.editor) { editor in
                CarEditorView(viewModel: editor)
            }
            .confirmationDialog(
                "Remove \(placePendingDelete ?? "place")?",
                isPresented: Binding(
                    get: { placePendingDelete != nil },
                    set: { if !$0 { placePendingDelete = nil } }
                ),
                titleVisibility: .visible,
                presenting: placePendingDelete
            ) { place in
                Button("Remove Place", role: .destructive) {
                    Task { await viewModel.removePlace(place) }
                }
                Button("Cancel", role: .cancel) {}
            } message: { place in
                let count = viewModel.keyCount(at: place)
                Text(count == 0
                     ? "It won't be offered when returning a vehicle any more."
                     : "It won't be offered any more. The \(count == 1 ? "key" : "\(count) keys") there stay until someone moves them.")
            }
            .alert("Rename place", isPresented: Binding(
                get: { placeBeingRenamed != nil },
                set: { if !$0 { placeBeingRenamed = nil } }
            )) {
                TextField("Place name", text: $renamedPlaceName)
                    .textInputAutocapitalization(.sentences)
                Button("Save") {
                    let old = placeBeingRenamed ?? ""
                    let name = renamedPlaceName
                    Task { await viewModel.renamePlace(old, to: name) }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Keys kept there move to the new name.")
            }
            .alert("New place", isPresented: $isAddingPlace) {
                TextField("e.g. Hook by the door", text: $newPlaceName)
                    .textInputAutocapitalization(.sentences)
                Button("Add") {
                    let name = newPlaceName
                    Task { await viewModel.addPlace(name) }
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

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading {
            ProgressView()
        } else if let error = viewModel.loadError {
            ContentUnavailableView("Can't Load Vehicles", systemImage: "exclamationmark.triangle", description: Text(error))
        } else {
            List {
                placesSection
                carsSection
            }
            .listStyle(.insetGrouped)
            .darkListStyle()
        }
    }

    /// Step 1 for a new family: where keys are kept. These become the choices when returning a car.
    private var placesSection: some View {
        Section {
            ForEach(viewModel.places, id: \.self) { place in
                HStack(spacing: 12) {
                    Button {
                        renamedPlaceName = place
                        placeBeingRenamed = place
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "mappin.circle.fill")
                                .foregroundStyle(Palette.accent)
                            Text(place)
                                .foregroundStyle(Palette.text)
                            Spacer()
                            Image(systemName: "pencil")
                                .foregroundStyle(Palette.textMuted)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Rename \(place)")
                    let count = viewModel.keyCount(at: place)
                    if count > 0 {
                        Text(count == 1 ? "1 key" : "\(count) keys")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Button {
                        placePendingDelete = place
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(Palette.destructive)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Remove \(place)")
                }
            }
            .onMove { source, destination in Task { await viewModel.movePlaces(from: source, to: destination) } }

            Button {
                newPlaceName = ""
                isAddingPlace = true
            } label: {
                Label("Add a place", systemImage: "plus.circle.fill")
            }
        } header: {
            Text("Where keys are kept")
        } footer: {
            Text(viewModel.places.isEmpty
                 ? "Start here: add the spots where your family leaves keys, like a hook by the door or a drawer. You'll pick from them when adding keys and returning a vehicle."
                 : "Tap a place to rename it. Shown when someone returns a vehicle or hands off a key.")
        }
    }

    private var carsSection: some View {
        Section {
            if viewModel.cars.isEmpty {
                Text("No vehicles yet. Add each car, scooter or bike and its keys.")
                    .foregroundStyle(.secondary)
            }
            ForEach(viewModel.cars) { car in
                Button {
                    viewModel.editTapped(car)
                } label: {
                    HStack(spacing: 12) {
                        CarIcon(status: car.status, kind: car.kind, photoURL: car.photoURL, size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(car.name).foregroundStyle(.primary)
                            Text(subtitle(for: car))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
            }
            Button {
                viewModel.addTapped()
            } label: {
                Label("Add a vehicle", systemImage: "plus.circle.fill")
            }
        } header: {
            Text("Vehicles")
        } footer: {
            if !viewModel.cars.isEmpty {
                Text("Tap a vehicle to edit it, change its keys or delete it.")
            }
        }
    }

    private func subtitle(for car: Car) -> String {
        let count = viewModel.keyCount(for: car)
        let keys = count == 1 ? "1 key" : "\(count) keys"
        return car.plate.isEmpty ? keys : "\(car.plate) · \(keys)"
    }
}

#if DEBUG
#Preview("Cars") {
    NavigationStack {
        ManageCarsView(viewModel: ManageCarsViewModel(householdID: DemoData.householdID, member: DemoData.dad, services: PreviewSupport.services()))
    }
}

#Preview("Empty") {
    NavigationStack {
        ManageCarsView(viewModel: ManageCarsViewModel(householdID: DemoData.householdID, member: DemoData.dad, services: PreviewSupport.services(PreviewSupport.emptyState)))
    }
}
#endif
