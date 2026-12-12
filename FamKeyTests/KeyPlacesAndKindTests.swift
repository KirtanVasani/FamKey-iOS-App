import Foundation
import Testing
@testable import FamKey

/// Family-chosen key places, the main/spare key choice, and the screens that use them.
@MainActor
struct KeyPlacesAndKindTests {
    // MARK: Places

    @Test func placeNamesAreCleanedAndUnique() {
        #expect(KeyPlaces.cleaned("  Hook by the door ", existing: []) == "Hook by the door")
        #expect(KeyPlaces.cleaned("   ", existing: []) == nil)
        #expect(KeyPlaces.cleaned("hall hook", existing: ["Hall hook"]) == nil)
        #expect(KeyPlaces.problem(with: "hall hook", existing: ["Hall hook"]) == "That place is already on the list.")
        #expect(KeyPlaces.cleaned(String(repeating: "a", count: 41), existing: []) == nil)
    }

    @Test func placesInUseAreNeverHidden() {
        let keys = [
            CarKey(id: "1", carId: "c", label: "Main key", holder: .place("Old shelf")),
            CarKey(id: "2", carId: "c", label: "Spare key", holder: .place("Hall hook")),
            CarKey(id: "3", carId: "c", label: "Spare key 2", holder: .member(id: "mom")),
        ]
        #expect(KeyPlaces.all(saved: ["Hall hook", "Drawer"], keys: keys) == ["Hall hook", "Drawer", "Old shelf"])
    }

    @Test func newFamiliesStartWithNoPlaces() async throws {
        let backend = InMemoryBackend(fileURL: nil)
        let (household, _) = try await backend.createHousehold(name: "New", adminName: "Me")
        #expect(household.keyPlaces.isEmpty)
    }

    @Test func savedPlacesArriveLive() async throws {
        let backend = InMemoryBackend(fileURL: nil)
        let (household, _) = try await backend.createHousehold(name: "New", adminName: "Me")
        try await backend.updateKeyPlaces(["Hook", "Drawer"], in: household.id)
        let first = try await Emulatorless.first(backend.household(id: household.id))
        #expect(first?.keyPlaces == ["Hook", "Drawer"])
    }

    @Test func oldSavedFamiliesStillLoad() throws {
        let json = #"{"id":"h","name":"Family","inviteCode":"ABCDEF"}"#
        let household = try JSONDecoder().decode(Household.self, from: Data(json.utf8))
        #expect(household.keyPlaces.isEmpty)
    }

    @Test func manageCarsAddsRemovesAndOrdersPlaces() async throws {
        let backend = InMemoryBackend(fileURL: nil)
        let (household, admin) = try await backend.createHousehold(name: "New", adminName: "Me")
        let viewModel = ManageCarsViewModel(householdID: household.id, member: admin, services: .local(backend))

        await viewModel.addPlace("Hook by the door")
        await viewModel.addPlace("Office drawer")
        await viewModel.addPlace("hook BY the door")
        #expect(viewModel.places == ["Hook by the door", "Office drawer"])
        #expect(viewModel.alert?.message == "That place is already on the list.")

        await viewModel.movePlaces(from: [1], to: 0)
        await viewModel.removePlace("Hook by the door")
        let saved = await backend.snapshot().households.first?.keyPlaces
        #expect(saved == ["Office drawer"])
    }

    @MainActor
    @Test func renamingAPlaceMovesItsKeys() async throws {
        let backend = TestData.backend()
        let viewModel = ManageCarsViewModel(householdID: DemoData.householdID, member: DemoData.dad, services: .local(backend))
        let observing = Task { await viewModel.observe() }
        defer { observing.cancel() }
        while viewModel.places.isEmpty || viewModel.keys.isEmpty { try await Task.sleep(for: .milliseconds(20)) }
        let before = viewModel.keyCount(at: DemoData.seventh)

        await viewModel.renamePlace(DemoData.seventh, to: "Door hook")

        #expect(viewModel.places.first == "Door hook")
        let keys = await backend.snapshot().keys
        #expect(keys.filter { $0.holder.placeName == "Door hook" }.count == before)
        #expect(!keys.contains { $0.holder.placeName == DemoData.seventh })

        await viewModel.renamePlace("Door hook", to: DemoData.tenth)
        #expect(viewModel.alert?.message == "That place is already on the list.")
    }

    // MARK: Main and spare keys

    @Test func labelsFollowTheKind() {
        #expect(KeyKind.labels(for: [.main, .spare, .spare]) == ["Main key", "Spare key", "Spare key 2"])
        #expect(KeyKind(label: "Main key") == .main)
        #expect(KeyKind(label: "Spare key 2") == .spare)
        #expect(KeyKind(label: "Key 3") == .spare)
    }

    @Test func newCarStartsWithAMainKeyAtTheFirstPlace() {
        let viewModel = CarEditorViewModel(householdID: "h", existing: nil, existingKeys: [], services: .local(TestData.backend()), places: ["Hook", "Drawer"])
        #expect(viewModel.keys.map(\.kind) == [.main])
        #expect(viewModel.keys.first?.place == "Hook")
        viewModel.addKey()
        #expect(viewModel.keys.map(\.kind) == [.main, .spare])
    }

    @Test func keysNeedAPlaceBeforeSaving() {
        let viewModel = CarEditorViewModel(householdID: "h", existing: nil, existingKeys: [], services: .local(TestData.backend()), places: [])
        viewModel.make = "Maruti"
        viewModel.model = "Swift"
        #expect(viewModel.missingPlace)
        #expect(!viewModel.canSave)
    }

    @Test func placeAddedFromTheKeyPickerIsSavedAndChosen() async throws {
        let backend = InMemoryBackend(fileURL: nil)
        let (household, _) = try await backend.createHousehold(name: "New", adminName: "Me")
        let viewModel = CarEditorViewModel(householdID: household.id, existing: nil, existingKeys: [], services: .local(backend), places: [])
        let keyID = try #require(viewModel.keys.first?.id)

        await viewModel.addPlace("Hook by the door", for: keyID)

        #expect(viewModel.keys.first?.place == "Hook by the door")
        #expect(await backend.snapshot().households.first?.keyPlaces == ["Hook by the door"])
    }

    @Test func savingUsesKindsForLabels() async throws {
        let backend = InMemoryBackend(fileURL: nil)
        let (household, _) = try await backend.createHousehold(name: "New", adminName: "Me")
        let viewModel = CarEditorViewModel(householdID: household.id, existing: nil, existingKeys: [], services: .local(backend), places: ["Hook"])
        viewModel.make = "Maruti"
        viewModel.model = "Swift"
        viewModel.addKey()
        viewModel.addKey()
        viewModel.keys[0].kind = .spare
        viewModel.keys[1].kind = .main

        await viewModel.save()

        let labels = await backend.snapshot().keys.map(\.label).sorted()
        #expect(labels == ["Main key", "Spare key", "Spare key 2"])
        #expect(viewModel.didSave)
    }
}

@MainActor
struct VehicleEditorTests {
    @Test func companyAndModelAreBothNeeded() {
        let viewModel = CarEditorViewModel(householdID: "h", existing: nil, existingKeys: [], services: .local(TestData.backend()), places: ["Hook"])
        viewModel.make = "Honda"
        #expect(!viewModel.canSave)
        viewModel.model = "Activa 6G"
        #expect(viewModel.canSave)
        #expect(viewModel.displayName == "Honda Activa 6G")
        viewModel.nickname = "Dad's Activa"
        #expect(viewModel.displayName == "Dad's Activa")
    }

    @Test func savesTypeCompanyAndModel() async throws {
        let backend = InMemoryBackend(fileURL: nil)
        let (household, _) = try await backend.createHousehold(name: "New", adminName: "Me")
        let viewModel = CarEditorViewModel(householdID: household.id, existing: nil, existingKeys: [], services: .local(backend), places: ["Hook"])
        viewModel.kind = .scooter
        viewModel.make = " Honda "
        viewModel.model = "Activa 6G"

        await viewModel.save()

        let saved = try #require(await backend.snapshot().cars.first)
        #expect(saved.kind == .scooter)
        #expect(saved.make == "Honda")
        #expect(saved.model == "Activa 6G")
        #expect(saved.name == "Honda Activa 6G")
    }

    @Test func olderVehiclesKeepTheirNameAsNickname() {
        let old = Car(id: "c", householdId: "h", name: "Hyundai Creta", plate: "", photoURL: nil, status: .available)
        let viewModel = CarEditorViewModel(householdID: "h", existing: old, existingKeys: [], services: .local(TestData.backend()), places: [])
        #expect(viewModel.nickname == "Hyundai Creta")
        #expect(viewModel.displayName == "Hyundai Creta")
    }
}

/// Reads the first value from a stream without needing the Firebase emulator.
enum Emulatorless {
    static func first<T>(_ stream: AsyncThrowingStream<T, Error>) async throws -> T? {
        for try await value in stream { return value }
        return nil
    }
}

struct PhoneDisplayTests {
    @Test func countryCodeIsSpacedFromTheNumber() {
        #expect(PhoneNumber.displayed("+919833170797") == "+91 9833170797")
        #expect(PhoneNumber.displayed("+14155550123") == "+1 4155550123")
        #expect(PhoneNumber.displayed("+971501234567") == "+971 501234567")
        #expect(PhoneNumber.displayed("Signed in") == "Signed in")
    }
}

@MainActor
struct DeleteFromManageCarsTests {
    @Test func editorDeletesTheCar() async throws {
        let services = PreviewSupport.services()
        let car = try #require(try await Emulatorless.first(services.cars.cars(in: DemoData.householdID))?.first)
        let editor = CarEditorViewModel(householdID: DemoData.householdID, existing: car, existingKeys: [], services: services, places: [])
        await editor.deleteCar()
        #expect(editor.didSave)
        let left = try await Emulatorless.first(services.cars.cars(in: DemoData.householdID)) ?? []
        #expect(!left.contains { $0.id == car.id })
    }

    @Test func removingAPlaceKeepsTheOthers() async throws {
        let services = PreviewSupport.services()
        let manage = ManageCarsViewModel(householdID: DemoData.householdID, member: DemoData.dad, services: services)
        let observing = Task { await manage.observe() }
        defer { observing.cancel() }
        while manage.places.isEmpty { try await Task.sleep(for: .milliseconds(20)) }
        await manage.removePlace(DemoData.seventh)
        #expect(manage.places == [DemoData.tenth])
    }
}
