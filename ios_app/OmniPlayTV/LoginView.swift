import SwiftUI

struct LoginView: View {
    @State private var username: String = ""
    @State private var password: String = ""
    @State private var isLoading: Bool = false
    @State private var errorMsg: String = ""

    var body: some View {
        ZStack {
            Image("hero_bg")
                .resizable()
                .scaledToFill()
                .ignoresSafeArea()
                .overlay(
                    LinearGradient(
                        colors: [Color(red: 0.02, green: 0.03, blue: 0.06).opacity(0.92), Color(red: 0.02, green: 0.03, blue: 0.06).opacity(0.45)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )

            HStack(spacing: 24) {
                // Esquerda: Card de Login compacto estilo Android
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 6) {
                            Text("OmniPlay")
                                .font(.system(size: 24, weight: .black))
                                .foregroundStyle(.white)
                            Text("TV")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.red)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.red.opacity(0.2))
                                .clipShape(Capsule())
                        }

                        Text("Acesse sua conta para assistir")
                            .font(.caption)
                            .foregroundStyle(.gray)

                        TextField("Usuário", text: $username)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(.subheadline)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(Color.white.opacity(0.09))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.cyan.opacity(0.4), lineWidth: 1))

                        SecureField("Senha", text: $password)
                            .font(.subheadline)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(Color.white.opacity(0.09))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.cyan.opacity(0.4), lineWidth: 1))

                        if !errorMsg.isEmpty {
                            Text(errorMsg)
                                .font(.caption.bold())
                                .foregroundStyle(.red)
                        }

                        Button {
                            doLogin()
                        } label: {
                            HStack {
                                if isLoading { ProgressView().tint(.white) }
                                Text(isLoading ? "Entrando..." : "Entrar")
                                    .font(.subheadline.bold())
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(LinearGradient(colors: [.red, Color(red: 0.72, green: 0.1, blue: 0.1)], startPoint: .leading, endPoint: .trailing))
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                        }
                        .disabled(isLoading)
                    }
                    .padding(18)
                    .background(Color(red: 0.05, green: 0.07, blue: 0.13).opacity(0.9))
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.cyan.opacity(0.35), lineWidth: 1))
                }
                .frame(maxWidth: 340)

                // Direita: Família do Joca no sofá
                Image("joca_login_sofa")
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .shadow(color: Color.black.opacity(0.6), radius: 16)
                    .frame(maxWidth: .infinity, maxHeight: 300)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 16)
        }
    }

    private func doLogin() {
        let u = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let p = password.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !u.isEmpty, !p.isEmpty else {
            errorMsg = "Preencha usuário e senha."
            return
        }
        isLoading = true
        errorMsg = ""
        Task {
            do {
                let res = try await ApiService.shared.login(username: u, password: p)
                PlaybackStore.shared.saveCredentials(user: u, pass: p, dns: res.dns, venc: res.venc, renew: res.renewUrl)
            } catch {
                errorMsg = error.localizedDescription
            }
            isLoading = false
        }
    }
}
