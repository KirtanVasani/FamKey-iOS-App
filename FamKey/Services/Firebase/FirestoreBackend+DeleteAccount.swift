import FirebaseAuth
import FirebaseFirestore
import Foundation

extension FirestoreBackend {
    func deleteAccount(member: Member, apple: AppleCredential?) async throws {
        guard let user = auth.currentUser, user.uid == member.id else { throw FamKeyError.noAccess }
        let householdID = member.householdId
        let isAppleAccount = user.providerData.contains { $0.providerID == "apple.com" }

        do {
            // Firebase only deletes an account that signed in recently. Signing in with Apple again
            // right now proves it's really this person and satisfies that check.
            if isAppleAccount {
                guard let apple, apple.authorizationCode != nil else { throw FamKeyError.appleSignInFailed }
                let credential = OAuthProvider.appleCredential(withIDToken: apple.idToken, rawNonce: apple.rawNonce, fullName: nil)
                _ = try await user.reauthenticate(with: credential)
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

            // Apple requires apps to cancel their access to the Apple ID when an account is deleted.
            if isAppleAccount, let code = apple?.authorizationCode {
                try await auth.revokeToken(withAuthorizationCode: code)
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
