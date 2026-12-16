import ObjectiveC
import SwiftUI
import UIKit

extension View {
    /// Поки `isBlocked`, змах униз аркуш не закриває (`interactiveDismissDisabled`), а викликає `onAttempt`: UIKit
    /// повертає аркуш на місце й повідомляє делегату свого `presentationController`
    /// (`presentationControllerDidAttemptToDismiss`). Так змах зі змінами показує ту саму панель, що й «Скасувати».
    /// Ставити на вміст аркуша — один раз на аркуш: два мости знімали б блок один одному (`restoreOriginal`).
    func blocksSwipeDismiss(_ isBlocked: Bool, onAttempt: @escaping () -> Void) -> some View {
        interactiveDismissDisabled(isBlocked)
            .background(SheetDismissAttemptBridge(isBlocked: isBlocked, onAttempt: onAttempt).accessibilityHidden(true))
    }
}

/// Невидимий контролер усередині аркуша. Поки аркуш заблоковано, ставить `presentationController` свого аркуша
/// делегатом проксі, що стоїть перед делегатом SwiftUI; коли блок знято чи контролер прибрано — повертає делегат
/// SwiftUI. Змах незаблокованого аркуша через проксі не йде взагалі.
private struct SheetDismissAttemptBridge: UIViewControllerRepresentable {
    let isBlocked: Bool
    let onAttempt: () -> Void

    func makeUIViewController(context: Context) -> BridgeController {
        BridgeController()
    }

    func updateUIViewController(_ controller: BridgeController, context: Context) {
        controller.isBlocked = isBlocked
        controller.onAttempt = onAttempt
        controller.sync()
    }

    static func dismantleUIViewController(_ controller: BridgeController, coordinator: ()) {
        controller.isBlocked = false
        controller.sync()
    }

    final class BridgeController: UIViewController {
        var isBlocked = false
        var onAttempt: () -> Void = {}
        /// Аркуш, якому поставили проксі: коли контролер прибирають, батька вже може не бути.
        private weak var presentation: UIPresentationController?
        /// Скільки ще разів чекати делегата SwiftUI наступним проходом головного циклу.
        private var retriesLeft = 3
        private var isRetryScheduled = false

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            sync()
        }

        func sync() {
            guard let presentation = presentation ?? sheetPresentation() else { return }
            self.presentation = presentation
            let proxy = DismissAttemptProxy.proxy(for: presentation)
            proxy.onAttempt = onAttempt
            guard isBlocked else {
                proxy.restoreOriginal(on: presentation)
                return
            }
            if presentation.delegate === proxy { return }
            guard let current = presentation.delegate else {
                // SwiftUI ще не поставив свій делегат: без нього проксі не було б кому пересилати закриття. Без проксі
                // змах лише поверне аркуш на місце, без панелі, — нічого не загубиться.
                retryLater()
                return
            }
            retriesLeft = 3
            proxy.original = (current as? DismissAttemptProxy)?.original ?? current
            presentation.delegate = proxy
        }

        /// Корінь ланцюжка батьків, якщо він показаний аркушем. Інакше (вміст ще не показано чи це головне вікно)
        /// — нічого: `presentationController` створив би новий, нікому не потрібний.
        private func sheetPresentation() -> UIPresentationController? {
            var root: UIViewController = self
            while let parent = root.parent { root = parent }
            return root.presentingViewController == nil ? nil : root.presentationController
        }

        /// Наступним проходом головного циклу, не більше трьох разів поспіль, щоб не займати головну чергу, якщо
        /// делегата так і не буде. Далі — лише з `viewDidAppear` і з оновлень.
        private func retryLater() {
            guard !isRetryScheduled, retriesLeft > 0 else { return }
            retriesLeft -= 1
            isRetryScheduled = true
            DispatchQueue.main.async { [weak self] in
                self?.isRetryScheduled = false
                self?.sync()
            }
        }
    }
}

/// Один на `presentationController` (прив'язаний до нього, тож живе стільки ж, скільки аркуш): кілька мостів чи
/// новий контролер моста не загортають проксі в проксі. Обробляє лише спробу закрити; усе інше UIKit через
/// Objective-C пересилає делегату SwiftUI — інакше SwiftUI не дізнався б, що аркуш закрили, і зламалися б прив'язки
/// `isPresented` / `item`.
private final class DismissAttemptProxy: NSObject, UIAdaptivePresentationControllerDelegate {
    /// Сталий ключ прив'язки: адреса власного байта, що живе весь час роботи застосунку.
    private static let associationKey = UnsafeRawPointer(UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1))

    /// Делегат SwiftUI; ним володіє SwiftUI.
    nonisolated(unsafe) weak var original: UIAdaptivePresentationControllerDelegate?
    var onAttempt: () -> Void = {}

    static func proxy(for presentation: UIPresentationController) -> DismissAttemptProxy {
        if let proxy = objc_getAssociatedObject(presentation, associationKey) as? DismissAttemptProxy {
            return proxy
        }
        let proxy = DismissAttemptProxy()
        objc_setAssociatedObject(presentation, associationKey, proxy, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        return proxy
    }

    func restoreOriginal(on presentation: UIPresentationController) {
        guard presentation.delegate === self else { return }
        presentation.delegate = original
    }

    func presentationControllerDidAttemptToDismiss(_ presentationController: UIPresentationController) {
        original?.presentationControllerDidAttemptToDismiss?(presentationController)
        onAttempt()
    }

    nonisolated override func responds(to selector: Selector!) -> Bool {
        super.responds(to: selector) || (original?.responds(to: selector) ?? false)
    }

    nonisolated override func forwardingTarget(for selector: Selector!) -> Any? {
        if let original, original.responds(to: selector) { return original }
        return super.forwardingTarget(for: selector)
    }
}
