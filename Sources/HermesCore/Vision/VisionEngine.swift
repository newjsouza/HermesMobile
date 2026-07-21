import Foundation
import AVFoundation
import Vision
import CoreImage

/// Motor de Visão — Câmera, Fotos, OCR e Análise de Imagens
public actor VisionEngine {
    public static let shared = VisionEngine()
    
    public enum AnalysisResult: Sendable {
        case text(String)
        case objects([DetectedObject])
        case faces([FaceInfo])
        case labels([String])
        case description(String)
    }
    
    public struct DetectedObject: Sendable {
        public let label: String
        public let confidence: Float
        public let boundingBox: CGRect
    }
    
    public struct FaceInfo: Sendable {
        public let boundingBox: CGRect
        public let landmarks: [String: CGPoint]?
    }
    
    private init() {}
    
    /// OCR — Extrai texto de uma imagem
    public func recognizeText(from imageData: Data) async throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["pt-BR", "en-US"]
        request.usesLanguageCorrection = true
        
        let handler = VNImageRequestHandler(data: imageData)
        try handler.perform([request])
        
        guard let observations = request.results else { return "" }
        
        return observations.compactMap { observation in
            observation.topCandidates(1).first?.string
        }.joined(separator: "\n")
    }
    
    /// Detecta objetos em uma imagem
    public func detectObjects(from imageData: Data) async throws -> [DetectedObject] {
        guard let model = try? VNCoreMLModel(for: MobileNetV2(configuration: MLModelConfiguration()).model) else {
            return []
        }
        
        let request = VNCoreMLRequest(model: model)
        let handler = VNImageRequestHandler(data: imageData)
        try handler.perform([request])
        
        guard let observations = request.results as? [VNClassificationObservation] else {
            return []
        }
        
        return observations.prefix(5).map { obs in
            DetectedObject(
                label: obs.identifier,
                confidence: obs.confidence,
                boundingBox: .zero
            )
        }
    }
    
    /// Detecta faces
    public func detectFaces(from imageData: Data) async throws -> [FaceInfo] {
        let request = VNDetectFaceLandmarksRequest()
        let handler = VNImageRequestHandler(data: imageData)
        try handler.perform([request])
        
        guard let observations = request.results else { return [] }
        
        return observations.map { face in
            var landmarks: [String: CGPoint]? = nil
            if let ld = face.landmarks {
                landmarks = [
                    "leftEye": ld.leftEye?.pointsInImage(imageSize: .zero).first ?? .zero,
                    "rightEye": ld.rightEye?.pointsInImage(imageSize: .zero).first ?? .zero,
                    "nose": ld.nose?.pointsInImage(imageSize: .zero).first ?? .zero,
                ]
            }
            return FaceInfo(boundingBox: face.boundingBox, landmarks: landmarks)
        }
    }
    
    /// Gera descrição da imagem (via LLM)
    public func describe(imageData: Data) async throws -> String {
        let text = try await recognizeText(from: imageData)
        let objects = try await detectObjects(from: imageData)
        
        var description = "Imagem contém:"
        if !objects.isEmpty {
            description += "\nObjetos detectados: " + objects.map { $0.label }.joined(separator: ", ")
        }
        if !text.isEmpty {
            description += "\nTexto encontrado: \(text.prefix(500))"
        }
        
        return description
    }
}

// MARK: - Camera Manager
public actor CameraManager {
    public static let shared = CameraManager()
    
    public enum CameraState: Sendable {
        case unauthorized
        case ready
        case capturing
    }
    
    @Published public private(set) var state: CameraState = .unauthorized
    
    private let captureSession = AVCaptureSession()
    
    public func requestPermission() async -> Bool {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        guard status != .denied else { return false }
        
        if status == .notDetermined {
            return await withCheckedContinuation { continuation in
                AVCaptureDevice.requestAccess(for: .video) { granted in
                    continuation.resume(returning: granted)
                }
            }
        }
        
        state = .ready
        return true
    }
    
    public func capturePhoto() async throws -> Data {
        // Implementação real usaria AVCapturePhotoOutput
        throw HermesError.executionFailed("Captura de foto não implementada no simulador")
    }
}
