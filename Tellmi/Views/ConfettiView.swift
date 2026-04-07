//
//  ConfettiView.swift
//  Tellmi
//
//  Full-screen confetti celebration (iOS Messages-style with SpriteKit)
//

import SwiftUI
import SpriteKit

struct ConfettiView: UIViewRepresentable {
    
    func makeUIView(context: Context) -> SKView {
        let skView = SKView()
        skView.backgroundColor = .clear
        skView.allowsTransparency = true
        skView.ignoresSiblingOrder = true
        
        // Create and present scene
        let scene = ConfettiScene()
        scene.size = UIScreen.main.bounds.size
        scene.scaleMode = .aspectFill
        
        skView.presentScene(scene)
        
        return skView
    }
    
    func updateUIView(_ uiView: SKView, context: Context) {
        // No updates needed - scene runs once
    }
}

// MARK: - Preview

struct ConfettiView_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ConfettiView()
        }
    }
}
