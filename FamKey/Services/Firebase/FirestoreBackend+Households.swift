import FirebaseFirestore
import Foundation

extension FirestoreBackend: HouseholdRepository {
    func createHousehold(name: String, adminName: String) async throws -> (Household, Member) {
        let uid = try await currentUserID()
        do {
            // Pick a code nobody else uses.
            var code = InviteCode.generate()
            for _ in 0..<5 where try await inviteCode(code).getDocument().exists {
                code = InviteCode.generate()
            }

            let householdRef = db.collection("households").document()
            let household = Household(id: householdRef.documentID, name: name, inviteCode: code)
            let admin = Member(id: uid, householdId: household.id, displayName: adminName, role: .admin)

            // A batch writes several documents all-or-nothing.
            let batch = db.batch()
            batch.setData([
                "name": name,
                "inviteCode": code,
                "createdBy": uid,
                "createdAt": Timestamp(date: Date()),
            ], forDocument: householdRef)
            batch.setData(["displayName": adminName, "role": MemberRole.admin.rawValue], forDocument: members(household.id).document(uid))
            batch.setData(["householdId": household.id], forDocument: inviteCode(code))
            batch.setData(["householdId": household.id], forDocument: userDocument(uid))
            try await batch.commit()
            return (household, admin)
        } catch {
            throw Self.friendly(error)
        }
    }

    func joinHousehold(inviteCode raw: String, displayName: String) async throws -> (Household, Member) {
        let uid = try await currentUserID()
        let code = InviteCode.normalize(raw)
        do {
            let invite = try await inviteCode(code).getDocument()
            guard let householdID = invite.data()?["householdId"] as? String else { throw FamKeyError.householdNotFound }

            let memberRef = members(householdID).document(uid)
            let existing = try await memberRef.getDocument()
            let member: Member
            if existing.exists, let current = FirestoreFields.member(existing, householdID: householdID) {
                // Joining again (for example after reinstalling): keep the role, update the name.
                try await memberRef.updateData(["displayName": displayName])
                member = Member(id: uid, householdId: householdID, displayName: displayName, role: current.role)
            } else {
                // The security rules check this code matches the household's code.
                try await memberRef.setData(["displayName": displayName, "role": MemberRole.member.rawValue, "inviteCode": code])
                member = Member(id: uid, householdId: householdID, displayName: displayName, role: .member)
            }

            try await userDocument(uid).setData(["householdId": householdID])

            guard let household = FirestoreFields.household(try await household(householdID).getDocument()) else {
                throw FamKeyError.householdNotFound
            }
            return (household, member)
        } catch {
            throw Self.friendly(error)
        }
    }

    func household(id householdID: String) -> AsyncThrowingStream<Household, Error> {
        AsyncThrowingStream { continuation in
            let holder = ListenerHolder()
            let task = Task {
                do {
                    _ = try await self.currentUserID()
                } catch {
                    continuation.finish(throwing: error)
                    return
                }
                let registration = self.household(householdID).addSnapshotListener { snapshot, error in
                    if let error {
                        continuation.finish(throwing: Self.friendly(error))
                    } else if let snapshot, let household = FirestoreFields.household(snapshot) {
                        continuation.yield(household)
                    }
                }
                holder.set(registration)
            }
            continuation.onTermination = { _ in
                task.cancel()
                holder.remove()
            }
        }
    }

    func updateKeyPlaces(_ places: [String], in householdID: String) async throws {
        do {
            try await household(householdID).updateData(["keyPlaces": places])
        } catch {
            throw Self.friendly(error)
        }
    }

    func members(in householdID: String) -> AsyncThrowingStream<[Member], Error> {
        listen({ self.members(householdID) }) { documents in
            documents
                .compactMap { FirestoreFields.member($0, householdID: householdID) }
                .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
        }
    }

    func updateMember(_ member: Member) async throws {
        do {
            try await members(member.householdId).document(member.id).updateData([
                "displayName": member.displayName,
                "photo": member.photo ?? FieldValue.delete(),
            ])
        } catch {
            throw Self.friendly(error)
        }
    }

    func leaveHousehold(member: Member) async throws {
        do {
            if member.isAdmin {
                let snapshot = try await members(member.householdId).getDocuments()
                let others = snapshot.documents.compactMap { FirestoreFields.member($0, householdID: member.householdId) }
                    .filter { $0.id != member.id }
                // Never leave a family without an admin.
                if !others.contains(where: \.isAdmin), let next = others.first {
                    try await members(member.householdId).document(next.id).updateData(["role": MemberRole.admin.rawValue])
                }
            }
            try await members(member.householdId).document(member.id).delete()
            try await userDocument(member.id).delete()
        } catch {
            throw Self.friendly(error)
        }
    }
}
