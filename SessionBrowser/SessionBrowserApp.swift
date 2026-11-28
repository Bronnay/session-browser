import SwiftUI
import WebKit

@main struct SessionBrowserApp: App {
    var body: some Scene { WindowGroup { BrowserScreen() } }
}

final class BrowserModel: ObservableObject {
    @Published var webView: WKWebView
    @Published var address = "https://example.com"
    @Published var temporary = false
    init() { webView = WKWebView(frame: .zero); navigate() }
    func navigate() {
        let input = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: input.contains("://") ? input : "https://" + input),
              ["http", "https"].contains(url.scheme ?? ""), url.host != nil else { return }
        webView.load(URLRequest(url: url))
    }
    func fresh() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        webView = WKWebView(frame: .zero, configuration: config)
        temporary = true
        navigate()
    }
    func regular() {
        webView = WKWebView(frame: .zero)
        temporary = false
        navigate()
    }
    func clear() {
        webView.configuration.websiteDataStore.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast) {}
    }
}
struct WebSurface: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
struct BrowserScreen: View {
    @StateObject private var model = BrowserModel()
    @State private var report = ""
    @State private var showReport = false
    @State private var confirmClear = false
    var body: some View {
        VStack(spacing: 8) {
            HStack {
                TextField("Website", text: $model.address)
                    .keyboardType(.URL).textInputAutocapitalization(.never)
                    .autocorrectionDisabled().onSubmit { model.navigate() }
                    .textFieldStyle(.roundedBorder)
                Button("Go") { model.navigate() }
            }.padding(.horizontal)
            Text(model.temporary ? "Temporary browsing" : "Regular browsing").font(.caption)
            WebSurface(webView: model.webView).id(ObjectIdentifier(model.webView))
            HStack {
                Button { model.webView.goBack() } label: { Image(systemName: "chevron.left") }
                Spacer()
                Button { model.webView.goForward() } label: { Image(systemName: "chevron.right") }
                Spacer()
                Button { model.webView.reload() } label: { Image(systemName: "arrow.clockwise") }
                Spacer()
                Menu {
                    Button("New temporary session") { model.fresh() }
                    Button("Regular session") { model.regular() }
                    Button("Cookie metadata") {
                        model.webView.configuration.websiteDataStore.httpCookieStore.getAllCookies { cookies in
                            DispatchQueue.main.async {
                                let rows = cookies.map { ["name": $0.name, "domain": $0.domain, "path": $0.path, "secure": String($0.isSecure)] }
                                let data = try? JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys])
                                report = data.flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
                                showReport = true
                            }
                        }
                    }
                    Button("Clear website data", role: .destructive) { confirmClear = true }
                } label: { Image(systemName: "ellipsis.circle") }
            }.padding()
        }
        .confirmationDialog("Clear all data in this browser session?", isPresented: $confirmClear) {
            Button("Clear", role: .destructive) { model.clear() }
        }
        .sheet(isPresented: $showReport) {
            NavigationView {
                ScrollView { Text(report).font(.system(.footnote, design: .monospaced)).padding().textSelection(.enabled) }
                    .navigationTitle("Cookie metadata")
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showReport = false } } }
            }
        }
    }
}
