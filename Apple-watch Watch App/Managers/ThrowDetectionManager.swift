import Foundation
import Combine
import WatchKit

/// Manages throw detection logic by combining motion data with ML-based classification
/// Coordinates between MotionManager, ML inference, and result notification
@MainActor
class ThrowDetectionManager: ObservableObject {
    // MARK: - Published Properties

    @Published var isDetecting: Bool = false
    @Published var currentSession: ThrowingSession
    @Published var latestThrow: ThrowingMotion?
    @Published var throwCount: Int = 0
    @Published var detectionSensitivity: Double = 0.6  // Confidence threshold (0.0 to 1.0)

    // MARK: - Private Properties

    private let motionManager: MotionManager
    private let workoutManager: WorkoutManager
    private let connectivityManager = WatchConnectivityManager.shared

    private var cancellables = Set<AnyCancellable>()
    private var detectionTimer: Timer?
    private let detectionInterval: TimeInterval = 0.2  // Check for throws 5 times per second

    // Throw detection state
    private var isInThrowMotion: Bool = false
    private var throwStartTime: Date?
    private var throwSamples: [MotionDataSample] = []

    // Cooldown to prevent duplicate detection
    private var lastThrowTime: Date?
    private let cooldownPeriod: TimeInterval = 1.0  // 1 second between throws

    // MARK: - Initialization

    init(motionManager: MotionManager = MotionManager(),
         workoutManager: WorkoutManager = WorkoutManager()) {
        self.motionManager = motionManager
        self.workoutManager = workoutManager
        self.currentSession = ThrowingSession()
    }

    // MARK: - Public Methods

    /// Start detecting throwing motions
    func startDetection() async throws {
        guard !isDetecting else { return }

        // Start motion tracking
        try motionManager.startTracking()

        // Start workout session for background execution
        try await workoutManager.startWorkout()

        // Start detection loop
        startDetectionLoop()

        // Reset session
        currentSession = ThrowingSession()
        throwCount = 0
        isDetecting = true

        print("🎯 Throw detection started")
    }

    /// Stop detecting throwing motions
    func stopDetection() async throws {
        guard isDetecting else { return }

        // Stop detection loop
        stopDetectionLoop()

        // Stop motion tracking
        motionManager.stopTracking()

        // End workout session
        try await workoutManager.endWorkout()

        // Send session to iPhone
        connectivityManager.sendSession(currentSession)

        isDetecting = false
        print("🛑 Throw detection stopped - Total throws: \(throwCount)")
    }

    /// Pause detection temporarily
    func pauseDetection() {
        guard isDetecting else { return }
        stopDetectionLoop()
        workoutManager.pauseWorkout()
    }

    /// Resume detection after pause
    func resumeDetection() {
        guard isDetecting else { return }
        startDetectionLoop()
        workoutManager.resumeWorkout()
    }

    /// Update detection sensitivity threshold
    func updateSensitivity(_ sensitivity: Double) {
        detectionSensitivity = max(0.0, min(1.0, sensitivity))
    }

    // MARK: - Private Methods

    private func startDetectionLoop() {
        detectionTimer = Timer.scheduledTimer(withTimeInterval: detectionInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.checkForThrow()
            }
        }
    }

    private func stopDetectionLoop() {
        detectionTimer?.invalidate()
        detectionTimer = nil
    }

    private func checkForThrow() async {
        // Check cooldown period
        if let lastThrow = lastThrowTime,
           Date().timeIntervalSince(lastThrow) < cooldownPeriod {
            return
        }

        // Get current motion analysis
        let analysis = motionManager.analyzeCurrentMotion()

        // Check if we're currently in a throw motion
        if !isInThrowMotion {
            // Look for start of throw (high acceleration or rotation)
            if analysis.isThrow && analysis.confidence >= detectionSensitivity {
                // Start of throw detected
                isInThrowMotion = true
                throwStartTime = Date()
                throwSamples = motionManager.recentSamples
                print("🚀 Throw motion started - Confidence: \(analysis.confidence)")
            }
        } else {
            // We're in a throw motion - check if it's completed
            let currentTime = Date()
            guard let startTime = throwStartTime else { return }

            let throwDuration = currentTime.timeIntervalSince(startTime)

            // Throw is complete if:
            // 1. Duration is at least 0.3 seconds (minimum throw time)
            // 2. Either motion has decreased significantly OR max duration reached
            let motionHasDecreased = analysis.confidence < detectionSensitivity * 0.5
            let maxDurationReached = throwDuration > 2.0  // Max throw duration

            if (throwDuration > 0.3 && motionHasDecreased) || maxDurationReached {
                // Throw motion completed
                await finalizeThrow(
                    startTime: startTime,
                    endTime: currentTime,
                    samples: throwSamples,
                    analysis: analysis
                )

                // Reset throw detection state
                isInThrowMotion = false
                throwStartTime = nil
                throwSamples = []
                lastThrowTime = currentTime
            } else {
                // Continue collecting samples
                throwSamples = motionManager.recentSamples
            }
        }
    }

    private func finalizeThrow(startTime: Date,
                              endTime: Date,
                              samples: [MotionDataSample],
                              analysis: (isThrow: Bool, confidence: Double, handedness: Handedness)) async {
        // Extract motion features
        guard let features = MotionFeatures.extract(from: samples) else {
            print("⚠️ Failed to extract features")
            return
        }

        // Create throw motion object
        let throwMotion = ThrowingMotion(
            timestamp: startTime,
            handedness: analysis.handedness,
            confidence: analysis.confidence,
            peakAcceleration: features.maxAccelerationMagnitude,
            peakRotation: features.maxRotationMagnitude,
            duration: endTime.timeIntervalSince(startTime),
            samples: samples
        )

        // Add to session
        currentSession.addThrow(throwMotion)
        latestThrow = throwMotion
        throwCount += 1

        // Provide haptic feedback
        provideHapticFeedback(for: throwMotion)

        // Send to iPhone
        connectivityManager.sendThrow(throwMotion)

        print("✅ Throw detected: \(throwMotion.handedness.displayName) hand - Confidence: \(String(format: "%.0f%%", throwMotion.confidence * 100))")
        print("   Peak Acceleration: \(String(format: "%.1f", throwMotion.peakAcceleration)) m/s²")
        print("   Peak Rotation: \(String(format: "%.1f", throwMotion.peakRotation)) rad/s")
    }

    private func provideHapticFeedback(for throwMotion: ThrowingMotion) {
        // Provide different feedback based on confidence
        if throwMotion.confidence >= 0.9 {
            // High confidence - strong feedback
            WKInterfaceDevice.current().play(.success)
        } else if throwMotion.confidence >= detectionSensitivity {
            // Medium confidence - light feedback
            WKInterfaceDevice.current().play(.click)
        }
    }

    // MARK: - Calibration

    /// Calibrate detection for specific user
    /// Collects baseline motion data to improve accuracy
    func startCalibration() {
        print("🎯 Calibration started - Perform 5 throws with each hand")
        // TODO: Implement calibration logic
        // This would collect throws and adjust detection parameters
    }

    /// Get session statistics
    func getSessionStats() -> (total: Int, left: Int, right: Int, avgConfidence: Double) {
        return (
            total: currentSession.totalThrows,
            left: currentSession.leftHandThrows,
            right: currentSession.rightHandThrows,
            avgConfidence: currentSession.averageConfidence
        )
    }
}
