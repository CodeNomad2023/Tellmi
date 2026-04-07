import SwiftUI
import Speech
import AVFoundation
import Combine

struct VoiceCommandOverlay: View {
    @Binding var isPresented: Bool
    @StateObject private var voiceRecognizer = VoiceRecognizer()
    @State private var transcribedText: String = ""
    @State private var isProcessing: Bool = false
    @State private var aiResponse: String = ""
    @State private var dragOffset: CGFloat = 0
    
    let onCommand: (String) -> Void
    
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .bottom) {
                // Dimmed background
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                    .onTapGesture {
                        dismissOverlay()
                    }
                
                // Voice command card
                VStack(spacing: 16) {
                    // Drag handle
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 40, height: 5)
                        .padding(.top, 8)
                    
                    // Microphone status
                    HStack {
                        Image(systemName: voiceRecognizer.isListening ? "mic.fill" : "mic.slash.fill")
                            .font(.title2)
                            .foregroundColor(voiceRecognizer.isListening ? .red : .gray)
                        
                        Text(voiceRecognizer.isListening ? "Listening..." : "Tap to speak")
                            .font(.headline)
                            .foregroundColor(.primary)
                        
                        Spacer()
                    }
                    .padding(.horizontal)
                    
                    // Transcription display
                    if !transcribedText.isEmpty {
                        ScrollView {
                            Text(transcribedText)
                                .font(.body)
                                .foregroundColor(.primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding()
                                .background(Color.gray.opacity(0.1))
                                .cornerRadius(12)
                        }
                        .frame(maxHeight: 120)
                        .padding(.horizontal)
                    }
                    
                    // Processing indicator
                    if isProcessing {
                        HStack(spacing: 8) {
                            ForEach(0..<3) { index in
                                Circle()
                                    .fill(Color.blue)
                                    .frame(width: 8, height: 8)
                                    .scaleEffect(isProcessing ? 1.0 : 0.5)
                                    .opacity(isProcessing ? 1.0 : 0.5)
                                    .animation(
                                        Animation.easeInOut(duration: 0.4)
                                            .repeatForever()
                                            .delay(Double(index) * 0.2),
                                        value: isProcessing
                                    )
                            }
                        }
                        .padding()
                    }
                    
                    // AI Response
                    if !aiResponse.isEmpty && !isProcessing {
                        ScrollView {
                            Text(aiResponse)
                                .font(.body)
                                .foregroundColor(.primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding()
                                .background(Color.blue.opacity(0.1))
                                .cornerRadius(12)
                        }
                        .frame(maxHeight: 200)
                        .padding(.horizontal)
                    }
                    
                    Spacer()
                }
                .frame(maxWidth: .infinity)
                .frame(height: geometry.size.height * 0.4 + dragOffset)
                .background(Color(.systemBackground))
                .cornerRadius(20)
                .shadow(radius: 20)
                .offset(y: max(0, dragOffset))
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            if value.translation.height > 0 {
                                dragOffset = value.translation.height
                            }
                        }
                        .onEnded { value in
                            if value.translation.height > 100 {
                                dismissOverlay()
                            } else {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                    dragOffset = 0
                                }
                            }
                        }
                )
            }
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .onAppear {
            startListening()
        }
        .onDisappear {
            stopListening()
        }
        .onChange(of: voiceRecognizer.transcript) { oldValue, newValue in
            transcribedText = newValue
        }
        .onChange(of: voiceRecognizer.isFinal) { oldValue, isFinal in
            if isFinal && !transcribedText.isEmpty {
                processCommand(transcribedText)
            }
        }
    }
    
    private func startListening() {
        voiceRecognizer.requestPermissionAndStart()
    }
    
    private func stopListening() {
        voiceRecognizer.stop()
    }
    
    private func processCommand(_ command: String) {
        isProcessing = true
        voiceRecognizer.stop()
        
        // Send command to AI (parent view will handle processing)
        onCommand(command)
        
        // Show processing state, then auto-dismiss
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            isProcessing = false
            aiResponse = "✓ Got it!"
            
            // Auto-dismiss after brief confirmation
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                dismissOverlay()
            }
        }
    }
    
    private func dismissOverlay() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            isPresented = false
        }
    }
}

// Voice recognizer using iOS Speech Recognition
class VoiceRecognizer: ObservableObject {
    @Published var transcript: String = ""
    @Published var isListening: Bool = false
    @Published var isFinal: Bool = false
    
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let audioEngine = AVAudioEngine()
    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var silenceTimer: Timer?
    
    func requestPermissionAndStart() {
        SFSpeechRecognizer.requestAuthorization { authStatus in
            DispatchQueue.main.async {
                switch authStatus {
                case .authorized:
                    self.requestMicrophonePermission()
                case .denied, .restricted, .notDetermined:
                    print("Speech recognition not authorized")
                @unknown default:
                    break
                }
            }
        }
    }
    
    private func requestMicrophonePermission() {
        Task {
            let granted = await AVAudioApplication.requestRecordPermission()
            if granted {
                DispatchQueue.main.async {
                    self.startRecording()
                }
            }
        }
    }
    
    private func startRecording() {
        // Cancel any ongoing task
        if let task = recognitionTask {
            task.cancel()
            recognitionTask = nil
        }
        
        // Configure audio session
        let audioSession = AVAudioSession.sharedInstance()
        do {
            try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            print("Audio session error: \(error)")
            return
        }
        
        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        
        let inputNode = audioEngine.inputNode
        guard let recognitionRequest = recognitionRequest else {
            return
        }
        
        recognitionRequest.shouldReportPartialResults = true
        
        recognitionTask = speechRecognizer?.recognitionTask(with: recognitionRequest) { [weak self] result, error in
            guard let self = self else { return }
            
            if let result = result {
                DispatchQueue.main.async {
                    self.transcript = result.bestTranscription.formattedString
                    
                    // Reset silence timer on new speech
                    self.silenceTimer?.invalidate()
                    self.silenceTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: false) { _ in
                        self.isFinal = true
                    }
                }
            }
            
            if error != nil || result?.isFinal == true {
                self.stop()
            }
        }
        
        let recordingFormat = inputNode.outputFormat(forBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
            recognitionRequest.append(buffer)
        }
        
        audioEngine.prepare()
        do {
            try audioEngine.start()
            isListening = true
        } catch {
            print("Audio engine error: \(error)")
        }
    }
    
    func stop() {
        silenceTimer?.invalidate()
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        isListening = false
    }
}
