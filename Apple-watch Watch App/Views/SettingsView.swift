import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var detectManager: ThrowDetectionManager
    @State private var sensitivity: Double = 0.6

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Sensitivity")
                            .font(.caption)
                        Spacer()
                        Text("\(Int(sensitivity * 100))%")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Slider(value: $sensitivity, in: 0.3...0.9, step: 0.05)
                        .tint(.blue)

                    HStack {
                        Text("Low")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("High")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("Detection")
            } footer: {
                Text("Higher sensitivity may detect more throws but with lower confidence")
                    .font(.caption2)
            }

            Section("About") {
                HStack {
                    Text("Version")
                        .font(.caption)
                    Spacer()
                    Text("1.0.0")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                HStack {
                    Text("Sampling Rate")
                        .font(.caption)
                    Spacer()
                    Text("100 Hz")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Calibration") {
                Button {
                    detectManager.startCalibration()
                } label: {
                    HStack {
                        Image(systemName: "target")
                        Text("Calibrate")
                            .font(.caption)
                    }
                }
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            sensitivity = detectManager.detectionSensitivity
        }
        .onChange(of: sensitivity) { oldValue, newValue in
            detectManager.updateSensitivity(newValue)
        }
    }
}

#Preview {
    NavigationStack {
        SettingsView()
            .environmentObject(ThrowDetectionManager())
    }
}
