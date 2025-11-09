import Foundation
import CoreMotion
import Combine

/// Manages motion sensor data collection from Apple Watch
/// Provides high-frequency motion updates for throw detection and classification
@MainActor
class MotionManager: ObservableObject {
    // MARK: - Published Properties

    @Published var isTracking: Bool = false
    @Published var currentMotionSample: MotionDataSample?
    @Published var recentSamples: [MotionDataSample] = []
    @Published var errorMessage: String?

    // MARK: - Private Properties

    private let motionManager = CMMotionManager()
    private let operationQueue = OperationQueue()
    private var sampleBuffer: [MotionDataSample] = []

    // Configuration
    private let updateFrequency: Double = 100.0  // Hz (100 samples per second for precise detection)
    private let maxBufferSize: Int = 500  // Keep last 5 seconds of data (100Hz * 5s)
    private let windowSize: TimeInterval = 3.0  // 3-second sliding window for analysis

    // Low-pass filter state (for noise reduction)
    private var filteredAcceleration: (x: Double, y: Double, z: Double) = (0, 0, 0)
    private let filterFactor: Double = 0.1  // Lower = more smoothing

    // MARK: - Initialization

    init() {
        operationQueue.maxConcurrentOperationCount = 1
        operationQueue.qualityOfService = .userInitiated
        configureMotionManager()
    }

    // MARK: - Configuration

    private func configureMotionManager() {
        // Set update interval based on desired frequency
        let updateInterval = 1.0 / updateFrequency
        motionManager.deviceMotionUpdateInterval = updateInterval
        motionManager.accelerometerUpdateInterval = updateInterval
        motionManager.gyroUpdateInterval = updateInterval

        // Enable reference frame for better accuracy
        // Using .xArbitraryCorrectedZVertical provides a stable vertical reference
    }

    // MARK: - Public Methods

    /// Start collecting motion data from sensors
    func startTracking() throws {
        guard !isTracking else { return }

        // Check availability
        guard motionManager.isDeviceMotionAvailable else {
            let error = MotionError.deviceMotionUnavailable
            errorMessage = error.localizedDescription
            throw error
        }

        // Clear previous data
        sampleBuffer.removeAll()
        recentSamples.removeAll()
        filteredAcceleration = (0, 0, 0)
        errorMessage = nil

        // Start device motion updates with reference frame
        motionManager.startDeviceMotionUpdates(using: .xArbitraryCorrectedZVertical,
                                               to: operationQueue) { [weak self] motion, error in
            guard let self = self else { return }

            if let error = error {
                Task { @MainActor in
                    self.errorMessage = "Motion update error: \(error.localizedDescription)"
                    self.stopTracking()
                }
                return
            }

            guard let motion = motion else { return }

            Task { @MainActor in
                self.processMotionUpdate(motion)
            }
        }

        isTracking = true
    }

    /// Stop collecting motion data
    func stopTracking() {
        guard isTracking else { return }

        motionManager.stopDeviceMotionUpdates()
        isTracking = false
    }

    /// Get samples within a specific time window
    func getSamplesInWindow(duration: TimeInterval) -> [MotionDataSample] {
        let cutoffTime = Date().addingTimeInterval(-duration)
        return sampleBuffer.filter { $0.timestamp >= cutoffTime }
    }

    /// Clear all buffered samples
    func clearBuffer() {
        sampleBuffer.removeAll()
        recentSamples.removeAll()
    }

    // MARK: - Private Methods

    private func processMotionUpdate(_ motion: CMDeviceMotion) {
        // Apply low-pass filter to acceleration for noise reduction
        let rawAccel = motion.userAcceleration
        filteredAcceleration.x = filterFactor * rawAccel.x + (1 - filterFactor) * filteredAcceleration.x
        filteredAcceleration.y = filterFactor * rawAccel.y + (1 - filterFactor) * filteredAcceleration.y
        filteredAcceleration.z = filterFactor * rawAccel.z + (1 - filterFactor) * filteredAcceleration.z

        // Create motion sample
        let sample = MotionDataSample(motion: motion)

        // Add to buffer
        sampleBuffer.append(sample)

        // Maintain buffer size (circular buffer behavior)
        if sampleBuffer.count > maxBufferSize {
            sampleBuffer.removeFirst(sampleBuffer.count - maxBufferSize)
        }

        // Update published properties
        currentMotionSample = sample
        recentSamples = getSamplesInWindow(duration: windowSize)
    }

    // MARK: - Analysis Methods

    /// Detect if current motion pattern indicates a throw
    /// Returns confidence score (0.0 to 1.0) and suggested handedness
    func analyzeCurrentMotion() -> (isThrow: Bool, confidence: Double, handedness: Handedness) {
        guard recentSamples.count >= Int(updateFrequency * 1.0) else {
            // Need at least 1 second of data
            return (false, 0.0, .unknown)
        }

        // Extract features from recent samples
        guard let features = MotionFeatures.extract(from: recentSamples) else {
            return (false, 0.0, .unknown)
        }

        // Simple heuristic-based detection (will be replaced/augmented with CoreML)
        // A throw typically has:
        // 1. High peak acceleration (> 2g = 19.6 m/s²)
        // 2. High peak rotation (> 5 rad/s)
        // 3. Short duration (0.5-2.0 seconds)

        let hasHighAcceleration = features.maxAccelerationMagnitude > 19.6
        let hasHighRotation = features.maxRotationMagnitude > 5.0
        let hasReasonableDuration = features.duration >= 0.5 && features.duration <= 2.0

        // Calculate confidence based on features
        var confidence = 0.0

        if hasHighAcceleration {
            confidence += 0.4 * min(features.maxAccelerationMagnitude / 40.0, 1.0)  // Cap at 40 m/s²
        }

        if hasHighRotation {
            confidence += 0.4 * min(features.maxRotationMagnitude / 15.0, 1.0)  // Cap at 15 rad/s
        }

        if hasReasonableDuration {
            confidence += 0.2
        }

        let isThrow = confidence > 0.6  // Threshold for throw detection

        // Determine handedness based on rotation direction
        // Right-hand throw typically rotates counter-clockwise (negative Y rotation)
        // Left-hand throw typically rotates clockwise (positive Y rotation)
        // This is a simplified heuristic and will be refined with ML model
        let handedness: Handedness
        if abs(features.rotationDirectionality) > 2.0 {  // Significant rotation
            handedness = features.rotationDirectionality < 0 ? .right : .left
        } else {
            handedness = .unknown
        }

        return (isThrow, confidence, handedness)
    }

    /// Get filtered (smoothed) acceleration data
    func getFilteredAcceleration() -> (x: Double, y: Double, z: Double) {
        return filteredAcceleration
    }

    /// Get peak values from current buffer
    func getPeakValues() -> (acceleration: Double, rotation: Double) {
        let peakAccel = sampleBuffer.map { $0.accelerationMagnitude }.max() ?? 0.0
        let peakRot = sampleBuffer.map { $0.rotationMagnitude }.max() ?? 0.0
        return (peakAccel, peakRot)
    }
}

// MARK: - Error Types

enum MotionError: LocalizedError {
    case deviceMotionUnavailable
    case trackingAlreadyActive
    case insufficientData

    var errorDescription: String? {
        switch self {
        case .deviceMotionUnavailable:
            return "Device motion sensors are not available on this device."
        case .trackingAlreadyActive:
            return "Motion tracking is already active."
        case .insufficientData:
            return "Insufficient motion data for analysis."
        }
    }
}
