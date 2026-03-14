import SwiftUI

struct LoginView: View {
    @Environment(SessionManager.self) private var session
    @State private var email = ""
    @State private var password = ""
    @State private var showPassword = false
    @FocusState private var focusedField: Field?

    enum Field { case email, password }

    var body: some View {
        ZStack {
            // Background gradient
            LinearGradient(
                colors: [Color(hex: "0E4D92"), Color(hex: "1976D2"), Color(hex: "42A5F5")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                // Logo + branding
                VStack(spacing: 12) {
                    Image(systemName: "stethoscope.circle.fill")
                        .font(.system(size: 72))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.2), radius: 8, y: 4)

                    Text("SehatSetu")
                        .font(.largeTitle.bold())
                        .foregroundStyle(.white)

                    Text("Doctor Consultation Capture")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.85))
                        .tracking(0.5)
                }
                .padding(.bottom, 48)

                // Card
                VStack(spacing: 20) {
                    Text("Sign in to continue")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    // Email field
                    VStack(alignment: .leading, spacing: 6) {
                        Label("Email", systemImage: "envelope")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        TextField("doctor@hospital.com", text: $email)
                            .textContentType(.emailAddress)
                            .keyboardType(.emailAddress)
                            .autocorrectionDisabled()
                            .autocapitalization(.none)
                            .focused($focusedField, equals: .email)
                            .padding(14)
                            .background(Color(.systemGray6))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .onSubmit { focusedField = .password }
                    }

                    // Password field
                    VStack(alignment: .leading, spacing: 6) {
                        Label("Password", systemImage: "lock")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        HStack {
                            Group {
                                if showPassword {
                                    TextField("••••••••", text: $password)
                                } else {
                                    SecureField("••••••••", text: $password)
                                }
                            }
                            .textContentType(.password)
                            .focused($focusedField, equals: .password)
                            .onSubmit { Task { await session.signIn(email: email, password: password) } }

                            Button {
                                showPassword.toggle()
                            } label: {
                                Image(systemName: showPassword ? "eye.slash" : "eye")
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(14)
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    // Error
                    if let error = session.authError {
                        HStack {
                            Image(systemName: "exclamationmark.triangle.fill")
                            Text(error)
                                .font(.caption)
                        }
                        .foregroundStyle(.red)
                        .padding(12)
                        .background(Color.red.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .transition(.opacity)
                    }

                    // Sign in button
                    SSButton(
                        title: "Sign In",
                        icon: "arrow.right.circle.fill",
                        style: .primary,
                        isLoading: session.isLoading
                    ) {
                        Task { await session.signIn(email: email, password: password) }
                    }
                    .disabled(email.isEmpty || password.isEmpty)

                    Button {
                        Task { await session.signInWithDemoAccount() }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "person.badge.key.fill")
                            Text("Use Demo Login")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .foregroundStyle(.white)
                        .background(Color.black.opacity(0.18))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)

                    // Footer
                    Text("SehatSetu v1.0 · Clinical Staff Only · Demo mode available")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(28)
                .background(.regularMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 24))
                .shadow(color: .black.opacity(0.15), radius: 24, y: 8)
                .padding(.horizontal, 24)

                Spacer()
                Spacer()
            }
        }
        .animation(.easeInOut(duration: 0.2), value: session.authError)
    }
}

// MARK: - Color hex init
extension Color {
    init(hex: String) {
        let scanner = Scanner(string: hex)
        var rgb: UInt64 = 0
        scanner.scanHexInt64(&rgb)
        let r = Double((rgb >> 16) & 0xFF) / 255
        let g = Double((rgb >> 8) & 0xFF) / 255
        let b = Double(rgb & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}

#Preview {
    LoginView()
        .environment(SessionManager())
}
