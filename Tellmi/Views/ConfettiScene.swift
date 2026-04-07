//
//  ConfettiScene.swift
//  Tellmi
//
//  SpriteKit scene for iOS Messages-quality confetti celebration
//

import SpriteKit

class ConfettiScene: SKScene {
    
    override func didMove(to view: SKView) {
        backgroundColor = .clear
        
        // Create confetti emitter
        createConfettiEmitter()
        
        // Auto-stop emitting after 0.5 seconds (but particles continue falling)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.removeAllActions()
        }
    }
    
    private func createConfettiEmitter() {
        // Create multiple emitters across the top for full coverage
        let emitterCount = 5
        let spacing = size.width / CGFloat(emitterCount + 1)
        
        for i in 1...emitterCount {
            let emitter = createEmitterNode()
            emitter.position = CGPoint(x: spacing * CGFloat(i), y: size.height + 50)
            addChild(emitter)
        }
    }
    
    private func createEmitterNode() -> SKEmitterNode {
        let emitter = SKEmitterNode()
        
        // Particle texture (multiple shapes)
        emitter.particleTexture = createParticleTexture()
        
        // Emission properties
        emitter.particleBirthRate = 50
        emitter.numParticlesToEmit = 50
        emitter.particleLifetime = 3.0
        emitter.particleLifetimeRange = 1.0
        
        // Position variance
        emitter.particlePositionRange = CGVector(dx: 100, dy: 0)
        
        // Movement - downward with spread
        emitter.emissionAngle = .pi / 2  // Downward (270 degrees)
        emitter.emissionAngleRange = .pi / 4  // ±45 degree spread
        emitter.particleSpeed = 200
        emitter.particleSpeedRange = 100
        
        // Gravity
        emitter.yAcceleration = -300
        emitter.xAcceleration = 0
        
        // Rotation - particles spin as they fall
        emitter.particleRotation = 0
        emitter.particleRotationRange = .pi * 2  // Random initial rotation
        emitter.particleRotationSpeed = .pi * 2  // 360 degrees/sec
        
        // Scale - variable sizes
        emitter.particleScale = 0.2
        emitter.particleScaleRange = 0.1
        emitter.particleScaleSpeed = -0.05  // Shrink slightly as they fall
        
        // Colors - rainbow confetti
        emitter.particleColorSequence = createColorSequence()
        emitter.particleColorBlendFactor = 1.0
        
        // Alpha - fade out near end
        emitter.particleAlpha = 1.0
        emitter.particleAlphaSpeed = -0.3
        
        // Blend mode for vibrant colors
        emitter.particleBlendMode = .alpha
        
        return emitter
    }
    
    private func createParticleTexture() -> SKTexture {
        // Create a multi-shape texture by drawing multiple shapes on a canvas
        let size = CGSize(width: 100, height: 100)
        let renderer = UIGraphicsImageRenderer(size: size)
        
        let image = renderer.image { context in
            let shapes = [
                drawCircle,
                drawSquare,
                drawTriangle,
                drawStar
            ]
            
            // Pick random shape
            let shape = shapes.randomElement()!
            shape(context.cgContext, size)
        }
        
        return SKTexture(image: image)
    }
    
    // Shape drawing functions
    private func drawCircle(_ context: CGContext, _ size: CGSize) {
        let rect = CGRect(origin: .zero, size: size)
        context.setFillColor(UIColor.white.cgColor)
        context.fillEllipse(in: rect)
    }
    
    private func drawSquare(_ context: CGContext, _ size: CGSize) {
        let rect = CGRect(origin: .zero, size: size)
        context.setFillColor(UIColor.white.cgColor)
        context.fill(rect)
    }
    
    private func drawTriangle(_ context: CGContext, _ size: CGSize) {
        context.setFillColor(UIColor.white.cgColor)
        
        let path = CGMutablePath()
        path.move(to: CGPoint(x: size.width / 2, y: 0))
        path.addLine(to: CGPoint(x: 0, y: size.height))
        path.addLine(to: CGPoint(x: size.width, y: size.height))
        path.closeSubpath()
        
        context.addPath(path)
        context.fillPath()
    }
    
    private func drawStar(_ context: CGContext, _ size: CGSize) {
        context.setFillColor(UIColor.white.cgColor)
        
        let path = CGMutablePath()
        let points = 5
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let outerRadius = size.width / 2
        let innerRadius = outerRadius * 0.4
        
        for i in 0..<points * 2 {
            let angle = CGFloat(i) * .pi / CGFloat(points)
            let radius = i % 2 == 0 ? outerRadius : innerRadius
            let x = center.x + radius * cos(angle - .pi / 2)
            let y = center.y + radius * sin(angle - .pi / 2)
            
            if i == 0 {
                path.move(to: CGPoint(x: x, y: y))
            } else {
                path.addLine(to: CGPoint(x: x, y: y))
            }
        }
        path.closeSubpath()
        
        context.addPath(path)
        context.fillPath()
    }
    
    private func createColorSequence() -> SKKeyframeSequence {
        // Rainbow colors
        let colors: [UIColor] = [
            .systemRed,
            .systemOrange,
            .systemYellow,
            .systemGreen,
            .systemBlue,
            .systemIndigo,
            .systemPink,
            .systemPurple
        ]
        
        // Pick random color for each particle
        let randomColor = colors.randomElement()!
        
        // Create sequence with single color (each particle gets one random color)
        let sequence = SKKeyframeSequence(
            keyframeValues: [randomColor],
            times: [0]
        )
        
        return sequence
    }
}
