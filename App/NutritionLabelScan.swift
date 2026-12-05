import AVFoundation
import FormaCore
import ImageIO
import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import Vision

private struct LabelReading: Sendable {
  let image: Data
  let text: String
  let columns: [NutritionLabelColumn]

  static func recognize(_ photo: Data) throws -> Self {
    guard photo.count <= 45_000_000, let source = CGImageSourceCreateWithData(photo as CFData, nil)
    else { throw FormaError.invalid("Scegli una foto valida di dimensioni inferiori a 45 MB.") }
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: 2500,
    ]
    guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    else { throw FormaError.invalid("Impossibile aprire la foto.") }
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.recognitionLanguages = ["it-IT", "en-US"]
    request.usesLanguageCorrection = false
    try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
    let observations = request.results ?? []
    guard !observations.isEmpty, observations.count <= 1000 else {
      throw FormaError.invalid("Inquadra da vicino soltanto la tabella nutrizionale e riprova.")
    }

    // Vision may return the name and the numeric cells as separate observations.
    // Rebuild each printed row before interpreting the order of its columns.
    var rows: [[VNRecognizedTextObservation]] = []
    for item in observations.sorted(by: { $0.boundingBox.midY > $1.boundingBox.midY }) {
      if let row = rows.indices.last, let first = rows[row].first,
        abs(first.boundingBox.midY - item.boundingBox.midY)
          < min(first.boundingBox.height, item.boundingBox.height) * 0.6
      {
        rows[row].append(item)
      } else {
        rows.append([item])
      }
    }
    let text = rows.map { row in
      row.sorted { $0.boundingBox.minX < $1.boundingBox.minX }
        .compactMap { $0.topCandidates(1).first?.string }.joined(separator: " ")
    }.joined(separator: "\n")
    let preview = NSMutableData()
    guard
      let destination = CGImageDestinationCreateWithData(
        preview, UTType.jpeg.identifier as CFString, 1, nil)
    else { throw FormaError.invalid("Anteprima non disponibile.") }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else {
      throw FormaError.invalid("Foto illeggibile.")
    }
    return Self(image: preview as Data, text: text, columns: NutritionLabelParser.columns(in: text))
  }
}

struct NutritionLabelScan: View {
  @Environment(\.dismiss) private var dismiss
  var apply: (FoodBasis, [String: String]) -> Void
  @State private var photo: PhotosPickerItem?
  @State private var camera = false
  @State private var reading: LabelReading?
  @State private var columnIndex = 0
  @State private var edits: [String: String] = [:]
  @State private var busy = false
  @State private var failure: String?
  @State private var scan: Task<Void, Never>?

  var body: some View {
    NavigationStack {
      Form {
        Section {
          if UIImagePickerController.isSourceTypeAvailable(.camera) {
            Button {
              Task { await openCamera() }
            } label: {
              Label("Scatta una foto", systemImage: "camera")
            }
          }
          PhotosPicker(selection: $photo, matching: .images) {
            Label("Scegli da Foto", systemImage: "photo.on.rectangle")
          }
        } footer: {
          Text(
            "Inquadra tutta la tabella, comprese le intestazioni delle colonne. La lettura avviene sul dispositivo."
          )
        }.disabled(busy)
        if busy { ProgressView("Lettura dell’etichetta…") }
        if let failure { Text(failure).foregroundStyle(.secondary) }
        if let reading {
          Section {
            if let image = UIImage(data: reading.image) {
              DisclosureGroup("Confronta con la foto") {
                Image(uiImage: image).resizable().scaledToFit().accessibilityLabel(
                  "Foto dell’etichetta")
              }
            }
            DisclosureGroup("Testo rilevato") {
              Text(reading.text).font(.footnote).textSelection(.enabled)
            }
          }
          if reading.columns.indices.contains(columnIndex) {
            let column = reading.columns[columnIndex]
            Section {
              if reading.columns.count > 1 {
                Picker("Colonna", selection: $columnIndex) {
                  ForEach(reading.columns.indices, id: \.self) { i in
                    Text("\(i + 1) · \(reading.columns[i].title)").tag(i)
                  }
                }
              } else {
                LabeledContent("Valori per", value: column.title)
              }
              ForEach(Nutrient.allCases.filter { column.nutrients[$0] != nil }) { n in
                LabeledContent(n.title) {
                  HStack {
                    TextField(
                      "Valore",
                      text: Binding(
                        get: { edits[n.rawValue] ?? "" }, set: { edits[n.rawValue] = $0 }
                      )
                    ).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                      .accessibilityLabel(n.title)
                    Text(n.unit).foregroundStyle(.secondary)
                  }
                }
              }
            } header: {
              Text("Verifica i valori")
            } footer: {
              Text(
                "Correggi gli importi confrontandoli con la colonna scelta. Un campo vuoto esclude il nutriente. La conferma sostituisce la tabella dell’alimento in modifica."
              )
            }
            if column.basis != .portion && column.amount != 100 {
              Text("I valori saranno riportati a 100 \(column.basis.rawValue).").font(.footnote)
            }
            Button("Conferma e usa i valori") {
              guard let values = imported(column) else { return }
              apply(column.basis, values)
              dismiss()
            }.disabled(imported(column) == nil)
          } else {
            Section {
              Text(
                "Non ho trovato valori con un riferimento e un’unità leggibili. Prova con una foto più ravvicinata oppure inseriscili a mano."
              )
              Button("Inserisci a mano") { dismiss() }
            }
          }
        }
      }.navigationTitle("Leggi etichetta").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Chiudi") { dismiss() } } }
        .onChange(of: photo) { _, item in
          guard let item else { return }
          begin {
            guard let data = try await item.loadTransferable(type: Data.self) else {
              throw FormaError.invalid("La foto selezionata non è disponibile.")
            }
            return data
          }
        }
        .onChange(of: columnIndex) { _, index in select(index) }
        .fullScreenCover(isPresented: $camera) {
          LabelCamera { image in
            camera = false
            guard let image else { return }
            begin {
              guard let data = image.jpegData(compressionQuality: 0.91) else {
                throw FormaError.invalid("Impossibile leggere lo scatto.")
              }
              return data
            }
          }.ignoresSafeArea()
        }
        .onDisappear { scan?.cancel() }
    }
  }

  private func openCamera() async {
    let authorization = AVCaptureDevice.authorizationStatus(for: .video)
    let allowed: Bool
    if authorization == .notDetermined {
      allowed = await AVCaptureDevice.requestAccess(for: .video)
    } else {
      allowed = authorization == .authorized
    }
    if allowed {
      camera = true
    } else {
      failure = "Consenti l’accesso alla fotocamera nelle Impostazioni oppure scegli una foto."
    }
  }

  private func begin(_ load: @escaping @MainActor () async throws -> Data) {
    scan?.cancel()
    busy = true
    failure = nil
    reading = nil
    edits = [:]
    scan = Task { @MainActor in
      defer {
        if !Task.isCancelled {
          busy = false
          photo = nil
        }
      }
      do {
        let data = try await load()
        try Task.checkCancellation()
        let result = try await Task.detached(priority: .userInitiated) {
          try LabelReading.recognize(data)
        }.value
        try Task.checkCancellation()
        reading = result
        columnIndex = 0
        select(0)
      } catch {
        if !Task.isCancelled { failure = error.localizedDescription }
      }
    }
  }

  private func select(_ index: Int) {
    guard let reading, reading.columns.indices.contains(index) else { return }
    edits = reading.columns[index].nutrients.values.mapValues {
      $0.formatted(.number.grouping(.never).precision(.fractionLength(0...9)))
    }
  }

  private func imported(_ column: NutritionLabelColumn) -> [String: String]? {
    var values: [String: String] = [:]
    for (key, text) in edits where !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      guard let number = NumericInput.parse(text), number >= 0 else { return nil }
      let scaled = column.valueForFood(number)
      guard scaled.isFinite else { return nil }
      values[key] = String(scaled)
    }
    return values.isEmpty ? nil : values
  }
}

private struct LabelCamera: UIViewControllerRepresentable {
  let complete: (UIImage?) -> Void
  func makeCoordinator() -> Coordinator { Coordinator(complete: complete) }
  func makeUIViewController(context: Context) -> UIImagePickerController {
    let picker = UIImagePickerController()
    picker.sourceType = .camera
    picker.mediaTypes = [UTType.image.identifier]
    picker.delegate = context.coordinator
    return picker
  }
  func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}
  @MainActor
  final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate
  {
    let complete: (UIImage?) -> Void
    init(complete: @escaping (UIImage?) -> Void) { self.complete = complete }
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { complete(nil) }
    func imagePickerController(
      _ picker: UIImagePickerController,
      didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
    ) {
      complete(info[.originalImage] as? UIImage)
    }
  }
}
