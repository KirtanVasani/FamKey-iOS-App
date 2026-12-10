import SwiftUI

struct ManageCarsView: View {
    @State private var viewModel: ManageCarsViewModel
    @State private var carPendingDelete: Car?

    init(viewModel: ManageCarsViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        content
            .screenBackground()
            .navigationTitle("Manage Cars")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        viewModel.addTapped()
                    } label: {
                        Label("Add Car", systemImage: "plus")
                    }
                }
            }
            .task { await viewModel.observe() }
            .sheet(item: $viewModel.editor) { editor in
                CarEditorView(viewModel: editor)
            }
            .confirmationDialog(
                "Remove \(carPendingDelete?.name ?? "car")?",
                isPresented: Binding(
                    get: { carPendingDelete != nil },
                    set: { if !$0 { carPendingDelete = nil } }
                ),
                titleVisibility: .visible,
                presenting: carPendingDelete
            ) { car in
                Button("Remove Car", role: .destructive) {
                    Task { await viewModel.delete(car) }
                }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("Its keys and reservations are removed too. This can't be undone.")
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
            ContentUnavailableView("Can't Load Cars", systemImage: "exclamationmark.triangle", description: Text(error))
        } else if viewModel.cars.isEmpty {
            ContentUnavailableView {
                Label("No Cars", systemImage: "car.side")
            } description: {
                Text("Add each family car and its keys.")
            } actions: {
                Button("Add Car") { viewModel.addTapped() }
                    .buttonStyle(.borderedProminent)
            }
        } else {
            List {
                ForEach(viewModel.cars) { car in
                    Button {
                        viewModel.editTapped(car)
                    } label: {
                        HStack(spacing: 12) {
                            CarIcon(status: car.status, photoURL: car.photoURL, size: 40)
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
                    .swipeActions {
                        Button("Remove", role: .destructive) {
                            carPendingDelete = car
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .darkListStyle()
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
