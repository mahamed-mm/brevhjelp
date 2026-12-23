import AVFoundation

enum CameraStatus: Sendable {
  case notDetermined, granted, denied
}

/// Whether the app may use the camera.
protocol CameraPermission: Sendable {
  var status: CameraStatus { get }
  /// Shows the system's question, which it does only once. True when the user allows it.
  func request() async -> Bool
}

struct SystemCameraPermission: CameraPermission {
  var status: CameraStatus {
    switch AVCaptureDevice.authorizationStatus(for: .video) {
    case .authorized: .granted
    case .notDetermined: .notDetermined
    // Also `.restricted`, where only someone else can allow it.
    default: .denied
    }
  }

  func request() async -> Bool { await AVCaptureDevice.requestAccess(for: .video) }
}
