import CoreLocation
import ImageIO
import MapKit
import PhotosUI
import SwiftUI

struct ContentView: View {
	// SADECE BURAYA API ANAHTARINI BOSLUKSUZ YAZ
	@AppStorage("gemini_api_key") private var storedApiKey: String = ""
	private let defaultApiKey = "BURAYA_API_KEY_YAZ"

	@State private var selectedItem: PhotosPickerItem?
	@State private var selectedImage: UIImage?
	@State private var exifCoordinate: CLLocationCoordinate2D?
	@State private var predictedCoordinate: CLLocationCoordinate2D?
	@State private var predictedPlace: String = "AI Tahmini"
	@State private var mapPosition: MapCameraPosition = .automatic
	@State private var reportText: String = "Fotoğraf seçtiğinde yapay zeka konum ve coğrafya analizini anında yapacak."
	@State private var isLoading: Bool = false
	@State private var errorMessage: String?
	@State private var showApiSheet: Bool = false
	@State private var tempApiKey: String = ""

	private var activeApiKey: String {
		let trimmedStored = storedApiKey.trimmingCharacters(in: .whitespacesAndNewlines)
		if !trimmedStored.isEmpty {
			return trimmedStored
		}
		return defaultApiKey.trimmingCharacters(in: .whitespacesAndNewlines)
	}

	private var showMap: Bool {
		exifCoordinate != nil || predictedCoordinate != nil
	}

	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(spacing: 16) {
					Group {
						if let selectedImage = selectedImage {
							Image(uiImage: selectedImage)
								.resizable()
								.scaledToFit()
								.frame(maxHeight: 260)
								.clipShape(RoundedRectangle(cornerRadius: 16))
								.shadow(radius: 4)
						} else {
							RoundedRectangle(cornerRadius: 16)
								.fill(Color.secondary.opacity(0.12))
								.frame(height: 190)
								.overlay {
									VStack(spacing: 8) {
										Image(systemName: "photo.badge.plus")
											.font(.system(size: 32))
											.foregroundStyle(.blue)
										Text("Konumunu bulmak için bir fotoğraf seç")
											.font(.subheadline)
											.foregroundStyle(.secondary)
									}
								}
						}
					}

					PhotosPicker(selection: $selectedItem, matching: .images) {
						Label("Fotoğraf Seç ve Analiz Et", systemImage: "sparkles")
							.font(.headline)
							.frame(maxWidth: .infinity)
							.padding()
							.background(Color.blue.gradient)
							.foregroundStyle(.white)
							.clipShape(RoundedRectangle(cornerRadius: 14))
					}
					.onChange(of: selectedItem) { _, newItem in
						Task {
							await processPhoto(newItem)
						}
					}

					if showMap {
						VStack(alignment: .leading, spacing: 8) {
							HStack(spacing: 14) {
								if exifCoordinate != nil {
									Label("EXIF GPS", systemImage: "mappin.circle.fill")
										.font(.caption.bold())
										.foregroundStyle(.red)
								}
								if predictedCoordinate != nil {
									Label("AI Tahmini", systemImage: "sparkles")
										.font(.caption.bold())
										.foregroundStyle(.blue)
								}
							}

							Map(position: $mapPosition) {
								if let exifCoordinate = exifCoordinate {
									Marker("EXIF GPS", coordinate: exifCoordinate)
										.tint(.red)
								}
								if let predictedCoordinate = predictedCoordinate {
									Marker(predictedPlace, coordinate: predictedCoordinate)
										.tint(.blue)
								}
							}
							.frame(height: 210)
							.clipShape(RoundedRectangle(cornerRadius: 12))
						}
						.padding()
						.background(Color.secondary.opacity(0.08))
						.clipShape(RoundedRectangle(cornerRadius: 16))
					}

					if isLoading {
						VStack(spacing: 10) {
							ProgressView()
							Text("Yapay zeka coğrafi ipuçlarını analiz ediyor...")
								.font(.footnote)
								.foregroundStyle(.secondary)
						}
						.padding(.vertical, 20)
					} else if let errorMessage = errorMessage {
						Text(errorMessage)
							.font(.callout)
							.foregroundStyle(.red)
							.frame(maxWidth: .infinity, alignment: .leading)
							.padding()
							.background(Color.red.opacity(0.1))
							.clipShape(RoundedRectangle(cornerRadius: 12))
					} else {
						VStack(alignment: .leading, spacing: 8) {
							Text("Coğrafya ve Konum Raporu")
								.font(.headline)
							Text(reportText)
								.font(.body)
								.lineSpacing(4)
								.frame(maxWidth: .infinity, alignment: .leading)
						}
						.padding()
						.background(Color.secondary.opacity(0.08))
						.clipShape(RoundedRectangle(cornerRadius: 16))
					}
				}
				.padding()
			}
			.navigationTitle("AI Konum Bulucu")
			.toolbar {
				ToolbarItem(placement: .topBarTrailing) {
					Button {
						tempApiKey = storedApiKey
						showApiSheet = true
					} label: {
						Image(systemName: "key.fill")
					}
				}
			}
			.sheet(isPresented: $showApiSheet) {
				NavigationStack {
					Form {
						Section("Gemini API Anahtarı") {
							SecureField("AIzaSy...", text: $tempApiKey)
								.textInputAutocapitalization(.never)
								.autocorrectionDisabled()
						}
						Section {
							Text("Google AI Studio üzerinden aldığınız Gemini API anahtarını buraya girerek yeniden derleme yapmadan kullanabilirsiniz.")
								.font(.caption)
								.foregroundStyle(.secondary)
						}
					}
					.navigationTitle("API Ayarları")
					.navigationBarTitleDisplayMode(.inline)
					.toolbar {
						ToolbarItem(placement: .cancellationAction) {
							Button("İptal") { showApiSheet = false }
						}
						ToolbarItem(placement: .confirmationAction) {
							Button("Kaydet") {
								storedApiKey = tempApiKey.trimmingCharacters(in: .whitespacesAndNewlines)
								showApiSheet = false
							}
						}
					}
				}
				.presentationDetents([.medium])
			}
		}
	}

	private func processPhoto(_ item: PhotosPickerItem?) async {
		guard let item = item else { return }

		let cleanedKey = activeApiKey
		guard !cleanedKey.isEmpty, cleanedKey != "BURAYA_API_KEY_YAZ" else {
			errorMessage = "Lütfen sağ üstteki anahtar simgesine dokunarak geçerli Gemini API anahtarını gir."
			return
		}

		errorMessage = nil
		exifCoordinate = nil
		predictedCoordinate = nil
		isLoading = true
		defer { isLoading = false }

		do {
			guard let data = try await item.loadTransferable(type: Data.self),
				let uiImage = UIImage(data: data),
				let jpegData = uiImage.jpegData(compressionQuality: 0.75)
			else {
				errorMessage = "Fotoğraf okunamadı."
				return
			}

			selectedImage = uiImage

			if let coord = extractGPS(from: data) {
				exifCoordinate = coord
				mapPosition = .region(
					MKCoordinateRegion(
						center: coord,
						span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
					)
				)
			}

			let analysis = try await callGemini(jpegData: jpegData, gps: exifCoordinate, key: cleanedKey)
			reportText = analysis
			await locatePredictedPlace(from: analysis)
		} catch {
			errorMessage = "İşlem hatası: \(error.localizedDescription)"
		}
	}

	private func extractGPS(from data: Data) -> CLLocationCoordinate2D? {
		guard let source = CGImageSourceCreateWithData(data as CFData, nil),
			let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any],
			let gps = props[kCGImagePropertyGPSDictionary as String] as? [String: Any],
			var lat = gps[kCGImagePropertyGPSLatitude as String] as? Double,
			let latRef = gps[kCGImagePropertyGPSLatitudeRef as String] as? String,
			var lon = gps[kCGImagePropertyGPSLongitude as String] as? Double,
			let lonRef = gps[kCGImagePropertyGPSLongitudeRef as String] as? String
		else {
			return nil
		}
		if latRef.uppercased() == "S" { lat = -lat }
		if lonRef.uppercased() == "W" { lon = -lon }
		return CLLocationCoordinate2D(latitude: lat, longitude: lon)
	}

	private func callGemini(jpegData: Data, gps: CLLocationCoordinate2D?, key: String) async throws -> String {
		let endpoint = "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=\(key)"
		guard let url = URL(string: endpoint) else {
			throw URLError(.badURL)
		}

		let gpsNote: String
		if let gps = gps {
			gpsNote = "EXIF GPS: \(String(format: "%.5f, %.5f", gps.latitude, gps.longitude)). Bunu da analizde değerlendir."
		} else {
			gpsNote = "EXIF GPS yok; yalnızca görsel ipuçlarını kullan."
		}

		let prompt = """
			Sen uzman bir coğrafyacı ve görsel konum analistisin. \(gpsNote)
			Şu 4 başlıkla kısa, net ve bilimsel Türkçe yanıt ver:
			1. Tahmini Konum: [Şehir/Bölge, Ülke] - Güven: [%XX]
			2. Fiziki Coğrafya: Yeryüzü şekilleri, bitki örtüsü, iklim.
			3. Beşeri İpuçları: Mimari, yol/tabelalar, dil, yaşam alanı.
			4. Temel Kanıtlar: 3 kısa görsel kanıt.
			"""

		let payload: [String: Any] = [
			"contents": [
				[
					"parts": [
						["text": prompt],
						[
							"inline_data": [
								"mime_type": "image/jpeg",
								"data": jpegData.base64EncodedString()
							]
						]
					]
				]
			]
		]

		var request = URLRequest(url: url)
		request.httpMethod = "POST"
		request.addValue("application/json", forHTTPHeaderField: "Content-Type")
		request.httpBody = try? JSONSerialization.data(withJSONObject: payload)

		let (data, response) = try await URLSession.shared.data(for: request)
		if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
			throw NSError(
				domain: "GeminiAPI", code: http.statusCode,
				userInfo: [
					NSLocalizedDescriptionKey: "API yanıt kodu: \(http.statusCode). API anahtarını kontrol et."
				])
		}

		guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
			let candidates = json["candidates"] as? [[String: Any]],
			let content = candidates.first?["content"] as? [String: Any],
			let parts = content["parts"] as? [[String: Any]],
			let text = parts.first?["text"] as? String
		else {
			throw NSError(
				domain: "GeminiParse", code: -1,
				userInfo: [
					NSLocalizedDescriptionKey: "Model yanıtı okunamadı."
				])
		}

		return text.trimmingCharacters(in: .whitespacesAndNewlines)
	}

	private func locatePredictedPlace(from text: String) async {
		guard let place = extractPlaceName(from: text) else { return }
		let geocoder = CLGeocoder()
		if let placemark = try? await geocoder.geocodeAddressString(place).first,
			let coord = placemark.location?.coordinate
		{
			predictedPlace = place
			predictedCoordinate = coord
			if exifCoordinate == nil {
				mapPosition = .region(
					MKCoordinateRegion(
						center: coord,
						span: MKCoordinateSpan(latitudeDelta: 0.4, longitudeDelta: 0.4)
					)
				)
			}
		}
	}

	private func extractPlaceName(from text: String) -> String? {
		for line in text.components(separatedBy: .newlines) where line.contains("Tahmini Konum") {
			let afterColon = line.components(separatedBy: ":").dropFirst().joined(separator: ":")
			let beforeConf = afterColon.components(separatedBy: "- Güven").first ?? afterColon
			let clean =
				beforeConf
				.replacingOccurrences(of: "[", with: "")
				.replacingOccurrences(of: "]", with: "")
				.trimmingCharacters(in: .whitespacesAndNewlines)
			if !clean.isEmpty { return clean }
		}
		return nil
	}
}
