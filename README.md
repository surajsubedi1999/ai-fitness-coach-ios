# FitnessDaily SwiftUI

This is the SwiftUI migration starter for the existing Android `FitnessDaily_G2` app.

Open this project in Xcode:

```text
FitnessDailySwiftUI.xcodeproj
```

## Current Scope

- SwiftUI tab-based app shell
- Dashboard
- Workouts list and add-workout flow
- Nutrition list and add-meal flow
- Progress and goals flow
- Settings screen
- Shared in-memory `FitnessStore`

## Next Migration Steps

1. Accept the Xcode license if this Mac asks for it.
2. Run the app on an iPhone simulator.
3. Replace `SampleData` with local persistence.
4. Add HealthKit service.
5. Add Django API client once the backend starts.

## Verification Done

- Created an iOS app target in `FitnessDailySwiftUI.xcodeproj`.
- Added all SwiftUI files to the target sources phase.
- Validated `project.pbxproj` syntax with `plutil`.

Command-line Swift/Xcode builds are blocked on this Mac until the Xcode license is accepted.
