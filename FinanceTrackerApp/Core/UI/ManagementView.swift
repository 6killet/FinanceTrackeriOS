import SwiftUI

struct ManagementView: View {
    let copy: AppCopy
    let transactions: [Transaction]
    let user: UserProfile

    private var snapshot: ManagementSnapshot {
        ManagementSnapshot.make(transactions: transactions, baseCurrency: user.baseCurrency)
    }

    var body: some View {
        GeometryReader { proxy in
            let topPadding = max(proxy.safeAreaInsets.top + 14, 74)
            let bottomPadding = max(proxy.safeAreaInsets.bottom + 94, 106)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    balanceHeroCard

                    VStack(alignment: .leading, spacing: 10) {
                        sectionHeader(copy.accounts)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 14) {
                                ForEach(snapshot.wallets) { wallet in
                                    walletCard(wallet)
                                }

                                addWalletGhostCard
                            }
                            .padding(.horizontal, 2)
                        }
                    }

                    managementPlaceholderSection(copy.analytics)
                    managementPlaceholderSection(copy.budgets)
                }
                .padding(.horizontal, 18)
                .padding(.top, topPadding)
                .padding(.bottom, bottomPadding)
                .frame(minHeight: proxy.size.height, alignment: .top)
            }
        }
        .background(Color.clear)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(copy.management)
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundStyle(Color.primary.opacity(0.96))

            Text(copy.balance)
                .font(.system(size: 12, weight: .black, design: .rounded))
                .foregroundStyle(Color.primary.opacity(0.42))
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 16, weight: .black, design: .rounded))
            .foregroundStyle(Color.primary.opacity(0.82))
    }

    private var balanceHeroCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(copy.balance.uppercased())
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.74))
                .tracking(0.8)

            Text(snapshot.totalBalanceText)
                .font(.system(size: 42, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text(snapshot.balanceDeltaText)
                .font(.system(size: 18, weight: .black, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.92))
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 22)
        .frame(maxWidth: .infinity, minHeight: 170, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [AppPalette.tealStart.opacity(0.90), AppPalette.purpleEnd.opacity(0.84)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(Color.white.opacity(0.22), lineWidth: 1)
        )
        .shadow(color: AppPalette.teal.opacity(0.16), radius: 18, y: 10)
    }

    private func walletCard(_ wallet: ManagementSnapshot.WalletCard) -> some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .fill(Color.black)

            VStack(spacing: 0) {
                ZStack {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(wallet.topFill)

                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .top) {
                            walletCurrencyCluster(wallet)

                            Spacer(minLength: 0)

                            Button(action: {}) {
                                Image(systemName: "ellipsis")
                                    .font(.system(size: 15, weight: .black))
                                    .foregroundStyle(Color.black.opacity(0.78))
                                    .frame(width: 42, height: 42)
                                    .background(Circle().fill(Color.white.opacity(0.34)))
                            }
                            .buttonStyle(.plain)
                        }

                        Spacer(minLength: 0)

                        Text(wallet.balanceText)
                            .font(.system(size: 34, weight: .black, design: .rounded))
                            .foregroundStyle(Color.black.opacity(0.94))
                            .lineLimit(1)
                            .minimumScaleFactor(0.52)

                        Text(wallet.name.uppercased())
                            .font(.system(size: 10, weight: .black, design: .rounded))
                            .foregroundStyle(Color.black.opacity(0.44))
                            .tracking(0.8)
                            .lineLimit(1)

                        Text(wallet.deltaText)
                            .font(.system(size: 18, weight: .black, design: .rounded))
                            .foregroundStyle(Color.black.opacity(0.80))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 16)
                }
                .frame(height: 170)
                .overlay(alignment: .topLeading) {
                    walletDecorativeDot
                        .offset(x: 12, y: 12)
                }
                .overlay(alignment: .topTrailing) {
                    walletDecorativeDot
                        .offset(x: -12, y: 12)
                }
                .overlay(alignment: .bottomLeading) {
                    walletDecorativeDot
                        .offset(x: 12, y: -12)
                }
                .overlay(alignment: .bottomTrailing) {
                    walletDecorativeDot
                        .offset(x: -12, y: -12)
                }

                HStack(spacing: 0) {
                    walletAction(title: copy.addAccount, systemImage: "plus")

                    Rectangle()
                        .fill(Color.white.opacity(0.12))
                        .frame(width: 1, height: 34)

                    walletAction(title: copy.history, systemImage: "clock.arrow.circlepath")
                }
                .frame(height: 70)
                .background(Color.black)
            }
            .padding(10)
        }
        .frame(width: 230, height: 250)
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        .shadow(color: Color.black.opacity(0.10), radius: 16, y: 8)
    }

    private func walletCurrencyCluster(_ wallet: ManagementSnapshot.WalletCard) -> some View {
        HStack(spacing: -10) {
            ForEach(wallet.currencyBadges.indices, id: \.self) { index in
                let badge = wallet.currencyBadges[index]

                Text(badge)
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundStyle(Color.black.opacity(0.80))
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(Color.white.opacity(0.56)))
                    .overlay(Circle().stroke(Color.black.opacity(0.18), lineWidth: 1.5))
                    .zIndex(Double(wallet.currencyBadges.count - index))
            }
        }
    }

    private var walletDecorativeDot: some View {
        Circle()
            .fill(Color.black.opacity(0.94))
            .frame(width: 8, height: 8)
    }

    private func walletAction(title: String, systemImage: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .black))
            Text(title)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .lineLimit(1)
        }
        .foregroundStyle(.white.opacity(0.92))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var addWalletGhostCard: some View {
        Button(action: {}) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Spacer(minLength: 0)

                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .black))
                        .foregroundStyle(AppPalette.teal)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(Color.white.opacity(0.84)))
                }

                Spacer(minLength: 0)

                Text(copy.addAccount)
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundStyle(Color.primary.opacity(0.78))

                Text(copy.wallets)
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundStyle(Color.primary.opacity(0.42))
            }
            .padding(18)
            .frame(width: 170, height: 250, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Color.white.opacity(0.56))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(style: StrokeStyle(lineWidth: 1.5, dash: [8, 8]))
                    .foregroundStyle(Color.primary.opacity(0.16))
            )
        }
        .buttonStyle(.plain)
    }

    private func managementPlaceholderSection(_ title: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title)

            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.white.opacity(0.56))
                .frame(height: 86)
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(Color.white.opacity(0.72), lineWidth: 1)
                )
        }
    }
}

struct ManagementSnapshot {
    struct WalletCard: Identifiable {
        let id = UUID()
        let name: String
        let currency: String
        let currencyBadges: [String]
        let balanceText: String
        let deltaText: String
        let topFill: Color
    }

    let totalBalanceText: String
    let balanceDeltaText: String
    let deltaTint: Color
    let wallets: [WalletCard]

    static func make(transactions: [Transaction], baseCurrency: String) -> ManagementSnapshot {
        let activeTransactions = transactions.filter { $0.deletedAt == nil }
        let currency = activeTransactions.first?.currency ?? baseCurrency
        let income = activeTransactions.filter { $0.type == .income }.reduce(0) { $0 + $1.amountMinorUnits }
        let expense = activeTransactions.filter { $0.type == .expense }.reduce(0) { $0 + $1.amountMinorUnits }
        let total = income - expense
        let todayDelta = activeTransactions
            .filter { Calendar.current.isDateInToday($0.occurredAt) }
            .reduce(0) { partial, transaction in
                partial + (transaction.type == .income ? transaction.amountMinorUnits : -transaction.amountMinorUnits)
            }

        let totalText = CurrencyFormatter.string(for: max(total, 0), currencyCode: currency)
        let deltaText = signedAmount(todayDelta, currency: currency)

        let wallets: [WalletCard] = [
            WalletCard(
                name: "Main",
                currency: currency,
                currencyBadges: [currency, "USD", "THB", "EUR"],
                balanceText: totalText,
                deltaText: deltaText,
                topFill: AppPalette.greenEnd
            ),
            WalletCard(
                name: "Travel",
                currency: "THB",
                currencyBadges: ["THB", "USD", "EUR"],
                balanceText: CurrencyFormatter.string(for: 184_500, currencyCode: "THB"),
                deltaText: signedAmount(3_200, currency: "THB"),
                topFill: AppPalette.orange.opacity(0.84)
            ),
            WalletCard(
                name: "Savings",
                currency: "EUR",
                currencyBadges: ["EUR", "USD", "THB"],
                balanceText: CurrencyFormatter.string(for: 92_400, currencyCode: "EUR"),
                deltaText: signedAmount(-1_700, currency: "EUR"),
                topFill: AppPalette.tealEnd
            )
        ]

        return ManagementSnapshot(
            totalBalanceText: totalText,
            balanceDeltaText: deltaText,
            deltaTint: todayDelta >= 0 ? Color.black.opacity(0.72) : AppPalette.redStart,
            wallets: wallets
        )
    }

    private static func signedAmount(_ amountMinorUnits: Int, currency: String) -> String {
        let absoluteText = CurrencyFormatter.string(for: abs(amountMinorUnits), currencyCode: currency)
        return "\(amountMinorUnits >= 0 ? "+" : "-")\(absoluteText)"
    }
}
