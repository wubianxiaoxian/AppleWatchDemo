import SwiftUI

@main
struct AppleWatch_App: App {
    @StateObject private var motionManager = MotionManager()
    @StateObject private var workoutManager = WorkoutManager()
    @StateObject private var detectManager: ThrowDetectionManager

    init() {
        let motion = MotionManager()
        let workout = WorkoutManager()
        _motionManager = StateObject(wrappedValue: motion)
        _workoutManager = StateObject(wrappedValue: workout)
        _detectManager = StateObject(wrappedValue: ThrowDetectionManager(
            motionManager: motion,
            workoutManager: workout
        ))
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(motionManager)
                .environmentObject(workoutManager)
                .environmentObject(detectManager)
        }
    }
}
