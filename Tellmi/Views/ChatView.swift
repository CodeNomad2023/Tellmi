//
//  ChatView.swift
//  Tellmi
//
//  Chat interface (sheet modal).
//

import SwiftUI

struct ChatView: View {
    @Binding var isPresented: Bool
    @StateObject private var viewModel = ChatViewModel()
    @State private var messageText = ""
    @State private var showingVoiceOverlay = false
    
    var body: some View {
        ZStack {
            NavigationView {
                VStack(spacing: 0) {
                    // Chat history
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 16) {
                                ForEach(viewModel.messages) { message in
                                    ChatBubble(message: message)
                                        .id(message.id)
                                }
                                
                                // Typing indicator
                                if viewModel.isProcessing {
                                    TypingIndicator()
                                }
                            }
                            .padding()
                        }
                        .onChange(of: viewModel.messages.count) { _, _ in
                            // Scroll to bottom when new message arrives
                            if let lastMessage = viewModel.messages.last {
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                    withAnimation {
                                        proxy.scrollTo(lastMessage.id, anchor: .bottom)
                                    }
                                }
                            }
                        }
                        .onAppear {
                            // Scroll to bottom on open
                            if let lastMessage = viewModel.messages.last {
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                    proxy.scrollTo(lastMessage.id, anchor: .bottom)
                                }
                            }
                        }
                    }
                    
                    Divider()
                    
                    // Input bar
                    HStack(spacing: 12) {
                        // Microphone button
                        Button(action: {
                            showVoiceOverlay()
                        }) {
                            Image(systemName: "mic.fill")
                                .font(.title2)
                                .foregroundColor(.blue)
                        }
                        
                        VStack(alignment: .leading, spacing: 4) {
                            TextField("Ask Tellmi...", text: $messageText, axis: .vertical)
                                .textFieldStyle(.roundedBorder)
                                .lineLimit(1...5)
                            
                            // Character count warning
                            if messageText.count > 400 {
                                Text("\(messageText.count)/500 characters")
                                    .font(.caption2)
                                    .foregroundColor(messageText.count > 500 ? .red : .orange)
                            }
                        }
                        
                        Button(action: sendMessage) {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.title2)
                                .foregroundColor(messageText.isEmpty || messageText.count > 500 ? .gray : .blue)
                        }
                        .disabled(messageText.isEmpty || viewModel.isProcessing || messageText.count > 500)
                    }
                    .padding()
                }
                .navigationTitle("Chat")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Done") {
                            isPresented = false
                        }
                    }
                }
            }
            
            // Voice overlay (outside NavigationView, inside ZStack)
            if showingVoiceOverlay {
                VoiceCommandOverlay(
                    isPresented: $showingVoiceOverlay
                ) { command in
                    messageText = command
                }
                .zIndex(1000)
            }
        }
    }
    
    private func sendMessage() {
        let text = messageText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        
        messageText = ""
        
        Task {
            await viewModel.sendMessage(text)
        }
    }
    
    private func showVoiceOverlay() {
        showingVoiceOverlay = true
    }
}

struct ChatBubble: View {
    let message: ChatMessage
    
    var body: some View {
        HStack {
            if message.sender == .user {
                Spacer()
            }
            
            Text(message.text)
                .padding(12)
                .background(backgroundColor)
                .foregroundColor(textColor)
                .cornerRadius(16)
                .frame(maxWidth: 280, alignment: alignment)
            
            if message.sender == .assistant {
                Spacer()
            }
        }
    }
    
    private var backgroundColor: Color {
        message.sender == .user ? .blue : Color(.secondarySystemBackground)
    }
    
    private var textColor: Color {
        message.sender == .user ? .white : .primary
    }
    
    private var alignment: Alignment {
        message.sender == .user ? .trailing : .leading
    }
}

// MARK: - Typing Indicator

struct TypingIndicator: View {
    @State private var animating = false
    
    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<3) { index in
                Circle()
                    .fill(Color.secondary)
                    .frame(width: 8, height: 8)
                    .scaleEffect(animating ? 1.0 : 0.5)
                    .animation(
                        .easeInOut(duration: 0.6)
                            .repeatForever()
                            .delay(Double(index) * 0.2),
                        value: animating
                    )
            }
        }
        .padding(.leading, 12)
        .onAppear {
            animating = true
        }
    }
}

#Preview {
    ChatView(isPresented: .constant(true))
}
