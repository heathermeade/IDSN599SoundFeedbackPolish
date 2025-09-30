//
//  ContentView.swift
//  SoundFeedback
//
//  Created by Heather Meade on 9/29/25.
//

import SwiftUI
import CoreLocation
import Synchronization
import Foundation
import AVFoundation
import Foundation
import FoundationModels

struct ContentView: View {
    private var modelData = ModelData.shared
    @State var flip = false
    @AppStorage("userName") private var userName: String = ""
    @AppStorage("hasOnboarded") private var hasOnboarded: Bool = false
    
    init() {
        UserDefaults.standard.removeObject(forKey: "userName")
        UserDefaults.standard.removeObject(forKey: "hasOnboarded")
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                Text("\(userName), where would you like to go today?")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.gray)
                LazyVStack(alignment: .center, spacing: 20) {
                    ForEach(ModelData.landmarks) { landmark in
                        NavigationLink(destination: LandmarkDetailView(landmark: landmark)) {
                            LandmarkListItemView(landmark: landmark)
                                .frame(height: 200)
                        }
                        .simultaneousGesture(TapGesture().onEnded {
                            let generator = UINotificationFeedbackGenerator()
                            generator.notificationOccurred(.success)
                        })
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }
            .navigationTitle("")
            .padding(.top, 20)
        }
        .sheet(isPresented: .constant(!hasOnboarded)) {
            WelcomeSheet()
        }
    }
}

struct WelcomeSheet: View {
    @AppStorage("userName") private var userName: String = ""
    @AppStorage("hasOnboarded") private var hasOnboarded: Bool = false
    @Environment(\.dismiss) var dismiss
    var body : some View {
        VStack {
            Text("Welcome")
                .font(.title)
                .fontWeight(.bold)
                .foregroundColor(.gray)
            TextField("Enter your name", text: $userName)
                .padding(.horizontal, 40.0)
                .padding(.top, 40.0)
                .textFieldStyle(.roundedBorder)
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
            Button(action: { dismiss()
            hasOnboarded = true}) {
                Text("Submit")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(.gray.opacity(0.3))
                    )}
            .padding(.horizontal, 40.0)
            .padding(.top, 40.0)
        }
    }
}

struct LandmarkListItemView: View {
    let landmark: Landmark

    var body: some View {
        Image(landmark.thumbnailImageName)
            .resizable()
            .overlay {
                RoundedRectangle(cornerRadius: 15)
                            .fill(.black.opacity(0.3))
            }
            .overlay(alignment: .bottomLeading) {
                Text(landmark.name)
                    .font(.title2)
                    .foregroundColor(.white)
                    .bold()
                    .padding()
            }
            .cornerRadius(15.0)
            .clipped()
    }
}

struct LandmarkDetailView: View {
    
    let landmark: Landmark
    @State private var hueOffset: Double = 0.0
    @State private var audioPlayer: AVAudioPlayer?
    @State private var isPlaying = false
    @State private var requestedItinerary: Bool = false
    @State private var songs: [String] = []
    @State private var loading = false
    @State private var errorText: String? = nil
    @State private var isShowingAlert = false
    @State private var alertMessage: String = ""
    @State private var playlistText: String = ""
    
    var model = SystemLanguageModel.default
    
    var body: some View {
        ZStack {
            landmark.gradient.opacity(0.4).ignoresSafeArea()
            VStack{
                Button {
                    if let player = audioPlayer {
                        if player.isPlaying {
                            player.pause()
                            isPlaying = false
                        } else {
                            player.play()
                            isPlaying = true
                        }
                    } else {
                        if let url = Bundle.main.url(forResource: landmark.music, withExtension: "mp3") {
                            do {
                                let newPlayer = try AVAudioPlayer(contentsOf: url)
                                newPlayer.prepareToPlay()
                                newPlayer.play()
                                audioPlayer = newPlayer
                                isPlaying = true
                            } catch {
                                print("Error initializing audio player:", error)
                            }
                        } else {
                            print("Audio file not found")
                        }
                    }
                } label: {
                    Image(systemName: isPlaying ? "pause.circle" : "play.circle")
                        .font(.system(size: 60))
                        .foregroundColor(.gray)
                }
                .padding()
                ScrollView{
                    Text(landmark.shortDescription)
                        .font(.title3)
                        .multilineTextAlignment(.center)
                        .foregroundColor(.black)
                }
                
                Button("Generate Playlist"){
                    generatePlaylist()
                }
                .padding()
                .background(Color.gray.opacity(0.2))
                .foregroundStyle(Color.white)
                .cornerRadius(10)
                if !playlistText.isEmpty {
                    ScrollView {
                        Text(playlistText)
                            .font(.body)
                            .multilineTextAlignment(.leading)
                            .padding()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.ultraThinMaterial)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .padding()
                    }
                }
            }
            .alert("Notice", isPresented: $isShowingAlert, actions: {
                Button("OK") { isShowingAlert = false }
            }, message: {
                Text(alertMessage)
            })
        }

    }
    func generatePlaylist() {
        switch model.availability {
        case .available:
            Task {
                do {
                    let instructions = """
                            Suggest five chill songs for the person to study to. Make sure they naturally bind to the theme of the chosen location, \(landmark.name), and the description of the location, \(landmark.description).
                            """
                    let session = LanguageModelSession(instructions: instructions)
                    let response = try await session.respond(to: "Make a playlist")
                    playlistText = response.content
                } catch {
                    alertMessage = "Failed to generate playlist: \(error.localizedDescription)"
                    isShowingAlert = true
                }
            }
            
        case .unavailable(.deviceNotEligible):
            alertMessage = "Your device is not eligible for this feature."
            isShowingAlert = true
            
        case .unavailable(.appleIntelligenceNotEnabled):
            alertMessage = "Turn on Apple Intelligence to use this feature."
            isShowingAlert = true
            
        case .unavailable(.modelNotReady):
            alertMessage = "This model is not ready."
            isShowingAlert = true
            
        case .unavailable(let other):
            alertMessage = "Model unavailable: \(other)"
            isShowingAlert = true
        }
    }
}

struct Landmark: Hashable, Codable, Identifiable {
    var id: Int
    var name: String
    var shortDescription: String
    var description: String
    var color: [String]?
    var music: String
    
    var backgroundImageName: String {
        return "\(id)"
    }
    
    var thumbnailImageName: String {
        return "\(id)-thumb"
    }
    
    var gradient: LinearGradient {
        let uiColors = (color ?? ["#cccccc", "#888888", "#cccccc"]).compactMap {  Color(hex: $0) }
        return LinearGradient(colors: uiColors, startPoint: .top, endPoint: .bottom)
    }
    
}

extension Color {
    init?(hex: String) {
        var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        hexSanitized = hexSanitized.replacingOccurrences(of: "#", with: "")

        var rgb: UInt64 = 0
        guard Scanner(string: hexSanitized).scanHexInt64(&rgb) else { return nil }

        let r, g, b: Double
        let a: Double

        switch hexSanitized.count {
        case 6: // RRGGBB
            r = Double((rgb & 0xFF0000) >> 16) / 255
            g = Double((rgb & 0x00FF00) >> 8) / 255
            b = Double(rgb & 0x0000FF) / 255
            a = 1.0
        case 8: // RRGGBBAA
            r = Double((rgb & 0xFF000000) >> 24) / 255
            g = Double((rgb & 0x00FF0000) >> 16) / 255
            b = Double((rgb & 0x0000FF00) >> 8) / 255
            a = Double(rgb & 0x000000FF) / 255
        default:
            return nil
        }

        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}

@Observable
class ModelData {
    @MainActor
    static let shared = ModelData()
    nonisolated static let landmarks: [Landmark] = parseLandmarks(fileName: "landmarkData.json")
    nonisolated static var landmarkNames: [String] {
        landmarks.map(\.name)
    }
    
    static func parseLandmarks(fileName: String) -> [Landmark] {
        guard let file = Bundle.main.url(forResource: fileName, withExtension: nil) else {
            fatalError("Couldn't find \(fileName) in main bundle.")
        }

        do {
            let data: Data = try Data(contentsOf: file)
            let decoder = JSONDecoder()
            return try decoder.decode([Landmark].self, from: data)
        } catch {
            fatalError("Couldn't parse \(fileName):\n\(error)")
        }
    }
}

#Preview {
    ContentView()
}
