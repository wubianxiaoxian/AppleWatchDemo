import Foundation
import HealthKit
import Combine

/// Manages HealthKit workout sessions for motion tracking
/// Provides background execution and energy tracking during throwing sessions
@MainActor
class WorkoutManager: NSObject, ObservableObject {
    // MARK: - Published Properties

    @Published var isWorkoutActive: Bool = false
    @Published var workoutState: HKWorkoutSessionState = .notStarted
    @Published var activeEnergy: Double = 0.0  // Calories burned
    @Published var heartRate: Double = 0.0  // BPM
    @Published var duration: TimeInterval = 0.0
    @Published var errorMessage: String?

    // MARK: - Private Properties

    private let healthStore = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var startDate: Date?

    private var cancellables = Set<AnyCancellable>()

    // MARK: - Initialization

    override init() {
        super.init()
    }

    // MARK: - Authorization

    /// Request HealthKit authorization for workout tracking
    func requestAuthorization() async throws {
        // Define the data types we want to read and write
        let typesToShare: Set = [
            HKQuantityType.workoutType()
        ]

        let typesToRead: Set = [
            HKQuantityType.quantityType(forIdentifier: .heartRate)!,
            HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned)!,
            HKObjectType.activitySummaryType()
        ]

        try await healthStore.requestAuthorization(toShare: typesToShare, read: typesToRead)
    }

    // MARK: - Workout Control

    /// Start a new workout session for motion tracking
    func startWorkout() async throws {
        guard !isWorkoutActive else {
            throw WorkoutError.workoutAlreadyActive
        }

        // Request authorization if needed
        try await requestAuthorization()

        // Configure workout session
        // Using .functionalStrengthTraining as it's appropriate for throwing exercises
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .functionalStrengthTraining
        configuration.locationType = .indoor  // Can be changed based on usage

        // Create workout session
        do {
            session = try HKWorkoutSession(healthStore: healthStore, configuration: configuration)
            builder = session?.associatedWorkoutBuilder()
        } catch {
            throw WorkoutError.sessionCreationFailed(error)
        }

        // Set session delegate
        session?.delegate = self
        builder?.delegate = self

        // Set data source
        builder?.dataSource = HKLiveWorkoutDataSource(
            healthStore: healthStore,
            workoutConfiguration: configuration
        )

        // Start the workout session
        startDate = Date()
        session?.startActivity(with: startDate)

        // Begin collecting workout data
        try await builder?.beginCollection(at: startDate!)

        isWorkoutActive = true
    }

    /// Pause the current workout session
    func pauseWorkout() {
        guard isWorkoutActive else { return }
        session?.pause()
    }

    /// Resume a paused workout session
    func resumeWorkout() {
        guard isWorkoutActive else { return }
        session?.resume()
    }

    /// End the current workout session and save it to HealthKit
    func endWorkout() async throws {
        guard let session = session, let builder = builder else {
            throw WorkoutError.noActiveSession
        }

        // End the workout session
        session.end()

        // Finish data collection and save workout
        do {
            let workout = try await builder.endCollection(at: Date())
            try await builder.finishWorkout()

            // Clean up
            self.session = nil
            self.builder = nil
            startDate = nil
            isWorkoutActive = false

            // Reset metrics
            activeEnergy = 0.0
            heartRate = 0.0
            duration = 0.0
        } catch {
            throw WorkoutError.saveFailed(error)
        }
    }

    /// Discard the current workout without saving
    func discardWorkout() {
        session?.end()
        builder?.discardWorkout()

        session = nil
        builder = nil
        startDate = nil
        isWorkoutActive = false

        // Reset metrics
        activeEnergy = 0.0
        heartRate = 0.0
        duration = 0.0
    }

    // MARK: - Private Methods

    private func updateMetrics(_ statistics: HKStatistics?) {
        guard let statistics = statistics else { return }

        switch statistics.quantityType {
        case HKQuantityType.quantityType(forIdentifier: .heartRate):
            if let heartRateUnit = HKUnit.count().unitDivided(by: .minute()),
               let quantity = statistics.mostRecentQuantity() {
                heartRate = quantity.doubleValue(for: heartRateUnit)
            }

        case HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned):
            if let energyUnit = HKUnit.kilocalorie(),
               let quantity = statistics.sumQuantity() {
                activeEnergy = quantity.doubleValue(for: energyUnit)
            }

        default:
            break
        }
    }

    private func updateElapsedTime() {
        guard let startDate = startDate else { return }
        duration = Date().timeIntervalSince(startDate)
    }
}

// MARK: - HKWorkoutSessionDelegate

extension WorkoutManager: HKWorkoutSessionDelegate {
    func workoutSession(_ workoutSession: HKWorkoutSession,
                       didChangeTo toState: HKWorkoutSessionState,
                       from fromState: HKWorkoutSessionState,
                       date: Date) {
        Task { @MainActor in
            workoutState = toState

            switch toState {
            case .running:
                isWorkoutActive = true
            case .ended:
                isWorkoutActive = false
            case .paused:
                break
            case .prepared:
                break
            case .stopped:
                isWorkoutActive = false
            case .notStarted:
                break
            @unknown default:
                break
            }
        }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession,
                       didFailWithError error: Error) {
        Task { @MainActor in
            errorMessage = "Workout session error: \(error.localizedDescription)"
            isWorkoutActive = false
        }
    }
}

// MARK: - HKLiveWorkoutBuilderDelegate

extension WorkoutManager: HKLiveWorkoutBuilderDelegate {
    func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder,
                       didCollectDataOf collectedTypes: Set<HKSampleType>) {
        Task { @MainActor in
            for type in collectedTypes {
                if let quantityType = type as? HKQuantityType {
                    let statistics = workoutBuilder.statistics(for: quantityType)
                    updateMetrics(statistics)
                }
            }

            updateElapsedTime()
        }
    }

    func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {
        // Handle workout events if needed
    }
}

// MARK: - Error Types

enum WorkoutError: LocalizedError {
    case workoutAlreadyActive
    case noActiveSession
    case sessionCreationFailed(Error)
    case saveFailed(Error)
    case authorizationDenied

    var errorDescription: String? {
        switch self {
        case .workoutAlreadyActive:
            return "A workout session is already active."
        case .noActiveSession:
            return "No active workout session to end."
        case .sessionCreationFailed(let error):
            return "Failed to create workout session: \(error.localizedDescription)"
        case .saveFailed(let error):
            return "Failed to save workout: \(error.localizedDescription)"
        case .authorizationDenied:
            return "HealthKit authorization was denied."
        }
    }
}
