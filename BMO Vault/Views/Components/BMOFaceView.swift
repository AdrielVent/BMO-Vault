import SwiftUI

enum BMOState {
    case idle, searching, downloading, success, error
    case sleeping, glitching, playing
}

struct BMOFaceView: View {
    let state: BMOState
    
    // Animate BMO's face smoothly when states change
    var body: some View {
        VStack {
            switch state {
            case .idle:        
                Text("• ‿ •")
                    .font(.system(size: 40, weight: .black, design: .rounded))
            case .searching:   
                Text("◉ ‿ ◉")
                    .font(.system(size: 40, weight: .black, design: .rounded))
            case .downloading: 
                Text("＾◡＾")
                    .font(.system(size: 40, weight: .black, design: .rounded))
            case .success:     
                Text("≧◡≦")
                    .font(.system(size: 40, weight: .black, design: .rounded))
            case .error:       
                Text("✖ ‿ ✖")
                    .font(.system(size: 40, weight: .black, design: .rounded))
            case .sleeping:
                Text("– ‿ –")
                    .font(.system(size: 40, weight: .black, design: .rounded))
            case .glitching:
                Text("~ ‿ ~")
                    .font(.system(size: 40, weight: .black, design: .rounded))
            case .playing:
                Text("^ ‿ ^")
                    .font(.system(size: 40, weight: .black, design: .rounded))
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.6), value: state)
        .foregroundColor(BMOTheme.bgDark)
        .padding(10)
        .background(BMOTheme.surfaceTeal)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(BMOTheme.bgDark, lineWidth: 3)
        )
    }
}

#Preview {
    VStack(spacing: 20) {
        BMOFaceView(state: .idle)
        BMOFaceView(state: .searching)
        BMOFaceView(state: .downloading)
        BMOFaceView(state: .success)
        BMOFaceView(state: .error)
    }
}
