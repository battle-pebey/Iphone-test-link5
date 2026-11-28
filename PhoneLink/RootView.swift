import SwiftUI

/// Strips "http://", ports and paths so "http://192.168.1.20:8080/" becomes "192.168.1.20".
func cleanHost(_ s: String) -> String {
    var t = s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    for p in ["https://", "http://"] where t.hasPrefix(p) { t.removeFirst(p.count) }
    if let i = t.firstIndex(where: { $0 == "/" || $0 == ":" }) { t = String(t[..<i]) }
    return t
}

struct RootView: View {
    @AppStorage("pcHost") private var host = ""
    @State private var changing = false

    var body: some View {
        ZStack {
            Color(red: 0.055, green: 0.063, blue: 0.075).ignoresSafeArea()
            if host.isEmpty || changing {
                SetupView(host: $host, changing: $changing)
            } else if let url = URL(string: "https://\(host):8443/") {
                PhoneLinkWeb(url: url, onChangePC: { changing = true })
                    .ignoresSafeArea()
            }
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }   // keep the screen awake while driving
    }
}

struct SetupView: View {
    @Binding var host: String
    @Binding var changing: Bool
    @State private var draft = ""

    var body: some View {
        HStack(spacing: 36) {
            VStack(spacing: 10) {
                Image(systemName: "steeringwheel")
                    .font(.system(size: 56)).foregroundColor(.white)
                Text("PhoneLink").font(.title.bold()).foregroundColor(.white)
                Text("Enter your PC's address.\nIt is shown in the PhoneLink window on your PC under the QR code.")
                    .font(.footnote).foregroundColor(.gray).multilineTextAlignment(.center)
            }
            VStack(spacing: 12) {
                TextField("192.168.1.20", text: $draft)
                    .keyboardType(.numbersAndPunctuation)
                    .autocorrectionDisabled().textInputAutocapitalization(.never)
                    .padding(14)
                    .background(Color(white: 0.12)).cornerRadius(12)
                    .foregroundColor(.white)
                Button {
                    let h = cleanHost(draft)
                    if !h.isEmpty { host = h; changing = false }
                } label: {
                    Text("Connect").font(.headline).frame(maxWidth: .infinity).padding(14)
                        .background(Color(red: 0.18, green: 0.42, blue: 1)).foregroundColor(.white).cornerRadius(14)
                }
                if changing && !host.isEmpty {
                    Button("Cancel") { changing = false }.foregroundColor(.gray)
                }
            }
            .frame(maxWidth: 300)
        }
        .padding(30)
        .onAppear { draft = host }
    }
}
