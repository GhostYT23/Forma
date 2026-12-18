import AVFoundation
import FormaCore
import SwiftUI
import UIKit
import Vision
import VisionKit

struct ScannerView: View {
  @Environment(\.dismiss) private var dismiss
  var onCode: @MainActor @Sendable (String) -> Void
  @State private var allowed = false
  @State private var checked = false
  @State private var torch = false
  @State private var failure: String?
  var body: some View {
    NavigationStack {
      ZStack {
        Color.black.ignoresSafeArea()
        if allowed {
          if DataScannerViewController.isSupported && DataScannerViewController.isAvailable {
            VisionScanner(onCode: { @MainActor @Sendable code in onCode(code) },
                          onFailure: { failure = $0 })
          } else {
            LegacyScanner(onCode: { @MainActor @Sendable code in onCode(code) },
                          onFailure: { failure = $0 })
          }
          VStack {
            Text("Inquadra il codice EAN o UPC-A").font(.headline).padding().background(
              .ultraThinMaterial, in: Capsule()
            ).padding(.top, 24)
            Spacer()
            RoundedRectangle(cornerRadius: 18).stroke(.white.opacity(0.8), lineWidth: 2).frame(
              height: 150
            ).padding(.horizontal, 35).accessibilityHidden(true)
            Spacer()
            Text(
              "Forma cerca il prodotto sul dispositivo. Quando serve la ricerca online, invia a Open Food Facts soltanto il codice."
            ).font(.caption).multilineTextAlignment(.center).padding().background(
              .ultraThinMaterial
            ).padding(.bottom, 30)
          }.allowsHitTesting(false)
        } else if checked {
          VStack(spacing: 20) {
            Text(
              "Consenti l’accesso alla fotocamera nelle Impostazioni, oppure inserisci il codice manualmente."
            ).multilineTextAlignment(.center)
            Link(
              "Apri Impostazioni", destination: URL(string: UIApplication.openSettingsURLString)!)
            Button("Inserisci manualmente") { dismiss() }
          }.padding().foregroundStyle(.white)
        } else {
          ProgressView().tint(.white)
        }
      }.navigationTitle("Scansiona").navigationBarTitleDisplayMode(.inline).toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Chiudi") { dismiss() } }
        ToolbarItem(placement: .topBarTrailing) {
          Button {
            toggleTorch()
          } label: {
            Image(systemName: torch ? "flashlight.on.fill" : "flashlight.off.fill")
          }.accessibilityLabel("Torcia").disabled(!allowed)
        }
      }.alert(
        "Fotocamera non disponibile",
        isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })
      ) {
        Button("Inserisci manualmente") { dismiss() }
      } message: {
        Text(failure ?? "")
      }
      .task {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        if status == .notDetermined {
          allowed = await AVCaptureDevice.requestAccess(for: .video)
        } else {
          allowed = status == .authorized
        }
        checked = true
      }
      .onDisappear { setTorch(false) }
    }
  }
  func toggleTorch() { setTorch(!torch) }
  func setTorch(_ on: Bool) {
    guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }
    do {
      try device.lockForConfiguration()
      device.torchMode = on ? .on : .off
      device.unlockForConfiguration()
      torch = on
    } catch { failure = error.localizedDescription }
  }
}
struct VisionScanner: UIViewControllerRepresentable {
  var onCode: @MainActor @Sendable (String) -> Void
  var onFailure: @MainActor @Sendable (String) -> Void
  func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }
  func makeUIViewController(context: Context) -> DataScannerViewController {
    let controller = DataScannerViewController(
      recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce])], qualityLevel: .balanced,
      recognizesMultipleItems: false, isHighFrameRateTrackingEnabled: false,
      isPinchToZoomEnabled: true, isGuidanceEnabled: true, isHighlightingEnabled: true)
    controller.delegate = context.coordinator
    do { try controller.startScanning() } catch {
      Task { @MainActor in onFailure(error.localizedDescription) }
    }
    return controller
  }
  func updateUIViewController(_ c: DataScannerViewController, context: Context) {}
  static func dismantleUIViewController(_ c: DataScannerViewController, coordinator: Coordinator) {
    c.stopScanning()
  }
  @MainActor final class Coordinator: NSObject, DataScannerViewControllerDelegate {
    let onCode: (String) -> Void
    var finished = false
    init(onCode: @escaping (String) -> Void) { self.onCode = onCode }
    func dataScanner(
      _ scanner: DataScannerViewController, didAdd addedItems: [RecognizedItem],
      allItems: [RecognizedItem]
    ) {
      guard !finished else { return }
      for case .barcode(let barcode) in addedItems {
        if let payload = barcode.payloadStringValue,
          let code = try? (barcode.observation.symbology == .upce
            ? Barcode.expandedUPCE(payload) : Barcode.canonical(payload)) {
          finished = true
          scanner.stopScanning()
          UIImpactFeedbackGenerator(style: .medium).impactOccurred()
          onCode(code)
          break
        }
      }
    }
  }
}
struct LegacyScanner: UIViewControllerRepresentable {
  var onCode: @MainActor @Sendable (String) -> Void
  var onFailure: @MainActor @Sendable (String) -> Void
  func makeUIViewController(context: Context) -> CameraController {
    CameraController(onCode: onCode, onFailure: onFailure)
  }
  func updateUIViewController(_ c: CameraController, context: Context) {}
  static func dismantleUIViewController(_ c: CameraController, coordinator: ()) { c.stop() }
}
// AVCaptureSession configuration is confined to one serial queue. The preview layer may
// observe the session on the main thread, as required by AVFoundation's preview API.
private final class CameraCapture: NSObject, AVCaptureMetadataOutputObjectsDelegate, @unchecked
  Sendable
{
  let session = AVCaptureSession()
  private let queue = DispatchQueue(label: "Forma.camera")
  private let lock = NSLock()
  private var active = false
  private var delivered = false
  private let onCode: @MainActor @Sendable (String) -> Void
  private let onFailure: @MainActor @Sendable (String) -> Void
  init(
    onCode: @escaping @MainActor @Sendable (String) -> Void,
    onFailure: @escaping @MainActor @Sendable (String) -> Void
  ) {
    self.onCode = onCode
    self.onFailure = onFailure
  }
  func start() {
    lock.lock()
    active = true
    delivered = false
    lock.unlock()
    queue.async { [self] in
      lock.lock()
      let shouldStart = active
      lock.unlock()
      guard shouldStart else { return }
      do {
        guard let device = AVCaptureDevice.default(for: .video) else {
          throw NSError(
            domain: "Forma", code: 1,
            userInfo: [NSLocalizedDescriptionKey: "Nessuna fotocamera disponibile."])
        }
        let input = try AVCaptureDeviceInput(device: device)
        let output = AVCaptureMetadataOutput()
        session.beginConfiguration()
        guard session.canAddInput(input), session.canAddOutput(output) else {
          session.commitConfiguration()
          throw NSError(
            domain: "Forma", code: 2,
            userInfo: [NSLocalizedDescriptionKey: "Impossibile avviare lo scanner."])
        }
        session.addInput(input)
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main)
        let retailTypes: [AVMetadataObject.ObjectType] = [.ean13, .ean8, .upce]
        output.metadataObjectTypes = retailTypes.filter(output.availableMetadataObjectTypes.contains)
        session.commitConfiguration()
        session.startRunning()
      } catch {
        let message = error.localizedDescription
        Task { @MainActor [onFailure] in onFailure(message) }
      }
    }
  }
  func stop() {
    lock.lock()
    active = false
    lock.unlock()
    queue.async { [session] in if session.isRunning { session.stopRunning() } }
  }
  func metadataOutput(
    _ output: AVCaptureMetadataOutput,
    didOutput objects: [AVMetadataObject], from connection: AVCaptureConnection
  ) {
    guard let symbol = objects.first as? AVMetadataMachineReadableCodeObject,
      let payload = symbol.stringValue,
      let code = try? (symbol.type == .upce ? Barcode.expandedUPCE(payload) : Barcode.canonical(payload))
    else {
      return
    }
    lock.lock()
    let emit = active && !delivered
    if emit { delivered = true }
    lock.unlock()
    guard emit else { return }
    stop()
    Task { @MainActor [onCode] in
      UIImpactFeedbackGenerator(style: .medium).impactOccurred()
      onCode(code)
    }
  }
}
final class CameraController: UIViewController {
  private let capture: CameraCapture
  private var preview: AVCaptureVideoPreviewLayer!
  init(
    onCode: @escaping @MainActor @Sendable (String) -> Void,
    onFailure: @escaping @MainActor @Sendable (String) -> Void
  ) {
    capture = CameraCapture(onCode: onCode, onFailure: onFailure)
    super.init(nibName: nil, bundle: nil)
  }
  required init?(coder: NSCoder) { return nil }
  override func viewDidLoad() {
    super.viewDidLoad()
    preview = AVCaptureVideoPreviewLayer(session: capture.session)
    preview.videoGravity = .resizeAspectFill
    view.layer.addSublayer(preview)
    capture.start()
  }
  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    preview.frame = view.bounds
    if let connection = preview.connection,
      let orientation = view.window?.windowScene?.interfaceOrientation
    {
      let angle: CGFloat =
        switch orientation {
        case .landscapeLeft: 0
        case .landscapeRight: 180
        case .portraitUpsideDown: 270
        default: 90
        }
      if connection.isVideoRotationAngleSupported(angle) { connection.videoRotationAngle = angle }
    }
  }
  func stop() { capture.stop() }
}
