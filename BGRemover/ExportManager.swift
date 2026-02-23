//
//  ExportManager.swift
//  BGRemover
//
//  Created by Hinal Patel on 22/02/26.
//

import UIKit

class ExportManager {
    
    static func saveImagesToTemporaryDirectory(_ images: [UIImage]) -> [URL] {
        
        var fileURLs: [URL] = []
        
        let tempDirectory = FileManager.default.temporaryDirectory
        
        for (index, image) in images.enumerated() {
            
            let fileName = "BGRemover_Image_\(index + 1).png"
            let fileURL = tempDirectory.appendingPathComponent(fileName)
            
            if let pngData = image.pngData() {
                
                do {
                    try pngData.write(to: fileURL)
                    fileURLs.append(fileURL)
                }
                catch {
                    print("Error saving file:", error)
                }
            }
        }
        
        return fileURLs
    }
}
