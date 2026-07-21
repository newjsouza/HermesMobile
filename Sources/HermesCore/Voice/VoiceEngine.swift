import Foundation
import AVFoundation
import Speech

/// Motor de Voz — Reconhecimento de fala e Síntese de voz
public actor VoiceEngine: NSObject {
    public static let shared = VoiceEngine()
    
    public enum VoiceState: Sendable {
        case idle
        case listening
        case processing
        case speaking
        case error(String)
    }
    
    @Published public private(set) var state: VoiceState = .idle
    
    // MARK: - Speech Recognition
    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "pt-BR"))
    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    
    // MARK: - Text-to-Speech
    private let synthesizer = AVSpeechSynthesizer()
    
    private override init() {
        super.init()
        synthesizer.delegate = self
    }
    
    /// Inicia escuta contínua
    public func startListening() async throws {
        guard let speechRecognizer, speechRecognizer.isAvailable else {
            throw HermesError.permissionDenied("Reconhecimento de fala indisponível")
        }
        
        let status = SFSpeechRecognizer.authorizationStatus()
        guard status == .authorized else {
            throw HermesError.permissionDenied("Permissão de microfone não concedida")
        }
        
        state = .listening
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        recognitionRequest = request
        
        let inputNode = audioEngine.inputNode
        let recordingFormat = inputNode.outputFormat(forBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
            request.append(buffer)
        }
        
        audioEngine.prepare()
        try audioEngine.start()
        
        recognitionTask = speechRecognizer.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor [weak self] in
                if let result {
                    let text = result.bestTranscription.formattedString
                    if result.isFinal {
                        self?.state = .processing
                        // Callback será tratado externamente
                    }
                }
                if let error {
                    self?.state = .error(error.localizedDescription)
                }
            }
        }
    }
    
    /// Para de escutar
    public func stopListening() {
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionRequest = nil
        recognitionTask = nil
        state = .idle
    }
    
    /// Fala um texto em voz alta
    public func speak(_ text: String, language: String = "pt-BR") async {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: language)
        utterance.rate = 0.5
        utterance.pitchMultiplier = 1.0
        utterance.volume = 1.0
        
        state = .speaking
        synthesizer.speak(utterance)
        
        // Aguarda terminar
        await withCheckedContinuation { continuation in
            self.speakCompletion = continuation
        }
    }
    
    private var speakCompletion: CheckedContinuation<Void, Never>?
    
    /// Verifica permissões
    public static func requestPermissions() async -> Bool {
        let speechStatus = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
        return speechStatus
    }
}

// MARK: - AVSpeechSynthesizerDelegate
extension VoiceEngine: AVSpeechSynthesizerDelegate {
    nonisolated public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                               didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.state = .idle
            self.speakCompletion?.resume()
            self.speakCompletion = nil
        }
    }
}
