//
//  VoiceOverlayView.swift
//  Tellmi
//
//  Voice recording overlay with live transcription.
//

import SwiftUI

struct VoiceOverlayView: View {
    @ObservedObject var voiceService: VoiceInputService
    @Binding var isPresented: Bool
    let onComplete: (String) -> Void
    
    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            
            VStack(spacing: 20) {
                // Pulsing mic icon
                ZStack {
                    Circle()
                        .fill(Color.red.opacity(0.2))
                        .frame(width: 100, height: 100)
                        .scaleEffect(voiceService.isRecording ? 1.2 : 1.0)
                        .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: voiceService.isRecording)
                    
                    Image(systemName: "mic.fill")
                        .font(.system(size: 40))
                        .foregroundColor(.red)
                }
                
                // Status text
                Text(voiceService.isRecording ? "Listening..." : "Tap to speak")
                    .font(.headline)
                    .foregroundColor(.white)
                
                // Live transcription
                ScrollView {
                    Text(voiceService.transcribedText.isEmpty ? "Start speaking..." : voiceService.transcribedText)
                        .font(.body)
                        .foregroundColor(.white.opacity(0.9))
                        .multilineTextAlignment(.center)
                        .padding()
                }
                .frame(maxHeight: 150)
                
                // Stop button
                Button(action: stopRecording) {
                    HStack {
                        Image(systemName: "stop.circle.fill")
                        Text("Done")
                    }
                    .font(.headline)
                    .foregroundColor(.white)
                    .padding(.horizontal, 32)
                    .padding(.vertical, 12)
                    .background(Color.blue)
                    .cornerRadius(25)
                }
                .disabled(!voiceService.isRecording)
                .opacity(voiceService.isRecording ? 1.0 : 0.5)
            }
            .padding(32)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color.black.opacity(0.9))
            )
            .padding()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(0.3))
        .edgesIgnoringSafeArea(.all)
        .onTapGesture {
            // Tap outside to cancel
            stopRecording()
        }
    }
    
    private func stopRecording() {
        voiceService.stopRecording()
        let text = voiceService.transcribedText
        isPresented = false
        
        if !text.isEmpty {
            onComplete(text)
        }
    }
}
