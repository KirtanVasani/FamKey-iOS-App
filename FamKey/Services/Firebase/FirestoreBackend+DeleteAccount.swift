import FirebaseAuth
import FirebaseFirestore
import Foundation

extension FirestoreBackend {
    func deleteAccount(member: Member, verification: PhoneVerification?) async throws {
        guard let user = auth.currentUser, user.uid == member.id else { throw FamKeyError.noAccess }
        let householdID = member.householdId
        let isPhoneAccount = user.providerData.contains { $0.providerID == PhoneAuthProviderID }

        do {
            // Firebase only deletes an account that signed in recently. A fresh SMS code right now
            // proves it's really this person and satisfies that check.
            if isPhoneAccount {
                guard let verification else { throw FamKeyError.signInFailed }
                let credential = PhoneAuthProvider.provider(auth: auth).credential(
                    withVerificationID: verification.verificationID, verificationCode: verification.code
                )
                _ = try await user.reauthenticate(with: credential)
            } else if let number = Self.phoneNumber(fromNumberOnlyEmail: user.email) {
                // Number-only account (SMS off): its password is known, so this needs no code.
                _ = try await user.reauthenticate(with: EmailAuthProvider.credential(
                    withEmail: Self.numberOnlyEmail(for: number), password: Self.numberOnlyPassword(for: number)
                ))
            }

            let driving = try await cars(householdID).whereField("driverId", isEqualTo: member.id).getDocuments()
            let holding = try await keys(householdID)
                .whereField("holderType", isEqualTo: "member")
                .whereField("holderValue", isEqualTo: member.id)
                .getDocuments()
            try AccountDeletionRules.validate(isDrivingACar: !driving.isEmpty, isHoldingAKey: !holding.isEmpty)

            // Their bookings. Each cancel also frees the slot on the car.
            let bookings = try await reservations(householdID).whereField("memberId", isEqualTo: member.id).getDocuments()
            for booking in bookings.documents {
                try await cancelReservation(id: booking.documentID, in: householdID)
            }

            let everyone = try await members(householdID).getDocuments()
            if everyone.documents.allSatisfy({ $0.documentID == member.id }) {
                try await deleteFamily(householdID, lastMemberID: member.id)
            } else {
                // Removes the membership and users/{uid}, and hands admin to someone else if needed.
                try await leaveHousehold(member: member)
            }

            do {
                try await user.delete()
            } catch where user.isAnonymous {
                // An anonymous account holds no personal data once the above is gone, so signing out is enough.
                try auth.signOut()
            }
        } catch {
            throw Self.friendly(error)
        }
    }

    /// Deletes everything in a family. Only runs when its last member deletes their account,
    /// who is then always an admin (leaving hands admin to someone else first).
    private func deleteFamily(_ householdID: String, lastMemberID: String) async throws {
        for collection in [cars(householdID), keys(householdID), trips(householdID), reservations(householdID)] {
            let batch = db.batch()
            for document in try await collection.getDocuments().documents {
                batch.deleteDocument(document.reference)
            }
            try await batch.commit()
        }
        let householdSnapshot = try await household(householdID).getDocument()
        if let code = FirestoreFields.household(householdSnapshot)?.inviteCode {
            try await inviteCode(code).delete()
        }
        // The family must go before the membership: the rules check you're an admin while deleting it.
        try await household(householdID).delete()
        try await members(householdID).document(lastMemberID).delete()
        try await userDocument(lastMemberID).delete()
    }
}
