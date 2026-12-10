# CLAUDE.md

## Project

A free iPhone app for a family to share cars. It replaces the phone calls of "where is the key?" and "is this car free?" with one shared screen.

- App name: FamKey. 
- Platform: iOS only (iPhone). The whole family uses iPhone. Android may come much later (Flutter, React Native or native), so keep logic separable from UI where it is cheap.
- Price: free. No payments, subscriptions or ads.
- Users: first the owner's own family (5 people, 5 to 6 cars). Later a public App Store release for any family.

## The problem

The family owns 5 to 6 cars. Each car has its own key plus duplicates, kept on the 7th floor (the owner lives there) or the 10th floor (an uncle lives there). Today people phone each other to ask who has a car and where its key is.

The app must answer at a glance:
1. Is each car available, in use (and by whom), or reserved?
2. Where is each key right now: a fixed place (7th floor hook, 10th floor hook) or a person?

## Developer context (important for how you help)

- The owner is an iOS developer who knows Swift and UIKit.
- Backend, databases and system design are new to them. Their only backend experience is calling an API and showing the response.
- When you introduce a backend concept (security rules, transactions, listeners, indexes), explain it in one or two plain sentences and why it is needed here. Do not assume the jargon is known.
- Prefer the simplest approach that works over the clever one. Say so when a choice adds complexity.

## Tech stack

- Language: Swift.
- UI: SwiftUI preferred for new screens (faster for list and badge UIs). UIKit is acceptable where the owner prefers it. Do not mix both in one screen without a reason.
- Minimum iOS version: 17, unless the owner says otherwise.
- Architecture: MVVM. Views contain no business logic. ViewModels talk to a service layer. Services are protocols so they can be faked in previews and tests.
- Backend (pending final choice): Firebase (Auth, Firestore, Cloud Messaging) is the default plan. CloudKit is the alternative if the app will stay Apple-only. Until decided, hide all backend calls behind protocols such as `CarRepository`, `KeyRepository`, `TripRepository` and `ReservationRepository`, so the choice can change without touching the views.
- Sign-in: Sign in with Apple.
- Push notifications: APNs through the chosen backend.
- Dependencies: Swift Package Manager only. Keep the list short and ask before adding one.

## Data model

All data belongs to a household so that many families can use the app later.

- Household: id, name, inviteCode.
- Member: id, householdId, displayName, role (admin or member).
- Car: id, householdId, name, plate, photo (optional), status (available, inUse, reserved, inService).
- Key: id, carId, label, holder. The holder is either a fixed place (for example "7th floor hook", "10th floor hook") or a member.
- Trip: id, carId, memberId, startedAt, endedAt (nil while active), keyReturnedTo.
- Reservation: id, carId, memberId, startAt, endAt, note.

Treat this as a starting point and tell the owner before changing it.

## Features

### Version 1 (core)
- Home list of cars with a status badge and key location.
- Take car: one tap, marks the car in use and the key as held by me.
- Return car: asks "Where did you leave the key?" with large preset buttons, then marks the car available.
- Hand off key to another member.
- Real-time updates, so every phone shows changes quickly.
- Push notification to the household when a car is taken or returned.
- Join a household by invite code.

### Version 1.1 (reservations)
- Reserve a car for a future time range.
- Prevent double booking (see Rules).
- Reminder shortly before a reservation starts.
- Show a "reserved from 9:00" warning on the home list.

### Later
- Nudge when a car has been in use for a long time ("Still using this?").
- Home-screen widget showing available cars.
- Trip history, fuel and mileage log, service and insurance reminders.
- Multiple households and a public App Store release.

## Rules and behaviour

- Every common action must take 1 or 2 taps. Avoid typing; use presets and pickers.
- Two people may tap "Take car" at the same moment. Use a transaction or equivalent so only one succeeds, and show the other person a clear message.
- Reservations for the same car must never overlap. Check and write atomically.
- Support offline use: show the last known state and queue writes. Mark stale data clearly.
- Admins add, edit and remove cars and keys. Members can take, return, hand off and reserve.
- Store all dates in UTC and display them in the user's time zone.
- Never hard-code secrets or API keys. Keep config files out of version control.

## App Store readiness

- Privacy policy and a privacy "nutrition label" that match what the app collects.
- In-app account deletion (required by Apple).
- Sign in with Apple is required if any other social login is added.
- Paid Apple Developer account is needed to publish and to use push notifications.

## Code style

- Follow the Swift API Design Guidelines.
- Small files, one main type per file.
- Use async/await, not completion handlers, for new code.
- No force unwraps (`!`) outside previews and tests.
- Add SwiftUI previews for every screen, including empty, loading and error states.
- Write unit tests for ViewModels and for the double-booking and key-handoff logic.

## Working with the owner

- Build in small steps and keep the app runnable after each step.
- Before large changes (new dependency, data model change, backend switch), explain the options briefly and ask.
- After finishing a step, say what changed and what to try on the simulator or phone.
- If a requirement is unclear, ask one short question rather than guessing.

## Open decisions

- App name.
- Firebase or CloudKit.
- SwiftUI or UIKit for the UI.
- Whether a reservation blocks taking the car early, or only warns.
- Whether all members or only admins can add and remove cars.


For app design, You can use the design skills that have been added. Use the most effective and the best one.
