import SwiftUI

struct GBLogo: View {
    var size: CGFloat = 112

    var body: some View {
        ZStack {
            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: size, height: size)
                .overlay(Circle().strokeBorder(.white.opacity(0.18), lineWidth: 1))

            ZStack {
                Image(systemName: "flame.fill")
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(GBTheme.primary)

                Image(systemName: "drop.fill")
                    .font(.system(size: size * 0.20, weight: .semibold))
                    .foregroundStyle(GBTheme.accentPink)
                    .offset(y: size * 0.18)
                    .opacity(0.95)
            }
            .symbolRenderingMode(.monochrome)
        }
    }
}

#Preview {
    GBLogo(size: 120)
        .padding()
        .background(Color(.systemBackground))
}

