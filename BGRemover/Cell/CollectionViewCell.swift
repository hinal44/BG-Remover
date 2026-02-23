//
//  CollectionViewCell.swift
//  BGRemover
//
//  Created by Hinal Patel on 22/02/26.
//

import UIKit

protocol CollectionViewCellDelegate: AnyObject {
    func didTapRemove(at cell: CollectionViewCell)
}

class CollectionViewCell: UICollectionViewCell {

    @IBOutlet weak var img: UIImageView!
    @IBOutlet weak var lblImgStatus: UILabel!
    @IBOutlet weak var blurView: UIView!
    @IBOutlet weak var btnRemove: UIButton!
    
    weak var delegate: CollectionViewCellDelegate?

    @IBAction func btnRemoveTapped(_ sender: UIButton) {
        delegate?.didTapRemove(at: self)
    }
}
