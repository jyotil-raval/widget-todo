import SwiftUI

struct AuthView: View {
    @EnvironmentObject private var authService: AuthService
    @State private var email = ""
    @FocusState private var emailFieldFocused: Bool

    private var trimmedEmail: String {
        email.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(spacing: 28) {
            Spacer()

            VStack(spacing: 8) {
                Image(systemName: "checklist")
                    .font(.system(size: 40))
                    .foregroundStyle(Color.accent)
                Text("widget-todo")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Color.ink)
            }

            if authService.magicLinkSent {
                VStack(spacing: 6) {
                    Image(systemName: "envelope.badge.fill")
                        .font(.title)
                        .foregroundStyle(Color.accent)
                    Text("Check your email")
                        .font(.headline)
                        .foregroundStyle(Color.ink)
                    Text("We sent a magic link to \(trimmedEmail). Tap it to sign in.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 32)
            } else {
                VStack(spacing: 14) {
                    TextField("Email", text: $email)
                        .font(.body)
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($emailFieldFocused)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        .background(Color.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .submitLabel(.send)
                        .onSubmit(sendMagicLink)

                    if let errorMessage = authService.errorMessage {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                    }

                    Button(action: sendMagicLink) {
                        if authService.isSendingMagicLink {
                            ProgressView()
                                .tint(.white)
                                .frame(maxWidth: .infinity)
                        } else {
                            Text("Send Magic Link")
                                .font(.body.weight(.semibold))
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.accent)
                    .controlSize(.large)
                    .disabled(trimmedEmail.isEmpty || authService.isSendingMagicLink)
                }
                .padding(.horizontal, 32)
            }

            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.background)
        .onAppear { emailFieldFocused = true }
    }

    private func sendMagicLink() {
        guard !trimmedEmail.isEmpty else { return }
        emailFieldFocused = false
        Task { await authService.sendMagicLink(email: trimmedEmail) }
    }
}
