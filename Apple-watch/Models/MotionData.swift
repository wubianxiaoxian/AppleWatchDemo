import Foundation
import CoreMotion

/// Represents a single motion data sample from the Apple Watch sensors
/// This model captures acceleration, rotation, and device attitude at a specific point in time
struct MotionDataSample: Codable, Identifiable {
    let id: UUID
    let timestamp: Date

    // Accelerometer data (m/s²)
    let accelerationX: Double
    let accelerationY: Double
    let accelerationZ: Double

    // Gyroscope data (rad/s)
    let rotationX: Double
    let rotationY: Double
    let rotationZ: Double

    // Device attitude (quaternion for precise orientation)
    let attitudeRoll: Double
    let attitudePitch: Double
    let attitudeYaw: Double

    // Computed magnitude for quick analysis
    var accelerationMagnitude: Double {
        sqrt(accelerationX * accelerationX +
             accelerationY * accelerationY +
             accelerationZ * accelerationZ)
    }

    var rotationMagnitude: Double {
        sqrt(rotationX * rotationX +
             rotationY * rotationY +
             rotationZ * rotationZ)
    }

    init(id: UUID = UUID(), timestamp: Date = Date(), motion: CMDeviceMotion) {
        self.id = id
        self.timestamp = timestamp

        // User acceleration (gravity removed for better motion detection)
        self.accelerationX = motion.userAcceleration.x
        self.accelerationY = motion.userAcceleration.y
        self.accelerationZ = motion.userAcceleration.z

        // Rotation rate
        self.rotationX = motion.rotationRate.x
        self.rotationY = motion.rotationRate.y
        self.rotationZ = motion.rotationRate.z

        // Attitude
        self.attitudeRoll = motion.attitude.roll
        self.attitudePitch = motion.attitude.pitch
        self.attitudeYaw = motion.attitude.yaw
    }

    /// Manual initializer for testing or custom data
    init(id: UUID = UUID(),
         timestamp: Date = Date(),
         accelerationX: Double, accelerationY: Double, accelerationZ: Double,
         rotationX: Double, rotationY: Double, rotationZ: Double,
         attitudeRoll: Double, attitudePitch: Double, attitudeYaw: Double) {
        self.id = id
        self.timestamp = timestamp
        self.accelerationX = accelerationX
        self.accelerationY = accelerationY
        self.accelerationZ = accelerationZ
        self.rotationX = rotationX
        self.rotationY = rotationY
        self.rotationZ = rotationZ
        self.attitudeRoll = attitudeRoll
        self.attitudePitch = attitudePitch
        self.attitudeYaw = attitudeYaw
    }
}

/// Represents detected throwing motion with classification
struct ThrowingMotion: Codable, Identifiable {
    let id: UUID
    let timestamp: Date
    let handedness: Handedness
    let confidence: Double  // 0.0 to 1.0
    let peakAcceleration: Double  // Maximum acceleration during throw (m/s²)
    let peakRotation: Double  // Maximum rotation during throw (rad/s)
    let duration: TimeInterval  // Duration of the throw motion
    let samples: [MotionDataSample]  // Raw motion samples for this throw

    init(id: UUID = UUID(),
         timestamp: Date = Date(),
         handedness: Handedness,
         confidence: Double,
         peakAcceleration: Double,
         peakRotation: Double,
         duration: TimeInterval,
         samples: [MotionDataSample]) {
        self.id = id
        self.timestamp = timestamp
        self.handedness = handedness
        self.confidence = confidence
        self.peakAcceleration = peakAcceleration
        self.peakRotation = peakRotation
        self.duration = duration
        self.samples = samples
    }
}

/// Represents which hand is being used for throwing
enum Handedness: String, Codable, CaseIterable {
    case left = "Left"
    case right = "Right"
    case unknown = "Unknown"

    var displayName: String {
        rawValue
    }

    var emoji: String {
        switch self {
        case .left: return "👈"
        case .right: return "👉"
        case .unknown: return "❓"
        }
    }
}

/// Statistics for a throwing session
struct ThrowingSession: Codable, Identifiable {
    let id: UUID
    let startTime: Date
    var endTime: Date
    var throwsList: [ThrowingMotion]

    // Computed statistics
    var duration: TimeInterval {
        endTime.timeIntervalSince(startTime)
    }

    var totalThrows: Int {
        throwsList.count
    }

    var leftHandThrows: Int {
        throwsList.filter { $0.handedness == .left }.count
    }

    var rightHandThrows: Int {
        throwsList.filter { $0.handedness == .right }.count
    }

    var averageConfidence: Double {
        guard !throwsList.isEmpty else { return 0.0 }
        return throwsList.map { $0.confidence }.reduce(0, +) / Double(throwsList.count)
    }

    var averagePeakAcceleration: Double {
        guard !throwsList.isEmpty else { return 0.0 }
        return throwsList.map { $0.peakAcceleration }.reduce(0, +) / Double(throwsList.count)
    }

    var maxPeakAcceleration: Double {
        throwsList.map { $0.peakAcceleration }.max() ?? 0.0
    }

    init(id: UUID = UUID(), startTime: Date = Date()) {
        self.id = id
        self.startTime = startTime
        self.endTime = startTime
        self.throwsList = []
    }

    mutating func addThrow(_ throwMotion: ThrowingMotion) {
        throwsList.append(throwMotion)
        endTime = Date()
    }
}

/// Motion features extracted from time-series data for ML model input
struct MotionFeatures: Codable {
    // Acceleration features
    let meanAccelerationMagnitude: Double
    let maxAccelerationMagnitude: Double
    let stdDevAcceleration: Double

    // Rotation features
    let meanRotationMagnitude: Double
    let maxRotationMagnitude: Double
    let stdDevRotation: Double

    // Temporal features
    let duration: TimeInterval
    let sampleCount: Int

    // Direction features (for left/right hand detection)
    let dominantRotationAxis: RotationAxis
    let rotationDirectionality: Double  // Positive for clockwise, negative for counter-clockwise

    enum RotationAxis: String, Codable {
        case x, y, z
    }

    /// Extract features from a window of motion samples
    static func extract(from samples: [MotionDataSample]) -> MotionFeatures? {
        guard !samples.isEmpty,
              let first = samples.first,
              let last = samples.last else {
            return nil
        }

        let duration = last.timestamp.timeIntervalSince(first.timestamp)

        // Calculate acceleration statistics
        let accelerationMagnitudes = samples.map { $0.accelerationMagnitude }
        let meanAccelMag = accelerationMagnitudes.reduce(0, +) / Double(accelerationMagnitudes.count)
        let maxAccelMag = accelerationMagnitudes.max() ?? 0.0
        let stdDevAccel = sqrt(accelerationMagnitudes.map { pow($0 - meanAccelMag, 2) }.reduce(0, +) / Double(accelerationMagnitudes.count))

        // Calculate rotation statistics
        let rotationMagnitudes = samples.map { $0.rotationMagnitude }
        let meanRotMag = rotationMagnitudes.reduce(0, +) / Double(rotationMagnitudes.count)
        let maxRotMag = rotationMagnitudes.max() ?? 0.0
        let stdDevRot = sqrt(rotationMagnitudes.map { pow($0 - meanRotMag, 2) }.reduce(0, +) / Double(rotationMagnitudes.count))

        // Determine dominant rotation axis and directionality
        let avgRotX = samples.map { $0.rotationX }.reduce(0, +) / Double(samples.count)
        let avgRotY = samples.map { $0.rotationY }.reduce(0, +) / Double(samples.count)
        let avgRotZ = samples.map { $0.rotationZ }.reduce(0, +) / Double(samples.count)

        let dominantAxis: RotationAxis
        let absRotations = [abs(avgRotX), abs(avgRotY), abs(avgRotZ)]
        if absRotations[0] >= absRotations[1] && absRotations[0] >= absRotations[2] {
            dominantAxis = .x
        } else if absRotations[1] >= absRotations[2] {
            dominantAxis = .y
        } else {
            dominantAxis = .z
        }

        // Directionality: average of primary rotation direction
        let directionality = [avgRotX, avgRotY, avgRotZ].max(by: { abs($0) < abs($1) }) ?? 0.0

        return MotionFeatures(
            meanAccelerationMagnitude: meanAccelMag,
            maxAccelerationMagnitude: maxAccelMag,
            stdDevAcceleration: stdDevAccel,
            meanRotationMagnitude: meanRotMag,
            maxRotationMagnitude: maxRotMag,
            stdDevRotation: stdDevRot,
            duration: duration,
            sampleCount: samples.count,
            dominantRotationAxis: dominantAxis,
            rotationDirectionality: directionality
        )
    }
}
