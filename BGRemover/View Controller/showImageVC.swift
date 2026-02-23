//
//  showImageVC.swift
//  BGRemover
//
//  Created by Hinal Patel on 22/02/26.
//

import UIKit

class showImageVC: UIViewController {
    @IBOutlet weak var img: UIImageView!
    @IBOutlet weak var originalImg: UIImageView!
    
    var originalImage: UIImage?
    var processedImage: UIImage?
    
    private let imageView = UIImageView()
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        title = "Preview"
        img.image = processedImage
        originalImg.image = originalImage
    }
    
    @IBAction func btnShareImageVC(_ sender: Any) {
        
        guard let image = processedImage else { return }
        
        let activityVC = UIActivityViewController(
            activityItems: [image],
            applicationActivities: nil
        )
        
        present(activityVC, animated: true)
    }
}
