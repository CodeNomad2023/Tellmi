//
//  IntelligenceSlideOut.swift
//  Tellmi
//
//  Intelligence panel that slides in from right.
//

import SwiftUI

struct IntelligenceSlideOut: View {
    @Binding var isPresented: Bool
    
    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 0) {
                // Dimmed background
                Color.black.opacity(0.3)
                    .ignoresSafeArea()
                    .onTapGesture {
                        isPresented = false
                    }
                
                // Slide-out panel
                VStack(spacing: 0) {
                    // Header
                    HStack {
                        Image(systemName: "brain")
                            .font(.title2)
                        Text("Intelligence")
                            .font(.headline)
                        Spacer()
                        Button(action: { isPresented = false }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title2)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding()
                    .background(Color(.systemBackground))
                    
                    Divider()
                    
                    // Content (reuse existing IntelligenceInsightsView)
                    IntelligenceInsightsView()
                }
                .frame(width: geometry.size.width * 0.85)
                .background(Color(.systemBackground))
                .shadow(radius: 20)
            }
            .offset(x: isPresented ? 0 : geometry.size.width)
            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: isPresented)
        }
        .ignoresSafeArea()
    }
}

#Preview {
    IntelligenceSlideOut(isPresented: .constant(true))
}
