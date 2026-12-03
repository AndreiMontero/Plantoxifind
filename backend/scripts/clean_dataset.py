import cv2
import os
import shutil
import argparse

def variance_of_laplacian(image):
    # compute the Laplacian of the image and then return the focus
    # measure, which is simply the variance of the Laplacian
    return cv2.Laplacian(image, cv2.CV_64F).var()

def clean_dataset(dataset_path, threshold=100.0, quarantine_folder='quarantine'):
    """
    Moves blurry or low-feature images to a quarantine folder.
    """
    if not os.path.exists(quarantine_folder):
        os.makedirs(quarantine_folder)

    for root, dirs, files in os.walk(dataset_path):
        for file in files:
            if not file.lower().endswith(('.png', '.jpg', '.jpeg', '.bmp', '.tiff')):
                continue

            image_path = os.path.join(root, file)
            
            try:
                image = cv2.imread(image_path)
                if image is None:
                    print(f"[WARNING] Could not read {image_path}. Moving to quarantine.")
                    shutil.move(image_path, os.path.join(quarantine_folder, file))
                    continue

                gray = cv2.cvtColor(image, cv2.COLOR_BGR2GRAY)
                fm = variance_of_laplacian(gray)

                # if the focus measure is less than the supplied threshold,
                # then the image should be considered "blurry"
                if fm < threshold:
                    print(f"[BLURRY] {file} - Score: {fm:.2f}. Moving to quarantine.")
                    # Recreate directory structure in quarantine
                    rel_path = os.path.relpath(root, dataset_path)
                    target_dir = os.path.join(quarantine_folder, rel_path)
                    if not os.path.exists(target_dir):
                        os.makedirs(target_dir)
                    
                    shutil.move(image_path, os.path.join(target_dir, file))
            except Exception as e:
                print(f"[ERROR] processing {file}: {e}")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("-d", "--dataset", required=True, help="path to input dataset")
    parser.add_argument("-t", "--threshold", type=float, default=100.0, help="focus measures that fall below this value will be considered 'blurry'")
    parser.add_argument("-q", "--quarantine", default="quarantine", help="folder to move bad images to")
    args = parser.parse_args()

    clean_dataset(args.dataset, args.threshold, args.quarantine)
