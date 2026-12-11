import SwiftUI

struct LoginView: View {
    @State private var username: String = ""
    @State private var password: String = ""
    @State private var isLoading: Bool = false
    @State private var errorMsg: String = ""

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.02, green: 0.03, blue: 0.06), Color(red: 0.06, green: 0.09, blue: 0.16)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 20) {
                    Image("joca_mascote")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 150)
                        .shadow(color: Color.red.opacity(0.45), radius: 20)
                        .padding(.top, 24)

                    HStack(spacing: 6) {
                        Text("OmniPlay")
                            .font(.system(size: 30, weight: .black))
                            .foregroundStyle(.white)
                        Text("TV")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Color.red)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.red.opacity(0.18))
                            .clipShape(Capsule())
                    }

                    Text("Entre com sua conta para assistir no iPhone")
                        .font(.subheadline)
                        .foregroundStyle(.gray)

                    VStack(spacing: 14) {
                        TextField("Usuário", text: $username)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding()
                            .background(Color.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.cyan.opacity(0.35), lineWidth: 1)
                            )

                        SecureField("Senha", text: $password)
                            .padding()
                            .background(Color.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.cyan.opacity(0.35), lineWidth: 1)
                            )

                        if !errorMsg.isEmpty {
                            Text(errorMsg)
                                .font(.footnote.bold())
                                .foregroundStyle(.red)
                                .multilineTextAlignment(.center)
                        }

                        Button {
                            doLogin()
                        } label: {
                            HStack {
                                if isLoading {
                                    ProgressView().tint(.white)
                                }
                                Text(isLoading ? "Entrando..." : "Entrar")
                                    .font(.headline.bold())
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                LinearGradient(colors: [.red, Color(red: 0.72, green: 0.1, blue: 0.1)], startPoint: .leading, endPoint: .trailing)
                            )
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                        }
                        .disabled(isLoading)
                    }
                    .padding(20)
                    .background(Color.white.opacity(0.04))
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20)
                            .stroke(Color.cyan.opacity(0.25), lineWidth: 1)
                    )
                    .padding(.horizontal, 20)
                }
                .padding(.bottom, 40)
            }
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

