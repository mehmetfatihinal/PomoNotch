#!/usr/bin/env swift
import AppKit
import SwiftUI

/// Renders a crisp 1024x1024 macOS Tahoe Liquid Glass AppIcon for PomoNotch.
struct PomoNotchIconView: View {
    var body: some View {
        ZStack {
            let squircle = RoundedRectangle(cornerRadius: 186, style: .continuous)

            ZStack {
                // Deep obsidian Tahoe dark glass backdrop
                LinearGradient(
                    stops: [
                        .init(color: Color(red: 0.08, green: 0.05, blue: 0.08), location: 0.0),
                        .init(color: Color(red: 0.13, green: 0.07, blue: 0.10), location: 0.55),
                        .init(color: Color(red: 0.05, green: 0.04, blue: 0.07), location: 1.0)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                // Ambient coral-crimson & warm amber Liquid Glass glow orbs
                RadialGradient(
                    colors: [
                        Color(red: 1.00, green: 0.36, blue: 0.28).opacity(0.46),
                        Color(red: 1.00, green: 0.36, blue: 0.28).opacity(0.0)
                    ],
                    center: UnitPoint(x: 0.30, y: 0.42),
                    startRadius: 20,
                    endRadius: 370
                )

                RadialGradient(
                    colors: [
                        Color(red: 0.24, green: 0.85, blue: 0.58).opacity(0.26),
                        Color(red: 0.24, green: 0.85, blue: 0.58).opacity(0.0)
                    ],
                    center: UnitPoint(x: 0.78, y: 0.78),
                    startRadius: 10,
                    endRadius: 300
                )

                // Top specular glass sheen
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.18),
                        Color.white.opacity(0.04),
                        Color.clear
                    ],
                    startPoint: .top,
                    endPoint: .center
                )

                // Top MacBook Notch silhouette echoing AgentNotch harmony
                VStack(spacing: 0) {
                    ZStack {
                        UnevenRoundedRectangle(
                            topLeadingRadius: 0,
                            bottomLeadingRadius: 48,
                            bottomTrailingRadius: 48,
                            topTrailingRadius: 0,
                            style: .continuous
                        )
                        .fill(Color.black)
                        .frame(width: 470, height: 116)
                        .shadow(color: Color.black.opacity(0.55), radius: 22, y: 12)

                        HStack {
                            Circle()
                                .stroke(Color(red: 1.0, green: 0.42, blue: 0.34), lineWidth: 10)
                                .frame(width: 40, height: 40)
                                .shadow(color: Color(red: 1.0, green: 0.42, blue: 0.34).opacity(0.75), radius: 10)

                            Spacer()

                            Circle()
                                .fill(Color(red: 0.09, green: 0.11, blue: 0.16))
                                .frame(width: 28, height: 28)
                                .overlay(
                                    Circle()
                                        .fill(Color(red: 0.30, green: 0.48, blue: 0.85).opacity(0.50))
                                        .frame(width: 11, height: 11)
                                )

                            Spacer()

                            Capsule(style: .continuous)
                                .fill(Color(red: 1.0, green: 0.42, blue: 0.34))
                                .frame(width: 78, height: 22)
                                .shadow(color: Color(red: 1.0, green: 0.42, blue: 0.34).opacity(0.65), radius: 10)
                        }
                        .padding(.horizontal, 46)
                        .frame(width: 470, height: 116)
                    }
                    Spacer()
                }

                // Central Liquid Glass Pomodoro ring gauge
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.06))
                        .frame(width: 452, height: 452)
                        .overlay(
                            Circle()
                                .stroke(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.32), Color.white.opacity(0.05)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    lineWidth: 4
                                )
                        )

                    Circle()
                        .stroke(Color.white.opacity(0.11), style: StrokeStyle(lineWidth: 42, lineCap: .round))
                        .frame(width: 344, height: 344)

                    Circle()
                        .trim(from: 0.0, to: 0.72)
                        .stroke(
                            LinearGradient(
                                stops: [
                                    .init(color: Color(red: 1.00, green: 0.34, blue: 0.30), location: 0.0),
                                    .init(color: Color(red: 1.00, green: 0.56, blue: 0.24), location: 0.55),
                                    .init(color: Color(red: 0.24, green: 0.86, blue: 0.58), location: 1.0)
                                ],
                                startPoint: .topTrailing,
                                endPoint: .bottomLeading
                            ),
                            style: StrokeStyle(lineWidth: 42, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: 344, height: 344)
                        .shadow(color: Color(red: 1.00, green: 0.42, blue: 0.30).opacity(0.55), radius: 24)

                    Image(systemName: "timer")
                        .font(.system(size: 148, weight: .semibold))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.white, Color(red: 1.0, green: 0.84, blue: 0.78)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .shadow(color: Color(red: 1.0, green: 0.48, blue: 0.34).opacity(0.55), radius: 18)
                }
                .offset(y: 66)
            }
            .frame(width: 824, height: 824)
            .clipShape(squircle)
            .overlay(
                squircle
                    .stroke(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.42),
                                Color.white.opacity(0.12),
                                Color.white.opacity(0.04),
                                Color.white.opacity(0.20)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 6
                    )
                    .frame(width: 824, height: 824)
            )
            .shadow(color: Color.black.opacity(0.38), radius: 36, y: 24)
        }
        .frame(width: 1024, height: 1024)
    }
}

@MainActor
func generateIcon() {
    guard CommandLine.arguments.count >= 2 else {
        fputs("Usage: generate-icon.swift <output-png-path>\n", stderr)
        exit(1)
    }
    let outPath = CommandLine.arguments[1]
    let renderer = ImageRenderer(content: PomoNotchIconView())
    renderer.scale = 1.0
    guard let cgImage = renderer.cgImage else {
        fputs("Failed to render icon CGImage\n", stderr)
        exit(1)
    }
    let rep = NSBitmapImageRep(cgImage: cgImage)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        fputs("Failed to encode PNG\n", stderr)
        exit(1)
    }
    do {
        try data.write(to: URL(fileURLWithPath: outPath))
        print("Rendered 1024x1024 icon to \(outPath)")
    } catch {
        fputs("Write error: \(error)\n", stderr)
        exit(1)
    }
}

MainActor.assumeIsolated {
    generateIcon()
}
