import Foundation

/// Rules for taking and returning a car. Every backend runs these inside its atomic write.
enum TripRules {
    static func checkCanTake(car: Car, activeTrip: Trip?, member: Member, driverName: String?) throws {
        if let activeTrip {
            if activeTrip.memberId == member.id { throw FamKeyError.alreadyUsingCar }
            throw FamKeyError.carAlreadyInUse(by: driverName ?? "Someone")
        }
        if car.status == .inService { throw FamKeyError.carInService }
    }

    static func checkCanReturn(activeTrip: Trip?, member: Member) throws {
        guard let activeTrip else { throw FamKeyError.carNotInUse }
        guard activeTrip.memberId == member.id || member.isAdmin else { throw FamKeyError.notYourTrip }
    }
}
