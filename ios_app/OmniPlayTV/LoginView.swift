import SwiftUI

struct LoginView: View {
    @State private var username: String = ""
    @State private var password: String = ""
    @State private var isLoading: Bool = false
    @State private var errorMsg: String = ""

    private var neonStroke: LinearGradient {
        LinearGradient(
            colors: [Color.cyan, Color.purple.opacity(0.8), Color.red],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    var body: some View {
        ZStack(alignment: .leading) {
            // Fundo full-bleed com a Família do Joca no sofá na direita (igual ao Android)
            GeometryReader { geo in
                Image("joca_login_sofa")
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width * 0.72, height: geo.size.height)
                    .clipped()
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .background(Color(red: 0.02, green: 0.03, blue: 0.06))
            .ignoresSafeArea()
            .overlay(
                LinearGradient(
                    colors: [
                        Color(red: 0.02, green: 0.03, blue: 0.06),
                        Color(red: 0.02, green: 0.03, blue: 0.06).opacity(0.95),
                        Color(red: 0.02, green: 0.03, blue: 0.06).opacity(0.35),
                        Color.clear
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .ignoresSafeArea()
            )

            // Coluna Esquerda: Marca OmniPlay TV + Card Neon Glass
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(LinearGradient(colors: [.red, Color(red: 0.7, green: 0.08, blue: 0.12)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 28, height: 28)
                        .overlay(
                            Image(systemName: "play.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.white)
                        )
                        .shadow(color: .red.opacity(0.6), radius: 8)

                    HStack(spacing: 0) {
                        Text("Omni")
                            .font(.system(size: 22, weight: .black))
                            .foregroundStyle(.white)
                        Text("Play")
                            .font(.system(size: 22, weight: .black))
                            .foregroundStyle(.red)
                    }

                    Text("TV")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color.red.opacity(0.9))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.red.opacity(0.15))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color.red.opacity(0.45), lineWidth: 1))
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Bem-vindo de volta")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)

                    Text("Entre com seu acesso IPTV")
                        .font(.system(size: 11))
                        .foregroundStyle(.gray)
                        .padding(.bottom, 2)

                    HStack(spacing: 8) {
                        Image(systemName: "person.fill")
                            .font(.caption)
                            .foregroundStyle(.cyan)
                        TextField("Usuário", text: $username)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(.subheadline)
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Color(red: 0.06, green: 0.09, blue: 0.16).opacity(0.9))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(neonStroke, lineWidth: 1.4))

                    HStack(spacing: 8) {
                        Image(systemName: "lock.fill")
                            .font(.caption)
                            .foregroundStyle(.yellow)
                        SecureField("Senha", text: $password)
                            .font(.subheadline)
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Color(red: 0.06, green: 0.09, blue: 0.16).opacity(0.9))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(neonStroke, lineWidth: 1.4))

                    if !errorMsg.isEmpty {
                        Text(errorMsg)
                            .font(.caption2.bold())
                            .foregroundStyle(.red)
                    }

                    Button {
                        doLogin()
                    } label: {
                        HStack(spacing: 6) {
                            if isLoading { ProgressView().tint(.white) }
                            Image(systemName: "play.fill").font(.caption)
                            Text(isLoading ? "Entrando..." : "Entrar Agora")
                                .font(.subheadline.bold())
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            LinearGradient(colors: [Color(red: 0.95, green: 0.22, blue: 0.22), Color(red: 0.72, green: 0.08, blue: 0.1)], startPoint: .leading, endPoint: .trailing)
                        )
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color.cyan.opacity(0.65), lineWidth: 1.5))
                        .shadow(color: Color.red.opacity(0.45), radius: 10)
                    }
                    .disabled(isLoading)
                    .padding(.top, 2)

                    Text("v1.0.80 • Conectado à nuvem")
                        .font(.system(size: 10))
                        .foregroundStyle(.gray)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 2)
                }
                .padding(16)
                .frame(width: 340)
                .background(Color(red: 0.04, green: 0.07, blue: 0.14).opacity(0.88))
                .clipShape(RoundedRectangle(cornerRadius: 18))
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(neonStroke, lineWidth: 1.8))
                .shadow(color: Color.cyan.opacity(0.25), radius: 14)
            }
            .padding(.leading, 28)
            .padding(.vertical, 10)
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
