import Foundation

/// Errors the app shows to people. Messages are written for family members, not developers.
enum FamKeyError: LocalizedError, Equatable, Sendable {
    case carAlreadyInUse(by: String)
    case alreadyUsingCar
    case carInService
    case carNotInUse
    case carInUseCannotDelete
    case notYourTrip
    case keyNotHeldByYou
    case keyAlreadyThere
    case reservationOverlaps
    case invalidReservationRange
    case householdNotFound
    case notAdmin
    case notFound
    case offline
    case noAccess
    case phoneNumberInUse
    case googleAccountInUse
    case googleAccountMismatch
    case wrongEmailOrPassword
    case emailInUse
    case invalidEmail
    case weakPassword
    case signInFailed
    case signInUnavailable
    case invalidPhoneNumber
    case wrongCode
    case codeExpired
    case tooManyAttempts
    case smsNotEnabled
    /// Something is missing in the Firebase console. The text says what, for whoever set up FamKey.
    case firebaseSetupIncomplete(String)
    case returnCarBeforeDeleting
    case handOffKeysBeforeDeleting

    var errorDescription: String? {
        switch self {
        case .carAlreadyInUse(let name):
            return "\(name) just took this vehicle."
        case .alreadyUsingCar:
            return "You're already using this vehicle."
        case .carInService:
            return "This vehicle is in service right now."
        case .carNotInUse:
            return "This vehicle isn't in use, so there's nothing to return."
        case .carInUseCannotDelete:
            return "Someone is using this vehicle. Remove it after it's returned."
        case .notYourTrip:
            return "Someone else is using this vehicle. Only they or an admin can return it."
        case .keyNotHeldByYou:
            return "Only the person holding this key (or an admin) can hand it off."
        case .keyAlreadyThere:
            return "The key is already there."
        case .reservationOverlaps:
            return "This vehicle is already reserved for part of that time."
        case .invalidReservationRange:
            return "The reservation must end after it starts."
        case .householdNotFound:
            return "No family found with that invite code. Check the code and try again."
        case .notAdmin:
            return "Only admins can do this."
        case .notFound:
            return "This item no longer exists."
        case .offline:
            return "You're offline. Connect to the internet and try again."
        case .noAccess:
            return "You don't have access to this family anymore."
        case .phoneNumberInUse:
            return "This phone number is already used by another FamKey account. To switch to it, leave this family first, then sign in again."
        case .googleAccountInUse:
            return "This Google account is already used by another FamKey account. To switch to it, log out first, then sign in with it."
        case .wrongEmailOrPassword:
            return "That email and password don't match. Check them, or tap Forgot password."
        case .emailInUse:
            return "This email already has a FamKey account. Tap Sign in instead."
        case .invalidEmail:
            return "That email doesn't look right. Check it and try again."
        case .weakPassword:
            return "Choose a longer password: at least 6 characters."
        case .googleAccountMismatch:
            return "Pick the same Google account you signed in with."
        case .signInFailed:
            return "Sign-in didn't finish. Please try again."
        case .signInUnavailable:
            return "Signing in needs the online family setup."
        case .invalidPhoneNumber:
            return "That phone number doesn't look right. Check the country code and number."
        case .wrongCode:
            return "That code isn't right. Check the SMS and try again."
        case .codeExpired:
            return "That code has expired. Tap Resend code to get a new one."
        case .tooManyAttempts:
            return "Too many tries from this phone. Wait a while, then try again."
        case .firebaseSetupIncomplete(let what):
            return "FamKey's online setup isn't finished: \(what). Whoever set up FamKey needs to finish the Firebase setup."
        case .smsNotEnabled:
            return "Phone sign-in isn't switched on for this app yet. Ask the family admin to check the Firebase setup."
        case .returnCarBeforeDeleting:
            return "You're still using a vehicle. Return it before deleting your account."
        case .handOffKeysBeforeDeleting:
            return "You're still holding a key. Leave it on a hook or hand it to someone before deleting your account."
        }
    }
}
