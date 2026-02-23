//
//  ViewController.swift
//  BGRemover
//
//  Created by Hinal Patel on 22/02/26.
//

import UIKit
import PhotosUI
import Vision
import CoreImage
import ImageIO

// MARK: - Helper
struct PhotoItem {
    var originalImage: UIImage
    var processedImage: UIImage?
    var status: PhotoStatus // "Queued", "Processing", "Done"
}
enum PhotoStatus {
    
    case queued
    case processing
    case done
    case failed
    
    var displayText: String {
        switch self {
        case .queued:
            return "Queued"
        case .processing:
            return "Processing"
        case .done:
            return "Done"
        case .failed:
            return "Failed"
        }
    }
    var color: UIColor {
        switch self {
        case .queued: return .systemGray
        case .processing: return .processing
        case .done: return .success
        case .failed: return .systemRed
        }
    }
}

class ViewController: UIViewController {
    // MARK: - All Outlets
    @IBOutlet weak var emptyView: UIView!
    @IBOutlet weak var dataView: UIView!
    @IBOutlet weak var collectionView: UICollectionView!
    
    // MARK: - Initialize Variable
    var selectedPhotos: [PhotoItem] = []
    let processingQueue = DispatchQueue(label: "com.bgremover.processing")
    
    // MARK: - Processing State Helpers
    var isProcessing: Bool {
        return selectedPhotos.contains { $0.status == .processing || $0.status == .queued }
    }

    var allProcessingCompleted: Bool {
        return !selectedPhotos.isEmpty &&
               selectedPhotos.allSatisfy { $0.status == .done }
    }
    
    // MARK: - View Life Cycle
    override func viewDidLoad() {
        super.viewDidLoad()
        self.setUI()
    }
    
    // MARK: - Set UI
    func setUI() {
        
        collectionView.delegate = self
        collectionView.dataSource = self
        
        updateUI()
    }
    func updateUI() {
        
        emptyView.isHidden = !selectedPhotos.isEmpty
        dataView.isHidden = selectedPhotos.isEmpty
        
        collectionView.reloadData()
    }
    func startProcessingImages() {
        
        processingQueue.async {
            
            for index in 0..<self.selectedPhotos.count {
                
                DispatchQueue.main.async {
                    self.selectedPhotos[index].status = .processing
                    self.collectionView.reloadItems(at: [IndexPath(row: index, section: 0)])
                }
                
                autoreleasepool {
                    
                    let originalImage = self.selectedPhotos[index].originalImage
                    
                    if let processed = self.removeBackground(from: originalImage) {
                        
                        DispatchQueue.main.async {
                            self.selectedPhotos[index].processedImage = processed
                            self.selectedPhotos[index].status = .done
                            
                            self.collectionView.reloadItems(at: [IndexPath(row: index, section: 0)])
                        }
                        
                    } else {
                        
                        DispatchQueue.main.async {
                            self.selectedPhotos[index].status = .failed
                        }
                    }
                }
            }
        }
    }
    func removeBackground(from image: UIImage) -> UIImage? {
        
        guard let cgImage = image.cgImage else { return nil }
        
        let request = VNGenerateForegroundInstanceMaskRequest()
        
        // IMPORTANT: must specify orientation
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        
        let handler = VNImageRequestHandler(
            cgImage: cgImage,
            orientation: orientation,
            options: [:]
        )
        
        do {
            try handler.perform([request])
            
            guard let result = request.results?.first else {
                return nil
            }
            
            let maskPixelBuffer = try result.generateScaledMaskForImage(
                forInstances: result.allInstances,
                from: handler
            )
            
            let ciImage = CIImage(cgImage: cgImage)
            let maskImage = CIImage(cvPixelBuffer: maskPixelBuffer)
            
            return applyMask(ciImage: ciImage, maskImage: maskImage)
            
        } catch {
            print("Vision error:", error)
            return nil
        }
    }
    
    func applyMask(ciImage: CIImage, maskImage: CIImage) -> UIImage? {
        
        let context = CIContext()
        
        guard let filter = CIFilter(name: "CIBlendWithMask") else {
            return nil
        }
        
        let transparent = CIImage(color: .clear).cropped(to: ciImage.extent)
        
        filter.setValue(ciImage, forKey: kCIInputImageKey)
        filter.setValue(transparent, forKey: kCIInputBackgroundImageKey)
        filter.setValue(maskImage, forKey: kCIInputMaskImageKey)
        
        guard let output = filter.outputImage,
              let cgImage = context.createCGImage(output, from: output.extent)
        else {
            return nil
        }
        
        return UIImage(cgImage: cgImage)
    }

    // MARK: - All Button Action
    @IBAction func btnSelectPhotosAction(_ sender: Any) {
        
        // Case 1: Processing ongoing
        if isProcessing {
            showAlert("Please wait until current image processing is complete.")
            return
        }
        
        // Case 2: Already completed → ask discard confirmation
        if allProcessingCompleted {
            
            let alert = UIAlertController(
                title: "Discard Current Images?",
                message: "Selecting new photos will discard current processed images.",
                preferredStyle: .alert
            )
            
            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
            
            alert.addAction(UIAlertAction(title: "Discard", style: .destructive) { _ in
                self.openPhotoPicker()
            })
            
            present(alert, animated: true)
            
            return
        }
        
        openPhotoPicker()
    }
    func openPhotoPicker() {
        
        var config = PHPickerConfiguration()
        config.selectionLimit = 10
        config.filter = .images
        
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = self
        
        present(picker, animated: true)
    }
    
    @IBAction func btnExportPhotosAction(_ sender: Any) {
        
        if isProcessing {
            showAlert("Please wait until all image processing is complete before exporting.")
            return
        }
        
        let processedImages = selectedPhotos.compactMap { $0.processedImage }
        
        guard !processedImages.isEmpty else {
            showAlert("No processed images available to export.")
            return
        }
        
        let fileURLs = ExportManager.saveImagesToTemporaryDirectory(processedImages)
        
        presentDocumentPicker(fileURLs: fileURLs)
    }
    func presentDocumentPicker(fileURLs: [URL]) {
        
        let picker = UIDocumentPickerViewController(
            forExporting: fileURLs,
            asCopy: true
        )
        
        picker.delegate = self
        
        present(picker, animated: true)
    }
    func showAlert(_ message: String) {
        
        let alert = UIAlertController(
            title: "BGRemover",
            message: message,
            preferredStyle: .alert
        )
        
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        
        present(alert, animated: true)
    }
    
}
// MARK: - CollectionView
extension ViewController: UICollectionViewDelegate, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return selectedPhotos.count
    }
    
    func collectionView(_ collectionView: UICollectionView,
                        cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        
        let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: "cell",
            for: indexPath
        ) as! CollectionViewCell
        
        let item = selectedPhotos[indexPath.row]
        
        cell.img.image = item.processedImage ?? item.originalImage
        cell.lblImgStatus.text = item.status.displayText
        cell.lblImgStatus.textColor = item.status.color
        
        // blurView hidden for queued images
        cell.blurView.isHidden = item.status != .done

        cell.delegate = self

        // hide remove button while processing
        cell.btnRemove.isHidden = item.status == .processing
        
        return cell
    }
    @objc func handleCancel(_ sender: UIButton) {
        
    }
    
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        
        let item = selectedPhotos[indexPath.row]
        
        guard item.status == .done,
              let image = item.processedImage else {
            
            showAlert("Image is still processing.")
            return
        }
        
        let vc = storyboard?.instantiateViewController(withIdentifier: "showImageVC") as! showImageVC
        vc.processedImage = image
        vc.originalImage = item.originalImage
        
        self.present(vc, animated: true)
    }
    
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let width: CGFloat = (collectionView.frame.width) / 2
        return CGSize(width: width, height: width)
    }
}
extension ViewController: CollectionViewCellDelegate {

    func didTapRemove(at cell: CollectionViewCell) {

        guard let indexPath = collectionView.indexPath(for: cell) else { return }

        let item = selectedPhotos[indexPath.row]

        // Prevent removing while processing
        if item.status == .processing {
            showAlert("Cannot remove image while processing.")
            return
        }

        // Remove item
        selectedPhotos.remove(at: indexPath.row)

        collectionView.performBatchUpdates({
            collectionView.deleteItems(at: [indexPath])
        })

        updateUI()
    }
}
// MARK: - Photo Picker
extension ViewController: PHPickerViewControllerDelegate {
    
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        
        picker.dismiss(animated: true)
        
        guard !results.isEmpty else { return }
        
        // Clear previous selection
        selectedPhotos.removeAll()
        
        let group = DispatchGroup()
        
        for result in results {
            
            if result.itemProvider.canLoadObject(ofClass: UIImage.self) {
                
                group.enter()
                
                result.itemProvider.loadObject(ofClass: UIImage.self) { [weak self] object, error in
                    
                    defer { group.leave() }
                    
                    guard let self = self else { return }
                    
                    if let image = object as? UIImage {
                        
                        let photoItem = PhotoItem(
                            originalImage: image,
                            processedImage: nil,
                            status: .queued
                        )
                        
                        self.selectedPhotos.append(photoItem)
                    }
                }
            }
        }
        
        group.notify(queue: .main) {
            self.updateUI()
            self.startProcessingImages()
        }
    }
}
// MARK: - Document Picker
extension ViewController: UIDocumentPickerDelegate {
    
    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        print("Export cancelled")
    }
    
    func documentPicker(_ controller: UIDocumentPickerViewController,
                        didPickDocumentsAt urls: [URL]) {
        
        print("Export successful:", urls)
        
        showAlert("Images exported successfully!")
    }
}
// MARK: - Image Orientation
extension CGImagePropertyOrientation {
    
    init(_ uiOrientation: UIImage.Orientation) {
        
        switch uiOrientation {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default:
            self = .up
        }
    }
}
