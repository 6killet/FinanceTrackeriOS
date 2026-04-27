import SwiftUI

struct IguanaMark: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(Color(red: 0.22, green: 0.62, blue: 0.38))

            Circle()
                .fill(Color(red: 0.70, green: 0.92, blue: 0.56))
                .frame(width: 19, height: 19)
                .offset(x: 3, y: 3)

            HStack(spacing: 9) {
                Circle()
                    .fill(Color.black.opacity(0.78))
                    .frame(width: 4, height: 4)
                Circle()
                    .fill(Color.black.opacity(0.78))
                    .frame(width: 4, height: 4)
            }
            .offset(y: -5)

            Circle()
                .fill(Color.black.opacity(0.55))
                .frame(width: 3, height: 3)
                .offset(x: 2, y: 6)

            Triangle()
                .fill(Color(red: 0.18, green: 0.50, blue: 0.31))
                .frame(width: 7, height: 7)
                .offset(x: -3, y: -17)
        }
    }
}

struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
