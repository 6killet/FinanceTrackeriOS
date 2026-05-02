import SwiftUI

struct BigPictureView: View {
    @EnvironmentObject private var environment: AppEnvironment
    let copy: AppCopy
    let transactions: [Transaction]
    let categories: [Category]

    @Namespace private var widgetNamespace
    @State private var widgets = BigPictureWidgetCatalog.defaultItems()
    @State private var boardHeight: CGFloat = 720
    @State private var draggedWidgetID: String?
    @State private var draggedWidgetStartFrame: CGRect = .zero
    @State private var draggedWidgetTranslation: CGSize = .zero
    @State private var draggedHoverTargetID: String?
    @State private var draggedAxisLock: BigPictureDragAxisLock?
    @State private var widgetFrames: [String: CGRect] = [:]
    @State private var resizingWidgetID: String?
    @State private var resizingPreviewSize: BigPictureWidgetSize?
    @State private var resizingTranslation: CGSize = .zero
    @State private var resizingAxisLock: BigPictureResizeAxisLock?
    @State private var coachAnimationTrigger = 0
    @State private var coachTask: Task<Void, Never>?
    @State private var coachOverlayVisible = false
    @State private var coachOverlayTask: Task<Void, Never>?

    init(copy: AppCopy, transactions: [Transaction], categories: [Category]) {
        self.copy = copy
        self.transactions = transactions
        self.categories = categories

        let initialVisibleKinds = BigPictureWidgetCatalog.visibleKinds(
            for: transactions,
            now: Date(),
            pictureLevel: BigPictureWidgetCatalog.pictureLevel(from: transactions)
        )
        let initialStreak = BigPictureWidgetCatalog.currentStreak(from: transactions, now: Date())
        _widgets = State(
            initialValue: BigPictureWidgetCatalog.defaultItems(
                visibleKinds: initialVisibleKinds,
                streakCount: initialStreak
            )
        )
    }

    private var snapshot: BigPictureSnapshot {
        BigPictureSnapshot.make(
            transactions: transactions,
            categories: categories,
            copy: copy,
            now: Date(),
            baseCurrencyCode: environment.userProfile.baseCurrency,
            convertMinorUnits: environment.convertedMinorUnits(_:from:to:)
        )
    }

    private var visibleWidgets: [BigPictureWidgetItem] {
        widgets
            .filter(\.isUnlocked)
            .map { item in
                guard item.id == resizingWidgetID, let resizingPreviewSize else { return item }
                var updated = item
                updated.size = resizingPreviewSize
                return updated
            }
            .sorted { lhs, rhs in
                if lhs.page == rhs.page {
                    return lhs.order < rhs.order
                }
                return lhs.page < rhs.page
            }
    }

    var body: some View {
        GeometryReader { proxy in
            let topPadding = AnalyzeScreenLayout.topPadding(for: proxy.safeAreaInsets.top)
            let bottomPadding = max(proxy.safeAreaInsets.bottom + 162, 188)
            let horizontalPadding = AnalyzeScreenLayout.horizontalPadding
            let spacing: CGFloat = 10
            let boardWidth = proxy.size.width - (horizontalPadding * 2)
            let cellWidth = (boardWidth - spacing) / 2
            let baseCellHeight = max(min(cellWidth * 0.70, 118), 88)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: AnalyzeScreenLayout.menuBottomSpacing) {
                    AnalyzeTopHeader(currentScreen: .overview)

                    BigPictureUIKitBoard(
                        widgets: $widgets,
                        contentHeight: $boardHeight,
                        copy: copy,
                        snapshot: snapshot,
                        spacing: spacing,
                        rowHeight: baseCellHeight
                    )
                    .frame(height: boardHeight)
                    .animation(.spring(response: 0.34, dampingFraction: 0.84), value: visibleWidgets)
                }
                .padding(.horizontal, horizontalPadding)
                .padding(.top, topPadding)
                .padding(.bottom, bottomPadding)
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .allowsHitTesting(isPictureCoachActive == false)
            .overlay {
                if isPictureCoachActive {
                    Color.black.opacity(0.001)
                        .ignoresSafeArea()
                }
            }
            .onDisappear {
                draggedWidgetID = nil
                draggedWidgetStartFrame = .zero
                draggedWidgetTranslation = .zero
                draggedHoverTargetID = nil
                draggedAxisLock = nil
                resizingWidgetID = nil
                resizingPreviewSize = nil
                resizingTranslation = .zero
                resizingAxisLock = nil
                coachTask?.cancel()
                coachOverlayTask?.cancel()
                coachOverlayVisible = false
            }
            .onAppear {
                applyUnlockRules()
                updateCoachTask()
                updateCoachOverlayVisibility()
            }
            .onChange(of: transactions) { _, _ in
                applyUnlockRules()
            }
            .onChange(of: environment.historyCoachPhase) { _, _ in
                updateCoachTask()
                updateCoachOverlayVisibility()
            }
        }
        .background {
            ZStack {
                LinearGradient(
                    colors: [
                        AppPalette.softBackgroundTop,
                        AppPalette.softBackgroundMid,
                        AppPalette.softBackgroundBottom
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                Circle()
                    .fill(AppPalette.backgroundBlueSpot.opacity(0.10))
                    .frame(width: 320, height: 320)
                    .blur(radius: 56)
                    .offset(x: -145, y: -230)

                Circle()
                    .fill(AppPalette.backgroundPurpleSpot.opacity(0.10))
                    .frame(width: 340, height: 340)
                    .blur(radius: 60)
                    .offset(x: 155, y: 330)
            }
            .ignoresSafeArea()
        }
        .overlay {
            if isPictureCoachActive && coachOverlayVisible {
                GeometryReader { proxy in
                    IgguCoachOverlayCard(
                        text: environment.copy.historyCoachPictureIntroMessage,
                        animationTrigger: coachAnimationTrigger,
                        copy: copy,
                        textSize: 19,
                        millisecondsPerCharacter: 70
                    )
                    .padding(.horizontal, 18)
                    .padding(.top, max(proxy.safeAreaInsets.top + 118, 140))
                }
                .animation(.spring(response: 0.46, dampingFraction: 0.86), value: environment.historyCoachPhase)
            }
        }
    }

    private var isPictureCoachActive: Bool {
        environment.historyCoachPhase == .pictureIntro
    }

    private func updateCoachTask() {
        coachTask?.cancel()

        guard environment.historyCoachPhase == .pictureIntro else { return }
        coachAnimationTrigger += 1
        let message = environment.copy.historyCoachPictureIntroMessage

        coachTask = Task {
            let delay = UInt64(message.count) * 70 + 1_000
            try? await Task.sleep(nanoseconds: delay * 1_000_000)
            guard Task.isCancelled == false else { return }

            await MainActor.run {
                environment.finishHistoryCoach()
            }
        }
    }

    private func updateCoachOverlayVisibility() {
        coachOverlayTask?.cancel()

        guard isPictureCoachActive else {
            withAnimation(.easeOut(duration: 0.18)) {
                coachOverlayVisible = false
            }
            return
        }

        guard coachOverlayVisible == false else { return }

        coachOverlayTask = Task {
            try? await Task.sleep(nanoseconds: 100_000_000)
            guard Task.isCancelled == false else { return }

            await MainActor.run {
                withAnimation(.spring(response: 0.46, dampingFraction: 0.86)) {
                    coachOverlayVisible = true
                }
            }
        }
    }

    private func applyUnlockRules() {
        let streakCount = BigPictureWidgetCatalog.currentStreak(from: transactions, now: Date())
        let visibleKinds = BigPictureWidgetCatalog.visibleKinds(
            for: transactions,
            now: Date(),
            pictureLevel: environment.container.transactionStore.streak().pictureLevel
        )
        widgets = BigPictureWidgetCatalog.defaultItems(
            visibleKinds: visibleKinds,
            streakCount: streakCount
        )
    }

    @ViewBuilder
    private func widgetContent(
        for widget: BigPictureWidgetItem,
        cellHeight: CGFloat
    ) -> some View {
        switch widget.kind {
        case .character:
            BigPictureCharacterWidget(snapshot: snapshot, copy: copy, size: widget.size)
        case .monthCashFlow:
            BigPictureMonthCashFlowWidget(snapshot: snapshot, copy: copy, size: widget.size)
        case .burnRate:
            BigPictureValueWidget(
                title: copy.disciplineTitle,
                value: snapshot.disciplineValue,
                detail: snapshot.disciplineText,
                background: snapshot.disciplineBackground,
                foreground: snapshot.disciplineForeground,
                style: .glass,
                size: widget.size
            )
        case .spendToday:
            BigPictureValueWidget(
                title: copy.spendTodayTitle,
                value: snapshot.spendTodayValue,
                detail: snapshot.spendTodayText,
                background: snapshot.spendTodayBackground,
                foreground: snapshot.spendTodayForeground,
                size: widget.size
            )
        case .topCategories:
            BigPictureTopCategoriesWidget(snapshot: snapshot, copy: copy, size: widget.size)
        case .alertInsight:
            BigPictureInsightWidget(
                title: copy.patternDayTitle,
                text: snapshot.patternText,
                background: snapshot.patternBackground,
                size: widget.size
            )
        case .vsYesterday:
            BigPictureValueWidget(
                title: copy.comparisonTitle,
                value: snapshot.vsYesterdayValue,
                detail: snapshot.vsYesterdayText,
                background: snapshot.vsYesterdayBackground,
                foreground: .white,
                size: widget.size
            )
        case .activity:
            BigPictureActivityWidget(snapshot: snapshot, copy: copy, size: widget.size)
        case .streak:
            BigPictureStreakWidget(snapshot: snapshot, copy: copy, size: widget.size)
        case .stability:
            BigPictureValueWidget(
                title: copy.stabilityTitle,
                value: snapshot.stabilityValue,
                detail: snapshot.stabilityText,
                background: snapshot.stabilityBackground,
                foreground: snapshot.stabilityForeground,
                style: .glass,
                size: widget.size
            )
        case .activeDays:
            BigPictureValueWidget(
                title: copy.activeDaysTitle,
                value: snapshot.activeDaysValue,
                detail: snapshot.activeDaysText,
                background: snapshot.activeDaysBackground,
                foreground: snapshot.activeDaysForeground,
                size: widget.size
            )
        case .trend:
            BigPictureInsightWidget(
                title: copy.behaviorTrendTitle,
                text: snapshot.trendText,
                background: snapshot.trendBackground,
                size: widget.size
            )
        }
    }

    private func widgetCard(
        _ widget: BigPictureWidgetItem,
        cellHeight: CGFloat
    ) -> some View {
        interactiveWidgetCard(
            BigPictureWidgetCard(
                size: widget.size,
                isEditing: false,
                isDragged: draggedWidgetID == widget.id,
                isResizing: resizingWidgetID == widget.id,
                resizeChanged: { translation, isLeftSide in
                    previewResize(widget.id, translation: translation, isLeftSide: isLeftSide)
                },
                resizeEnded: { translation, isLeftSide in
                    commitResize(widget.id, translation: translation, isLeftSide: isLeftSide)
                }
            ) {
                widgetContent(for: widget, cellHeight: cellHeight)
            }
            .matchedGeometryEffect(id: widget.id, in: widgetNamespace)
            .layoutValue(key: BigPictureWidgetSizeLayoutValueKey.self, value: widget.size)
            .layoutValue(
                key: BigPictureWidgetPinnedLayoutValueKey.self,
                value: resizingWidgetID == widget.id || draggedWidgetID == widget.id
            )
            .background(
                GeometryReader { proxy in
                    Color.clear
                        .preference(
                            key: BigPictureWidgetFramePreferenceKey.self,
                            value: [widget.id: proxy.frame(in: .named("bigPictureBoard"))]
                        )
                }
            )
            .offset(dragOffset(for: widget.id))
            .zIndex(draggedWidgetID == widget.id ? 2 : 0),
            widget: widget
        )
    }

    @ViewBuilder
    private func interactiveWidgetCard<Content: View>(
        _ content: Content,
        widget: BigPictureWidgetItem
    ) -> some View {
        content
    }

    private func dragOffset(for widgetID: String) -> CGSize {
        guard draggedWidgetID == widgetID else { return .zero }
        let currentFrame = widgetFrames[widgetID] ?? .zero
        return CGSize(
            width: draggedWidgetTranslation.width + (draggedWidgetStartFrame.minX - currentFrame.minX),
            height: draggedWidgetTranslation.height + (draggedWidgetStartFrame.minY - currentFrame.minY)
        )
    }

    private func updateDragReorder(for widgetID: String, translation: CGSize) {
        guard draggedWidgetStartFrame != .zero else { return }

        let projectedFrame = draggedWidgetStartFrame.offsetBy(dx: translation.width, dy: translation.height)
        let dragCenter = projectedFrame.center
        let resolvedAxisLock = draggedAxisLock ?? resolveDragAxisLock(translation: translation)

        if draggedAxisLock != resolvedAxisLock {
            draggedAxisLock = resolvedAxisLock
        }

        let filteredCandidates = widgetFrames.filter { candidate in
            guard candidate.key != widgetID else { return false }

            switch resolvedAxisLock {
            case .horizontal?:
                return abs(candidate.value.midY - draggedWidgetStartFrame.midY) <= max(draggedWidgetStartFrame.height * 0.55, 54)
            case .vertical?:
                return abs(candidate.value.midX - draggedWidgetStartFrame.midX) <= max(draggedWidgetStartFrame.width * 0.60, 72)
            case .free, nil:
                return true
            }
        }

        let overlapThreshold: CGFloat = 0.18
        let fallbackRadius: CGFloat = 42

        let bestOverlapTarget = filteredCandidates
            .map { ($0.key, overlapScore(projectedFrame, $0.value)) }
            .max { lhs, rhs in lhs.1 < rhs.1 }

        let targetID: String?
        if let bestOverlapTarget, bestOverlapTarget.1 >= overlapThreshold {
            targetID = bestOverlapTarget.0
        } else if let nearest = filteredCandidates.min(by: { lhs, rhs in
            lhs.value.center.distanceSquared(to: dragCenter) < rhs.value.center.distanceSquared(to: dragCenter)
        }), nearest.value.insetBy(dx: -fallbackRadius, dy: -fallbackRadius).contains(dragCenter) {
            targetID = nearest.key
        } else {
            targetID = nil
        }

        guard let targetID else {
            draggedHoverTargetID = nil
            return
        }

        if draggedHoverTargetID != targetID {
            draggedHoverTargetID = targetID
            return
        }

        reorderWidgets(draggedID: widgetID, targetID: targetID)
        draggedHoverTargetID = nil
    }

    private func armDragIfNeeded(for widgetID: String) {
        guard draggedWidgetID != widgetID else { return }

        withAnimation(.spring(response: 0.22, dampingFraction: 0.82)) {
            draggedWidgetID = widgetID
            draggedWidgetStartFrame = widgetFrames[widgetID] ?? .zero
            draggedWidgetTranslation = .zero
            draggedHoverTargetID = nil
            draggedAxisLock = nil
        }
    }

    private func releaseDraggedWidget() {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
            draggedWidgetID = nil
            draggedWidgetStartFrame = .zero
            draggedWidgetTranslation = .zero
            draggedHoverTargetID = nil
            draggedAxisLock = nil
        }
    }

    private func reorderWidgets(draggedID: String, targetID: String) {
        guard
            draggedID != targetID,
            let fromIndex = widgets.firstIndex(where: { $0.id == draggedID }),
            let toIndex = widgets.firstIndex(where: { $0.id == targetID })
        else { return }

        withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
            widgets.move(
                fromOffsets: IndexSet(integer: fromIndex),
                toOffset: toIndex > fromIndex ? toIndex + 1 : toIndex
            )
            normalizeWidgetOrder()
        }
    }

    private func previewResize(_ widgetID: String, translation: CGSize, isLeftSide: Bool) {
        guard let currentSize = widgets.first(where: { $0.id == widgetID })?.size else { return }

        if resizingWidgetID != widgetID {
            resizingWidgetID = widgetID
            resizingAxisLock = nil
            resizingPreviewSize = currentSize
        }

        let resolvedAxisLock = resizingAxisLock ?? resolveResizeAxisLock(
            translation: translation,
            isLeftSide: isLeftSide
        )
        if resizingAxisLock != resolvedAxisLock {
            resizingAxisLock = resolvedAxisLock
        }

        let baseSize = resizingPreviewSize ?? currentSize
        let previewSize = proposedResizeSize(
            from: baseSize,
            translation: translation,
            isLeftSide: isLeftSide,
            axisLock: resolvedAxisLock
        )

        resizingTranslation = translation

        if resizingPreviewSize != previewSize {
            withAnimation(.spring(response: 0.22, dampingFraction: 0.84)) {
                resizingPreviewSize = previewSize
            }
        }
    }

    private func commitResize(_ widgetID: String, translation: CGSize, isLeftSide: Bool) {
        guard let index = widgets.firstIndex(where: { $0.id == widgetID }) else { return }
        let targetSize = resizingPreviewSize ?? proposedResizeSize(
            from: widgets[index].size,
            translation: translation,
            isLeftSide: isLeftSide,
            axisLock: resizingAxisLock
        )

        withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
            widgets[index].size = targetSize
            resizingWidgetID = nil
            resizingPreviewSize = nil
            resizingTranslation = .zero
            resizingAxisLock = nil
        }
    }

    private func proposedResizeSize(
        from currentSize: BigPictureWidgetSize,
        translation: CGSize,
        isLeftSide: Bool,
        axisLock: BigPictureResizeAxisLock?
    ) -> BigPictureWidgetSize {
        let expandThreshold: CGFloat = 52
        let shrinkThreshold: CGFloat = 60
        let cornerThreshold: CGFloat = 46
        let dominanceSlack: CGFloat = 22

        let signedHorizontal = isLeftSide ? -translation.width : translation.width
        let downward = translation.height

        let expandX = signedHorizontal > expandThreshold
        let expandY = downward > expandThreshold
        let shrinkX = signedHorizontal < -shrinkThreshold
        let shrinkY = downward < -shrinkThreshold

        let horizontalPriority = signedHorizontal - downward > dominanceSlack
        let verticalPriority = downward - signedHorizontal > dominanceSlack
        let balancedExpansion = abs(signedHorizontal - downward) <= dominanceSlack

        switch axisLock {
        case .horizontal:
            if expandX {
                return currentSize.rowSpan == 2 ? .large : .wide
            }
            if shrinkX {
                return currentSize.rowSpan == 2 ? .tall : .small
            }
            return currentSize
        case .vertical:
            if expandY {
                return currentSize.columnSpan == 2 ? .large : .tall
            }
            if shrinkY {
                return currentSize.columnSpan == 2 ? .wide : .small
            }
            return currentSize
        case .diagonal:
            if expandX && expandY && signedHorizontal > cornerThreshold && downward > cornerThreshold {
                return .large
            }
            if shrinkX && shrinkY {
                return .small
            }
            return currentSize
        case nil:
            break
        }

        if expandX && expandY && balancedExpansion && signedHorizontal > cornerThreshold && downward > cornerThreshold {
            return .large
        }

        if expandX && (horizontalPriority || !expandY) {
            return currentSize.rowSpan == 2 ? .large : .wide
        }

        if expandY && (verticalPriority || !expandX) {
            return currentSize.columnSpan == 2 ? .large : .tall
        }

        if shrinkX && shrinkY && abs(abs(signedHorizontal) - abs(downward)) <= dominanceSlack {
            return .small
        }

        if shrinkX {
            return currentSize.rowSpan == 2 ? .tall : .small
        }

        if shrinkY {
            return currentSize.columnSpan == 2 ? .wide : .small
        }

        return currentSize
    }

    private func resolveResizeAxisLock(
        translation: CGSize,
        isLeftSide: Bool
    ) -> BigPictureResizeAxisLock? {
        let lockThreshold: CGFloat = 34
        let diagonalThreshold: CGFloat = 44
        let dominanceThreshold: CGFloat = 18

        let signedHorizontal = abs(isLeftSide ? -translation.width : translation.width)
        let vertical = abs(translation.height)

        if signedHorizontal > diagonalThreshold,
           vertical > diagonalThreshold,
           abs(signedHorizontal - vertical) <= dominanceThreshold {
            return .diagonal
        }

        if signedHorizontal > lockThreshold || vertical > lockThreshold {
            if signedHorizontal - vertical > dominanceThreshold {
                return .horizontal
            }

            if vertical - signedHorizontal > dominanceThreshold {
                return .vertical
            }
        }

        return nil
    }

    private func normalizeWidgetOrder() {
        for index in widgets.indices {
            widgets[index].order = index
        }
    }
}

private extension BigPictureView {
    func overlapScore(_ lhs: CGRect, _ rhs: CGRect) -> CGFloat {
        let intersection = lhs.intersection(rhs)
        guard !intersection.isNull, intersection.width > 0, intersection.height > 0 else { return 0 }

        let intersectionArea = intersection.width * intersection.height
        let referenceArea = min(lhs.width * lhs.height, rhs.width * rhs.height)
        guard referenceArea > 0 else { return 0 }
        return intersectionArea / referenceArea
    }

    func resolveDragAxisLock(translation: CGSize) -> BigPictureDragAxisLock? {
        let horizontal = abs(translation.width)
        let vertical = abs(translation.height)
        let lockThreshold: CGFloat = 28
        let dominanceThreshold: CGFloat = 16

        if horizontal < lockThreshold, vertical < lockThreshold {
            return nil
        }

        if horizontal - vertical > dominanceThreshold {
            return .horizontal
        }

        if vertical - horizontal > dominanceThreshold {
            return .vertical
        }

        return .free
    }
}

struct BigPictureWidgetFramePreferenceKey: PreferenceKey {
    static var defaultValue: [String: CGRect] = [:]

    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

struct BigPictureWidgetCard<Content: View>: View {
    let size: BigPictureWidgetSize
    let isEditing: Bool
    let isDragged: Bool
    let isResizing: Bool
    let resizeChanged: (CGSize, Bool) -> Void
    let resizeEnded: (CGSize, Bool) -> Void
    @ViewBuilder let content: Content

    var body: some View {
        GeometryReader { _ in
            ZStack {
                content
                    .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 34, style: .continuous)
                            .stroke(
                                isEditing ? Color.primary.opacity(0.12) : Color.clear,
                                style: StrokeStyle(lineWidth: 1, dash: isEditing ? [5, 4] : [])
                            )
                    )
                    .scaleEffect(isDragged ? 1.018 : 1)
                    .rotationEffect(.degrees(isDragged ? 0.45 : 0))
                    .opacity(isDragged ? 0.94 : 1)
                    .shadow(
                        color: Color.black.opacity(isDragged ? 0.14 : 0.06),
                        radius: isDragged ? 24 : 12,
                        y: isDragged ? 12 : 6
                    )
            }
        }
    }
}

private enum BigPictureDragAxisLock: Equatable {
    case horizontal
    case vertical
    case free
}

struct BigPictureWidgetSizeLayoutValueKey: LayoutValueKey {
    static let defaultValue: BigPictureWidgetSize = .small
}

struct BigPictureWidgetPinnedLayoutValueKey: LayoutValueKey {
    static let defaultValue = false
}

struct BigPictureUIKitBoard: UIViewRepresentable {
    @Binding var widgets: [BigPictureWidgetItem]
    @Binding var contentHeight: CGFloat

    let copy: AppCopy
    let snapshot: BigPictureSnapshot
    let spacing: CGFloat
    let rowHeight: CGFloat

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> UICollectionView {
        let layout = BigPictureCollectionLayout()
        layout.spacing = spacing
        layout.rowHeight = rowHeight
        layout.items = widgets

        let collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.backgroundColor = .clear
        collectionView.isScrollEnabled = false
        collectionView.alwaysBounceVertical = false
        collectionView.showsVerticalScrollIndicator = false
        collectionView.contentInset = .zero
        collectionView.delegate = context.coordinator
        collectionView.dataSource = context.coordinator
        collectionView.register(UICollectionViewCell.self, forCellWithReuseIdentifier: Coordinator.cellReuseIdentifier)

        context.coordinator.collectionView = collectionView
        context.coordinator.updateHeightIfNeeded()
        return collectionView
    }

    func updateUIView(_ uiView: UICollectionView, context: Context) {
        context.coordinator.parent = self

        if let layout = uiView.collectionViewLayout as? BigPictureCollectionLayout {
            layout.spacing = spacing
            layout.rowHeight = rowHeight
            layout.items = context.coordinator.visibleWidgets
            layout.pinnedItemID = nil
            layout.pinnedPreferredColumn = nil
            layout.pinnedPreferredRow = nil
            layout.baselineFramesByID = [:]
            layout.invalidateLayout()
        }

        uiView.reloadData()
        context.coordinator.updateHeightIfNeeded()
    }

    final class Coordinator: NSObject, UICollectionViewDataSource, UICollectionViewDelegate {
        static let cellReuseIdentifier = "BigPictureUIKitBoardCell"

        var parent: BigPictureUIKitBoard
        weak var collectionView: UICollectionView?
        var resizingWidgetID: String?
        var resizingPreviewSize: BigPictureWidgetSize?
        var resizingAxisLock: BigPictureResizeAxisLock?
        var resizingAnchorRow: Int?
        var resizingAnchorColumn: Int?
        var resizingAnchorSize: BigPictureWidgetSize?
        var resizingBaselineFramesByID: [String: CGRect] = [:]
        var preferredPinnedColumn: Int?
        var preferredPinnedRow: Int?

        init(parent: BigPictureUIKitBoard) {
            self.parent = parent
        }

        fileprivate var visibleWidgets: [BigPictureWidgetItem] {
            parent.widgets
                .filter(\.isUnlocked)
                .sorted { lhs, rhs in
                    if lhs.page == rhs.page {
                        return lhs.order < rhs.order
                    }
                    return lhs.page < rhs.page
                }
        }

        func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
            visibleWidgets.count
        }

        func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
            let cell = collectionView.dequeueReusableCell(withReuseIdentifier: Self.cellReuseIdentifier, for: indexPath)
            let widget = visibleWidgets[indexPath.item]

            cell.backgroundColor = .clear
            cell.contentView.backgroundColor = .clear
            cell.clipsToBounds = false
            cell.contentView.clipsToBounds = false

            cell.contentConfiguration = UIHostingConfiguration {
                BigPictureWidgetSurfaceView(
                    widget: widget,
                    copy: parent.copy,
                    snapshot: parent.snapshot,
                    isEditing: false,
                    isDragged: false,
                    isResizing: false,
                    resizeChanged: { _, _ in },
                    resizeEnded: { _, _ in }
                )
            }
            .margins(.all, 0)

            return cell
        }

        func previewResize(widgetID: String, translation: CGSize, isLeftSide: Bool) {
            guard let currentSize = visibleWidgets.first(where: { $0.id == widgetID })?.size else { return }

            if resizingWidgetID != widgetID {
                resizingWidgetID = widgetID
                resizingAxisLock = nil
                resizingPreviewSize = currentSize
                resizingAnchorRow = currentRow(for: widgetID)
                resizingAnchorColumn = currentColumn(for: widgetID)
                resizingAnchorSize = currentSize
                resizingBaselineFramesByID = currentFramesByID()
                preferredPinnedColumn = resizingAnchorColumn
                preferredPinnedRow = resizingAnchorRow
            }

            let resolvedAxisLock = resizingAxisLock ?? resolveResizeAxisLock(translation: translation, isLeftSide: isLeftSide)
            if resizingAxisLock != resolvedAxisLock {
                resizingAxisLock = resolvedAxisLock
            }

            let baseSize = resizingAnchorSize ?? currentSize
            let previewSize = proposedResizeSize(
                from: baseSize,
                translation: translation,
                isLeftSide: isLeftSide,
                axisLock: resolvedAxisLock
            )

            guard previewSize != resizingPreviewSize else { return }
            resizingPreviewSize = previewSize
            if let anchorColumn = resizingAnchorColumn, let anchorSize = resizingAnchorSize {
                preferredPinnedColumn = resolvedPreferredColumn(
                    currentColumn: anchorColumn,
                    currentSize: anchorSize,
                    targetSize: previewSize
                )
            }
            preferredPinnedRow = resizingAnchorRow
            refreshResizePreview(for: widgetID, animated: true)
        }

        func commitResize(widgetID: String, translation: CGSize, isLeftSide: Bool) {
            let targetSize = resizingPreviewSize ?? visibleWidgets.first(where: { $0.id == widgetID })?.size ?? .small
            commitWidgetSize(widgetID: widgetID, size: targetSize, animated: true)

            resizingWidgetID = nil
            resizingPreviewSize = nil
            resizingAxisLock = nil
            resizingAnchorRow = nil
            resizingAnchorColumn = nil
            resizingAnchorSize = nil
            resizingBaselineFramesByID = [:]
            preferredPinnedColumn = nil
            preferredPinnedRow = nil

            if let layout = collectionView?.collectionViewLayout as? BigPictureCollectionLayout {
                layout.pinnedItemID = nil
                layout.pinnedPreferredColumn = nil
                layout.pinnedPreferredRow = nil
                layout.baselineFramesByID = [:]
                layout.invalidateLayout()
            }

            updateHeightIfNeeded()
        }

        private func commitWidgetSize(widgetID: String, size: BigPictureWidgetSize, animated: Bool) {
            var updated = parent.widgets
            guard let index = updated.firstIndex(where: { $0.id == widgetID }) else { return }
            guard updated[index].size != size else {
                if let layout = collectionView?.collectionViewLayout as? BigPictureCollectionLayout {
                    layout.pinnedItemID = resizingWidgetID
                    layout.pinnedPreferredColumn = preferredPinnedColumn
                    layout.pinnedPreferredRow = preferredPinnedRow
                    layout.baselineFramesByID = resizingBaselineFramesByID
                    layout.invalidateLayout()
                }
                return
            }

            updated[index].size = size
            parent.widgets = updated

            guard let collectionView, let layout = collectionView.collectionViewLayout as? BigPictureCollectionLayout else { return }
            layout.items = visibleWidgets
            layout.pinnedItemID = resizingWidgetID
            layout.pinnedPreferredColumn = preferredPinnedColumn
            layout.pinnedPreferredRow = preferredPinnedRow
            layout.baselineFramesByID = resizingBaselineFramesByID

            if animated {
                UIView.animate(withDuration: 0.18, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) {
                    collectionView.performBatchUpdates({
                        layout.invalidateLayout()
                    })
                } completion: { _ in
                    self.updateHeightIfNeeded()
                }
            } else {
                layout.invalidateLayout()
                collectionView.reloadData()
                updateHeightIfNeeded()
            }
        }

        private func refreshResizePreview(for widgetID: String, animated: Bool) {
            guard let collectionView, let layout = collectionView.collectionViewLayout as? BigPictureCollectionLayout else { return }
            layout.items = visibleWidgets
            layout.pinnedItemID = resizingWidgetID
            layout.pinnedPreferredColumn = preferredPinnedColumn
            layout.pinnedPreferredRow = preferredPinnedRow
            layout.baselineFramesByID = resizingBaselineFramesByID

            let updates = {
                layout.invalidateLayout()
            }

            if animated {
                UIView.animate(withDuration: 0.16, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) {
                    collectionView.performBatchUpdates(updates)
                } completion: { _ in
                    self.updateHeightIfNeeded()
                }
            } else {
                collectionView.performBatchUpdates(updates)
                updateHeightIfNeeded()
            }
        }

        private func applyVisibleOrder(_ reorderedVisible: [BigPictureWidgetItem]) {
            var updated = parent.widgets

            for (newOrder, visibleItem) in reorderedVisible.enumerated() {
                guard let sourceIndex = updated.firstIndex(where: { $0.id == visibleItem.id }) else { continue }
                updated[sourceIndex].order = newOrder
                updated[sourceIndex].page = visibleItem.page
            }

            updated.sort { lhs, rhs in
                if lhs.page == rhs.page {
                    return lhs.order < rhs.order
                }
                return lhs.page < rhs.page
            }

            for index in updated.indices {
                updated[index].order = index
            }

            parent.widgets = updated
        }

        private func currentColumn(for widgetID: String) -> Int? {
            guard
                let collectionView,
                let layout = collectionView.collectionViewLayout as? BigPictureCollectionLayout
            else { return nil }
            return layout.currentColumn(for: widgetID)
        }

        private func currentRow(for widgetID: String) -> Int? {
            guard
                let collectionView,
                let layout = collectionView.collectionViewLayout as? BigPictureCollectionLayout
            else { return nil }
            return layout.currentRow(for: widgetID)
        }

        private func currentFramesByID() -> [String: CGRect] {
            guard
                let collectionView,
                let layout = collectionView.collectionViewLayout as? BigPictureCollectionLayout
            else { return [:] }
            return layout.framesByItemID()
        }

        private func resolvedPreferredColumn(
            currentColumn: Int,
            currentSize: BigPictureWidgetSize,
            targetSize: BigPictureWidgetSize
        ) -> Int {
            guard targetSize.columnSpan == 1 else { return 0 }
            let currentTrailing = currentColumn + currentSize.columnSpan - 1
            return max(0, min(currentTrailing - (targetSize.columnSpan - 1), 1))
        }

        func updateHeightIfNeeded() {
            guard let collectionView else { return }
            DispatchQueue.main.async {
                let height = collectionView.collectionViewLayout.collectionViewContentSize.height
                if abs(self.parent.contentHeight - height) > 1 {
                    self.parent.contentHeight = max(height, 1)
                }
            }
        }

        private func proposedResizeSize(
            from currentSize: BigPictureWidgetSize,
            translation: CGSize,
            isLeftSide: Bool,
            axisLock: BigPictureResizeAxisLock?
        ) -> BigPictureWidgetSize {
            let expandThreshold: CGFloat = 52
            let shrinkThreshold: CGFloat = 60
            let cornerThreshold: CGFloat = 46
            let dominanceSlack: CGFloat = 22

            let signedHorizontal = isLeftSide ? -translation.width : translation.width
            let downward = translation.height

            let expandX = signedHorizontal > expandThreshold
            let expandY = downward > expandThreshold
            let shrinkX = signedHorizontal < -shrinkThreshold
            let shrinkY = downward < -shrinkThreshold

            let horizontalPriority = signedHorizontal - downward > dominanceSlack
            let verticalPriority = downward - signedHorizontal > dominanceSlack
            let balancedExpansion = abs(signedHorizontal - downward) <= dominanceSlack

            switch axisLock {
            case .horizontal:
                if expandX { return currentSize.rowSpan == 2 ? .large : .wide }
                if shrinkX { return currentSize.rowSpan == 2 ? .tall : .small }
                return currentSize
            case .vertical:
                if expandY { return currentSize.columnSpan == 2 ? .large : .tall }
                if shrinkY { return currentSize.columnSpan == 2 ? .wide : .small }
                return currentSize
            case .diagonal:
                if expandX && expandY && signedHorizontal > cornerThreshold && downward > cornerThreshold { return .large }
                if shrinkX && shrinkY { return .small }
                return currentSize
            case nil:
                break
            }

            if expandX && expandY && balancedExpansion && signedHorizontal > cornerThreshold && downward > cornerThreshold {
                return .large
            }
            if expandX && (horizontalPriority || !expandY) {
                return currentSize.rowSpan == 2 ? .large : .wide
            }
            if expandY && (verticalPriority || !expandX) {
                return currentSize.columnSpan == 2 ? .large : .tall
            }
            if shrinkX && shrinkY && abs(abs(signedHorizontal) - abs(downward)) <= dominanceSlack {
                return .small
            }
            if shrinkX { return currentSize.rowSpan == 2 ? .tall : .small }
            if shrinkY { return currentSize.columnSpan == 2 ? .wide : .small }
            return currentSize
        }

        private func resolveResizeAxisLock(translation: CGSize, isLeftSide: Bool) -> BigPictureResizeAxisLock? {
            let lockThreshold: CGFloat = 34
            let diagonalThreshold: CGFloat = 44
            let dominanceThreshold: CGFloat = 18

            let signedHorizontal = abs(isLeftSide ? -translation.width : translation.width)
            let vertical = abs(translation.height)

            if signedHorizontal > diagonalThreshold,
               vertical > diagonalThreshold,
               abs(signedHorizontal - vertical) <= dominanceThreshold {
                return .diagonal
            }

            if signedHorizontal > lockThreshold || vertical > lockThreshold {
                if signedHorizontal - vertical > dominanceThreshold { return .horizontal }
                if vertical - signedHorizontal > dominanceThreshold { return .vertical }
            }

            return nil
        }
    }
}

final class BigPictureCollectionLayout: UICollectionViewLayout {
    var spacing: CGFloat = 10
    var rowHeight: CGFloat = 100
    var items: [BigPictureWidgetItem] = []
    var pinnedItemID: String?
    var pinnedPreferredColumn: Int?
    var pinnedPreferredRow: Int?
    var baselineFramesByID: [String: CGRect] = [:]

    private var cachedAttributes: [UICollectionViewLayoutAttributes] = []
    private var cachedContentSize: CGSize = .zero
    private var previousFramesByID: [String: CGRect] = [:]

    override var collectionViewContentSize: CGSize {
        cachedContentSize
    }

    override func prepare() {
        super.prepare()

        guard let collectionView else { return }

        let cachedFrames = Dictionary(uniqueKeysWithValues: zip(items.map(\.id), cachedAttributes.map(\.frame)))
        previousFramesByID = baselineFramesByID.isEmpty ? cachedFrames : baselineFramesByID

        let availableWidth = collectionView.bounds.width
        let cellWidth = max((availableWidth - spacing) / 2, 120)
        var occupied = Set<BigPictureGridSlot>()
        var framesByID: [String: CGRect] = [:]
        var maxRow = 0

        func canPlace(row: Int, column: Int, size: BigPictureWidgetSize) -> Bool {
            guard column + size.columnSpan <= 2 else { return false }
            for checkRow in row..<(row + size.rowSpan) {
                for checkColumn in column..<(column + size.columnSpan) {
                    if occupied.contains(BigPictureGridSlot(row: checkRow, column: checkColumn)) {
                        return false
                    }
                }
            }
            return true
        }

        func commitPlacement(for item: BigPictureWidgetItem, row: Int, column: Int) {
            for usedRow in row..<(row + item.size.rowSpan) {
                for usedColumn in column..<(column + item.size.columnSpan) {
                    occupied.insert(BigPictureGridSlot(row: usedRow, column: usedColumn))
                }
            }

            let width = (CGFloat(item.size.columnSpan) * cellWidth) + (CGFloat(item.size.columnSpan - 1) * spacing)
            let height = item.size.height(for: rowHeight, spacing: spacing)
            let x = CGFloat(column) * (cellWidth + spacing)
            let y = CGFloat(row) * (rowHeight + spacing)
            framesByID[item.id] = CGRect(x: x, y: y, width: width, height: height)
            maxRow = max(maxRow, row + item.size.rowSpan)
        }

        func place(
            _ item: BigPictureWidgetItem,
            preferredFrame: CGRect? = nil,
            preferredColumn: Int? = nil,
            preferredRow: Int? = nil
        ) {
            if let preferredFrame, preferredFrame != .zero {
                let previousRow = preferredRow ?? max(Int(round(preferredFrame.minY / max(rowHeight + spacing, 1))), 0)
                let previousColumn: Int
                if item.size.columnSpan == 2 {
                    previousColumn = 0
                } else {
                    previousColumn = preferredColumn ?? max(Int(round(preferredFrame.minX / max(cellWidth + spacing, 1))), 0)
                }
                let clampedColumn = min(previousColumn, 2 - item.size.columnSpan)

                if canPlace(row: previousRow, column: clampedColumn, size: item.size) {
                    commitPlacement(for: item, row: previousRow, column: clampedColumn)
                    return
                }
            }

            var row = 0
            while true {
                for column in 0...(2 - item.size.columnSpan) {
                    if canPlace(row: row, column: column, size: item.size) {
                        commitPlacement(for: item, row: row, column: column)
                        return
                    }
                }
                row += 1
            }
        }

        if let pinnedItemID, let pinnedItem = items.first(where: { $0.id == pinnedItemID }) {
            place(
                pinnedItem,
                preferredFrame: previousFramesByID[pinnedItemID],
                preferredColumn: pinnedPreferredColumn,
                preferredRow: pinnedPreferredRow
            )
        }

        for item in items where item.id != pinnedItemID {
            if pinnedItemID != nil {
                place(
                    item,
                    preferredFrame: previousFramesByID[item.id]
                )
            } else {
                place(item)
            }
        }

        cachedAttributes = items.enumerated().compactMap { index, item in
            guard let frame = framesByID[item.id] else { return nil }
            let attributes = UICollectionViewLayoutAttributes(forCellWith: IndexPath(item: index, section: 0))
            attributes.frame = frame
            return attributes
        }

        let totalHeight = max(CGFloat(maxRow) * rowHeight + CGFloat(max(maxRow - 1, 0)) * spacing, 1)
        cachedContentSize = CGSize(width: availableWidth, height: totalHeight)
    }

    override func layoutAttributesForElements(in rect: CGRect) -> [UICollectionViewLayoutAttributes]? {
        cachedAttributes.filter { $0.frame.intersects(rect) }
    }

    override func layoutAttributesForItem(at indexPath: IndexPath) -> UICollectionViewLayoutAttributes? {
        cachedAttributes.first { $0.indexPath == indexPath }
    }

    override func shouldInvalidateLayout(forBoundsChange newBounds: CGRect) -> Bool {
        guard let collectionView else { return true }
        return abs(collectionView.bounds.width - newBounds.width) > 0.5
    }

    override func layoutAttributesForInteractivelyMovingItem(
        at indexPath: IndexPath,
        withTargetPosition position: CGPoint
    ) -> UICollectionViewLayoutAttributes {
        let attributes = (layoutAttributesForItem(at: indexPath)?.copy() as? UICollectionViewLayoutAttributes)
            ?? UICollectionViewLayoutAttributes(forCellWith: indexPath)
        attributes.center = position
        attributes.transform = CGAffineTransform(scaleX: 1.03, y: 1.03)
        attributes.alpha = 0.96
        attributes.zIndex = 9_999
        return attributes
    }

    func currentColumn(for itemID: String) -> Int? {
        guard let frame = cachedAttributes.first(where: { items[$0.indexPath.item].id == itemID })?.frame else {
            return nil
        }

        let cellWidth = max(((collectionView?.bounds.width ?? cachedContentSize.width) - spacing) / 2, 120)
        return max(Int(round(frame.minX / max(cellWidth + spacing, 1))), 0)
    }

    func currentRow(for itemID: String) -> Int? {
        guard let frame = cachedAttributes.first(where: { items[$0.indexPath.item].id == itemID })?.frame else {
            return nil
        }

        return max(Int(round(frame.minY / max(rowHeight + spacing, 1))), 0)
    }

    func framesByItemID() -> [String: CGRect] {
        Dictionary(uniqueKeysWithValues: cachedAttributes.map { attributes in
            (items[attributes.indexPath.item].id, attributes.frame)
        })
    }
}

struct BigPictureWidgetSurfaceView: View {
    let widget: BigPictureWidgetItem
    let copy: AppCopy
    let snapshot: BigPictureSnapshot
    let isEditing: Bool
    let isDragged: Bool
    let isResizing: Bool
    let resizeChanged: (CGSize, Bool) -> Void
    let resizeEnded: (CGSize, Bool) -> Void

    var body: some View {
        Button {
            // Intentionally empty for now: widgets are tappable entry points.
        } label: {
            BigPictureWidgetCard(
                size: widget.size,
                isEditing: isEditing,
                isDragged: isDragged,
                isResizing: isResizing,
                resizeChanged: resizeChanged,
                resizeEnded: resizeEnded
            ) {
                content
            }
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var content: some View {
        switch widget.kind {
        case .character:
            BigPictureCharacterWidget(snapshot: snapshot, copy: copy, size: widget.size)
        case .monthCashFlow:
            BigPictureMonthCashFlowWidget(snapshot: snapshot, copy: copy, size: widget.size)
        case .burnRate:
            BigPictureValueWidget(
                title: copy.disciplineTitle,
                value: snapshot.disciplineValue,
                detail: snapshot.disciplineText,
                background: snapshot.disciplineBackground,
                foreground: snapshot.disciplineForeground,
                prefersDarkForeground: true,
                style: .glass,
                size: widget.size
            )
        case .spendToday:
            BigPictureValueWidget(
                title: copy.spendTodayTitle,
                value: snapshot.spendTodayValue,
                detail: snapshot.spendTodayText,
                background: snapshot.spendTodayBackground,
                foreground: snapshot.spendTodayForeground,
                prefersDarkForeground: snapshot.spendTodayForeground != .white,
                size: widget.size
            )
        case .topCategories:
            BigPictureTopCategoriesWidget(snapshot: snapshot, copy: copy, size: widget.size)
        case .alertInsight:
            BigPictureInsightWidget(
                title: copy.patternDayTitle,
                text: snapshot.patternText,
                background: snapshot.patternBackground,
                size: widget.size
            )
        case .vsYesterday:
            BigPictureValueWidget(
                title: copy.comparisonTitle,
                value: snapshot.vsYesterdayValue,
                detail: snapshot.vsYesterdayText,
                background: snapshot.vsYesterdayBackground,
                foreground: .white,
                size: widget.size
            )
        case .activity:
            BigPictureActivityWidget(snapshot: snapshot, copy: copy, size: widget.size)
        case .streak:
            BigPictureStreakWidget(snapshot: snapshot, copy: copy, size: widget.size)
        case .stability:
            BigPictureValueWidget(
                title: copy.stabilityTitle,
                value: snapshot.stabilityValue,
                detail: snapshot.stabilityText,
                background: snapshot.stabilityBackground,
                foreground: snapshot.stabilityForeground,
                prefersDarkForeground: true,
                style: .glass,
                size: widget.size
            )
        case .activeDays:
            BigPictureValueWidget(
                title: copy.activeDaysTitle,
                value: snapshot.activeDaysValue,
                detail: snapshot.activeDaysText,
                background: snapshot.activeDaysBackground,
                foreground: snapshot.activeDaysForeground,
                size: widget.size
            )
        case .trend:
            BigPictureInsightWidget(
                title: copy.behaviorTrendTitle,
                text: snapshot.trendText,
                background: snapshot.trendBackground,
                size: widget.size
            )
        }
    }
}

struct BigPictureBoardLayout: Layout {
    let spacing: CGFloat
    let rowHeight: CGFloat

    struct CacheData {
        var size: CGSize = .zero
        var frames: [CGRect] = []
    }

    func makeCache(subviews: Subviews) -> CacheData {
        CacheData()
    }

    func updateCache(_ cache: inout CacheData, subviews: Subviews) {}

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout CacheData
    ) -> CGSize {
        let result = computeLayout(
            proposal: proposal,
            subviews: subviews,
            previousFrames: cache.frames
        )
        cache.size = result.size
        cache.frames = result.frames
        return result.size
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout CacheData
    ) {
        let result = computeLayout(
            proposal: proposal,
            subviews: subviews,
            previousFrames: cache.frames
        )
        cache.size = result.size
        cache.frames = result.frames

        for index in subviews.indices {
            guard index < result.frames.count else { continue }
            let frame = result.frames[index]
            subviews[index].place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(width: frame.width, height: frame.height)
            )
        }
    }

    private func computeLayout(
        proposal: ProposedViewSize,
        subviews: Subviews,
        previousFrames: [CGRect]
    ) -> (size: CGSize, frames: [CGRect]) {
        let availableWidth = proposal.width ?? 320
        let cellWidth = max((availableWidth - spacing) / 2, 120)
        let cellHeight = rowHeight
        var occupied = Set<BigPictureGridSlot>()
        var frames = Array(repeating: CGRect.zero, count: subviews.count)
        var maxRow = 0

        func canPlace(row: Int, column: Int, size: BigPictureWidgetSize) -> Bool {
            guard column + size.columnSpan <= 2 else { return false }

            for checkRow in row..<(row + size.rowSpan) {
                for checkColumn in column..<(column + size.columnSpan) {
                    if occupied.contains(BigPictureGridSlot(row: checkRow, column: checkColumn)) {
                        return false
                    }
                }
            }

            return true
        }

        func place(
            index: Int,
            preferredRow: Int? = nil,
            preferredColumn: Int? = nil,
            useCachedPlacement: Bool = false
        ) {
            let widgetSize = subviews[index][BigPictureWidgetSizeLayoutValueKey.self]
            let cachedFrame = index < previousFrames.count ? previousFrames[index] : .zero
            let cachedRow = cachedFrame == .zero ? nil : Int(round(cachedFrame.minY / max(cellHeight + spacing, 1)))
            let cachedColumn = cachedFrame == .zero ? nil : Int(round(cachedFrame.minX / max(cellWidth + spacing, 1)))

            let targetRow = preferredRow ?? (useCachedPlacement ? cachedRow : nil)
            let targetColumn = preferredColumn ?? (useCachedPlacement ? cachedColumn : nil)

            var row = targetRow ?? 0
            var didPlace = false

            if let targetRow, let targetColumn {
                let clampedColumn = min(targetColumn, 2 - widgetSize.columnSpan)
                if canPlace(row: targetRow, column: clampedColumn, size: widgetSize) {
                    for usedRow in targetRow..<(targetRow + widgetSize.rowSpan) {
                        for usedColumn in clampedColumn..<(clampedColumn + widgetSize.columnSpan) {
                            occupied.insert(BigPictureGridSlot(row: usedRow, column: usedColumn))
                        }
                    }

                    let width = (CGFloat(widgetSize.columnSpan) * cellWidth) + (CGFloat(widgetSize.columnSpan - 1) * spacing)
                    let height = widgetSize.height(for: cellHeight, spacing: spacing)
                    let x = CGFloat(clampedColumn) * (cellWidth + spacing)
                    let y = CGFloat(targetRow) * (cellHeight + spacing)
                    frames[index] = CGRect(x: x, y: y, width: width, height: height)
                    maxRow = max(maxRow, targetRow + widgetSize.rowSpan)
                    return
                }
                row = 0
            }

            while !didPlace {
                for column in 0...(2 - widgetSize.columnSpan) {
                    if canPlace(row: row, column: column, size: widgetSize) {
                        for usedRow in row..<(row + widgetSize.rowSpan) {
                            for usedColumn in column..<(column + widgetSize.columnSpan) {
                                occupied.insert(BigPictureGridSlot(row: usedRow, column: usedColumn))
                            }
                        }

                        let width = (CGFloat(widgetSize.columnSpan) * cellWidth) + (CGFloat(widgetSize.columnSpan - 1) * spacing)
                        let height = widgetSize.height(for: cellHeight, spacing: spacing)
                        let x = CGFloat(column) * (cellWidth + spacing)
                        let y = CGFloat(row) * (cellHeight + spacing)
                        frames[index] = CGRect(x: x, y: y, width: width, height: height)
                        maxRow = max(maxRow, row + widgetSize.rowSpan)
                        didPlace = true
                        break
                    }
                }

                row += 1
            }
        }

        if let pinnedIndex = subviews.indices.first(where: { subviews[$0][BigPictureWidgetPinnedLayoutValueKey.self] }) {
            let previousFrame = pinnedIndex < previousFrames.count ? previousFrames[pinnedIndex] : .zero
            let previousRow = Int(round(previousFrame.minY / max(cellHeight + spacing, 1)))
            let previousColumn = Int(round(previousFrame.minX / max(cellWidth + spacing, 1)))

            if previousFrame != .zero {
                place(
                    index: pinnedIndex,
                    preferredRow: max(previousRow, 0),
                    preferredColumn: max(previousColumn, 0),
                    useCachedPlacement: true
                )
            } else {
                place(index: pinnedIndex)
            }

            for index in subviews.indices where index != pinnedIndex {
                place(index: index)
            }
        } else {
            for index in subviews.indices {
                place(index: index)
            }
        }

        let totalHeight = max(CGFloat(maxRow) * cellHeight + CGFloat(max(maxRow - 1, 0)) * spacing, 0)
        return (CGSize(width: availableWidth, height: totalHeight), frames)
    }
}

struct BigPictureGridSlot: Hashable {
    let row: Int
    let column: Int
}

private extension CGRect {
    var center: CGPoint {
        CGPoint(x: midX, y: midY)
    }
}

private extension CGPoint {
    func distanceSquared(to point: CGPoint) -> CGFloat {
        let dx = x - point.x
        let dy = y - point.y
        return (dx * dx) + (dy * dy)
    }
}

struct BigPicturePressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.988 : 1)
            .brightness(configuration.isPressed ? -0.025 : 0)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct BigPictureCharacterWidget: View {
    let snapshot: BigPictureSnapshot
    let copy: AppCopy
    let size: BigPictureWidgetSize

    var body: some View {
        BigPictureTileBase(
            background: AnyShapeStyle(
                LinearGradient(
                    colors: snapshot.characterGradient,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            ),
            border: Color.white.opacity(0.14)
        ) {
            switch size {
            case .small:
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        title
                        Spacer(minLength: 0)
                        IguanaMark()
                            .frame(width: 34, height: 34)
                            .scaleEffect(snapshot.characterScale)
                    }

                    Spacer(minLength: 0)

                    compactContent
                }
            case .wide:
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        title

                        Spacer(minLength: 0)

                        regularContent(fontSize: 24, scoreFontSize: 16)
                    }

                    Spacer(minLength: 0)

                    characterBadge(size: 82)
                }
            case .tall, .large:
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        title

                        regularContent(fontSize: 30, scoreFontSize: 20)

                        Spacer(minLength: 0)
                    }

                    Spacer(minLength: 0)

                    characterBadge(size: 106)
                }
            }
        }
    }

    private var title: some View {
        Text(copy.characterPulseTitle.uppercased())
            .font(.system(size: 10, weight: .black, design: .rounded))
            .foregroundStyle(Color.white.opacity(0.56))
            .tracking(0.8)
    }

    @ViewBuilder
    private var compactContent: some View {
        if snapshot.characterShowsProgress {
            progressContent(textFontSize: 14, scoreFontSize: 13)
        } else {
            introText(fontSize: 14)
        }
    }

    @ViewBuilder
    private func regularContent(fontSize: CGFloat, scoreFontSize: CGFloat) -> some View {
        if snapshot.characterShowsProgress {
            progressContent(textFontSize: fontSize, scoreFontSize: scoreFontSize)
        } else {
            introText(fontSize: max(fontSize - 4, 14))
        }
    }

    private func introText(fontSize: CGFloat) -> some View {
        Text(snapshot.characterText)
            .font(.system(size: fontSize, weight: .black, design: .rounded))
            .foregroundStyle(.white)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func progressContent(textFontSize: CGFloat, scoreFontSize: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.18))

                    Capsule(style: .continuous)
                        .fill(Color.white)
                        .frame(width: proxy.size.width * max(min(CGFloat(snapshot.characterScore) / 100, 1), 0.09))
                }
            }
            .frame(height: 12)

            Text(snapshot.scoreText)
                .font(.system(size: scoreFontSize, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)

            Text(snapshot.characterText)
                .font(.system(size: max(textFontSize * 0.9, 18), weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
    }

    private func characterBadge(size: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(Color.white.opacity(0.16))
                .frame(width: size, height: size)

            Circle()
                .fill(Color.white.opacity(0.10))
                .frame(width: size * 0.72, height: size * 0.72)

            IguanaMark()
                .frame(width: size * 0.58, height: size * 0.58)
                .scaleEffect(snapshot.characterScale)
                .rotationEffect(.degrees(snapshot.characterTilt))
        }
    }
}

struct BigPictureValueWidget: View {
    enum Style {
        case solid
        case glass
    }

    let title: String
    let value: String
    let detail: String
    let background: Color
    let foreground: Color
    var prefersDarkForeground: Bool = false
    var style: Style = .solid
    let size: BigPictureWidgetSize

    var body: some View {
        BigPictureTileBase(
            background: AnyShapeStyle(background),
            border: style == .glass ? Color.white.opacity(0.72) : (resolvedForeground == .white ? Color.white.opacity(0.12) : Color.white.opacity(0.58))
        ) {
            VStack(alignment: .leading, spacing: size == .large ? 6 : 4) {
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundStyle(resolvedForeground.opacity(resolvedForeground == .white ? 0.56 : 0.42))
                    .lineLimit(size == .small ? 2 : 1)
                    .minimumScaleFactor(0.78)

                Spacer(minLength: 0)

                Text(value)
                    .font(.system(size: valueFontSize, weight: .black, design: .rounded))
                    .foregroundStyle(resolvedForeground)
                    .lineLimit(1)
                    .minimumScaleFactor(0.54)

                Text(detail)
                    .font(.system(size: size == .small ? 11 : 13, weight: .bold, design: .rounded))
                    .foregroundStyle(resolvedForeground.opacity(resolvedForeground == .white ? 0.82 : 0.56))
                    .lineLimit(size == .large ? 2 : 1)
                    .minimumScaleFactor(0.78)
            }
        }
        .shadow(
            color: style == .glass ? Color.black.opacity(0.05) : borderShadowColor,
            radius: style == .glass ? 16 : 0,
            y: style == .glass ? 8 : 0
        )
    }

    private var valueFontSize: CGFloat {
        switch size {
        case .small: return 24
        case .wide: return 32
        case .tall: return 34
        case .large: return 40
        }
    }

    private var borderShadowColor: Color {
        Color.clear
    }

    private var resolvedForeground: Color {
        prefersDarkForeground ? Color(red: 0.08, green: 0.10, blue: 0.14) : foreground
    }
}

struct BigPictureTopCategoriesWidget: View {
    let snapshot: BigPictureSnapshot
    let copy: AppCopy
    let size: BigPictureWidgetSize

    var body: some View {
        BigPictureTileBase(
            background: AnyShapeStyle(AppPalette.teal.opacity(0.88)),
            border: Color.white.opacity(0.14)
        ) {
            VStack(alignment: .leading, spacing: 8) {
                Text(copy.topCategoriesPulseTitle.uppercased())
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.58))
                    .tracking(0.7)

                switch size {
                case .small:
                    if let first = snapshot.topExpenseCategories.first {
                        categoryPill(first)
                    }
                case .wide:
                    HStack(spacing: 8) {
                        ForEach(Array(snapshot.topExpenseCategories.prefix(2).enumerated()), id: \.offset) { _, item in
                            categoryPill(item)
                        }
                    }
                case .tall, .large:
                    VStack(spacing: 8) {
                        ForEach(Array(snapshot.topExpenseCategories.prefix(3).enumerated()), id: \.offset) { _, item in
                            categoryPill(item)
                        }
                    }
                }
            }
        }
    }

    private func categoryPill(_ item: BigPictureSnapshot.CategorySpend) -> some View {
        let baseColor = Color(hex: item.colorHex)

        return Button(action: {}) {
            HStack(spacing: 8) {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [baseColor.opacity(0.96), baseColor.opacity(0.72)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 24, height: 24)
                    .overlay {
                        Image(systemName: item.kind.systemImage)
                            .font(.system(size: 11, weight: .black))
                            .foregroundStyle(.white)
                    }

                VStack(alignment: .leading, spacing: 1) {
                    Text(item.title)
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.76)

                    Text(item.amountText)
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.82))
                        .lineLimit(1)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, minHeight: 42)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(baseColor.opacity(0.16))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.white.opacity(0.72), lineWidth: 1)
            )
        }
        .buttonStyle(BigPicturePressButtonStyle())
    }
}

struct BigPictureInsightWidget: View {
    let title: String
    let text: String
    let background: Color
    let size: BigPictureWidgetSize

    var body: some View {
        BigPictureTileBase(
            background: AnyShapeStyle(background),
            border: Color.white.opacity(0.14)
        ) {
            VStack(alignment: .leading, spacing: size == .large ? 8 : 5) {
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.56))

                Spacer(minLength: 0)

                Text(text)
                    .font(.system(size: size == .small ? 15 : size == .wide ? 18 : 22, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(size == .large ? 3 : 2)
                    .minimumScaleFactor(0.72)
            }
        }
    }
}

struct BigPictureActivityWidget: View {
    let snapshot: BigPictureSnapshot
    let copy: AppCopy
    let size: BigPictureWidgetSize

    var body: some View {
        BigPictureTileBase(
            background: AnyShapeStyle(snapshot.activityBackground),
            border: snapshot.activityForeground == .white ? Color.white.opacity(0.12) : Color.white.opacity(0.58)
        ) {
            switch size {
            case .small:
                VStack(alignment: .leading, spacing: 4) {
                    Text(copy.activityTitle.uppercased())
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundStyle(snapshot.activityForeground.opacity(snapshot.activityForeground == .white ? 0.56 : 0.42))

                    Spacer(minLength: 0)

                    Text(snapshot.activityValue)
                        .font(.system(size: 34, weight: .black, design: .rounded))
                        .foregroundStyle(snapshot.activityForeground)

                    Text(snapshot.activityText)
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .foregroundStyle(snapshot.activityForeground)
                        .lineLimit(2)
                        .minimumScaleFactor(0.76)
                }
            case .wide, .tall, .large:
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(copy.activityTitle.uppercased())
                            .font(.system(size: 10, weight: .black, design: .rounded))
                            .foregroundStyle(snapshot.activityForeground.opacity(snapshot.activityForeground == .white ? 0.56 : 0.42))
                            .lineLimit(1)

                        Text(snapshot.activityText)
                            .font(.system(size: size == .wide ? 15 : 17, weight: .black, design: .rounded))
                            .foregroundStyle(snapshot.activityForeground)
                            .lineLimit(size == .wide ? 2 : 3)
                            .minimumScaleFactor(0.8)
                    }

                    Spacer(minLength: 0)

                    Text(snapshot.activityValue)
                        .font(.system(size: size == .wide ? 44 : 54, weight: .black, design: .rounded))
                        .foregroundStyle(snapshot.activityForeground)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(maxHeight: .infinity)
                }
            }
        }
    }
}

struct BigPictureMonthCashFlowWidget: View {
    let snapshot: BigPictureSnapshot
    let copy: AppCopy
    let size: BigPictureWidgetSize

    var body: some View {
        BigPictureTileBase(
            background: AnyShapeStyle(snapshot.monthCashFlowBackground),
            border: Color.white.opacity(0.14)
        ) {
            VStack(alignment: .leading, spacing: 10) {
                Text(copy.monthCashFlowTitle.uppercased())
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.58))
                    .tracking(0.8)

                VStack(alignment: .leading, spacing: 8) {
                    monthMetricRow(title: copy.monthIncomeTitle, value: snapshot.monthIncomeValue)
                    monthMetricRow(title: copy.monthExpenseTitle, value: snapshot.monthExpenseValue)
                    monthMetricRow(title: copy.monthBalanceTitle, value: snapshot.monthCashFlowValue, emphasized: true)
                }

                Spacer(minLength: 0)

                Text(snapshot.monthCashFlowText)
                    .font(.system(size: size == .tall ? 13 : 15, weight: .black, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.88))
                    .lineLimit(size == .tall ? 3 : 2)
                    .minimumScaleFactor(0.82)
            }
        }
    }

    private func monthMetricRow(title: String, value: String, emphasized: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .black, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.58))

            Spacer(minLength: 8)

            Text(value)
                .font(.system(size: emphasized ? 18 : 15, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
    }
}

struct BigPictureStreakWidget: View {
    let snapshot: BigPictureSnapshot
    let copy: AppCopy
    let size: BigPictureWidgetSize

    var body: some View {
        BigPictureTileBase(
            background: AnyShapeStyle(snapshot.streakBackground),
            border: Color.white.opacity(0.24)
        ) {
            VStack(alignment: .leading, spacing: size == .small ? 8 : 10) {
                HStack(spacing: 6) {
                    Text(copy.streakPulseTitle.uppercased())
                        .font(.system(size: size == .small ? 9 : 10, weight: .black, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.80))
                        .tracking(0.8)

                    Image(systemName: "flame.fill")
                        .font(.system(size: size == .small ? 10 : 11, weight: .black))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.98),
                                    Color(red: 1.0, green: 0.94, blue: 0.72)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .shadow(color: Color.white.opacity(0.45), radius: 6)
                }

                if size == .small {
                    Spacer(minLength: 0)
                }

                Text("\(snapshot.streakCount)")
                    .font(.system(size: streakValueFontSize, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .shadow(color: Color.white.opacity(0.55), radius: 16)
                    .shadow(color: Color.white.opacity(0.28), radius: 6)

                Text(snapshot.streakText)
                    .font(.system(size: size == .small ? 11 : 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.92))
                    .lineLimit(size == .small ? 2 : 1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .shadow(color: snapshot.streakBackground.opacity(0.22), radius: 14, x: 0, y: 8)
    }

    private var streakValueFontSize: CGFloat {
        switch size {
        case .small:
            return 34
        case .wide, .tall:
            return 36
        case .large:
            return 40
        }
    }
}

struct BigPictureTileBase<Content: View>: View {
    let background: AnyShapeStyle
    let border: Color
    @ViewBuilder let content: Content

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(background)

            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.18),
                            Color.white.opacity(0.04),
                            Color.clear
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            content
                .padding(18)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(Color.white.opacity(0.72), lineWidth: 1)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(border.opacity(0.12), lineWidth: 1)
        )
        .shadow(color: border.opacity(0.14), radius: 24, y: 12)
    }
}
