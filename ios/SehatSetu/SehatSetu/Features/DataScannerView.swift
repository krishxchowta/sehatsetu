import SwiftUI
import VisionKit

/// Wraps VisionKit's DataScannerViewController for SwiftUI.
/// Handles QR codes, barcodes, and text recognition.
struct DataScannerView: UIViewControllerRepresentable {
    let onResult: (PatientScanCandidate) -> Void
    var onManualEntry: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> ScannerContainerViewController {
        ScannerContainerViewController(
            onResult: onResult,
            onDismiss: { dismiss() },
            onManualEntry: {
                dismiss()
                onManualEntry?()
            }
        )
    }

    func updateUIViewController(_ uiViewController: ScannerContainerViewController, context: Context) {}
}

// MARK: - Container VC that hosts DataScannerViewController

final class ScannerContainerViewController: UIViewController {
    private var scannerVC: DataScannerViewController?
    private let onResult: (PatientScanCandidate) -> Void
    private let onDismiss: () -> Void
    private let onManualEntry: (() -> Void)?
    private var hasEmitted = false

    init(
        onResult: @escaping (PatientScanCandidate) -> Void,
        onDismiss: @escaping () -> Void,
        onManualEntry: (() -> Void)? = nil
    ) {
        self.onResult = onResult
        self.onDismiss = onDismiss
        self.onManualEntry = onManualEntry
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupScanner()
        setupOverlay()
    }

    private func setupScanner() {
        guard DataScannerViewController.isSupported && DataScannerViewController.isAvailable else {
            showUnsupportedUI()
            return
        }

        let vc = DataScannerViewController(
            recognizedDataTypes: [
                .barcode(symbologies: [.qr, .ean13, .code128, .code39, .upce]),
                .text(languages: [], textContentType: nil)
            ],
            qualityLevel: .accurate,
            recognizesMultipleItems: false,
            isGuidanceEnabled: true,
            isHighlightingEnabled: true
        )
        vc.delegate = self
        addChild(vc)
        view.insertSubview(vc.view, at: 0)
        vc.view.frame = view.bounds
        vc.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        vc.didMove(toParent: self)
        scannerVC = vc
        try? vc.startScanning()
    }

    private func setupOverlay() {
        // Close button
        let closeBtn = UIButton(type: .system)
        closeBtn.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        closeBtn.tintColor = .white
        closeBtn.contentHorizontalAlignment = .fill
        closeBtn.contentVerticalAlignment = .fill
        closeBtn.frame = CGRect(x: view.bounds.width - 60, y: 56, width: 40, height: 40)
        closeBtn.autoresizingMask = [.flexibleLeftMargin, .flexibleBottomMargin]
        closeBtn.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        view.addSubview(closeBtn)

        // Instruction label
        let label = UILabel()
        label.text = "Point at a QR code, barcode, or patient slip"
        label.textColor = .white
        label.font = .systemFont(ofSize: 14, weight: .medium)
        label.textAlignment = .center
        label.backgroundColor = UIColor.black.withAlphaComponent(0.5)
        label.layer.cornerRadius = 12
        label.layer.masksToBounds = true
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            label.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -30),
            label.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 40),
            label.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -40),
            label.heightAnchor.constraint(equalToConstant: 40)
        ])

        let manualButton = UIButton(type: .system)
        manualButton.setTitle("Enter Manually", for: .normal)
        manualButton.setTitleColor(.white, for: .normal)
        manualButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        manualButton.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        manualButton.layer.cornerRadius = 12
        manualButton.translatesAutoresizingMaskIntoConstraints = false
        manualButton.addTarget(self, action: #selector(manualEntryTapped), for: .touchUpInside)
        view.addSubview(manualButton)

        NSLayoutConstraint.activate([
            manualButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            manualButton.bottomAnchor.constraint(equalTo: label.topAnchor, constant: -14),
            manualButton.heightAnchor.constraint(equalToConstant: 44),
            manualButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 160)
        ])
    }

    private func showUnsupportedUI() {
        let label = UILabel()
        label.text = "Scanner not available on this device.\nPlease use manual entry."
        label.textColor = .white
        label.numberOfLines = 2
        label.textAlignment = .center
        label.frame = view.bounds
        view.addSubview(label)

        let closeBtn = UIButton(type: .system)
        closeBtn.setTitle("Close", for: .normal)
        closeBtn.setTitleColor(.white, for: .normal)
        closeBtn.frame = CGRect(x: view.bounds.midX - 40, y: view.bounds.midY + 60, width: 80, height: 40)
        closeBtn.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        view.addSubview(closeBtn)

        let manualBtn = UIButton(type: .system)
        manualBtn.setTitle("Enter Manually", for: .normal)
        manualBtn.setTitleColor(.white, for: .normal)
        manualBtn.frame = CGRect(x: view.bounds.midX - 80, y: view.bounds.midY + 110, width: 160, height: 40)
        manualBtn.addTarget(self, action: #selector(manualEntryTapped), for: .touchUpInside)
        view.addSubview(manualBtn)
    }

    @objc private func closeTapped() {
        scannerVC?.stopScanning()
        onDismiss()
    }

    @objc private func manualEntryTapped() {
        scannerVC?.stopScanning()
        onManualEntry?()
    }
}

// MARK: - DataScannerViewControllerDelegate

extension ScannerContainerViewController: DataScannerViewControllerDelegate {
    func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
        guard !hasEmitted, let item = addedItems.first else { return }
        guard let candidate = ScanResultProcessor.candidate(from: item) else {
            try? dataScanner.startScanning()
            return
        }

        hasEmitted = true
        dataScanner.stopScanning()
        onResult(candidate)
    }
}
